{ ... }: {
  # Nix daemon settings: flakes + store hygiene (keeps the lean laptop lean).
  nix = {
    settings = {
      experimental-features = [ "nix-command" "flakes" ];
      auto-optimise-store = true; # hard-link identical files in the store
    };

    gc = {
      automatic = true;
      dates = "weekly";
      options = "--delete-older-than 30d";
    };
  };
}
