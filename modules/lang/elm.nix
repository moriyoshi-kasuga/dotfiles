_:

{
  flake.modules.homeManager."lang.elm" =
    { pkgs, ... }:
    {
      home.packages = [ pkgs.elmPackages.elm ];
      programs.neovim.extraPackages = with pkgs; [
        elmPackages.elm-language-server
        elmPackages.elm-format
      ];
    };
}
