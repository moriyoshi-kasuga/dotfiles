_:

{
  flake.modules.homeManager."lang.go" =
    { pkgs, ... }:
    {
      home.packages = with pkgs; [
        go
        golangci-lint
        delve
        gotools
      ];
      programs.neovim.extraPackages = [ pkgs.gopls ];
    };
}
