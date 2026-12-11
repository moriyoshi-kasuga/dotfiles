_:

{
  flake.modules.nixos.pc = {
    # Caps Lock を Ctrl にし、Ctrl+, で `、Ctrl+; で ~ を送る。
    # macOS では modules/macos/keyboard.nix の Karabiner-Elements で同じ配置にしている。
    # Caps を xkb で Ctrl にすると keyd には capslock として届き、Caps+, が
    # [control] を通らないので、Caps の変換も keyd でする。
    # [control] に書いたキーは Ctrl を外して送られる (keyd(1))
    services.keyd = {
      enable = true;
      keyboards.default = {
        ids = [ "*" ];
        settings = {
          main.capslock = "layer(control)";
          control = {
            comma = "grave";
            semicolon = "S-grave";
          };
        };
      };
    };
  };
}
