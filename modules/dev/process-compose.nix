_:

{
  flake.modules.homeManager."process-compose" =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      yaml = pkgs.formats.yaml { };
    in
    {
      home.packages = [ pkgs.process-compose ];

      # TUI からの書き戻しは失敗して log に残るだけになる
      xdg.configFile."process-compose/settings.yaml".source =
        yaml.generate "process-compose-settings.yaml"
          {
            theme = "Catppuccin ${lib.toSentenceCase config.catppuccin.flavor}";
          };

      # j/k/g/G と大文字は既に使われているので割り当てない
      xdg.configFile."process-compose/shortcuts.yaml".source =
        yaml.generate "process-compose-shortcuts.yaml"
          {
            shortcuts = lib.mapAttrs (_: shortcut: { inherit shortcut; }) {
              help = "?";
              quit = "q";
              process_start = "s";
              process_stop = "x";
              process_restart = "r";
              process_info = "i";
              edit_process = "e";
              log_follow = "f";
              log_wrap = "w";
              log_select = "v";
            };
          };
    };
}
