//! gh: writes go through only for the allowed repositories, and only where the repository is
//! spelled out rather than taken from the current directory.

use std::sync::LazyLock;

use regex::Regex;

use crate::guard::Guard;
use crate::shell::Arg;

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

/// The writes of `gh api` that go through for the allowed repositories: what gh has no command
/// for (or only a partial one) and can be undone. The path is what follows repos/owner/repo/.
/// Leave out what gets around the checks on `git push` (git/refs, contents).
static API_WRITES: LazyLock<Vec<(&str, Regex)>> = LazyLock::new(|| {
    [
        ("POST", r"milestones"),
        ("PATCH", r"milestones/\d+"),
        ("POST", r"issues/\d+/sub_issues"),
        ("POST", r"issues/\d+/dependencies/blocked_by"),
        ("POST", r"pulls/\d+/(comments|reviews)"),
        ("POST", r"pulls/\d+/comments/\d+/replies"),
        ("PATCH", r"(issues|pulls)/comments/\d+"),
        ("POST", r"issues/\d+/reactions"),
        ("POST", r"(issues|pulls)/comments/\d+/reactions"),
    ]
    .map(|(method, path)| (method, Regex::new(&format!("^(?:{path})$")).unwrap()))
    .into()
});

static API_PATH: LazyLock<Regex> =
    LazyLock::new(|| Regex::new(r"^/?repos/([^/]+/[^/]+)/(.+)$").unwrap());

/// Flags of `gh api` that take a value, with their short forms.
const API_VALUE_FLAGS: &[(&str, char)] = &[
    ("cache", '\0'),
    ("field", 'F'),
    ("header", 'H'),
    ("hostname", '\0'),
    ("input", '\0'),
    ("jq", 'q'),
    ("method", 'X'),
    ("preview", 'p'),
    ("raw-field", 'f'),
    ("template", 't'),
];
const API_BOOL_FLAGS: &[(&str, char)] = &[
    ("allow-escape-sequences", '\0'),
    ("help", 'h'),
    ("include", 'i'),
    ("paginate", '\0'),
    ("silent", '\0'),
    ("slurp", '\0'),
    ("verbose", '\0'),
];

/// The arguments of `gh api`, read the way gh reads them.
#[derive(Default)]
struct ApiCall {
    endpoints: Vec<Arg>,
    method: Option<Arg>,
    headers: Vec<Arg>,
    hostname: bool,
    /// Fields or --input, which make gh send POST unless told otherwise.
    body: bool,
}

impl ApiCall {
    /// None when there is a flag the guard does not know.
    fn parse(args: &[Arg]) -> Option<Self> {
        let mut call = Self::default();
        let mut args = args.iter();
        while let Some(a) = args.next() {
            let t = a.as_str();
            if t == "--" {
                call.endpoints.extend(args.by_ref().cloned());
            } else if let Some(long) = t.strip_prefix("--") {
                let (name, value) = match long.split_once('=') {
                    Some((n, v)) => (n, Some(Arg(v.into()))),
                    None => (long, None),
                };
                if let Some((name, _)) = API_VALUE_FLAGS.iter().find(|f| f.0 == name) {
                    call.set(name, value.or_else(|| args.next().cloned())?);
                } else if !API_BOOL_FLAGS.iter().any(|f| f.0 == name) {
                    return None;
                }
            } else if let Some(mut rest) = t.strip_prefix('-').filter(|r| !r.is_empty()) {
                // Short flags may share a word (-iX POST, -XPOST, -X=POST).
                while let Some(c) = rest.chars().next() {
                    rest = &rest[c.len_utf8()..];
                    if let Some((name, _)) = API_VALUE_FLAGS.iter().find(|f| f.1 == c) {
                        let value = if rest.is_empty() {
                            args.next()?.clone()
                        } else {
                            Arg(rest.strip_prefix('=').unwrap_or(rest).into())
                        };
                        call.set(name, value);
                        break;
                    } else if !API_BOOL_FLAGS.iter().any(|f| f.1 == c) {
                        return None;
                    } else if rest.starts_with('=') {
                        break;
                    }
                }
            } else {
                call.endpoints.push(a.clone());
            }
        }
        Some(call)
    }

    fn set(&mut self, flag: &str, value: Arg) {
        match flag {
            "method" => self.method = Some(value),
            "header" => self.headers.push(value),
            "hostname" => self.hostname = true,
            "field" | "raw-field" | "input" => self.body = true,
            _ => {}
        }
    }

    /// The repository, when `method` on the endpoint is one of API_WRITES.
    fn listed_write(&self, method: &str) -> Option<&str> {
        let [endpoint] = self.endpoints.as_slice() else {
            return None;
        };
        // Other headers may change the request (X-HTTP-Method-Override).
        let plain_headers = self.headers.iter().all(|h| {
            let name = h.as_str().split(':').next().unwrap_or("").trim();
            ["accept", "x-github-api-version"].contains(&name.to_lowercase().as_str())
        });
        if endpoint.dynamic() || self.hostname || !plain_headers {
            return None;
        }
        let m = API_PATH.captures(endpoint.as_str())?;
        let (repo, path) = (m.get(1)?.as_str(), m.get(2)?.as_str());
        API_WRITES
            .iter()
            .any(|(want, re)| *want == method && re.is_match(path))
            .then_some(repo)
    }
}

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
                self.block(format!("`{name}` must name its repository with a literal `-R owner/repo` instead of relying on the current directory. Write the literal string in every call, even when calling `gh` many times: a command substitution in `-R`, or a variable not assigned exactly once to a literal, cannot be checked and asks the user."));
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
            if u.dynamic() || !self.cfg.url_allowed(u.as_str()) {
                self.ask(format!(
                    "`{name}` with `{u}` needs the user's confirmation (not an allowed repository)."
                ));
            }
        }
    }

    /// Lets GET and HEAD requests through, and API_WRITES on the allowed repositories. Every
    /// other write, and graphql, asks. `args` are the words after `gh api`.
    fn check_gh_api(&mut self, args: &[Arg]) {
        let Some(call) = ApiCall::parse(args) else {
            self.github_write = true;
            self.ask("`gh api` with flags the guard cannot read needs the user's confirmation.");
            return;
        };
        if call.endpoints.iter().any(|a| *a == "graphql") {
            self.github_write = true;
            self.ask("`gh api graphql` needs the user's confirmation.");
            return;
        }
        let default = Arg(if call.body { "POST" } else { "GET" }.into());
        let method = call.method.as_ref().unwrap_or(&default);
        if method.dynamic() {
            self.github_write = true;
            self.ask(
                "`gh api` with a method only known at run time needs the user's confirmation.",
            );
            return;
        }
        let method = method.as_str().to_uppercase();
        if ["GET", "HEAD"].contains(&method.as_str()) {
            return;
        }
        self.github_write = true;
        match call.listed_write(&method) {
            Some(repo) if self.cfg.repo_allowed(repo) => {}
            Some(repo) => self.ask(format!(
                "`gh api -X {method}` on `{repo}` needs the user's confirmation (not an allowed repository)."
            )),
            None => self.ask(format!(
                "`gh api -X {method}` needs the user's confirmation (only some endpoints go through, with the whole path written as a literal `repos/owner/repo/...`)."
            )),
        }
    }
}
