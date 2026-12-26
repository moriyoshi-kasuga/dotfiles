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
            装飾的なUnicode記号（em dash「—」・波ダッシュ「〜」・三点リーダー「…」・矢印「→」など、これらに限らない）は、
            英語・日本語を問わず使わない。
            使ってよいのはASCII記号（`-`・`:`など）と、
            日本語の通常の全角句読点・括弧類（「」『』、。・など、これらに限らない）だけ。
            禁止した記号を`--`のようにASCII文字の組み合わせで模倣することも同様に禁止する。

            対象はソースコード、コミットメッセージ、コメント、README、ドキュメント、記事、PR本文、issueなど、
            成果物として残るものや他人が読むもの全般。

            ただし次の出力に限っては、この制限を適用しない:
            - ユーザーへのチャット応答
            - agent向けの資料（CLAUDE.md、AGENTS.md、skill、memory）
            - /tmp など、外部に公開しない一時ファイル

            また、ユーザーが承知のうえで記号を求めている次の場合は、その記号を使ってよい:
            - ユーザーがその書き方を指示した
            - 従うべきテンプレート（PRテンプレート、issueテンプレートなど）にその記号が含まれている
            - プロジェクトやチームの規約・書式としてその記号が定められている
            許可されるのは指示・テンプレート・書式が求める箇所だけで、それ以外の自分で書く文章には制限を適用する。

            どちらに当てはまるか迷う場合は、制限する側として扱う。
          '';
          japanese-writing = ''
            日本語を書くときの文体と表記。チャット応答を含め、日本語で書くものすべてに適用する。
            既存の文章に決まった表記がある場合は、そちらに合わせる。

            ## 文体

            - です・ます調で書く。箇条書き・表・コードコメントは常体か体言止めにし、末尾に句点を付けない。
            - 1文に1つのことだけを書く。読点で文をつなげ続けず、文を分ける。
            - 文と文のつながりは接続詞で示す。
            - 理由は前の文と分けて「〜からです。」「〜ためです。」と書く。
            - 確かめた結果は過去形で、仕様や一般的な事実は現在形で書く。
            - 確かめたこと、保証されていること、推測を書き分ける。確かめていないことは断定しない。
            - 飾りの言い回し（「非常に」「〜と言えるでしょう」「〜することが重要です」など）、感嘆符、絵文字を使わない。

            ## 表記

            - 英数字と日本語の間にスペースを入れない。
            - インラインコードの前後には半角スペースを入れる。ただし行頭・行末と、句読点・全角括弧・「・」の隣には入れない。
            - リンクの前後にはスペースを入れない。後ろが英単語なら英文どおりスペースを入れる。
            - 数字は半角の算用数字にする。
            - 日本語の文中の括弧は全角の（）、語句の引用や言い換えは「」を使う。ラベルを区切るコロンは半角の「: 」。並列は「・」でつなぐ。
            - 補助的な語はひらがなで書く（わかる、とき、こと、もの、できる、ください）。
            - 言語やツールに固有の用語は英語のまま書き、日本語として定着した語はカタカナで書く。
            - 用語は1つの文章の中で揃える。
          '';
          github-cli = ''
            `gh` で `-R`（`--repo`）を取れるコマンド（`gh issue`・`gh pr` など）を使うときは、
            読み取りか書き込みかにかかわらず、必ず `-R owner/repo` を付けてリポジトリを指定する。
            カレントディレクトリの remote に頼らない。

            `-R` の値は毎回 `-R owner/repo` のように固定の文字列で書く。
            同じリポジトリに対して `gh` を何度も呼ぶ場合も、変数（`-R "$repo"` など）、
            コマンド置換、ループ、関数にまとめず、呼び出しごとに固定の文字列を書く。
            hook の guard は、固定の文字列でない `-R` を許可済みのリポジトリと判定できず、止めるため。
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
