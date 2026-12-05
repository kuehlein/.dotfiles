{ pkgs, ... }: {
  services = {
    displayManager = {
      # SwayFX registers its own greeter session via programs.sway (see
      # modules/programs/sway.nix). A `sessionPackages = [ sway ]` here would add
      # a SECOND, vanilla-sway session entry — intentionally omitted.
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
