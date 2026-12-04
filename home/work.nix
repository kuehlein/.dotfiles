# Sandboxed 3rd-party contract profile = shared base + this contract's identity.
# Instantiated per-contract by modules/system/contracts.nix, which passes
# `contract` (name / gitName / gitEmail). Add or remove contracts *there*.
#
# Per-contract secrets: this contract has its own age key and a secrets/work.yaml
# rule in .sops.yaml, so `sops secrets/work.yaml` (as this user) encrypts to it.
# Nothing is deployed yet — wire a secret in when the contract needs one, per
# docs/SECRETS.md ("Deploy a user secret").
{ contract, ... }: {
  imports = [ ./common.nix ];

  # Git identity for this contract (distinct from personal + other contracts).
  programs.git.settings.user = {
    name = contract.gitName;
    email = contract.gitEmail;
  };
}
