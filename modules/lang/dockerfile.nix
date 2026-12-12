_:

{
  flake.modules.homeManager."lang.dockerfile" =
    _:
    # hadolint のビルドが失敗する。upstream で直ったら入れる
    # { pkgs, ... }:
    {
      # programs.neovim.extraPackages = [ pkgs.hadolint ];
    };
}
