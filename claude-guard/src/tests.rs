use std::collections::HashMap;
use std::path::Path;
use std::process::Command;

use tempfile::TempDir;

use crate::config::Config;
use crate::guard::check;

const BLOCK: &str = "block";
const ASK: &str = "ask";
const ALLOW: &str = "allow";

/// owner/public is allowed here, and Owner/Private and an aliased URL in testdata/allowed-repos.
fn config() -> Config {
    let file = Path::new(env!("CARGO_MANIFEST_DIR")).join("testdata/allowed-repos");
    let json = serde_json::json!({ "allowedRepos": ["owner/public"], "allowedReposFile": file });
    Config::parse(&json.to_string()).unwrap()
}

fn decide(cfg: &Config, tool: &str, field: &str, value: &str, cwd: &str) -> (&'static str, String) {
    let input = serde_json::json!({"tool_name": tool, "cwd": cwd, "tool_input": {field: value}});
    let v = check(cfg, &input.to_string()).unwrap();
    if !v.blocks.is_empty() {
        (BLOCK, v.blocks.into_iter().collect::<Vec<_>>().join("; "))
    } else if !v.asks.is_empty() {
        (ASK, v.asks.into_iter().collect::<Vec<_>>().join("; "))
    } else {
        (ALLOW, String::new())
    }
}

/// git repositories with remotes, by name, for the cwd of git push cases.
fn repos(dir: &TempDir) -> HashMap<&'static str, String> {
    let setup: &[(&str, &[&[&str]])] = &[
        (
            "allowed",
            &[
                &["remote", "add", "origin", "git@github.com:owner/public.git"],
                &[
                    "remote",
                    "add",
                    "backup",
                    "https://github.com/Owner/Private",
                ],
            ],
        ),
        (
            "alias",
            &[
                &[
                    "remote",
                    "add",
                    "origin",
                    "git@github.com.private:owner/aliased.git",
                ],
                &[
                    "remote",
                    "add",
                    "other",
                    "git@github.com.private:owner/public.git",
                ],
            ],
        ),
        (
            "mixed",
            &[
                &[
                    "remote",
                    "add",
                    "origin",
                    "https://github.com/owner/public.git",
                ],
                &[
                    "remote",
                    "add",
                    "upstream",
                    "https://github.com/other/repo.git",
                ],
            ],
        ),
        (
            "rewritten",
            &[
                &["remote", "add", "origin", "git@github.com:owner/public.git"],
                &[
                    "config",
                    "remote.origin.pushurl",
                    "git@github.com:other/repo.git",
                ],
            ],
        ),
        ("none", &[]),
    ];
    let mut out = HashMap::new();
    for (name, cmds) in setup {
        let repo = dir.path().join(name).to_string_lossy().into_owned();
        let init: &[&str] = &["init", "-q", &repo];
        for args in std::iter::once(init).chain(cmds.iter().copied()) {
            let mut c = Command::new("git");
            if args[0] != "init" {
                c.args(["-C", &repo]);
            }
            let res = c.args(args).output().unwrap();
            assert!(
                res.status.success(),
                "git {args:?}: {}",
                String::from_utf8_lossy(&res.stderr)
            );
        }
        out.insert(*name, repo);
    }
    out
}

#[test]
fn bash() {
    // The guard runs git with the environment it gets; keep the user's git config out. HOME is
    // where the repositories are, for `cd ~/allowed`.
    // SAFETY: the only test that runs processes, and nothing else reads these variables.
    let dir = TempDir::new().unwrap();
    unsafe {
        std::env::set_var("HOME", dir.path());
        std::env::set_var("GIT_CONFIG_NOSYSTEM", "1");
        std::env::set_var("GIT_CONFIG_GLOBAL", "/dev/null");
    }
    let cfg = config();
    let repos = repos(&dir);
    let mut failed = Vec::new();
    for (want, repo, cmd) in BASH_CASES {
        // {name} in a case stands for the absolute path of the repository.
        let mut cmd = cmd.to_string();
        for (name, path) in &repos {
            cmd = cmd.replace(&format!("{{{name}}}"), path);
        }
        let cwd = repos.get(repo).map_or("", String::as_str);
        let (got, why) = decide(&cfg, "Bash", "command", &cmd, cwd);
        if got != *want {
            failed.push(format!(
                "want {want}, got {got} ({why}): {cmd} (repo {repo:?})"
            ));
        }
    }
    assert!(failed.is_empty(), "\n{}", failed.join("\n"));
}

#[test]
fn other_tools() {
    let (got, _) = decide(&config(), "Read", "file_path", "/work/.env", "");
    assert_eq!(got, ALLOW);
}

#[test]
fn bad_input() {
    assert!(check(&config(), "not json").is_err());
    assert!(Config::parse(r#"{"allowedRepos": [], "paths": {}}"#).is_err());
}

/// Cases for Bash commands. The repo is the cwd, a name of `repos`; "" leaves it unknown.
const BASH_CASES: &[(&str, &str, &str)] = &[
    // gh and git push wherever bash would run them.
    (ASK, "", "gh repo create x --private"),
    (ASK, "", "ls; gh repo create x"),
    (ASK, "", "echo hi | gh repo create x"),
    (ASK, "", "(gh repo create x)"),
    (ASK, "", "if true; then gh repo create x; fi"),
    (ASK, "", "echo $(gh repo create x)"),
    (ASK, "", "echo `gh repo create x`"),
    (ASK, "", "diff <(gh repo create x) b"),
    (ASK, "", "cat <<EOF\n$(gh repo create x)\nEOF"),
    (ASK, "", "FOO=1 env timeout 5 /usr/bin/gh repo create x"),
    (ASK, "", r#"bash -lc "gh repo create x""#),
    (ASK, "", "nix-shell -p hello --run 'git push'"),
    (BLOCK, "", r#"bash -c "$CMD""#),
    (BLOCK, "", r#"echo "unterminated; gh repo create x"#),
    (ASK, "", "nix develop -c gh repo create x"),
    (BLOCK, "", "nix develop -c gh pr comment 1 -b x"),
    (ALLOW, "", "nix develop -c gh pr view 1"),
    // Words that are only data.
    (ALLOW, "", "grep -rn 'git push' ."),
    (ALLOW, "", "echo gh repo create x"),
    (ALLOW, "", r#"git commit -m "git push is guarded""#),
    (ALLOW, "", "cat <<'EOF'\n$(gh repo create x)\nEOF"),
    (ALLOW, "", "[[ -f x ]] && echo y"),
    // gh api: GET and HEAD go through.
    (ASK, "", "gh api repos/o/r/pulls -f title=t -f head=a"),
    (ASK, "", "gh api repos/o/r/issues --raw-field=title=t"),
    (ASK, "", "gh api repos/o/r/issues --input body.json"),
    (ASK, "", "gh api -X POST repos/o/r/issues"),
    (ASK, "", "gh api --method=DELETE repos/o/r"),
    (ASK, "", "gh api -XPATCH repos/o/r"),
    (BLOCK, "", r#"gh api -X "$M" repos/owner/public/issues"#),
    (
        ASK,
        "",
        "gh api graphql -f query='query { viewer { login } }'",
    ),
    (
        ALLOW,
        "",
        r#"gh api --paginate repos/o/r/issues --jq ".[].title""#,
    ),
    (ALLOW, "", "gh api -X GET search/issues -f q=repo:o/r"),
    (ALLOW, "", "gh api --method get search/code -F q=x"),
    (ALLOW, "", "gh api -X HEAD repos/other/repo"),
    (ALLOW, "", "gh api user"),
    // gh api: the listed writes go through for the allowed repositories.
    (
        ALLOW,
        "",
        "gh api -X POST repos/owner/public/milestones -f title=v1",
    ),
    (
        ALLOW,
        "",
        "gh api --method POST /repos/Owner/Private/milestones -f title=v1",
    ),
    (
        ALLOW,
        "",
        "gh api repos/owner/public/milestones -f title=v1",
    ),
    (
        ALLOW,
        "",
        "gh api -iXPATCH repos/owner/public/milestones/3 -f state=closed",
    ),
    (
        ALLOW,
        "",
        "gh api -X=POST repos/owner/public/issues/1/sub_issues -F sub_issue_id=9",
    ),
    (
        ALLOW,
        "",
        "gh api repos/owner/public/issues/1/dependencies/blocked_by -F issue_id=\"$id\"",
    ),
    (
        ALLOW,
        "",
        "gh api repos/owner/public/pulls/1/comments/2/replies -f body=x",
    ),
    (
        ALLOW,
        "",
        "gh api repos/owner/public/pulls/1/comments -f body=x",
    ),
    (
        ALLOW,
        "",
        "gh api -H 'Accept: application/vnd.github+json' repos/owner/public/pulls/1/reviews --input r.json",
    ),
    (
        ALLOW,
        "",
        "gh api -X PATCH repos/owner/public/issues/comments/9 -f body=x",
    ),
    (
        ALLOW,
        "",
        "gh api -X PATCH repos/owner/public/pulls/comments/9 -f body=x",
    ),
    (
        ALLOW,
        "",
        "gh api repos/owner/public/issues/1/reactions -f content=eyes",
    ),
    (
        ALLOW,
        "",
        "gh api repos/owner/public/issues/comments/9/reactions -f content=eyes",
    ),
    (
        ALLOW,
        "",
        "gh api repos/owner/public/pulls/comments/9/reactions -f content=eyes",
    ),
    (ALLOW, "", "gh api repos/o/r/issues --jq graphql"),
    (
        ASK,
        "",
        "GH_HOST=ghe.example.com gh api repos/owner/public/milestones -f title=v1",
    ),
    (ASK, "", "gh api repos/other/repo/milestones -f title=v1"),
    (
        BLOCK,
        "",
        "gh api 'repos/{owner}/{repo}/milestones' -f title=v1",
    ),
    (BLOCK, "", "gh api \"repos/$repo/milestones\" -f title=v1"),
    (
        BLOCK,
        "",
        "gh api \"repos/owner/public/issues/$n/sub_issues\" -F sub_issue_id=9",
    ),
    (ASK, "", "gh api -X DELETE repos/owner/public/milestones/3"),
    (
        ASK,
        "",
        "gh api -X DELETE repos/owner/public/issues/comments/9",
    ),
    (
        ASK,
        "",
        "gh api repos/owner/public/git/refs -f ref=refs/heads/x -f sha=y",
    ),
    (
        ASK,
        "",
        "gh api -X PUT repos/owner/public/contents/a -f message=x",
    ),
    (
        ASK,
        "",
        "gh api -X PATCH repos/owner/public -F has_wiki=false",
    ),
    (
        ASK,
        "",
        "gh api repos/owner/public/milestones/../git/refs -f ref=x",
    ),
    (
        ASK,
        "",
        "gh api -X POST https://api.github.com/repos/owner/public/milestones -f title=v1",
    ),
    (
        ASK,
        "",
        "gh api --hostname ghe.example.com repos/owner/public/milestones -f title=v1",
    ),
    (
        ASK,
        "",
        "gh api -H 'X-HTTP-Method-Override: DELETE' -X POST repos/owner/public/issues/comments/9/reactions",
    ),
    (
        ASK,
        "",
        "gh api -X POST repos/owner/public/milestones repos/other/repo/milestones",
    ),
    (ASK, "", "gh api -iX DELETE repos/owner/public"),
    (ASK, "", "gh api -X DELETE repos/owner/public --jq -XGET"),
    (ASK, "", "gh api -X GET repos/owner/public -X DELETE"),
    (ASK, "", "gh api --unknown repos/owner/public"),
    (
        BLOCK,
        "",
        "gh api -X DELETE \"repos/owner/public/milestones/$n\"",
    ),
    // Reads go through.
    (ALLOW, "", "gh pr view 1"),
    (ALLOW, "", "gh pr list --state open"),
    (ALLOW, "", "gh issue view 1 -R other/repo"),
    (ALLOW, "", "gh run watch 1"),
    (ALLOW, "", "gh search issues --repo other/repo x"),
    (ALLOW, "", "gh --version"),
    (ASK, "", "gh auth status --show-token"),
    (ASK, "", "gh auth token"),
    (ASK, "", "gh"),
    // Writes need -R, and go through for allowed repositories.
    (BLOCK, "", "gh pr create --fill"),
    (BLOCK, "", "gh issue comment 1 --body x"),
    (BLOCK, "", "GH_REPO=owner/public gh pr create --fill"),
    (ASK, "", "gh repo edit --description x"),
    (ALLOW, "", "gh pr create --fill -R owner/public"),
    (ALLOW, "", "gh pr merge 1 -R owner/public"),
    (
        ALLOW,
        "",
        "gh issue edit 3 --repo=Owner/Private --add-label bug",
    ),
    (ALLOW, "", "gh issue create -Rowner/public -t t -b b"),
    (
        ALLOW,
        "",
        "gh pr comment https://github.com/owner/public/pull/1 -R owner/public -b x",
    ),
    (ASK, "", "gh pr create --fill -R other/repo"),
    (
        ASK,
        "",
        "gh pr create --fill -R ghe.example.com/owner/public",
    ),
    (ASK, "", "gh pr create -R owner/public -R other/repo"),
    (
        ASK,
        "",
        "gh pr comment https://github.com/other/repo/pull/1 -R owner/public -b x",
    ),
    (
        ASK,
        "",
        "GH_HOST=ghe.example.com gh pr create -R owner/public",
    ),
    (BLOCK, "", r#"gh pr create -R "$repo""#),
    (BLOCK, "", "gh repo create x && gh pr create --fill"),
    (BLOCK, "", r#"gh repo "$verb" x"#),
    (BLOCK, "", r#"gh "$group" create x"#),
    (ALLOW, "", r#"gh pr view "$n""#),
    (
        BLOCK,
        "",
        r#"gh pr comment "https://github.com/$repo/pull/1" -R owner/public -b x"#,
    ),
    // git push resolves its remotes in the cwd the hook receives.
    (ALLOW, "allowed", "git push"),
    (ALLOW, "allowed", "git push -u origin feature"),
    (ALLOW, "allowed", "git push backup HEAD:refs/heads/x"),
    (ALLOW, "allowed", "git push -o ci.skip origin main"),
    (
        ALLOW,
        "allowed",
        "git push git@github.com:owner/public.git main",
    ),
    (
        ALLOW,
        "allowed",
        "git add . && git commit -C HEAD && git push",
    ),
    (ALLOW, "allowed", "git push --force-with-lease"),
    (
        ALLOW,
        "allowed",
        "git push --force-with-lease=main:abc origin main",
    ),
    (ALLOW, "allowed", "git push 2>&1 | tail -5"),
    (ALLOW, "allowed", "nix develop -c git push"),
    (ASK, "allowed", "git push --force origin main"),
    (ASK, "allowed", "git push -uf origin main"),
    (ASK, "allowed", "git push origin +main"),
    (ASK, "allowed", "git push origin :old"),
    (ASK, "allowed", "git push --delete origin old"),
    (ASK, "allowed", "git push --mirror"),
    (
        ASK,
        "allowed",
        "git push --repo=https://github.com/other/repo",
    ),
    (
        ASK,
        "allowed",
        "git push https://github.com/other/repo main",
    ),
    (BLOCK, "allowed", "git push nosuchremote main"),
    (BLOCK, "allowed", r#"git push "$remote""#),
    (
        ASK,
        "allowed",
        "git -c remote.origin.pushurl=https://github.com/other/repo push",
    ),
    // A remote URL listed as is, for SSH host aliases: only the exact URL goes through.
    (ALLOW, "alias", "git push origin main"),
    (
        ALLOW,
        "alias",
        "git push git@GitHub.com.private:Owner/Aliased.git main",
    ),
    (ASK, "alias", "git push other main"),
    (
        ASK,
        "alias",
        "git push git@github.com.private:owner/aliased main",
    ),
    // owner/repo itself is a local path for git push, not an entry to match as is.
    (ASK, "allowed", "git push owner/public main"),
    (ASK, "mixed", "git push"),
    (ALLOW, "mixed", "git push origin main"),
    (ASK, "mixed", "git push upstream main"),
    (ASK, "rewritten", "git push origin main"),
    (BLOCK, "none", "git push"),
    (ASK, "", "git push origin main"),
    (BLOCK, "allowed", r#"git push origin "$branch""#),
    (BLOCK, "allowed", r#"git push origin "+$branch""#),
    // Every way of writing it also pushes from the cwd, so a block would leave Claude stuck.
    (ASK, "none", "cd {allowed} && git push"),
    // cd and -C to an absolute path: the push must be allowed in the cwd and every place they
    // reach, since the guard does not follow the order of commands or a failing cd.
    (ALLOW, "allowed", "cd {allowed} && git push"),
    (ALLOW, "allowed", "cd -P -- {allowed}; git push origin main"),
    (ALLOW, "allowed", "(cd {allowed} && git push)"),
    (ALLOW, "allowed", r#"bash -c "cd {allowed} && git push""#),
    (ALLOW, "allowed", "git -C {allowed} push"),
    (ALLOW, "allowed", "env -C {allowed} git push"),
    (
        ALLOW,
        "allowed",
        "for b in a b; do cd {allowed} && git push; done",
    ),
    (
        ALLOW,
        "allowed",
        "cd {allowed} && git status && cd {allowed} && git push",
    ),
    (ALLOW, "allowed", "cd ~/allowed && git push"),
    (ALLOW, "mixed", "cd {allowed} && git push origin main"),
    (ALLOW, "allowed", "cd ../other && git status"),
    (ASK, "mixed", "cd {allowed} && git push"),
    (ASK, "allowed", "cd {mixed} && git push"),
    (ASK, "allowed", "cd {allowed} && cd {mixed} && git push"),
    (ASK, "allowed", "git -C {mixed} push"),
    (ASK, "allowed", "env -C {mixed} git push"),
    (ASK, "allowed", "env --chdir={mixed} git push"),
    (ASK, "allowed", r#"bash -c "cd {mixed} && git push""#),
    (BLOCK, "allowed", "cd {none} && git push"),
    (ASK, "allowed", "cd ~/mixed && git push"),
    // Directory changes the guard does not follow.
    (BLOCK, "allowed", "cd ../allowed && git push"),
    (BLOCK, "allowed", "cd {allowed}/../mixed && git push"),
    (BLOCK, "allowed", "git -C ../allowed push"),
    (BLOCK, "allowed", r#"cd "$dir" && git push"#),
    (
        BLOCK,
        "allowed",
        r#"cd "$(git rev-parse --show-toplevel)" && git push"#,
    ),
    (BLOCK, "allowed", "cd && git push"),
    (BLOCK, "allowed", "cd - && git push"),
    (BLOCK, "allowed", "cd ~other/x && git push"),
    (BLOCK, "allowed", "cd a b && git push"),
    (BLOCK, "allowed", "pushd {allowed} && git push"),
    (BLOCK, "allowed", "direnv exec {allowed} git push"),
    (BLOCK, "allowed", r#"git -C "$d" push"#),
    (ASK, "allowed", "git -c x=y -C {allowed} push"),
    // A variable assigned once to a literal is judged like its value.
    (ALLOW, "allowed", r#"W={allowed}; cd "$W" && git push"#),
    (
        ALLOW,
        "allowed",
        "W={allowed}\ngit -C $W add .\ngit -C ${W} push",
    ),
    (ALLOW, "allowed", "W={allowed} && cd $W && git push"),
    (
        ALLOW,
        "allowed",
        "cd /tmp && W={allowed} && git -C $W status",
    ),
    (ALLOW, "allowed", "W=~/allowed; cd $W && git push"),
    (ALLOW, "allowed", r#"D=~; W="$D/allowed"; git -C "$W" push"#),
    (ALLOW, "allowed", "export W={allowed}; cd $W && git push"),
    (
        ALLOW,
        "allowed",
        "W={allowed}; for i in 1 2; do git -C $W push; done",
    ),
    (
        ALLOW,
        "allowed",
        "W={allowed}; (cd $W && git push) | tail -5",
    ),
    (
        ALLOW,
        "allowed",
        r#"W={allowed}; bash -c "cd $W && git push""#,
    ),
    (ALLOW, "allowed", "bash -c 'W={allowed}; cd $W && git push'"),
    (ALLOW, "allowed", "W={allowed}; cd $W || exit 1; git push"),
    (ALLOW, "", r#"R=owner/public; gh pr create --fill -R "$R""#),
    (
        ALLOW,
        "",
        r#"body=x; R=owner/public; gh api "repos/$R/issues/1/reactions" -f body="$body""#,
    ),
    (ASK, "allowed", "W={mixed}; cd $W && git push"),
    (BLOCK, "allowed", "W={allowed}; cd $W/../mixed && git push"),
    (BLOCK, "allowed", "W=../allowed; cd $W && git push"),
    (ASK, "", "R=other/repo; gh pr create --fill -R $R"),
    (ASK, "", "C='gh repo'; G=gh; $G repo create x"),
    // Set more than once, in whatever way.
    (
        BLOCK,
        "allowed",
        "W={allowed}; W={mixed}; cd $W && git push",
    ),
    (BLOCK, "allowed", "W={allowed}; cd $W; W={mixed}; git push"),
    (BLOCK, "allowed", "W={allowed}; W+=/x; cd $W && git push"),
    (
        BLOCK,
        "allowed",
        "W={allowed}; read -r W < f; cd $W && git push",
    ),
    (
        BLOCK,
        "allowed",
        "W={allowed}; for W in a b; do cd $W && git push; done",
    ),
    (BLOCK, "allowed", "W={allowed}; unset W; cd $W && git push"),
    (
        BLOCK,
        "allowed",
        "W={allowed}; export W={mixed}; cd $W && git push",
    ),
    (
        BLOCK,
        "allowed",
        "W={allowed}; printf -v W x; cd $W && git push",
    ),
    (
        BLOCK,
        "allowed",
        "W={allowed}; source ./env; cd $W && git push",
    ),
    (BLOCK, "allowed", "W={allowed}; ((W++)); cd $W && git push"),
    // Not certain to have run, or not in this shell.
    (BLOCK, "allowed", "cd $W && git push; W={allowed}"),
    (BLOCK, "allowed", "W={allowed} cd $W && git push"),
    (
        BLOCK,
        "allowed",
        "if x; then W={allowed}; fi; cd $W && git push",
    ),
    (BLOCK, "allowed", "x && W={allowed}; cd $W && git push"),
    (BLOCK, "allowed", "x || W={allowed} && cd $W && git push"),
    (BLOCK, "allowed", "(W={allowed}); cd $W && git push"),
    (BLOCK, "allowed", "W={allowed} & cd $W && git push"),
    (BLOCK, "allowed", "W={allowed} | cat; cd $W && git push"),
    (BLOCK, "allowed", "W={allowed}; bash -c 'cd $W && git push'"),
    // Values and expansions that are not the literal.
    (BLOCK, "allowed", "W=$(pwd); cd $W && git push"),
    (BLOCK, "allowed", "W='{allowed} x'; cd $W && git push"),
    (BLOCK, "allowed", "W={allowed}; cd ${W%/*} && git push"),
    (BLOCK, "allowed", "PWD={allowed}; cd $PWD && git push"),
    (BLOCK, "", "W=; gh pr create --fill -R $W"),
];
