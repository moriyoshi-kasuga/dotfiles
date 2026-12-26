{ config, lib, ... }:

let
  # この順に include し、その後に generatedConfigs を include する。後のものほど優先される
  sharedConfigs = [
    "misc"
    "input"
    "layout"
    "windows"
    "binds"
  ];
in
{
  # eval-configs は評価だけで build しないので、niri validate を通す configDir をここで build する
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
          # 残りの cursor 設定は misc.kdl にあり、プロパティごとにマージされる
          name = "cursor";
          text = ''
            cursor {
              xcursor-theme "catppuccin-${cursors.flavor}-${cursors.accent}-cursors"
              xcursor-size ${toString cursorSize}
            }
          '';
        }
        {
          # 書かないと niri の既定の色になる。枠は windows.kdl で浮動ウィンドウにだけ付ける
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

      imvCopyPath = pkgs.writeShellScript "_imv-copy-path" ''
        ${pkgs.coreutils}/bin/realpath --no-symlinks -- "$imv_current_file" \
          | ${pkgs.wl-clipboard}/bin/wl-copy --trim-newline --type text/plain
      '';

      home = {
        # catppuccin/nix の imv の theme は IFD で、Mac の flake check が通らない。同じ 3 色を palette から書く
        programs.imv = {
          enable = true;
          settings.options = lib.mapAttrs (_: color: lib.removePrefix "#" palette.${color}) {
            background = "base";
            overlay_text_color = "text";
            overlay_background_color = "crust";
          };
          settings.binds.y = "exec ${imvCopyPath}";
        };
        catppuccin.imv.enable = false;
        programs.mpv.enable = true;

        # GTK と Chromium 系は XCURSOR_THEME を読まず、portal と settings.ini から cursor を読む
        catppuccin.cursors.enable = true;
        catppuccin.sources.cursors = pkgs.catppuccin-cursors;
        home.pointerCursor = {
          enable = true;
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
        # catppuccin/nix の版は cache.nixos.org になく、更新のたびに build が走る
        catppuccin.sources.cursors = pkgs.catppuccin-cursors;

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

        # 既定では FileChooser が Nautilus になる。false で gtk portal になる
        programs.niri.useNautilus = false;

        xdg.portal.xdgOpenUsePortal = true;

        # ssh や tty のセッションにも付くので、XDG_SESSION_TYPE などは greetd.nix で渡す。
        # SDL_VIDEODRIVER は Steam のネイティブゲームが Wayland で落ちるので強制しない
        environment.sessionVariables = {
          CLUTTER_BACKEND = "wayland";

          # Chromium / Electron
          NIXOS_OZONE_WL = "1";
          ELECTRON_OZONE_PLATFORM_HINT = "auto";
        };
      };
    };
}
