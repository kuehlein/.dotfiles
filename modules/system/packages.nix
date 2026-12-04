{ neovim-config, pkgs, ... }: {
  environment = {
    systemPackages = with pkgs; [
      # Apps
      inkscape libreoffice presenterm proton-pass vlc

      # Browsing
      mullvad-browser tor-browser

      # Dev (general)
      claude-code gcc nodejs python3 neovim-config.packages.${pkgs.stdenv.hostPlatform.system}.default sqlite

      # Git & SSH
      git openssh

      # Hardware Utilities
      inxi lshw dmidecode pulseaudio

      # Input Methods
      qt6Packages.fcitx5-configtool

      # Misc.
      brightnessctl
      cacert
      fastfetch
      grim
      gvfs
      libnotify
      lm_sensors
      mako
      nemo
      quickshell
      slurp
      socat
      swappy
      wl-clipboard

      # Nix
      direnv nix-prefetch-scripts

      # Utilities
      bat curl fd htop jq ripgrep tmux tree unzip wget zip
    ];

    variables = {
      SSL_CERT_FILE = "/etc/ssl/certs/ca-bundle.crt";
      GIT_SSL_CAINFO = "/etc/ssl/certs/ca-bundle.crt";
      NIX_SSL_CERT_FILE = "/etc/ssl/certs/ca-bundle.crt";

      # fcitx5 environment variables for Wayland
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
    fcitx5.addons = with pkgs; [ qt6Packages.fcitx5-chinese-addons ];
  };

  powerManagement.enable = true;
}
