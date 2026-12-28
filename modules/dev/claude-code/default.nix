{ inputs, ... }:

let
  nixpkgs.overlays = [ inputs.nix-claude-code.overlays.default ];

  home =
    {
      lib,
      pkgs,
      config,
      ...
    }:
    let
      notify = "${config.home.profileDirectory}/bin/notify";

      # hook の入力から本文を作る jq の式を受け取る。空なら通知しない。
      # place は、どのセッションかを見分けるための cwd の末尾 2 要素
      notifyHook =
        body:
        let
          filter =
            ''def place: (.cwd // "") | split("/") | map(select(. != "")) | .[-2:] | join("/"); '' + body;
        in
        {
          type = "command";
          command = "msg=$(${lib.getExe pkgs.jq} -r ${lib.escapeShellArg filter}); [ -z \"$msg\" ] || ${notify} \"$msg\" 'Claude Code'";
        };
    in
    {
      # diffSidebarOpen は ~/.claude.json でしか読まれない
      home.activation.claudeCodeGlobalConfig = config.lib.dag.entryAfter [ "writeBoundary" ] ''
        file="$HOME/.claude.json"
        if [ -f "$file" ]; then
          tmp=$(mktemp)
          ${pkgs.jq}/bin/jq '.diffSidebarOpen = false' "$file" > "$tmp" && cat "$tmp" > "$file"
          rm -f "$tmp"
        else
          echo '{"diffSidebarOpen":false}' > "$file"
        fi
      '';

      # PDF を読むのに pdftoppm を使う
      home.packages = [ pkgs.poppler-utils ];

      programs.claude-code = {
        enable = true;
        package = pkgs.claude-code;
        rules = {
          write-style = ''
            成果物と他人が読む文章（コード、コメント、commit message、ドキュメント、PR、issueなど）の記号は、
            ASCII記号と日本語の全角句読点・括弧類（、。・「」『』（）など）だけで書く。
            em dash・波ダッシュ・三点リーダー・矢印などの装飾的なUnicode記号も、`--` のようなASCIIでの模倣も使わない。

            適用外: チャット応答、agent向けの資料（CLAUDE.md、skill、memoryなど）、非公開の一時ファイル、
            ユーザーの指示・テンプレート・プロジェクトの規約がその記号を求める箇所。
          '';
          japanese-writing = ''
            日本語はチャット応答を含め、熟練エンジニア向けの技術仕様書の文体で書く。既存の文章に追記するときは、その文体と表記に合わせる。

            ## 語彙

            - 概念は確立した専門用語で呼ぶ。日常語への言い換え、比喩、擬人化で代用しない
              - 例: 「設定が効かない」は「設定が適用されない」、「前の値が残る」は「stale cacheを参照する」、「何度実行しても大丈夫」は「冪等」、「中身を見て分ける」は「パターンマッチで分岐する」
            - 動詞は動作を特定する漢語・術語を選ぶ（評価する、参照する、継承する、破棄する、伝播する、fallbackする）
            - 一般的な専門用語は説明なしで使う。プロジェクト固有の語と自作の略語だけ、初出で定義する
            - 英語が通例の用語、識別子、エラーメッセージは原語のまま書く。同じ対象は同じ語で呼ぶ

            ## 文体

            - 地の文は簡潔なです・ます調、箇条書き・表・コードコメントは常体か体言止めで句点なし
            - 結論、根拠、詳細の順に書く。因果と条件は1文にまとめ、短文の羅列に分解しない
            - 検証済みの事実と推測を区別し、推測には根拠を添える

            ## 表記

            - 英数字と日本語の間は空けない。インラインコードの前後だけ半角スペースを入れ、行頭・行末・句読点・括弧の隣では省く
            - 括弧は全角（）、ラベルのコロンは半角の「: 」
          '';
          github-cli = ''
            `-R`（`--repo`）を取れる `gh` コマンドには、読み書きを問わず毎回 `-R owner/repo` をリテラルで付ける。
            変数、コマンド置換、ループ、関数は使わない。hookのguardがコマンド文字列を静的に照合し、リテラル以外を拒否するため。
          '';
        };
        settings = {
          enableArtifact = false;
          # claude.ai の skill は使わない。説明が毎回 context に入る
          syncClaudeAiSkills = false;
          enabledPlugins = {
            "cc-plugin-diff@builtin" = false;
          };
          attribution = {
            commit = "";
            pr = "";
          };
          permissions = {
            defaultMode = "auto";
            additionalDirectories = [
              "/nix/store"
            ];
            allow = [
              "Read(//tmp/**)"
              # filesystem read-only
              "Bash(date *)"
              "Bash(ls *)"
              "Bash(find *)"
              "Bash(cat *)"
              "Bash(head *)"
              "Bash(tail *)"
              "Bash(bat *)"
              "Bash(echo *)"
              "Bash(pwd)"
              "Bash(wc *)"
              "Bash(uniq *)"
              "Bash(diff *)"
              "Bash(stat *)"
              "Bash(du *)"
              "Bash(grep *)"
              "Bash(rg *)"
              "Bash(fzf *)"
              "Bash(eza *)"
              "Bash(jq *)"
              "Bash(which *)"
              "Bash(tldr *)"
              "Bash(nix search *)"
              "Bash(nix flake check *)"
              # git read-only
              "Bash(git status *)"
              "Bash(git log *)"
              "Bash(git diff *)"
              "Bash(git show *)"
              "Bash(git branch)"
              "Bash(git stash list)"
              "Bash(gh pr diff *)"
            ];
          };
          cleanupPeriodDays = 30;
          hooks = {
            Notification = [
              {
                matcher = "permission_prompt";
                hooks = [ (notifyHook ''"\(.message // "Require operation") (\(place))"'') ];
              }
            ];
            # background の subagent が残っている途中の Stop では通知しない
            Stop = [
              {
                hooks = [
                  (notifyHook ''
                    if any(.background_tasks[]?; .type == "subagent" or .type == "workflow") then empty
                    else "Task completed (\(place))" end
                  '')
                ];
              }
            ];
            # 利用上限などの API の失敗で終わると、Stop ではなくこちらが走る
            StopFailure = [
              {
                hooks = [ (notifyHook ''"Stopped: \(.error // "unknown") (\(place))"'') ];
              }
            ];
          };
          statusLine = {
            type = "command";
            command = ''${pkgs.jq}/bin/jq -r '[(.rate_limits.five_hour.used_percentage // empty | "5h \(round)%"), (.rate_limits.seven_day.used_percentage // empty | "7d \(round)%")] | join(" ")' '';
          };
          tui = "fullscreen";
          language = "Japanese";
          voice.enabled = true;
          env = {
            CLAUDE_CODE_SHELL = "${pkgs.bash}/bin/bash";
            DISABLE_ERROR_REPORTING = "1";
            CLAUDE_CODE_TMUX_TRUECOLOR = "1";
          };
        };
      };
    };
in
{
  flake.modules.nixos."claude-code" = {
    inherit nixpkgs;
    people.home.imports = [ home ];
  };
  flake.modules.darwin."claude-code" = {
    inherit nixpkgs;
    people.home.imports = [ home ];
  };
}
