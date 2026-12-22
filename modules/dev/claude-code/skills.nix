{ inputs, ... }:

let
  home =
    { lib, ... }:
    let
      fromDir = dir: map (rel: lib.nameValuePair (baseNameOf rel) "${dir}/${rel}");

      # skill 同士が接頭辞なしの名前で呼び合うので、plugin ではなく skill として入れる
      skills = fromDir "${inputs.mattpocock-skills}/skills" [
        "productivity/grilling"
        "productivity/grill-me"
        "productivity/handoff"
        "productivity/teach"
        "productivity/writing-for-agents"
        "engineering/codebase-design"
        "engineering/improve-codebase-architecture"
        "engineering/domain-modeling"
        "engineering/code-review"
        "engineering/setup-matt-pocock-skills"
        "engineering/grill-with-docs"
        "engineering/to-spec"
        "engineering/to-tickets"
        "engineering/implement"
        "engineering/tdd"
        "engineering/retro"
        "engineering/research"
        "engineering/prototype"
        "engineering/wayfinder"
      ];
    in
    {
      programs.claude-code = {
        commandsDir = ../../../commands;
        skills = lib.listToAttrs skills // {
          archify = "${inputs.archify}/archify";
        };
        # archify は flake input で更新するので、archify 自身の更新確認は止める
        # 図の検査に使うブラウザは Brave を自動で見つけないので、ARCHIFY_CHROME で OS ごとに渡す
        settings.env.ARCHIFY_UPDATE_CHECK_DISABLED = "1";
      };
    };
in
{
  flake.modules.nixos."claude-code".people.home.imports = [
    home
    (
      { lib, pkgs, ... }:
      {
        programs.claude-code.settings.env.ARCHIFY_CHROME = lib.getExe pkgs.brave;
      }
    )
  ];
  flake.modules.darwin."claude-code".people.home.imports = [
    home
    {
      programs.claude-code.settings.env.ARCHIFY_CHROME =
        "/Applications/Brave Browser.app/Contents/MacOS/Brave Browser";
    }
  ];
}
