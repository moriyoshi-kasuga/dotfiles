_:

{
  flake.modules.nixos.pc = {
    services.libinput.enable = true;
    services.udisks2.enable = true;
    services.upower.enable = true;

    services.power-profiles-daemon.enable = true;

    services.gnome.gnome-keyring.enable = true;

    # 短押しは host ごとに決める
    services.logind.settings.Login.HandlePowerKeyLongPress = "poweroff";

    security.polkit.enable = true;

    # 読み上げは使わない
    services.speechd.enable = false;

    systemd.oomd.enableUserSlices = true;

    # 既定の 90 秒だと、固まったプロセス 1 つでログアウトとシャットダウンが待たされる
    systemd.user.settings.Manager.DefaultTimeoutStopSec = "15s";
  };
}
