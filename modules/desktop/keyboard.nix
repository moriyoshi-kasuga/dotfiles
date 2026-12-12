_:

{
  flake.modules.nixos.pc = {
    # macOS の macos/keyboard.nix と同じ配置。
    # xkb で Caps を Ctrl にすると Caps+, が [control] を通らないので、keyd で変える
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
