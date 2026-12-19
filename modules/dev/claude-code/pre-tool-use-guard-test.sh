# Runs the PreToolUse guard against known inputs. Usage: pre-tool-use-guard-test.sh <guard>
# The cases assume the lists in guard.nix: "sudo" is denied, "gh pr view" is a gh read, "gh pr
# create" needs -R, any other gh asks, and ".env" is guarded. The allowed repositories are the ones the check passes:
# owner/public in ALLOWED_REPOS and Owner/Private in ALLOWED_REPOS_FILE.
# Cases are single-quoted so that $(...) and backquotes reach the guard unexpanded.
# shellcheck disable=SC2016

set -euo pipefail

guard=$1
failures=0
# The cwd the hook receives; git push resolves its remotes there.
cwd=

# expect <blocked|asked|allowed> <tool> <tool_input field> <value>
expect() {
  local want=$1 tool=$2 field=$3 value=$4 status got out
  status=0
  out=$(jq -n --arg tool "$tool" --arg field "$field" --arg value "$value" --arg cwd "$cwd" \
    '{tool_name: $tool, cwd: $cwd, tool_input: {($field): $value}}' |
    "$guard" 2>/dev/null) || status=$?
  case $status in
  0)
    if [[ -z $out ]]; then
      got=allowed
    elif [[ $(jq -r '.hookSpecificOutput.permissionDecision' <<<"$out") == ask ]]; then
      got=asked
    else
      got="unexpected output: $out"
    fi
    ;;
  2) got=blocked ;;
  *) got="error (exit $status)" ;;
  esac
  if [[ $got != "$want" ]]; then
    printf 'FAIL: expected %s, got %s: %s %s\n' "$want" "$got" "$tool" "$value" >&2
    failures=$((failures + 1))
  fi
}

blocked() { expect blocked Bash command "$1"; }
asked() { expect asked Bash command "$1"; }
allowed() { expect allowed Bash command "$1"; }

# Guarded commands wherever bash would run them.
blocked 'sudo ls'
blocked 'cd /tmp && sudo ls'
blocked 'ls; sudo ls'
blocked 'echo hi | sudo tee /etc/hosts'
blocked '(sudo ls)'
blocked 'if true; then sudo ls; fi'
blocked 'echo $(sudo id)'
blocked 'echo "$(sudo id)"'
blocked 'echo `sudo id`'
blocked 'diff <(sudo cat a) b'
blocked 'FOO=1 sudo ls'
blocked 'env FOO=1 sudo ls'
blocked 'timeout 5 sudo ls'
blocked 'timeout -s KILL 5 sudo ls'
blocked 'env -u FOO sudo ls'
blocked 'env -C /tmp sudo ls'
blocked 'env -C /tmp bash -c "sudo ls"'
blocked 'xargs -n 1 sudo rm < list'
blocked '/usr/bin/sudo ls'
blocked '"sudo" ls'
blocked 's"ud"o ls'
asked 'git push'
asked 'git push --force origin main'
asked 'git -C repo push'
blocked 'nixos-rebuild switch --flake .'
asked 'caffeinate -i git push'
blocked 'cargo +nightly publish'
blocked 'pnpm -r publish'
blocked 'docker compose -f x.yml push'

# Aliases and other commands for the same thing.
asked 'gh pr new --fill -R o/r'
asked 'gh issue new -t x -R o/r'
asked 'gh release new v1 -R o/r'
blocked 'docker image push img'
blocked 'cargo release --execute'
blocked 'darwin-rebuild switch --flake .'
blocked 'nh darwin switch'
blocked 'nh os switch -u'
allowed 'nh os build'
allowed 'nh darwin build'
blocked 'nixos-rebuild boot --flake .'
blocked 'su -c ls'
blocked 'run0 ls'
blocked 'pkexec ls'

# Commands that another command runs.
asked 'nix develop -c git push'
asked 'nix shell nixpkgs#hello --command git push'
asked 'direnv exec . git push'
asked 'mise exec -- git push'
asked 'mise x node@24 -- env FOO=1 git push'
blocked 'find . -name x -exec sudo rm {} \;'
blocked 'find . -exec echo {} + -execdir sudo rm {} \;'
blocked 'fd -x sudo rm'
asked 'nix develop -c direnv exec . git push'
asked 'nix develop -c bash -c "git push"'
asked $'nix develop -c bash <<\'EOF\'\ngit push\nEOF'
allowed 'nix develop -c cargo test'
allowed 'direnv exec . git status'
allowed 'mise exec -- node -v'
allowed 'find . -name "*.nix" -exec grep -l sudo {} +'
allowed 'find . -exec echo git push \;'
allowed 'fd -e nix -x rg sudo'

# Strings and heredocs that a shell runs.
blocked 'bash -c "sudo ls"'
asked "sh -c 'cd /tmp && git push'"
blocked 'bash -lc "sudo ls"'
blocked 'xargs -I{} sh -c "sudo rm {}"'
blocked 'eval "sudo ls"'
blocked 'ssh host "sudo reboot"'
blocked $'bash <<\'EOF\'\nsudo ls\nEOF'
blocked 'bash <<< "sudo ls"'
blocked $'cat <<EOF\n$(sudo id)\nEOF'
asked 'watch git push'
asked "watch -n 1 'git push'"
asked 'parallel git push ::: a'
blocked "parallel 'sudo rm {}' ::: a"
blocked $'parallel <<\'EOF\'\nsudo ls\nEOF'
asked "nix-shell -p hello --run 'git push'"
asked "mise exec -c 'git push'"
allowed 'watch -n 1 git status'

# Unparseable input falls back to the text scan.
blocked 'fish -c "if true; sudo ls; end"'
blocked 'echo "unterminated; sudo ls'
asked 'fish -c "if true; git push; end"'

# Guarded words that are only data.
allowed 'ls -la'
allowed 'man sudo'
allowed 'rg sudo'
allowed 'grep "sudo" notes.txt'
allowed "grep -rn 'git push' ."
allowed 'git commit -m "do not run sudo here"'
allowed 'git commit -m "fix: x; sudo is blocked"'
allowed 'git commit -m "git push is guarded"'
allowed $'git commit -F - <<\'EOF\'\nfix: x\n\n  sudo keepTerminfo was the default\n  git push later\nEOF'
allowed $'cat <<\'EOF\'\nsudo ls\nEOF'
allowed "echo 'sudo ls'"
allowed "nix eval .#x --apply 'x: x.security.sudo'"
allowed 'git log --grep=push'
allowed 'git status'
allowed 'git commit -m push'
allowed 'git commit -m "gh pr merge later"'
allowed 'gh pr view 1'
allowed 'gh pr list --state open'
allowed 'docker pull img'

# Denied commands win over asked ones in the same call.
blocked 'git push && sudo ls'
blocked 'sudo ls; gh pr create --fill'
blocked 'bash -c "gh pr merge 1" && sudo ls'

# gh api writes.
asked 'gh api repos/o/r/pulls -f title=t -f head=a -f base=main'
asked 'gh api repos/o/r/issues --raw-field=title=t'
asked 'gh api repos/o/r/issues --input body.json'
asked 'gh api -X POST repos/o/r/issues'
asked 'gh api --method=DELETE repos/o/r'
asked 'gh api -XPATCH repos/o/r'
asked "gh api graphql -f query='mutation { addStar(input: {starrableId: \"x\"}) { clientMutationId } }'"
asked 'gh api graphql -F query=@q.graphql'
asked 'nix develop -c gh api repos/o/r/issues -f title=x'
allowed 'gh api repos/o/r/pulls/1/comments'
allowed 'gh api --paginate repos/o/r/issues --jq ".[].title"'
allowed 'gh api -X GET search/issues -f q=repo:o/r'
allowed 'gh api --method get search/code -F q=x'
allowed "gh api graphql -f query='query { viewer { login } }' -F n=1"

# gh api writes to an allowed repository.
allowed 'gh api repos/owner/public/issues -f title=t'
allowed 'gh api /repos/owner/private/issues/1/comments -f body=x'
allowed 'gh api -X PATCH repos/OWNER/Public/pulls/2 -f title=t'
allowed 'gh api repos/owner/public/pulls/2/comments/3/replies -f body=x --jq .id'
allowed 'gh api -X POST repos/owner/public/issues/1/labels?x=1 -f "labels[]=bug"'
asked 'gh api repos/other/repo/issues -f title=t'
asked 'gh api repos/{owner}/{repo}/issues -f title=t'
asked 'gh api -X DELETE repos/owner/public/issues/comments/1'
asked 'gh api -X PUT repos/owner/public/pulls/2/merge'
asked 'gh api --method=DELETE repos/owner/public'
asked 'gh api -X PATCH repos/owner/public -f private=false'
asked 'gh api repos/owner/public/git/refs/heads/main -X PATCH -F force=true'
asked 'gh api repos/owner/public/contents/x -X PUT -f message=m'
asked 'gh api repos/owner/public/issues/../../../other/repo/issues -f title=t'
asked 'gh api repos/owner/public/issues%2F..%2F.. -f title=t'
asked 'gh api https://api.github.com/repos/owner/public/issues -f title=t'
asked 'gh api --hostname ghe.example.com repos/owner/public/issues -f title=t'
asked 'gh api --hostname=ghe.example.com repos/owner/public/issues -f title=t'
asked 'GH_HOST=ghe.example.com gh api repos/owner/public/issues -f title=t'
asked 'export GH_HOST=ghe.example.com; gh api repos/owner/public/issues -f title=t'
asked 'gh api repos/owner/public/issues repos/other/repo/issues -f title=t'
asked 'gh api "repos/owner/$repo/issues" -f title=t'
asked "gh api graphql -f query='mutation { closeIssue(input: {issueId: \"x\"}) { clientMutationId } }'"

# Repository commands need -R, and go through for allowed repositories.
blocked 'gh pr create --fill'
blocked 'gh issue comment 1 --body x'
blocked 'GH_REPO=owner/public gh pr create --fill'
blocked 'nix develop -c gh pr comment 1 -b x'
allowed 'gh pr create --fill -R owner/public'
allowed 'gh pr comment 1 --repo owner/private --body "see https://example.com"'
allowed 'gh issue edit 3 --repo=Owner/Private --add-label bug'
allowed 'gh issue create -Rowner/public -t t -b b'
allowed 'gh pr review 2 -R owner/public --approve'
allowed 'gh pr comment https://github.com/owner/public/pull/1 -R owner/public -b x'
allowed 'gh workflow run ci.yml -R owner/public'
asked 'gh pr create --fill -R other/repo'
asked 'gh pr create --fill -R ghe.example.com/owner/public'
asked 'gh pr create -R owner/public -R other/repo'
asked 'gh pr comment https://github.com/other/repo/pull/1 -R owner/public -b x'
asked 'gh pr close https://ghe.example.com/owner/public/pull/1 -R owner/public'
asked 'GH_HOST=ghe.example.com gh pr create -R owner/public'
asked 'gh pr create -R "$repo"'
asked 'gh pr merge 1 -R owner/public'
asked 'gh repo create x --private'
asked 'gh issue delete 1 -R owner/public --yes'
asked 'gh issue reopen 1 -R owner/public'
asked 'gh release delete v1 -R owner/public'
asked 'gh label create bug -R owner/public'
asked 'gh run rerun 1 -R owner/public'
asked 'gh project item-add 1 --owner o --url x'
asked "gh alias set co 'pr create'"
asked 'gh extension install o/gh-x'
allowed 'gh issue view 1 -R owner/public'
allowed 'gh run view 1'
allowed 'gh search issues --repo owner/public x'
allowed 'gh pr create --help'
allowed 'gh newcommand --help'
allowed 'nix develop -c gh pr view 1'
asked 'gh newcommand do'
asked 'gh auth token'
asked 'gh co 1'
asked 'gh'
asked 'nix develop -c gh secret delete X'
asked 'fish -c "if true; gh pr view 1; end"'
blocked 'gh pr merge 1 -R owner/public; gh pr create'
asked 'fish -c "if true; gh pr create -R owner/public; end"'

# git push resolves its remotes in the cwd the hook receives.
export HOME=$PWD GIT_CONFIG_NOSYSTEM=1
tmp=$(mktemp -d)
git init -q "$tmp/allowed"
git -C "$tmp/allowed" remote add origin git@github.com:owner/public.git
git -C "$tmp/allowed" remote add backup https://github.com/Owner/Private
git init -q "$tmp/mixed"
git -C "$tmp/mixed" remote add origin https://github.com/owner/public.git
git -C "$tmp/mixed" remote add upstream https://github.com/other/repo.git
git init -q "$tmp/rewritten"
git -C "$tmp/rewritten" remote add origin git@github.com:owner/public.git
git -C "$tmp/rewritten" config remote.origin.pushurl git@github.com:other/repo.git
git init -q "$tmp/none"
cwd=$tmp/allowed
allowed 'git push'
allowed 'git push -u origin feature'
allowed 'git push backup HEAD:refs/heads/x'
allowed 'git push -o ci.skip origin main'
allowed 'git push git@github.com:owner/public.git main'
allowed 'git add . && git commit -m x && git push'
allowed 'nix develop -c git push'
asked 'git push --force origin main'
asked 'git push -f'
asked 'git push -uf origin main'
asked 'git push --force-with-lease'
asked 'git push origin +main'
asked 'git push origin :old'
asked 'git push --delete origin old'
asked 'git push --mirror'
asked 'git push --prune origin'
asked 'git push --repo=https://github.com/other/repo'
asked 'git push --receive-pack=x origin'
asked 'git push https://github.com/other/repo main'
asked 'git push nosuchremote main'
asked 'git -C ../other push'
asked 'git -c remote.origin.pushurl=https://github.com/other/repo push'
asked 'cd ../other && git push'
asked '(cd ../other; git push)'
asked 'bash -c "cd ../other && git push"'
asked 'env -C ../other git push'
asked 'direnv exec ../other git push'
asked 'GIT_DIR=../other/.git git push'
asked 'export GIT_DIR=../other/.git; git push'
asked 'ssh host git push'
asked 'git push "$remote"'
cwd=$tmp/mixed
asked 'git push'
allowed 'git push origin main'
asked 'git push upstream main'
cwd=$tmp/rewritten
asked 'git push origin main'
cwd=$tmp/none
asked 'git push'
cwd=
asked 'git push origin main'

# Reads through Bash.
blocked 'cat .env'
blocked 'cat < .env'
blocked 'cp .env.local /tmp/x'
blocked 'source ./config/.env'
allowed 'cat .envrc'
allowed 'git commit -m "ignore .env files"'

# Read and edit tools.
expect blocked Read file_path /work/app/.env
expect blocked Read file_path /work/app/.env.production
expect allowed Read file_path /work/app/.envrc
expect blocked Edit file_path /work/app/.env
expect blocked Write file_path /work/app/.env.local
expect allowed Write file_path /work/app/main.rs

if ((failures > 0)); then
  echo "$failures guard case(s) failed" >&2
  exit 1
fi
