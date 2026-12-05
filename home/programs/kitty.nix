{ ... }:
let
  theme = import ../../theme.nix;
  mono = theme.fonts.mono;
in {
  programs.kitty = {
    enable = true;

    settings = {
      # Cursor
      cursor_shape = "block";
      shell_integration = "no-cursor";

      # Padding
      window_padding_width = theme.spacing.terminalPaddingX;
      window_padding_height = theme.spacing.terminalPaddingY;

      # Scrollback
      scrollback_lines = 3000;

      # Font (DOS VGA from theme.nix)
      font_family = mono.family;
      font_size = mono.size;

      # Remote control (used by shell wrappers e.g. `presenterm`)
      allow_remote_control = "yes";

      # Opacity
      background_opacity = "0.985";

      # Colors — the Win95 MS-DOS Prompt: a black screen with the VGA palette
      background = "#${theme.colors.black}";
      foreground = "#${theme.colors.white}";
      cursor = "#${theme.colors.white}";
      selection_background = "#${theme.colors.selection}";
      selection_foreground = "#${theme.colors.selectionText}";

      # ANSI colors — standard order, VGA palette (0-7 normal, 8-15 bright)
      color0 = "#${theme.colors.black}";
      color1 = "#${theme.colors.red}";
      color2 = "#${theme.colors.green}";
      color3 = "#${theme.colors.yellow}";
      color4 = "#${theme.colors.blue}";
      color5 = "#${theme.colors.magenta}";
      color6 = "#${theme.colors.cyan}";
      color7 = "#${theme.colors.white}";
      color8 = "#${theme.colors.brightBlack}";
      color9 = "#${theme.colors.brightRed}";
      color10 = "#${theme.colors.brightGreen}";
      color11 = "#${theme.colors.brightYellow}";
      color12 = "#${theme.colors.brightBlue}";
      color13 = "#${theme.colors.brightMagenta}";
      color14 = "#${theme.colors.brightCyan}";
      color15 = "#${theme.colors.brightWhite}";
    };

    keybindings = {
      "ctrl+shift+plus" = "change_font_size all +1.0";
      "ctrl+shift+minus" = "change_font_size all -1.0";
    };
  };
}
