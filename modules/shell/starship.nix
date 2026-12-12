_:

{
  flake.modules.homeManager.dev =
    { config, ... }:
    let
      inherit (config.catppuccin) flavor;
    in
    {
      programs.starship = {
        enable = true;
        settings = {
          add_newline = false;

          package.disabled = true;

          java.disabled = true;
          kotlin.disabled = true;
          gradle.disabled = true;
          scala.disabled = true;
          aws.disabled = true;

          palette = "catppuccin_${flavor}";
          palettes."catppuccin_${flavor}" = config.style.palette;
        };
      };

      # catppuccin/nix の module は IFD で、他の OS の flake check が通らない
      # https://github.com/catppuccin/nix/issues/392
      catppuccin.starship.enable = false;
    };
}
