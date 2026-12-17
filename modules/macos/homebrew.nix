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
          cleanup = "zap";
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
