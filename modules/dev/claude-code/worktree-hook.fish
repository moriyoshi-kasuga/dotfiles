# Claude Code の WorktreeCreate / WorktreeRemove hook。worktree を ja と同じ場所 (<repo>.worktrees/<name>) に置く
# 使い方: fish worktree-hook.fish <create|remove> <worktree.fish>。hook の入力の JSON は stdin で受け取る
# stdout は Claude Code が path として読むので、ほかの出力はすべて stderr に出す

set -l mode $argv[1]
source $argv[2]; or exit 1

set -l input (cat | string collect)

switch $mode
  case create
    set -l name (printf '%s' $input | jq -r .name)
    set -l cwd (printf '%s' $input | jq -r .cwd)
    cd $cwd; or exit 1

    # Claude Code の既定 (worktree.baseRef = fresh) と同じく、origin の default branch から切る
    set -l default_branch (__ja_default_branch)
    if test -z "$default_branch"
      echo "Error: Could not determine default branch" >&2
      exit 1
    end
    set -l base $default_branch
    if git fetch -q origin $default_branch >&2
      set base origin/$default_branch
    end

    ja new $name --base $base --print

  case remove
    set -l path (printf '%s' $input | jq -r .worktree_path)
    cd $path; or exit 1
    set -l base (__ja_base_path); or exit 1
    cd $base; or exit 1

    # dirty でも消すかは、Claude Code が ExitWorktree の discard_changes でユーザーに確かめている。
    # branch は PR を出した後も使うので消さない。merge 後に ja clean -b で消す
    git worktree remove --force $path >&2

  case '*'
    echo "Usage: fish worktree-hook.fish <create|remove> <worktree.fish>" >&2
    exit 1
end
