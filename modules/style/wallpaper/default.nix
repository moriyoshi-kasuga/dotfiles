{ inputs, ... }:

let
  # 壁紙は store のパスではなく、input を指すリンク (~/.local/share/wallpapers) から渡す。
  # 渡したパスは noctalia などが state に保存するので、store のパスだと input の更新と GC で消える。
  wallpapersDir = config: "${config.xdg.dataHome}/wallpapers";

  commonHome = {
    xdg.dataFile."wallpapers".source = inputs.wallpapers;
  };

  # 自動の切り替えで選ばない、壁紙リポジトリ直下のフォルダ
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

  # setWallpaper は画像のパスを 1 つ受け取って壁紙にする実行ファイルで、OS ごとに用意する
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

  # 壁紙の表示は noctalia (desktop/noctalia.nix、同じ nixos.pc) に任せる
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

      # noctalia の壁紙の一覧 (launcher の /wall など) にも同じ壁紙を出す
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
