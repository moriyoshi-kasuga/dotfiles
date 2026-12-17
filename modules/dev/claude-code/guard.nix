{ lib, ... }:

let
  # permissions.deny と PreToolUse の guard の両方で使う。別名も並べる
  guardedCommands = [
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
    "git push"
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
    # GitHub への書き込み
    "gh pr create"
    "gh pr new"
    "gh pr merge"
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
    "gh repo create"
    "gh repo new"
    "gh repo delete"
    "gh gist create"
    "gh gist new"
    "gh workflow run"
    "gh secret set"
  ];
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
    pkgs.writeShellApplication {
      name = "claude-pre-tool-use-guard";
      runtimeInputs = [
        pkgs.jq
        pkgs.shfmt
        pkgs.gnugrep
        pkgs.coreutils
      ];
      runtimeEnv = {
        GUARDED_COMMANDS = lib.concatLines guardedCommands;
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
          map (c: "Bash(${c} *)") guardedCommands
          ++ map (g: "Read(${g})") guardedReads
          ++ map (g: "Edit(${g})") guardedEdits;

        hooks.PreToolUse = [
          {
            matcher = "Bash|Read|Edit|MultiEdit|Write|NotebookEdit";
            hooks = [
              {
                type = "command";
                command = lib.getExe (mkGuard pkgs);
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
      checks.claude-guard = pkgs.runCommand "claude-guard" { nativeBuildInputs = [ pkgs.jq ]; } ''
        bash ${./pre-tool-use-guard-test.sh} ${lib.getExe (mkGuard pkgs)}
        touch "$out"
      '';
    };

  flake.modules.nixos."claude-code".people.home.imports = [ home ];
  flake.modules.darwin."claude-code".people.home.imports = [ home ];
}
