# 使い捨ての repository で ja を試す。使い方: fish worktree-test.fish <worktree.fish>
# pr (gh) と cd (fzf) は network か tty が要るので試さない

source $argv[1]

set -g failures 0

function fail
  echo "FAIL: $argv" >&2
  set failures (math $failures + 1)
end

function commit_file --argument-names name
  echo $name >$name
  git add $name
  git commit -qm $name
end

function has_branch --argument-names name
  git show-ref --verify --quiet refs/heads/$name
end

# $root/<name>/repo に新しく clone して cd する
function new_repo --argument-names name
  set -g repo $root/$name/repo
  mkdir -p $root/$name
  git init -q -b main $root/$name/seed
  git -C $root/$name/seed commit -q --allow-empty -m init
  git clone -q --bare $root/$name/seed $root/$name/origin.git
  git clone -q $root/$name/origin.git $repo
  cd $repo
end

# user の git 設定 (署名や hook) を読ませない
set -gx GIT_CONFIG_GLOBAL /dev/null
set -gx GIT_CONFIG_NOSYSTEM 1
set -gx GIT_AUTHOR_NAME test
set -gx GIT_AUTHOR_EMAIL test@example.com
set -gx GIT_COMMITTER_NAME test
set -gx GIT_COMMITTER_EMAIL test@example.com
cd (mktemp -d)
set -g root (pwd -P)

# repository の外
ja ls 2>/dev/null; and fail "ja outside a repository succeeded"

# new: 新しい branch と、base からもう一度同じ branch
new_repo new
ja new feat/a
test (pwd) = $repo.worktrees/feat-a; or fail "new: not in $repo.worktrees/feat-a"
test (git branch --show-current) = feat/a; or fail "new: not on feat/a"
ja home
ja new feat/a
test (pwd) = $repo.worktrees/feat-a; or fail "new: existing worktree not reused"

# new: worktree の無い local branch、origin だけの branch、--base
ja home
git branch local-only
ja new local-only
test (git branch --show-current) = local-only; or fail "new: local branch not checked out"
ja home
git push -q origin main:remote-only
git fetch -q
ja new remote-only
test (git rev-parse --abbrev-ref '@{upstream}') = origin/remote-only; or fail "new: origin branch not tracked"
ja home
commit_file second
ja new from-base --base HEAD~1
test (git rev-parse HEAD) = (git rev-parse main~1); or fail "new --base: wrong start point"
ja home
ja new 'bad..name' 2>/dev/null; and fail "new: invalid branch name accepted"
test -e $repo.worktrees/bad..name; and fail "new: worktree created for an invalid name"

# new --print: stdout は path だけで、既存の worktree でも同じ path を出す
new_repo print
set -l printed (ja new feat/p --base HEAD --print 2>/dev/null)
test "$printed" = $repo.worktrees/feat-p; or fail "new --print: printed '$printed'"
test (git -C $repo.worktrees/feat-p branch --show-current) = feat/p; or fail "new --print: not on feat/p"
ja home
set printed (ja new feat/p -p 2>/dev/null)
test "$printed" = $repo.worktrees/feat-p; or fail "new --print: existing worktree printed '$printed'"

# mv: path、branch、.git/worktrees の id が新しい名前になる
new_repo mv
ja new feat/a
commit_file a
ja mv feat/b
test (pwd) = $repo.worktrees/feat-b; or fail "mv: not in $repo.worktrees/feat-b"
test (git branch --show-current) = feat/b; or fail "mv: branch not renamed"
has_branch feat/a; and fail "mv: old branch left behind"
test -e $repo.worktrees/feat-a; and fail "mv: old path left behind"
string match -q '*/worktrees/feat-b' (git rev-parse --git-dir); or fail "mv: admin dir not renamed"
git worktree prune
contains -- "worktree $repo.worktrees/feat-b" (git worktree list --porcelain); or fail "mv: worktree lost after prune"
ja home
git branch taken
ja new feat/c
ja mv taken 2>/dev/null; and fail "mv: renamed onto an existing branch"
test (git branch --show-current) = feat/c; or fail "mv: branch changed after a refused rename"

# extract: 未 commit の変更ごと worktree に移り、base は親の branch に戻る
new_repo extract
git switch -q -c topic
commit_file topic
echo changed >topic
echo new >untracked
ja extract
test (pwd) = $repo.worktrees/topic; or fail "extract: not in $repo.worktrees/topic"
test (cat topic) = changed; or fail "extract: modification not carried"
test -e untracked; or fail "extract: untracked file not carried"
test (git -C $repo branch --show-current) = main; or fail "extract: base not back on main"
test -z "$(git -C $repo status --porcelain)"; or fail "extract: base left dirty"
ja extract 2>/dev/null; and fail "extract: ran inside a worktree"

# land: base の branch に rebase して fast-forward する。base が dirty なら断る
new_repo land
ja new feat
commit_file feat
ja home
commit_file on-main
echo dirty >on-main
cd $repo.worktrees/feat
set -l before (git -C $repo rev-parse main)
ja land 2>/dev/null; and fail "land: succeeded with a dirty base"
test (git -C $repo rev-parse main) = $before; or fail "land: moved main despite a dirty base"
git -C $repo restore on-main
ja land -d
test (pwd) = $repo; or fail "land -d: not back in base"
test -e $repo/feat; or fail "land: main does not contain the branch"
test (git rev-parse main~1) = $before; or fail "land: history is not linear on top of main"
test -e $repo.worktrees/feat; and fail "land -d: worktree left behind"
has_branch feat; and fail "land -d: branch left behind"

# del: base から名前で消す、今の worktree を消す
new_repo del
ja new by-name
ja home
ja del by-name --branch
test -e $repo.worktrees/by-name; and fail "del: worktree left behind"
has_branch by-name; and fail "del --branch: branch left behind"
ja new current
ja del
test (pwd) = $repo; or fail "del: not back in base"
test -e $repo.worktrees/current; and fail "del: current worktree left behind"
has_branch current; or fail "del: deleted the branch without --branch"

# clean: merge 済み・squash 済み・remote から消えた branch は消し、未 merge と dirty は残す
new_repo clean
for branch in merged squashed gone unmerged dirty
  ja new $branch
  commit_file $branch
  ja home
end
git merge -q --ff-only merged
git merge -q --squash squashed
git commit -qm squashed
git merge -q --no-edit dirty
git push -q origin main
cd $repo.worktrees/gone
git push -q -u origin gone
git push -q origin --delete gone
ja home
echo changed >$repo.worktrees/dirty/dirty

ja clean -n >/dev/null
for branch in merged squashed gone
  test -e $repo.worktrees/$branch; or fail "clean -n: removed $branch"
end
ja clean --branch >/dev/null
for branch in merged squashed gone
  test -e $repo.worktrees/$branch; and fail "clean: kept the $branch worktree"
  has_branch $branch; and fail "clean --branch: kept the $branch branch"
end
test -e $repo.worktrees/unmerged; or fail "clean: removed an unmerged worktree"
test -e $repo.worktrees/dirty; or fail "clean: removed a worktree with uncommitted changes"

# clean: まだ commit の無い worktree は、base が進んでも、rename や rebase をしても残す
new_repo clean-unstarted
ja new fresh
ja home
ja new before-rename
git branch -m renamed
ja home
ja new rebased
ja home
commit_file base
git push -q origin main
git -C $repo.worktrees/rebased rebase -q main
ja clean --branch >/dev/null
for branch in fresh renamed rebased
  has_branch $branch; or fail "clean: removed the unstarted $branch branch"
end
test -e $repo.worktrees/fresh; or fail "clean: removed an unstarted worktree"
test -e $repo.worktrees/before-rename; or fail "clean: removed a renamed unstarted worktree"

# clean: worktree の無い branch は、--branch のときだけ同じ基準で消す
new_repo clean-orphan
for branch in merged squashed gone unmerged
  git switch -qc $branch main
  commit_file $branch
end
git push -q -u origin gone
git push -q origin --delete gone
git switch -q main
git merge -q --no-ff --no-edit merged
git merge -q --squash squashed
git commit -qm squashed
git push -q origin main
git branch leftover
ja clean >/dev/null
ja clean -n --branch >/dev/null
for branch in merged squashed gone unmerged leftover
  has_branch $branch; or fail "clean without --branch or with -n: deleted $branch"
end
ja clean --branch >/dev/null
for branch in merged squashed gone leftover
  has_branch $branch; and fail "clean --branch: kept $branch, which has no worktree"
end
has_branch unmerged; or fail "clean --branch: deleted an unmerged branch"
has_branch main; or fail "clean --branch: deleted the default branch"

if test $failures -gt 0
  echo "$failures ja check(s) failed" >&2
  exit 1
end
