{ pkgs, ... }:
let
  c = (import ../../../theme.nix).colors;
  w95fa = pkgs.callPackage ../../packages/w95fa.nix { };

  # Win95 palette mapped onto Quickshell's color roles (base/shadow/highlight/
  # urgent/accent/text/outline/outlineGradientFade). This is the single source
  # of truth; config/Config.qml loads it via a marked FileView.
  chicago95Theme = {
    base = "#${c.surface}"; # 3D face (silver)
    shadow = "#${c.foregroundDim}"; # dark bevel (gray)
    highlight = "#${c.highlight}"; # light bevel (white)
    urgent = "#${c.borderUrgent}";
    accent = "#${c.primary}"; # active title / selection (navy)
    text = "#${c.foreground}"; # black
    outline = "#${c.foreground}"; # black 1px outline
    outlineGradientFade = "#${c.foregroundDim}";
    defaultWallpaperPath = "";
  };

  # Win95 desktop launchers — config/desktop/DesktopIcons.qml renders these as a
  # left column + an upper-right column (like the Chicago95 desktop). `icon` is a
  # Chicago95 icon-theme file; `exec` is the launch argv; `action` is an internal
  # handler (keymaps -> the shortcuts window). Edit these lists to change the icons.
  ic = rel: "${pkgs.chicago95}/share/icons/Chicago95/${rel}"; # 48px = Win95 "Large Icons"
  gtkAsset = rel: "${pkgs.chicago95}/share/themes/Chicago95/gtk-3.0/assets/${rel}";
  desktopConfig = {
    left = [
      { label = "My Computer";     icon = ic "devices/48/computer.png";             exec = [ "nemo" ]; }
      { label = "Kitty";           icon = ic "apps/48/Etermutilities-terminal.png"; exec = [ "kitty" ]; }
      { label = "Brave";           icon = ic "apps/48/chromium-browser.png";        exec = [ "brave" ]; }
      { label = "Mullvad Browser"; icon = ic "apps/48/firefox_2.png";               exec = [ "mullvad-browser" ]; }
      { label = "Tor Browser";     icon = ic "apps/48/browser.png";                 exec = [ "tor-browser" ]; }
      { label = "Mullvad VPN";     icon = ic "apps/48/nm-vpn-standalone-lock.png";  exec = [ "mullvad-vpn" ]; }
      { label = "Inkscape";        icon = ic "apps/48/inkscape.png";                exec = [ "inkscape" ]; }
      { label = "LibreOffice";     icon = ic "apps/48/libreoffice-startcenter.png"; exec = [ "libreoffice" ]; }
      { label = "Proton Pass";     icon = ic "apps/48/password.png";                exec = [ "proton-pass" ]; }
      { label = "Recycle Bin";     icon = ic "places/48/emptytrash.png";            exec = [ "nemo" "trash:///" ]; }
    ];
    right = [
      { label = "Keymaps";      icon = ic "apps/48/key_bindings.png";  action = "keymaps"; }
      { label = "NixOS Manual"; icon = ic "apps/48/help-contents.png"; exec = [ "nixos-help" ]; }
    ];
  };
in
{
  # Quickshell config — forked from linux-retroism (see ./FORK.md). We've
  # diverged structurally (Chicago95 taskbar) and no longer track upstream.
  home.file.".config/quickshell" = {
    source = ./config;
    recursive = true;
  };

  # Generated from theme.nix; read by config/Config.qml's `chicago95` theme. The
  # colours are nested under `theme` to match Config.qml's JsonAdapter
  # (`property JsonObject theme`); a flat object silently fails to load, leaving
  # the whole taskbar on the upstream default palette.
  home.file.".config/quickshell/chicago95-theme.json".text =
    builtins.toJSON { theme = chicago95Theme; };

  # Generated from desktopConfig above; read by config/desktop/DesktopIcons.qml.
  home.file.".config/quickshell/desktop-icons.json".text =
    builtins.toJSON desktopConfig;

  # W95FA, loaded by the FontLoaders in config/shell.qml (which replace the
  # vendored Monaco/Charcoal). Placed here so the QML path stays stable.
  home.file.".config/quickshell/fonts/W95FA.otf".source =
    "${w95fa}/share/fonts/opentype/W95FA.otf";

  # Libre Franklin (OFL revival of ITC Franklin Gothic, the Windows 95 logo
  # face) — just the two weights the "Nix OS" Start-menu banner needs. Bundled
  # as files (like W95FA) rather than via fontconfig, so Quickshell resolves
  # them reliably. Loaded by FontLoaders in config/shell.qml.
  home.file.".config/quickshell/fonts/LibreFranklin-Black.otf".source =
    "${pkgs.libre-franklin}/share/fonts/opentype/LibreFranklin-Black.otf";
  home.file.".config/quickshell/fonts/LibreFranklin-Regular.otf".source =
    "${pkgs.libre-franklin}/share/fonts/opentype/LibreFranklin-Regular.otf";

  # Chicago95 scrollbar arrow art (the real theme assets), placed where
  # config/popups/Win95ScrollBar.qml references them (../assets/*.png).
  home.file.".config/quickshell/assets/arrow-up.png".source = gtkAsset "arrow-up.png";
  home.file.".config/quickshell/assets/arrow-down.png".source = gtkAsset "arrow-down.png";
  home.file.".config/quickshell/assets/arrow-up-disabled.png".source = gtkAsset "arrow-up-disabled.png";
  home.file.".config/quickshell/assets/arrow-down-disabled.png".source = gtkAsset "arrow-down-disabled.png";
}
