_:

{
  # nvim の設定を書けるように、language server と formatter は dev に入れる
  flake.modules.homeManager.dev =
    { pkgs, ... }:
    {
      programs.neovim.extraPackages = with pkgs; [
        lua-language-server
        stylua
      ];
    };

  flake.modules.homeManager."lang.lua" =
    { pkgs, ... }:
    {
      library.libs = [ pkgs.lua5_4 ];
      home.packages = [ pkgs.luarocks ];
    };
}
