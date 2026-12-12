_:

{
  flake.modules.nixos.pc =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      systemctl = "${config.systemd.package}/bin/systemctl";
    in
    {
      services.greetd = {
        enable = true;
        useTextGreeter = true;
        settings.default_session = {
          command = lib.escapeShellArgs [
            (lib.getExe pkgs.tuigreet)
            "--time"
            "--remember"
            # 既定の shutdown は root が要り、greeter のユーザーでは失敗する
            "--power-shutdown"
            "${systemctl} poweroff"
            "--power-reboot"
            "${systemctl} reboot"
            # environment.sessionVariables に書くと ssh や tty のセッションにも付く
            "--env"
            "XDG_SESSION_TYPE=wayland"
            "--env"
            "XDG_SESSION_DESKTOP=niri"
            "--env"
            "XDG_CURRENT_DESKTOP=niri"
            # niri-session の警告が tty に出るので journal に送る (journalctl -t niri-session)
            "--cmd"
            "${config.systemd.package}/bin/systemd-cat -t niri-session --stderr-priority=warning ${config.programs.niri.package}/bin/niri-session"
          ];
          user = "greeter";
        };
      };

      # 無いとログイン時に keyring が解錠されない
      security.pam.services.greetd.enableGnomeKeyring = true;
    };
}
