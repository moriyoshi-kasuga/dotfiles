_:

{
  flake.modules.homeManager.dev =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      fd = "${lib.getExe pkgs.fd} --hidden --exclude .git";
      bat = "${lib.getExe pkgs.bat} --color=always --style=numbers --line-range=:300";
      tree = "${lib.getExe pkgs.eza} --tree --level=2 --color=always --icons=always";
      accent = config.style.palette.${config.catppuccin.accent};
    in
    {
      programs.fzf = {
        enable = true;
        tmux = {
          enableShellIntegration = true;
          shellIntegrationOptions = [
            "-p 55%,65%"
          ];
        };

        defaultCommand = "${fd} --type f";
        # 色の土台は catppuccin/nix の FZF_DEFAULT_OPTS_FILE で、ここの指定はその後に読まれて上書きする
        defaultOptions = [
          "--bind=ctrl-/:toggle-preview"
        ];
        colors = {
          prompt = accent;
          pointer = accent;
          label = accent;
        };

        fileWidget.command = fd;
        fileWidget.options = [
          "--input-label=' Files '"
          "--preview='test -d {} && ${tree} {} || ${bat} {}'"
        ];
        changeDirWidget.command = "${fd} --type d";
        changeDirWidget.options = [
          "--input-label=' Directories '"
          "--preview='${tree} {}'"
        ];
        historyWidget.options = [
          "--input-label=' History '"
        ];
      };
    };
}
