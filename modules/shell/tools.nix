_:

{
  flake.modules.homeManager.dev =
    { config, pkgs, ... }:
    {
      home.packages = with pkgs; [
        # 最新の bash を使う
        bash
      ];

      programs = {
        direnv = {
          enable = true;
          nix-direnv.enable = true;
        };
        zoxide.enable = true;
        eza.enable = true;
      };

      programs.fish.interactiveShellInit = ''
        function _run_cdi
          zi
          commandline -f repaint
        end
        bind ctrl-g _run_cdi
      '';

      home.sessionVariables = {
        _ZO_EXCLUDE_DIRS = "$HOME:/tmp/*:/var/*:/nix/*:/mnt/*";
        # 無いと macOS では ~/Library/Application Support/eza を見て、テーマが効かない
        EZA_CONFIG_DIR = "${config.xdg.configHome}/eza";
      };

      home.shellAliases = {
        ".." = "cd ../";
        "..." = "cd ../../";
        e = "exit";

        l = "eza";
        ll = "eza --long --git";
        la = "eza --all";
        lsa = "eza --all --long";
        lt = "eza --tree --git-ignore";
      };
    };
}
