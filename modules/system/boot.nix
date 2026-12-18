{ ... }: {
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
}
