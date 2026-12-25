_:

{
  flake.modules.homeManager.dev =
    { pkgs, ... }:
    {
      programs.man.package = pkgs.man-db;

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
        yazi = {
          enable = true;
          settings = {
            mgr = {
              ratio = [
                0
                3
                4
              ];
            };
          };
          plugins = {
            zoom = pkgs.yaziPlugins.zoom;
          };
          keymap = {
            mgr.prepend_keymap = [
              {
                on = [ "+" ];
                run = "plugin zoom 1";
                desc = "Zoom in preview image";
              }
              {
                on = [ "-" ];
                run = "plugin zoom -1";
                desc = "Zoom out preview image";
              }
            ];
          };
        };
        fd.enable = true;
        bat.enable = true;
        jq.enable = true;

        mise = {
          enable = true;
          # shims は PATH の先頭に入り、global に設定していない nvim や stylua まで横取りする
          globalConfig.settings.activate_shims = false;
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
                # 偽の hdiutil が #!/bin/bash で、sandbox に /bin/bash がない
                "--skip"
                "file::tests::links::un_dmg_"
                # tests/task_order_oracle.rs は PATH を /usr/bin:/bin に固定して sleep を呼ぶ
                "--skip"
                "a_cancelled_task_gets_its_whole_cleanup_chain"
                "--skip"
                "a_cleanup_task_whose_dependency_failed_does_not_start"
                "--skip"
                "a_failing_task_gets_its_whole_cleanup_chain"
                "--skip"
                "a_failure_does_not_stop_owed_cleanup"
                "--skip"
                "a_shared_dependency_runs_once"
                "--skip"
                "a_task_in_depends_and_depends_post_runs_before_and_after"
                "--skip"
                "generated_task_graphs_follow_the_laws"
                "--skip"
                "wait_for_orders_but_does_not_add"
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
