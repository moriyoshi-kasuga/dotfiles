_:

{
  flake.modules.homeManager.base =
    {
      pkgs,
      config,
      lib,
      ...
    }:
    {
      # gvim が無くても gvim.desktop が入り、launcher に並ぶので隠す
      xdg.dataFile."applications/gvim.desktop" = lib.mkIf pkgs.stdenv.hostPlatform.isLinux {
        text = ''
          [Desktop Entry]
          Type=Application
          Name=GVim
          NoDisplay=true
        '';
      };

      programs.vim = {
        enable = true;
        # クリップボードは OSC 52 なので、vim-full は要らない
        packageConfigurable = pkgs.vim;
        plugins = with pkgs.vimPlugins; [
          catppuccin-vim
          quick-scope
          vim-surround
          fzf-vim
          (pkgs.vimUtils.buildVimPlugin {
            name = "better-escape";
            src = pkgs.fetchFromGitHub {
              owner = "nvim-zh";
              repo = "better-escape.vim";
              rev = "6b16a45a839727977277f6ab11bded63e9ed86bb";
              sha256 = "usuUic5k/rsKccTjEBG105kTM/wiJmmPatlmIMlNtlE=";
            };
          })
        ];
        # vimrc の ColorScheme autocmd を効かせるため最後に読む
        extraConfig = builtins.readFile ./vimrc + ''
          colorscheme catppuccin_${config.catppuccin.flavor}
        '';
      };
    };
}
