_:

{
  flake.modules.homeManager."lang.dockerfile" =
    _:
    # ビルド失敗する。upstreamで修正されたらいれる
    # { pkgs, ... }:
    {
      # programs.neovim.extraPackages = [ pkgs.hadolint ];
    };
}
