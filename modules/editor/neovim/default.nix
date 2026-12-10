_:

{
  flake.modules.homeManager.dev =
    {
      pkgs,
      config,
      lib,
      ...
    }:
    let
      treesitter = pkgs.vimPlugins.nvim-treesitter;
      treesitterGrammars = treesitter.withAllGrammars;
      grammarsPath = pkgs.symlinkJoin {
        name = "nvim-treesitter-grammars";
        paths = treesitterGrammars.dependencies;
        # queries は TREESITTER_PATH (nvim-treesitter の runtime) から読む。
        # 両方にあると inherits 先の query が重複し、深いネストで match_limit を超えて highlight が消える
        postBuild = "rm -r $out/queries";
      };
      neovim = pkgs.neovim-unwrapped;
      finalNvim = lib.getExe config.programs.neovim.finalPackage;
      inherit (config.catppuccin) flavor;
    in
    {
      catppuccin.nvim.enable = false;

      programs.neovim = {
        enable = true;
        package = neovim;

        extraWrapperArgs = [
          "--set"
          "TREESITTER_PATH"
          "${treesitter}/runtime"
          "--set"
          "TREESITTER_GRAMMARS"
          "${grammarsPath}"
          "--set"
          "CATPPUCCIN_FLAVOR"
          flavor
        ];

        # 言語ごとの language server などは modules/lang/ の各ファイルが足す
      };

      home.packages = [
        (pkgs.writeShellScriptBin "simplenvim" ''
          env NVIM_SIMPLE_MODE=1 ${finalNvim} "$@"
        '')
        # Only path that writes nvim-config/lazy-lock.json; see config/lazy.lua.
        (pkgs.writeShellScriptBin "nvim-lazy-update" ''
          env NVIM_LAZY_LOCK_UPDATE=1 ${finalNvim} --headless "+Lazy! sync" +qa
        '')
      ];

      programs.fish.interactiveShellInit = ''
        complete -c simplenvim --wraps nvim
      '';

      home.shellAliases = {
        v = "nvim";
        todo = "simplenvim ~/todo.md";
      };

      home.sessionVariables = {
        MANPAGER = "simplenvim +Man!";
        EDITOR = "simplenvim";
      };

      # Prevent programs.neovim from generating init.lua inside the symlinked dir.
      # home-manager sorts files by path length and processes .config/nvim first,
      # so realpath -m on .config/nvim/init.lua resolves through the out-of-store
      # symlink to /home/mori/dotfiles/nvim-config/init.lua, which is outside $realOut.
      xdg.configFile."nvim/init.lua" = lib.mkForce { enable = false; };

      home.file.".config/nvim".source =
        config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/dotfiles/nvim-config";
    };

  # テキストは nvim (simplenvim ではなく通常の設定) で開く。端末は xdg-terminal-exec が選ぶ。
  # 画面を持つホストはどれも dev を入れているので、nvim.desktop はある。
  # 決めないと home-manager の vim (vim-full) が持つ gVim で開かれる
  flake.modules.nixos.pc.xdg.mime.defaultApplications."text/plain" = [ "nvim.desktop" ];
}
