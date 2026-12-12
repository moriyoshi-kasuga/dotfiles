_:

{
  flake.modules.homeManager."lang.rust" =
    { pkgs, lib, ... }:
    {
      programs.fish.interactiveShellInit = ''
        fish_add_path -g ~/.cargo/bin
      '';

      # CARGO_INCREMENTAL=0 にすると kache の incremental が効かなくなる。
      # wild で link できない crate は mold に切り替える:
      # cargo build --config 'target."cfg(target_os = \"linux\")".rustflags=["-C","link-arg=-fuse-ld=mold"]'
      home.file.".cargo/config.toml".text = ''
        [build]
        rustc-wrapper = "kache"

        [target.'cfg(target_os = "linux")']
        rustflags = ["-C", "link-arg=-fuse-ld=wild"]

        [net]
        git-fetch-with-cli = true
      '';

      home.packages = [
        pkgs.rustup
        pkgs.kache
      ]
      ++ lib.optionals pkgs.stdenv.hostPlatform.isLinux [ pkgs.wild ];

      programs.claude-code.settings.permissions.allow = [
        "Bash(rustc *)"
        "Bash(cargo build *)"
        "Bash(cargo clippy *)"
        "Bash(cargo fmt *)"
        "Bash(cargo check *)"
        "Bash(cargo test *)"
        "Bash(cargo nextest *)"
        "Bash(cargo doc *)"
      ];
    };
}
