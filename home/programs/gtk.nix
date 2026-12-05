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

    # UI font from theme.nix (W95FA).
    font = {
      name = theme.fonts.ui.family;
      size = theme.fonts.ui.size;
    };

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

  # Unify the cursor across GTK + XWayland (exports XCURSOR_THEME/SIZE);
  # Quickshell picks it up via the env. Sway gets it from a `seat * xcursor_theme`
  # line in home/programs/sway.nix (the pointerCursor `sway.enable` option can't
  # be used here — it clashes with our `config = null`).
  home.pointerCursor = {
    enable = true;
    package = chicago95-cursors;
    name = theme.theme.cursorTheme;
    size = theme.theme.cursorSize;
    gtk.enable = true;
    x11.enable = true;
  };

  # W95FA — the Windows 95 UI font (theme.nix `fonts.ui`), wired into GTK above
  # and into Sway via home/programs/sway.nix.
  home.packages = [ w95fa ];
}
