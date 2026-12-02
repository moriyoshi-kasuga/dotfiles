_:

{
  flake.modules.nixos.dev = {
    services.tailscale = {
      enable = true;
      openFirewall = true;
    };

    networking.firewall.trustedInterfaces = [ "tailscale0" ];
  };

  flake.modules.darwin.dev = {
    services.tailscale.enable = true;
  };
}
