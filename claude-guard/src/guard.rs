//! Judging one Bash command.

use std::collections::BTreeSet;

use anyhow::Context;
use serde::Deserialize;
use serde_json::{Map, Value};

use crate::config::Config;
use crate::shell::{Arg, Call};
use crate::vars::Vars;

/// The reasons to block or ask. Blocking wins over asking: the rewritten command is judged
/// again.
#[derive(Default)]
pub struct Verdict {
    pub blocks: BTreeSet<String>,
    pub asks: BTreeSet<String>,
}

pub struct Guard<'a> {
    pub cfg: &'a Config,
    /// The directory the command runs in, from the hook input. git push resolves remotes
    /// there. Empty when unknown.
    pub cwd: String,
    pub verdict: Verdict,
    pub vars: Vars,

    // Known once the whole command is checked.
    /// The arguments after each `git push`.
    pub pushes: Vec<Vec<Arg>>,
    /// The absolute paths that cd and -C may go to. A push must be allowed in the cwd and in
    /// each of them, since the guard does not follow the order of commands or a failing cd.
    pub dirs: Vec<String>,
    /// A directory change the guard cannot follow (relative path, variable, pushd).
    pub dir_unknown: bool,
    pub github_write: bool,
}

#[derive(Deserialize)]
struct Input {
    tool_name: String,
    #[serde(default)]
    cwd: String,
    #[serde(default)]
    tool_input: Map<String, Value>,
}

pub fn check(cfg: &Config, input: &str) -> anyhow::Result<Verdict> {
    let input: Input = serde_json::from_str(input).context("reading the hook input")?;
    if input.tool_name != "Bash" {
        return Ok(Verdict::default());
    }
    let command = input.tool_input.get("command").and_then(Value::as_str);
    let command = command.unwrap_or("");
    // The first pass only counts how often each variable is set.
    let mut first = Guard::new(cfg, &input.cwd, Vars::default());
    first.check_script(command, 0);
    let mut g = Guard::new(cfg, &input.cwd, first.vars.second_pass());
    g.check_bash(command);
    Ok(g.verdict)
}

impl<'a> Guard<'a> {
    fn new(cfg: &'a Config, cwd: &str, vars: Vars) -> Self {
        Guard {
            cfg,
            cwd: cwd.into(),
            verdict: Verdict::default(),
            vars,
            pushes: vec![],
            dirs: vec![],
            dir_unknown: false,
            github_write: false,
        }
    }
}

impl Guard<'_> {
    pub fn block(&mut self, reason: impl Into<String>) {
        self.verdict.blocks.insert(reason.into());
    }

    pub fn ask(&mut self, reason: impl Into<String>) {
        self.verdict.asks.insert(reason.into());
    }

    fn check_bash(&mut self, command: &str) {
        self.check_script(command, 0);
        let pushes = std::mem::take(&mut self.pushes);
        if self.dir_unknown && !pushes.is_empty() {
            self.block("`git push` together with a directory change to a relative or unknown path cannot be checked. Write it as `git -C /absolute/path push` with the literal path, without `cd` to other places, `pushd` or `direnv exec`.");
        } else {
            for p in &pushes {
                self.check_push(p);
            }
        }
        if self.github_write && (command.contains("GH_HOST") || command.contains("GH_REPO")) {
            self.ask("A GitHub write with `GH_HOST` or `GH_REPO` needs the user's confirmation.");
        }
    }

    pub fn check_command(&mut self, c: &Call) {
        let w = c.words();
        let Some(first) = w.first() else {
            return;
        };
        self.vars.count_builtin(w);
        // The wrappers' -C (env -C dir). git's own -C is in check_git.
        let pre = &c.args[..c.start];
        for (i, a) in pre.iter().enumerate() {
            if *a == "-C" || *a == "--chdir" {
                self.chdir(pre.get(i + 1));
            } else if let Some(d) = a.0.strip_prefix("--chdir=") {
                self.chdir(Some(&Arg(d.into())));
            }
        }
        match first.base() {
            "git" => self.check_git(w),
            "gh" => self.check_gh(w),
            "cd" => self.cd(&w[1..]),
            "pushd" | "popd" | "direnv" => self.dir_unknown = true,
            _ => {}
        }
    }

    /// Follows a cd with its arguments (after `cd`).
    fn cd(&mut self, mut args: &[Arg]) {
        while let Some(a) = args
            .first()
            .filter(|a| a.0.starts_with('-') && a.0.len() > 1)
        {
            args = &args[1..];
            if *a == "--" {
                break;
            }
        }
        // Without an argument cd goes to $HOME, and `cd -` to $OLDPWD.
        match args {
            [p] if *p != "-" => self.chdir(Some(p)),
            _ => self.dir_unknown = true,
        }
    }

    /// Adds a directory that a command may go to. Only known absolute paths without `..` are
    /// followed: `..` depends on symlinks (cd -P), and relative paths on the cd before.
    pub fn chdir(&mut self, p: Option<&Arg>) {
        match p {
            Some(p)
                if !p.dynamic() && p.0.starts_with('/') && !p.0.split('/').any(|c| c == "..") =>
            {
                if !self.dirs.contains(&p.0) {
                    self.dirs.push(p.0.clone());
                }
            }
            _ => self.dir_unknown = true,
        }
    }
}
