{ config, inputs, ... }:

let
  inherit (config.flake.modules) nixos darwin homeManager;

  homeManagerCommon = {
    useGlobalPkgs = true;
    useUserPackages = true;
    backupFileExtension = "nixbackup";
  };
in
{
  # core は home-manager を統合し、homeManager.core を primaryUser に入れる。
  # 層の配線: base は全 host、pc は画面を持つ host。homeManager.base は base から primaryUser に入る。
  # 層や OS で絞る home 設定は、各ファイルが nixos.<層> / darwin.<層> の people.home.imports から入れる。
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

  flake.modules.nixos.pc.imports = [ nixos.base ];
  flake.modules.darwin.pc.imports = [ darwin.base ];

  flake.modules.homeManager.core.programs.home-manager.enable = true;

  flake.modules.homeManager.base =
    { config, ... }:
    {
      home.sessionVariables = {
        XDG_CONFIG_HOME = "${config.home.homeDirectory}/.config";
      };
    };
}
