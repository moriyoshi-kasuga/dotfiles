_:

{
  perSystem =
    { pkgs, ... }:
    {
      checks.ja =
        pkgs.runCommand "ja"
          {
            nativeBuildInputs = [
              pkgs.fish
              pkgs.git
            ];
          }
          ''
            HOME=$TMPDIR fish ${./worktree-test.fish} ${./worktree.fish}
            touch "$out"
          '';
    };

  flake.modules.homeManager.base = {
    programs.git = {
      enable = true;

      settings = {
        init.defaultBranch = "main";
        merge.conflictStyle = "zdiff3";
        push.default = "current";
        # upstream がないと、pull と、ja clean の upstream gone の判定が使えない
        push.autoSetupRemote = true;
        pull.rebase = true;
        fetch.prune = true;
        rebase.autostash = true;
        rebase.updateRefs = true;
        diff.algorithm = "histogram";
        rerere.enabled = true;
        branch.sort = "-committerdate";
        tag.sort = "version:refname";
      };

      # user.name などマシンごとの設定 (README の Setup)
      includes = [ { path = "~/.config/git/local"; } ];
    };

    home.shellAliases = {
      g = "git";
      gb = "git branch";
      gcm = "git commit -m";
      gc = "git switch";
      gcb = "git switch -c";
      gl = "git log --oneline --graph --decorate";
    };

    # 指定した rev より後の commit を古い順に `- <short hash> <subject>` で出す
    programs.fish.functions.glr = {
      description = "List commits after the given rev, oldest first";
      body = "git log --reverse --format='- %h %s' $argv[1].. $argv[2..]";
    };
  };

  flake.modules.homeManager.dev =
    { pkgs, ... }:
    {
      imports = [ ./_delta.nix ];

      home.packages = with pkgs; [
        gh
        prek
      ];

      programs.fish.interactiveShellInit = builtins.readFile ./worktree.fish;
    };
}
