_:

{
  flake.modules.homeManager.postgresql =
    { pkgs, ... }:
    {
      home.packages = with pkgs; [
        postgresql
      ];
    };
}
