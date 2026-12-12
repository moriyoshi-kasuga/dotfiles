{ lib, ... }:

let
  mkUserModule =
    extra:
    { config, lib, ... }:
    let
      username = config.people.primaryUser;
    in
    {
      options.people = {
        primaryUser = lib.mkOption {
          type = lib.types.str;
          description = "Primary user of this host.";
        };
        flakeHost = lib.mkOption {
          type = lib.types.str;
          description = ''
            Name of this host under nixosConfigurations / darwinConfigurations.
            nh looks up the configuration by hostname, which differs from the configuration name on most hosts.
          '';
        };
        home = lib.mkOption {
          type = lib.types.deferredModule;
          default = { };
          description = "home-manager configuration for the primary user.";
        };
      };

      config = lib.mkMerge [
        { home-manager.users.${username}.imports = [ config.people.home ]; }
        (extra username)
      ];
    };
in
{
  flake.modules.nixos.core = mkUserModule (username: {
    users.users.${username} = {
      isNormalUser = true;
      description = username;
      group = username;
      extraGroups = [
        "wheel"
        "input"
        "video"
      ];
    };

    users.groups.${username} = {
      name = username;
      members = [ username ];
      gid = 1000;
    };

    nix.settings.trusted-users = [ username ];
  });

  flake.modules.darwin.core = mkUserModule (username: {
    system.primaryUser = username;

    # knownUsers にいないと shell が反映されない。uid が違う Mac は host で上書きする
    users.knownUsers = [ username ];
    users.users.${username} = {
      home = "/Users/${username}";
      uid = lib.mkDefault 501;
    };

    nix.settings.trusted-users = [ username ];
  });
}
