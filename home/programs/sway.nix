# Sway, managed by home-manager (per-user).
#
# NixOS `programs.sway` (modules/programs/sway.nix) still provides the SwayFX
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

  wallpaper = ../../assets/wallpapers/copyleft.png;

  # Theme block generated from theme.nix (single source of truth).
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
in
{
  wayland.windowManager.sway = {
    enable = true;
    package = null; # NixOS programs.sway provides SwayFX + session wiring
    checkConfig = false; # no-op with package=null (sway --validate needs the pkg)
    systemd.enable = true; # wires sway-session.target so HM user services (swayidle, …) start
    config = null; # supply the whole config as text (keeps the readable raw file)
    extraConfig = builtins.concatStringsSep "\n" [
      swayTheme
      (builtins.readFile ./sway-config)
      "output * bg ${wallpaper} fill"
    ];
  };

  # Idle: lock after 4 min, suspend after 5 (replaces the raw `exec swayidle`).
  services.swayidle = {
    enable = true;
    extraArgs = [ "-w" ];
    timeouts = [
      {
        timeout = 240;
        command = "${pkgs.swaylock}/bin/swaylock -f";
      }
      {
        timeout = 300;
        command = "${pkgs.systemd}/bin/systemctl suspend";
      }
    ];
    events = [
      {
        event = "before-sleep";
        command = "${pkgs.swaylock}/bin/swaylock -f";
      }
    ];
  };

  # Declarative output layout + hotplug (replaces the hardcoded `output …` lines).
  # "docked" = Dell (DP-2) left + laptop (eDP-1) right; "laptop" = eDP-1 only.
  services.kanshi = {
    enable = true;
    settings = [
      {
        profile.name = "docked";
        profile.outputs = [
          { criteria = "DP-2"; mode = "1920x1080@60Hz"; position = "0,0"; status = "enable"; }
          { criteria = "eDP-1"; mode = "1920x1080@60Hz"; position = "1920,0"; status = "enable"; }
        ];
      }
      {
        profile.name = "laptop";
        profile.outputs = [
          { criteria = "eDP-1"; mode = "1920x1080@60Hz"; position = "0,0"; status = "enable"; }
        ];
      }
    ];
  };
}
