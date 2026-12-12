# nixpkgs の svelte-language-server は typescript-svelte-plugin を build しない。
# これが無いと vtsls から .svelte での使用箇所が見えず、.ts の参照や rename が欠ける
{ lib, svelte-language-server }:

let
  installCmd = "pnpm install --filter=svelte-language-server... --prod --frozen-lockfile --offline --force --ignore-scripts";
in
svelte-language-server.overrideAttrs (old: {
  pnpmWorkspaces = old.pnpmWorkspaces ++ [ "typescript-svelte-plugin" ];
  buildPhase =
    old.buildPhase
    # pnpm の symlink を越えて @types を自動で読めないので、node の型を明示する
    + "\n(cd packages/typescript-plugin && ../../node_modules/.bin/tsc -p ./ --types node)\n";
  # - install の filter に plugin を足さないと、plugin の node_modules に svelte2tsx が link されない
  # - svelte2tsx は読み込み時に svelte/compiler を使うが、svelte は devDependency なので --prod では入らない。
  #   pnpm install をもう一度呼ぶと filter 外の node_modules が消えるので、store から直接 link する
  installPhase =
    assert lib.assertMsg (lib.hasInfix installCmd old.installPhase)
      "svelte-language-server's installPhase no longer runs `${installCmd}`; update the override.";
    builtins.replaceStrings
      [ installCmd ]
      [
        ''
          pnpm install --filter=svelte-language-server... --filter=typescript-svelte-plugin --prod --frozen-lockfile --offline --force --ignore-scripts
          svelteStoreEntry=$(cd node_modules/.pnpm && ls -d svelte@*/node_modules/svelte | head -1)
          ln -s "../../../node_modules/.pnpm/$svelteStoreEntry" packages/svelte2tsx/node_modules/svelte
        ''
      ]
      old.installPhase;
})
