_:

{
  flake.modules.homeManager."lang.rust" =
    { pkgs, lib, ... }:
    {
      # GNU ld だと __unwind_info が欠けて panic の unwind が壊れるので、Apple の cc で link する
      home.sessionVariablesExtra = lib.mkIf pkgs.stdenv.hostPlatform.isDarwin ''
        export CARGO_TARGET_AARCH64_APPLE_DARWIN_LINKER="$(xcrun --find cc)"
        export CC_aarch64_apple_darwin=/usr/bin/cc
        export CXX_aarch64_apple_darwin=/usr/bin/c++
      '';
    };
}
