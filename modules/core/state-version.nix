_:

let
  version = "26.05";
in
{
  flake.modules.homeManager.core.home.stateVersion = version;
  flake.modules.nixos.core.system.stateVersion = version;
  flake.modules.darwin.core.system.stateVersion = 6;
}
