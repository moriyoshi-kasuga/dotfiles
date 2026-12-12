_:

let
  home =
    {
      pkgs,
      config,
      lib,
      ...
    }:
    let
      c = config.style.palette;

      # GTK の色を Kvantum の Catppuccin に揃える。dconf の accent-color では accent を表せない
      gtkColors = {
        accent_color = c.${config.catppuccin.accent};
        accent_bg_color = c.${config.catppuccin.accent};
        accent_fg_color = c.crust;
        destructive_color = c.red;
        destructive_bg_color = c.red;
        destructive_fg_color = c.crust;
        success_color = c.green;
        success_bg_color = c.green;
        success_fg_color = c.crust;
        warning_color = c.yellow;
        warning_bg_color = c.yellow;
        warning_fg_color = c.crust;
        error_color = c.red;
        error_bg_color = c.red;
        error_fg_color = c.crust;
        window_bg_color = c.base;
        window_fg_color = c.text;
        view_bg_color = c.mantle;
        view_fg_color = c.text;
        headerbar_bg_color = c.mantle;
        headerbar_fg_color = c.text;
        headerbar_backdrop_color = c.mantle;
        sidebar_bg_color = c.mantle;
        sidebar_fg_color = c.text;
        sidebar_backdrop_color = c.mantle;
        card_bg_color = c.surface0;
        card_fg_color = c.text;
        popover_bg_color = c.surface0;
        popover_fg_color = c.text;
        dialog_bg_color = c.base;
        dialog_fg_color = c.text;
      };
      gtkCss = lib.concatStrings (
        lib.mapAttrsToList (name: color: "@define-color ${name} ${color};\n") gtkColors
      );

      qtctSettings = {
        Appearance = {
          style = "kvantum";
          icon_theme = config.gtk.iconTheme.name;
        };
        Interface = {
          buttonbox_layout = 0;
          menus_have_icons = true;
          toolbutton_style = 4;
        };
      };
    in
    {
      # catppuccin の Kvantum theme は home-manager の qt.enable を条件に生成される
      qt = {
        enable = true;
        platformTheme.name = "qtct";
        style.name = "kvantum";
        qt5ctSettings = qtctSettings;
        qt6ctSettings = qtctSettings;
      };

      gtk = {
        enable = true;
        colorScheme = "dark";
        theme = {
          name = "adw-gtk3-dark";
          package = pkgs.adw-gtk3;
        };
        gtk3.extraCss = gtkCss;
        gtk4.extraCss = gtkCss;
      };
    };
in
{
  flake.modules.nixos.pc = {
    people.home.imports = [ home ];

    environment.sessionVariables = {
      QT_QPA_PLATFORM = "wayland;xcb";
      QT_WAYLAND_DISABLE_WINDOWDECORATION = "1";
    };
  };
}
