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

---

# Follow-up Audit — 2026-12-07

Adversarial review of the work done **since the 2026-12-04 audit** — the Stage-5 Win95
visual flip, the Quickshell taskbar + Start-menu rebuild, the `sway-session.nix` save/restore
feature, the nvim relaunch, and the browser/theme changes (git range `351a588..HEAD`: 32
commits, 32 files, +1730/−883).

**Method:** five parallel reviewers, one per slice (session-restore, taskbar QML,
Start-menu/popups, theming Nix, wiring/browsers/docs), each hunting the owner's quality
checklist — bugs, undefined behavior, bloat, dead code, unfinished artifacts, WET/duplication,
weak modularity, brittleness, anti-patterns, missing features, magic numbers, scannability,
`theme.nix` single-source drift. Each slice then got an **adversarial verifier** that tried to
refute the reviewer's findings and swept the same files independently. Load-bearing findings
were re-verified live (`nixos-rebuild dry-build`, building the `writeShellScriptBin` scripts +
`bash -n`, `nix eval`, `grep`); the six MEDs were additionally spot-checked by hand.
`[v]` = live-verified.

## Executive summary

No HIGH findings: **no security holes, no work↔personal isolation leaks, no data-loss bugs.**
The session-restore engine and the QML are structurally sound. **6 MED, 25 LOW, 25 NIT.** The
adversarial pass refuted or downgraded 4 session-restore sub-claims (see *Refuted / adjusted*).

**Fix first (real bugs, small):**
1. `AppLauncher.qml` search box renders at screen-top — half-applied taskbar-to-bottom flip (M1). Most user-visible.
2. Brave retry loop double-moves a window when two saved windows share a title (M2).
3. Save races its own fixed `windows.tmp` at logout (M3).

**Cleanup (no-dead-code / DRY / scannable):** dead `TaskbarButton.qml` (M5), the `Bevel`
duplication (M4), and a cluster of vestigial artifacts + magic numbers (LOW/NIT).

**Doc drift (largest cluster, lowest stakes):** `CHICAGO95-UX.md` (M6), `ROADMAP.md`,
`AGENTS.md`, `FORK.md` describe pre-flip reality or shipped work as TODO.

---

## MED

### M1 — Brave title-match retry resets usedWin each round, double-moving one window and orphaning another `[v]` · bug
`home/programs/sway-session.nix:282` · slice: session-restore

The retry loop does `usedWin=()` at the top of EVERY round (line 282) while removing satisfied entries from `remaining`. A live Brave window matched+moved in round N is still a candidate in round N+1 (usedWin was wiped), so a later still-unplaced saved entry sharing its title re-grabs and MOVES it again. Trigger: two saved windows with the same active-tab title (two 'New Tab' windows, or two on the same page) on different workspaces where one title loads a round later. Net: the window placed in round 0 is yanked to the other workspace in round 1, and the second live window is never placed (orphaned on its first-come workspace). Order-dependent (needs the already-placed window to sort first in get_tree), so latent, but reachable. The resetting serves no purpose — once placed, a window never needs reconsidering.

**Fix:** Declare `usedWin` once BEFORE the retry loop and do not reset it per round (equivalently track consumed con_ids globally). Then a window consumed for one saved entry can't be re-grabbed for another.

### M2 — Fixed $out.tmp path: Start-menu save races the 30s backstop timer at logout and can truncate the snapshot `[v]` · bug
`home/programs/sway-session.nix:56` · slice: session-restore

`tmp="$out.tmp"` is a fixed path and the writer is non-atomic (`: > "$tmp"` then per-window `>> "$tmp"` then `mv`). Two uncoordinated invokers hit it: the Start menu runs the BINARY directly (StartMenu.qml:355/371/379: execDetached(['sh','-c','sway-session-save; <exit|reboot|poweroff>'])), while the 30s timer runs the systemd unit (ExecStart ${save}/bin/sway-session-save). systemd serializes the unit against itself but NOT against the menu's direct invocation, so at logout/reboot — the most important save — they can overlap. An interleave where one instance's `: > $tmp` truncates the other's partial writes, or one `mv`s while the other is mid-append, yields a snapshot missing windows; the skip-on-zero guard only catches a fully-empty file. Next boot then fails to relaunch an app. mktemp (already used 150 lines down at 207) was the safe pattern in hand.

**Fix:** Use `tmp=$(mktemp "$(dirname "$out")/windows.XXXXXX")` (same dir as $out so the final `mv` is an atomic same-fs rename), or flock the state dir for the critical section.

### M3 — TaskbarButton.qml is dead after the taskbar rewrite `[v]` · dead-code
`home/programs/quickshell/config/taskbar/TaskbarButton.qml:0` · slice: taskbar-qml

The batch-2 rewrite (9fc6385) deleted all three TaskbarButton instances from Bar.qml (base 351a588 had them at lines 140/156/173: startmenu/theme/appLauncher buttons) and replaced them with the bespoke StartButton. TaskbarButton.qml (55 lines) is now instantiated nowhere; its only surviving reference is the qmldir registration at taskbar/qmldir:7. Vestigial component against the repo's lean/no-dead-code rule, and an unfinished-rewrite artifact (uses removed, file kept).

**Fix:** Delete taskbar/TaskbarButton.qml and its qmldir line 7 (`TaskbarButton 1.0 TaskbarButton.qml`).

### M4 — StartMenu re-implements Bevel.qml inline as `Raised` instead of reusing it `[v]` · wet-duplication
`home/programs/quickshell/config/popups/StartMenu.qml:56` · slice: taskbar-qml

Bevel.qml (new this range) draws a Win95 bevel as four edge Rectangles with a `sunken` prop, reused by StartButton/Scratchpad/Workspaces as `Bevel {}`. StartMenu.qml:56-83 declares an inline `component Raised` that is the same four edge Rectangles with the same sunken->highlight/shadow logic, only renamed (topLeft/bottomRight->tl/br, bevelWidth->bw), used twice (MenuColumn:180, mainFrame:213). Two copies of one widget drift independently; any bevel change (width, theme role) must be made in both or the Start-menu chrome desyncs from the bar.

**Fix:** In StartMenu.qml add `import "../taskbar" as Taskbar` and replace the inline `Raised` component and its two uses with `Taskbar.Bevel {}` (identical `sunken` API; Bevel's own `import ".."` still resolves).

### M5 — AppLauncher search box renders at top of screen after taskbar-to-bottom flip · unfinished-artifact
`home/programs/quickshell/config/popups/AppLauncher.qml:46` · slice: startmenu-popups

CONFIRMED. This range flipped AppLauncher's anchor.rect.y to -implicitHeight (line 29) so the popup opens UPWARD, and implicitHeight = screenHeight-35-4 (line 31), so the popup spans abs y approx 4 down to the taskbar top. But the inner `frame` Rectangle (42-50) has only anchors.horizontalCenter and NO vertical anchor (anchors.fill is commented at line 45), so it sits at popup-y=0 = the very TOP of the screen. StartMenu's mainFrame was correctly updated to `anchors.bottom: parent.bottom` (StartMenu.qml:205) to sit just above the bottom bar; AppLauncher was not, so the flip was only half-applied. Pressing $mod+d / Start > Run... pops the 350px search frame up at top-center, far from the bottom bar where it was invoked.

**Fix:** Pin the frame to the bottom like StartMenu: add `anchors.bottom: parent.bottom` to `frame` (drop the implicit top placement) so the search box sits just above the taskbar.

### M6 — Gap-analysis doc describes already-shipped taskbar/Start-menu work as still-to-build `[v]` · unfinished-artifact
`docs/CHICAGO95-UX.md:40` · slice: wiring-browsers-docs

CHICAGO95-UX.md (added in-range at bbb52c7, 2026-12-05 14:26) is a git ancestor of the three batches it was written to plan (d69ad15 14:39, 9fc6385 18:24, 1f95540 18:45), which closed the gaps it lists as open; the doc was never updated. At HEAD its scorecard is wrong for row #1 (says 'retroism bar at top, 35px' — Bar.qml:26 has `bottom: true`), row #4 (clock 'not placed on bar' — Bar.qml:148-177 places ClockWidget in a sunken frame), row #6 (Start button 'opens info panel' — StartButton opens startMenu via Bar.qml:78-85), and row #7 (Start menu = retroism 'Your Computer' info panel, gap 'build cascading menu' — StartMenu.qml now IS the cascade: its header reads 'Replaces the upstream Your Computer info panel with a real cascading Start menu'). '§A The three real decisions' (lines 99-112) then recommends *building* A1 (the cascade) in future/imperative tense, and the mergeability notes (156-161, 179) still frame 'fork it in-repo' as an undecided future step — though FORK.md/AGENTS.md already declare the fork done. A reader at HEAD (incl. the owner, who steers by docs) cannot tell done from TODO and could rebuild the cascade that already exists. Some gaps genuinely remain (clock is 24h not the doc's 12h; panel is 35px not 32px; the per-window tasklist #3 is still workspace-tabs, not one-button-per-window).

**Fix:** Add a 'Status: largely implemented / superseded' banner, or rewrite the scorecard 'current state' + decisions A/B to mark shipped items done (bottom panel, clock placement, Start button, cascade Start menu, fork) and keep only the real remaining gaps (per-window tasklist #3, 12h clock, 32px height, window buttons). Light edit; planning doc, not load-bearing config.

---

## LOW

### L1 — No trap guarantees hold-rule teardown; an early exit strands every configured app on ws 99 `[v]` · brittle
`home/programs/sway-session.nix:182` · slice: session-restore

The flash-hide installs global `for_window [app_id=...] move container to workspace number 99` rules (182-184) and removes them ONLY via `swaymsg reload` at line 350. There is no `trap ... EXIT`. If the script exits before 350 (killed, or a future unguarded `set -u` expansion), the hold rules persist for the rest of the sway session and EVERY configured app (kitty, brave, nemo, ...) opens invisibly on ws 99 until a manual reload. Probability is low today — `set -uo pipefail` has no `-e`, and all array/var expansions are guarded (bash 5.3 tolerates `"${empty[@]}"` under set -u) — but the blast radius is a silently broken session on the newest code.

**Fix:** Run the teardown (stray-sweep onto ws1 + reload) from a `trap '...' EXIT` so it fires on every exit path.

### L2 — restore.log never trimmed (save.log is) and both debug logs persist browser tab titles in plaintext, unbounded `[v]` · unfinished-artifact
`home/programs/sway-session.nix:269` · slice: session-restore

save.log is trimmed to 200 lines (122) but restore.log (269/293/303-304) has no trim, so it grows without bound (appended every login that has Brave windows). Both logs are pure diagnostics (repo-wide grep finds writers only in this file, zero readers) left over from the Brave-shuffle hunt. Added privacy dimension the reviewer missed: both logs — and the required `windows` snapshot — store active-tab TITLES verbatim (save.log `brave=%s`; restore.log the full want/live title lists), i.e. potentially sensitive page titles accumulate in plaintext under ~/.local/state. Homes are 0700 so it's not a cross-user leak, but for a config whose stated value is lean/ergonomic the logs are avoidable cruft now the shuffle is fixed.

**Fix:** Drop both logs now the bug is fixed (preferred), or gate them behind a debug env var; at minimum trim restore.log like save.log.

### L3 — Subscribe read re-introduces the IFS-tab empty-field collapse the parse loop was hand-split to avoid `[v]` · brittle
`home/programs/sway-session.nix:246` · slice: session-restore

`IFS=$'\t' read -r -t 8 -u "$sub" app pid cid` is exactly the pattern the saved-file parse loop warns against (comment 146-150): tab is an IFS-whitespace char, so an event whose first field (app_id) is empty collapses — `\t<pid>\t<cid>` parses as app=<pid>, pid=<cid>, cid='' -> `[ -n "${cid:-}" ] || continue` drops the event. A window that maps with a momentarily-empty app_id/class (e.g. an XWayland client before its class lands) would have its 'new' event dropped and never get moved. Correction to the reviewer's consequence: the dropped window is NOT swept to ws1 — the hold rule `[app_id=...]` also wouldn't have matched an empty app_id, so it stays stranded on the focused workspace (the stray-sweep only rescues ws99). Rare (kitty/brave set app_id synchronously) but it's inconsistent hardening, having fixed this exact class 100 lines up.

**Fix:** Hand-split on tab as the parse loop does (`app=${line%%$'\t'*}; ...`) instead of `IFS=$'\t' read` with a possibly-empty leading field.

### L4 — Generic-launch line duplicated byte-for-byte across both case branches `[v]` · wet-duplication
`home/programs/sway-session.nix:234` · slice: session-restore

`setsid sh -c "gtk-launch \"$app\" >/dev/null 2>&1 || exec \"$app\"" >/dev/null 2>&1 &` appears identically in the self-restore branch (215) and the generic branch (234).

**Fix:** Hoist to a `launch_app() { setsid sh -c '...'; }` helper and call from both branches.

### L5 — Clock (new) and tray frames hand-roll an ad-hoc sunken frame instead of reusing Bevel `[v]` · modularity
`home/programs/quickshell/config/taskbar/Bar.qml:156` · slice: taskbar-qml

The clock well (clockArea, Bar.qml:156-172, NEW this range in d69ad15) and the system-tray well (test/background, 196-215, predates) each hand-roll a 'sunken' frame as a shadow-filled Rectangle plus a z:-5 Rectangle with border.width:1 and negative margins — instead of `Bevel { sunken: true }`, the component created in this same range and used by StartButton/Scratchpad/Workspaces. The new clock frame is a missed reuse of that fresh abstraction, replicating the old tray frame's opaque structure; it is a third bevel mechanism alongside Bevel and NewBorder. The z:-5 Rectangle also sets border.width:1 with no border.color, so it defaults to black rather than a Config.colors token (theme drift). Opaque, inconsistent, and does not render a 2-tone bevel at all (shadow fill only, no highlight edge).

**Fix:** Replace both hand-rolled frames with `Bevel { sunken: true }` (invert as needed for an inset well), or if a distinct inset look is wanted, factor it into one named component driven by Config.colors tokens; drop the default-black border.

### L6 — Dead `enum SystemPopups` in Bar.qml, a stale near-twin of Config.SystemPopup `[v]` · dead-code
`home/programs/quickshell/config/taskbar/Bar.qml:260` · slice: taskbar-qml · pre-existing

Bar.qml:260 declares `enum SystemPopups { Startmenu, None }`, but all popup state is driven by `Config.SystemPopup` (singular, Config.qml:76, members Startmenu/AppLauncher/None). grep finds only the declaration -- it is dead. The range edited it (8d4fbc8 removed `ThemePicker` from it) as though live, and it now differs from the real enum by both a trailing letter and a missing `AppLauncher` member, so a reader cannot tell which is authoritative.

**Fix:** Delete the `enum SystemPopups` block (Bar.qml:260-263).

### L7 — `preppedIcons` in AppSearch.qml is computed but never read `[v]` · dead-code
`home/programs/quickshell/config/utils/AppSearch.qml:13` · slice: taskbar-qml · pre-existing

AppSearch.qml:13 builds `preppedIcons` (one Fuzzy.prepare per application icon), but grep finds only the definition -- nothing consumes it (only `preppedNames` is used, by fuzzyQuery:19). Dead property; as a singleton binding it is evaluated at least once at creation and re-evaluated whenever the DesktopEntries app list changes, doing throwaway Fuzzy.prepare work for no consumer.

**Fix:** Remove the `preppedIcons` property.

### L8 — Clock hard-codes 12-hour format; `militaryTimeClockFormat` setting is dead `[v]` · dead-code
`home/programs/quickshell/config/Time.qml:10` · slice: taskbar-qml · pre-existing

Time.qml:10 formats the clock as `h:mm AP` (12-hour) unconditionally. The user-facing setting `militaryTimeClockFormat` (settings.json:13 = true, Config.qml:103) has no consumer anywhere, so flipping it does nothing -- a dead toggle that silently misleads. The base (351a588) Time.qml also ignored it (hard-coded ` MMM d yyyy | hh:mm`), so the setting was never wired; the in-range change to `h:mm AP` kept it dead.

**Fix:** Either honor it (`Config.settings.militaryTimeClockFormat ? "HH:mm" : "h:mm AP"`) or delete the setting from settings.json:13 and Config.qml:103.

### L9 — Workspace tab caps window icons at a magic `5` with silent truncation `[v]` · magic-number
`home/programs/quickshell/config/taskbar/Workspaces.qml:57` · slice: taskbar-qml

Workspaces.qml:57 `model: tab.wins.slice(0, 5)` limits each tab to 5 app icons via an unnamed literal with no overflow indicator. A workspace holding 6+ windows silently drops the extras, so the tab under-represents its contents with no '+N'/ellipsis cue. The `5` is unexplained.

**Fix:** Name the cap (e.g. `readonly property int maxTabIcons: 5`) and, when truncated, show a small '+N'/ellipsis so the tab does not misreport its window count.

### L10 — Coupled, undocumented taskbar geometry magic numbers `[v]` · magic-number
`home/programs/quickshell/config/taskbar/Bar.qml:30` · slice: taskbar-qml

Bar vertical sizing is a web of bare literals kept in sync by hand: taskbar `implicitHeight: 35` (Bar.qml:30) and `height: parent.height - 8` (=27, clock:154 and tray:194) both PREDATE the range; the NEW rebuild then hard-codes `implicitHeight: 27` on StartButton/Scratchpad/Workspaces, which must manually equal 35-8, plus assorted new paddings (left 4/8, right 12/6, tab +14, button +12, clock well +20, tray well +18, AppLauncher popupWidth 500, StartButton fontSize +1). Changing bar height means editing several files and re-deriving 35-8=27; none is named or in theme.nix -- the repo's own scannability/single-source concern.

**Fix:** Hoist bar height and the common control height/margins to named properties (ideally flowing from theme.nix, as the colors already do) and derive the -8 inset from them.

### L11 — Leaf widgets reference `taskbar` and font ids via QML ancestor scope, no import `[v]` · scannability
`home/programs/quickshell/config/taskbar/Workspaces.qml:20` · slice: taskbar-qml · pre-existing

Workspaces.qml:20 reads `taskbar.screen.name` (taskbar = the PanelWindow id in Bar.qml); StartButton/Scratchpad/Workspaces/ClockWidget read `fontMonaco.name`/`iconFont.name`, defined as FontLoader ids in shell.qml. These resolve only through QML's enclosing-component id scope, so no file is self-contained -- you cannot tell from the file where `taskbar`/`fontMonaco` originate (a scannability cost), and reparenting / isolated reuse would throw a runtime ReferenceError. This is the standard QML idiom and works as-wired (the components are never used outside the bar), so it is a coupling/scannability concern, not a live bug; the Workspaces `taskbar.screen.name` use is new while the font-id pattern is upstream. (Fonts-from-theme.nix is tracked as AUDIT H3; this is the separate structural axis.)

**Fix:** Pass `taskbar`/screen in as a required property on the leaf components, and expose fonts via an imported singleton (a Fonts/Theme singleton) rather than leaning on ancestor ids.

### L12 — Four upstream themes orphaned after theme picker deleted `[v]` · dead-code
`home/programs/quickshell/config/Config.qml:30` · slice: startmenu-popups

CONFIRMED. ThemeMenu.qml was deleted this range (git: absent at HEAD) and settings.currentTheme is fixed to "chicago95". The yorha/cherry/indigo/gleep theme dicts (Config.qml:30-73, ~44 lines) now have no UI to select them and are off-aesthetic for a Win95 config. Only chicago95 (active) and default (the code fallback at line 13) are live. Vestigial bloat in the file the repo calls its single source of truth.

**Fix:** Delete the yorha/cherry/indigo/gleep entries; keep only chicago95 and default. Any future multi-theme support should be generated from theme.nix, not hand-kept retroism leftovers.

### L13 — Comment references the theme picker that was deleted this range `[v]` · scannability
`home/programs/quickshell/config/Config.qml:11` · slice: startmenu-popups

CONFIRMED. Config.qml:11-12 reads "Simply add to this list in order to create your own color schemes, they will automatically show up in the theme picker." The theme picker (ThemeMenu.qml) was removed this range, so the comment now misdescribes the code -- adding a theme does nothing visible. The owner explicitly flags comments that lie about the code.

**Fix:** Delete or rewrite the comment to say the active theme is generated from theme.nix (chicago95) and there is no runtime picker.

### L14 — Start-menu banner gradient end + text color hard-coded, bypassing theme.nix `[v]` · theme-drift
`home/programs/quickshell/config/popups/StartMenu.qml:221` · slice: startmenu-popups

CONFIRMED. The banner gradient start is Config.colors.accent (navy, from theme.nix primary=#000080) but the gradient end is the literal `#1084d0` (line 221) and the banner text is the literal "white" (lines 238, 245). None flow from theme.nix. New this range (the "Nix OS" banner is a fork addition). theme.nix is explicitly THE source of the desktop look; this is a fresh single-source violation. Note the two "white" literals have an exact token available (Config.colors.highlight = #ffffff); only the gradient end lacks one.

**Fix:** Replace "white" with Config.colors.highlight; for the gradient end either add a token (e.g. colors.titleGradientEnd) to theme.nix piped through default.nix, or leave a one-line comment that #1084d0 is a deliberate QML-local Win95 titlebar-gradient constant.

### L15 — Orphaned vendored fonts Monaco.ttf and Charcoal.ttf left after W95FA swap `[v]` · dead-code
`home/programs/quickshell/config/fonts/Monaco.ttf:0` · slice: startmenu-popups

CONFIRMED. shell.qml's fontMonaco/fontCharcoal FontLoaders were repointed to W95FA.otf this range, but config/fonts/Monaco.ttf and config/fonts/Charcoal.ttf are still tracked and unreferenced. default.nix copies the whole config/ dir (home.file source = ./config, recursive), so both dead TTFs get installed into ~/.config/quickshell/fonts/ on every rebuild.

**Fix:** git rm home/programs/quickshell/config/fonts/Monaco.ttf and Charcoal.ttf.

### L16 — Programs apps submenu has no scroll; long categories clip off-screen · missing-feature
`home/programs/quickshell/config/popups/StartMenu.qml:320` · slice: startmenu-popups

CONFIRMED (conditional). appCol's MenuColumn height = colLayout.implicitHeight+6 (inherited from MenuColumn, line 176) with no cap and no scroll. It is y-clamped by clampY (49-51) into the 470px popup (menuArea.height = implicitHeight 470). At 24px per MenuItem, ~19 apps fit; a freedesktop category with more (Accessories/System/Other on a dev box) produces a column taller than 470 -> clampY pins y to 0 and the tail extends past the popup bottom (taskbar edge) where the PopupWindow clips it, with no way to reach the hidden apps. Downgraded to LOW vs a hard block: the $mod+d app launcher still lists and scrolls all apps as a workaround.

**Fix:** Wrap appCol's Repeater in a ListView/Flickable with a Win95 scrollbar, or cap column height and scroll, instead of an unbounded ColumnLayout.

### L17 — App launcher first-open shows only apps matching 'A' · bug
`home/programs/quickshell/config/popups/AppLauncher.qml:230` · slice: startmenu-popups · pre-existing

CONFIRMED by code (pre-existing). openAppLauncher() seeds currentApps = fuzzyQuery("A") then sets searchInput.text = "". On the FIRST open text is already "" (initial value, line 82), so assigning "" fires no onTextChanged, leaving the list as the 'A' fuzzy result rather than all apps -- so apps whose name contains no 'a' (mpv, btop) are absent until the user types then clears. AppSearch.fuzzyQuery passes {all:true}, which returns all targets only when the search is falsey; "A" is truthy, so it genuinely filters. On later opens (after the user typed something) the clear DOES fire and shows everything, making first-open inconsistent.

**Fix:** Seed with fuzzyQuery("") (returns all targets via all:true) instead of "A", or set currentApps explicitly in openAppLauncher after clearing the text.

### L18 — closeAppLauncher writes Config.currentPopup, a property the Config singleton does not declare `[v]` · bug
`home/programs/quickshell/config/popups/AppLauncher.qml:237` · slice: startmenu-popups · pre-existing

NEW (reviewer missed; pre-existing upstream). AppLauncher.qml:237 does `Config.currentPopup = Config.SystemPopup.None`, but the Config singleton declares no `currentPopup` (verified now and at 351a588). The authoritative popup state is Bar.qml's `root.currentPopup` (an Item property), which Bar.closeAllPopups already resets at line 122. So the line is dead/redundant AND targets a non-existent singleton property. It is benign only because QV4 currently tolerates the write; if that ever throws (a Qt/Quickshell tightening), the exception would propagate out of closeAppLauncher -> out of closeAllPopups, skipping the real `root.currentPopup = None` reset (Bar.qml:122/140) and stranding the popup state (overlay stuck visible, launcher un-reopenable). Brittle.

**Fix:** Delete the line -- the real state reset lives in Bar.closeAllPopups (root.currentPopup = Config.SystemPopup.None).

### L19 — Dead theme token `colors.cursor` (orphaned in-range, duplicates `primary`) `[v]` · dead-code
`theme.nix:27` · slice: theming-nix

`cursor = "000080"` is referenced nowhere outside theme.nix. git diff 351a588..HEAD shows kitty's caret was repointed from `theme.colors.cursor` to `theme.colors.white` inside this range, orphaning the token; sway.nix (cursor *name* from theme.theme.cursorTheme), the quickshell bridge, and gtk all consume other roles. It also exactly duplicates `primary` (both 000080). In the file billed as THE SINGLE SOURCE OF TRUTH, a dead token misleads: editing `cursor` to recolor the caret does nothing.

**Fix:** Delete the `cursor` token, or re-point kitty's caret to `theme.colors.cursor` (kitty.nix:34) if a distinct caret color is actually wanted.

### L20 — Vendored Monaco.ttf + Charcoal.ttf are dead files after the W95FA repoint (duplicate of L15 — flagged independently by two slices) `[v]` · dead-code
`home/programs/quickshell/config/fonts/Monaco.ttf:0` · slice: theming-nix

shell.qml's FontLoader ids `fontMonaco`/`fontCharcoal` are KEPT (call sites still use `fontMonaco.name`/`fontCharcoal.name`) but both now `source: "fonts/W95FA.otf"` (shell.qml:28,32). No FontLoader `source:` references the .ttf FILES anymore, so Monaco.ttf (65704 B) and Charcoal.ttf (82634 B) are dead payload. default.nix:24-27 links the config tree with recursive=true, so both get symlinked into ~/.config/quickshell/fonts/ for every user (~148 KB).

**Fix:** Delete home/programs/quickshell/config/fonts/{Monaco.ttf,Charcoal.ttf} (keep MaterialSymbolsSharp…ttf, still used by the icon FontLoader).

### L21 — theme.nix→Quickshell bridge carries colors but not font sizes; panel sizes stay hardcoded `[v]` · theme-drift
`home/programs/quickshell/default.nix:9` · slice: theming-nix

default.nix's chicago95Theme emits 8 color roles + defaultWallpaperPath only — no size. AUDIT H3 is resolved for the palette and (incidentally) the W95FA family, but font SIZES don't flow: settings.json bar.fontSize=12 (+ Config.qml:119 fontSize=12 fallback) and many `font.pixelSize:` literals (12/14/16/18/20/22/24/28/32) across taskbar+popups are fixed, while theme.nix fonts.ui.size=10. Changing theme.nix ui.size reskins sway/gtk/kitty but leaves the most visible surface (taskbar) at 12 — the 'value-swap, not a hunt' promise is only partial. (Honest caveat: panel sizes are layout-coupled to the 3D bevels, so full bridging is a judgment call, not an obvious bug.)

**Fix:** Either emit `fonts.ui.size` into chicago95-theme.json and read it as the QML base size, or add one line to theme.nix stating panel pixel sizes are intentionally QML-owned.

### L22 — Shipped 377-line session-restore feature still tracked as '[ ] Small pending' / 'optional helper' `[v]` · unfinished-artifact
`docs/ROADMAP.md:132` · slice: wiring-browsers-docs

ROADMAP is the canonical tracker (AGENTS.md), but it never records that session-restore shipped. Line 132 shows '[ ] Small pending: Brave continue-where-you-left-off (session stopgap)' unchecked, and line 26 calls it 'an optional sway app-relaunch helper' — yet home/programs/sway-session.nix is a 377-line module (save/restore windows->workspaces, kitty cwd, nvim relaunch, systemd timer), imported once in home/common.nix:13, landed across ~15 in-range session commits (a6791c5..62d354d), and the Brave half is this slice's brave.nix:20 RestoreOnStartup=1 plus the StartMenu Log Out/Reboot/Shut Down hooks that call sway-session-save. The feature is substantial and done (only the hibernate exact-restore endgame remains), not optional/pending. A reader planning work would re-scope or re-build it.

**Fix:** Check the Brave/session box, add a tracked Stage/line for sway-session.nix (done; full exact-restore -> LUKS hibernate capstone), and reword line 26's 'optional ... helper' to 'shipped (app-level restore)'.

### L23 — Backlog claims the Start menu still shows 'CPU Name'/'/home/username' placeholders; the rewrite made them dead config `[v]` · unfinished-artifact
`docs/ROADMAP.md:169` · slice: wiring-browsers-docs

Backlog lines 169-170 (and the row-#6 status at line 39) describe 'real sysinfo + a profile image in place of the upstream CPU Name / /home/username/... placeholders', framing the placeholders as currently visible. But the StartMenu.qml rewrite (1f95540, in-range) dropped the retroism 'Your Computer' info panel entirely and the settings window (shell.qml:47-97) renders only 'Linux Retroism <version>' + the '~ diinki' blurb — not cpu/osName/systemProfileImageSource. Those keys still sit in settings.json:15-22 and Config.qml:104-116 but nothing reads them, so they are now dead/vestigial config, not a visible broken image. The backlog item's premise (placeholders shown) no longer matches the code. (The dead settings.json/Config.qml keys belong to the quickshell slice; this is the ROADMAP-claim half.)

**Fix:** Reword the backlog item: sysinfo + profile-image is a NEW feature wish (the panel was removed, not showing placeholders), and the orphaned settings.json/Config.qml keys (systemDetails.*, systemProfileImageSource) can be pruned by the quickshell slice.

### L24 — ROADMAP 'Stage 5 done' section was frozen before the taskbar rebuild + cascade shipped, so omits them `[v]` · other
`docs/ROADMAP.md:139` · slice: wiring-browsers-docs

The ROADMAP Stage 5 bullet (lines 139-161) enumerates Stage-5 deliverables as the palette/font value-swap + plumbing (theme.nix palette, Quickshell chicago95-theme.json bridge, GTK/cursor, kitty, sway borders, dark apps) — but its last edit (5e627ec, 2026-12-05 13:09, the only in-range ROADMAP touch after a354b23) predates all four taskbar batches (6465e99 14:xx, d69ad15, 9fc6385, 1f95540 18:45). So the most visible Stage-5 UX work — bottom panel, 24h clock, content-labelled workspace tabs, scratchpad indicator, Start button, cascading Start menu — shipped afterward and is recorded nowhere in the tracker; line 3 just says 'Stages 0-5 done' and the doc never links CHICAGO95-UX.md (which plans that work and is itself stale, finding above). ROADMAP line 99 also still calls Quickshell 'vendored linux-retroism', contradicting the now-declared fork. A reader can't tell from the tracker that the taskbar/cascade shipped.

**Fix:** Add a Stage-5 sub-list (or a 'batch 1-3' note) for the taskbar rebuild + cascade Start menu with their commits; link CHICAGO95-UX.md; update line 99's 'vendored' -> 'forked (see FORK.md)'.

### L25 — AGENTS.md says theming is 'mid-flip'/'mid-migration' though the flip is complete in-tree `[v]` · other
`AGENTS.md:76` · slice: wiring-browsers-docs · pre-existing

Line 76 ('theming is mid-migration toward a single-source-of-truth token model') and line 35 ('values still mid-flip to the Win95 palette') tell agents/owner the theme.nix values are partway and the token model is in progress. But theme.nix:10 states 'The Chicago95 re-skin is a value swap *in this file*' and its colors are the full Win95 16-colour VGA palette; ROADMAP:3 says 'Stages 0-5 done (the Chicago95 flip is live, pending the owner's switch)'. The values are fully flipped (only `switch` is pending), so 'mid-flip/mid-migration' misleads an agent into thinking the palette is still being edited. Lines 35/76 were not modified in-range, but the in-range Stage-5 completion is what makes them stale.

**Fix:** Reword to 'Chicago95 flip is complete in-tree, pending the owner's `switch`'; drop 'mid-flip' from the theme.nix line (35).

---

## NIT

| ID | Location | Note |
|----|----------|------|
| N1 | `sway-session.nix:350` | Hold-rule teardown via swaymsg reload restarts the taskbar every login (documented tradeoff) — sway has no per-rule removal, so the temporary hold rules are dropped with `swaymsg reload`, which re-runs all `exec_always` — `qs kill` + `qs` (sway-config:82-83) — restarting the Quickshell taskbar on every login, plus re-applying outputs/wallpaper. Correction to the reviewer: the comment (179-180) ALREADY states 'restarts the exec_always bar — a brief blink', so the 'make the note honest' ask is moot; and `exec`-launched helpers (kanshi, swayidle, sway-session-restore itself) are NOT re-run, so there is no restore loop. The only honest refinement: the restart lands at the END of restore — up to ~15-23s into the session (8s idle + 15s Brave settle) — so 'brief blink' slightly undersells that the taskbar restarts well after the user may be interacting. Intentional, documented, acceptable; listed for visibility, not as a defect. |
| N2 | `sway-session.nix:283` | Two different jq tree-descent styles used inconsistently across the restore walks — The tree-descent + app_id-select idiom recurs across the restore-side jq programs, but (correcting the reviewer) NOT all three use the same `recurse(.nodes[]?, .floating_nodes[]?)`: line 283 uses `.. \\| objects \\| select(.app_id=="brave-browser")`, while 321-324 and 343-346 use `.. \\| objects` to find the workspace THEN `recurse(.nodes[]?, .floating_nodes[]?)` within it; the save walk (37-48) is a third, hand-rolled recursion. So the inconsistency is really two descent styles rather than one repeated three times. `.. \\| objects` also scans the whole JSON (every nested object), which is broader than needed though harmless here. Factoring (a shared `def descend`) yields only a modest win since the per-use outputs/filters differ. |
| N3 | `sway-session.nix:43` | Save record uses jq string interpolation not @tsv — effect is a title-MATCH failure, not record corruption — The save walk builds its line with jq interpolation (`"\($ws)\t...\t\(.name // "")"`, 43) while @tsv (which escapes control chars) is used three times elsewhere (172/283/324). Verified live that interpolation does NOT escape a tab (adds a field) or newline (splits lines). BUT the reviewer's 'corrupts the persisted record' claim is overstated: (a) title is the TRAILING field on every parse site, so an embedded tab lands wholly in title (round-trips harmlessly); (b) a newline is eaten by the save script's OWN internal read loop (66, `IFS=$'\t' read ... title`) before it is ever written, which truncates the title at the newline and drops the fragment — so no embedded newline reaches the persisted file. The real residual effect is a title-MATCH failure: a saved title containing a tab/newline won't equal the @tsv-escaped live title (283), so that Brave window silently keeps its first-come placement. Near-unreachable (browsers collapse newlines; tabs in titles are vanishingly rare). |
| N4 | `sway-session.nix:254` | writeShellScriptBin runs no shellcheck, so the in-file disable directive is inert — but porting would NOT catch this file's bugs — Both scripts use `pkgs.writeShellScriptBin` + manual `export PATH`. Its checkPhase is `bash -n` only (no shellcheck), so the `# shellcheck disable=SC2086` at 254 is inert/misleading (implies linting that never runs; it does still read as human 'this word-split is intentional' documentation). Correction to the reviewer's main rationale: porting to `writeShellApplication` would NOT 'have surfaced the IFS/quoting footguns' — I ran shellcheck 0.11.0 manually on both built scripts and it flags NEITHER the IFS empty-field collapse (#5) NOR the interpolation issue (#9); it emits only two benign notes (SC2015 on the log-trim `tail && mv \\|\\| rm` cleanup, SC2016 on the intentional single-quoted inner-shell `${SHELL:-zsh}`), both of which would then need their own disables. So the claimed benefit is largely illusory; the only real point is the inert directive. |
| N5 | `sway-session.nix:136` | SELF_RESTORE is both over-inclusive (uninstalled browsers) and under-inclusive (installed mullvad/tor absent) — `SELF_RESTORE=" brave-browser chromium chromium-browser google-chrome google-chrome-stable firefox "` but only Brave is configured (browsers.nix `programs.chromium` with `package = pkgs.brave`), so the chromium/chrome/firefox entries can never be saved — speculative dead entries (and firefox wouldn't silently self-restore anyway). Enriching the reviewer: the list is also under-inclusive — mullvad-browser and tor-browser ARE installed (common.nix:31) yet are absent, so they'd be treated as generic per-window relaunches, which can misbehave for a single-instance browser with multiple saved windows. |
| N6 | `sway-session.nix:171` | Restore timeouts are scattered bare literals (90/8/15/0.5) — The subscribe timeout 90 (171), per-window idle gap 8 (246), Brave title-settle deadline 15 (280) and the 0.5 retry sleep (300) are bare literals; their meaning is in nearby prose but they aren't named, so the tunables of a ~230-line script aren't collected (HOLD=99 at 181 is the one named+explained constant). A scannability/maintainability nit, not a defect. |
| N7 | `SwayTree.qml:97` | SwayTree drops sway events that arrive while a tree read is in flight — refresh() does `if (!treeProc.running) treeProc.running = true`, a single in-flight guard with no coalescing: a window/workspace event that fires while the one-shot get_tree is still running is ignored. In an event burst the final event can land after get_tree already sampled the tree but before parsing finished, leaving the bar briefly showing stale windows/title until some later unrelated event re-triggers. Acceptable for a taskbar, but a genuine (small) ordering gap. |
| N8 | `Time.qml:15` | Clock uses Seconds precision but displays only minutes — Time.qml:15 sets `precision: SystemClock.Seconds` while the format (line 10) is `h:mm AP` (minute resolution), so the `time` binding re-evaluates and re-formats every second for a value that changes once a minute -- a small perpetual wakeup on the always-visible clock. Predates the range (base also paired Seconds with a minute-only format). |
| N9 | `Bar.qml:128` | Comment says launcher 'will fold into the Start menu in the next batch' -- already wired — Bar.qml:125-128 states the app launcher 'will fold into the Start menu in the next batch', but the Start menu's 'Run...' item already opens the launcher: StartMenu.qml:271 `onTriggered: root.runRequested()` -> Bar.qml:100-104 `onRunRequested { appLauncher.openAppLauncher() }`. The comment (new this range) reads as pending future work that has in fact partly landed, misleading the next reader. |
| N10 | `Bar.qml:190` | Non-descriptive ids `test` / `background` for the system-tray cluster — The system-tray wrapper is `id: test` (Bar.qml:190) with inner `id: background` (197) -- placeholder names carried from upstream (the sibling `test2`/`background2` were removed this range, these were not). `scratchpad` anchors to `test.left` (183) and the inner rects use `anchors.fill: test`/`fill: background` (really their parent), so the poor name is load-bearing and hurts layout scannability. |
| N11 | `Bar.qml:242` | Redundant `? true : false` on an already-boolean expression — Bar.qml:242 and :250 write `visible: root.currentPopup != Config.SystemPopup.None ? true : false` -- the comparison is already boolean, so the ternary is dead weight (a classic redundant-conditional anti-pattern). Upstream boilerplate style; the two surviving instances sit in the overlay PanelWindow / popupArea MouseArea. |
| N12 | `StartMenu.qml:206` | Start-menu layout is unexplained pixel constants — CONFIRMED. The rewrite hard-codes many unnamed constants: popup 700x470 (39-40); mainFrame `width: 44 + 202` (206) whose relationship to the MenuColumn default `implicitWidth: 206` (175) and the per-submenu widths 230 (323) / 170 (345) is opaque -- the main column's usable width is 202 but the cascade columns are 206, a silent 4px mismatch; banner width 44, row height 24, banner font 22 / spacing 7, margins 3/4/6. For a pixel-faithful Win95 menu some are inherent, but the 44+202 vs 206 and the column widths are not scannable. |
| N13 | `Config.qml:147` | chicago95 in-QML fallback palette is the old retroism teal, not Win95 — CONFIRMED. The chicago95ThemeAdapter JsonObject defaults (142-152), added this range, are the upstream 'default' silver/teal values -- accent `#207874` (teal), not Win95 navy. These are the visible fallback if the generated chicago95-theme.json is missing, so a missing file renders the pre-migration teal look, not the intended navy -- fail-visible to the wrong theme. default.nix always writes the JSON into the HM profile, and it is NOT tracked in-repo, so this only bites if config/ is run without HM (e.g. `qs -p ./config`). |
| N14 | `StartMenu.qml:37` | menuWidth property overloaded as an x-offset in StartMenu — CONFIRMED. StartMenu reuses `menuWidth` (named for a width) as `anchor.rect.x: menuWidth` (line 37) and Bar.qml passes 0 to mean 'far left'. In AppLauncher the same-named property is genuinely a width used for centering (Screen.width/2 - menuWidth/2). Same name, two meanings -- a reader must cross-check Bar.qml to learn StartMenu's is really an x-offset. |
| N15 | `AppLauncher.qml:113` | Leftover commented debug + abandoned SVG-experiment narration — CONFIRMED (pre-existing upstream). AppLauncher carries cruft: a commented //console.log (113), a commented //anchors.fill: parent (45), the top-of-file 'this entire module is quite a mess ... complete re-write ... experimenting with ... SVG' note (9-14), and 'the mess is necessary'/'quite hacky' editorialising (24-26, 34-35) describing an experiment this fork isn't pursuing. Config.qml:125 also keeps a console.info('Updated theme to: ...') that is now near-dead (currentTheme only changes via a hand-edit of settings.json). Low-value noise in a config the owner reads directly. |
| N16 | `AppLauncher.qml:199` | ScrollIndicator attached to the wrong axis on the vertical app list — NEW (reviewer missed; pre-existing upstream). The results ListView is vertical (flickableDirection: Flickable.VerticalFlick, line 149) but the scroll indicator is `ScrollIndicator.horizontal` (199). A horizontal indicator only appears for horizontal content movement, of which there is none, so no scroll indicator ever shows while the app list scrolls vertically. Scrolling still works via wheel/flick, so cosmetic only. |
| N17 | `AppLauncher.qml:184` | Launcher result rows render in the default Qt font/color, not W95FA/theme — NEW (reviewer missed; pre-existing upstream). The app-name Text in the results delegate (184-189) sets no font.family and no color, so it falls back to Qt's default sans + black, unlike StartMenu's MenuItems which use fontMonaco.name and Config.colors.text. In a Win95-themed launcher the result list is visibly off-face. Minor; pre-existing. |
| N18 | `kitty.nix:29` | `background_opacity = "0.985"` — vestigial retroism translucency under a 'black screen' comment — A ~1.5%-transparency value carried over from linux-retroism. It now sits directly under a comment that was rewritten IN THIS RANGE to reframe kitty as the opaque Win95 'MS-DOS Prompt: a black screen' — so the comment implies full opacity while the value doesn't. It is not sourced from theme.nix and the specific 0.985 is unexplained. |
| N19 | `gtk.nix:33` | HM `gtk.gtk4.theme` legacy-default deprecation warning on every eval — The gtk4 block sets only `gtk4.extraConfig…prefer-dark-theme = true`, leaving `gtk.gtk4.theme` on the pre-26.05 legacy default (= config.gtk.theme = Chicago95). With home.stateVersion < 26.05, every eval/dry-build/switch prints the multi-line deprecation warning. Behavior is unaffected today (Chicago95 ships no gtk-4.0, so GTK4 falls back to dark Adwaita either way), but it is recurring build noise and silently pins to a default that flips at 26.05. |
| N20 | `theme.nix:8` | Comment cites `docs/ROADMAP.md §Quickshell` — no section by that name exists — ROADMAP.md has no heading 'Quickshell'. Quickshell content lives under '## 3. Chicago95 — target architecture' (the Single-source-of-truth and Package-map subsections, lines 99/144). A reader following the §Quickshell pointer from the owner-facing single-source file finds nothing. (theme.nix:16's '§3' pointer IS valid.) |
| N21 | `theme.nix:75` | DOS-VGA mono font is never explicitly installed — it rides incidentally on the GTK theme package — fonts.mono.family="More Perfect DOS VGA" (consumed by kitty.nix:22 since the in-range M6 fix) has NO explicit font install anywhere. It only resolves because pkgs.chicago95 — which bundles MorePerfectDOSVGA.ttf — is pulled into home.packages by HM's gtk module (as gtk.theme.package/iconTheme.package), and HM fontconfig (enable=true) scans the profile. The theme.nix comment says 'the DOS VGA console font shipped by pkgs.chicago95', but the delivery to fontconfig is an undocumented cross-module side-effect. If gtk.nix's theme package is ever changed away from pkgs.chicago95, kitty's terminal font silently falls back to a default monospace with no error — undercutting the single-source model. Works correctly today. |
| N22 | `AGENTS.md:36` | AGENTS.md docs enumeration omits CHICAGO95-UX.md (added in-range) and AUDIT.md — Lines 36-37 list 'docs/ — SETUP / SECRETS / REFERENCE / TROUBLESHOOTING / MAINTENANCE / ROADMAP' as if exhaustive, but docs/ holds 8 files; AUDIT.md and CHICAGO95-UX.md are both missing. CHICAGO95-UX.md was added this range (bbb52c7) without updating the list; AUDIT.md's omission predates the range (added at range-base 351a588). The in-range commit 9fc6385 touched adjacent lines (the quickshell bullet) but not this list. |
| N23 | `FORK.md:27` | FORK.md lists the theme bridge as 'config/chicago95-theme.json' but it is generated to ~/.config, never in the repo — Line 27 lists 'Theme bridge: config/chicago95-theme.json (generated by ../default.nix ...)'. default.nix:30 writes it via home.file to ~/.config/quickshell/chicago95-theme.json at HM activation; it is never present in the repo's home/programs/quickshell/config/ dir, unlike every other 'config/...' path in FORK.md (all real in-repo files). Someone grepping the repo for config/chicago95-theme.json finds nothing. The '(generated by ...)' clause softens it but the path still reads as an in-repo file. |
| N24 | `ROADMAP.md:36` | Assessment-table rows #3 and #9 show planned '→ Stage N' status for stages that are done — In the current-state table (lines 32-42) the Status column mixes '✅ Stage N' (done: rows #2/#4/#5/#7/#8) with '→ Stage N' (routed/planned). Row #3 ('Chicago95 hand-installed in ~/.local') shows '→ Stage 4' and row #9 ('Outputs hardcoded') shows '→ Stage 2 (kanshi)', but Stage 4 (3bc6f9c, 'all ~/.local hand-installs removed') and Stage 2 (kanshi) are both ✅ done per lines 127-138. Row #1 correctly uses '→' for the genuinely-pending LUKS capstone, so '→' doubles as both 'pending' and 'done-in-stage-N', and rows #3/#9 scan as still-open at a glance. The staleness predates the range (both stages done before 351a588), but in-range commit 5e627ec edited this very table (row #6) without fixing #3/#9. |
| N25 | `AGENTS.md:34` | AGENTS.md calls theme.nix 'the single source for sway/kitty/gtk theming' — omits Quickshell, now theme-driven — Line 34 describes theme.nix as 'the single source for sway/kitty/gtk theming', but the in-range H3 work (13de1a5) made Quickshell — the most visible surface — a theme.nix consumer too: default.nix generates chicago95-theme.json from theme.nix and Config.qml loads it. theme.nix's own header (lines 3-8) lists quickshell/default.nix as a consumer; AGENTS.md does not. An agent reading only AGENTS.md could conclude the taskbar isn't token-driven and hand-edit the QML palette — the exact H3 anti-pattern the project just fixed. |

---

## Refuted / adjusted (adversarial pass)

- **[Sub-claim of #9] A tab/newline in a title corrupts the persisted record** _(session-restore)_ — Refuted live. Finding #9 is KEPT but downgraded to NIT with corrected mechanism. Live jq confirms interpolation doesn't escape tab/newline, but: title is the trailing field at both parse sites so an embedded tab round-trips into title harmlessly; and an embedded newline is split+dropped by the save script's own internal `IFS=$'\t' read` loop (line 66) before anything is persisted, so no embedded newline reaches the file. The only real effect is a title-match failure (window keeps first-come placement), not record corruption.
- **[Sub-claim of #10] Porting to writeShellApplication would have surfaced the IFS/quoting footguns in this file** _(session-restore)_ — Refuted live. Finding #10 is KEPT but downgraded to NIT. Ran shellcheck 0.11.0 on both built scripts: it flags neither the IFS empty-field collapse (#5) nor the interpolation issue (#9), only two benign notes (SC2015 log-trim cleanup, SC2016 intentional single-quote). So build-time shellcheck would not have caught the actual bugs; the surviving point is just that the in-file disable directive is inert.
- **[Correction to #5] A dropped new-window event falls to the stray-sweep (ws 1)** _(session-restore)_ — Mis-stated consequence (finding #5 KEPT, corrected). A window mapping with an empty app_id also wouldn't match the hold rule, so it is never on ws99; the stray-sweep only rescues ws99. The window is therefore stranded on the focused workspace, not relocated to ws1.
- **[Correction to #7] The 'brief blink' comment needs to be made honest about the taskbar restart** _(session-restore)_ — Already satisfied (finding #7 KEPT as NIT/informational). sway-session.nix:179-180 already says 'restarts the exec_always bar — a brief blink', so no comment fix is owed; the residual refinement is only that the restart lands up to ~15-23s into the session.

---

## Verified sound (no action)

- _(session-restore)_ Flake evaluates clean: `nix eval .#nixosConfigurations.t490.config.system.stateVersion` -> "25.05". Both session scripts build (writeShellScriptBin checkPhase bash -n passes).
- _(session-restore)_ Manual shellcheck 0.11.0 on both built scripts is clean apart from two benign notes: SC2015 on the save.log-trim `tail -n 200 ... && mv ... || rm` (the `|| rm` is intentional temp cleanup, correct) and SC2016 on the nvim relaunch `sh -c 'nvim; exec "${SHELL:-zsh}"'` (single-quoting is intentional so the inner login shell expands $SHELL). No real bugs.
- _(session-restore)_ `exec sway-session-restore` in sway-config (not exec_always) is load-bearing-correct: the line-350 `swaymsg reload` re-runs only exec_always, so restore is not re-triggered — no infinite restore loop.
- _(session-restore)_ Bash 5.3p15 shebang (confirmed in store): declare -A, mapfile, `[[ =~ ]]`, `<<<` herestrings, {fd} redirections, and `"${empty[@]}"` under set -u are all valid; no dash/sh-portability bug.
- _(session-restore)_ The hand-split parse loop (151-166) correctly solves the empty-cwd Brave line it was written for: ws/app/cwd/prog peel off leading tab-delimited fields and title grabs the remainder, so a Brave line `<ws>\t<app>\t\t\t<title>` parses correctly.
- _(session-restore)_ The usedWin-reset fix for #1 was verified to produce correct placement in the bash model (each same-titled window lands on a distinct saved workspace, none orphaned).
- _(session-restore)_ Brave Preferences rewrite (204-214) is sound: guarded jq (clobbers nothing on jq failure via the temp+conditional-mv), runs strictly before the Brave launch (215), so no concurrency with a live Brave.
- _(session-restore)_ Save guards are sound: skip-on-zero (112-114) and brave-unready (115-117) both preserve a prior good $out and only `mv` a complete snapshot; save.log is trimmed to 200 lines (122).
- _(session-restore)_ common.nix change is correct wiring per AGENTS.md (file added AND imported at line 13); sway-session.nix is identity-neutral so it is safe in the shared base inherited by the sandboxed work users (state is per-user XDG_STATE_HOME).
- _(session-restore)_ The in-scope sway-config edits are improvements, not regressions: added `exec sway-session-restore` (correct exec), and the BORDERS/COLORS comment now correctly points to home/programs/sway.nix and drops the stale SwayFX-shadows mention (sway.nix no longer emits shadows).
- _(session-restore)_ Within-workspace swap pass (313-336) is a correct bounded selection-sort by title using `swap container with` (no new-window events, so it doesn't re-trigger hold rules), handles size mismatches, and same-titled windows sort to a visually-identical result.
- _(session-restore)_ jq null-indexing in the event/tree filters is safe: `.container.window_properties.class` and `.app_id // .window_properties.class // ""` cannot error because window_properties is object-or-null in sway's tree and jq returns null for null-indexing.
- _(taskbar-qml)_ Bevel.qml is clean: a correctly parameterized 2-tone Win95 bevel (sunken flips highlight/shadow), reused by StartButton/Scratchpad/Workspaces -- the right abstraction; the problem is where it is NOT reused (StartMenu Raised, Bar clock/tray frames).
- _(taskbar-qml)_ SwayTree._parse/_collect/_gatherScratch recursion is sound: JSON.parse guarded by try/catch, empty text guarded, scratchpad (__i3_scratch) split out correctly, app_id/window_properties.class fallback for X11 clients.
- _(taskbar-qml)_ AppSearch.getIcon is NOT dead -- used by AppLauncher.qml:175; programsByCategory/iconFor/fuzzyQuery logic is sound (first-matching-category bucketing, name sort, lowercase icon fallback).
- _(taskbar-qml)_ Config.settings.bar.fontSize resolves to 12 (Config.qml:119 / settings.json:4), so the many `Config.settings.bar.fontSize` and `+1` font sizes are not undefined/NaN.
- _(taskbar-qml)_ Time.qml's `readonly property string time: { Qt.formatDateTime(...); }` block binding works (the identical pattern shipped in the base 351a588 config as a daily driver; QML completion-value binding) -- it is an unusual style, not a bug.
- _(taskbar-qml)_ qmldir registrations are all live except TaskbarButton: SwayTree/Bar/Bevel/StartButton/Scratchpad/Workspaces/ClockWidget/SysTray are each instantiated.
- _(taskbar-qml)_ Flake still evaluates: `nix eval /etc/nixos#nixosConfigurations.t490.config.system.stateVersion` -> "25.05" (QML files are copied via home.file and are not statically validated by Nix; no qmllint/qml on PATH, so QML was verified by reading).
- _(startmenu-popups)_ StartMenu correctly follows the taskbar-to-bottom flip: its popup opens upward (anchor.rect.y=-implicitHeight) AND mainFrame is pinned `anchors.bottom: parent.bottom` (StartMenu.qml:205), so content sits just above the bottom bar. Only AppLauncher's frame was left unpinned (finding 1).
- _(startmenu-popups)_ The pre-range H3 'panel cannot be sourced from theme.nix' is resolved for the active path: default.nix generates chicago95-theme.json from theme.nix tokens (accent = #{c.primary} = navy #000080, etc.) and Config.qml loads it via a watched FileView; settings.json currentTheme='chicago95' selects it. (Residual drift only in findings 4 and 8.)
- _(startmenu-popups)_ The Config.SystemPopup enum change is internally consistent: ThemePicker was removed from the enum AND from every Bar.qml usage/switch branch -- no dangling references (grep clean).
- _(startmenu-popups)_ Start-menu power actions are sound: Quickshell.execDetached with fixed argv arrays (['sh','-c','sway-session-save; swaymsg exit'] etc.) -- session is saved before exit/reboot/poweroff, no shell-injection surface, Lock correctly omits the save.
- _(startmenu-popups)_ StartMenu correctly uses AppSearch.iconFor (returns '' when unresolved) rather than getIcon (returns false) for MenuItem.img, matching the `img !== ''` visibility guard -- a deliberate, correct choice.
- _(startmenu-popups)_ Flake still evaluates: `nix eval .#nixosConfigurations.t490.config.system.stateVersion` -> '25.05'. The default.nix font/JSON additions are sound on the Nix side; QML is copied verbatim and is not Nix-evaluated (so Nix cannot catch the QML-level findings above).
- _(startmenu-popups)_ AppSearch.programsByCategory / fuzzyQuery logic is sound: freedesktop Categories mapped to Win95 buckets with a fixed display order, noDisplay filtered, lists sorted by name.
- _(theming-nix)_ kitty font_family 'More Perfect DOS VGA' RESOLVES correctly at runtime (refutes any 'silent fallback' claim for the current state): HM fonts.fontconfig.enable=true, chicago95-3.0.1 is in kuehlein's home.packages, and the font's internal family name matches exactly. The M6 fix works. (The only caveat is the implicit delivery path — see the NIT finding.)
- _(theming-nix)_ W95FA UI font resolves: w95fa-5.3.0 is in home.packages and is used by gtk.font + the sway `font pango:W95FA Regular 10` line.
- _(theming-nix)_ Vanilla-sway switch left NO dead SwayFX-only directives in the raw sway-config (no blur/shadow/corner_radius/layer_effects), and sway.nix's generated swayTheme block emits no shadows — so AUDIT L12 (fx on/off toggle) is now moot; nothing to disable.
- _(theming-nix)_ AUDIT H2 resolved: modules/services/display.nix no longer registers a vanilla-sway `sessionPackages` entry and carries an explanatory comment; modules/programs/sway.nix uses vanilla sway deliberately (comment: SwayFX fx 'bought nothing' for a flat Win95 look).
- _(theming-nix)_ AUDIT M6 resolved: kitty.nix now drives font_family + font_size from theme.nix fonts.mono.
- _(theming-nix)_ AUDIT M7 resolved: sway.nix emits `seat * xcursor_theme "<theme>" <size>` from theme.nix, and gtk.nix sets home.pointerCursor.enable=true; the quoted theme name handles the embedded spaces correctly.
- _(theming-nix)_ AUDIT L16 resolved: kitty ANSI palette is now standard order (color0-7 normal, 8-15 bright) with proper VGA names; the retroism purple/violet joke-slot tokens are gone from theme.nix.
- _(theming-nix)_ AUDIT M4 handled deliberately, not a regression: the global dark preference was re-introduced in gtk.nix via `dconf…color-scheme = "prefer-dark"` (lands through the dconf backend enabled in display.nix) as an intentional 'light Chicago95 desktop / dark GTK4 + Firefox/Brave apps' design; gtk3 keeps prefer-dark=false (stays light). Coherent and documented.
- _(theming-nix)_ theme.nix token audit: every color/font/spacing/theme token is consumed EXCEPT colors.cursor (reported). Shared literal values (ffffff across highlight/brightWhite/selectionText; 000080 across primary/selection) are distinct semantic roles, not WET duplication.
- _(theming-nix)_ Quickshell color bridge is sound: default.nix generates chicago95-theme.json via builtins.toJSON from theme.nix; Config.qml loads it through a marked FileView with upstream 'default' colors as a visible fallback — AUDIT H3 color-bridging is real and upstream-mergeable.
- _(theming-nix)_ settings.json setWallpaperToThemeWallpaper/defaultWallpaperPath and default.nix's emitted defaultWallpaperPath="" have no QML consumer (no Wallpaper component) — inert, not a bug; falls under known AUDIT N4 settings.json placeholders.
- _(theming-nix)_ Config evaluates cleanly: deep home.packages eval returned 55 packages with only the gtk4 deprecation warning emitted (no errors).
- _(theming-nix)_ No stale 'Maple Mono' references remain in the live config (only in docs/AUDIT.md, the historical doc); maple-mono was correctly dropped from modules/programs/sway.nix fonts.packages.
- _(theming-nix)_ Known AUDIT backlog NOT re-reported (still present, already tracked): N3 (noto-cjk font in the sway module), N4 (settings.json upstream placeholders: profile image, sysinfo), N5 (retroism branding in shell.qml: 'Linux Retroism', '~ diinki', RetroismSettingsWindow), L11 (swaynag --font CaskaydiaCove in sway-config), L14 (linux-retroism attribution retained in theme.nix header).
- _(wiring-browsers-docs)_ flake.nix evaluates clean at HEAD (nix eval ...t490.config.system.stateVersion -> "25.05"). Its only in-range change (30285e5) was the description string 'SwayFX'->'Sway', which is now accurate (SwayFX was reverted to vanilla Sway in the same commit).
- _(wiring-browsers-docs)_ The allowUnfreePredicate allowlisting only 'claude-code' is correct: pkgs.brave is NOT unfree (nix eval of brave.meta -> unfree=false, license.free=true), so omitting it from the allowlist is not an eval break.
- _(wiring-browsers-docs)_ home/programs/browsers.nix is clean post-AUDIT-M4: it carries no dconf color-scheme block (the global dark preference now lives in gtk.nix); the cross-reference comment 'the dconf backend is enabled (modules/services/display.nix)' is accurate (display.nix:30 programs.dconf.enable = true). No dark/light conflict remains in this file.
- _(wiring-browsers-docs)_ modules/packages/brave.nix RestoreOnStartup = 1 is the correct Chromium/Brave managed-policy enum for 'restore the last session'; the comment matches. The cross-contract exposure of force-installed extensions (AUDIT L7) is explicitly acknowledged/accepted in the file's top comment (lines 9-12).
- _(wiring-browsers-docs)_ FORK.md 'Our additions (not in upstream)' list is accurate: StartMenu.qml is a heavily-rewritten UPSTREAM file (present at vendor commit 7a06b47), correctly NOT listed as a new addition; and the vendor-commit reference 7a06b47 ('Migrate to linux-retroism theme') is real. FORK.md and AGENTS.md now consistently describe the shell as forked.
- _(wiring-browsers-docs)_ CHICAGO95-UX.md ancestry/date premise verified live: bbb52c7 is a git ancestor of all three taskbar batches and precedes them on 2026-12-05.
- _(wiring-browsers-docs)_ Considered but NOT reported (could not live-verify, pre-existing, and AUDIT already reviewed the file): brave.nix sets installation_mode='normal_installed' + toolbar_pin='force_pinned' in ExtensionSettings for three extensions that are also force-installed via ExtensionInstallForcelist. Whether the normal/force precedence is a real misconfig needs a running Brave to confirm; left out per the verify-live requirement. (AUDIT N10's jsonViewer-missing-from-ExtensionSettings is also pre-existing and already tracked.)
