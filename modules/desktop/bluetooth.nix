_:

{
  flake.modules.nixos.pc = {
    hardware.bluetooth = {
      enable = true;
      # Enable は bluez から消えたキーで、書くと起動のたびに警告が出る
      settings.General = {
        Experimental = true;
      };
    };
  };
}
