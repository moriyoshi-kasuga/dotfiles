_:

{
  flake.modules.nixos.pc =
    { pkgs, ... }:
    {
      environment.systemPackages = [
        pkgs.brave
      ];

      # Wayland や動画のハードウェアデコードのフラグは nixpkgs の wrapper が付ける
      # (NIXOS_OZONE_WL は niri の module で設定している)。
      # desktop entry の ID は brave-browser.desktop (brave.desktop は無い)
      xdg.mime.defaultApplications = {
        "text/html" = [ "brave-browser.desktop" ];
        "x-scheme-handler/http" = [ "brave-browser.desktop" ];
        "x-scheme-handler/https" = [ "brave-browser.desktop" ];
      };
    };

  flake.modules.darwin.pc.homebrew.casks = [ "brave-browser" ];
}
