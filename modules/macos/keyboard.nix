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
          {
            # macOS の日本語 IME は変換中の Ctrl+H で文字を消さない。
            # 英字入力のときは端末などに Ctrl+H をそのまま送るため、日本語入力のときだけ変える
            description = "Ctrl+H to Backspace while Japanese input";
            manipulators = [
              {
                type = "basic";
                from = {
                  key_code = "h";
                  modifiers.mandatory = [ "control" ];
                };
                to = [ { key_code = "delete_or_backspace"; } ];
                conditions = [
                  {
                    type = "input_source_if";
                    input_sources = [ { language = "^ja$"; } ];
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
