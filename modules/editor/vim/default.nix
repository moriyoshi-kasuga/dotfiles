_:

{
  flake.modules.homeManager.base =
    { pkgs, config, ... }:
    {
      programs.vim = {
        enable = true;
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
