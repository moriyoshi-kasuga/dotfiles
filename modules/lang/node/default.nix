_:

{
  flake.modules.homeManager."lang.node" =
    { pkgs, lib, ... }:
    let
      astroLanguageTools = "${pkgs.astro-language-server}/lib/node_modules/astro-language-server/packages/language-tools";
      svelteLanguageServer = pkgs.callPackage ./_svelte-language-server.nix { };
      # tsserver は <location>/node_modules/<name> から plugin を読むので、その形に並べる
      tsPlugins = pkgs.linkFarm "vtsls-ts-plugins" {
        "node_modules/@astrojs/ts-plugin" = "${astroLanguageTools}/ts-plugin";
        "node_modules/typescript-svelte-plugin" =
          "${svelteLanguageServer}/lib/node_modules/svelte-language-server/packages/typescript-plugin";
      };
    in
    {
      programs.mise.globalConfig.tools = {
        deno = "2.8.0";
        pnpm = "12.4.2";
      }
      // lib.optionalAttrs pkgs.stdenv.hostPlatform.isDarwin { node = "24.15.0"; };

      home.packages = lib.optionals pkgs.stdenv.hostPlatform.isLinux [ pkgs.nodejs_24 ];

      programs.claude-code.settings.permissions.allow = [
        "Bash(npm run lint)"
        "Bash(deno run lint)"
        "Bash(npm run lint:fix)"
        "Bash(deno run lint:fix)"
        "Bash(npm run check)"
        "Bash(deno run check)"
        "Bash(npm run format)"
        "Bash(deno run format)"
      ];

      programs.neovim = {
        extraWrapperArgs = [
          # astro-ls が同梱する TypeScript を使う (after/lsp/astro.lua)
          "--set"
          "ASTRO_TSDK_PATH"
          "${astroLanguageTools}/language-server/node_modules/typescript/lib"
          "--set"
          "VTSLS_TS_PLUGINS_PATH"
          "${tsPlugins}"
        ];

        extraPackages = with pkgs; [
          # deno は mise で入れる
          svelteLanguageServer
          astro-language-server
          vtsls
          tailwindcss-language-server

          # eslint は各 project の node_modules のものを使う
          prettier
        ];
      };
    };
}
