{ ... }:
let
  c = (import ../../../theme.nix).colors;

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
  # Quickshell config — vendored upstream (linux-retroism), kept mergeable with
  # minimal, clearly-marked local edits.
  home.file.".config/quickshell" = {
    source = ./config;
    recursive = true;
  };

  # Generated from theme.nix; read by config/Config.qml's `chicago95` theme.
  home.file.".config/quickshell/chicago95-theme.json".text =
    builtins.toJSON chicago95Theme;
}
