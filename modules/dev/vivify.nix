_:

# nvim の vivify.vim が使う Markdown の preview。
# nixpkgs では Linux 向けだけなので、macOS では Homebrew から入れる
{
  flake.modules.nixos.vivify.people.home.imports = [
    (
      { pkgs, ... }:
      {
        home.packages = [ pkgs.vivify ];
      }
    )
  ];

  # homebrew は darwin.pc でだけ有効にしている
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
