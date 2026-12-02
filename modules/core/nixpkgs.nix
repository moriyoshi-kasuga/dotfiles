_:

let
  nixpkgs.config.allowUnfree = true;
in
{
  flake.modules.nixos.core = { inherit nixpkgs; };
  flake.modules.darwin.core = { inherit nixpkgs; };
}
