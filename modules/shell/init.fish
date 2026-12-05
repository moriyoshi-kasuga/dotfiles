set -g fish_greeting ""

# vi mode。mode の表示は starship の character module がするので、fish_mode_prompt は使わない。
set -g fish_key_bindings fish_vi_key_bindings
set -g fish_cursor_default block
set -g fish_cursor_insert line
set -g fish_cursor_replace_one underscore
set -g fish_cursor_replace underscore
set -g fish_cursor_visual block

fish_add_path -g ~/.local/bin

function _run_cdi
  zi
  commandline -f repaint
end

function fish_user_key_bindings
  bind -M default ctrl-g _run_cdi
  bind -M insert ctrl-g _run_cdi
  bind -M default ctrl-o edit_command_buffer
  bind -M insert ctrl-o edit_command_buffer
  bind -M insert -m default jk force-repaint

  bind -M insert ctrl-f forward-char
  bind -M insert ctrl-b backward-char
  bind -M insert ctrl-a beginning-of-line
  bind -M insert ctrl-e end-of-line
  bind -M insert ctrl-h backward-delete-char
  bind -M insert ctrl-p up-or-search
  bind -M insert ctrl-n down-or-search
end

function timer
  if test -z $argv[1]
    echo "Usage: timer <duration in seconds>"
    return 1
  end
  set -l total $argv[1]
  echo "Timer started for $total seconds..."
  for i in (seq 0 $total)
    printf "\r===== %d/%d seconds =====" $i $total
    sleep 1
  end
  printf "\nTime's up!\n"
end

