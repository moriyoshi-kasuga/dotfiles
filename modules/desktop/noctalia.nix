{
  config,
  inputs,
  lib,
  ...
}:

let
  home =
    { config, osConfig, ... }:
    let
      inherit (config.catppuccin) flavor accent;
      c = config.style.palette;
      paletteName = "catppuccin-${flavor}";

      # 内蔵の Catppuccin palette は Mocha + mauve 固定なので、ほかのアプリと同じ
      # flavor と accent から palette を作る。役割の割り当ては内蔵のものに合わせ、
      # primary だけ accent にする。
      # v5.6 の palette の読み込みは dark.terminal が無いと palette 全体を不正とみなし、
      # 警告を出して builtin に戻す (`noctalia theme --theme-json` は別の経路で読むので通ってしまう)。
      # terminal は Catppuccin の端末向けの割り当てに合わせる。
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
      # 同梱のエントリは `noctalia --daemon` を起動するだけで、systemd service で
      # 動いている今は「already running」で失敗する。設定画面も settings.toml に
      # 書いて Nix の設定を上書きするので、launcher から隠す (同じ ID は user 側が勝つ)
      xdg.dataFile."applications/dev.noctalia.Noctalia.desktop".text = ''
        [Desktop Entry]
        Type=Application
        Name=Noctalia
        NoDisplay=true
      '';

      programs.noctalia = {
        enable = true;
        # xdg.configFile で直接置くのと違い、palette が変わると noctalia が再起動される
        customPalettes.${paletteName} = palette;
        # graphical-session.target に紐づく user service にして、落ちたら再起動させる。
        # spawn-at-startup だと再起動されず、ロック中に落ちると復帰できない。
        systemd.enable = true;
        settings = {
          bar.main.enabled = false;
          dock.enabled = false;
          weather.enabled = false;

          shell = {
            font_family = osConfig.style.fonts.monospaceFont.family;

            # ランチャーから起動したアプリを noctalia の scope ではなく
            # app-<id>@<uuid>.service として起動する。noctalia の再起動や
            # OOM kill にアプリが巻き込まれず、oomd もアプリ単位で選べる。
            launch_apps_as_systemd_services = true;

            # 他に polkit エージェントがないので、GUI からの権限要求を受ける
            polkit_agent = true;

            panel = {
              borders = true;
            };

            launcher = {
              categories = false;
              compact = true;
              layout = "simple";
              # 電卓の通貨換算のために第三者のサービスへ問い合わせない
              fetch_exchange_rates = false;
            };

            # niri のアニメーションと揃えて止める。壁紙とロック画面の切り替えは
            # 急に変わると驚くので、それぞれの transition を残す
            animation.enabled = false;

            shadow = {
              direction = "down";
            };
          };

          control_center = {
            sidebar = "none";
            sidebar_section = "none";
          };

          osd.kinds = {
            keyboard_layout = false;
            media = false;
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
  # flake check の eval-configs は評価するだけなので、host ごとにここで build する。
  # - config.toml: upstream の module が build 時に `noctalia config validate` を通す
  # - palette: v5.6 の読み込みは役割の色か terminal が欠けると palette 全体を捨てて builtin に
  #   戻すが、検証する CLI が無い (`noctalia theme --theme-json` は別の経路で通ってしまう)
  #   ので、読み込みが要求するキーを jq で確かめる
  perSystem =
    { system, ... }:
    let
      noctaliaHosts = lib.filterAttrs (
        _: cfg:
        let
          hm = cfg.config.home-manager.users.${cfg.config.people.primaryUser};
        in
        cfg.pkgs.stdenv.hostPlatform.system == system && hm.programs.noctalia.enable
      ) config.flake.nixosConfigurations;

      check =
        cfg:
        let
          hm = cfg.config.home-manager.users.${cfg.config.people.primaryUser};
          palettes = lib.mapAttrsToList (
            name: _: hm.xdg.configFile."noctalia/palettes/${name}.json".source
          ) hm.programs.noctalia.customPalettes;
        in
        cfg.pkgs.runCommand "noctalia-config" { nativeBuildInputs = [ cfg.pkgs.jq ]; } ''
          test -e ${hm.xdg.configFile."noctalia/config.toml".source}
          for palette in ${lib.escapeShellArgs palettes}; do
            jq -e '
              .version == 2
              and (.dark | (
                [ "primary", "on_primary", "secondary", "on_secondary", "tertiary", "on_tertiary",
                  "error", "on_error", "surface", "on_surface", "surface_container",
                  "on_surface_variant", "outline_variant", "shadow", "hover", "on_hover" ]
                | all(. as $k | $root.dark | has($k))
              ))
              and (.dark.terminal | type == "object")
              and (.dark.terminal.normal | length == 8)
              and (.dark.terminal.bright | length == 8)
            ' --argjson root "$(cat "$palette")" "$palette" > /dev/null \
              || { echo "invalid noctalia palette: $palette" >&2; exit 1; }
          done
          touch $out
        '';
    in
    {
      checks = lib.mapAttrs' (
        name: cfg: lib.nameValuePair "noctalia-config-${name}" (check cfg)
      ) noctaliaHosts;
    };

  # noctalia 本体は homeModules.default が programs.noctalia.package として入れる
  flake.modules.nixos.pc = {
    people.home.imports = [
      inputs.noctalia.homeModules.default
      home
    ];

    security.pam.services.noctalia = { };
  };
}
