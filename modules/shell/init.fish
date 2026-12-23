# vim mode は合わなかったので emacs mode を使う

set -g fish_greeting ""

fish_add_path -g ~/.local/bin

function fish_user_key_bindings
  bind ctrl-o edit_command_buffer
end
