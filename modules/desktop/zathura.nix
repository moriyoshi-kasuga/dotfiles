_:

let
  home = {
    catppuccin.zathura.enable = false;
    programs.zathura = {
      enable = true;
      extraConfig = ''
        set zoom-step 20
        set scroll-step 80
        set selection-clipboard clipboard
        set incremental-search true
        set statusbar-home-tilde true
        set window-title-basename true
        set guioptions cshv
        set font "monospace 12"
        set pages-per-row 1
        set first-page-column 1
        set adjust-open "best-fit"
        set scroll-page-aware true
        set scroll-full-overlap 0.01
        set recolor-keephue true
        set recolor-reverse-video true
        set render-loading false
        set window-title-page true

        map u scroll half-up
        map d scroll half-down
        map D toggle_page_mode
        map \ nohlsearch
      '';
    };
  };
in
{
  flake.modules.nixos.pc.people.home.imports = [ home ];
}
