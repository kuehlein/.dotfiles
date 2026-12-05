# Design tokens — the SINGLE SOURCE OF TRUTH for the desktop's look.
#
# Consumed by:
#   - modules/programs/sway.nix   (WM font, gaps, borders, window colors)
#   - home/programs/kitty.nix     (terminal palette + padding)
#   - home/programs/gtk.nix       (GTK + icon + cursor theme names)
#
# The Chicago95 re-skin (Stage 5) is a value swap *in this file*, not a hunt
# across the repo. Based on linux-retroism by diinki
# (https://github.com/diinki/linux-retroism).

{
  colors = {
    # The classic Windows 95 system palette (see docs/ROADMAP.md §3).

    # Base
    background    = "008080"; # desktop teal
    surface       = "c0c0c0"; # 3D face — bar / window chrome / buttons
    foreground    = "000000"; # primary text (on silver / white)
    foregroundDim = "808080"; # dimmed text (inactive / unfocused)

    # Accent (the active title-bar navy)
    primary = "000080";
    cursor  = "000080";

    # Selection (navy fill, white text — the Win95 highlight)
    selection     = "000080";
    selectionText = "ffffff";

    # Window borders (sway client.*)
    borderFocused         = "000080"; # active title navy
    borderFocusedInactive = "808080"; # inactive title gray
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
