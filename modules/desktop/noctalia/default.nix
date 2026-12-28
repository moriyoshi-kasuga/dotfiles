{ lib, ... }:

let
  home =
    { config, osConfig, ... }:
    let
      inherit (config.catppuccin) flavor accent;
      c = config.style.palette;
      paletteName = "catppuccin-${flavor}";

      # 内蔵の Catppuccin は Mocha + mauve 固定なので、ほかのアプリと同じ flavor と accent で作る。
      # terminal が無いと palette 全体が捨てられる
      palette = {
        version = 2;
        base = "Catppuccin";
        dark = {
          primary = c.${accent};
          on_primary = c.crust;
          secondary = c.peach;
          on_secondary = c.crust;
          tertiary = c.teal;
          on_tertiary = c.crust;
          error = c.red;
          on_error = c.crust;
          surface = c.base;
          on_surface = c.text;
          surface_container = c.surface0;
          on_surface_variant = c.subtext1;
          outline_variant = c.surface2;
          shadow = c.crust;
          hover = c.teal;
          on_hover = c.crust;
          terminal = {
            background = c.base;
            foreground = c.text;
            cursor = c.rosewater;
            cursor_text = c.base;
            selection_bg = c.surface2;
            selection_fg = c.text;
            normal = {
              black = c.surface1;
              inherit (c)
                red
                green
                yellow
                blue
                ;
              magenta = c.pink;
              cyan = c.teal;
              white = c.subtext1;
            };
            bright = {
              black = c.surface2;
              inherit (c)
                red
                green
                yellow
                blue
                ;
              magenta = c.pink;
              cyan = c.teal;
              white = c.subtext0;
            };
          };
        };
      };
    in
    {
      # 同梱のエントリは service と二重起動して失敗するので、launcher から隠す
      xdg.dataFile."applications/dev.noctalia.Noctalia.desktop".text = ''
        [Desktop Entry]
        Type=Application
        Name=Noctalia
        NoDisplay=true
      '';

      # この場所の plugin は source を宣言しなくても見つかる
      xdg.dataFile."noctalia/plugins/open-path".source = ./open-path;

      programs.noctalia = {
        enable = true;
        customPalettes.${paletteName} = palette;
        # spawn-at-startup だと、ロック中に落ちたとき復帰できない
        systemd.enable = true;
        settings = {
          bar.main.enabled = false;
          dock.enabled = false;
          weather.enabled = false;
          plugins.enabled = [ "mori/open-path" ];

          shell = {
            font_family = osConfig.style.fonts.monospaceFont.family;

            # noctalia の再起動や OOM kill にアプリを巻き込まない
            launch_apps_as_systemd_services = true;

            # 入力欄で Ctrl-W などの行編集キーを使う。Ctrl-A は全選択でなく行頭への移動になる
            readline_shortcuts = true;

            # 他に polkit エージェントがない
            polkit_agent = true;

            panel = {
              borders = true;
            };

            launcher = {
              categories = false;
              compact = true;
              layout = "simple";
              fetch_exchange_rates = false;
            };

            # niri に揃えて止める。壁紙とロック画面の transition は残る
            animation.enabled = false;

            shadow = {
              direction = "down";
            };
          };

          control_center = {
            sidebar = "none";
            sidebar_section = "none";
            shortcuts = map (type: { inherit type; }) [
              "wifi"
              "bluetooth"
              "notification"
              "power_profile"
              "mic_mute"
            ];
          };

          osd.kinds = {
            keyboard_layout = false;
            media = false;
          };

          idle.behavior = {
            lock = {
              timeout = 1800;
              action = "lock";
            };
            screen-off = {
              timeout = 1860;
              action = "screen_off";
            };
          };

          theme = {
            source = "custom";
            custom_palette = paletteName;
          };

          wallpaper = {
            enabled = true;
            automation = {
              enabled = false;
            };
          };

          audio = {
            enable_sounds = true;
          };
        };
      };
    };
in
{
  perSystem =
    { pkgs, ... }:
    {
      checks = lib.optionalAttrs pkgs.stdenv.hostPlatform.isLinux {
        noctalia-plugins = pkgs.runCommand "noctalia-plugins" { nativeBuildInputs = [ pkgs.noctalia ]; } ''
          export HOME=$TMPDIR
          noctalia plugins lint ${./open-path}
          touch "$out"
        '';
      };
    };

  flake.modules.nixos.pc = {
    people.home.imports = [ home ];

    security.pam.services.noctalia = { };
  };
}
