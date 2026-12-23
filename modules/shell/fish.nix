{ config, lib, ... }:

{
  # home-manager が通す fish_indent は構文エラーでも成功するので、まとめた config.fish を検査する
  perSystem =
    { pkgs, ... }:
    {
      checks = lib.mapAttrs' (
        name: cfg:
        let
          hm = cfg.config.home-manager.users.${cfg.config.people.primaryUser};
          # source を使うと参照先の store path をすべて build するので、text を検査する
          text = builtins.unsafeDiscardStringContext hm.xdg.configFile."fish/config.fish".source.text;
        in
        lib.nameValuePair "fish-config-${name}" (
          pkgs.runCommand "fish-config-${name}" { nativeBuildInputs = [ pkgs.fish ]; } ''
            HOME=$TMPDIR fish --no-execute ${pkgs.writeText "config.fish" text}
            touch "$out"
          ''
        )
      ) (config.flake.nixosConfigurations // config.flake.darwinConfigurations);
    };

  flake.modules.homeManager.base =
    { pkgs, lib, ... }:
    {
      programs.fish = {
        enable = true;
        package = pkgs.fish;
        # fish_add_path は後のものほど優先されるので、他の module より先に置く
        interactiveShellInit = lib.mkBefore (builtins.readFile ./init.fish);
      };
      # fish が有効にする cache。ビルドが遅くなる
      programs.man.generateCaches = false;
    };

  flake.modules.nixos.base =
    { config, pkgs, ... }:
    {
      programs.fish.enable = true;
      users.users.${config.people.primaryUser}.shell = pkgs.fish;
    };

  flake.modules.darwin.base =
    { config, pkgs, ... }:
    {
      programs.fish = {
        enable = true;
        useBabelfish = true;
      };
      environment.shells = [ pkgs.fish ];
      users.users.${config.people.primaryUser}.shell = pkgs.fish;
    };
}
