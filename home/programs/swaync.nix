# swaync (SwayNotificationCenter) — the notification daemon.
#
# Chicago95 themes xfce4-notifyd (its `xfce-notify-4.0/gtk.css`): a pale-yellow
# info balloon, black text, 1px black border, 5px radius, and a hard Win95 drop
# shadow (`box-shadow: 4px 4px #494940`). xfce4-notifyd's Wayland support is
# experimental, so we run swaync (sway-native, reliable) and TRANSLATE that CSS
# into swaync's stylesheet — box-shadow and all, which mako could not render.
#
# Palette + UI font come from theme.nix. `cssPriority=user` layers our rules
# over swaync's default stylesheet (so this is an override, not a full theme).
# The taskbar bell toggles DND via `swaync-client -d` (quickshell SysTray.qml);
# while DND is on, notifications are kept in the control center, not shown as
# popups (swaync has no per-urgency DND bypass — critical isn't lost, just not
# popped). Critical (the low-battery warning) gets a red frame + never expires.
{ lib, pkgs, ... }:
let
  theme = import ../../theme.nix;
  c = theme.colors;
  f = theme.fonts.ui;
in {
  services.swaync = {
    enable = true;

    settings = {
      positionX = "right";
      positionY = "top";
      layer = "overlay";
      layer-shell = true;
      cssPriority = "user";
      timeout = 6;
      timeout-low = 5;
      timeout-critical = 0; # critical (e.g. low battery) stays until dismissed
      notification-window-width = 360;
      image-visibility = "when-available";
      widgets = [ "title" "dnd" "notifications" ];
    };

    # Chicago95 balloon, translated from xfce-notify-4.0/gtk.css (#XfceNotifyWindow).
    style = ''
      * { font-family: "${f.family}"; text-shadow: none; }

      .notification-row .notification-background .notification {
        background: #${c.tooltip};
        border: 1px solid #${c.foreground};
        border-radius: 5px;
        box-shadow: 4px 4px #${c.tooltipShade};
        margin: 4px 10px 10px 4px;
      }
      .notification-row .notification-background .notification:hover {
        border: 1px solid #${c.highlight};
      }
      .notification-row .notification-background .notification.critical {
        border: 2px solid #${c.borderUrgent};
      }

      .notification-content .text-box label,
      .notification-content .text-box .summary,
      .notification-content .text-box .time,
      .notification-content .text-box .body { color: #${c.foreground}; }
      .notification-content .text-box .summary,
      .notification-content .text-box .time { font-weight: bold; font-size: 14px; }
      .notification-content .text-box .body { font-weight: normal; font-size: 13px; }

      .close-button {
        background: #${c.surface}; color: #${c.foreground};
        border: 1px solid #${c.foreground}; border-radius: 0;
        box-shadow: none; min-width: 18px; min-height: 18px; margin: 4px; padding: 0;
      }
      .close-button:hover { background: #${c.highlight}; }

      /* Control center (where DND'd notifications are kept): gray Win95 panel. */
      .control-center { background: #${c.surface}; color: #${c.foreground}; }
      .control-center .notification-background .notification { box-shadow: none; }
    '';
  };
}
