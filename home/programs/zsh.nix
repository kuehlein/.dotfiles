{ ... }: {
  programs.zsh = {
    enable = true;
    autocd = true;
    enableCompletion = true;

    history = {
      extended = true;
      save = 1000000000;
      size = 1000000000;
    };

    shellAliases = {
      # Git
      g = "git";
      ga = "git add";
      gaa = "git add .";
      gc = "git commit";
      gst = "git status";

      # Misc
      nd = "nix develop --command zsh";
      s = "kitten ssh";
      vim = "nvim";
    };

    initContent = ''
      presenterm() {
        kitty @ set-font-size 28
        command presenterm "$@"
        kitty @ set-font-size 0
      }

      if [[ -n $PS1 && -z $TMUX ]]; then
        fastfetch -c examples/21
      fi
    '';
  };
}
