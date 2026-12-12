_:

{
  flake.modules.nixos.pc =
    { pkgs, ... }:
    {
      catppuccin.fcitx5.enable = true;

      # XMODIFIERS は pam_env が警告するので書かない。fcitx5 の module が environment.variables に入れる
      environment.sessionVariables = {
        QT_IM_MODULE = "fcitx";
        QT_IM_MODULES = "fcitx";
        SDL_IM_MODULE = "fcitx";
        INPUT_METHOD = "fcitx";
      };

      i18n.inputMethod = {
        enable = true;
        type = "fcitx5";
        fcitx5 = {
          waylandFrontend = true;
          addons = with pkgs; [
            fcitx5-mozc
          ];
          settings = {
            globalOptions = {
              "Hotkey" = {
                TriggerKeys = "";
              };
              # 右 Alt は niri で右 Ctrl にしている。Alt のままだと Alt の bind を離しただけで IME が on になる
              "Hotkey/ActivateKeys" = {
                "0" = "Control+Control_R";
              };
              "Hotkey/DeactivateKeys" = {
                "0" = "Alt+Alt_L";
              };
            };
            inputMethod = {
              GroupOrder = {
                "0" = "Default";
              };
              "Groups/0" = {
                Name = "Default";
                "Default Layout" = "us";
                DefaultIM = "mozc";
              };
              "Groups/0/Items/0" = {
                Name = "keyboard-us";
                Layout = "";
              };
              "Groups/0/Items/1" = {
                Name = "mozc";
                Layout = "";
              };
            };
          };
        };
      };
    };
}
