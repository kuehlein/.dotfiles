# Personal user profile (kuehlein) = shared base + personal identity.
{ ... }: {
  imports = [ ./common.nix ];

  # Git identity (per-user; work.nix sets its own in Stage 3b).
  programs.git.settings.user = {
    email = "30834677+kuehlein@users.noreply.github.com";
    name = "Kyle Uehlein";
  };
}
