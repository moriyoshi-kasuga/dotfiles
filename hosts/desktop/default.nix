{ config, inputs, ... }:

let
  nixos = config.flake.modules.nixos;
  home = config.flake.modules.homeManager;
in
{
  flake.nixosConfigurations.desktop = inputs.nixpkgs.lib.nixosSystem {
    modules = [
      nixos.core
      nixos.base
      nixos.pc
      nixos.dev
      nixos."claude-code"
      nixos.docker
      nixos.vivify
      nixos.amd
      nixos.game
      nixos.iphone
      ./_hardware-configuration.nix
      (
        {
          config,
          lib,
          pkgs,
          ...
        }:
        {
          people.primaryUser = "mori";
          people.flakeHost = "desktop";
          networking.hostName = "Mori-NixOS";

          # hardware configuration の swap に hibernate する
          boot.resumeDevice = (lib.head config.swapDevices).device;
          services.logind.settings.Login.HandlePowerKey = "hibernate";

          # RDNA4 (RX 9060 XT) の amdgpu 修正を早く取り込むため最新カーネルを追う
          boot.kernelPackages = pkgs.linuxPackages_latest;

          boot.kernelParams = [
            "amd_pstate=active"
            # 深い ASPM でオンボード NIC (RTL8125B) のリンクが落ちる
            "pcie_aspm.policy=performance"
            # Chrome や Proton で split lock の検出が頻発して遅くなる。共有ホストでないので不要
            "split_lock_detect=off"
          ];

          # 既定だと 16 並列 x 16 スレッドまで膨らみ、メモリを使い切って固まる
          nix.settings = {
            max-jobs = 4;
            cores = 8;
          };

          # サブボリュームは同じデバイスなので / だけでよい
          services.btrfs.autoScrub = {
            enable = true;
            fileSystems = [ "/" ];
          };

          # discard=async で随時 TRIM している。fstrim は空き領域全体をやり直すだけで 5 から 11 分かかる
          services.fstrim.enable = false;

          # デスクトップでは省電力が要らないので、音の不調の原因から外すため Bluetooth の autosuspend を止める
          boot.extraModprobeConfig = ''
            options btusb enable_autosuspend=0
          '';

          # 入力は USB マイクなので、イヤホンは A2DP のままにする。
          # 既定だとアプリがマイクを開くたびに HFP に切り替わり、Proton のゲームは起動時に全マイクを開く
          services.pipewire.wireplumber.extraConfig."51-bluetooth-no-autoswitch"."wireplumber.settings" = {
            "bluetooth.autoswitch-to-headset-profile" = false;
          };

          # モニターと iGPU の設定。共通の niri 設定の後に読まれる
          desktop.niri.extraConfig = builtins.readFile ./niri.kdl;

          style.fonts.monospace = "monaspace-neon";

          people.home.imports = [
            home.postgresql
            home."process-compose"
            home."lang.bash"
            home."lang.buf"
            home."lang.c"
            home."lang.dockerfile"
            home."lang.github-actions"
            home."lang.elm"
            home."lang.go"
            home."lang.haskell"
            home."lang.java"
            home."lang.just"
            home."lang.lua"
            home."lang.markdown"
            home."lang.nix"
            home."lang.node"
            home."lang.python"
            home."lang.rust"
            home."lang.scala"
            home."lang.toml"
            home."lang.typst"
            home."lang.web"
          ];
        }
      )
    ];
  };
}
