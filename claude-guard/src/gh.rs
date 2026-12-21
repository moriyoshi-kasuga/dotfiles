//! gh: writes go through only for the allowed repositories, and only where the repository is
//! spelled out rather than taken from the current directory.

use std::sync::LazyLock;

use regex::Regex;

use crate::guard::Guard;
use crate::shell::Arg;

static URL_REPO: LazyLock<Regex> = LazyLock::new(|| {
    Regex::new(r"^(https?://|ssh://)?([^@/]+@)?(www\.)?github\.com[:/]([^/]+)/([^/?#]+)").unwrap()
});

/// owner/repo of a github.com URL (https, ssh or scp-like).
pub fn url_repo(u: &str) -> Option<String> {
    let m = URL_REPO.captures(u)?;
    Some(format!("{}/{}", &m[4], m[5].trim_end_matches(".git")))
}

/// gh commands that only read (gh search, gh --version).
const READ_COMMANDS: &[&str] = &[
    "search",
    "browse",
    "status",
    "help",
    "version",
    "completion",
    "--help",
    "--version",
];
/// Verbs of `gh <group> <verb>` that only read, or only write to the local clone.
const READ_VERBS: &[&str] = &[
    "list",
    "view",
    "status",
    "diff",
    "checks",
    "check",
    "watch",
    "download",
    "verify",
    "verify-asset",
    "get",
    "field-list",
    "item-list",
    "read-dir",
    "read-file",
    "search",
    "clone",
    "checkout",
];
/// Groups whose reads may print a token (gh auth status --show-token).
const SECRET_GROUPS: &[&str] = &["auth", "config"];
/// Groups whose commands take `-R`. Their writes must spell out the repository.
const REPO_GROUPS: &[&str] = &[
    "pr", "issue", "release", "run", "workflow", "label", "variable", "secret", "cache",
];

impl Guard<'_> {
    pub fn check_gh(&mut self, w: &[Arg]) {
        let group = w.get(1).map_or("", Arg::as_str);
        let verb = w.get(2).map_or("", Arg::as_str);
        if group == "api" {
            self.check_gh_api(&w[2..]);
            return;
        }
        if READ_COMMANDS.contains(&group)
            || (READ_VERBS.contains(&verb) && !SECRET_GROUPS.contains(&group))
        {
            return;
        }
        self.github_write = true;
        let name = format!("gh {group} {verb}");
        let name = name.trim_end();

        let (mut repos, mut urls) = (Vec::new(), Vec::new());
        for (i, a) in w.iter().enumerate() {
            let t = a.as_str();
            if t == "-R" || t == "--repo" {
                repos.push(w.get(i + 1).cloned().unwrap_or(Arg(String::new())));
            } else if let Some(r) = t.strip_prefix("--repo=").or_else(|| t.strip_prefix("-R")) {
                repos.push(Arg(r.into()));
            } else if ["http://", "https://", "ssh://", "git@"]
                .iter()
                .any(|p| t.starts_with(p))
            {
                // A URL argument picks the repository itself (gh pr comment <url>).
                urls.push(a);
            }
        }
        if repos.is_empty() {
            if REPO_GROUPS.contains(&group) {
                // Blocked rather than asked, so that Claude adds -R instead of the user being asked.
                self.block(format!("`{name}` must name its repository with a literal `-R owner/repo` instead of relying on the current directory. Write the literal string in every call, even when calling `gh` many times: a variable or command substitution in `-R` cannot be checked and asks the user."));
            } else {
                self.ask(format!("`{name}` needs the user's confirmation."));
            }
            return;
        }
        for r in repos {
            if r.dynamic() {
                self.ask(format!("`{name}` on `{r}` needs the user's confirmation (write `-R owner/repo` as a literal string so that it can be checked)."));
            } else if !self.cfg.repo_allowed(r.as_str()) {
                self.ask(format!(
                    "`{name}` on `{r}` needs the user's confirmation (not an allowed repository)."
                ));
            }
        }
        for u in urls {
            if u.dynamic() || !url_repo(u.as_str()).is_some_and(|r| self.cfg.repo_allowed(&r)) {
                self.ask(format!(
                    "`{name}` with `{u}` needs the user's confirmation (not an allowed repository)."
                ));
            }
        }
    }

    /// Lets GET and HEAD requests through. Every write, and graphql, asks. `args` are the
    /// words after `gh api`.
    fn check_gh_api(&mut self, args: &[Arg]) {
        let (mut method, mut body) = (None, false);
        for (i, a) in args.iter().enumerate() {
            let t = a.as_str();
            if t == "-X" || t == "--method" {
                method = args.get(i + 1).cloned();
            } else if let Some(m) = t.strip_prefix("--method=").or_else(|| t.strip_prefix("-X")) {
                method = Some(Arg(m.trim_start_matches('=').into()));
            } else if ["-f", "-F", "--raw-field", "--field", "--input"]
                .iter()
                .any(|f| t.starts_with(f))
            {
                body = true;
            }
        }
        if args.iter().any(|a| *a == "graphql") {
            self.github_write = true;
            self.ask("`gh api graphql` needs the user's confirmation.");
            return;
        }
        let method = method.unwrap_or(Arg(if body { "POST" } else { "GET" }.into()));
        if method.dynamic() {
            self.ask(
                "`gh api` with a method only known at run time needs the user's confirmation.",
            );
        } else if !["GET", "HEAD"].contains(&method.as_str().to_uppercase().as_str()) {
            self.github_write = true;
            self.ask(format!(
                "`gh api -X {}` needs the user's confirmation.",
                method.as_str().to_uppercase()
            ));
        }
    }
}
