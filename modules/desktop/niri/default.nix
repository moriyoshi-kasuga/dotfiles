{ config, lib, ... }:

let
  # config.kdl はこの順に config/*.kdl を include し、その後に Nix の値から作る
  # config (generatedConfigs) を include する。後の include ほど優先されるので、
  # ホスト固有の設定 (host.kdl) は最後に置く。
  sharedConfigs = [
    "misc"
    "input"
    "layout"
    "windows"
    "binds"
  ];
in
{
  # flake check の eval-configs は評価するだけなので、niri validate を通す configDir は
  # host ごとにここで build する
  perSystem =
    { system, ... }:
    let
      niriHosts = lib.filterAttrs (
        _: cfg: cfg.config.programs.niri.enable && cfg.pkgs.stdenv.hostPlatform.system == system
      ) config.flake.nixosConfigurations;
    in
    {
      checks = lib.mapAttrs' (
        name: cfg: lib.nameValuePair "niri-config-${name}" cfg.config.desktop.niri.configDir
      ) niriHosts;
    };

  flake.modules.nixos.pc =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      cfg = config.desktop.niri;
      inherit (config.catppuccin) cursors;
      cursorSize = 24;
      # style.palette は home-manager 側の option なので primaryUser から読む
      palette = config.home-manager.users.${config.people.primaryUser}.style.palette;

      generatedConfigs = [
        {
          # 他の cursor 設定は misc.kdl にあり、include 間でプロパティごとにマージされる
          name = "cursor";
          text = ''
            cursor {
              xcursor-theme "catppuccin-${cursors.flavor}-${cursors.accent}-cursors"
              xcursor-size ${toString cursorSize}
            }
          '';
        }
        {
          # 書かないと niri の既定の色 (浮動ウィンドウの枠はオレンジ、overview の背景はグレー) になる。
          # 枠は windows.kdl の浮動ウィンドウにだけ付ける
          name = "colors";
          text = ''
            layout {
              border {
                active-color "${palette.${config.catppuccin.accent}}"
                inactive-color "${palette.surface1}"
              }
            }

            overview {
              backdrop-color "${palette.crust}"
            }
          '';
        }
      ]
      ++ lib.optional (cfg.extraConfig != "") {
        name = "host";
        text = cfg.extraConfig;
      };

      includedConfigs = sharedConfigs ++ map (c: c.name) generatedConfigs;

      configKdl = pkgs.writeText "config.kdl" (
        lib.concatMapStrings (name: "include \"config/${name}.kdl\"\n") includedConfigs
      );

      # 壊れた KDL を deploy しないよう、ビルド時に niri validate を通す
      configDir =
        pkgs.runCommand "niri-config" { nativeBuildInputs = [ config.programs.niri.package ]; }
          ''
            mkdir -p $out/config
            cp ${configKdl} $out/config.kdl
            ${lib.concatMapStrings (name: "cp ${./. + "/${name}.kdl"} $out/config/${name}.kdl\n") sharedConfigs}
            ${lib.concatMapStrings (
              c: "cp ${pkgs.writeText "${c.name}.kdl" c.text} $out/config/${c.name}.kdl\n"
            ) generatedConfigs}
            HOME=$TMPDIR niri validate -c $out/config.kdl
          '';

      home = {
        # 画像と動画の viewer。mpv は catppuccin/nix の theme をそのまま使う。
        # imv の theme は catppuccin/nix だと IFD でビルドされ、Mac で flake check が通らないので、
        # 同じ 3 色 (catppuccin/imv の imv.tera) を palette から書く
        programs.imv = {
          enable = true;
          settings.options = lib.mapAttrs (_: color: lib.removePrefix "#" palette.${color}) {
            background = "base";
            overlay_text_color = "text";
            overlay_background_color = "crust";
          };
        };
        catppuccin.imv.enable = false;
        programs.mpv.enable = true;

        # niri が渡す XCURSOR_THEME を読まない GTK と Chromium 系のアプリは、
        # settings portal (dconf) と settings.ini から cursor を読む。
        # 書かないと portal が既定の Adwaita を返すので、同じ theme と size を書かせる
        catppuccin.cursors.enable = true;
        home.pointerCursor = {
          size = cursorSize;
          gtk.enable = true;
        };

        home.file = builtins.listToAttrs (
          map (path: {
            name = ".config/niri/${path}";
            value = {
              source = "${configDir}/${path}";
              force = true;
            };
          }) ([ "config.kdl" ] ++ map (name: "config/${name}.kdl") includedConfigs)
        );
      };
    in
    {
      options.desktop.niri = {
        extraConfig = lib.mkOption {
          type = lib.types.lines;
          default = "";
          description = "Host-specific niri config (outputs, DRM devices, ...), included after the shared config.";
        };

        configDir = lib.mkOption {
          type = lib.types.package;
          readOnly = true;
          internal = true;
          description = "Validated niri config directory. Built by `nix flake check` as well.";
        };
      };

      config = {
        desktop.niri.configDir = configDir;

        # cursor の theme は上の generatedConfigs で xcursor-theme として使う
        catppuccin.cursors.enable = true;

        people.home.imports = [ home ];

        programs.niri.enable = true;
        programs.xwayland.enable = true;
        programs.dconf.enable = true;

        # 画像は既定のアプリを決めないと、MimeType を持つ noctalia の
        # 画像注釈ツール (launcher には出ない) で開かれる
        xdg.mime.defaultApplications = lib.genAttrs [
          "image/png"
          "image/jpeg"
          "image/gif"
          "image/webp"
          "image/bmp"
          "image/tiff"
          "image/svg+xml"
          "image/avif"
          "image/heif"
          "image/jxl"
        ] (_: [ "imv.desktop" ]);

        environment.systemPackages = with pkgs; [
          xwayland-satellite
          libnotify
          brightnessctl
        ];

        # FileChooser は gtk portal にする。programs.niri の既定 (useNautilus) だと
        # gnome portal が Nautilus を開き、ファイルマネージャ (Thunar) と別物になる。
        # false にすると programs.niri 自身が niri-portals.conf の FileChooser を gtk にする
        # (gtk portal は programs.niri が入れる)
        programs.niri.useNautilus = false;

        xdg.portal.xdgOpenUsePortal = true;

        # XDG_SESSION_TYPE や XDG_CURRENT_DESKTOP は niri --session が自分で設定し、
        # greetd のセッションにだけ渡している (modules/desktop/greetd.nix)。
        # ここに書くと /etc/pam/environment 経由で ssh や tty のセッションにまで付く。
        # SDL_VIDEODRIVER も強制しない: Steam のネイティブゲーム (Unity など) が
        # Wayland バックエンドで落ちるので、SDL 自身の選択 (X11 なら xwayland-satellite) に任せる。
        environment.sessionVariables = {
          CLUTTER_BACKEND = "wayland";

          # Chromium / Electron
          NIXOS_OZONE_WL = "1";
          ELECTRON_OZONE_PLATFORM_HINT = "auto";
        };
      };
    };
}
