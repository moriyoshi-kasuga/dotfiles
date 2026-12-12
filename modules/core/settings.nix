{ inputs, ... }:

let
  common.nix = {
    settings = {
      experimental-features = [
        "nix-command"
        "flakes"
      ];
      download-buffer-size = 268435456;
      http-connections = 64;
      max-substitution-jobs = 32;
      min-free = 5 * 1024 * 1024 * 1024;
      max-free = 20 * 1024 * 1024 * 1024;
    };
    optimise.automatic = true;
    registry.nixpkgs.flake = inputs.nixpkgs;
  };
in
{
  flake.modules.nixos.core =
    { pkgs, ... }:
    {
      imports = [ common ];

      nix = {
        package = pkgs.nixVersions.latest;
        channel.enable = false;
        # ビルド中も対話的な処理を優先させる
        daemonCPUSchedPolicy = "batch";
        daemonIOSchedClass = "idle";
      };

      # ビルドが暴走したとき、止まるのをデスクトップではなくビルド側にする
      systemd.services.nix-daemon.serviceConfig = {
        MemoryHigh = "60%";
        MemoryMax = "80%";
      };
    };

  flake.modules.darwin.core = {
    imports = [ common ];
  };
}
