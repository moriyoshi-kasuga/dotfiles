_:

{
  flake.modules.nixos.base = {
    documentation = {
      enable = true;
      man.enable = true;
      # fish が有効にする cache。ビルドが遅く、man -k と apropos 以外では使わない
      man.cache.enable = false;
      # 全 option を評価するので重い
      nixos.enable = false;
      info.enable = false;
      doc.enable = false;
    };

    programs.command-not-found.enable = false;
  };
}
