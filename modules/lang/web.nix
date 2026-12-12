_:

{
  flake.modules.homeManager."lang.web" =
    { pkgs, ... }:
    {
      programs.neovim.extraPackages = [ pkgs.vscode-langservers-extracted ];
    };
}
