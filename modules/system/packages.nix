{ pkgs, ... }: {
  environment = {
    # System / OS tooling only. User-facing apps live in home/common.nix
    # (home.packages) so they don't leak to root or to unrelated users.
    systemPackages = with pkgs; [
      # Version control + network base (git is needed by `nixos-rebuild --flake`)
      git openssh curl wget

      # Certificates
      cacert

      # Hardware diagnostics / control
      brightnessctl dmidecode inxi lm_sensors lshw

      # Nix + low-level
      nix-prefetch-scripts socat
    ];

    # fcitx5 input-method environment (Wayland). CA/SSL vars intentionally dropped:
    # NixOS sets SSL_CERT_FILE / NIX_SSL_CERT_FILE from the system CA bundle already.
    variables = {
      GLFW_IM_MODULE = "fcitx";
      GTK_IM_MODULE = "fcitx";
      QT_IM_MODULE = "fcitx";
      XMODIFIERS = "@im=fcitx";
    };
  };

  # Input method configuration
  i18n.inputMethod = {
    enable = true;
    type = "fcitx5";
    fcitx5.addons = with pkgs; [ qt6Packages.fcitx5-chinese-addons fcitx5-hangul ];
  };

  powerManagement.enable = true;
}
