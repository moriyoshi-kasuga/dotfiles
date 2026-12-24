//! Following shell variables, so that `W=/path; cd "$W" && git push` is judged like the path
//! written out. A variable is expanded only where its value is certain: the command assigns it
//! once, to a literal, and that assignment has run by then.

use std::collections::{HashMap, HashSet};
use std::sync::LazyLock;

use regex::Regex;

use crate::shell::Arg;

/// Variables bash sets by itself (cd, read, every use).
const SPECIAL: &[&str] = &["PWD", "OLDPWD", "REPLY", "RANDOM", "SECONDS"];

static NAME: LazyLock<Regex> = LazyLock::new(|| Regex::new(r"[A-Za-z_][A-Za-z0-9_]*").unwrap());

#[derive(Default)]
pub struct Vars {
    /// How often the command sets each variable, in whatever way.
    counts: HashMap<String, usize>,
    /// The command runs code the guard does not see (eval, source), which may set anything.
    opaque: bool,
    /// The variables that may be expanded. Empty in the first pass, which only counts.
    once: HashSet<String>,
    /// The values at the point being read.
    pub known: HashMap<String, String>,
}

impl Vars {
    /// The state for the second pass, from the counts of the first.
    pub fn second_pass(self) -> Self {
        let once = if self.opaque {
            HashSet::new()
        } else {
            let counts = self.counts.into_iter();
            counts.filter(|(_, n)| *n == 1).map(|(v, _)| v).collect()
        };
        Self {
            once,
            ..Self::default()
        }
    }

    pub fn count(&mut self, name: &str) {
        *self.counts.entry(name.into()).or_default() += 1;
    }

    /// Counts every name in an arithmetic expression, which may set it (n++, n=1).
    pub fn count_names(&mut self, expr: &str) {
        for m in NAME.find_iter(expr) {
            self.count(m.as_str());
        }
    }

    /// Remembers an assignment that has run. Values that bash would split, glob or drop when
    /// unquoted stay unknown.
    pub fn set(&mut self, name: &str, value: &Arg) {
        let v = value.as_str();
        let plain =
            !v.is_empty() && !v.contains(|c: char| c.is_whitespace() || "*?[\\".contains(c));
        if plain && !value.dynamic() && !SPECIAL.contains(&name) && self.once.contains(name) {
            self.known.insert(name.into(), v.into());
        }
    }

    /// Counts the variables that a builtin sets through its arguments.
    pub fn count_builtin(&mut self, w: &[Arg]) {
        let Some((first, args)) = w.split_first() else {
            return;
        };
        let targets: Vec<&Arg> = match first.as_str() {
            "eval" | "source" | "." => {
                self.opaque = true;
                return;
            }
            // Without a value these do not change the variable.
            "export" | "readonly" => args.iter().filter(|a| a.0.contains('=')).collect(),
            "declare" | "typeset" | "local" | "read" | "mapfile" | "readarray" | "getopts"
            | "unset" | "let" => args.iter().collect(),
            "printf" if args.first().is_some_and(|a| *a == "-v") => {
                args.get(1).into_iter().collect()
            }
            _ => return,
        };
        for a in targets {
            if let Some(m) = NAME.find(a.as_str()).filter(|m| m.start() == 0) {
                self.count(m.as_str());
            }
        }
    }
}
