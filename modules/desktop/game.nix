_:

{
  flake.modules.nixos.game =
    {
      config,
      pkgs,
      ...
    }:
    let
      # Modrinth App は許可リスト以外の環境変数を消してゲームを起動するので、
      # xdg-open が Thunar などを見つけられない。PATH は渡るので、portal を使う xdg-open を先頭に置く
      xdgOpenPortal = pkgs.writeShellScriptBin "xdg-open" ''
        export NIXOS_XDG_OPEN_USE_PORTAL=1
        exec ${pkgs.xdg-utils}/bin/xdg-open "$@"
      '';
      modrinthApp = pkgs.modrinth-app.overrideAttrs (old: {
        buildCommand = ''
          gappsWrapperArgs+=(--prefix PATH : ${xdgOpenPortal}/bin)
        ''
        + old.buildCommand;
      });
    in
    {
      users.users.${config.people.primaryUser}.extraGroups = [
        "gamemode"
      ];

      environment.systemPackages = with pkgs; [
        r2modman
        modrinthApp
        prismlauncher
        blockbench
      ];

      programs.steam = {
        enable = true;
        remotePlay.openFirewall = true;
        dedicatedServer.openFirewall = true;
        extraCompatPackages = [ pkgs.proton-ge-bin ];
      };
      programs.gamemode.enable = true;
    };
}
