_:

# nixpkgs は Linux 向けだけなので、macOS では Homebrew から入れる
{
  flake.modules.nixos.vivify.people.home.imports = [
    (
      { pkgs, ... }:
      {
        home.packages = [ pkgs.vivify ];
      }
    )
  ];

  flake.modules.darwin.vivify.homebrew = {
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
}
