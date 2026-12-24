_:

let
  wallpaper =
    pkgs:
    pkgs.fetchurl {
      name = "wallpaper.png";
      url = "https://raw.githubusercontent.com/dharmx/walls/e8d8a42e4fbecb2cf9619995edbc7ce19610bbd8/abstract/a_black_and_white_logo.png";
      hash = "sha256-gf8v9R2bP/F59Xd8S/gY05c9hFAIM8viWAlTQLBOF+A=";
    };

  darwinHome =
    { pkgs, ... }:
    {
      # ログインしたときと、壁紙を変えて適用したときに設定する
      launchd.agents.wallpaper = {
        enable = true;
        config = {
          ProgramArguments = [
            "/usr/bin/osascript"
            "-e"
            ''
              tell application "System Events"
                repeat with d in desktops
                  tell d
                    set picture to "${wallpaper pkgs}"
                    set |picture scaling| to 0
                  end tell
                end repeat
              end tell
            ''
          ];
          RunAtLoad = true;
        };
      };
    };

  linuxHome =
    { config, pkgs, ... }:
    {
      # store のパスを noctalia が state に保存すると、GC で消える。リンク経由で渡す
      xdg.dataFile."wallpaper.png".source = wallpaper pkgs;

      # noctalia の UI や msg で壁紙を選ぶと、state に保存されたほうが優先される
      programs.noctalia.settings.wallpaper.default.path = "${config.xdg.dataHome}/wallpaper.png";
    };
in
{
  flake.modules.darwin.pc.people.home.imports = [ darwinHome ];
  flake.modules.nixos.pc.people.home.imports = [ linuxHome ];
}
