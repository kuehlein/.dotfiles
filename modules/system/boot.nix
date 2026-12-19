{ pkgs, ... }:
let
  # Nix OS (Win95-style) boot splash — see home/packages/nixos-plymouth.nix.
  nixos-plymouth = pkgs.callPackage ../../home/packages/nixos-plymouth.nix { };
in
{
  boot.loader = {
    efi.canTouchEfiVariables = true;
    systemd-boot.enable = true;
  };

  # Systemd-based initrd (stage 1) instead of the legacy shell-script one. The modern,
  # better-maintained path: the reliable way to show Plymouth from early boot and —
  # later — to render a themed LUKS unlock prompt (systemd-ask-password). Enabled on
  # its own first so a reboot validates this boot-critical change in isolation before
  # the Chicago95 Plymouth splash layers on top. Rollback = previous generation at the
  # systemd-boot menu.
  boot.initrd.systemd.enable = true;

  # Nix OS (Win95-style) boot splash: a NixOS snowflake + "Nix OS" on a Win95 cloud
  # background with a scrolling Win95 progress bar, built in-repo from a committed
  # background + the stock Chicago95 Plymouth script (which also carries the password
  # dialog for a themed LUKS prompt later). `quiet` + a low console log level keep
  # kernel/udev text off the splash.
  boot.plymouth = {
    enable = true;
    theme = "NixOS95";
    themePackages = [ nixos-plymouth ];
  };
  boot.kernelParams = [ "quiet" "udev.log_level=3" ];
  boot.consoleLogLevel = 3;

  # Load the Intel GPU driver in the initrd for early KMS. Without it, i915 loads
  # ~6s into boot (userspace) and the display hands off simpledrm -> i915 mid-boot:
  # Plymouth draws the whole time, but the panel only shows it for the last ~2s. In
  # the initrd, i915 drives the panel from the start, so the Win95 splash is visible
  # its full ~7s with no mid-boot framebuffer switch. (T490 = Intel CoffeeLake.)
  boot.initrd.kernelModules = [ "i915" ];
}
