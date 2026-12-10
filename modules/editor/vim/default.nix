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
      # vim は gvim が無くても gvim.desktop を入れる。noctalia の launcher は TryExec で
      # 隠さないので、起動できない gVim が並ぶ。同じ ID は user 側が勝つ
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
        # 既定の vim-full は gVim (GTK) まで入り、メニューに出る。クリップボードは
        # vimrc で OSC 52 にしたので、GUI もクリップボードも持たない vim で足りる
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
        # vimrc の ColorScheme autocmd を効かせるため、colorscheme は最後に読む
        extraConfig = builtins.readFile ./vimrc + ''
          colorscheme catppuccin_${config.catppuccin.flavor}
        '';
      };
    };
}
