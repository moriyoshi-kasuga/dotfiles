_:

{
  flake.modules.homeManager."lang.markdown" =
    { pkgs, ... }:
    {
      programs.neovim.extraPackages = [ pkgs.rumdl ];

      home.packages = [ pkgs.marp-cli ];

      # Notion に貼る文書は H1 を複数使うので、見出しを書き換える rule を切る
      xdg.configFile."rumdl/rumdl.toml".source = (pkgs.formats.toml { }).generate "rumdl.toml" {
        global.disable = [
          "MD001"
          "MD025"
        ];
      };
    };
}
