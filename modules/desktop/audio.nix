_:

let
  # pipewire.service の後に起動し、pipewire の再起動に追従して、
  # 停止時も pipewire より先に終わる (spawn-at-startup だとシャットダウンの度に ABRT していた)
  easyeffects =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      cfg = config.services.easyeffects;
      micPreset = "mic";
    in
    {
      services.easyeffects = {
        enable = true;

        # 出力の処理は使わない。既定 (true) だと、空の出力チェーンでも全アプリの音が
        # easyeffects の仮想 sink を経由する
        settings.EffectsPipelines.processAllOutputs = false;

        # 入力 (USB マイク) にだけ処理をかける。マイクは既定の入力デバイスに追従させる
        # (StreamInputs.useDefaultInputDevice の既定は true)
        preset.input = micPreset;
        extraPresets.${micPreset}.input = {
          # 読み込みには blocklist と plugins_order が要る。各 plugin の書かないキーは既定値になる
          blocklist = [ ];
          plugins_order = [
            "rnnoise#0"
            "compressor#0"
          ];
          "rnnoise#0".output-gain = -20.6;
          "compressor#0" = { };
        };
      };

      # 既定の ExecStop (`easyeffects --quit`) は、ログアウトで niri が先に終わると
      # Wayland につなげずに abort して core dump を残す。本体がすでに終わっていれば
      # 何もせず、生きていれば画面を使わない Qt の platform で終了を伝える
      systemd.user.services.easyeffects.Service.ExecStop = lib.mkForce (
        pkgs.writeShellScript "easyeffects-stop" ''
          [ -n "''${MAINPID:-}" ] || exit 0
          QT_QPA_PLATFORM=offscreen exec ${lib.getExe' cfg.package "easyeffects"} --quit
        ''
      );
    };
in
{
  flake.modules.nixos.pc =
    { config, pkgs, ... }:
    {
      users.users.${config.people.primaryUser}.extraGroups = [
        "audio"
      ];

      security.rtkit.enable = true;
      services.pipewire = {
        enable = true;
        alsa.enable = true;
        alsa.support32Bit = true;
        pulse.enable = true;
        # X11 の bell を鳴らす module は niri-session が取り込んだ DISPLAY で Xwayland
        # (xwayland-satellite) につなぎ、Xwayland が終わると pipewire ごと abort する
        extraConfig.pipewire."10-no-x11-bell"."context.properties"."module.x11.bell" = false;
      };

      people.home.imports = [ easyeffects ];

      environment.systemPackages = with pkgs; [
        alsa-utils
        # pulseaudio パッケージを丸ごと入れると、pipewire-pulse が落ちたときに
        # libpulse が本物の pulseaudio デーモンを autospawn しうるので pactl だけ入れる
        (runCommand "pactl" { } ''
          mkdir -p $out/bin
          ln -s ${pulseaudio}/bin/pactl $out/bin/pactl
        '')
      ];
    };
}
