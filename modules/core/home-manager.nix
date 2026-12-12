{ config, inputs, ... }:

let
  inherit (config.flake.modules) homeManager;

  homeManagerCommon = {
    useGlobalPkgs = true;
    useUserPackages = true;
    backupFileExtension = "nixbackup";
  };
in
{
  flake.modules.nixos.core = {
    imports = [ inputs.home-manager.nixosModules.home-manager ];
    home-manager = homeManagerCommon;
    people.home.imports = [ homeManager.core ];
  };
  flake.modules.darwin.core = {
    imports = [ inputs.home-manager.darwinModules.home-manager ];
    home-manager = homeManagerCommon;
    people.home.imports = [ homeManager.core ];
  };

  flake.modules.nixos.base.people.home.imports = [ homeManager.base ];
  flake.modules.darwin.base.people.home.imports = [ homeManager.base ];
  flake.modules.nixos.dev.people.home.imports = [ homeManager.dev ];
  flake.modules.darwin.dev.people.home.imports = [ homeManager.dev ];

  flake.modules.homeManager.core =
    { config, ... }:
    {
      programs.home-manager.enable = true;
      # 未設定だと macOS で ~/Library/Application Support を見るツールがある
      home.sessionVariables.XDG_CONFIG_HOME = config.xdg.configHome;
    };
}
