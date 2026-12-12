_:

{
  flake.modules.darwin.omniwm = _: {
    people.home.programs.omniwm = {
      enable = true;
      settings = ./omniwm.toml;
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
