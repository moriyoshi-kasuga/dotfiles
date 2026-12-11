# sesh connect は tmux の外なら attach、中なら switch-client を選ぶ
# tmux は `.` 以降をペイン指定として読むので、ターゲットは末尾に `:` を付けてセッション名に限定する
function tn
  set -l name (string join " " $argv)
  if test -z "$name"
    set name (basename (pwd))
  end
  if tmux has-session -t "=$name:" 2>/dev/null
    echo "Error: Session '$name' already exists" >&2
    return 1
  end
  tmux new-session -d -s "$name" -c (pwd); and sesh connect "$name"
end

function __tmux_pick_session --description "Print one session matching any of <patterns>, asking fzf when ambiguous"
  sesh list -t | fzf --select-1 --exit-0 --query (string join " | " $argv)
end

function ta
  if test (count $argv) -eq 0
    tmux a
    return
  end
  set -l session (__tmux_pick_session $argv); or return
  sesh connect "$session"
end

function tk
  if test (count $argv) -eq 0
    tmux kill-session
    return
  end
  set -l session (__tmux_pick_session $argv); or return
  tmux kill-session -t "=$session:"
end

alias tl 'tmux ls'
