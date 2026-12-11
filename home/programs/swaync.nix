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
  # Chicago95's real 16×16 checkbox pixel art — for the Do-Not-Disturb checkbox below.
  checkOff = "${pkgs.chicago95}/share/themes/Chicago95/gtk-3.0/assets/checkbox-unchecked.png";
  checkOn = "${pkgs.chicago95}/share/themes/Chicago95/gtk-3.0/assets/checkbox-checked.png";

  # swaync, patched so a buttons-grid toggle shrinks to content width and LEFT-aligns
  # (halign = START). Upstream, swaync sets the buttons-grid FlowBox hexpand=true and
  # the button defaults to halign=FILL, so the lone DND toggle stretches to the full
  # control-center width with a CENTERED label — and GTK4 CSS has no halign/text-align/
  # max-width to counter it (verified against swaync's source + the GTK4 CSS spec). This
  # one line in toggleButton.vala lets the DND control read as a conventional Win95
  # checkbox: "[x] Do Not Disturb", box + label adjacent. See docs/ROADMAP or git log.
  swayncPkg = pkgs.swaynotificationcenter.overrideAttrs (old: {
    postPatch = (old.postPatch or "") + ''
      substituteInPlace src/controlCenter/widgets/shared/toggleButton.vala \
        --replace-fail 'this.set_has_frame (true);' \
          'this.set_has_frame (true); this.halign = Gtk.Align.START;'
    '';
  });
in {
  services.swaync = {
    enable = true;
    package = swayncPkg; # content-width, left-aligned toggle (see swayncPkg above)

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
      # The control center's DND control is a libadwaita GtkSwitch (an iOS-style
      # pill) that can't be reshaped into a Win95 control — so swap it for a Win95
      # toggle BUTTON via buttons-grid. DND is still reachable (and shows state) on
      # the taskbar bell (SysTray.qml) and $mod+Shift+n, so nothing is lost.
      widgets = [ "title" "buttons-grid" "notifications" ];
      widget-config.buttons-grid = {
        buttons-per-row = 1;
        actions = [{
          label = "Do Not Disturb";
          type = "toggle";
          # swaync runs each command as `/bin/sh -c "<cmd>"`, so use NO inner double
          # quotes and NO `sh -c` wrapper — either one mangles the argv (verified: with
          # them the command silently failed and the box never ticked). swaync sets
          # $SWAYNC_TOGGLE_STATE to the toggle's new state; drive dnd to match it.
          command = "[ $SWAYNC_TOGGLE_STATE = true ] && swaync-client -dn || swaync-client -df";
          # Runs on each control-center open to reflect live dnd — ticks the box when on.
          update-command = "[ $(swaync-client -D) = true ] && echo true || echo false";
        }];
      };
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

      /* ===== Control center: a raised Win95 panel =====
         swaync is GTK4/libadwaita and Chicago95 ships no gtk-4.0 theme, so it falls
         back to dark Adwaita — but cssPriority=user layers THESE rules ABOVE
         libadwaita (verified on-box: a user-CSS probe recoloured even the native
         Clear-All button), so the silver face + taskbar bevel win. */
      .control-center {
        background: #${c.surface}; color: #${c.foreground};
        border-top: 2px solid #${c.highlight}; border-left: 2px solid #${c.highlight};
        border-right: 2px solid #${c.foregroundDim}; border-bottom: 2px solid #${c.foregroundDim};
        border-radius: 0; padding: 2px;
      }
      .control-center .notification-background .notification { box-shadow: none; }

      /* Header → a Win95 window title bar: navy ground, white bold title. */
      .widget.widget-title { background: #${c.primary}; margin: 0; border-radius: 0; padding: 3px 4px; }
      .widget-title > label { color: #${c.highlight}; font-weight: bold; font-size: 13px; }

      /* "Clear All" is a native libadwaita GtkButton; user CSS overrides it
         (verified on-box) into a raised Win95 button whose bevel inverts on press. */
      .widget-title > button {
        background: #${c.surface}; color: #${c.foreground};
        border-top: 2px solid #${c.highlight}; border-left: 2px solid #${c.highlight};
        border-right: 2px solid #${c.foregroundDim}; border-bottom: 2px solid #${c.foregroundDim};
        border-radius: 0; box-shadow: none; min-height: 0; padding: 2px 10px;
      }
      .widget-title > button:hover {
        background: #${c.surface};
        border-top: 2px solid #${c.highlight}; border-left: 2px solid #${c.highlight};
        border-right: 2px solid #${c.foregroundDim}; border-bottom: 2px solid #${c.foregroundDim};
      }
      .widget-title > button:active {
        border-top: 2px solid #${c.foregroundDim}; border-left: 2px solid #${c.foregroundDim};
        border-right: 2px solid #${c.highlight}; border-bottom: 2px solid #${c.highlight};
      }

      /* Do Not Disturb → a Win95 CHECKBOX. swaync's buttons-grid toggle is a
         GtkToggleButton (node: button.toggle, active = :checked — NOT a .active
         class; verified against swaync source). The swayncPkg patch above makes it
         content-width + left-aligned, so dressing it flat with Chicago95's 16px
         checkbox pixel art (a left background image, swapped to the ticked art on
         :checked) reads as a conventional "[x] Do Not Disturb" — box + label
         adjacent. padding-left clears the box; the label sits right after it. */
      .widget-buttons-grid { padding: 4px 10px 2px 10px; }
      .widget-buttons-grid flowboxchild > button {
        background-color: transparent;
        background-image: url("${checkOff}");
        background-repeat: no-repeat; background-position: left center; background-size: 16px 16px;
        color: #${c.foreground}; font-weight: normal; /* checkbox labels aren't bold */
        border: none; border-radius: 0; box-shadow: none; outline: none;
        min-height: 0; padding: 3px 8px 3px 22px;
      }
      .widget-buttons-grid flowboxchild > button:hover {
        background-color: transparent;
        background-image: url("${checkOff}");
        background-repeat: no-repeat; background-position: left center; background-size: 16px 16px;
      }
      .widget-buttons-grid flowboxchild > button.toggle:checked {
        background-color: transparent;
        background-image: url("${checkOn}");
        background-repeat: no-repeat; background-position: left center; background-size: 16px 16px;
        border: none; box-shadow: none; outline: none;
      }

      /* Stored notifications sit in a sunken white Win95 list field. */
      .control-center .control-center-list {
        background: #${c.highlight};
        border-top: 2px solid #${c.foregroundDim}; border-left: 2px solid #${c.foregroundDim};
        border-right: 2px solid #${c.highlight}; border-bottom: 2px solid #${c.highlight};
        border-radius: 0; padding: 2px; margin-top: 4px;
      }
      .control-center .control-center-list-placeholder { color: #${c.foregroundDim}; opacity: 1; }
    '';
  };
}
