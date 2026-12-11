_:

let
  # Caps Lock を Ctrl にし、Ctrl+, で `、Ctrl+; で ~ を送る。
  # NixOS では modules/desktop/keyboard.nix の keyd で同じ配置にしている。
  # Karabiner は物理キーボードを奪うので、hidutil やシステム設定の修飾キーの変更は
  # 効かなくなる。Caps の変換も Karabiner の simple_modifications でする。
  # simple_modifications は complex_modifications より先に適用されるので、Caps+, も ` になる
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
    # Karabiner が GUI の変更を書き戻せない read-only の symlink になる。
    # 設定は Nix でだけ変える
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
