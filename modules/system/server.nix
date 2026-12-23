_:

{
  flake.modules.nixos.server = {
    boot.kernel.sysctl."net.ipv4.ip_nonlocal_bind" = 1;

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
