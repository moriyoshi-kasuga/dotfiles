{ inputs, ... }:

{
  flake.modules.homeManager.dev = {
    imports = [ inputs.nix-index-database.homeModules.nix-index ];

    programs.nix-index = {
      enable = true;
      # 打ち間違いのたびに DB を引いて待たされる
      enableFishIntegration = false;
    };
    programs.nix-index-database.comma.enable = true;
  };
}
