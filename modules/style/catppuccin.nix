{ inputs, ... }:

let
  catppuccin = {
    enable = true;
    autoEnable = true;
    flavor = "macchiato";
    accent = "sapphire";
    # IFD を避けるため flake input から読ませる
    # https://github.com/catppuccin/nix/issues/392
    sources.palette = inputs.catppuccin-palette.outPath;
  };
in
{
  flake.modules.homeManager.base =
    { config, lib, ... }:
    let
      palette = lib.importJSON "${config.catppuccin.sources.palette}/palette.json";
    in
    {
      imports = [ inputs.catppuccin.homeModules.catppuccin ];
      config = { inherit catppuccin; };

      options.style.palette = lib.mkOption {
        type = lib.types.attrsOf lib.types.str;
        readOnly = true;
        default = lib.mapAttrs (_: color: color.hex) palette.${config.catppuccin.flavor}.colors;
        description = "Hex color (`#rrggbb`) of each Catppuccin color name in the active flavor.";
      };
    };

  flake.modules.nixos.base = {
    imports = [ inputs.catppuccin.nixosModules.catppuccin ];
    inherit catppuccin;
  };
}
