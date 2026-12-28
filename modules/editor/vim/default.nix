_:

{
  flake.modules.homeManager.base =
    { pkgs, ... }:
    {
      programs.vim = {
        enable = true;
        # クリップボードは OSC 52 なので、vim-full は要らない
        packageConfigurable = pkgs.vim;
        plugins = [ pkgs.vimPlugins.gruvbox-material ];
        extraConfig = builtins.readFile ./vimrc;
      };
    };

  flake.modules.homeManager.dev =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    {
      programs.vim = {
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
        # dev.vim の ColorScheme autocmd を効かせるため、colorscheme は最後に読む
        extraConfig = lib.mkAfter (
          builtins.readFile ./dev.vim
          + ''
            colorscheme catppuccin_${config.catppuccin.flavor}
          ''
        );
      };
    };

  # gvim が無くても gvim.desktop が入り、launcher に並ぶので隠す
  flake.modules.nixos.pc.people.home.imports = [
    {
      xdg.dataFile."applications/gvim.desktop".text = ''
        [Desktop Entry]
        Type=Application
        Name=GVim
        NoDisplay=true
      '';
    }
  ];
}
