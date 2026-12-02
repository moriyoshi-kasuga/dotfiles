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
      nixos."claude-code"
      nixos.docker
      nixos.docs
      nixos.nvidia
      ./_hardware-configuration.nix
      {
        people.primaryUser = "mori";
        people.flakeHost = "laptop-nixos";
        networking.hostName = "Mori-Laptop-NixOS";

        # Only zram swap, so hibernation is impossible; the lid suspends by default.
        services.logind.settings.Login.HandlePowerKey = "suspend";

        hardware.nvidia.prime = {
          intelBusId = "PCI:0:2:0";
          nvidiaBusId = "PCI:1:0:0";
        };

        people.home.imports = [
          home."dev-service"
          home."process-compose"
          home."lang.bash"
          home."lang.buf"
          home."lang.c"
          home."lang.dockerfile"
          home."lang.github-actions"
          home."lang.go"
          home."lang.haskell"
          home."lang.jvm"
          home."lang.just"
          home."lang.lua"
          home."lang.markdown"
          home."lang.nix"
          home."lang.node"
          home."lang.python"
          home."lang.rust"
          home."lang.toml"
          home."lang.typst"
          home."lang.web"
        ];
      }
    ];
  };
}
