{ config, inputs, ... }:

let
  nixos = config.flake.modules.nixos;
  home = config.flake.modules.homeManager;
in
{
  flake.nixosConfigurations.laptop-nixos = inputs.nixpkgs.lib.nixosSystem {
    modules = [
      nixos.core
      nixos.base
      nixos.pc
      nixos.dev
      nixos.docker
      nixos.nvidia
      ./_hardware-configuration.nix
      (
        { pkgs, ... }:
        {
          people.primaryUser = "mori";
          people.flakeHost = "laptop-nixos";
          networking.hostName = "Mori-Laptop-NixOS";

          # 画面と動画のデコードは Intel の iGPU がするので、その VA-API driver を入れる
          hardware.graphics.extraPackages = [ pkgs.intel-media-driver ];

          # swap が zram だけなので hibernate できない
          services.logind.settings.Login.HandlePowerKey = "suspend";

          hardware.nvidia.prime = {
            intelBusId = "PCI:0:2:0";
            nvidiaBusId = "PCI:1:0:0";
          };

          people.home.imports = [
            home."lang.bash"
            home."lang.c"
            home."lang.lua"
            home."lang.nix"
          ];
        }
      )
    ];
  };
}
