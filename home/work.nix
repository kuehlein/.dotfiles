# Sandboxed 3rd-party contract profile = shared base + this contract's identity.
# Instantiated per-contract by modules/system/contracts.nix, which passes
# `contract` (name / gitName / gitEmail). Add or remove contracts *there*.
#
# Per-contract secrets (separate age key, own ssh key) are wired in Stage 3c.
{ contract, ... }: {
  imports = [ ./common.nix ];

  # Git identity for this contract (distinct from personal + other contracts).
  programs.git.settings.user = {
    name = contract.gitName;
    email = contract.gitEmail;
  };
}
