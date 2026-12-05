# Design tokens — the SINGLE SOURCE OF TRUTH for the desktop's look.
#
# Consumed by:
#   - modules/programs/sway.nix   (WM font, gaps, borders, window colors, shadows)
#   - home/programs/kitty.nix     (terminal palette + padding)
#   - home/programs/gtk.nix       (GTK + icon + cursor theme names)
#
# The Chicago95 re-skin (Stage 5) is a value swap *in this file*, not a hunt
# across the repo. Based on linux-retroism by diinki
# (https://github.com/diinki/linux-retroism).

{
  colors = {
    # Base
    background    = "101010"; # dark background
    surface       = "141216"; # window / bar background
    foreground    = "d8d8d8"; # primary text (focused windows)
    foregroundDim = "d8cab8"; # dimmed text (inactive / unfocused windows)

    # Accent
    primary = "207874"; # teal accent
    cursor  = "207874";

    # Selection
    selection     = "d8d8d8";
    selectionText = "207874";

    # Window borders (sway client.*)
    borderFocused         = "d8d8d8";
    borderFocusedInactive = "9b9b9b";
    borderUnfocused       = "9b9b9b";
    borderUrgent          = "fca002";
    borderPlaceholder     = "bababa";

    # Terminal ANSI palette (kitty)
    black   = "9400ff";
    red     = "ff0000";
    green   = "00ff5d";
    yellow  = "fce40f";
    blue    = "7b91fc";
    magenta = "ff00ee";
    cyan    = "92fcfa";
    white   = "d3d3d3";
    purple  = "AC82E9";
    violet  = "8F56E1";

    # SwayFX shadow
    shadow = "000000";
  };

  fonts = {
    # WM / UI font. Reproduces the current `Maple Mono Regular 10` sway font.
    ui = {
      family = "Maple Mono";
      weight = "Regular";
      size = 10;
    };

    # Monospace / terminal family. NOTE: kitty currently sets size only (not
    # family), so this is not yet wired to kitty; font unification lands in the
    # Stage 5 re-skin.
    mono = {
      family = "Maple Mono NF";
      size = 10;
    };
  };

  spacing = {
    gapInner = 8;
    gapOuter = 4;
    borderWidth = 1;

    # SwayFX shadow
    shadowOffset = 4;
    shadowBlurRadius = 1;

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
