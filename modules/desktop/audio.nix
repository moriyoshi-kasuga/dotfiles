_:

let
  # spawn-at-startup だとシャットダウンのたびに ABRT するので、pipewire に従う service にする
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

        # 既定だと、空の出力チェーンでも全アプリの音が仮想 sink を経由する
        settings.EffectsPipelines.processAllOutputs = false;

        preset.input = micPreset;
        extraPresets.${micPreset}.input = {
          # blocklist と plugins_order が無いと読み込まれない
          blocklist = [ ];
          plugins_order = [
            "deepfilternet#0"
            "autogain#0"
            "compressor#0"
          ];
          "deepfilternet#0" = { };
          "autogain#0".target = -5.0;
          "compressor#0" = { };
        };
      };

      # 既定の ExecStop は、ログアウトで niri が先に終わると Wayland につなげず abort する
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
        # Xwayland が終わると pipewire ごと abort する
        extraConfig.pipewire."10-no-x11-bell"."context.properties"."module.x11.bell" = false;
      };

      people.home.imports = [ easyeffects ];

      environment.systemPackages = with pkgs; [
        alsa-utils
        # pulseaudio を丸ごと入れると、pipewire-pulse が落ちたときに本物のデーモンが autospawn しうる
        (runCommand "pactl" { } ''
          mkdir -p $out/bin
          ln -s ${pulseaudio}/bin/pactl $out/bin/pactl
        '')
      ];
    };
}
