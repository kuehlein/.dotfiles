# NixOS Configuration

*Personal NixOS configuration for t490 (Lenovo ThinkPad T490)*

A modular NixOS configuration using flakes and home-manager with SwayFX.

---

## Quick Start

### Rebuild System

```bash
sudo nixos-rebuild switch --flake "/etc/nixos#t490"
```

### Update System

```bash
nix flake update
sudo nixos-rebuild switch --flake "/etc/nixos#t490"
```

---

## Common Tasks

### Update Neovim Config

**Pull latest Neovim configuration from Github**
```bash
nix flake update neovim-config
```

### Bluetooth

**Connect to paired device:**
```bash
headphones        # Connect to Sony WH-1000XM3
headphones-off    # Disconnect headphones
```

**First-time pairing:**
```bash
bluetoothctl
> power on
> agent on
> default-agent
> scan on
# Wait for device to appear, then:
> pair XX:XX:XX:XX:XX:XX
> trust XX:XX:XX:XX:XX:XX
> connect XX:XX:XX:XX:XX:XX
> exit
```

**List paired devices:**
```bash
bluetoothctl devices
```

### WiFi

```bash
# List available networks
nmcli device wifi list

# Connect to network
nmcli device wifi connect <SSID>        # Without password
nmcli device wifi connect <SSID> --ask  # With password
```

### Volume Control

```bash
pactl set-sink-volume @DEFAULT_SINK@ <x>%
```

---

## Configuration Structure

```
/etc/nixos/
├── flake.nix                  # Main flake entry point
├── configuration.nix          # Base system configuration
├── hardware-configuration.nix
│
├── modules/
│   ├── system/                # System-level configurations
│   ├── services/              # Service configurations
│   ├── programs/              # Program configurations (sway)
│   └── packages/              # Custom packages (brave, witr)
│
├── home/                      # Home-manager configurations
│   ├── common.nix             # Neutral shared base
│   ├── personal.nix           # kuehlein = common + identity
│   ├── work.nix               # per-contract sandboxed profile
│   ├── programs/
│   └── packages/              # In-repo derivations (w95fa, chicago95-cursors)
│
├── docs/                      # Documentation
│   ├── SETUP.md               # Initial setup guide
│   ├── SECRETS.md             # Secrets management guide
│   ├── REFERENCE.md           # Nix commands reference
│   ├── TROUBLESHOOTING.md     # Common issues
│   ├── MAINTENANCE.md         # Third-party package upkeep
│   ├── ROADMAP.md             # Migration plan + status
│   └── AUDIT.md               # Point-in-time code audit
│
├── secrets/                   # Encrypted secrets (sops-nix)
│   ├── secrets.yaml           # Encrypted secrets file
│   └── keys/                  # Public keys for encryption
│
└── assets/                    # Wallpapers and resources
```

---

## Documentation

- **[Setup Guide](docs/SETUP.md)** - Initial setup for SSH, Git, and GitHub
- **[Secrets Management](docs/SECRETS.md)** - Managing secrets with sops-nix
- **[Reference](docs/REFERENCE.md)** - Nix and NixOS commands
- **[Troubleshooting](docs/TROUBLESHOOTING.md)** - Common issues and solutions
- **[Maintenance](docs/MAINTENANCE.md)** - Third-party package upkeep
- **[Roadmap](docs/ROADMAP.md)** - Migration plan and status

---

## TODO

### Configuration
- Multiple host configurations
- Review and potentially remove optional systemd dependencies:
  - Consider replacing `systemd-resolved` with traditional DNS
  - Evaluate `systemd-timesyncd` vs `chrony`/`ntpd`
  - Review other optional systemd components for minimization

### Theme
- Windows95 theme - [Chicago95 repo](https://github.com/grassmunk/Chicago95/tree/master)
  - Cascading menu - [cascading menu repo](https://github.com/kin-fuyuki/deskdate)

### Hardware
- Disable Intel ME (QM370)

---

## System Information

- **Host:** t490 (Lenovo ThinkPad T490)
- **Window Manager:** SwayFX (Wayland)
- **Terminal:** Kitty
- **Shell:** Zsh
- **Editor:** Neovim
- **Browser:** Brave
