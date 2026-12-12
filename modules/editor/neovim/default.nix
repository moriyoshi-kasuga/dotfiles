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
        # queries は nvim-treesitter から読む。重複すると深いネストで highlight が消える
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

      };

      home.packages = [
        (pkgs.writeShellScriptBin "simplenvim" ''
          env NVIM_SIMPLE_MODE=1 ${finalNvim} "$@"
        '')
        # lazy-lock.json を書くのはこれだけ (config/lazy.lua)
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

      # .config/nvim は out-of-store symlink なので、その中に init.lua を生成させない
      xdg.configFile."nvim/init.lua" = lib.mkForce { enable = false; };

      home.file.".config/nvim".source =
        config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/dotfiles/nvim-config";
    };

  # 決めないと gVim で開かれる
  flake.modules.nixos.pc.xdg.mime.defaultApplications."text/plain" = [ "nvim.desktop" ];
}
