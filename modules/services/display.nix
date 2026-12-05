{ pkgs, ... }: {
  services = {
    displayManager = {
      # programs.sway (modules/programs/sway.nix) already registers the Sway
      # session. A `sessionPackages = [ sway ]` here would add a duplicate
      # session entry — intentionally omitted.
      ly.enable = true;
    };

    # Lid switch behavior
    logind.settings.Login = {
      HandleLidSwitch = "suspend";
      HandleLidSwitchDocked = "ignore";
    };
  };

  xdg.portal = {
    enable = true;
    wlr.enable = true;
    extraPortals = [ pkgs.xdg-desktop-portal-gtk ];
    config.common.default = "*";
  };

  security.polkit.enable = true;

  # Unlock gnome-keyring at login so the ssh agent + stored secrets are usable.
  security.pam.services.ly.enableGnomeKeyring = true;
}
