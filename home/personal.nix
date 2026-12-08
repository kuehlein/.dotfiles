# Personal user profile (kuehlein) = shared base + personal identity, the GitHub
# SSH setup, and personal device shortcuts (none of which belong in common.nix).
{ ... }: {
  imports = [
    ./common.nix
    ./programs/fcitx5.nix # CJK input methods (kuehlein only)
  ];

  programs.git.settings = {
    # Git identity (per-user; work.nix sets its own).
    user = {
      email = "30834677+kuehlein@users.noreply.github.com";
      name = "Kyle Uehlein";
    };
    # Rewrite GitHub remotes to SSH — needs the key below, so personal-only.
    url."ssh://git@github.com/".insteadOf = [
      "https://github.com/"
      "gh:"
      "github:"
    ];
  };

  programs.ssh = {
    enable = true;
    settings."github.com" = {
      hostname = "github.com";
      user = "git";
      # Key deployed by modules/system/secrets.nix (to /home/kuehlein only).
      identityFile = "~/.ssh/id_ed25519_github";
      identitiesOnly = true;
      addKeysToAgent = "yes";
    };
  };

  # Personal device shortcuts (kept out of the neutral shared base).
  programs.zsh.shellAliases = {
    headphones = "bluetoothctl connect 38:18:4C:19:92:DE";
    headphones-off = "bluetoothctl disconnect 38:18:4C:19:92:DE";
  };
}
