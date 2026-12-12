_:

{
  # LD_LIBRARY_PATH などは対話シェルにだけ渡す。
  # home.sessionVariables だと niri-session 経由で GUI アプリに漏れ、違うライブラリを読み込む
  flake.modules.homeManager.dev =
    { config, lib, ... }:
    let
      vars = config.shell.interactiveVariables;
    in
    {
      options.shell.interactiveVariables = lib.mkOption {
        type = lib.types.attrsOf lib.types.str;
        default = { };
        description = "Environment variables exported only in interactive shells.";
      };

      config.programs.fish.interactiveShellInit = lib.concatStrings (
        lib.mapAttrsToList (name: value: "set -gx ${name} ${lib.escapeShellArg value}\n") vars
      );
    };
}
