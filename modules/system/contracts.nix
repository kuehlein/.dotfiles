# Per-contract sandboxed users (tier-2 isolation: own home, keyring, ssh keys,
# secrets, browser — isolated from personal AND from each other).
#
#   Spin up a contract : add an entry to `contracts` below → `nixos-rebuild
#                        switch` → `sudo passwd <name>` → pick it at the login.
#   Tear one down      : delete its entry → rebuild → `sudo rm -rf /home/<name>`.
#
# Each contract is a non-admin user (no `wheel`, no `docker`/`libvirtd` — those
# are effectively root and would break the isolation). For a contract that runs
# *untrusted* code, use a microVM instead (see docs/ROADMAP.md, tier 3).
{ pkgs, lib, ... }:
let
  contracts = [
    {
      name = "work";
      gitName = "Kyle Uehlein";
      gitEmail = "work@change-me.invalid"; # TODO: set this contract's real email
    }
  ];

  mkUser = c: lib.nameValuePair c.name {
    isNormalUser = true;
    description = "${c.name} — sandboxed 3rd-party contract (non-admin)";
    extraGroups = [ "audio" "video" "input" "networkmanager" ];
    shell = pkgs.zsh;
  };

  mkHome = c: lib.nameValuePair c.name ({ ... }: {
    imports = [ ../../home/work.nix ];
    _module.args.contract = c;
  });
in
{
  users.users = lib.listToAttrs (map mkUser contracts);
  home-manager.users = lib.listToAttrs (map mkHome contracts);
}
