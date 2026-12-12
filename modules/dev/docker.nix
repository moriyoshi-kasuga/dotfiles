_:

let
  dns = [
    "1.1.1.1"
    "8.8.8.8"
  ];

  home = {
    home.shellAliases = {
      d = "docker";
      dc = "docker compose";
      dcps = "docker compose ps";
      dcud = "docker compose up -d";
      dcudb = "docker compose up -d --build";
      dce = "docker compose exec";
      dcl = "docker compose logs";
      dcd = "docker compose down";
      dcs = "docker compose stop";
      dcb = "docker compose build";
      dcbnc = "docker compose build --no-cache";
    };

    programs.fish.interactiveShellInit = ''
      function dcr
        if test (count $argv) -eq 0
          dcd; and dcud; and dcl -f
        else
          dcd "$argv[1]"; and dcud "$argv[1]"; and dcl "$argv[1]" -f
        end
      end

      function dcrb
        if test (count $argv) -eq 0
          dcd; and dcudb; and dcl -f
        else
          dcd "$argv[1]"; and dcudb "$argv[1]"; and dcl "$argv[1]" -f
        end
      end
    '';
  };
in
{
  flake.modules.nixos.docker =
    { config, ... }:
    {
      people.home.imports = [ home ];

      virtualisation = {
        docker = {
          enable = true;
          daemon.settings = { inherit dns; };
        };
      };

      users.users.${config.people.primaryUser}.extraGroups = [ "docker" ];
    };

  # 画面のある host では、dockerd を初回利用時に socket で起動する
  flake.modules.nixos.pc = {
    virtualisation.docker.enableOnBoot = false;
  };

  # homebrew は darwin.pc でだけ有効にしている
  flake.modules.darwin.docker = {
    people.home.imports = [ home ];
    homebrew.casks = [
      "docker-desktop"
    ];
  };
}
