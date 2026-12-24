//! Reading bash: the commands a script runs and the words bash would pass them.

use std::fmt;
use std::io::Cursor;
use std::sync::LazyLock;

use brush_parser::ast::{
    AndOr, Assignment, AssignmentName, AssignmentValue, Command, CommandPrefixOrSuffixItem,
    CompoundCommand, CompoundList, ExtendedTestExpr, IoFileRedirectTarget, IoRedirect, Pipeline,
    SeparatorOperator, SimpleCommand, Word,
};
use brush_parser::word::{
    self, Parameter, ParameterExpr, TildeExpr, WordPiece, WordPieceWithSource,
};
use brush_parser::{Parser, ParserOptions};
use regex::Regex;

use crate::guard::Guard;

/// Stands for the parts of a word only known at run time (command substitutions, variables
/// that vars.rs does not follow).
/// It survives being parsed again, so scripts handed to a shell keep it.
const DYNAMIC: &str = "__claude_guard_dynamic__";

const UNPARSABLE: &str =
    "The guard cannot parse this command. Check the quoting, and split it into simpler commands.";

/// One word of a command as bash would pass it, as far as it is known before running.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Arg(pub String);

impl Arg {
    pub fn as_str(&self) -> &str {
        &self.0
    }

    pub fn dynamic(&self) -> bool {
        self.0.contains(DYNAMIC)
    }

    /// The last path element, so that /usr/bin/sudo counts as sudo.
    pub fn base(&self) -> &str {
        let s = self.0.trim_end_matches('/');
        s.rsplit('/').next().unwrap_or(s)
    }
}

impl PartialEq<&str> for Arg {
    fn eq(&self, other: &&str) -> bool {
        self.0 == *other
    }
}

impl fmt::Display for Arg {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        f.write_str(&self.0.replace(DYNAMIC, "_"))
    }
}

/// A command as written: its words, and the index of the command itself past assignments,
/// wrappers (env, timeout, xargs) and their options.
pub struct Call {
    pub args: Vec<Arg>,
    pub start: usize,
}

impl Call {
    pub fn words(&self) -> &[Arg] {
        &self.args[self.start..]
    }
}

const WRAPPERS: &[&str] = &[
    "env",
    "command",
    "exec",
    "nohup",
    "time",
    "timeout",
    "xargs",
    "builtin",
    "sudo",
    "doas",
    "nice",
    "setsid",
    "stdbuf",
    "caffeinate",
];
/// Options of the wrappers that take the next word.
const WRAPPER_ARGS: &[&str] = &[
    "-C",
    "-u",
    "-S",
    "-s",
    "-k",
    "-I",
    "-L",
    "-P",
    "-E",
    "-d",
    "-a",
    "-n",
    "--chdir",
    "--unset",
    "--split-string",
    "--signal",
    "--kill-after",
];
/// Builtins that assign their `name=value` arguments.
const DECLARATIONS: &[&str] = &["export", "readonly", "declare", "typeset", "local"];
const SHELLS: &[&str] = &["bash", "sh", "zsh", "dash", "ksh", "fish"];

static ASSIGNMENT: LazyLock<Regex> =
    LazyLock::new(|| Regex::new(r"^[A-Za-z_][A-Za-z0-9_]*=").unwrap());
static DURATION: LazyLock<Regex> = LazyLock::new(|| Regex::new(r"^[0-9]+[smhd]?$").unwrap());
static SHELL_C: LazyLock<Regex> = LazyLock::new(|| Regex::new(r"^-[A-Za-z]*c[A-Za-z]*$").unwrap());

fn command_start(args: &[Arg]) -> usize {
    let mut skip = false;
    for (i, a) in args.iter().enumerate() {
        let s = a.as_str();
        if skip {
            skip = false;
        } else if a.base() == "command"
            && matches!(args.get(i + 1), Some(n) if *n == "-v" || *n == "-V")
        {
            // `command -v sudo` only prints where sudo is.
            return i;
        } else if WRAPPER_ARGS.contains(&s) {
            skip = true;
        } else if !(ASSIGNMENT.is_match(s)
            || WRAPPERS.contains(&a.base())
            || DURATION.is_match(s)
            || s.starts_with('-'))
        {
            return i;
        }
    }
    args.len()
}

/// The words after the first of `flags`.
fn after<'a>(w: &'a [Arg], flags: &[&str]) -> Option<&'a [Arg]> {
    w.iter()
        .position(|a| flags.contains(&a.as_str()))
        .map(|i| &w[i + 1..])
}

/// The text that `w` hands to a shell (bash -c, nix-shell --run), if any.
fn script(w: &[Arg]) -> Option<&Arg> {
    let name = w.first()?.base();
    let rest = if SHELLS.contains(&name) {
        let i = w.iter().position(|a| SHELL_C.is_match(a.as_str()))?;
        &w[i + 1..]
    } else if name == "nix-shell" {
        after(w, &["--run", "--command"])?
    } else if name == "mise" {
        after(w, &["-c", "--command"])?
    } else {
        return None;
    };
    rest.first()
}

impl Guard<'_> {
    /// Checks bash source. Scripts that do not parse, or that are nested too deep, are blocked.
    pub fn check_script(&mut self, text: &str, depth: usize) {
        let parsed = Parser::new(Cursor::new(text), &ParserOptions::default()).parse_program();
        let (Ok(program), 0..=8) = (parsed, depth) else {
            self.block(UNPARSABLE);
            return;
        };
        for list in &program.complete_commands {
            self.list(list, depth);
        }
    }

    fn list(&mut self, list: &CompoundList, depth: usize) {
        for item in &list.0 {
            let before = self.vars.known.clone();
            self.pipeline(&item.0.first, depth);
            // What follows && or || may not run: its variables are known only further along an
            // unbroken chain of &&.
            let certain = self.vars.known.clone();
            for next in &item.0.additional {
                match next {
                    AndOr::And(p) => self.pipeline(p, depth),
                    AndOr::Or(p) => {
                        self.vars.known = certain.clone();
                        self.pipeline(p, depth);
                        self.vars.known = certain.clone();
                    }
                }
            }
            self.vars.known = match item.1 {
                SeparatorOperator::Sequence => certain,
                SeparatorOperator::Async => before,
            };
        }
    }

    /// Runs `f` for commands that may not run, or run in a subshell: what they assign is
    /// unknown afterwards.
    fn scoped(&mut self, f: impl FnOnce(&mut Self)) {
        let known = self.vars.known.clone();
        f(self);
        self.vars.known = known;
    }

    fn pipeline(&mut self, p: &Pipeline, depth: usize) {
        if let [c] = p.seq.as_slice() {
            return self.command(c, depth);
        }
        for c in &p.seq {
            self.scoped(|g| g.command(c, depth));
        }
    }

    fn command(&mut self, c: &Command, depth: usize) {
        match c {
            Command::Simple(s) => self.simple(s, depth),
            Command::Compound(c, redirects) => {
                self.scoped(|g| g.compound(c, depth));
                for r in redirects.iter().flat_map(|r| &r.0) {
                    self.redirect(r, depth);
                }
            }
            Command::Function(f) => {
                self.scoped(|g| g.compound(&f.body.0, depth));
                for r in f.body.1.iter().flat_map(|r| &r.0) {
                    self.redirect(r, depth);
                }
            }
        }
    }

    fn compound(&mut self, c: &CompoundCommand, depth: usize) {
        match c {
            CompoundCommand::Arithmetic(a) => self.vars.count_names(&a.expr.value),
            CompoundCommand::ArithmeticForClause(f) => {
                for e in [&f.initializer, &f.condition, &f.updater]
                    .into_iter()
                    .flatten()
                {
                    self.vars.count_names(&e.value);
                }
                self.list(&f.body.list, depth);
            }
            CompoundCommand::BraceGroup(b) => self.list(&b.list, depth),
            CompoundCommand::Subshell(s) => self.list(&s.list, depth),
            CompoundCommand::ForClause(f) => {
                self.vars.count(&f.variable_name);
                for w in f.values.iter().flatten() {
                    self.word(w, depth);
                }
                self.list(&f.body.list, depth);
            }
            CompoundCommand::CaseClause(c) => {
                self.word(&c.value, depth);
                for item in &c.cases {
                    for w in &item.patterns {
                        self.word(w, depth);
                    }
                    if let Some(l) = &item.cmd {
                        self.scoped(|g| g.list(l, depth));
                    }
                }
            }
            CompoundCommand::IfClause(i) => {
                self.list(&i.condition, depth);
                self.scoped(|g| g.list(&i.then, depth));
                for e in i.elses.iter().flatten() {
                    // An elif condition runs only when the ones before fail.
                    self.scoped(|g| {
                        if let Some(c) = &e.condition {
                            g.list(c, depth);
                        }
                        g.list(&e.body, depth);
                    });
                }
            }
            CompoundCommand::WhileClause(w) | CompoundCommand::UntilClause(w) => {
                self.list(&w.0, depth);
                self.list(&w.1.list, depth);
            }
            CompoundCommand::Coprocess(c) => self.command(&c.body, depth),
            CompoundCommand::ExtendedTest(t) => self.test_expr(&t.expr, depth),
        }
    }

    fn test_expr(&mut self, e: &ExtendedTestExpr, depth: usize) {
        match e {
            ExtendedTestExpr::And(a, b) | ExtendedTestExpr::Or(a, b) => {
                self.test_expr(a, depth);
                self.test_expr(b, depth);
            }
            ExtendedTestExpr::Not(a) | ExtendedTestExpr::Parenthesized(a) => {
                self.test_expr(a, depth)
            }
            ExtendedTestExpr::UnaryTest(_, w) => {
                self.word(w, depth);
            }
            ExtendedTestExpr::BinaryTest(_, a, b) => {
                self.word(a, depth);
                self.word(b, depth);
            }
        }
    }

    fn simple(&mut self, s: &SimpleCommand, depth: usize) {
        let prefix = s.prefix.iter().flat_map(|p| &p.0);
        let suffix = s.suffix.iter().flat_map(|p| &p.0);
        let mut args = Vec::new();
        for item in prefix.clone() {
            self.item(item, &mut args, depth);
        }
        if let Some(w) = &s.word_or_name {
            args.push(self.word(w, depth));
        }
        for item in suffix.clone() {
            self.item(item, &mut args, depth);
        }
        self.check_call(args, depth);

        // `W=x cmd` sets W only for cmd, and `$W` in its words is still the old value.
        for item in prefix {
            if let CommandPrefixOrSuffixItem::AssignmentWord(a, _) = item {
                self.vars.count(a.name.base_name());
                if s.word_or_name.is_none() {
                    self.assign(a, depth);
                }
            }
        }
        let name = s.word_or_name.as_ref().map_or("", |w| w.value.as_str());
        if DECLARATIONS.contains(&name) {
            // Counted in count_builtin. With options (-n, -u) the value may be another.
            let assignments: Option<Vec<_>> = suffix
                .map(|i| match i {
                    CommandPrefixOrSuffixItem::AssignmentWord(a, _) => Some(a),
                    _ => None,
                })
                .collect();
            for a in assignments.into_iter().flatten() {
                self.assign(a, depth);
            }
        }
    }

    fn assign(&mut self, a: &Assignment, depth: usize) {
        if let (AssignmentName::VariableName(name), AssignmentValue::Scalar(w), false) =
            (&a.name, &a.value, a.append)
        {
            let value = self.word(w, depth);
            self.vars.set(name, &value);
        }
    }

    fn item(&mut self, item: &CommandPrefixOrSuffixItem, args: &mut Vec<Arg>, depth: usize) {
        match item {
            CommandPrefixOrSuffixItem::IoRedirect(r) => self.redirect(r, depth),
            CommandPrefixOrSuffixItem::Word(w)
            | CommandPrefixOrSuffixItem::AssignmentWord(_, w) => {
                args.push(self.word(w, depth));
            }
            CommandPrefixOrSuffixItem::ProcessSubstitution(_, s) => {
                self.scoped(|g| g.list(&s.list, depth));
            }
        }
    }

    fn redirect(&mut self, r: &IoRedirect, depth: usize) {
        match r {
            IoRedirect::File(_, _, target) => match target {
                IoFileRedirectTarget::Filename(w) | IoFileRedirectTarget::Duplicate(w) => {
                    self.word(w, depth);
                }
                IoFileRedirectTarget::ProcessSubstitution(_, s) => {
                    self.scoped(|g| g.list(&s.list, depth));
                }
                IoFileRedirectTarget::Fd(_) => {}
            },
            IoRedirect::OutputAndError(w, _) | IoRedirect::HereString(_, w) => {
                self.word(w, depth);
            }
            IoRedirect::HereDocument(_, h) => {
                if h.requires_expansion {
                    match word::parse_heredoc(&h.doc.value, &ParserOptions::default()) {
                        Ok(pieces) => {
                            self.pieces(&pieces, &mut String::new(), depth);
                        }
                        Err(_) => self.block(UNPARSABLE),
                    }
                }
            }
        }
    }

    /// Removes quotes and escapes, and replaces what is only known at run time with DYNAMIC.
    /// Command substitutions in the word are checked as scripts.
    fn word(&mut self, w: &Word, depth: usize) -> Arg {
        match word::parse(&w.value, &ParserOptions::default()) {
            Ok(pieces) => {
                let mut s = String::new();
                self.pieces(&pieces, &mut s, depth);
                Arg(s)
            }
            Err(_) => Arg(DYNAMIC.into()),
        }
    }

    fn pieces(&mut self, pieces: &[WordPieceWithSource], out: &mut String, depth: usize) {
        for p in pieces {
            match &p.piece {
                WordPiece::Text(s)
                | WordPiece::SingleQuotedText(s)
                | WordPiece::AnsiCQuotedText(s) => {
                    out.push_str(s);
                }
                WordPiece::EscapeSequence(s) => out.push_str(s.strip_prefix('\\').unwrap_or(s)),
                WordPiece::DoubleQuotedSequence(inner)
                | WordPiece::GettextDoubleQuotedSequence(inner) => {
                    self.pieces(inner, out, depth);
                }
                WordPiece::CommandSubstitution(s) | WordPiece::BackquotedCommandSubstitution(s) => {
                    self.scoped(|g| g.check_script(s, depth + 1));
                    out.push_str(DYNAMIC);
                }
                // `~` is the home directory, so that `cd ~/repo` can be followed.
                WordPiece::TildeExpansion(TildeExpr::Home) => match std::env::var("HOME") {
                    Ok(home) if home.starts_with('/') => out.push_str(&home),
                    _ => out.push_str(DYNAMIC),
                },
                // $W and ${W} only; the other forms change the value.
                WordPiece::ParameterExpansion(ParameterExpr::Parameter {
                    parameter: Parameter::Named(name),
                    indirect: false,
                }) => out.push_str(self.vars.known.get(name).map_or(DYNAMIC, String::as_str)),
                WordPiece::ArithmeticExpression(e) => {
                    self.vars.count_names(&e.value);
                    out.push_str(DYNAMIC);
                }
                WordPiece::TildeExpansion(_) | WordPiece::ParameterExpansion(_) => {
                    out.push_str(DYNAMIC);
                }
            }
        }
    }

    /// Checks one simple command and the commands it runs.
    fn check_call(&mut self, args: Vec<Arg>, depth: usize) {
        for c in expand(args) {
            self.check_command(&c);
            if let Some(s) = script(c.words()) {
                if s.dynamic() {
                    self.block(format!(
                        "A script only known at run time (`{s}`) cannot be checked. Write the commands out instead of passing them through a variable or a command substitution."
                    ));
                }
                // Another shell does not see the variables of this one.
                let outer = std::mem::take(&mut self.vars.known);
                self.check_script(s.as_str(), depth + 1);
                self.vars.known = outer;
            }
        }
    }
}

/// The call for `args`, and for every command it runs (nix develop -c, direnv exec).
fn expand(args: Vec<Arg>) -> Vec<Call> {
    let start = command_start(&args);
    let inner = inner_command(&args[start..]).map(<[Arg]>::to_vec);
    let mut out = vec![Call { args, start }];
    if let Some(inner) = inner.filter(|i| !i.is_empty()) {
        out.extend(expand(inner));
    }
    out
}

/// The command that `w` runs, if `w` runs one.
fn inner_command(w: &[Arg]) -> Option<&[Arg]> {
    let word = |i: usize| w.get(i).map_or("", Arg::as_str);
    match (w.first()?.base(), word(1)) {
        ("nix", "develop" | "shell") => after(w, &["-c", "--command"]),
        ("direnv", "exec") if w.len() > 3 => Some(&w[3..]),
        _ => None,
    }
}
