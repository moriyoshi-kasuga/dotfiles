_:

{
  flake.modules.nixos.pc =
    { config, pkgs, ... }:
    {
      # ATK68 V2 S を WebHID の設定ツールから触れるようにする。
      # ACL を付ける 73-seat-late.rules より前に読ませるため、extraRules (99) ではなく別ファイルにする
      services.udev.packages = [
        (pkgs.writeTextFile {
          name = "atk68-v2s-udev-rules";
          destination = "/etc/udev/rules.d/70-atk68-v2s.rules";
          text = ''
            SUBSYSTEM=="hidraw", ATTRS{idVendor}=="373b", ATTRS{idProduct}=="10c2", TAG+="uaccess"
          '';
        })
      ];

      # マウスの event デバイスを primaryUser が直接読み書きできるようにする。キー入力を読めないよう、キーボードを兼ねるものは除く
      services.udev.extraRules = ''
        SUBSYSTEM=="input", KERNEL=="event*", ENV{ID_INPUT_MOUSE}=="1", ENV{ID_INPUT_KEYBOARD}!="1", OWNER="${config.people.primaryUser}"
      '';
    };
}
