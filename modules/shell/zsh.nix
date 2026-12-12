_:

{
  # 対話シェルは fish。zsh は system 側で有効にするだけ (nix-darwin では既定で有効)
  flake.modules.nixos.base = {
    programs.zsh.enable = true;
  };
}
