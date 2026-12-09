# SwayOSD — the on-screen display for the hardware keys (volume / mic / brightness).
# swayosd-client performs the action AND shows a bar; the server (this module) runs
# it. Chosen over a swaync-notification OSD because it shows even during Do Not
# Disturb and is independent of the notification stream. We skip the libinput
# backend (the caps/num-lock OSD) — capslock is remapped to Ctrl here.
#
# Brightness works as the user via logind (swayosd shells out to brightnessctl),
# so NO udev rule or `video` group is needed. The hardware-key binds live in
# home/programs/sway-config (they call swayosd-client, which this module puts on PATH).
#
# swayosd is GTK4 and does NOT inherit the GTK3 Chicago95 theme, so the look is
# fully themed here: the silver raised Win95 panel (same bevel as the taskbar /
# swaync panel) with a sunken navy progress bar. Palette from theme.nix.
{ pkgs, ... }:
let
  theme = import ../../theme.nix;
  c = theme.colors;
  f = theme.fonts.ui;
in {
  services.swayosd = {
    enable = true;
    # topMargin left at swayosd's default (0.85 — near the bottom edge).
    stylePath = pkgs.writeText "swayosd-chicago95.css" ''
      /* Raised silver Win95 panel (highlight top/left, shadow bottom/right),
         square corners, hard drop shadow — matches the taskbar + swaync panel. */
      window#osd {
        background: #${c.surface};
        border-top: 2px solid #${c.highlight};
        border-left: 2px solid #${c.highlight};
        border-right: 2px solid #${c.foregroundDim};
        border-bottom: 2px solid #${c.foregroundDim};
        border-radius: 0;
        box-shadow: 4px 4px #${c.tooltipShade};
      }
      window#osd #container { margin: 12px; }

      /* Black icon + W95FA label on the silver face (icons are symbolic → recolour). */
      window#osd image,
      window#osd label {
        color: #${c.foreground};
        font-family: "${f.family}";
      }

      /* The level bar: a sunken Win95 well (shadow top/left, highlight bottom/right)
         with a white interior; styled for both the plain progressbar and the
         segmented variant swayosd may use. */
      window#osd progressbar,
      window#osd segmentedprogress {
        min-height: 14px;
        border-radius: 0;
        background: #${c.highlight};
        border-top: 2px solid #${c.foregroundDim};
        border-left: 2px solid #${c.foregroundDim};
        border-right: 2px solid #${c.highlight};
        border-bottom: 2px solid #${c.highlight};
        padding: 0;
      }
      window#osd trough,
      window#osd segment {
        min-height: inherit;
        border-radius: 0;
        background: transparent;
        border: none;
      }
      /* The fill: navy — the Win95 progress / selection colour. */
      window#osd progress,
      window#osd segment.active {
        min-width: 0;
        border-radius: 0;
        background: #${c.primary};
        border: none;
      }
      window#osd segment { margin-left: 2px; }
      window#osd segment:first-child { margin-left: 0; }
    '';
  };
}
