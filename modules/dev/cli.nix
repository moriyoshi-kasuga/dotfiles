_:

{
  flake.modules.homeManager.dev =
    { pkgs, ... }:
    {
      programs.man = {
        package = pkgs.man-db;
        # programs.fish が mkDefault で有効にする cache の生成は、ビルドが遅くなるので止める
        generateCaches = false;
      };

      home.packages = with pkgs; [
        ripgrep
        xh
        dust
        duf
        tldr
        zip
        unzipNLS
        bottom
        graphviz
      ];

      programs = {
        yazi.enable = true;
        fd.enable = true;
        bat.enable = true;
        jq.enable = true;

        mise = {
          enable = true;
          # TODO: https://github.com/NixOS/nixpkgs/pull/599762 が入ったら消す
          package = pkgs.mise.overrideAttrs (
            finalAttrs: old: {
              version = "2026.12.5";
              src = old.src.override {
                tag = "v${finalAttrs.version}";
                hash = "sha256-r8wv79oQnApZ17EYDErD3bA3DecorPNoHDerrWNQB1c=";
              };
              cargoHash = "sha256-vTaIdY2zx8jYaUKxCYpbaQT025Fk3RFe+itFBvqXnf4=";
              checkFlags = old.checkFlags ++ [
                "--skip"
                "backend::cargo::native_binstall::tests::cargo_registry_config_sends_the_install_to_cargo"
                "--skip"
                "plugins::system_plugins::tests::"
                "--skip"
                "config::config_file::typed_consent::tests::ownership_checks_each_link_on_the_way"
                "--skip"
                "config::config_file::typed_consent::tests::ownership_checks_the_directories_a_link_leads_through"
                "--skip"
                "sandbox::landlock::tests::test_network_only_sandbox_keeps_reparenting_an_outer_sandbox_allows"
              ];
            }
          );
        };
      };

      home.shellAliases = {
        fdh = "fd -H -E \".git\"";
      };
    };
}
