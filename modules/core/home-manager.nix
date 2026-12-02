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
  # core は home-manager を統合し、homeManager.core を primaryUser に入れる。
  # homeManager.base / homeManager.dev は、nixos.<名前> / darwin.<名前> から primaryUser に入る。
  # pc や OS で絞る home 設定は、各ファイルが nixos.<名前> / darwin.<名前> の people.home.imports から入れる。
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
      # home-manager が設定を書く場所を、ツールにも読ませる。
      # 未設定だと macOS で ~/Library/Application Support を見るツールがある
      home.sessionVariables.XDG_CONFIG_HOME = config.xdg.configHome;
    };
}
