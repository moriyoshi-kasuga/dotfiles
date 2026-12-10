_:

{
  flake.modules.nixos.pc =
    { pkgs, ... }:
    {
      catppuccin.fcitx5.enable = true;

      # XMODIFIERS is not set here: its "@im=fcitx" value makes pam_env warn
      # on every login/sudo ("Expandable variables must be wrapped in {}")
      # since environment.sessionVariables is also exported through
      # /etc/pam/environment. The fcitx5 module already puts it in
      # environment.variables, which niri-session imports into systemd --user.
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
              # 右 Alt の位置のキーは niri の input.kdl (xkb の ctrl:ralt_rctrl) で右 Ctrl になる。
              # 右 Alt のままだと niri の Alt の bind (Alt+F など) を押して離しただけで、
              # fcitx5 が修飾キーの単独押しとみなして IME を on にしてしまう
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
