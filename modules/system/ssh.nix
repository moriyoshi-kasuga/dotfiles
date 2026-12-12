_:

{
  flake.modules.nixos.base = {
    services.openssh = {
      enable = true;
      # tailscale0 は trustedInterfaces なので、tailnet からだけ届く
      openFirewall = false;
      settings = {
        PasswordAuthentication = false;
        KbdInteractiveAuthentication = false;
        PermitRootLogin = "no";
      };
    };
  };
}
