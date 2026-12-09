# mako (Wayland notification daemon).
#
# Win95 look, matching Chicago95's own xfce4-notifyd theme
# (share/themes/Chicago95/xfce-notify-4.0/gtk.css): a pale-yellow balloon tip,
# black text, a thin black border, slight rounding. The palette + UI font come
# from theme.nix (the single source of truth). mako has no drop shadow and no
# per-side 3D bevel, so those parts of the Chicago95 CSS can't be reproduced.
#
# Also wires the "do-not-disturb" mode toggled by the taskbar bell
# (`makoctl mode -t do-not-disturb`, see home/programs/quickshell/config/
# taskbar/SysTray.qml). DND hides every notification EXCEPT urgency=critical
# (e.g. the low-battery warning), so it can't swallow something you need to see.
{ lib, pkgs, ... }:
let
  theme = import ../../theme.nix;
  c = theme.colors;
  f = theme.fonts.ui;
in {
  xdg.configFile."mako/config".text = ''
    # --- Chicago95 balloon-tip styling (palette + font from theme.nix) ---
    font=${f.family} ${toString f.size}
    background-color=#${c.tooltip}
    text-color=#${c.foreground}
    border-color=#${c.foreground}
    border-size=1
    border-radius=5
    padding=8
    margin=10
    width=360
    default-timeout=6000

    # Resolve icons (e.g. battery-caution) from the Chicago95 theme. mako only
    # searches icon-path + hicolor -- it does NOT read the dconf/GTK icon theme
    # -- so point it at the theme base explicitly (it walks the subdirs itself).
    icon-path=${pkgs.chicago95}/share/icons/Chicago95
    max-icon-size=48

    # Critical notifications (e.g. the low-battery warning): red frame, and
    # never auto-expire.
    [urgency=critical]
    border-color=#${c.borderUrgent}
    border-size=2
    default-timeout=0

    # --- Do Not Disturb (toggled by the taskbar bell) ---
    # Hide everything while the mode is active...
    [mode=do-not-disturb]
    invisible=1

    # ...except critical ones, so DND never swallows the low-battery warning.
    [mode=do-not-disturb urgency=critical]
    invisible=0
  '';

  # Apply the config on `switch` without a relogin (no-op if mako isn't running,
  # e.g. activating from a TTY). Mirrors home/programs/fcitx5.nix.
  home.activation.makoReload = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    run sh -c "${pkgs.mako}/bin/makoctl reload >/dev/null 2>&1 || true"
  '';
}
