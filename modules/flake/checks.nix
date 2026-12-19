{
  config,
  inputs,
  lib,
  ...
}:

{
  perSystem =
    { pkgs, ... }:
    let
      devTools = with pkgs; [
        nixfmt-tree
        statix
        deadnix
        stylua
        shellcheck
        fish
        go
      ];

      mkLint =
        name: script:
        pkgs.runCommand "lint-${name}"
          {
            nativeBuildInputs = devTools;
            src = inputs.self;
          }
          ''
            cd "$src"
            ${script}
            touch "$out"
          '';

      # 評価は system に依らないので、Linux の CI で darwin も評価できる
      allConfigs = config.flake.nixosConfigurations // config.flake.darwinConfigurations;
    in
    {
      formatter = pkgs.nixfmt-tree;

      checks = {
        statix = mkLint "statix" "statix check .";
        deadnix = mkLint "deadnix" "deadnix --fail flake.nix modules hosts";
        # treefmt はファイルを書き換えるので、書き込めるコピーで動かす
        treefmt = mkLint "treefmt" ''
          cp -r "$src" "$TMPDIR/src"
          chmod -R u+w "$TMPDIR/src"
          treefmt --fail-on-change --no-cache --walk filesystem --tree-root "$TMPDIR/src"
        '';
        stylua = mkLint "stylua" "stylua --check nvim-config modules";
        # go vet と test は claude-guard のビルドで走る
        gofmt = mkLint "gofmt" ''
          unformatted=$(gofmt -l claude-guard)
          if [ -n "$unformatted" ]; then
            echo "gofmt が必要: $unformatted"
            exit 1
          fi
        '';
        # writeShellApplication の shellcheck は eval-configs では走らない
        shellcheck = mkLint "shellcheck" ''
          shellcheck --shell=bash init.sh
          find modules -name '*.sh' -exec shellcheck --shell=bash {} +
        '';
        fish = mkLint "fish" ''
          export HOME="$TMPDIR"
          find modules -name '*.fish' -print0 | xargs -0 -n1 fish --no-execute
        '';
        # README の「## Hosts」の表の 1 列目を、実際の設定の名前と照合する
        readme = mkLint "readme" ''
          if ! diff \
            <(sed -n '/^## Hosts/,/^## /s/^| `\([^`]*\)`.*/\1/p' README.md | sort) \
            <(sort <<<"${lib.concatStringsSep "\n" (lib.attrNames allConfigs)}"); then
            echo "README.md の Hosts が実際と違う (<: README にだけある、>: flake にだけある)"
            exit 1
          fi
        '';

        eval-configs = pkgs.runCommand "eval-configs" { } ''
          : ${
            lib.concatMapStringsSep " " (
              cfg: builtins.unsafeDiscardStringContext cfg.config.system.build.toplevel.drvPath
            ) (lib.attrValues allConfigs)
          }
          touch "$out"
        '';
      };

      devShells.default = pkgs.mkShell {
        packages = devTools ++ [ pkgs.nixd ];
      };
    };
}
