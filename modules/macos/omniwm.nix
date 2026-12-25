_:

{
  flake.modules.darwin.omniwm = _: {
    people.home = {
      programs.omniwm.enable = true;
      # 0.9 から settings.toml は読まれず、home-manager は settings.luau を書けない
      xdg.configFile."omniwm/settings.luau".source = ./omniwm.luau;
      xdg.configFile."omniwm/init.luau".source = ./omniwm-init.luau;
    };

    system.defaults = {
      # OmniWM の 3 本指スワイプと macOS のジェスチャーをぶつけない
      trackpad = {
        TrackpadThreeFingerHorizSwipeGesture = 0;
        TrackpadThreeFingerVertSwipeGesture = 0;
      };

      universalaccess.reduceMotion = true;
      NSGlobalDomain = {
        NSAutomaticWindowAnimationsEnabled = false;
        NSUseAnimatedFocusRing = false;
        NSWindowResizeTime = 0.001;
      };
      dock = {
        autohide-time-modifier = 0.0;
        expose-animation-duration = 0.1;
      };
    };
  };
}
