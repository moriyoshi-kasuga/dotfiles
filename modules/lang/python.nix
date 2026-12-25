_:

{
  flake.modules.homeManager."lang.python" =
    { pkgs, ... }:
    {
      home.packages = with pkgs; [
        python3
        chromedriver
        python314Packages.pillow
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
