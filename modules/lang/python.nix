_:

{
  flake.modules.homeManager."lang.python" =
    { pkgs, ... }:
    {
      home.packages = with pkgs; [
        chromedriver
        (pkgs.python3.withPackages (
          ps: with ps; [
            numpy
            pillow
            nbtlib
            opensimplex
          ]
        ))
      ];

      programs.uv = {
        enable = true;
        # Nix の python で作った venv は nixpkgs の更新で壊れる
        settings.python-preference = "only-managed";
      };

      programs.neovim.extraPackages = with pkgs; [
        ty
        ruff
      ];
    };
}
