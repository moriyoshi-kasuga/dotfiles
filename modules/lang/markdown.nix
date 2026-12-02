_:

{
  flake.modules.homeManager."lang.markdown" =
    { pkgs, ... }:
    {
      programs.neovim.extraPackages = [ pkgs.rumdl ];

      # Markdown からスライドを作る
      home.packages = [ pkgs.marp-cli ];

      # Notion に貼る文書では H1 を複数使うので、見出しのレベルを書き換える rule を切る。
      # MD025 は 2 つ目以降の H1 を H2 に下げ、MD001 は飛ばしたレベルを詰める
      xdg.configFile."rumdl/rumdl.toml".source = (pkgs.formats.toml { }).generate "rumdl.toml" {
        global.disable = [
          "MD001"
          "MD025"
        ];
      };
    };
}
