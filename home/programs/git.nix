{ ... }: {
  programs.git = {
    enable = true;
    settings = {
      core.editor = "nvim";
      init.defaultBranch = "main";
      # user.name/email and the GitHub SSH setup are per-user (see personal.nix),
      # so contracts aren't forced onto a key path only kuehlein provisions.
    };
  };
}
