{ pkgs, ... }: {
  programs.chromium = {
    enable = true;
    commandLineArgs = [
      "--enable-features=WebUIDarkMode,HeuristicMemorySaver"
      "--force-dark-mode" # dark web *content*; browser chrome follows Brave's own theme
      # Note: session restore is driven by the RestoreOnStartup managed policy in
      # modules/packages/brave.nix (the --restore-last-session /
      # --disable-session-crashed-bubble flags were no-ops in this Brave build).
    ];
    package = pkgs.brave;
  };

  # Dark browser *chrome* follows the system "prefer-dark" color-scheme set in
  # home/programs/gtk.nix (Brave's default is color_scheme2 = follow system).
  # That preference now actually lands because the dconf backend is enabled
  # (modules/services/display.nix) — earlier it had nowhere to persist. If a
  # profile ever needs to override it, Brave Settings -> Appearance -> Mode does.
}
