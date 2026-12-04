{ pkgs, ... }: let
  wallpaper = ../../assets/wallpapers/copyleft.png;
  swayConfig = ./sway-config;
in {
  environment = {
    etc."sway/config".text = builtins.concatStringsSep "\n" [
      (builtins.readFile swayConfig)
      "output * bg ${wallpaper} fill"
    ];
  };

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
      swaylock swayidle
    ];
    wrapperFeatures.gtk = true;
  };

  security.pam.services.swaylock = {};
}
