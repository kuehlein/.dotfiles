{ pkgs, ... }: {
  programs.chromium = {
    enable = true;
    commandLineArgs = [
      "--enable-features=WebUIDarkMode,HeuristicMemorySaver"
      "--force-dark-mode" # dark web *content*; browser chrome follows Brave's own theme
    ];
    package = pkgs.brave;
  };

  # Dark browser *chrome* is set per-profile in Brave (Settings -> Appearance -> Dark),
  # NOT here. The old `dconf org.gnome.desktop.interface color-scheme = prefer-dark`
  # stopped landing in dconf (dead code), and since Stage 4 the GTK theme is the light
  # Chicago95 — so Brave's "follow system" renders light. Decoupling via Brave's own
  # Dark setting is the Stage-5 plan. System-wide dark for GTK4/libadwaita apps, if
  # wanted, is a Stage-5 task (needs a color-scheme mechanism that actually applies).
}
