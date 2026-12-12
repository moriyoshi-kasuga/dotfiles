_:

{
  flake.modules.nixos.pc =
    { pkgs, ... }:
    {
      environment.systemPackages = [
        pkgs.brave
      ];

      # ID は brave-browser.desktop (brave.desktop は無い)
      xdg.mime.defaultApplications = {
        "text/html" = [ "brave-browser.desktop" ];
        "x-scheme-handler/http" = [ "brave-browser.desktop" ];
        "x-scheme-handler/https" = [ "brave-browser.desktop" ];
      };
    };

  flake.modules.darwin.pc.homebrew.casks = [ "brave-browser" ];
}
