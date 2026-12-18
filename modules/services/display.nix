{ pkgs, ... }:
let
  w95fa = pkgs.callPackage ../../home/packages/w95fa.nix { };

  # The Chicago95 SDDM login, ported to Qt6. The stock theme is Qt5
  # (QtQuick.Controls 1.4), which the Qt6 sddm can't load — so we reuse the original
  # theme's SVG assets but ship our own Qt6 main.qml. It adds a Win95 username
  # combobox (profiles, last user default), auto-focuses the password, and paints a
  # charcoal background instead of the bright teal. See modules/services/
  # chicago95-sddm-qt6/main.qml.
  chicago95-sddm = pkgs.runCommand "chicago95-sddm-qt6" { } ''
    dst="$out/share/sddm/themes/Chicago95-Qt6"
    mkdir -p "$dst"
    cp -r ${pkgs.chicago95}/share/sddm/themes/Chicago95/. "$dst"/
    chmod -R u+w "$dst"
    cp ${./chicago95-sddm-qt6/main.qml} "$dst/main.qml"
    rm -f "$dst/main.qmlc" # stale Qt5 compiled cache
    # Mark the theme as Qt6 so SDDM launches sddm-greeter-qt6. Without this, the
    # metadata's QtVersion defaults to 5, SDDM looks for the (absent) Qt5
    # `sddm-greeter`, and silently falls back to its default theme.
    printf '\nQtVersion=6\n' >> "$dst/metadata.desktop"
  '';
in
{
  # SDDM (Qt6, Wayland) with the Qt6 Chicago95 "Enter Network Password" theme —
  # replaces ly. SDDM is heavier than greetd but is the only path to the authentic
  # Chicago95 login (which ships as an SDDM theme) with a real user picker.
  services.displayManager.sddm = {
    enable = true;
    package = pkgs.kdePackages.sddm;
    wayland.enable = true;
    theme = "Chicago95-Qt6";
  };

  # The ported theme + the W95FA UI font, available to the greeter (a system user
  # with no home-manager).
  environment.systemPackages = [ chicago95-sddm ];
  fonts.packages = [ w95fa ];

  # Lid switch behavior
  services.logind.settings.Login = {
    HandleLidSwitch = "suspend";
    HandleLidSwitchDocked = "ignore";
  };

  xdg.portal = {
    enable = true;
    wlr.enable = true;
    extraPortals = [ pkgs.xdg-desktop-portal-gtk ];
    config.common.default = "*";
  };

  security.polkit.enable = true;

  # dconf backend: makes gsettings persist values (e.g. the dark color-scheme set
  # per-user in home/programs/gtk.nix), which xdg-desktop-portal-gtk then reports to
  # libadwaita / GTK4 / Firefox / Brave. Without it, the preference has nowhere to land.
  programs.dconf.enable = true;

  # Unlock gnome-keyring at login so the ssh agent + stored secrets are usable.
  security.pam.services.sddm.enableGnomeKeyring = true;
}
