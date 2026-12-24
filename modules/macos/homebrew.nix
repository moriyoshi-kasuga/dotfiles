_:

{
  flake.modules.darwin.pc =
    { config, ... }:
    {
      homebrew = {
        enable = true;
        enableFishIntegration = true;
        user = config.system.primaryUser;
        onActivation = {
          autoUpdate = true;
          # zap だと、一覧から外したアプリのデータまで消える
          cleanup = "uninstall";
        };
        casks = [
          "raycast"
          "visual-studio-code"
          "slack"
          "figma"
          "macfuse"
        ];
      };
    };
}
