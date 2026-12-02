_:

let
  home =
    { pkgs, ... }:
    {
      home.packages = with pkgs; [
        marp-cli
        graphviz
        poppler-utils
      ];
    };

  # vivify は nixpkgs では Linux 向けだけなので、macOS では Homebrew から入れる
  linuxHome =
    { pkgs, ... }:
    {
      home.packages = [ pkgs.vivify ];
    };
in
{
  flake.modules.nixos.docs.people.home.imports = [
    home
    linuxHome
  ];

  # homebrew は darwin.pc でだけ有効にしている
  flake.modules.darwin.docs = {
    people.home.imports = [ home ];
    homebrew = {
      taps = [
        {
          name = "jannis-baum/tap";
          trusted = true;
        }
      ];
      brews = [
        "vivify"
      ];
    };
  };
}
