# Sway, managed by home-manager (per-user).
#
# NixOS `programs.sway` (modules/programs/sway.nix) still provides the Sway
# binary + session wiring, so here `package = null` (we don't install a second
# sway) and `config = null` (we supply the whole config as readable text via
# extraConfig). The *themed* lines are generated from theme.nix; the behavior
# lives in the raw ./sway-config. sway reads ~/.config/sway/config (written
# here) in preference to /etc/sway/config.
{ pkgs, ... }:
let
  theme = import ../../theme.nix;
  c = theme.colors;
  s = theme.spacing;
  f = theme.fonts.ui;
  t = theme.theme;

  # Theme block generated from theme.nix (single source of truth).
  swayTheme = ''
    # === Generated from /etc/nixos/theme.nix — edit the look there, not here ===
    font pango:${f.family} ${f.weight} ${toString f.size}

    seat * xcursor_theme "${t.cursorTheme}" ${toString t.cursorSize}

    gaps inner ${toString s.gapInner}px
    gaps outer ${toString s.gapOuter}px

    # Win95 window chrome: title bars (navy active / gray inactive, white
    # left-aligned title) inside a thin silver frame. See docs/CHICAGO95-UX.md
    # decision B1 (clickable buttons aren't attainable on Wayland tiling).
    default_border normal ${toString s.borderWidth}
    default_floating_border normal ${toString s.borderWidth}
    title_align left

    # client.<state> <frame-border> <title-bg> <title-text> <indicator> <child-border>
    client.focused          #${c.borderFocused} #${c.primary} #${c.selectionText} #${c.borderFocused} #${c.borderFocused}
    client.focused_inactive #${c.borderFocusedInactive} #${c.foregroundDim} #${c.surface} #${c.borderFocusedInactive} #${c.borderFocusedInactive}
    client.unfocused        #${c.borderUnfocused} #${c.foregroundDim} #${c.surface} #${c.borderUnfocused} #${c.borderUnfocused}
    client.urgent           #${c.borderUrgent} #${c.borderUrgent} #${c.selectionText} #${c.borderUrgent} #${c.borderUrgent}
    client.placeholder      #${c.borderPlaceholder} #${c.foregroundDim} #${c.surface} #${c.borderPlaceholder} #${c.borderPlaceholder}
  '';
in
{
  wayland.windowManager.sway = {
    enable = true;
    package = null; # NixOS programs.sway provides Sway + session wiring
    checkConfig = false; # no-op with package=null (sway --validate needs the pkg)
    systemd.enable = true; # wires sway-session.target so HM user services (swayidle, …) start
    config = null; # supply the whole config as text (keeps the readable raw file)
    extraConfig = builtins.concatStringsSep "\n" [
      swayTheme
      (builtins.readFile ./sway-config)
      "output * bg #${c.background} solid_color" # Win95 teal desktop
    ];
  };

  # kanshi output profiles. Run via `exec kanshi` from the sway config (so it
  # reliably inherits WAYLAND_DISPLAY) rather than the home-manager service,
  # which hit a systemd env-condition race. "docked" = Dell (DP-2) left + laptop
  # (eDP-1) right; "laptop" = eDP-1 only.
  xdg.configFile."kanshi/config".text = ''
    profile docked {
      output DP-2 mode 1920x1080@60Hz position 0,0
      output eDP-1 mode 1920x1080@60Hz position 1920,0
    }
    profile laptop {
      output eDP-1 mode 1920x1080@60Hz position 0,0
    }
  '';
}
