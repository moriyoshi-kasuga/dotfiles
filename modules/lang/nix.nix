_:

{
  flake.modules.homeManager."lang.nix" =
    {
      pkgs,
      config,
      osConfig,
      ...
    }:
    let
      class = if pkgs.stdenv.hostPlatform.isDarwin then "darwinConfigurations" else "nixosConfigurations";
    in
    {
      programs.neovim.extraPackages = with pkgs; [
        nixd
        nixfmt
      ];

      # nixd の option 補完に、この host の設定を使わせる。式は after/lsp/nixd.lua で組み立てる
      programs.neovim.extraWrapperArgs = [
        "--set"
        "NIXD_FLAKE"
        "${config.home.homeDirectory}/dotfiles"
        "--set"
        "NIXD_FLAKE_HOST"
        "${class}.${osConfig.people.flakeHost}"
      ];
    };
}
