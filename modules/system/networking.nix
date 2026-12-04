{ ... }: {
  networking = {
    firewall.enable = true;
    hostName = "t490";
    networkmanager.enable = true;
  };

  # Mullvad VPN: `enable` runs the daemon; `gui.enable` installs the desktop app
  # (the `mullvad` CLI comes with it). No account/credits needed to have it
  # available. NOTE: as of nixpkgs 2026.4, pkgs.mullvad-vpn no longer bundles the
  # daemon, so we leave `package` unset and let the module pull the daemon.
  services.mullvad-vpn = {
    enable = true;
    gui.enable = true;
  };

  time.timeZone = "America/New_York";
}
