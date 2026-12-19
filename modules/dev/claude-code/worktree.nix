{ lib, ... }:

let
  hook =
    pkgs: mode:
    "PATH=${lib.makeBinPath [ pkgs.jq ]}:$PATH ${lib.getExe pkgs.fish} ${./worktree-hook.fish} ${mode} ${../git/worktree.fish}";

  # EnterWorktree・claude --worktree・subagent の isolation で作る worktree を、ja と同じ場所に置く
  home =
    { pkgs, ... }:
    {
      programs.claude-code.settings.hooks = {
        WorktreeCreate = [
          {
            hooks = [
              {
                type = "command";
                command = hook pkgs "create";
              }
            ];
          }
        ];
        WorktreeRemove = [
          {
            hooks = [
              {
                type = "command";
                command = hook pkgs "remove";
              }
            ];
          }
        ];
      };
    };
in
{
  flake.modules.nixos."claude-code".people.home.imports = [ home ];
  flake.modules.darwin."claude-code".people.home.imports = [ home ];
}
