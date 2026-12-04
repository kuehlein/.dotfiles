# Roadmap: cleanup, security, and the Chicago95 migration

*Status: planning → ready to implement. Last updated 2026-12-03.*

This is the working plan for three intertwined efforts on this config:

1. **Cleanup & consolidation** — remove dead code, unify theming into one source of truth.
2. **Security** — the real gaps (disk encryption, ssh-agent hygiene), plus the post-quantum context.
3. **Chicago95 / Windows-95 look** — migrate the *style* (not the content) of the desktop.

It's staged so that **every stage builds, boots, and is independently revertible** — no half-migrated states.

## Decisions already made (2026-12-03)

- **Window-chrome fidelity → "tiling-native Win95 skin."** Keep pure tiling. Apply the Win95 *look* everywhere it actually lands (Sway borders/titles, the Quickshell panel/Start menu/launcher, GTK/Qt apps, dialogs, login, boot). **No** chasing fake min/max/close buttons. This sidesteps every Wayland hard-limit.
- **Disk encryption → LUKS2 via backup + reinstall.** Full-disk LUKS2 (AES-256-XTS + Argon2id + strong passphrase). See the Security track for the exact procedure for this machine.

---

## 1. Current-state assessment (adversarial)

Evidence-backed findings, most severe first. "Fix stage" points to the plan below.

| # | Finding | Severity | Fix stage |
|---|---------|----------|-----------|
| 1 | **No disk encryption** — root + swap are plaintext on a laptop (theft = full data exposure; secrets can leak to swap) | 🔴 High | Security track |
| 2 | **Theming fragmented across ~6 disagreeing sources**; `theme.nix` is ~90% dead (only `kitty.nix` reads it, and ignores even its font settings) | 🟠 | Stage 1 |
| 3 | **Chicago95 installed by hand in `~/.local` / `~/.icons`** (outside Nix) → non-reproducible; `gtk.nix` actually selects `ClassicPlatinumStreamlined`, not Chicago95 | 🟠 | Stage 2 |
| 4 | **Three competing ssh-agents** — `programs.ssh.startAgent` + `gnome-keyring` `"ssh"` component + a manual `eval $(ssh-agent)` in `zsh.nix` | 🟠 | Stage 0 |
| 5 | **Dead code**: disabled `home/programs/waybar/` + `wofi/`; unused vendored dev-flake in `quickshell/config/` (`flake.nix`/`flake.lock`/`package.nix`); `assets/unused-wallpapers/` (~20 MB) | 🟡 | Stage 0 |
| 6 | **Quickshell `settings.json` upstream placeholders** (`/home/username/...`, `"CPU Name"`, `"Linux Distro"`) surface in the Start menu | 🟡 | Stage 0 |
| 7 | **No volume/brightness/media keybinds** in `sway-config`, despite `brightnessctl` installed + README TODO | 🟡 | Stage 0 |
| 8 | **No Nix GC / store-optimise**; `noto-fonts-cjk` only present transitively (fcitx5 Chinese input configured); `Terminus` referenced in `theme.nix` but never installed | 🟡 | Stage 0 |
| 9 | **Outputs hardcoded** by name/position in `sway-config` (README "fix displays" TODO) — no docking/hotplug handling | 🟢 | Stage 4 |

Already good (keep): modular layout; sops-nix with **age/X25519 derived from the ed25519 host key** (modern, not RSA); ed25519 GitHub key with `identitiesOnly`; firewall on; swayidle + lid-close lock; and — crucially — the Quickshell shell already renders Win95-style 3D-beveled chrome (see below).

---

## 2. Target architecture

### Single source of truth
Rebuild `theme.nix` into a **real, consumed token module** with Win95-named tokens, and wire *every* surface to it (research recommends a hand-rolled module over Stylix here, because Win95's named 3D-bevel palette doesn't map onto Stylix's base16 *semantic* roles):

```
theme.nix (Win95 tokens)  ─┬─→ sway client.* colors + font        (modules/programs/sway-config, templated)
  buttonFace    #c0c0c0    ├─→ quickshell Config.qml palette       (add a "chicago95" theme entry)
  buttonHilight #ffffff    ├─→ kitty / foot colors
  buttonLight   #dfdfdf    ├─→ waybar-or-swaync CSS                (bevels via border-color + box-shadow)
  buttonShadow  #808080    ├─→ gtk theme/icon/cursor + dconf
  buttonDkShadow#000000    ├─→ regreet login CSS
  titleActive   #000080    └─→ swaybg desktop color
  desktopTeal   #008080
```

### Package map (lean; mostly already in nixpkgs)
| Surface | Choice | Notes |
|---------|--------|-------|
| GTK theme + icons | **`pkgs.chicago95`** (in nixpkgs, v3.0.1) | Installs GTK2/3/4 theme + Chicago95 icons + SDDM theme + VGA fonts. **Does NOT** install cursors, sounds, Plymouth, wallpapers, `-tux` icons — pull those from source via `fetchFromGitHub`. |
| GTK under Wayland | `gtk.*` + `dconf.settings."org/gnome/desktop/interface"` + `home.pointerCursor` | Wayland GTK reads gsettings/dconf, **not** `GTK_THEME`. |
| GTK4 / libadwaita | `@import` Chicago95's `gtk-4.0/gtk.css` into `~/.config/gtk-4.0/gtk.css` | libadwaita apps resist theming by design — accept 1–2 imperfect apps; minimize libadwaita apps. |
| Qt apps | built-in **`qt.style.name = "windows"`** (QWindowsStyle) + `qt6ct` palette | The real Win9x bevel look, zero extra packages. No Kvantum needed. |
| UI font | **W95FA** (OFL, scalable TTF — package it) | HiDPI-safe revival of MS Sans Serif. (You run 1920×1080 @ 1× so bitmaps would also work, but W95FA is future-proof.) |
| Terminal font | Chicago95's **Less/More Perfect DOS VGA** | Bundled with the chicago95 pkg's fonts. |
| Cursor | **Chicago95 Standard Cursors** (from source) | XCursor; Sway `seat * xcursor_theme`. |
| Panel / Start menu / launcher | **keep Quickshell** (vendored linux-retroism) | Already draws 3D bevels (`NewBorder.qml`). Add a `"chicago95"` palette entry + swap fonts — this is the hardest-to-fake part and it's already done. |
| Window chrome | Sway `client.focused #000080 #c0c0c0 #ffffff …`, thin border, left title | Decision: tiling-native. No buttons; no gradient (moot — authentic Win95 title bars are **solid** navy). |
| Compositor effects | **SwayFX: disable** shadows/blur/corner_radius/dim | Flat look; nothing in SwayFX helps Win95. |
| Notifications | **swaync** (GTK CSS → beveled Win95 dialog) | Replaces `mako` for the title-bar-dialog look. |
| Login | **greetd + regreet** (GTK; reuses the Chicago95 theme) | Replaces `ly`. Alternative: Chicago95's turnkey SDDM theme (heavier). |
| Boot splash | `boot.plymouth.theme = "Chicago95"` (theme pkg from source) | — |
| Desktop bg | `swaybg -c 008080` (teal) or a Chicago95 pattern | — |

### Settled Wayland constraints (by the tiling-native decision)
- ❌ No window min/max/close buttons (Sway draws none) — fine, we're tiling; "minimize" = scratchpad/taskbar.
- ❌ No title-bar gradient — **non-issue**: authentic Win95 default title bar is solid `#000080` (verified in Chicago95's `xfwm4/themerc`).
- ⚠️ CSD/libadwaita apps keep their own chrome — mitigated, not eliminated.

### Win95 palette reference (verified from Chicago95 `gtk-3.0/gtk.css`)
`buttonFace #c0c0c0` · `buttonHilight #ffffff` · `buttonLight #dfdfdf` · `buttonShadow #808080` · `buttonDkShadow #000000` · `windowText #000000` · `window/base #ffffff` · `grayText #808080` · `activeTitle #000080` · `titleText #ffffff` · `inactiveTitle #808080` · `tooltip #ffffe1` · `desktop #008080`.
**Bevel technique:** raised = `border-color: light dark dark light` + `box-shadow: inset 1px 1px #ffffff, inset -1px -1px #000000`; sunken = inverse. (Quickshell's `NewBorder.qml` already does exactly this.)

---

## 3. Staged migration plan

Each stage ends with a working, bootable system. **Validate without activating** (agents, and you before `switch`):
`nixos-rebuild dry-build --flake /etc/nixos#t490` (fast) → `nixos-rebuild build --flake /etc/nixos#t490` (full). Apply with `sudo nixos-rebuild switch …`. Revert = `git revert` / previous generation in the boot menu.

### Stage 0 — Hygiene & ergonomics (no visual change)
- [ ] Delete dead `home/programs/waybar/` and `home/programs/wofi/`.
- [ ] Delete unused vendored dev-flake: `home/programs/quickshell/config/{flake.nix,flake.lock,package.nix}` (confirm nothing references them — the shell runs via `qs` from `pkgs.quickshell`).
- [ ] Delete `assets/unused-wallpapers/` (~20 MB) and `assets/sun.jpg` if unused.
- [ ] Fill Quickshell `settings.json` placeholders with real values (profile image path, system details) or blank them.
- [ ] **Collapse the three ssh-agents to one**: drop the manual `eval $(ssh-agent)`/`ssh-add` block in `zsh.nix`; drop `"ssh"` from `gnome-keyring.components` (keep `"secrets"`); rely on `programs.ssh.startAgent` (or home-manager's `services.ssh-agent` + `matchBlocks.*.addKeysToAgent = true`).
- [ ] Add Nix hygiene: `nix.gc.automatic` + `nix.gc.options = "--delete-older-than 30d"` + `nix.settings.auto-optimise-store = true`.
- [ ] Declare fonts explicitly: `noto-fonts-cjk-sans` (for fcitx5 Chinese), and either install `Terminus` or drop its reference from `theme.nix`.
- [ ] Add keybinds to `sway-config`: volume (`XF86AudioRaiseVolume`/`Lower`/`Mute` via `wpctl`/`pactl`), brightness (`XF86MonBrightnessUp`/`Down` via `brightnessctl`), media play/pause.

### Stage 1 — Theme-token unification (still retroism-colored)
- [ ] Rebuild `theme.nix` into the real token module (named tokens + fonts + cursor).
- [ ] Route `sway-config` (templated via Nix), `quickshell/Config.qml`, `kitty.nix`, and `gtk.nix` through those tokens. No look change yet — this de-risks the re-skin into a one-file flip.

### Stage 2 — Package Chicago95 reproducibly
- [ ] Add `pkgs.chicago95` for GTK theme + icons; reference via `gtk.theme.package`/`gtk.iconTheme.package`.
- [ ] Package the omitted pieces from source (`fetchFromGitHub grassmunk/Chicago95`): cursors, sounds, wallpapers, Plymouth theme.
- [ ] Package **W95FA** (OFL TTF) as a font derivation; add to `fonts.packages`.
- [ ] Remove the hand-installed `~/.local/share/themes`, `~/.icons/*` once Nix provides them.

### Stage 3 — Flip to Chicago95 (the "becomes Win95" moment)
- [ ] Swap `theme.nix` token *values* → Win95 palette; set UI font to W95FA; desktop → teal `#008080`.
- [ ] Add a `"chicago95"` palette entry to Quickshell `Config.qml`; set it as `currentTheme`; swap Charcoal/Monaco → W95FA/DOS VGA.
- [ ] `gtk.theme.name = "Chicago95"`; `qt.style.name = "windows"` + qt6ct palette; GTK4 `@import`.
- [ ] Sway `client.focused`/`unfocused` → Win95 colors; disable SwayFX effects.

### Stage 4 — Polish
- [ ] `greetd` + `regreet` login themed to match (replaces `ly`).
- [ ] `boot.plymouth` Chicago95 boot splash.
- [ ] `swaync` beveled dialog notifications; themed `swaylock`; terminal palette; optional Win95 startup sound.
- [ ] `kanshi` for display docking/hotplug (fixes the hardcoded-outputs TODO).
- [ ] Optional: swap kitty → `foot` (leaner, Wayland-native).

---

## 4. Security track (parallel; mostly owner-run)

### The post-quantum / RSA context (why there's no emergency)
The Dec 2 2026 joint ONCD/NSA/CISA statement says recent AI-cryptanalysis advances *"do not present an immediate and widespread threat"*; it names **no broken algorithm** (RSA/ECDSA/Ed25519/X25519 are **not** named as broken) and references existing timelines (NIST IR 8547: deprecate after 2030 / disallow after 2035; EO 14412). The actual findings concern **post-quantum candidates** (HAWK) and lattice math, not a classical RSA/ECC break. **This config is already well-positioned:** ed25519 SSH keys, age/X25519 secrets, and current OpenSSH's PQ-hybrid session KEX (`mlkem768x25519`) by default. Nothing urgent here.

- **Optional** (HNDL hedge for long-lived secrets only): migrate sops to the **age PQ-hybrid recipient** (`age1pq…`, X25519+ML-KEM-768). Belt-and-suspenders (safe if either half holds); not turnkey; skip for a personal laptop unless a secret must stay confidential for years.

### Disk encryption — LUKS2 via backup + reinstall (owner-run)
**This machine:** `nvme0n1` 476.9 GB SSD — `p1` ext4 (root + `/nix/store`, 184 GB used), `p2` 7.5 GB swap, `p3` 487 MB ESP. TRIM-capable. All plaintext today.

> ⚠️ **CRITICAL — back up `/etc/ssh/ssh_host_ed25519_key` (and `.pub`).** The sops age key is *derived from it*. Lose it and **every secret in `secrets/secrets.yaml` becomes permanently undecryptable.**

**Recommended sequence:** do Stages 0–4 in the repo first, commit & push, *then* do this reinstall onto the finished flake (the reinstall doubles as deploying the final config).

1. **Back up** (root fs holds everything; `/nix/store` is reproducible — skip it):
   - `/home/kuehlein` (check size: `du -sh /home/kuehlein`), `/etc/nixos` (already in git + pushed), and **`/etc/ssh/ssh_host_ed25519_key{,.pub}`** to external/offline media. Verify the backup before wiping.
2. **Boot the NixOS installer** USB.
3. **Repartition** `nvme0n1` (GPT): ESP ~1 GB (FAT32) + one big partition for LUKS.
4. **LUKS2** (defaults are correct — AES-256-XTS + Argon2id): `cryptsetup luksFormat --type luks2 /dev/nvme0n1p2` → strong diceware passphrase → `cryptsetup open … cryptroot` → `mkfs.ext4 /dev/mapper/cryptroot`.
5. **Encrypted swap**: since you *suspend* (not hibernate), use random-key encrypted swap (`swapDevices = [{ device=…; randomEncryption.enable = true; }]`) — simplest and safe.
6. **Restore** `/home` and the SSH host key; put this flake at `/etc/nixos`.
7. **Config**: add `boot.initrd.luks.devices."cryptroot".device = "/dev/disk/by-uuid/<LUKS-UUID>";` (optionally `allow-discards` for SSD TRIM — minor info-leak tradeoff). Regenerate `hardware-configuration.nix` so `fileSystems` point at `/dev/mapper/cryptroot`.
8. `nixos-install --flake /etc/nixos#t490` → reboot → unlock with passphrase.
9. **Optional** TPM2+PIN auto-unlock (`systemd-cryptenroll --tpm2-device=auto --tpm2-with-pin=yes`, needs `boot.initrd.systemd.enable = true`). TPM-*only* is weaker against theft — only do it *with* a PIN, or skip and keep the passphrase.

---

## 5. Adversarial risk register

| Risk | Likelihood | Mitigation |
|------|-----------|------------|
| libadwaita apps render wrong | High | Minimize libadwaita apps; apply Chicago95 GTK4 sheet; accept a couple imperfect. Upstream-by-design, not fixable. |
| Re-skin sprawls into a huge multi-file diff | Med | Stages 1–2 force it into a single token flip (Stage 3). |
| In-place LUKS conversion corrupts disk | — | Not doing in-place; backup + reinstall (clean on NixOS). |
| **Lose the ssh host key → secrets unrecoverable** | Med | Back it up first (flagged above); verify backup before wipe. |
| TPM-only unlock weak vs theft | Med | PIN required, or skip TPM. |
| Quickshell is vendored upstream; our edits collide with updates | Low | Keep the Chicago95 palette in a clearly-marked local override; minimal diffs. |
| Breaking change from stale `home-manager` input (locked ~2.5 mo behind nixpkgs) | Low | `nix flake update` + `dry-build` before `switch`. |

---

## Sources
- CISA/ONCD/NSA joint statement (Dec 2 2026): https://www.cisa.gov/news-events/news/joint-statement-recent-advances-cryptographic-and-cybersecurity-capabilities
- NIST IR 8547 (final): https://www.encryptionconsulting.com/nist-ir-8547-final-pqc-transition/
- OpenSSH post-quantum: https://www.openssh.com/pq.html
- Chicago95: https://github.com/grassmunk/Chicago95 · nixpkgs pkg: https://github.com/NixOS/nixpkgs/blob/master/pkgs/by-name/ch/chicago95/package.nix
- SwayFX: https://github.com/wlrfx/swayfx · ReGreet: https://github.com/rharish101/ReGreet
- age (PQ recipient): https://github.com/FiloSottile/age · LUKS: https://wiki.archlinux.org/title/Dm-crypt/Device_Encryption
- Prior art (Win95 on NixOS): https://git.alovely.space/peritia/NixOS-95
