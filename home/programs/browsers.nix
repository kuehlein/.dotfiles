{ pkgs, ... }: {
  programs.chromium = {
    enable = true;
    commandLineArgs = [
      "--enable-features=WebUIDarkMode,HeuristicMemorySaver"
      "--force-dark-mode" # dark web *content*; browser chrome follows Brave's own theme

      # Session restore: Brave is single-process and gets killed uncleanly at
      # logout/reboot, so the sway session-restore (home/programs/sway-session.nix)
      # launches it ONCE and lets Brave reopen its own windows + tabs. These make
      # that silent and reliable: always resume the last session, and suppress the
      # "didn't shut down correctly" bubble.
      "--restore-last-session"
      "--disable-session-crashed-bubble"
    ];
    package = pkgs.brave;
  };

  # Dark browser *chrome* follows the system "prefer-dark" color-scheme set in
  # home/programs/gtk.nix (Brave's default is color_scheme2 = follow system).
  # That preference now actually lands because the dconf backend is enabled
  # (modules/services/display.nix) — earlier it had nowhere to persist. If a
  # profile ever needs to override it, Brave Settings -> Appearance -> Mode does.
}
