{ inputs, ... }:

let
  # store のパスを渡すと noctalia が state に保存し、GC で消える。リンク経由で渡す
  wallpapersDir = config: "${config.xdg.dataHome}/wallpapers";

  commonHome = {
    xdg.dataFile."wallpapers".source = inputs.wallpapers;
  };

  # 自動の切り替えで選ばないフォルダ
  excludedDirs = [
    # 急に出ると驚く・不安になる画像を含む
    "apocalypse"
    "decay"
    "dreamcore"
    "evangelion"
    "girl"
    "halloween"
    "manga"
    "weirdcore"
    # 壁紙に向かない画像 (favicon、小さいアイコン、ほぼ黒一色の画面など)
    "devicons"
    "docs"
    "jackb"
    "logo"
  ];

  mkRotateScript =
    config: pkgs: setWallpaper:
    pkgs.writeShellApplication {
      name = "wallpaper-rotate";
      runtimeInputs = [
        pkgs.coreutils
        pkgs.fd
        pkgs.yazi
      ];
      runtimeEnv = {
        WALLPAPER_SRC = wallpapersDir config;
        SET_WALLPAPER = setWallpaper;
        WALLPAPER_EXCLUDE = builtins.concatStringsSep " " excludedDirs;
      };
      text = builtins.readFile ./wallpaper-rotate.sh;
    };

  darwinHome =
    { config, pkgs, ... }:
    let
      rotateScript = mkRotateScript config pkgs (
        pkgs.writeShellScript "set-wallpaper" ''
          /usr/bin/osascript \
            -e "tell application \"System Events\"" \
            -e "repeat with d in desktops" \
            -e "tell d" \
            -e "set picture to \"$1\"" \
            -e "set |picture scaling| to 0" \
            -e "end tell" \
            -e "end repeat" \
            -e "end tell"
        ''
      );
    in
    {
      home.packages = [ rotateScript ];

      launchd.agents.wallpaper-rotate = {
        enable = true;
        config = {
          ProgramArguments = [ "${rotateScript}/bin/wallpaper-rotate" ];
          StartInterval = 5 * 60;
          RunAtLoad = true;
        };
      };
    };

  linuxHome =
    { config, pkgs, ... }:
    let
      rotateScript = mkRotateScript config pkgs (
        pkgs.writeShellScript "set-wallpaper" ''
          noctalia msg wallpaper-set "$1"
        ''
      );
    in
    {
      home.packages = [ rotateScript ];

      programs.noctalia.settings.wallpaper.directory = wallpapersDir config;

      systemd.user.timers."wallpaper" = {
        Unit.Description = "Wallpaper rotation timer";
        Timer = {
          OnBootSec = "5m";
          OnUnitActiveSec = "5m";
        };
        Install.WantedBy = [ "timers.target" ];
      };

      systemd.user.services."wallpaper" = {
        Unit.Description = "Rotate wallpaper";
        Service = {
          Type = "oneshot";
          ExecStart = "${rotateScript}/bin/wallpaper-rotate";
        };
      };
    };
in
{
  flake.modules.darwin.pc.people.home.imports = [
    commonHome
    darwinHome
  ];
  flake.modules.nixos.pc.people.home.imports = [
    commonHome
    linuxHome
  ];
}
