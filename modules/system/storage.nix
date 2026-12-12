_:

{
  flake.modules.nixos.base = {
    services.smartd.enable = true;
    services.fwupd.enable = true;
  };

  flake.modules.nixos.pc = {
    # 既定の wall 通知は tty にしか出ない
    services.smartd.notifications.systembus-notify.enable = true;
  };
}
