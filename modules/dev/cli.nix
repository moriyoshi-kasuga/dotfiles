_:

{
  flake.modules.homeManager.dev =
    { pkgs, ... }:
    {
      programs.man.package = pkgs.man-db;

      home.packages = with pkgs; [
        ripgrep
        xh
        dust
        duf
        tldr
        zip
        unzipNLS
        bottom
        graphviz
      ];

      programs = {
        yazi = {
          enable = true;
          settings = {
            mgr = {
              ratio = [
                0
                3
                4
              ];
            };
          };
          plugins = {
            zoom = pkgs.yaziPlugins.zoom;
          };
          keymap = {
            mgr.prepend_keymap = [
              {
                on = [ "+" ];
                run = "plugin zoom 1";
                desc = "Zoom in preview image";
              }
              {
                on = [ "-" ];
                run = "plugin zoom -1";
                desc = "Zoom out preview image";
              }
            ];
          };
        };
        fd.enable = true;
        bat.enable = true;
        jq.enable = true;

        mise = {
          enable = true;
          # shims は PATH の先頭に入り、global に設定していない nvim や stylua まで横取りする
          globalConfig.settings.activate_shims = false;
          package = pkgs.callPackage ./_mise { };
        };
      };

      home.shellAliases = {
        fdh = "fd -H -E \".git\"";
      };
    };
}
