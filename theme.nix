# Design tokens — the SINGLE SOURCE OF TRUTH for the desktop's look.
#
# Consumed by:
#   - home/programs/sway.nix              (WM font, cursor, gaps, borders, colors)
#   - home/programs/kitty.nix             (terminal font + palette + padding)
#   - home/programs/gtk.nix               (GTK/icon/cursor names + UI font)
#   - home/programs/quickshell/default.nix (Quickshell color roles, via a
#     generated chicago95-theme.json — see docs/ROADMAP.md §3)
#
# The Chicago95 re-skin is a value swap *in this file*, not a hunt across the
# repo. Quickshell (the taskbar/menus) is forked from linux-retroism by diinki
# (https://github.com/diinki/linux-retroism — see home/programs/quickshell/FORK.md).

{
  colors = {
    # The classic Windows 95 system palette (see docs/ROADMAP.md §3).

    # Base
    background    = "008080"; # desktop teal
    surface       = "c0c0c0"; # 3D face — bar / window chrome / buttons
    highlight     = "ffffff"; # 3D bevel highlight (white edge)
    foreground    = "000000"; # primary text (on silver / white)
    foregroundDim = "808080"; # dimmed text / dark bevel (gray)

    # Accent (the active title-bar navy)
    primary = "000080";

    # Selection (navy fill, white text — the Win95 highlight)
    selection     = "000080";
    selectionText = "ffffff";

    # Win95 tooltip pale-yellow — the taskbar's hover tooltips (quickshell
    # SysTray.qml hardcodes this same value). tooltipShade is the hard Win95 drop
    # shadow under swaync's notification panel (home/programs/swaync.nix); the
    # panel itself is the silver `surface` face, not this yellow.
    tooltip       = "ffffe1";
    tooltipShade  = "494940";

    # Window borders (sway client.*). Chicago95's window frame is silver
    # (xfwm4 border_color #c0c0c0) regardless of focus; we keep the authentic
    # silver frame for the focused window and dim unfocused ones to gray for a
    # focus cue (the navy #000080 is the *titlebar*, which we don't render).
    borderFocused         = "c0c0c0"; # silver frame (Chicago95 border_color)
    borderFocusedInactive = "808080"; # dimmed gray
    borderUnfocused       = "808080";
    borderUrgent          = "ff0000";
    borderPlaceholder     = "c0c0c0";

    # Terminal ANSI palette (kitty) — IBM VGA / Win95 console (0-7 normal, 8-15 bright)
    black   = "000000";
    red     = "aa0000";
    green   = "00aa00";
    yellow  = "aa5500"; # VGA "brown"
    blue    = "0000aa";
    magenta = "aa00aa";
    cyan    = "00aaaa";
    white   = "aaaaaa";

    brightBlack   = "555555";
    brightRed     = "ff5555";
    brightGreen   = "55ff55";
    brightYellow  = "ffff55";
    brightBlue    = "5555ff";
    brightMagenta = "ff55ff";
    brightCyan    = "55ffff";
    brightWhite   = "ffffff";
  };

  fonts = {
    # WM / UI font — the Windows 95 UI typeface (W95FA), built by
    # home/packages/w95fa.nix and added to the profile by home/programs/gtk.nix.
    ui = {
      family = "W95FA";
      weight = "Regular";
      size = 10;
    };

    # Monospace / terminal family — the DOS VGA console font shipped by
    # pkgs.chicago95 (consumed by home/programs/kitty.nix).
    mono = {
      family = "More Perfect DOS VGA";
      size = 11;
    };

    # Note: the Quickshell panel's own pixel sizes (taskbar + Start menu) are
    # QML/settings-owned (config/settings.json `bar.fontSize` + per-widget sizes),
    # not tokens here — only COLORS bridge to Quickshell (quickshell/default.nix).
  };

  spacing = {
    gapInner = 8;
    gapOuter = 4;
    borderWidth = 1;

    # kitty padding
    terminalPaddingX = 7;
    terminalPaddingY = 10;
  };

  # GTK widget / icon / cursor theme names — consumed by home/programs/gtk.nix,
  # which maps each name to the package that provides it (pkgs.chicago95, etc.).
  theme = {
    gtkTheme = "Chicago95";
    iconTheme = "Chicago95";
    cursorTheme = "Chicago95 Standard Cursors";
    cursorSize = 24;
  };
}
