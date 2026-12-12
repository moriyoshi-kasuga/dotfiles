_:

{
  flake.modules.nixos.server = {
    services.tailscale = {
      # exit node にする
      useRoutingFeatures = "server";
      extraSetFlags = [
        "--ssh"
        "--advertise-exit-node"
      ];
    };
    security.pam.services.remote = { };

    systemd.targets.sleep.enable = false;
    systemd.targets.suspend.enable = false;
    systemd.targets.hibernate.enable = false;
    systemd.targets.hybrid-sleep.enable = false;
  };
}
