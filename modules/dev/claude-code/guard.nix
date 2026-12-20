{ lib, ... }:

let
  # claude-guard（repository root）に渡す設定。コマンドは "git push" のような語の並び
  config = {
    # permissions と PreToolUse の guard の両方で使う。別名も並べる
    # denied は止め、asked は実行前にユーザーへ確認する
    commands.denied = [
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
    commands.asked = [ ];
    # 後ろのコマンドを実行するもの。後ろのコマンドも同じように検査する
    # `--` があればその後ろを、なければ `-` で始まらない最初の語からをコマンドとみなす
    # nix develop・nix shell・nix run・direnv exec は guard の中で扱う
    commands.runners = [
      ","
      "pnpm exec"
      "pnpm dlx"
      "npx"
      "bunx"
      "yarn dlx"
      "uv run"
      "uvx"
      "mise exec"
      "mise x"
    ];

    # gh は gh.repoWrites・commands.denied と gh.reads 以外をすべて確認する。
    # 書き込みを列挙する代わりに読み取りを列挙するので、gh に増えたサブコマンドも確認になる。
    # gh api は GET と HEAD だけを通し、graphql を含むほかはすべて確認する
    # 確認せずに通す gh。リポジトリにも手元の設定にも書き込まず、token も表示しないもの
    gh.reads = [
      "gh --help"
      "gh --version"
      "gh pr list"
      "gh pr status"
      "gh pr checks"
      "gh pr diff"
      "gh pr view"
      # 手元のリポジトリに branch を作るだけ
      "gh pr checkout"
      "gh issue list"
      "gh issue status"
      "gh issue view"
      "gh label list"
      "gh release list"
      "gh release view"
      "gh release download"
      "gh release verify"
      "gh release verify-asset"
      "gh run list"
      "gh run view"
      "gh run watch"
      "gh run download"
      "gh workflow list"
      "gh workflow view"
      "gh repo list"
      "gh repo view"
      "gh repo clone"
      "gh repo read-dir"
      "gh repo read-file"
      "gh repo gitignore"
      "gh repo license"
      "gh search"
      "gh browse"
      "gh status"
      "gh org list"
      "gh variable list"
      "gh variable get"
      "gh secret list"
      "gh cache list"
      "gh gist list"
      "gh gist view"
      "gh gist clone"
      "gh project list"
      "gh project view"
      "gh project field-list"
      "gh project item-list"
      "gh ruleset"
      "gh attestation verify"
      "gh extension list"
      "gh extension search"
      "gh alias list"
      "gh config list"
      "gh help"
      "gh version"
      "gh completion"
    ];
    # 許可したリポジトリへの書き込みだけを通すもの。-R owner/repo がなければ止め、
    # 許可していないリポジトリなら確認する
    gh.repoWrites = [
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
    github.allowedRepos = [
      "moriyoshi-kasuga/dotfiles"
    ];
    # root 所有（644）で手で置く。1行に1つの owner/repo を書き、# から行末はコメント
    github.allowedReposFile = "/etc/claude-code/allowed-repos";

    paths.reads = [
      ".env"
      ".env.*"
    ];
    paths.edits = [
      ".env"
      ".env.*"
    ];
  };

  mkGuard =
    pkgs:
    pkgs.buildGoModule {
      pname = "claude-guard";
      version = "0.1.0";
      src = ../../../claude-guard;
      vendorHash = "sha256-W5DnSvyiFl7CKhrjqlHCeJoJzcCT9HUfryxEEo2W1II=";
      ldflags = [ "-X main.gitPath=${lib.getExe pkgs.git}" ];
      # test は一時リポジトリの remote を git で読む
      nativeCheckInputs = [ pkgs.git ];
      preCheck = "go vet ./...";
      meta.mainProgram = "claude-guard";
    };
  configFile = pkgs: pkgs.writeText "claude-guard.json" (builtins.toJSON config);

  home =
    { pkgs, ... }:
    {
      programs.claude-code.settings = {
        permissions.deny =
          map (c: "Bash(${c} *)") config.commands.denied
          ++ map (g: "Read(${g})") config.paths.reads
          ++ map (g: "Edit(${g})") config.paths.edits;
        permissions.ask = map (c: "Bash(${c} *)") config.commands.asked;

        hooks.PreToolUse = [
          {
            matcher = "Bash|Read|Edit|MultiEdit|Write|NotebookEdit|Grep|Glob";
            hooks = [
              {
                type = "command";
                command = "${lib.getExe (mkGuard pkgs)} --config ${configFile pkgs}";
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
      # guard の挙動は Go の test（ビルド時に走る）で、ここでは生成した設定を検査する。
      # test の設定は github 以外をこの設定と同じにして、一覧を変えた後の挙動も test で守る
      checks.claude-guard-config =
        pkgs.runCommand "claude-guard-config" { nativeBuildInputs = [ pkgs.jq ]; }
          ''
            ${lib.getExe (mkGuard pkgs)} --check-config --config ${configFile pkgs}
            if ! diff <(jq -S 'del(.github)' ${configFile pkgs}) \
              <(jq -S 'del(.github)' ${../../../claude-guard/testdata/config.json}); then
              echo "claude-guard/testdata/config.json の github 以外を、生成した設定に合わせる:"
              echo "  jq '.github = (input | .github)' ${configFile pkgs} claude-guard/testdata/config.json"
              exit 1
            fi
            touch "$out"
          '';
    };

  flake.modules.nixos."claude-code".people.home.imports = [ home ];
  flake.modules.darwin."claude-code".people.home.imports = [ home ];
}
