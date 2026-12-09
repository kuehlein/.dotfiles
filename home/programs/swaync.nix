# swaync (SwayNotificationCenter) — the notification daemon.
#
# Styled as a raised Win95 PANEL, matching the taskbar: the silver surface face
# with the same 2px bevel the quickshell bar/popups draw (quickshell Bevel.qml —
# highlight #fff on top/left, shadow #808080 on bottom/right), square corners,
# black text, and a hard drop shadow. (Chicago95 itself themes xfce4-notifyd as a
# pale-yellow tooltip balloon, but the silver panel reads as a proper Win95
# message box and matches the rest of the desktop; the drop shadow is the bit
# mako couldn't render, which is why we run swaync.)
#
# Palette + UI font come from theme.nix. `cssPriority=user` layers our rules
# over swaync's default stylesheet (so this is an override, not a full theme).
# The taskbar bell (quickshell SysTray.qml): left-click opens the control center,
# right-click toggles DND via `swaync-client -d`. While DND is on, notifications are
# kept in the control center, not shown as popups — EXCEPT Critical urgency, which
# swaync 0.12.6 pops through DND anyway (notiDaemon bypasses suppression when
# urgency==CRITICAL). So the low-battery warning still pops during DND, with a red
# frame + no expiry. (A normal app can force this with the `swaync-bypass-dnd` hint.)
{ lib, pkgs, ... }:
let
  theme = import ../../theme.nix;
  c = theme.colors;
  f = theme.fonts.ui;
  # Chicago95's actual Win95 titlebar close-button pixel art (raised + pressed; the
  # bevel and the × are baked into the 18×18 PNG) — used for the notification × below.
  closeNormal = "${pkgs.chicago95}/share/themes/Chicago95/gtk-3.0/buttons/close_normal.png";
  closePressed = "${pkgs.chicago95}/share/themes/Chicago95/gtk-3.0/buttons/close_pressed.png";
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

    # A raised Win95 panel — the silver face + the taskbar's 2px bevel.
    style = ''
      * { font-family: "${f.family}"; text-shadow: none; }

      /* Raised bevel over the silver face: highlight on top/left, shadow on
         bottom/right, square corners, hard drop shadow — the same recipe as the
         taskbar (quickshell Bevel.qml). */
      .notification-row .notification-background .notification {
        background: #${c.surface};
        border-top: 2px solid #${c.highlight};
        border-left: 2px solid #${c.highlight};
        border-right: 2px solid #${c.foregroundDim};
        border-bottom: 2px solid #${c.foregroundDim};
        border-radius: 0;
        box-shadow: 4px 4px #${c.tooltipShade};
        margin: 4px 10px 10px 4px;
      }
      /* No hover state. But swaync's BUILT-IN stylesheet tints things on hover,
         and cssPriority=user only LAYERS our rules over that default — so OMITTING
         a rule shows swaync's hover, not "nothing". To actually disable hover we
         re-assert the resting look on swaync's own :hover selectors (here + the
         close button below). This also matches Chicago95's GTK theme, where a
         raised button/panel does nothing on hover — the bevel inverts only on
         :active, a real press (menu ROWS get navy selection, but this isn't one). */
      .notification-row .notification-background .notification .notification-default-action:hover {
        background: transparent; /* resting: the silver .notification face shows through */
      }
      .notification-group.collapsed:hover .notification-row:not(:only-child) .notification {
        background-color: #${c.surface}; /* grouped + collapsed: no dark hover flash */
      }
      .notification-row .notification-background .notification.critical {
        border: 2px solid #${c.borderUrgent};
      }

      /* Chicago95's balloon gives the text even breathing room (xfce default
         padding), and the summary is bold but the SAME size as the body — the
         weight alone is the hierarchy, not a larger title. */
      .notification-content { padding: 8px 12px; }
      .notification-content .text-box label,
      .notification-content .text-box .summary,
      .notification-content .text-box .time,
      .notification-content .text-box .body { color: #${c.foreground}; font-size: 13px; }
      .notification-content .text-box .summary { font-weight: bold; }
      .notification-content .text-box .time,
      .notification-content .text-box .body { font-weight: normal; }

      /* The × is Chicago95's real Win95 titlebar close button — close_normal.png
         (raised bevel + × baked into the pixel art), close_pressed.png when pressed.
         We hide swaync's own "×" label (color: transparent) and drop its round
         floating button. swaync anchors the button to the OUTER corner so it
         overflowed the panel; margin-top/right seat it INSIDE the top-right corner
         (the 16px right clears the panel's own 10px right margin + drop shadow). */
      .close-button {
        background-color: transparent;
        background-image: url("${closeNormal}");
        background-repeat: no-repeat; background-position: center; background-size: 18px 18px;
        color: transparent; text-shadow: none;
        border: none; border-radius: 0; box-shadow: none;
        min-width: 18px; min-height: 18px; padding: 0;
        margin-top: 8px; margin-right: 16px; margin-bottom: 0; margin-left: 0;
      }
      /* No hover change (keep the raised asset; this also cancels swaync's default
         close-button hover, which would retint it). */
      .close-button:hover {
        background-color: transparent;
        background-image: url("${closeNormal}");
        background-repeat: no-repeat; background-position: center; background-size: 18px 18px;
      }
      /* Press sinks it — the authentic Win95 button feedback. */
      .close-button:active {
        background-image: url("${closePressed}");
        background-repeat: no-repeat; background-position: center; background-size: 18px 18px;
      }

      /* Control center (where DND'd notifications are kept): gray Win95 panel. */
      .control-center { background: #${c.surface}; color: #${c.foreground}; }
      .control-center .notification-background .notification { box-shadow: none; }
    '';
  };
}
