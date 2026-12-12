{ inputs, ... }:

let
  home =
    { lib, ... }:
    let
      fromDir = dir: map (rel: lib.nameValuePair (baseNameOf rel) "${dir}/${rel}");

      # skill 同士が接頭辞なしの名前で呼び合うので、plugin ではなく skill として入れる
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
        ]
        ++ fromDir "${inputs.anthropic-skills}/skills" [
          "claude-api"
          "frontend-design"
          "webapp-testing"
        ];
    in
    {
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
