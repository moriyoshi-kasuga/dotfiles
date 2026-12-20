package main

import (
	"encoding/json"
	"os"
	"os/exec"
	"path/filepath"
	"strings"
	"testing"
)

const (
	block = "block"
	ask   = "ask"
	allow = "allow"
)

// testdata/config.json has the lists of modules/dev/claude-code/guard.nix, with owner/public
// allowed there and Owner/Private in testdata/allowed-repos.
func testConfig(t *testing.T) *Config {
	t.Helper()
	cfg, err := loadConfig("testdata/config.json")
	if err != nil {
		t.Fatal(err)
	}
	return cfg
}

// testRepos creates git repositories with remotes, by name, for the cwd of git push cases.
func testRepos(t *testing.T) map[string]string {
	t.Helper()
	t.Setenv("HOME", t.TempDir())
	t.Setenv("GIT_CONFIG_NOSYSTEM", "1")
	t.Setenv("GIT_CONFIG_GLOBAL", os.DevNull)
	dir := t.TempDir()
	repos := map[string]string{}
	setup := map[string][][]string{
		"allowed": {
			{"remote", "add", "origin", "git@github.com:owner/public.git"},
			{"remote", "add", "backup", "https://github.com/Owner/Private"},
		},
		"mixed": {
			{"remote", "add", "origin", "https://github.com/owner/public.git"},
			{"remote", "add", "upstream", "https://github.com/other/repo.git"},
		},
		"rewritten": {
			{"remote", "add", "origin", "git@github.com:owner/public.git"},
			{"config", "remote.origin.pushurl", "git@github.com:other/repo.git"},
		},
		"none": {},
	}
	for name, cmds := range setup {
		repo := filepath.Join(dir, name)
		for _, args := range append([][]string{{"init", "-q", repo}}, cmds...) {
			if args[0] != "init" {
				args = append([]string{"-C", repo}, args...)
			}
			if out, err := exec.Command("git", args...).CombinedOutput(); err != nil {
				t.Fatalf("git %v: %v\n%s", args, err, out)
			}
		}
		repos[name] = repo
	}
	return repos
}

// decide runs the guard on one tool call and returns block, ask or allow, with the reasons.
func decide(t *testing.T, cfg *Config, tool, field, value, cwd string) (string, string) {
	t.Helper()
	input, _ := json.Marshal(map[string]any{
		"tool_name":  tool,
		"cwd":        cwd,
		"tool_input": map[string]string{field: value},
	})
	v, err := check(cfg, input)
	if err != nil {
		t.Fatal(err)
	}
	switch {
	case len(v.blocks) > 0:
		return block, strings.Join(v.blocks, "; ")
	case len(v.asks) > 0:
		return ask, strings.Join(v.asks, "; ")
	}
	return allow, ""
}

func TestBash(t *testing.T) {
	cfg := testConfig(t)
	repos := testRepos(t)
	for _, c := range bashCases {
		got, why := decide(t, cfg, "Bash", "command", c.cmd, repos[c.repo])
		if got != c.want {
			t.Errorf("want %s, got %s (%s): %s (repo %q)", c.want, got, why, c.cmd, c.repo)
		}
	}
}

func TestTools(t *testing.T) {
	cfg := testConfig(t)
	for _, c := range []struct{ want, tool, field, value string }{
		{block, "Read", "file_path", "/work/app/.env"},
		{block, "Read", "file_path", "/work/app/.env.production"},
		{allow, "Read", "file_path", "/work/app/.envrc"},
		{block, "Edit", "file_path", "/work/app/.env"},
		{block, "Write", "file_path", "/work/app/.env.local"},
		{allow, "Write", "file_path", "/work/app/main.rs"},
		{block, "NotebookEdit", "notebook_path", "/work/.env"},
		{block, "Grep", "path", "/work/app/.env"},
		{allow, "Grep", "path", "/work/app"},
		{block, "Grep", "glob", ".env"},
		{allow, "Grep", "glob", "*.nix"},
		{block, "Glob", "path", "/work/app/.env"},
	} {
		if got, why := decide(t, cfg, c.tool, c.field, c.value, ""); got != c.want {
			t.Errorf("want %s, got %s (%s): %s %s", c.want, got, why, c.tool, c.value)
		}
	}
}

func TestRun(t *testing.T) {
	for _, c := range []struct {
		input    string
		code     int
		out, err string
	}{
		{`{"tool_name":"Bash","tool_input":{"command":"ls"}}`, 0, "", ""},
		{`{"tool_name":"Bash","tool_input":{"command":"gh repo create x"}}`, 0, `"permissionDecision":"ask"`, ""},
		{`{"tool_name":"Bash","tool_input":{"command":"sudo ls"}}`, 2, "", "BLOCKED: `sudo` is not allowed."},
		{`not json`, 2, "", "BLOCKED: the guard itself failed"},
	} {
		var out, errOut strings.Builder
		code := run([]string{"--config", "testdata/config.json"}, strings.NewReader(c.input), &out, &errOut)
		if code != c.code || !strings.Contains(out.String(), c.out) || !strings.Contains(errOut.String(), c.err) {
			t.Errorf("%s: got %d, %q, %q", c.input, code, out.String(), errOut.String())
		}
	}
	var errOut strings.Builder
	if code := run(nil, strings.NewReader("{}"), &strings.Builder{}, &errOut); code != 2 {
		t.Errorf("without --config: got %d, %q", code, errOut.String())
	}
}

func TestCheckConfig(t *testing.T) {
	var errOut strings.Builder
	if code := run([]string{"--check-config", "--config", "testdata/config.json"}, nil, &strings.Builder{}, &errOut); code != 0 {
		t.Errorf("testdata/config.json: %s", errOut.String())
	}
	cfg := testConfig(t)
	cfg.GitHub.AllowedRepos = append(cfg.GitHub.AllowedRepos, "not-a-repo")
	cfg.GH.Reads = append(cfg.GH.Reads, "gh pr create", "gh api", "git status")
	cfg.Commands.Runners = append(cfg.Commands.Runners, "sudo")
	got := strings.Join(cfg.problems(), "\n")
	for _, want := range []string{
		`"not-a-repo" is not owner/repo`,
		`gh.repoWrites: "gh pr create" is also in gh.reads`,
		"gh.reads: `gh api` is judged by the guard itself",
		`gh.reads: "git status" is not a gh subcommand`,
		`commands.runners: "sudo" is also in commands.denied`,
	} {
		if !strings.Contains(got, want) {
			t.Errorf("problems do not mention %s:\n%s", want, got)
		}
	}
}

// Cases for Bash commands. The repo is the cwd, one of testRepos; "" leaves the cwd unknown.
var bashCases = []struct{ want, repo, cmd string }{
	// Guarded commands wherever bash would run them.
	{block, "", `sudo ls`},
	{block, "", `cd /tmp && sudo ls`},
	{block, "", `ls; sudo ls`},
	{block, "", `echo hi | sudo tee /etc/hosts`},
	{block, "", `(sudo ls)`},
	{block, "", `if true; then sudo ls; fi`},
	{block, "", `echo $(sudo id)`},
	{block, "", `echo "$(sudo id)"`},
	{block, "", "echo `sudo id`"},
	{block, "", `diff <(sudo cat a) b`},
	{block, "", `cat <<EOF
$(sudo id)
EOF`},
	{block, "", `FOO=1 sudo ls`},
	{block, "", `env FOO=1 sudo ls`},
	{block, "", `timeout 5 sudo ls`},
	{block, "", `timeout -s KILL 5 sudo ls`},
	{block, "", `env -u FOO sudo ls`},
	{block, "", `xargs -n 1 sudo rm < list`},
	{block, "", `/usr/bin/sudo ls`},
	{block, "", `"sudo" ls`},
	{block, "", `s"ud"o ls`},
	{block, "", `command sudo ls`},
	{block, "", `nixos-rebuild switch --flake .`},
	{block, "", `nixos-rebuild boot --flake .`},
	{block, "", `darwin-rebuild switch --flake .`},
	{block, "", `nh os switch -u`},
	{block, "", `nh darwin switch`},
	{block, "", `cargo +nightly publish`},
	{block, "", `cargo release --execute`},
	{block, "", `pnpm -r publish`},
	{block, "", `docker compose -f x.yml push`},
	{block, "", `docker image push img`},
	{block, "", `su -c ls`},
	{block, "", `run0 ls`},
	{block, "", `pkexec ls`},
	{ask, "", `caffeinate -i git push`},
	{allow, "", `nh os build`},
	{allow, "", `nh darwin build`},

	// Scripts handed to a shell.
	{block, "", `bash -c "sudo ls"`},
	{block, "", `bash -lc "sudo ls"`},
	{block, "", `env -C /tmp bash -c "sudo ls"`},
	{block, "", `xargs -I{} sh -c "sudo rm {}"`},
	{block, "", `eval "sudo ls"`},
	{ask, "", `sh -c 'cd /tmp && git push'`},
	{ask, "", `nix-shell -p hello --run 'git push'`},
	{ask, "", `mise exec -c 'git push'`},
	{ask, "", `bash -c "$CMD"`},
	{ask, "", `eval "$CMD"`},
	{ask, "", `fish -c "if true; sudo ls; end"`},
	{ask, "", `echo "unterminated; sudo ls`},

	// Runners: the command after them is checked as well.
	{block, "", `, sudo ls`},
	{block, "", `nix run nixpkgs#cargo -- publish`},
	{block, "", `nix run .#packages.x86_64-linux.terraform -- apply`},
	{block, "", `mise exec node@24 -- npm publish`},
	{block, "", `pnpm exec sudo ls`},
	{block, "", `uvx terraform apply`},
	{ask, "", `nix develop -c git push`},
	{ask, "", `nix shell nixpkgs#hello --command git push`},
	{ask, "", `direnv exec . git push`},
	{ask, "", `mise x node@24 -- env FOO=1 git push`},
	{ask, "", `nix develop -c direnv exec . git push`},
	{ask, "", `nix develop -c bash -c "git push"`},
	{ask, "", `npx gh pr merge 1`},
	{ask, "", `pnpm exec git push --force`},
	{ask, "", `nix develop -c gh secret delete X`},
	{block, "", `nix develop -c gh pr comment 1 -b x`},
	{allow, "", `nix develop -c cargo test`},
	{allow, "", `nix run nixpkgs#hello`},
	{allow, "", `direnv exec . git status`},
	{allow, "", `mise exec -- node -v`},
	{allow, "", `, cowsay hi`},
	{allow, "", `npx prettier --write .`},
	{allow, "", `nix develop -c gh pr view 1`},

	// Guarded words that are only data.
	{allow, "", `ls -la`},
	{allow, "", `man sudo`},
	{allow, "", `rg sudo modules`},
	{allow, "", `grep -rn 'git push' .`},
	{allow, "", `echo git push`},
	{allow, "", `echo 'sudo ls'`},
	{allow, "", `command -v sudo`},
	{allow, "", `git commit -m "fix: x; sudo is blocked"`},
	{allow, "", `git commit -m "git push is guarded"`},
	{allow, "", `git commit -F - <<'EOF'
fix: x

  sudo keepTerminfo was the default
  git push later
EOF`},
	{allow, "", `cat <<'EOF'
sudo ls
EOF`},
	{allow, "", `nix eval .#x --apply 'x: x.security.sudo'`},
	{allow, "", `git log --grep=push`},
	{allow, "", `git status`},
	{allow, "", `find . -name "*.nix" -exec grep -l sudo {} +`},
	{allow, "", `[ -f x ] && echo y`},

	// Denied commands win over asked ones in the same call.
	{block, "", `git push && sudo ls`},
	{block, "", `sudo ls; gh pr create --fill`},
	{block, "", `bash -c "gh pr merge 1" && sudo ls`},

	// gh api: only GET and HEAD go through.
	{ask, "", `gh api repos/o/r/pulls -f title=t -f head=a -f base=main`},
	{ask, "", `gh api repos/o/r/issues --raw-field=title=t`},
	{ask, "", `gh api repos/o/r/issues --input body.json`},
	{ask, "", `gh api -X POST repos/o/r/issues`},
	{ask, "", `gh api --method=DELETE repos/o/r`},
	{ask, "", `gh api -XPATCH repos/o/r`},
	{ask, "", `gh api repos/owner/public/issues -f title=t`},
	{ask, "", `gh api -X "$M" repos/owner/public/issues`},
	{ask, "", `gh api -X DELETE repos/other/repo --jq graphql`},
	{ask, "", `gh api graphql -f query='query { viewer { login } }'`},
	{ask, "", `gh api repos/o/r/issues repos/o/r/pulls`},
	{allow, "", `gh api repos/o/r/pulls/1/comments`},
	{allow, "", `gh api --paginate repos/o/r/issues --jq ".[].title"`},
	{allow, "", `gh api -X GET search/issues -f q=repo:o/r`},
	{allow, "", `gh api --method get search/code -F q=x`},
	{allow, "", `gh api -X HEAD repos/other/repo`},
	{allow, "", `gh api user`},

	// Repository commands need -R, and go through for allowed repositories.
	{block, "", `gh pr create --fill`},
	{block, "", `gh issue comment 1 --body x`},
	{block, "", `GH_REPO=owner/public gh pr create --fill`},
	{block, "", `gh pr create --help`},
	{allow, "", `gh pr create --fill -R owner/public`},
	{allow, "", `gh pr comment 1 --repo owner/private --body "see https://example.com"`},
	{allow, "", `gh issue edit 3 --repo=Owner/Private --add-label bug`},
	{allow, "", `gh issue create -Rowner/public -t t -b b`},
	{allow, "", `gh pr review 2 -R owner/public --approve`},
	{allow, "", `gh pr comment https://github.com/owner/public/pull/1 -R owner/public -b x`},
	{allow, "", `gh workflow run ci.yml -R owner/public`},
	{ask, "", `gh pr new --fill -R o/r`},
	{ask, "", `gh pr create --fill -R other/repo`},
	{ask, "", `gh pr create --fill -R ghe.example.com/owner/public`},
	{ask, "", `gh pr create -R owner/public -R other/repo`},
	{ask, "", `gh pr comment https://github.com/other/repo/pull/1 -R owner/public -b x`},
	{ask, "", `GH_HOST=ghe.example.com gh pr create -R owner/public`},
	{ask, "", `gh pr create -R "$repo"`},

	// Other gh commands ask unless they are known reads.
	{ask, "", `gh pr merge 1 -R owner/public`},
	{ask, "", `gh repo create x --private`},
	{ask, "", `gh issue delete 1 -R owner/public --yes`},
	{ask, "", `gh release delete v1 -R owner/public`},
	{ask, "", `gh alias set co 'pr create'`},
	{ask, "", `gh auth token`},
	{ask, "", `gh auth status`},
	{ask, "", `gh newcommand do`},
	{ask, "", `gh co 1`},
	{ask, "", `gh`},
	{allow, "", `gh pr view 1`},
	{allow, "", `gh pr list --state open`},
	{allow, "", `gh issue view 1 -R owner/public`},
	{allow, "", `gh search issues --repo owner/public x`},

	// git push resolves its remotes in the cwd the hook receives.
	{allow, "allowed", `git push`},
	{allow, "allowed", `git push -u origin feature`},
	{allow, "allowed", `git push backup HEAD:refs/heads/x`},
	{allow, "allowed", `git push -o ci.skip origin main`},
	{allow, "allowed", `git push git@github.com:owner/public.git main`},
	{allow, "allowed", `git add . && git commit -m x && git push`},
	{allow, "allowed", `git push --force-with-lease`},
	{allow, "allowed", `git push --force-with-lease=main:abc origin main`},
	{allow, "allowed", `git -P push`},
	{allow, "allowed", `git push 2>&1 | tail -5`},
	{allow, "allowed", `nix develop -c git push`},
	{ask, "allowed", `git push --force origin main`},
	{ask, "allowed", `git push -f`},
	{ask, "allowed", `git push -uf origin main`},
	{ask, "allowed", `git push origin +main`},
	{ask, "allowed", `git push origin :old`},
	{ask, "allowed", `git push --delete origin old`},
	{ask, "allowed", `git push --mirror`},
	{ask, "allowed", `git push --repo=https://github.com/other/repo`},
	{ask, "allowed", `git push https://github.com/other/repo main`},
	{ask, "allowed", `git push nosuchremote main`},
	{ask, "allowed", `git push "$remote"`},
	{ask, "allowed", `git -C ../other push`},
	{ask, "allowed", `git -c remote.origin.pushurl=https://github.com/other/repo push`},
	{ask, "allowed", `cd ../other && git push`},
	{ask, "allowed", `(cd ../other; git push)`},
	{ask, "allowed", `bash -c "cd ../other && git push"`},
	{ask, "allowed", `env -C ../other git push`},
	{ask, "allowed", `direnv exec ../other git push`},
	{ask, "allowed", `GIT_DIR=../other/.git git push`},
	{ask, "allowed", `GIT_EDITOR=true GIT_DIR=../other/.git git push`},
	{ask, "allowed", `export GIT_CONFIG_COUNT=1; git push`},
	{ask, "allowed", `GIT_SSH_COMMAND=x git push`},
	{allow, "allowed", `GIT_SEQUENCE_EDITOR=true git rebase -q --autosquash main
git push -q --force-with-lease origin feature`},
	{allow, "allowed", `GIT_EDITOR=true git rebase --continue && git push`},
	{ask, "allowed", `GIT_SEQUENCE_EDITOR=true git rebase main && git push --force`},
	{ask, "mixed", `git push`},
	{allow, "mixed", `git push origin main`},
	{ask, "mixed", `git push upstream main`},
	{ask, "rewritten", `git push origin main`},
	{ask, "none", `git push`},
	{ask, "", `git push origin main`},

	// Paths: arguments and redirects that are guarded paths.
	{block, "", `cat .env`},
	{block, "", `cp .env.local /tmp/x`},
	{block, "", `echo x > .env`},
	{block, "", `echo x >> config/.env.local`},
	{block, "", `cat >& .env`},
	{allow, "", `cat .envrc`},
	{allow, "", `ls 2>&1 > out.txt`},
	{allow, "", `cat * > all.txt`},
}
