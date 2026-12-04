{ pkgs, ... }: let
  theme = import ../../theme.nix;
  c = theme.colors;
  s = theme.spacing;
  f = theme.fonts.ui;

  wallpaper = ../../assets/wallpapers/copyleft.png;
  swayConfig = ./sway-config;

  # Theme block generated from theme.nix (the single source of truth): font,
  # gaps, borders, window colors, and SwayFX shadows. Behavior/keybinds live in
  # the readable ./sway-config; only the *look* is generated here.
  swayTheme = ''
    # === Generated from /etc/nixos/theme.nix — edit the look there, not here ===
    font pango:${f.family} ${f.weight} ${toString f.size}

    gaps inner ${toString s.gapInner}px
    gaps outer ${toString s.gapOuter}px

    default_border pixel ${toString s.borderWidth}px
    default_floating_border pixel ${toString s.borderWidth}px

    #                       border bg text indicator child_border
    client.focused          #${c.borderFocused} #${c.surface} #${c.foreground} #${c.borderFocused} #${c.borderFocused}
    client.focused_inactive #${c.borderFocusedInactive} #${c.surface} #${c.foregroundDim} #${c.borderFocusedInactive} #${c.borderFocusedInactive}
    client.unfocused        #${c.borderUnfocused} #${c.surface} #${c.foregroundDim} #${c.borderUnfocused} #${c.borderUnfocused}
    client.urgent           #${c.borderUrgent} #${c.surface} #${c.foregroundDim} #${c.borderUrgent} #${c.borderUrgent}
    client.placeholder      #${c.borderPlaceholder} #${c.surface} #${c.foregroundDim} #${c.borderPlaceholder} #${c.borderPlaceholder}

    shadows enable
    shadow_offset ${toString s.shadowOffset} ${toString s.shadowOffset}
    shadow_color #${c.shadow}
    shadow_blur_radius ${toString s.shadowBlurRadius}
  '';
in {
  environment = {
    etc."sway/config".text = builtins.concatStringsSep "\n" [
      swayTheme
      (builtins.readFile swayConfig)
      "output * bg ${wallpaper} fill"
    ];
  };

  fonts.packages = with pkgs; [
    maple-mono.NF
    noto-fonts-cjk-sans # CJK coverage (fcitx5 Chinese input)
  ];

  programs.sway = {
    enable = true;
    package = pkgs.swayfx;
    extraPackages = with pkgs; [
      # Terminal
      kitty

      # Desktop
      swaylock swayidle
    ];
    wrapperFeatures.gtk = true;
  };

  security.pam.services.swaylock = {};
}
