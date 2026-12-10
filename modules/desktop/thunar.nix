_:

let
  # 既定の「ここでターミナルを開く」は exo-open (xfce の helper) で端末を選ぶが、
  # exo は入っていないので何も起きない。wezterm を直接開く
  home = {
    xdg.configFile."Thunar/uca.xml".text = ''
      <?xml version="1.0" encoding="UTF-8"?>
      <actions>
      <action>
        <icon>utilities-terminal</icon>
        <name>Open Terminal Here</name>
        <unique-id>open-terminal-here</unique-id>
        <command>wezterm start --cwd %f</command>
        <description>Open WezTerm in this directory</description>
        <patterns>*</patterns>
        <startup-notify/>
        <directories/>
      </action>
      </actions>
    '';
  };
in
{
  flake.modules.nixos.pc =
    { lib, pkgs, ... }:
    {
      people.home.imports = [ home ];

      programs.thunar = {
        enable = true;
        plugins = with pkgs; [
          thunar-archive-plugin
          thunar-volman
        ];
      };
      programs.xfconf.enable = true;
      services.gvfs.enable = true;
      services.tumbler.enable = true;

      # thunar-archive-plugin は展開や圧縮を外部のアーカイブマネージャに任せる。
      # xarchiver は zip や 7z などの CLI を自分の PATH に持つ
      environment.systemPackages = [ pkgs.xarchiver ];

      xdg.mime.defaultApplications = {
        "inode/directory" = [ "thunar.desktop" ];
      }
      # 決めないと zip は zathura のコミック用 plugin で開かれる
      // lib.genAttrs [
        "application/zip"
        "application/x-7z-compressed"
        "application/vnd.rar"
        "application/x-rar"
        "application/x-tar"
        "application/x-compressed-tar"
        "application/x-bzip2-compressed-tar"
        "application/x-xz-compressed-tar"
        "application/x-zstd-compressed-tar"
        "application/gzip"
        "application/x-bzip2"
        "application/x-xz"
        "application/zstd"
      ] (_: [ "xarchiver.desktop" ]);
    };
}
