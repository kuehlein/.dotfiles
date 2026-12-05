# Repository Audit — 2026-12-04

Point-in-time adversarial review of the whole config after Stages 0–4 (hygiene,
`theme.nix` single-source, sway→home-manager, multi-user + per-user sops keys,
Chicago95 packaged via Nix). **Stage 5 — the visual Win95 flip — is not done yet.**

**Method:** five parallel reviewers (system/flake, home-manager/multi-user,
theming, secrets/security, docs) each hunting the full issue-list within one
slice, plus web research for theming/security best practice. Every HIGH and the
load-bearing findings were re-verified live (`id`, `ls -l /dev/input`, `getent`,
`nix eval`, `dry-build`) before inclusion. `dry-build` is clean; the crypto model
and both Stage-4 derivations build and are sound.

**How to read:** `[v]` = re-verified live by the compiler. Many theming items are
tagged **S5** — structural prerequisites the Stage-5 "swap values in `theme.nix`"
will *not* fix on its own, so they're the real Stage-5 work.

---

## Executive summary

The config is in good shape: module wiring is 1:1 with no orphans, the
per-contract user mechanism is clean, the crypto/secrets model is sound, and the
work/personal split is non-leaky on the load-bearing axis (identity, ssh keys,
secrets). The issues cluster in four places:

**Fix now (cheap, high value):**
1. **`input` group on `work` → keylogging/privilege-escalation** (H1). The one
   genuine security hole. One-line fix.
2. **Unix-group over-provisioning** generally — `audio`/`video`/`networkmanager`
   on `work` are unnecessary under logind+PipeWire and leak mic/webcam/network
   secrets (M2, M3).
3. **Vanilla `sway` registered as a login session** (H2) — wrong/duplicate greeter
   entry + dead closure. One-line fix.
4. **GUI apps in `systemPackages` leak to the sandboxed `work` user** (M1) —
   violates the repo's own stated rule.

**Structural, address before/within Stage 5:**
5. **The Quickshell panel can't be driven from `theme.nix`** (H3) — the most
   visible surface is a hand-coded QML palette copied verbatim; the "value-swap,
   not a hunt" promise doesn't hold for it. Plus cursor-not-in-sway (M7), kitty
   fonts hard-coded (M6), `browsers.nix` dark/light conflict (M4), Qt/GTK4 gaps
   (M12, M13).

**Hygiene:** stale docs (`MAINTENANCE.md`, `AGENTS.md`, `README.md`), the
`flake.nix` TODO block, dead `docker`/`libvirtd` groups, orphaned `/home/kyle`,
reinstall password/key-backup gaps.

---

## HIGH

### H1 — `work` is in the `input` group: keylogging → privilege escalation `[v]` security
`modules/system/contracts.nix:24` (and `modules/system/users.nix` for kuehlein).
`work`'s `extraGroups` includes `input`. Verified: `/dev/input/event*` is
`crw-rw---- root input` with **no seat ACL** (no `+`), unlike `/dev/snd` and
`/dev/dri` which carry the logind `+`. So the `input` group is the *sole* gate on
raw evdev. A process running as `work` can `open()` `/dev/input/event*` and read
**raw keystrokes from kuehlein's keyboard** — e.g. capture a sudo password and
escalate out of the "isolated, non-admin" sandbox. Directly defeats the tier-2
goal ("own input… isolated from personal"). Under logind+seatd the active-seat
user already gets evdev access without the group, so `input` is both unnecessary
and harmful. *Caveat:* exploiting it needs a `work` process alive while kuehlein
is active (fast-switch / lingering service); under strict one-at-a-time login it's
latent, but it's a cheap, high-value fix.
**Fix:** remove `"input"` from the contract's `extraGroups` (and from `kuehlein`).
Sway/libinput get devices via the seat, not the group.

### H2 — Vanilla `sway` registered as a login session alongside SwayFX `[v]` correctness
`modules/services/display.nix:5` — `sessionPackages = with pkgs; [ sway ];`. The
compositor is SwayFX (`programs.sway.package = pkgs.swayfx`), and `programs.sway`
already registers the swayfx session. This adds a **second "Sway" entry** to the
`ly` greeter that launches the vanilla package, and pulls vanilla sway into the
closure for nothing. It only avoids visibly breaking because `sway` on PATH is
swayfx's binary. Confusing at the login screen + dead weight.
**Fix:** delete the `sessionPackages` line (swayfx is already registered), or use
`[ pkgs.swayfx ]` if an explicit entry is wanted.

### H3 — The Quickshell panel can't be sourced from `theme.nix` `[v]` architecture / drift · **S5**
`home/programs/quickshell/default.nix:3-4` copies the config verbatim
(`home.file.".config/quickshell".source = ./config;`), and `config/Config.qml:14-70`
hand-codes five QML palette dicts (active one = the retroism teal set via
`settings.json currentTheme`). Panel fonts are likewise hard-coded to
`fontMonaco`/`fontCharcoal` (retroism-era) across the QML. `theme.nix` feeds none
of it. The taskbar/start-menu/launcher is the **most visible surface**, yet it's
the one surface the "single source of truth" can't value-swap — ROADMAP's "add a
chicago95 theme entry" still means hand-duplicating token values in QML.
**Fix (Stage 5):** generate the panel's Chicago95 palette + fonts *from* `theme.nix`
— e.g. an `xdg.configFile` / `substituteAll` or an HM-written JSON the QML reads —
rather than editing QML by hand; bundle W95FA into `config/fonts` and repoint the
`FontLoader`s. Biggest structural item for Stage 5.

---

## MED

### M1 — User-facing GUI apps in `systemPackages` leak to `work` · drift
`modules/system/packages.nix` carries inkscape, libreoffice, vlc, proton-pass,
mullvad-browser, tor-browser, nemo, quickshell, mako, swappy, etc. in
`environment.systemPackages`. ROADMAP §2 states these belong in
`home/common.nix` `home.packages`, "not systemPackages, which would leak to all
users." Post-refactor they all leak to the sandboxed `work` contract, undercutting
isolation and per-user curation.
**Fix:** move user-facing GUI apps to `home/common.nix`; keep only genuine system
tooling (git, openssh, curl, cacert, hw utils) in `systemPackages`.

### M2 — `audio` + `video` groups on `work` (and kuehlein): mic/webcam exposure `[v]`
`contracts.nix:24`, `users.nix`. `/dev/snd` and `/dev/dri`/`/dev/video*` carry
logind seat ACLs (verified `+`), so the static group grant is **redundant for the
active session and harmful for an inactive/background one**: a `work` process can
reach mic/webcam regardless of who's at the seat. PipeWire (enabled) explicitly
discourages the `audio` group.
**Fix:** drop `audio`/`video` from the contract (and kuehlein). logind+PipeWire
handle a desktop user with no media groups.

### M3 — Shared `networkmanager` group → cross-user network-secret read
`contracts.nix:24`, `users.nix`. Both users are in `networkmanager`; members can
read/modify **system** NM connection secrets (Wi-Fi PSKs, VPN creds) via
polkit/D-Bus. So `work` can read system network secrets personal added, and across
future contracts. Lower-bounded by one-at-a-time sessions + only network creds.
**Fix:** store a contract's own VPN/Wi-Fi as a *user* (per-user keyring) connection,
or document this as an accepted shared-network caveat in the isolation model.

### M4 — `browsers.nix` forces global dark mode, fighting the light Chicago95 theme · **S5**
`home/programs/browsers.nix:12-14` sets
`dconf…"org/gnome/desktop/interface".color-scheme = "prefer-dark"` with the comment
"independent of GTK theme" — which is **wrong for libadwaita/GTK4**: that key *is*
the dark-mode switch those apps (and the xdg settings portal) read. It contradicts
`gtk.nix` (light Chicago95 + `gtk-application-prefer-dark-theme = false`) and is a
second, non-`theme.nix` source of look-state. Already live; will visibly fight
native GTK4 apps.
**Fix:** scope dark mode to Brave only (it already uses `--force-dark-mode`) and
drop/correct the global dconf key + comment.

### M5 — Per-user age-key backup gap → risk of permanently-undecryptable secrets
The per-user keys (`~/.config/sops/age/keys.txt` for kuehlein and `work`) are **not
derivable from anything** (unlike the host key, which comes from the ssh host key).
`docs/SECRETS.md`'s "Multi-Machine Setup" only covers the host key — so a reinstall
following that doc silently loses the ability to decrypt `personal.yaml`/`work.yaml`.
If `work`'s key was generated but never persisted/backed up, the first write to
`work.yaml` encrypts to a lost recipient.
**Fix:** verify both `keys.txt` exist and are backed up off-machine; add a per-user-key
backup/restore step to `SECRETS.md` (ROADMAP §6 line 152 has it; SECRETS.md doesn't —
the docs disagree).

### M6 — kitty fonts not sourced from `theme.nix` (magic `font_size = 11`) · **S5**
`home/programs/kitty.nix:21` hard-codes `font_size = 11`, contradicting
`theme.nix fonts.mono.size = 10`, and sets **no** `font_family` though
`theme.fonts.mono.family = "Maple Mono NF"` exists. kitty consumes `theme.nix` for
colors+padding but silently ignores it for fonts; `theme.fonts.mono` is otherwise a
dead token.
**Fix:** drive `font_family`/`font_size` from `theme.nix`.

### M7 — Cursor not wired into Sway; relies on fragile env propagation · **S5**
`home/programs/sway.nix` emits font/gaps/borders/shadows from `theme.nix` but no
`seat * xcursor_theme`. The cursor reaches Sway only via `home.pointerCursor`
exporting `XCURSOR_THEME/SIZE`, which must be set before the compositor starts
(fragile across greeter→session). HM has `home.pointerCursor.sway.enable` (writes
`seat * xcursor_theme` directly) — unused here.
**Fix:** set `home.pointerCursor.sway.enable = true`, or emit the `seat` line from
the `theme.nix`-generated block.

### M8 — `chicago95-cursors.nix`: no `Inherits=` fallback, missing `meta.license`
`home/packages/chicago95-cursors.nix`. The installed `index.theme` is
`Name=Chicago 95 Standard` with **no `Inherits=`** → cursor roles Chicago95 lacks
won't fall back to a base theme (missing/`!default` cursor in some apps). The
visible `Name` also mismatches the dir name / `theme.nix cursorTheme` (works, since
dir name drives lookup, but inconsistent). `meta` has only `description` (w95fa.nix
sets license+homepage+platforms; Chicago95 is MIT/GPL).
**Fix:** append `Inherits=Adwaita` to the installed `index.theme`; add `meta.license`
(+ homepage/platforms).

### M9 — Personal Bluetooth MAC hard-coded in the shared `zsh.nix` · neutrality leak
`home/programs/zsh.nix:15-16` — `headphones`/`headphones-off` aliases hard-code a
personal BT MAC (`38:18:4C:19:92:DE`). `zsh.nix` is imported by `common.nix`, whose
header says "Keep this NEUTRAL", so the sandboxed `work` user inherits a personal
device detail.
**Fix:** move device-specific aliases to `personal.nix` (or a token).

### M10 — `docs/MAINTENANCE.md` describes the deleted `~/.local` theme world · doc drift
`docs/MAINTENANCE.md:71-72` lists GTK theme `ClassicPlatinumStreamlined` and icon
theme `RetroismIcons` as "local install in `~/.local/share/…`"; `:14` says "match the
linux-retroism retro aesthetic"; `:33` cites `modules/programs/sway-config` (actual:
`home/programs/sway-config`); "Last Updated May 2026." All pre-Stage-4.
**Fix:** rewrite for Chicago95-via-Nix (pkgs.chicago95 + w95fa/chicago95-cursors), fix
the path, restate the aesthetic target.

### M11 — `AGENTS.md` layout/project section is stale · doc drift
`AGENTS.md:23-26` references nonexistent `home/kuehlein.nix` and
`modules/programs/sway-config`; `:10` "Single user: kuehlein" ignores the whole
multi-user/work-contract design; `:76` cites `home/programs/git.nix` for the git
identity, which now lives in `home/personal.nix` (git.nix deliberately carries none).
Since agents *and* the owner steer by this file, the drift is costly.
**Fix:** update the home layout to `common/personal/work.nix` + `home/packages/`,
point module-import guidance at `home/common.nix`, document the contract users, fix
the git-identity and sway-config paths.

### M12 — Qt theming absent · Wayland completeness · **S5**
No `qt` module / qt5ct config anywhere. Until Stage 5, Qt5/6 apps render default
Fusion/Breeze, breaking the Win95 look. **Note:** web research could *not* confirm
`"windows"` is a valid HM `qt.style.name`; Chicago95's own route is qt5ct + the
`qtstyleplugins` "Windows" style + `Extras/Chicago95_qt.conf` palette — verify the HM
mapping before relying on `qt.style.name = "windows"` in the Stage-5 plan.

### M13 — GTK4/libadwaita `@import` missing · Wayland completeness · **S5**
`gtk.nix` sets `gtk4.extraConfig` but never `@import`s Chicago95's `gtk-4.0/gtk.css`
into `~/.config/gtk-4.0/gtk.css`. Per Chicago95 INSTALL, libadwaita ignores the named
theme and only honors an absolute `@import`. (Note: `pkgs.chicago95` ships **no**
`gtk-4.0` at v3.0.1, so this themes plain GTK4 only, not libadwaita CSD apps — the
known irreducible gap.) Cheap partial win for plain GTK4.

---

## LOW

| ID | Location | Issue | Fix |
|----|----------|-------|-----|
| L1 | `home/programs/git.nix:7-11,24` (via common.nix) | `work` inherits the github `insteadOf` rewrite + `identityFile=~/.ssh/id_ed25519_github` (a key only personal has) → **`work` can't clone even public GitHub repos**. | Move the github `insteadOf`/`identityFile` block to `personal.nix`, or parameterize per user. |
| L2 `[v]` | `flake.nix:1-8` | Stale TODO block duplicating ROADMAP; volume/display/chicago95/"clean up repo" items are done. Triple-reported. | Delete the block; ROADMAP is the tracker. |
| L3 | `modules/system/packages.nix:17` | `pulseaudio` pkg alongside pipewire-pulse → redundant/can shadow pipewire's `pactl`. | Remove, or use `pavucontrol`/rely on pipewire. |
| L4 | `packages.nix:25,46-48` | `cacert` + manual `SSL_CERT_FILE`/`NIX_SSL_CERT_FILE` duplicate NixOS defaults and risk path drift. | Keep only `GIT_SSL_CAINFO` if a tool needs it; drop the rest. |
| L5 `[v]` | `modules/packages/witr.nix:26` | `meta.platform` (singular) is not a real meta key → silently ignored; amd64-only prebuilt nominally "buildable everywhere". | `platforms = [ "x86_64-linux" ];`. |
| L6 | `configuration.nix:4` | `boot.kernelModules = [ "i915" ]` — redundant (udev auto-loads i915) and a boot concern outside `boot.nix`. | Drop, or move to `boot.nix` with a why-note. |
| L7 | `modules/packages/brave.nix` | System-wide managed policy force-installs Lace wallet + Proton Pass into **every** user's Brave, incl. `work` → cross-contaminates the boundary. | Scope the force-installed extensions per-user, or gate `work` out. |
| L8 `[v]` | `/home/kyle` + `contracts.nix`/`users.nix` | Orphaned `/home/kyle` (uid 1001, no passwd entry); UIDs unpinned + `mutableUsers` default → a future contract auto-assigned 1001 inherits it. | `sudo rm -rf /home/kyle`; pin `uid`/`gid` per contract. |
| L9 | `users.nix`/`contracts.nix` | No declarative passwords; LUKS reinstall (ROADMAP §6) creates **locked** accounts and the checklist never says to re-run `passwd`. | Add `passwd` to the reinstall checklist, or use `hashedPasswordFile` (a sops secret). |
| L10 | `modules/system/networking.nix:10` | Comment "as of nixpkgs 2026.4…" — no such version (NixOS is YY.MM). | Reword to a real release or a dated note. |
| L11 | `home/programs/sway-config:120` | swaynag `--font="CaskaydiaCove Nerd Font bold 12"` — hard-coded, not from `theme.nix`, and not installed → falls back. | Drop the flag or source the family from `theme.nix`. |
| L12 **S5** | `home/programs/sway.nix:36-39` + `theme.nix` | SwayFX `shadows`/fx emitted unconditionally; Stage 5 wants them **off** for a flat Win95 look, but there's no on/off token → the flip won't be a clean value-swap. | Add an `effects.enable` boolean to `theme.nix`. |
| L13 | `home/programs/kitty.nix:23` | Comment says wrapper is `present`; actual wrapper (zsh.nix:32) is `presenterm`. | Correct the comment. |
| L14 | `theme.nix:8,60-61` | "Stage 3" re-skin references (the flip is Stage 5); "Based on linux-retroism by diinki" attribution in the file sold as the single source of look. | `s/Stage 3/Stage 5/`; drop/relocate the attribution at the flip. |
| L15 | `README.md:96,141-148` | Structure tree shows nonexistent `home/kuehlein.nix`; no mention of multi-user/contracts; "Sway" (actual SwayFX); docs list omits `MAINTENANCE.md`/`ROADMAP.md`. | Update tree + add contract-user note + "SwayFX" + the two docs. |
| L16 **S5** | `home/programs/kitty.nix:29,37-52` + `theme.nix:36-46` | ANSI palette is the retroism joke set in non-standard slots (color3=purple, color8=cyan…) → mis-renders apps assuming standard ANSI. | Sane Win95 palette at the Stage-5 flip. |

---

## NIT

| ID | Location | Note |
|----|----------|------|
| N1 | `contracts.nix:17` | `gitEmail = "work@change-me.invalid"` placeholder → `.invalid` commit authorship if `work` commits before it's set. (Self-flagged TODO; expected for the seed.) |
| N2 | `modules/system/security.nix:1` | `{ ... }:`-blank-`{` style differs from every other module (`{ ... }: {`); also a whole module for one `env_keep` line. |
| N3 | `modules/programs/sway.nix:6-9` | `fonts.packages` (maple-mono, noto-cjk) placed in the sway module; fonts aren't a sway concern (W95FA lives in `home/packages`). |
| N4 **S5** | `quickshell/config/settings.json` | Upstream placeholders copied verbatim: `systemProfileImageSource=/home/username/…` (broken Start-menu image), osName "Linux Distro", cpu "CPU Name", etc. Template from host facts at Stage 5. |
| N5 **S5** | `quickshell/config/shell.qml:35-36,66,75` | User-visible retroism branding ("Linux Retroism", "~ diinki", `RetroismSettingsWindow`) the user wants gone — address in Stage-5 cleanup within the "minimal vendored edits" rule. |
| N6 **S5** | `quickshell/config/taskbar/SysTray.qml:23,56,169` | Volume/battery emoji 🔊/🔋 — off-aesthetic for Win95, unthemed; hard-coded `shadowColor "black"`. |
| N7 | `docs/SECRETS.md:171` + `secrets.nix:9` | "enable `validateSopsFiles` once you have real secrets" — already enabled; and the comment overstates it (it validates format at eval, not decryptability). Reword to "keep enabled". |
| N8 | `home/packages/w95fa.nix` | Only the `latin-400` subset is extracted (single-weight font, so weight is fine; latin subset could clip non-latin UI glyphs — CJK is covered by noto, so likely moot). Robustness note only. |
| N9 | `theme.nix` `cursorTheme` | Name has spaces ("Chicago95 Standard Cursors"); works via dir-name lookup but spaces in env-propagated values are a cross-tool footgun — be aware if debugging a missing cursor. |
| N10 | `modules/packages/brave.nix:13-18` | `jsonViewerID` is in `ExtensionInstallForcelist` but not `ExtensionSettings` (unlike the other three) — intentional? add a comment. |
| N11 | `flake.nix:66-68` + `contracts.nix:35` | `home-manager.users` is defined in two places (kuehlein hardcoded; contracts via `mkHome`) → "who are the HM users" isn't answerable from one file. Add a one-line pointer comment. |
| N12 | `home/packages/chicago95-cursors.nix:17` | `cp -r` of the cursor dir isn't validated; a `test -e "$dst/cursors/left_ptr"` postInstall guard would catch upstream layout drift. |

---

## Verified sound (no action)

- **Module wiring** is exactly 1:1 — every `modules/**` file maps to a `./modules/…`
  entry in `flake.nix` and vice-versa; no orphans.
- **Per-contract mechanism** (`contracts.nix` data list + `mkUser`/`mkHome`/
  `_module.args.contract`) is lean, readable, and correctly denies `wheel`/`docker`/
  `libvirtd`.
- **Crypto/secrets model**: `.sops.yaml` rules are mutually-exclusive, anchored, and
  fail-closed; `secrets.yaml` is encrypted to exactly the host key; sops/age/X25519 +
  ed25519 (not RSA). Homes are `0700`; the GitHub key deploys `0600 kuehlein` and
  `work` (not in `keys`) can't read it.
- **Stage-4 derivations** build and are correct: `w95fa` output is genuine OTF
  (`OTTO` magic), pinned hash; `chicago95-cursors` lifts the real cursor dir from the
  package's own `src` (no second fetch).
- **`docs/ROADMAP.md`** and **`docs/SECRETS.md`** (top/key-model sections) are
  accurate and current (the other docs drifted; these didn't).

---

## Suggested sequencing

1. **Security hardening (now, ~10 min):** drop `input`/`audio`/`video` from the
   contract + kuehlein (H1, M2); decide `networkmanager` (M3); `rm /home/kyle` +
   pin uids (L8); verify/back up per-user age keys (M5).
2. **Correctness/drift (now):** delete `display.nix` vanilla-sway session (H2); move
   GUI apps to `home.packages` (M1); `witr` `platforms` typo (L5); dead
   docker/libvirtd groups (users.nix); `brave` per-user policy (L7).
3. **Docs refresh (now):** `AGENTS.md` (M11), `MAINTENANCE.md` (M10), `README.md`
   (L15), `flake.nix` TODO block (L2), `SECRETS.md` reinstall section (M5, N7).
4. **Stage 5 prerequisites (fold into the flip):** everything tagged **S5** — the
   Quickshell palette/font plumbing (H3), `browsers.nix` dark/light (M4), cursor-in-
   sway (M7), kitty fonts (M6), Qt (M12), GTK4 `@import` (M13), fx toggle (L12), ANSI
   palette (L16), Quickshell placeholders/branding/tray (N4–N6).
