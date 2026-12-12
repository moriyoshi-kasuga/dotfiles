_:

let
  # NixOS の desktop/keyboard.nix と同じ配置。
  # Karabiner がキーボードを奪うと OS 側の修飾キーの変更が効かないので、Caps も Karabiner で変える
  karabiner = {
    profiles = [
      {
        name = "Default";
        selected = true;
        virtual_hid_keyboard.keyboard_type_v2 = "ansi";
        simple_modifications = [
          {
            from.key_code = "caps_lock";
            to = [ { key_code = "left_control"; } ];
          }
        ];
        complex_modifications.rules = [
          {
            description = "Ctrl+, to `, Ctrl+; to ~";
            manipulators = [
              {
                type = "basic";
                from = {
                  key_code = "comma";
                  modifiers.mandatory = [ "control" ];
                };
                to = [ { key_code = "grave_accent_and_tilde"; } ];
              }
              {
                type = "basic";
                from = {
                  key_code = "semicolon";
                  modifiers.mandatory = [ "control" ];
                };
                to = [
                  {
                    key_code = "grave_accent_and_tilde";
                    modifiers = [ "left_shift" ];
                  }
                ];
              }
            ];
          }
        ];
      }
    ];
  };

  home = {
    # read-only なので GUI からは変えられない
    xdg.configFile."karabiner/karabiner.json".text = builtins.toJSON karabiner;
  };
in
{
  flake.modules.darwin.pc = {
    people.home.imports = [ home ];
    homebrew.casks = [ "karabiner-elements" ];

    system.defaults.NSGlobalDomain = {
      ApplePressAndHoldEnabled = false;
      KeyRepeat = 2;
      InitialKeyRepeat = 15;
      NSAutomaticSpellingCorrectionEnabled = false;
      NSAutomaticCapitalizationEnabled = false;
    };
  };
}
