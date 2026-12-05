{ pkgs, ... }: {
  programs.chromium = {
    enable = true;
    commandLineArgs = [
      "--enable-features=WebUIDarkMode,HeuristicMemorySaver"
      "--force-dark-mode"
    ];
    package = pkgs.brave;
  };

  # Deliberate global dark-mode preference. NOTE: this GNOME key is what actually
  # drives dark *chrome* in Brave (the flags above only dark-mode web content); it
  # also darkens GTK4/libadwaita apps. That's in tension with the light Chicago95
  # (Win95) look — the light-vs-dark end state is a Stage-5 decision. If you later
  # want a light Win95 desktop but a dark browser, set Brave's own Appearance ->
  # Dark (per-profile) and drop this key instead.
  dconf.settings."org/gnome/desktop/interface".color-scheme = "prefer-dark";
}
