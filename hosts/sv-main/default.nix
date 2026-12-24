{ config, inputs, ... }:

let
  nixos = config.flake.modules.nixos;
in
{
  flake.nixosConfigurations.sv-main = inputs.nixpkgs.lib.nixosSystem {
    modules = [
      nixos.core
      nixos.base
      nixos.docker
      nixos.server
      ./_hardware-configuration.nix
      {
        people.primaryUser = "sv-main";
        people.flakeHost = "sv-main";
        networking.hostName = "sv-main";

        # NetworkManager が有効だと既定で入る。有線だけで使うので要らない
        networking.modemmanager.enable = false;
      }
    ];
  };
}
