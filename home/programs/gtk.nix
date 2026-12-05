# GTK + icon + cursor theming (Chicago95), plus the W95FA UI font package.
# Theme / icon / cursor *names* come from theme.nix (the single source of truth);
# the packages that provide them are resolved here.
{ pkgs, ... }:
let
  theme = import ../../theme.nix;
  w95fa = pkgs.callPackage ../packages/w95fa.nix { };
  chicago95-cursors = pkgs.callPackage ../packages/chicago95-cursors.nix { };
in
{
  gtk = {
    enable = true;

    theme = {
      package = pkgs.chicago95;
      name = theme.theme.gtkTheme;
    };

    iconTheme = {
      package = pkgs.chicago95;
      name = theme.theme.iconTheme;
    };

    # Chicago95 is a light theme; stop apps from forcing a dark variant.
    gtk3.extraConfig.gtk-application-prefer-dark-theme = false;
    gtk4.extraConfig.gtk-application-prefer-dark-theme = false;
  };

  # Unify the cursor across GTK + XWayland (exports XCURSOR_THEME/SIZE); Sway and
  # Quickshell pick up the same via the environment.
  home.pointerCursor = {
    package = chicago95-cursors;
    name = theme.theme.cursorTheme;
    size = theme.theme.cursorSize;
    gtk.enable = true;
    x11.enable = true;
  };

  # W95FA (Windows 95 UI font) is available now; it becomes the UI font in the
  # Stage 5 palette/font flip (theme.nix `fonts.ui`).
  home.packages = [ w95fa ];
}
