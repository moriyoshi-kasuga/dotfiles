_:

let
  # 画面のない host でも、配布バイナリの実行やネイティブ拡張のビルドに要るライブラリ
  headlessLinuxLibs =
    pkgs: with pkgs; [
      zlib
      zstd
      stdenv.cc.cc
      attr
      bzip2
      libxml2
      acl
      libsodium
      util-linux
      xz
      libelf
      libev
    ];

  # GUI アプリ (Tauri など) のビルドや実行に要るライブラリ
  guiLinuxLibs =
    pkgs: with pkgs; [
      vulkan-loader
      vulkan-tools
      libxcomposite
      libxtst
      libxrandr
      libxext
      libxinerama
      libx11
      libxcursor
      libxfixes
      libxkbcommon
      libxi
      libGL
      libxrender
      mesa
      alsa-lib
      libva
      pipewire
      libxcb
      libxdamage
      libxshmfence
      libxxf86vm
      libinput
      udev
      libevdev
      gdk-pixbuf
      gobject-introspection
      gtk3
      cairo
      at-spi2-atk
      atkmm
      libsoup_3
      harfbuzz
      pango
      pangomm_2_48
      glib
      webkitgtk_4_1
      wayland
      dbus
      # pip で入れた Qt (PyQt5 など) の platform plugin が読み込む
      fontconfig
      freetype
      libxcb-wm
      libxcb-image
      libxcb-keysyms
      libxcb-render-util
    ];

  darwinHome =
    { pkgs, ... }:
    {
      library.libs = [ pkgs.libiconv ];
      home.sessionVariablesExtra = ''
        export SDKROOT="$(xcrun --sdk macosx --show-sdk-path)"
      '';
    };
in
{
  flake.modules.homeManager.dev =
    {
      lib,
      pkgs,
      config,
      ...
    }:
    let
      inherit (config.library) libs;
    in
    {
      options.library.libs = lib.mkOption {
        type = lib.types.listOf lib.types.package;
        default = [ ];
        description = "Libraries installed and exposed to compilers in interactive shells.";
      };

      config = {
        library.libs = with pkgs; [
          curl
          openssl
          libssh
          sqlite
          icu
        ];

        # pkg-config は PKG_CONFIG_PATH を読むツールなので、ライブラリとしては見せない
        home.packages = libs ++ [ pkgs.pkg-config ];
        shell.interactiveVariables = {
          # pathExists で絞ると IFD になるので、無いかもしれないディレクトリも並べる
          PKG_CONFIG_PATH = lib.concatStringsSep ":" [
            (lib.makeSearchPathOutput "dev" "lib/pkgconfig" libs)
            (lib.makeSearchPathOutput "dev" "share/pkgconfig" libs)
          ];
          # LD_LIBRARY_PATH は渡さない。別の nixpkgs で作ったコマンドが、違う glibc のライブラリを読んで壊れる
          LIBRARY_PATH = lib.makeLibraryPath libs;
        };
      };
    };

  # 配布バイナリは dev を入れない host (sv-main など) でも動かす
  flake.modules.nixos.base =
    { pkgs, ... }:
    {
      programs.nix-ld = {
        enable = true;
        libraries = headlessLinuxLibs pkgs;
      };
    };

  flake.modules.nixos.dev =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      guiLibs = lib.optionals config.services.graphical-desktop.enable (guiLinuxLibs pkgs);
    in
    {
      programs.nix-ld.libraries = guiLibs;
      people.home.library.libs = headlessLinuxLibs pkgs ++ guiLibs;
    };

  flake.modules.darwin.dev.people.home.imports = [ darwinHome ];
}
