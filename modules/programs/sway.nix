# System-level SwayFX enablement: provides the binary, the Wayland session,
# portals/polkit/dbus wiring, and the GTK wrapper. The sway *config* now lives
# in home-manager (home/programs/sway.nix) so it can be per-user — see
# docs/ROADMAP.md.
{ pkgs, ... }: {
  fonts.packages = with pkgs; [
    maple-mono.NF
    noto-fonts-cjk-sans # CJK coverage (fcitx5 Chinese input)
  ];

  programs.sway = {
    enable = true;
    package = pkgs.swayfx;
    extraPackages = with pkgs; [
      # Terminal
      kitty

      # Desktop
      swaylock swayidle kanshi
    ];
    wrapperFeatures.gtk = true;
  };

  security.pam.services.swaylock = {};
}
