{ config, inputs, ... }:

let
  darwin = config.flake.modules.darwin;
  home = config.flake.modules.homeManager;
in
{
  flake.darwinConfigurations.laptop-mac = inputs.nix-darwin.lib.darwinSystem {
    modules = [
      darwin.core
      darwin.base
      darwin.pc
      darwin.dev
      darwin."claude-code"
      darwin.docker
      darwin.omniwm
      darwin.ios-dev
      {
        nixpkgs.hostPlatform = "aarch64-darwin";
        people.primaryUser = "mori";
        people.flakeHost = "laptop-mac";

        people.home.imports = [
          home."lang.bash"
          home."lang.c"
          home."lang.nix"
          home."lang.node"
          home."lang.rust"
          home."lang.toml"
          home."lang.web"
          home."lang.java"
          home."lang.scala"
          home."lang.python"
        ];
      }
    ];
  };
}
