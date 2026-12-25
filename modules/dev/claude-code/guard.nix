{ lib, ... }:

let
  # 止めるコマンド。permissions.deny に渡すので、wrapper（timeout など）や && の後ろでも止まる
  deniedCommands = [
    # 権限昇格
    "sudo"
    "su"
    "doas"
    "run0"
    "pkexec"
    "ssh"
    "tailscale"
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

  # 先頭の // はファイルシステムの root。付けないと、起動したディレクトリの下にしか効かない
  deniedPaths = [
    "//**/.env"
    "//**/.env.*"
  ];

  # claude-guard（repository root）に渡す設定。guard は gh と git push の書き込み先を、
  # ここに書いたリポジトリに絞る
  config = {
    # 公開してよいリポジトリだけを書く。非公開のものは allowedReposFile に書く
    allowedRepos = [
      "moriyoshi-kasuga/dotfiles"
    ];
    # root 所有（644）で手で置く。1行に1つの owner/repo か remote URL を書き、# から行末はコメント
    # URL は全体の一致で判定する。ssh の host alias（git@github.com.private:...）はこちらに書く
    allowedReposFile = "/etc/claude-code/allowed-repos";
  };

  mkGuard =
    pkgs:
    pkgs.rustPlatform.buildRustPackage {
      pname = "claude-guard";
      version = "0.3.0";
      src = lib.fileset.toSource {
        root = ../../../claude-guard;
        fileset = lib.fileset.unions [
          ../../../claude-guard/Cargo.toml
          ../../../claude-guard/Cargo.lock
          ../../../claude-guard/src
          ../../../claude-guard/testdata
        ];
      };
      cargoLock.lockFile = ../../../claude-guard/Cargo.lock;
      env.CLAUDE_GUARD_GIT = lib.getExe pkgs.git;
      # test は一時リポジトリの remote を git で読む
      nativeCheckInputs = [ pkgs.git ];
      meta.mainProgram = "claude-guard";
    };
  configFile = pkgs: pkgs.writeText "claude-guard.json" (builtins.toJSON config);

  home =
    { pkgs, ... }:
    {
      programs.claude-code.settings = {
        permissions.deny =
          map (c: "Bash(${c} *)") deniedCommands
          ++ map (g: "Read(${g})") deniedPaths
          ++ map (g: "Edit(${g})") deniedPaths;

        hooks.PreToolUse = [
          {
            matcher = "Bash";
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
      # guard の挙動は Rust の test（ビルド時に走る）で、ここでは生成した設定を読めるかを見る。
      # 読めない設定では guard がすべてを止めるので、ここで先に気づく
      checks.claude-guard-config =
        pkgs.runCommand "claude-guard-config" { nativeBuildInputs = [ pkgs.jq ]; }
          ''
            jq -n '{tool_name: "Bash", cwd: "/", tool_input: {command: "ls"}}' \
              | ${lib.getExe (mkGuard pkgs)} --config ${configFile pkgs}
            touch "$out"
          '';
    };

  flake.modules.nixos."claude-code".people.home.imports = [ home ];
  flake.modules.darwin."claude-code".people.home.imports = [ home ];
}
