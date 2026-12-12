# vim mode は合わなかったので emacs mode を使う

set -g fish_greeting ""

fish_add_path -g ~/.local/bin

function _run_cdi
  zi
  commandline -f repaint
end

function fish_user_key_bindings
  bind ctrl-g _run_cdi
  bind ctrl-o edit_command_buffer
end
