{ inputs, ... }:

let
  home =
    { lib, pkgs, ... }:
    let
      fromDir = dir: map (rel: lib.nameValuePair (baseNameOf rel) "${dir}/${rel}");

      # mattpocock-skills is installed as plain skills rather than as a plugin:
      # its skills call each other by unprefixed name (e.g. "codebase-design"),
      # which a plugin would namespace as "mattpocock-skills:codebase-design".
      skills =
        fromDir "${inputs.mattpocock-skills}/skills" [
          "productivity/grilling"
          "productivity/grill-me"
          "productivity/handoff"
          "productivity/teach"
          "productivity/writing-for-agents"
          "engineering/codebase-design"
          "engineering/improve-codebase-architecture"
          "engineering/domain-modeling"
          "engineering/code-review"
          "engineering/research"
          "engineering/prototype"
          "engineering/pr"
        ]
        ++ fromDir "${inputs.anthropic-skills}/skills" [
          "claude-api"
          "frontend-design"
          "webapp-testing"
        ]
        ++ fromDir "${inputs.imozuru}/skills" [ "imozuru" ];
    in
    {
      # imozuru の scripts は Python 3.10 以上で動く。macOS の /usr/bin/python3 は古い
      home.packages = [ pkgs.python3 ];

      programs.claude-code = {
        commandsDir = ../../../commands;
        skills = lib.listToAttrs skills;
      };
    };
in
{
  flake.modules.nixos."claude-code".people.home.imports = [ home ];
  flake.modules.darwin."claude-code".people.home.imports = [ home ];
}
