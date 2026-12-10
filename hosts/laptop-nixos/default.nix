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

          # PRIME offload: the Intel iGPU drives the display and decodes video for
          # browsers and mpv, so it needs its own VA-API driver (iHD). The nvidia
          # module only adds the NVIDIA one.
          hardware.graphics.extraPackages = [ pkgs.intel-media-driver ];

          # Only zram swap, so hibernation is impossible; the lid suspends by default.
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
