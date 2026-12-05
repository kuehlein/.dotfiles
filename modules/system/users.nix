{ pkgs, ... }: {
  users.users = {
    kuehlein = {
      description = "kuehlein - admin";
      # Only wheel (sudo) + networkmanager (nmcli). logind grants the active
      # session its own audio/video/input/GPU via seat ACLs, so those groups are
      # unnecessary here — and on the sandboxed contract user they were a
      # privilege-escalation surface (input = keylogging). See docs/AUDIT.md.
      # docker/libvirtd were dead memberships (no such services/groups enabled).
      extraGroups = [
        "networkmanager" # Manage Wi-Fi/VPN without root (nmcli workflow).
        "wheel"          # sudo.
      ];
      isNormalUser = true;
      shell = pkgs.zsh;
    };
  };

  programs.zsh.enable = true;
}
