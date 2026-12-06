_:

{
  flake.modules.homeManager.dev =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      shell = lib.getExe pkgs.fish;
      p = config.style.palette;
      accent = p.${config.catppuccin.accent};
      # tmux 3.8 の style の既定値はテーマ色 (themeyellow など) で書かれているので、
      # テーマ色に catppuccin の色を入れれば全体の配色が揃う
      theme = {
        black = p.crust;
        white = p.text;
        light-grey = p.overlay0;
        dark-grey = p.surface0;
        inherit (p)
          green
          yellow
          red
          blue
          ;
        cyan = p.teal;
        magenta = p.mauve;
      };
    in
    {
      programs.tmux = {
        enable = true;
        baseIndex = 1;
        escapeTime = 0;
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
              set -g @tmux-dotbar-fg '${p.overlay0}'
              set -g @tmux-dotbar-fg-current '${p.text}'
              set -g @tmux-dotbar-fg-session '${p.subtext0}'
              set -g @tmux-dotbar-fg-prefix '${accent}'
            '';
          }
        ];
        extraConfig = builtins.readFile ./tmux.conf + ''
          set -g theme dark
          ${lib.concatLines (lib.mapAttrsToList (name: color: "set -g dark-theme-${name} '${color}'") theme)}
          set -g pane-active-border-style "fg=${accent}"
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
