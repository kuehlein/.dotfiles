{ pkgs, ... }: {
  programs.chromium = {
    enable = true;
    commandLineArgs = [
      "--enable-features=WebUIDarkMode,HeuristicMemorySaver"
      "--force-dark-mode"
    ];
    package = pkgs.brave;
  };

  # Brave forces its own dark mode via the flags above. We deliberately do NOT
  # set org.gnome.desktop.interface `color-scheme = prefer-dark` here: that key is
  # libadwaita's/GTK4's dark-light switch and would fight the light Chicago95 GTK
  # theme (it's not "independent of the GTK theme" — it IS the theme signal).
}
