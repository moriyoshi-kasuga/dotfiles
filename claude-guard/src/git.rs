//! git push: only to the allowed repositories, and without overwriting others' work.

use std::process::Command;

use crate::gh::url_repo;
use crate::guard::Guard;
use crate::shell::Arg;

/// Set at build time so that the hook does not depend on the caller's PATH.
const GIT: &str = match option_env!("CLAUDE_GUARD_GIT") {
    Some(p) => p,
    None => "git",
};

/// git options before the subcommand that take a separate argument.
const ARG_OPTIONS: &[&str] = &[
    "-C",
    "-c",
    "--git-dir",
    "--work-tree",
    "--namespace",
    "--config-env",
];

impl Guard<'_> {
    pub fn check_git(&mut self, w: &[Arg]) {
        let mut i = 1;
        let (mut chdirs, mut other) = (vec![], false);
        while let Some(o) = w.get(i).filter(|a| a.0.starts_with('-')) {
            if *o == "-C" {
                chdirs.push(w.get(i + 1));
            } else {
                other = true;
            }
            i += if ARG_OPTIONS.contains(&o.as_str()) {
                2
            } else {
                1
            };
        }
        if w.get(i).is_none_or(|a| *a != "push") {
            return;
        }
        // -c and --git-dir change which repository or remote the push uses.
        if other {
            self.ask("`git push` with options before `push` other than `-C` needs the user's confirmation.");
            return;
        }
        // git -C is followed like cd: the push is checked there as well.
        for d in chdirs {
            self.chdir(d);
        }
        self.pushes.push(w[i + 1..].to_vec());
    }

    /// Judges the arguments after `git push`. git push cannot name the repository, so its
    /// remote is resolved in the cwd and in every directory that cd or -C may go to.
    pub fn check_push(&mut self, args: &[Arg]) {
        let mut remote = None;
        let mut positional = 0;
        let (mut only_args, mut value) = (false, false);
        for a in args {
            let t = a.as_str();
            if value {
                value = false;
                continue;
            }
            if !only_args && t.starts_with('-') && t.len() > 1 {
                if t == "--" {
                    only_args = true;
                } else if t == "-o" || t == "--push-option" {
                    value = true;
                } else if t.starts_with("--force-with-lease") || t == "--force-if-includes" {
                    // Redoing a pushed branch (after a rebase) is fine; overwriting others' work is not.
                } else if ["--force", "--delete", "--mirror", "--prune"].contains(&t)
                    // These can send to another repository or run another program.
                    || ["--repo", "--receive-pack", "--exec"].iter().any(|o| t.starts_with(o))
                {
                    self.ask(format!("`git push {a}` needs the user's confirmation."));
                } else if !t.starts_with("--") {
                    if t[1..].contains(['f', 'd']) {
                        self.ask(format!("`git push {a}` needs the user's confirmation."));
                    }
                    value = t.ends_with('o');
                }
                continue;
            }
            if positional == 0 {
                remote = Some(a);
            } else if a.dynamic() || t.starts_with('+') || t.starts_with(':') {
                self.ask(format!(
                    "`git push` with the refspec `{a}` needs the user's confirmation."
                ));
            }
            positional += 1;
        }

        if remote.is_some_and(Arg::dynamic) {
            self.ask(
                "`git push` to a remote only known at run time needs the user's confirmation.",
            );
            return;
        }
        if self.cwd.is_empty() {
            self.ask("`git push` needs the user's confirmation (unknown directory).");
            return;
        }
        for dir in std::iter::once(self.cwd.clone()).chain(self.dirs.clone()) {
            self.check_remote(&dir, remote);
        }
    }

    /// Judges the push to `remote` (None for a bare push) when it runs in `dir`.
    fn check_remote(&mut self, dir: &str, remote: Option<&Arg>) {
        let place = if dir == self.cwd {
            String::new()
        } else {
            format!(" in `{dir}`")
        };
        let mut urls = Vec::new();
        let remotes = match remote {
            // Which remote a bare push uses depends on config, so every remote must be allowed.
            None => git(dir, &["remote"]),
            Some(r) if r.0.contains(['/', ':']) => {
                urls.push(r.0.clone());
                vec![]
            }
            Some(r) => vec![r.0.clone()],
        };
        for r in &remotes {
            urls.extend(git(dir, &["remote", "get-url", "--push", "--all", r]));
        }
        if urls.is_empty() {
            self.ask(format!(
                "`git push`{place} needs the user's confirmation (no remote URL found)."
            ));
        }
        for u in urls {
            if !url_repo(&u).is_some_and(|r| self.cfg.repo_allowed(&r)) {
                self.ask(format!(
                    "`git push`{place} to `{u}` needs the user's confirmation (not an allowed repository)."
                ));
            }
        }
    }
}

/// Runs git in `dir` and returns the words of its output.
fn git(dir: &str, args: &[&str]) -> Vec<String> {
    match Command::new(GIT).arg("-C").arg(dir).args(args).output() {
        Ok(out) if out.status.success() => String::from_utf8_lossy(&out.stdout)
            .split_whitespace()
            .map(String::from)
            .collect(),
        _ => vec![],
    }
}
