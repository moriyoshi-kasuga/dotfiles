{ lib, ... }:

let
  # permissions と PreToolUse の guard の両方で使う。別名も並べる
  # deniedCommands は止め、askedCommands は実行前にユーザーへ確認する
  deniedCommands = [
    # 権限昇格
    "sudo"
    "su"
    "doas"
    "run0"
    "pkexec"
    # system の適用
    "nixos-rebuild switch"
    "nixos-rebuild boot"
    "nixos-rebuild test"
    "darwin-rebuild switch"
    "darwin-rebuild activate"
    "nh os switch"
    "nh os boot"
    "nh os test"
    "nh os rollback"
    "nh darwin switch"
    "terraform"
    # 公開
    "cargo publish"
    "cargo release"
    "cargo yank"
    "cargo owner"
    "npm publish"
    "pnpm publish"
    "deno publish"
    "docker push"
    "docker image push"
    "docker compose push"
    # Github への書き込みで危険なもの。
    "gh repo delete"
    "gh secret set"
  ];
  askedCommands = [
    # GitHub への書き込みで、許可したリポジトリでも確認するもの
    "gh pr merge"
    # リポジトリに紐づかない書き込み
    "gh repo create"
    "gh repo new"
    "gh gist create"
    "gh gist new"
  ];
  # 許可したリポジトリへの書き込みだけを通すもの。-R owner/repo がなければ止め、
  # 許可していないリポジトリなら確認する。git push と gh api は guard の中で判定する
  repoCommands = [
    "gh pr create"
    "gh pr new"
    "gh pr comment"
    "gh pr review"
    "gh pr close"
    "gh pr edit"
    "gh issue create"
    "gh issue new"
    "gh issue comment"
    "gh issue close"
    "gh issue edit"
    "gh release create"
    "gh release new"
    "gh workflow run"
  ];
  # 公開してよいリポジトリだけを書く。非公開のものは allowedReposFile に書く
  allowedRepos = [
    "moriyoshi-kasuga/dotfiles"
  ];
  # root 所有（644）で手で置く。1行に1つの owner/repo を書き、# から行末はコメント
  allowedReposFile = "/etc/claude-code/allowed-repos";
  guardedReads = [
    ".env"
    ".env.*"
  ];
  guardedEdits = [
    ".env"
    ".env.*"
  ];

  mkGuard =
    pkgs:
    {
      allowedRepos,
      allowedReposFile,
    }:
    pkgs.writeShellApplication {
      name = "claude-pre-tool-use-guard";
      runtimeInputs = [
        pkgs.jq
        pkgs.shfmt
        pkgs.gnugrep
        pkgs.coreutils
        pkgs.git
      ];
      runtimeEnv = {
        DENIED_COMMANDS = lib.concatLines deniedCommands;
        ASKED_COMMANDS = lib.concatLines askedCommands;
        REPO_COMMANDS = lib.concatLines repoCommands;
        ALLOWED_REPOS = lib.concatLines allowedRepos;
        ALLOWED_REPOS_FILE = allowedReposFile;
        GUARDED_READS = lib.concatLines guardedReads;
        GUARDED_EDITS = lib.concatLines guardedEdits;
      };
      text = builtins.readFile ./pre-tool-use-guard.sh;
    };

  home =
    { pkgs, ... }:
    {
      programs.claude-code.settings = {
        permissions.deny =
          map (c: "Bash(${c} *)") deniedCommands
          ++ map (g: "Read(${g})") guardedReads
          ++ map (g: "Edit(${g})") guardedEdits;
        permissions.ask = map (c: "Bash(${c} *)") askedCommands;

        hooks.PreToolUse = [
          {
            matcher = "Bash|Read|Edit|MultiEdit|Write|NotebookEdit";
            hooks = [
              {
                type = "command";
                command = lib.getExe (mkGuard pkgs { inherit allowedRepos allowedReposFile; });
              }
            ];
          }
        ];
      };
    };
in
{
  perSystem =
    { pkgs, ... }:
    {
      # 許可するリポジトリは test 用のものに差し替える
      checks.claude-guard =
        let
          guard = mkGuard pkgs {
            allowedRepos = [ "owner/public" ];
            allowedReposFile = pkgs.writeText "allowed-repos" ''
              # private ones
              Owner/Private  # case does not matter
            '';
          };
        in
        pkgs.runCommand "claude-guard"
          {
            nativeBuildInputs = [
              pkgs.jq
              pkgs.git
            ];
          }
          ''
            bash ${./pre-tool-use-guard-test.sh} ${lib.getExe guard}
            touch "$out"
          '';
    };

  flake.modules.nixos."claude-code".people.home.imports = [ home ];
  flake.modules.darwin."claude-code".people.home.imports = [ home ];
}
