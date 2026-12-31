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
            # 単押しは IME の切り替え、ほかのキーと組み合わせたときは Command のまま。
            # lazy にして、単押しのときに Command の押下をアプリへ送らない
            description = "Left Command alone to Eisuu, Right Command alone to Kana";
            manipulators =
              map
                (
                  { side, key }:
                  {
                    type = "basic";
                    from = {
                      key_code = "${side}_command";
                      modifiers.optional = [ "any" ];
                    };
                    to = [
                      {
                        key_code = "${side}_command";
                        lazy = true;
                      }
                    ];
                    to_if_alone = [ { key_code = key; } ];
                  }
                )
                [
                  {
                    side = "left";
                    key = "japanese_eisuu";
                  }
                  {
                    side = "right";
                    key = "japanese_kana";
                  }
                ];
          }
          {
            # macOS の日本語 IME は変換中の Ctrl+H で文字を消さず、Ctrl+N と Ctrl+P で候補を移動しない。
            # 英字入力のときは端末などに元のキーをそのまま送るため、日本語入力のときだけ変える
            description = "Ctrl+H to Backspace, Ctrl+N to Down, Ctrl+P to Up while Japanese input";
            manipulators =
              map
                (
                  { from, to }:
                  {
                    type = "basic";
                    from = {
                      key_code = from;
                      modifiers.mandatory = [ "control" ];
                    };
                    to = [ { key_code = to; } ];
                    conditions = [
                      {
                        type = "input_source_if";
                        input_sources = [ { language = "^ja$"; } ];
                      }
                    ];
                  }
                )
                [
                  {
                    from = "h";
                    to = "delete_or_backspace";
                  }
                  {
                    from = "n";
                    to = "down_arrow";
                  }
                  {
                    from = "p";
                    to = "up_arrow";
                  }
                ];
          }
        ];
      }
    ];
  };

  home =
    { pkgs, config, ... }:
    let
      file = pkgs.writeText "karabiner.json" (builtins.toJSON karabiner);
    in
    {
      # Karabiner は起動時に karabiner.json へ書き込もうとし、read-only の symlink だと毎回警告を出す。
      # そのため書き込めるコピーを置き、switch のたびに上書きする。GUI で変えた内容は次の switch で消える
      home.activation.karabinerConfig = config.lib.dag.entryAfter [ "linkGeneration" ] ''
        dir="${config.xdg.configHome}/karabiner"
        run mkdir -p "$dir"
        run rm -f "$dir/karabiner.json"
        run install -m 644 ${file} "$dir/karabiner.json"
      '';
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
