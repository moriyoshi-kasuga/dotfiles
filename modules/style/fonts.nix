_:

let
  # package を関数にして、option の型が pkgs に依存しないようにする。
  # cjk = false のフォントは端末で Noto CJK に fallback させる
  monospaceFonts = {
    maple = {
      family = "Maple Mono Normal NL NF";
      package = pkgs: pkgs.maple-mono.NormalNL-NF;
      cjk = false;
    };
    iosevka = {
      family = "IosevkaTerm Nerd Font Mono";
      package = pkgs: pkgs.nerd-fonts.iosevka-term;
      cjk = false;
    };
    plemoljp = {
      family = "PlemolJP Console NF";
      package = pkgs: pkgs.plemoljp-nf;
      cjk = true;
    };
    "monaspace-neon" = {
      family = "MonaspiceNe Nerd Font Mono";
      package = pkgs: pkgs.nerd-fonts.monaspace;
      cjk = false;
    };
  };

  packages =
    config: pkgs:
    [ (monospaceFonts.${config.style.fonts.monospace}.package pkgs) ]
    ++ (with pkgs; [
      noto-fonts
      noto-fonts-cjk-sans
      noto-fonts-cjk-serif
      noto-fonts-color-emoji
      # NixOS の fonts.enableDefaultPackages と同じもの
      dejavu_fonts
      freefont_ttf
      gyre-fonts
      liberation_ttf
      unifont
    ]);

  options =
    { lib, config, ... }:
    {
      options.style.fonts = {
        monospace = lib.mkOption {
          type = lib.types.enum (builtins.attrNames monospaceFonts);
          default = "maple";
          description = "Monospace programming font used system-wide";
        };
        monospaceFont = lib.mkOption {
          type = lib.types.attrs;
          readOnly = true;
          default = removeAttrs monospaceFonts.${config.style.fonts.monospace} [ "package" ];
          description = "Family name (`family`) and CJK coverage (`cjk`) of style.fonts.monospace";
        };
      };
    };
in
{
  flake.modules.darwin.pc =
    { config, pkgs, ... }:
    {
      imports = [ options ];
      fonts.packages = packages config pkgs;
    };

  flake.modules.nixos.pc =
    {
      pkgs,
      config,
      lib,
      ...
    }:
    {
      imports = [ options ];
      fonts = {
        # 既定のフォントは packages に含めて、darwin とそろえる
        enableDefaultPackages = false;
        packages = packages config pkgs;
        fontconfig.defaultFonts = {
          emoji = [ "Noto Color Emoji" ];
          serif = [
            "Noto Serif CJK JP"
            "Noto Color Emoji"
          ];
          sansSerif = [
            "Noto Sans CJK JP"
            "Noto Color Emoji"
          ];
          # 任せると日本語が KR の字形、絵文字がモノクロになる
          monospace =
            let
              font = config.style.fonts.monospaceFont;
            in
            [ font.family ] ++ lib.optional (!font.cjk) "Noto Sans Mono CJK JP" ++ [ "Noto Color Emoji" ];
        };
      };
    };
}
