# Shared home-manager base — imported by every user profile (personal.nix,
# work.nix). Keep this NEUTRAL: no per-user identity, secrets, or keys here.
{ ... }: {
  imports = [
    ./programs/browsers.nix
    ./programs/direnv.nix
    ./programs/git.nix
    ./programs/gtk.nix
    ./programs/kitty.nix
    ./programs/quickshell
    ./programs/presenterm.nix
    ./programs/sway.nix
    ./programs/zsh.nix
  ];

  home.stateVersion = "25.05";

  home.sessionVariables = {
    EDITOR = "nvim";
  };

  services.gnome-keyring = {
    enable = true;
    components = [ "secrets" "ssh" ];
  };
}
