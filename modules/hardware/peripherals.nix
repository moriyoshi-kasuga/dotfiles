_:

{
  flake.modules.nixos.pc =
    { pkgs, ... }:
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
    };
}
