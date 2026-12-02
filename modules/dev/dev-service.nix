_:

{
  flake.modules.homeManager."dev-service" =
    { pkgs, ... }:
    {
      home.packages = with pkgs; [
        postgresql
      ];
    };
}
