_:

let
  # macOS と Linux で同じ名前のコマンドを使えるようにする shim
  darwinNotify =
    { pkgs, ... }:
    {
      home.packages = [
        (pkgs.writeShellScriptBin "notify" ''
          osascript -e "display notification \"$1\" with title \"''\${2:-Notification}\""
        '')
      ];
    };

  darwinOpen =
    { pkgs, ... }:
    {
      home.packages = [
        (pkgs.writeShellScriptBin "xdg-open" ''
          exec /usr/bin/open "$@"
        '')
      ];
    };

  linuxNotify =
    { pkgs, ... }:
    {
      home.packages = [
        (pkgs.writeShellScriptBin "notify" ''
          : "''${DBUS_SESSION_BUS_ADDRESS:=unix:path=/run/user/$(${pkgs.coreutils}/bin/id -u)/bus}"
          export DBUS_SESSION_BUS_ADDRESS
          if [ $# -eq 1 ]; then
            ${pkgs.libnotify}/bin/notify-send --urgency normal --expire-time=5000 \
              --category=x-generic --icon=dialog-information "$1"
          else
            ${pkgs.libnotify}/bin/notify-send --urgency normal --expire-time=5000 \
              --category=x-generic --icon=dialog-information --app-name "$2" "$1"
          fi
        '')
      ];
    };

  # クリップボードと open は画面のある host でだけ意味がある
  linuxDesktop =
    { pkgs, ... }:
    {
      home.packages = with pkgs; [
        wl-clipboard
        xdg-utils
        (writeShellScriptBin "pbpaste" ''
          ${wl-clipboard}/bin/wl-paste --no-newline
        '')
        # 型を指定しないと、wl-copy が中身から ruby などと推定して text/plain を出さない
        (writeShellScriptBin "pbcopy" ''
          ${wl-clipboard}/bin/wl-copy --type text/plain
        '')
        (writeShellScriptBin "open" ''
          ${xdg-utils}/bin/xdg-open "$@"
        '')
      ];
    };
in
{
  flake.modules.homeManager.base =
    { pkgs, ... }:
    {
      home.packages = [ pkgs.coreutils ];
    };

  flake.modules.darwin.dev.people.home.imports = [ darwinNotify ];
  flake.modules.darwin.pc.people.home.imports = [ darwinOpen ];
  flake.modules.nixos.dev.people.home.imports = [ linuxNotify ];
  flake.modules.nixos.pc.people.home.imports = [ linuxDesktop ];
}
