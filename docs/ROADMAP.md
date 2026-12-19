# Roadmap: cleanup, security, work/personal separation, and Chicago95

*Status: Stages 0–5 done and live; Stage 6 in progress — swaync Win95 dialogs + control center, a custom Quickshell OSD (volume/brightness/mic), Win95 desktop icons + a Keymaps window, the Chicago95 **SDDM login**, and a Win95-style **Nix OS Plymouth splash**, all shipped. Next: themed swaylock, then the LUKS security capstone. Last updated 2026-12-18.*

Five intertwined efforts, staged so **every stage builds, boots, and is independently revertible**:

1. **Cleanup & consolidation** — dead code gone, theming unified into one source of truth. ✅
2. **Work/personal separation** — a sandboxed, non-admin `work` user beside personal.
3. **Security** — disk encryption, per-user secrets, ssh hygiene, post-quantum context.
4. **Chicago95 / Windows-95 look** — migrate the *style* (not the content) of the desktop.
5. **Session persistence** — survive reboots: hibernate (set up at the LUKS step) + app-level restore meanwhile.

## Decisions

**2026-12-03**
- **Window-chrome fidelity → "tiling-native Win95 skin."** Keep pure tiling; apply the Win95 *look* where it lands (sway borders/titles, Quickshell panel, GTK/Qt apps, dialogs, login, boot). No fake min/max/close buttons.
- **Disk encryption → LUKS2 via backup + reinstall** (AES-256-XTS + Argon2id + strong passphrase).

**2026-12-04 (work/personal separation)**
- **Admin model → personal = admin, `work` = non-admin.** Work cannot reach personal's data/secrets/screen/keyring; personal (via sudo) can read work's. The right lean boundary for segregating client work. (Mutual opacity declined — needs a separate admin account / loss of own sudo.)
- **Sway → home-manager (the "B" migration).** Now that it's multi-user, sway + desktop services live in `home/common.nix`; this is the coherent per-user home and makes HM user-services integrate cleanly. `theme.nix` (Stage 1) carries over unchanged.
- **Sequencing → restructure first, then Chicago95.** Rework is low either way (the look lives in `theme.nix`), so structure/security foundation first.
- **Isolation tier → separate Unix user + LUKS as the baseline (tier 2).** Flatpak sandboxes a specific semi-trusted app; a microVM is an **optional, on-demand** tool for running untrusted code *headless* (tier 3) — **not** the daily desktop (GUI-in-VM is experimental = bloat). Containers rejected (GUI needs re-exposing the host Wayland socket, defeating the point).

**2026-12-04 (session persistence)**
- **Preserve windows across power cycles → hibernate (suspend-to-disk), set up at the LUKS reinstall.** 16 GB RAM, so swap grows to ~18–20 GB and moves **inside LUKS with a persistent key** — this *replaces* the earlier random-key swap plan (random-key is incompatible with hibernate). Immediate stopgap meanwhile: app-level restore — **shipped** as `home/programs/sway-session.nix` (reopens apps on their workspaces; Brave / kitty-cwd / nvim state). Suspend (sleep) already preserves everything within a power cycle.

---

## 1. Current-state assessment (adversarial)

| # | Finding | Severity | Status |
|---|---------|----------|--------|
| 1 | **No disk encryption** — root + swap plaintext on a laptop | 🔴 | → Security capstone (LUKS) |
| 2 | Theming fragmented across ~6 sources; `theme.nix` ~90% dead | 🟠 | ✅ Stage 1 |
| 3 | **Chicago95 hand-installed in `~/.local`** (outside Nix); `gtk.nix` selects `ClassicPlatinumStreamlined` | 🟠 | ✅ Stage 4 |
| 4 | Three competing ssh-agents | 🟠 | ✅ Stage 0 |
| 5 | Dead code (waybar/wofi, vendored dev-flake) | 🟡 | ✅ Stage 0 |
| 6 | Quickshell `settings.json` upstream placeholders | 🟡 | `currentTheme` set (S5); sysinfo/profile-image → backlog |
| 7 | No volume/brightness/media keybinds | 🟡 | ✅ Stage 0 |
| 8 | No Nix GC/optimise; `noto-cjk` only transitive; phantom Terminus | 🟡 | ✅ Stage 0 |
| 9 | Outputs hardcoded in `sway-config` (no docking/hotplug) | 🟢 | ✅ Stage 2 (kanshi) |

Already good (keep): modular layout; sops-nix with age/X25519 (not RSA); ed25519 GitHub key with `identitiesOnly`; firewall on; swayidle + lid-close lock; the Quickshell shell already renders Win95-style 3D-beveled chrome.

---

## 2. Work/personal separation — design

**Goal:** a dedicated **non-admin `work` user** beside personal, each with its own sway session, switched at login (one at a time). ~80% shared config; credentials/secrets/keyring/git/browser fully separate.

**The boundary (honest):** on one machine, root — and anyone with `sudo` — can read any user's secrets; sops/age controls *who holds keys* + file perms, not root. With **personal = admin / work = non-admin**, work genuinely can't reach personal; personal can sudo-read work (fine — same human, personal is the trusted primary). Wayland adds a *real* GUI boundary: each user runs its **own compositor** under a `0700` runtime dir, so neither sees the other's screen/input/clipboard/audio/keyring. Residual limits: **shared kernel** (→ that's the optional microVM's job) and **data-at-rest** (→ LUKS).

**Structure** (home-manager as a NixOS module — atomic rebuilds; no heavyweight framework):
```
flake.nix                 # users.{kuehlein,work}; home-manager.users.* ; useGlobalPkgs+useUserPackages
home/
  common.nix              # shared ~80%: sway+services, kitty, zsh, git(no identity), fonts, theme, quickshell
  personal.nix            # imports ./common.nix + personal identity + personal-only (feature toggle)
  work.nix                # imports ./common.nix + work identity + work-only (feature toggle)
```
Rules: `personal.nix`/`work.nix` import `common.nix`, **never each other**; per-user identity (git email, ssh key, secret paths) passed in as args; work-only/personal-only bits behind a toggle; shared user-facing packages in `common.nix`'s `home.packages` (not `systemPackages`, which would leak to all users).

**Per-user secrets** (migrate off the single host key):
- Each user gets its **own age key** (from their ssh key via `ssh-to-age`, or a dedicated `age-keygen`).
- Split `secrets.yaml` → `common.yaml` (host + personal recipients) / `personal.yaml` (personal only) / `work.yaml` (**work only**), via per-recipient `creation_rules` in `.sops.yaml`. (Gotcha: keys under one `age:` = OR = what we want; separate key_groups = Shamir AND; never prefix `age:` with `-`.)
- Each user's private secrets decrypt via the **home-manager sops module** with *their own* key into `/run/user/$UID` (0700) — true per-user crypto isolation. System module + host key only for common secrets (wifi). `sops updatekeys` after re-keying. Update `docs/SECRETS.md`.

**Keyring / git / session:** gnome-keyring, ssh-agent, and browser profiles are already per-user; each unlocks with its own login password (`enableGnomeKeyring` on the DM's PAM service). Git identity is per-user (`programs.git.settings.user.*` per home config). Switch users by **logging out/in** (clean on Wayland); **greetd + ReGreet** gives a user picker and doubles as the Chicago95-themeable greeter.

**Sandboxing:** baseline = separate user + LUKS. **Flatpak** (`services.flatpak`) sandboxes a specific semi-trusted work app — SwayFX supports the Wayland `security-context` protocol that makes the sandbox real. **microVM** (`microvm.nix`) stays documented-but-unbuilt for the rare untrusted-code case, run headless.

---

## 3. Chicago95 — target architecture

### Single source of truth
`theme.nix` is the consumed token module (hand-rolled, not Stylix — Win95's named 3D-bevel palette doesn't map onto base16). Consumers:
```
theme.nix (Win95 tokens)  ─┬─→ sway colors/font/gaps/borders   (home-manager wayland.windowManager.sway, from Stage 2)
  buttonFace    #c0c0c0    ├─→ quickshell Config.qml palette    (add a "chicago95" theme entry)
  buttonHilight #ffffff    ├─→ kitty / foot colors
  buttonShadow  #808080    ├─→ gtk theme/icon/cursor + dconf
  buttonDkShadow#000000    ├─→ regreet login CSS
  titleActive   #000080    └─→ swaybg desktop color
  desktopTeal   #008080
```

### Package map
| Surface | Choice | Notes |
|---------|--------|-------|
| GTK theme + icons | **`pkgs.chicago95`** (nixpkgs v3.0.1) | Ships GTK2/3 + icons + SDDM + VGA fonts. **No `gtk-4.0`** (not even upstream at v3.0.1); NOT cursors/sounds/plymouth/wallpapers. ✅ wired in Stage 4; cursors + W95FA packaged in-repo. |
| GTK under Wayland | `gtk.*` + `dconf` + `home.pointerCursor` | Wayland GTK reads gsettings/dconf, not `GTK_THEME`. |
| GTK4 / libadwaita | `@import` Chicago95 `gtk-4.0/gtk.css` | libadwaita resists theming — accept 1–2 imperfect apps. |
| Qt apps | `qt` module, `platformTheme = gtk` (borrow Chicago95 colors) | ⚠️ `qt.style.name = "windows"` is **unverified** as a valid HM value; Chicago95's own route is qt5ct + the `qtstyleplugins` "Windows" style + `Chicago95_qt.conf`. Verify before relying on it (AUDIT M12). |
| UI font | **W95FA** (OFL TTF — package it) | HiDPI-safe MS Sans Serif revival. |
| Terminal font | Chicago95 **Less/More Perfect DOS VGA** | |
| Cursor | **Chicago95 Standard Cursors** (from source) | |
| Panel / Start menu | **keep Quickshell** (forked from linux-retroism, see `quickshell/FORK.md`) | Draws 3D bevels already. ✅ H3 resolved: `quickshell/default.nix` generates `chicago95-theme.json` + places W95FA from `theme.nix`; `Config.qml` loads them via marked `FileView`s (upstream-mergeable), not hand-edited palette/fonts. |
| Window chrome | sway `client.focused #c0c0c0 …`, thin border | ✅ Tiling-native silver frame (Chicago95 `border_color`); navy is the titlebar, which we don't render, so the focused frame is silver, unfocused dimmed gray. |
| Compositor fx | **vanilla Sway** (no SwayFX) | ✅ The flat Win95 look needs no shadows/blur/rounding, so SwayFX earned nothing — reverted to vanilla Sway rather than adding an fx on/off token. |
| App dark mode | global `color-scheme = prefer-dark` (`gtk.nix` + `programs.dconf`) | ✅ Light Win95 desktop + dark apps. Drives dark GTK4/libadwaita **and** dark Brave ("follow system"). The preference lands only because the dconf backend is enabled (AUDIT M4 root cause). |
| Notifications | **swaync** (GTK CSS → beveled dialog) | |
| Login | **SDDM (Qt6) + Chicago95 theme** | ✅ Stage 6: SDDM with an in-repo Qt6 port of the Chicago95 SDDM theme (charcoal "Enter Network Password" dialog + user dropdown). Supersedes greetd/ReGreet — the only path to the real Chicago95 greeter + a picker. |
| Boot splash | `boot.plymouth.theme = "Chicago95"` (from source) | |

**Palette (verified from Chicago95 `gtk-3.0/gtk.css`):** `buttonFace #c0c0c0` · `buttonHilight #ffffff` · `buttonLight #dfdfdf` · `buttonShadow #808080` · `buttonDkShadow #000000` · `windowText #000000` · `window #ffffff` · `activeTitle #000080` · `titleText #ffffff` · `inactiveTitle #808080` · `tooltip #ffffe1` · `desktop #008080`. Bevel: raised = `border-color: light dark dark light` + `box-shadow: inset 1px 1px #fff, inset -1px -1px #000`; sunken = inverse. (Quickshell's `NewBorder.qml` already does this.)

**Settled Wayland constraints:** no window buttons (tiling; "minimize" = scratchpad); no title-bar gradient (moot — Win95 default is solid navy); CSD/libadwaita apps keep their own chrome (mitigated).

---

## 4. Sway + home-manager sophistication (curated — no bloat)

Each earns its place; folded into Stage 2:
- **sway:** resize **mode**; the **scratchpad** (the tiling "minimize", ideal for Win95); **`for_window`** float rules (dialogs); **`bindgesture`** (touchpad workspace swipes).
- **home-manager user services:** `services.kanshi` (display docking — fixes finding #9), `services.swayidle` + `services.swaync` (vs raw `exec`), `home.pointerCursor` + the `qt` module (both needed for Chicago95).

---

## 5. Staged plan

Validate each stage without activating: `nixos-rebuild dry-build --flake /etc/nixos#t490` → `build`. Apply: `sudo nixos-rebuild switch …`. Revert: `git revert` / boot-menu generation.

- **Stage 0 — Hygiene, ergonomics, lean hardening.** ✅ committed `908db36`
- **Stage 1 — Theme → `theme.nix` single source.** ✅ committed `276b31b`
- **Stage 2 — Desktop → home-manager + sway sophistication** ✅ live-validated:
  - [x] 2a (`233aee1`): sway → home-manager (`package = null` + `config = null` + `extraConfig`; theme from `theme.nix`; byte-identical).
  - [x] 2b: **swayidle + kanshi run via `exec`** (`3204cff`), *not* HM systemd services — their `ConditionEnvironment=WAYLAND_DISPLAY` lost a startup race. kanshi config in `xdg.configFile`; docked/laptop output profiles (fixes #9).
  - [x] 2b: sway features — **direct resize keys `Super+Ctrl+hjkl`** (`ce549d6`, replaced the undiscoverable mode), scratchpad (kept; real taskbar-minimize deferred to Chicago95), `for_window` float rules, `bindgesture` swipes.
  - [ ] Deferred to the Chicago95 stage: `home.pointerCursor` + `qt` module (needed for the re-skin).
  - [x] Session restore (app-level): `home/programs/sway-session.nix` reopens apps on their workspaces (Brave self-restore + title match, kitty cwd + nvim relaunch via persistence.nvim). Full exact-restore = hibernate at the LUKS capstone.
- **Stage 3 — Multi-user + per-user secrets** ✅ live-validated:
  - [x] 3a (`84af2a9`): home split → `common.nix` + `personal.nix` (byte-identical for kuehlein; `useGlobalPkgs`+`useUserPackages` already set).
  - [x] 3b (`e7fa489`): parameterized per-contract users in `modules/system/contracts.nix`; seeded non-admin `work` (no `wheel`); personal stays admin; per-user git identity via `home/{personal,work}.nix`.
  - [x] 3c (`2395d96`): per-user age keys (kuehlein + work) + `.sops.yaml` rules (`secrets.yaml`→host, `personal.yaml`→kuehlein, `work.yaml`→work); `docs/SECRETS.md` documents the model. **`secrets.yaml` left on the host key** (not split/re-keyed → zero risk to the GitHub key). No per-user secret deployed yet — lighting one up is a documented ~5-min job (user-key/HM vs host-key/system), deferred so we don't build empty pipelines or risk `switch`.
  - [ ] Moved out of Stage 3: **greetd + ReGreet** login picker + themed login → **Stage 6** (cosmetic; `ly` already picks a user by name). `services.flatpak` (tier-3 sandboxed apps) → optional, only if a contract needs it. Subtle work-session accent → fold into Chicago95 (Stage 5) if wanted.
- **Stage 4 — Package Chicago95 via Nix** ✅ built (`3bc6f9c`): `pkgs.chicago95` (base, 3.0.1) for the GTK + icon theme; small in-repo derivations for **W95FA** (`home/packages/w95fa.nix`, OFL, woff→otf) and **Chicago95 cursors** (`chicago95-cursors.nix`, lifted from the package's own `src`). `gtk.nix` reads theme/icon/cursor *names* from `theme.nix`; Quickshell icons → Chicago95; **all `~/.local` hand-installs removed**. *Deferred/optional:* sounds, Plymouth, wallpapers. Base Chicago95 chosen over the non-reproducible "ClassicPlatinumStreamlined". Needs `switch` to apply.
- **Stage 5 — Flip to Chicago95** (the visual reveal) ✅ **done** (`30285e5`, `49a7221`,
  `13de1a5` + the font/border follow-up). The 2026-12-05 audit showed this was **not a pure
  value-swap** — the structural wiring is now in place:
  - `theme.nix`: `colors` → Win95 16-color VGA palette (§3); `fonts.ui` → W95FA, `fonts.mono`
    → More Perfect DOS VGA; dead SwayFX shadow tokens removed (AUDIT L16).
  - **Quickshell** (AUDIT H3): `quickshell/default.nix` generates `chicago95-theme.json` + places
    W95FA from `theme.nix`; `Config.qml` loads both via marked, additive `FileView`s (the
    upstream "add to the themes list" extension point — stays mergeable); `settings.json`
    `currentTheme = "chicago95"`; `shell.qml` FontLoaders repointed Monaco/Charcoal → W95FA.
    (Fixed 2026-12-11: the generated JSON was flat, but `Config.qml`'s JsonAdapter expects it
    nested under `theme` — so the taskbar had been silently rendering the upstream *default*
    palette, teal accents and all, until `default.nix` was changed to emit `{ theme = … }`.)
  - **Taskbar + Start menu rebuilt** (batches 1–3: `d69ad15`, `9fc6385`, `1f95540`): bottom Win95
    taskbar (Start button, content-labelled workspace tabs, scratchpad indicator, tray, sunken
    clock) + a cascading Start menu (vertical "Nix OS" banner, Programs-by-category, Run /
    Settings / Shut Down) replacing the upstream "Your Computer" info panel. See `CHICAGO95-UX.md`.
  - **Session restore** (`home/programs/sway-session.nix`): reopens apps on their workspaces at
    login (Brave self-restore + per-window title match, kitty cwd + nvim relaunch).
  - **GTK / cursor**: `gtk.font` from `theme.nix`; cursor reaches Sway via a generated
    `seat * xcursor_theme` line (AUDIT M7 — the `pointerCursor.sway.enable` option clashes with
    our `config = null`, so we emit the line directly).
  - **kitty**: `font_family`/`font_size` from `theme.nix`; standard-order VGA ANSI; black MS-DOS
    screen (AUDIT M6, L16).
  - **sway**: thin silver/gray `client.*` borders matching Chicago95's `border_color`; **reverted
    SwayFX → vanilla Sway** (flat look needs no fx, so no fx token needed — supersedes AUDIT L12).
  - **Light desktop + dark apps** (decided): `programs.dconf` + `color-scheme = prefer-dark` in
    `gtk.nix` darkens GTK4/libadwaita **and** Brave ("follow system"); GTK2/3 chrome stays light
    Chicago95. This is the real fix for the M4 regression — the preference had no dconf backend to
    land in before. GTK4 `@import` (M13) dropped: GTK4 apps go dark Adwaita, not light Chicago95.
  - Applies to both users via `common.nix`.
  - *Deferred to backlog:* Qt-app theming (M12, few Qt apps), Quickshell start-menu placeholder
    sysinfo / profile-image + user-visible retroism branding (N4–N6).
- **Stage 6 — Polish** (in progress):
  - [x] **swaync Win95 dialogs** — notification balloons are silver Win95 panels (2px bevel + hard drop shadow + Chicago95 close-button pixel art); the **control center** is a Win95 panel: navy title bar, raised "Clear All", a real **Win95 "Do Not Disturb" checkbox**, sunken white notification list. The checkbox needs a 1-line swaync `halign = START` source patch (`home/programs/swaync.nix` `swayncPkg` — swaync is GTK4/libadwaita, which Chicago95 can't theme, so this is user CSS over the custom classes; GTK4 CSS can't left-align a FlowBox button, hence the patch). Taskbar bell: right-click DND menu + live state via `swaync-client -s`. (Critical urgency still bypasses DND.)
  - [x] **Volume / brightness / mic OSD** — custom Quickshell OSD (`quickshell/config/popups/Osd.qml`): real Chicago95 pixel icons + a navy Win95 level bar on a beveled silver panel, driven by the media keys over IPC. **Replaced SwayOSD** (its icons can't be Chicago95), now removed.
  - [x] **Win95 desktop icons** (new, unplanned) — `quickshell/config/desktop/` draws app launchers down the left + Keymaps / NixOS-Manual upper-right (48px; **Bottom** layer, above swaybg, so they show on an empty workspace). Icon/command list lives in `quickshell/default.nix`; **Keymaps** opens a Win95 modal of the sway shortcuts (`popups/KeymapsWindow.qml`).
  - [x] **Chicago95 login** — **SDDM (Qt6, Wayland)** + an in-repo Qt6 port of the
    Chicago95 SDDM theme (`chicago95-sddm-qt6/main.qml` + `display.nix`), replacing
    `ly`. Supersedes greetd/ReGreet (gtkgreet built + rejected — no user picker).
    Charcoal, username dropdown (last-user default), auto-focused password, Enter
    submits. Gotcha: a Qt6 theme's `metadata.desktop` needs `QtVersion=6` or SDDM
    silently falls back to its default greeter (test-mode misses it; diagnose via
    `journalctl -b -u display-manager`).
  - [x] **Plymouth boot splash** — a Win95-style **Nix OS** splash (NixOS snowflake +
    "Nix OS" on a cloud sky + a solid navy progress fill), built in-repo from a
    committed background + a small `NixOS95.script` that grows the fill (static
    background, so no flicker). `home/packages/nixos-plymouth.nix`. Needs
    `boot.initrd.systemd.enable` (done) **and** `boot.initrd.kernelModules = [ "i915" ]`
    for early KMS — without it the panel hands off simpledrm→i915 mid-boot and the
    splash only shows for a fraction of its ~7s. Reuses the Chicago95 Plymouth dialog
    sprites for a themed LUKS prompt later.
  - [ ] themed **swaylock**; optional startup sound. (Terminal palette already done in Stage 5.)
- **🔒 Security capstone — LUKS backup+reinstall** (before any real client data lands).

### Backlog (unscheduled)
- **Qt-app theming** (AUDIT M12): wire the `qt` module so Qt apps (`vlc`, `fcitx5-configtool`)
  match — verify the HM route first (qt5ct + the Chicago95 "Windows" qtstyleplugin, or
  adwaita-dark to track the dark-apps lean).
- **Quickshell sysinfo + profile image** (NEW feature wish): the cascading Start menu replaced the
  upstream "Your Computer" info panel, so the `"CPU Name"` / `/home/username/…` values in
  `settings.json`/`Config.qml` are now orphaned keys (prune them) rather than shown placeholders.
  Re-add real sysinfo + a profile image only if wanted. Also strip remaining retroism branding in
  `shell.qml` (AUDIT N4–N6).
- **Quickshell visual / architecture polish** (2026-12-07 audit, deferred — need eyes-on):
  - clock/tray wells → reuse the `Bevel` component (AUDIT L5; a visual change to tuned chrome).
  - leaf widgets reference `taskbar`/font ids via ancestor scope → pass as required properties +
    a Fonts/Theme singleton (AUDIT L11; architectural).
  - Programs-submenu scrolling for long categories that clip off-screen (AUDIT L16).
  - clock `SystemClock.precision` Seconds → Minutes (AUDIT N8).
- **Chicago95 app-launcher rework** (`$mod+d`) — ✅ **done** (2026-12-11): rebuilt as a Win95
  layer-shell overlay — sunken entry, flat navy-highlight rows (matching the Start menu), a real
  Win95 scrollbar (`Win95ScrollBar.qml`), keyboard nav (arrows + Ctrl+J/K on Qwerty, Ctrl+N/E on
  Colemak DH), and **Exclusive** keyboard focus (a `PopupWindow` could not grab the keyboard, so
  the search field had been dead). SVG-experiment cruft dropped; keys listed in the Keymaps window.
- **Remove the sway-session debug logs** (`save.log`/`restore.log`) once app-level restore is
  confirmed stable on a reboot (AUDIT L2).
- 2FA / password hardening (old `flake.nix` TODO) — evaluate alongside the LUKS capstone.
- Fix touchpad/app scrolling (old `flake.nix` TODO; vague — pin down the actual symptom first).
- Pin per-contract `uid`/`gid` in `contracts.nix` + consider declarative passwords
  (`hashedPasswordFile`) so accounts survive a reinstall without a manual `passwd` (AUDIT L8, L9).
- Remove the orphaned `/home/kyle` (owner-run `sudo rm -rf`).
- Old README wishlist: multiple-host configs, Intel ME disable, systemd-resolved/timesyncd review.

---

## 6. Security track

**Post-quantum / RSA context (no emergency):** the Dec 2 2026 joint ONCD/NSA/CISA statement says recent AI-cryptanalysis advances *"do not present an immediate and widespread threat"*, names **no broken algorithm**, and points to existing timelines (NIST IR 8547; EO 14412). Findings concern PQC candidates (HAWK) + lattice math, not a classical RSA/ECC break. This config is well-positioned (ed25519, age/X25519, OpenSSH PQ-hybrid KEX by default). Optional HNDL hedge for long-lived secrets: age PQ-hybrid recipient (`age1pq…`); skip unless a secret must stay confidential for years.

**Per-user secrets:** ✅ done (Stage 3c) — per-user age keys + per-file `.sops.yaml` rules
(`secrets.yaml`→host, `personal.yaml`→kuehlein, `work.yaml`→work); no per-user secret deployed
yet. **Back up each `~/.config/sops/age/keys.txt`** — not derivable, unlike the host key (AUDIT M5).

**Disk encryption — LUKS2 via backup + reinstall (owner-run).** Now doubly motivated (NDA/client-data at rest). Machine: `nvme0n1` 476.9 GB SSD — `p1` ext4 (root + `/nix/store`, 184 GB used), `p2` 7.5 GB swap, `p3` 487 MB ESP; TRIM-capable; all plaintext.

> ⚠️ **Back up `/etc/ssh/ssh_host_ed25519_key{,.pub}` before wiping.** The current sops age key derives from it; lose it and existing secrets are unrecoverable. (After the per-user-keys migration in Stage 3, also back up each user's `~/.config/sops/age/keys.txt`.)

Sequence (after the repo stages, so the reinstall deploys the finished flake):
1. Back up `/home/*` + `/etc/nixos` (in git) + the ssh host key + per-user age keys. Verify before wiping.
2. Boot the NixOS installer. Repartition GPT: ESP ~1 GB + one LUKS partition.
3. `cryptsetup luksFormat --type luks2 /dev/nvme0n1p2` (defaults are correct) → open `cryptroot` → `mkfs.ext4`.
4. Swap **inside LUKS, persistent-key, ≥ RAM (~18–20 GB)** — a swap volume in the LUKS container (or an encrypted swapfile on the LUKS root). Enables **hibernate** (random-key swap would preclude it); still encrypted.
5. Restore `/home` + host key; flake at `/etc/nixos`; add `boot.initrd.luks.devices."cryptroot"` and `boot.resumeDevice = "/dev/mapper/<swap>"` (initrd unlocks LUKS, then resumes); regenerate `hardware-configuration.nix`.
6. `nixos-install --flake /etc/nixos#t490`; reboot; unlock. Verify `systemctl hibernate` restores the session.
7. Optional TPM2+**PIN** unlock (`systemd-cryptenroll`, needs `boot.initrd.systemd.enable`). TPM-only is weaker vs theft — PIN or skip.

---

## 7. Adversarial risk register

| Risk | Likelihood | Mitigation |
|------|-----------|------------|
| **Admin can read the other user's secrets** | By design | Accepted: personal=admin, work=non-admin. Mutual opacity would need a separate admin account. |
| sway→HM migration breaks the session (NixOS↔HM coupling) | Med | `package = null`, keep NixOS `programs.sway.enable`; validate `~/.config/sway/config` + dry-build before switch. |
| Per-user secrets migration locks you out | Med | Keep host-key path working until per-user keys verified; `sops updatekeys`; back up each `keys.txt`. |
| libadwaita apps render wrong | High | Minimize them; Chicago95 GTK4 sheet; accept a couple. |
| Lose the ssh host key / age keys → secrets unrecoverable | Med | Back up before any wipe; verify. |
| TPM-only unlock weak vs theft | Med | PIN, or skip. |
| Quickshell forked from upstream (FORK.md); re-merge unlikely | Low | Palette/fonts bridged from `theme.nix` via additive `FileView`s; structural edits marked `[nixos fork]`. |
| Stale `home-manager` input vs nixpkgs | Low | `nix flake update` + `dry-build` before `switch`. |
| Hibernate unreliable on this hardware | Low | Intel-only ThinkPad; test `systemctl hibernate` at the LUKS step before relying on it; suspend stays the daily default. |

---

## Sources
- Isolation / Wayland security model: niri Security Model https://niri-wm.github.io/niri/Security-Model.html · microvm.nix https://github.com/astro/microvm.nix · NixOS containers https://wiki.nixos.org/wiki/NixOS_Containers · Flatpak Wayland security-context https://www.phoronix.com/news/Flatpak-Wayland-Security-Ctx
- Multi-user home-manager: https://nix-community.github.io/home-manager/installation/nixos.html · strategy https://discourse.nixos.org/t/strategy-to-use-same-config-at-work-and-home/34317 · EmergentMind/nix-config https://github.com/EmergentMind/nix-config
- Per-user sops-nix: https://github.com/Mic92/sops-nix · https://michael.stapelberg.ch/posts/2025-08-24-secret-management-with-sops-nix/ · greetd/ReGreet https://wiki.nixos.org/wiki/Greetd
- PQ/crypto: CISA joint statement https://www.cisa.gov/news-events/news/joint-statement-recent-advances-cryptographic-and-cybersecurity-capabilities · NIST IR 8547 https://www.encryptionconsulting.com/nist-ir-8547-final-pqc-transition/ · OpenSSH PQ https://www.openssh.com/pq.html
- Chicago95 https://github.com/grassmunk/Chicago95 · nixpkgs pkg https://github.com/NixOS/nixpkgs/blob/master/pkgs/by-name/ch/chicago95/package.nix · SwayFX https://github.com/wlrfx/swayfx · LUKS https://wiki.archlinux.org/title/Dm-crypt/Device_Encryption · prior art https://git.alovely.space/peritia/NixOS-95
