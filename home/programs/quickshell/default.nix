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
in
{
  # Quickshell config — forked from linux-retroism (see ./FORK.md). We've
  # diverged structurally (Chicago95 taskbar) and no longer track upstream.
  home.file.".config/quickshell" = {
    source = ./config;
    recursive = true;
  };

  # Generated from theme.nix; read by config/Config.qml's `chicago95` theme.
  home.file.".config/quickshell/chicago95-theme.json".text =
    builtins.toJSON chicago95Theme;

  # W95FA, loaded by the FontLoaders in config/shell.qml (which replace the
  # vendored Monaco/Charcoal). Placed here so the QML path stays stable.
  home.file.".config/quickshell/fonts/W95FA.otf".source =
    "${w95fa}/share/fonts/opentype/W95FA.otf";
}
