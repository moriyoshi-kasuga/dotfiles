_:

{
  flake.modules.homeManager.dev =
    { pkgs, ... }:
    let
      shell = pkgs.lib.getExe pkgs.fish;
    in
    {
      programs.tmux = {
        enable = true;
        baseIndex = 1;
        escapeTime = 0;
        clock24 = true;
        mouse = true;
        keyMode = "vi";
        shortcut = "a";
        terminal = "tmux-256color";
        inherit shell;
        plugins = [
          {
            plugin = pkgs.tmuxPlugins.dotbar;
            extraConfig = ''
              set -g @tmux-dotbar-position top
              set -g @tmux-dotbar-bg default
              set -g @tmux-dotbar-justify left
            '';
          }
        ];
        extraConfig = builtins.readFile ./tmux.conf + ''
          set -g default-command "${shell}"
        '';
      };

      catppuccin.tmux.enable = false;

      programs.sesh = {
        enable = true;
        tmuxKey = "m";
      };
      # required by sesh
      programs.fzf.tmux.enableShellIntegration = true;

      programs.fish.interactiveShellInit = builtins.readFile ./tmux.fish;
    };
}
