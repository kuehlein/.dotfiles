# Shared home-manager base — imported by every user profile (personal.nix,
# work.nix). Keep this NEUTRAL: no per-user identity, secrets, or keys here.
{ neovim-config, pkgs, ... }: {
  imports = [
    ./programs/browsers.nix
    ./programs/direnv.nix
    ./programs/git.nix
    ./programs/gtk.nix
    ./programs/kitty.nix
    ./programs/swaync.nix
    ./programs/quickshell
    ./programs/presenterm.nix
    ./programs/sway.nix
    ./programs/sway-session.nix
    ./programs/swayosd.nix
    ./programs/swaync-fullscreen-inhibit.nix
    ./programs/zsh.nix
  ];

  home.stateVersion = "25.05";

  home.sessionVariables = {
    EDITOR = "nvim";
  };

  # User-facing packages, shared by every profile. System/OS tooling lives in
  # modules/system/packages.nix; keeping apps here (home.packages) means they go
  # into each user's profile instead of leaking to root and unrelated users.
  home.packages = with pkgs; [
    # GUI apps
    inkscape libreoffice presenterm proton-pass vlc

    # Browsers
    mullvad-browser tor-browser

    # Dev
    claude-code gcc nodejs python3 sqlite
    neovim-config.packages.${pkgs.stdenv.hostPlatform.system}.default

    # Desktop / Wayland session tools
    fastfetch grim gvfs libnotify nemo quickshell slurp swappy wl-clipboard

    # Input-method config GUI
    qt6Packages.fcitx5-configtool

    # CLI
    bat fd htop jq ripgrep tmux tree unzip zip
  ];

  services.gnome-keyring = {
    enable = true;
    components = [ "secrets" "ssh" ];
  };
}
