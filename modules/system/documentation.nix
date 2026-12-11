_:

{
  flake.modules.nixos.base = {
    documentation = {
      enable = true;
      man.enable = true;
      # programs.fish が有効にする man page の cache を作らない。man -k と apropos 以外は cache なしで動く
      man.cache.enable = false;
      # 全 option を評価して manual を作るので、評価が重くなる
      nixos.enable = false;
      info.enable = false;
      doc.enable = false;
    };

    programs.command-not-found.enable = false;
  };
}
