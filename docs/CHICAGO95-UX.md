# Chicago95 look & feel — gap analysis and replication plan

**Purpose.** Stage 5 flipped the *palette, fonts, and borders* (see `ROADMAP.md`), but the
desktop still reads as the vendored **linux-retroism** shell rather than **Windows 95 /
Chicago95**. This doc inventories what actually makes Chicago95 read as Win95, maps it against
what our stack already has, and rates each gap — so we can **triage which pieces to build**.

Date: 2026-12-05.

> **Status (2026-12-07): largely superseded — read as historical.** Batches 1–3 shipped the
> bottom Win95 taskbar, content-labelled workspace tabs, the scratchpad indicator, and a
> cascading Start menu, closing most gaps below (see `ROADMAP.md` Stage 5). The scorecard and
> "decisions" that follow are the ORIGINAL plan and now describe work that is already done — keep
> them for context, but `ROADMAP.md` is the live tracker. Genuinely still open: the per-window
> tasklist (one button per window; we have workspace tabs) and the Chicago95 app-launcher rework.

## The core reality

**Chicago95 is an XFCE theme bundle; we run sway (tiling Wayland) + Quickshell.** None of
Chicago95's *behavior* runs on our stack — its taskbar is `xfce4-panel`, its Start menu is the
Whisker Menu plugin, its window buttons are `xfwm4`. So replication splits in two:

- **Portable assets — reuse directly.** Icon theme, cursor themes, the GTK CSS widget theme,
  fonts, the teal color, sound `.wav`s + the startup `.ogg`, the Start-button / whisker-banner
  PNGs. (Several already adopted via `pkgs.chicago95` in Stage 4–5.)
- **Plumbing — must be re-implemented** in Quickshell/sway. The repo gives exact *specs* to copy:
  bottom 32 px panel, plugin order, 12-hour clock; non-flat task buttons with a **sunken active
  state**; navy/gray titlebars with right-aligned min/max/close and a 4 px frame; a 416×383 Start
  menu with a left banner. The unifying palette (`#000080` navy · `#C0C0C0` silver · `#FFFFFF`
  highlight · `#808080` gray · `#000000` shadow · `#008080` desktop) is already in `theme.nix`.

Two surprises from the research worth flagging before triage:
- **Chicago95's default Start menu does NOT cascade.** Whisker Menu is a single-pane sidebar +
  search. A true Win95 Programs→submenu fly-out is a *separate* path (the traditional
  Applications Menu). So the cascading menu you asked for is **more authentic than Chicago95
  itself** — but it's ours to build.
- **Chicago95's UI font is MS Sans Serif 8pt, not W95FA.** We chose W95FA (a modern, HiDPI-clean,
  OFL-licensed revival). A deliberate, defensible divergence — noted below.

## Component scorecard

Effort: **S** ≈ hours / one file · **M** ≈ a focused build across a few files · **L** ≈ a
substantial component rewrite. "Done" = already shipped in Stage 4–5.

| # | Component | Win95-essential? | Our current state | Gap | Effort |
|---|-----------|------------------|-------------------|-----|--------|
| 1 | Panel **at the bottom**, 32 px | ✅ essential | retroism bar at **top**, 35 px | reposition + size | **S** |
| 2 | 3D silver bar chrome | ✅ | ✅ has bevels, Win95 palette | — | Done |
| 3 | **Window-list** (one button/window, title+icon, **active sunken**) | ✅ *the* signature | ✗ shows **workspaces**, not windows | build a tasklist from sway IPC `get_tree` | **M** |
| 4 | Clock, far right, **12-hour**, sunken frame | ✅ | `ClockWidget.qml` exists, not placed on bar | place + 12 h + sunken frame | **S** |
| 5 | System tray in a sunken frame | ✅ | ✅ `SysTray` present | restyle frame only | **S** |
| 6 | **Start button** far left, corner-slammable, raised→pressed, flag icon | ✅ | ✅ button exists (opens info panel) | restyle + Win95 flag art | **S** |
| 7 | **Start menu** = Win95 Programs **cascade** | ⚠️ (not even in Chicago95 — see below) | retroism **"Your Computer" info panel** + separate fuzzy launcher | build cascading menu, or Whisker-style, or keep | **L / M / 0** |
| 8 | Window **titlebar** navy active / gray inactive, white title, app icon | ✅ | ✗ thin pixel borders (we removed titlebars) | `default_border normal` + `client.*` colors | **S** |
| 9 | Window **min/max/close** buttons | ✅ (Chicago95) | ✗ | no clean sway-native path (see below) | **L / skip** |
| 10 | Desktop **teal `#008080`** | ✅ iconic | `copyleft.png` wallpaper | one sway line | **S** |
| 11 | GTK widget theme (silver 3D) | ✅ | ✅ `pkgs.chicago95` GTK2/3 | — | Done |
| 12 | Icon theme | ✅ | ✅ Chicago95 | — | Done |
| 13 | Cursor theme | ✅-ish | ✅ Chicago95 cursors | — | Done |
| 14 | UI font | ✅ (some retro font) | ✅ W95FA (≠ MS Sans Serif — by choice) | decide keep vs switch | **S** |
| 15 | Sound theme (login/logout/error) + startup chime | secondary, high-nostalgia | ✗ | freedesktop sounds + mako/login hooks | **M** |
| 16 | LightDM/SDDM greeter | secondary (pre-session) | `ly` greeter | → Stage 6 | **M** |
| 17 | Plymouth boot + "safe to turn off" shutdown | secondary (pre/post) | ✗ | → Stage 6 | **M** |
| 18 | zsh `C:\>` DOS prompt, terminal DOS font | cosmetic | terminal font done; prompt ✗ | optional | **S** |

## The stack question: window manager + shell (research 2026-12-05)

Two adversarial research tracks (Wayland-only, tiling mandatory) settled this.

**Where the Win95 feel actually lives.** Almost everything that makes a desktop read as Win95 —
the bottom bar, the window-list, the cascading Start menu, the beveled panels/popups, the teal
desktop — is the **shell layer**, which is WM-independent. The WM only owns the **window frame**,
and (per decision B) Wayland caps how authentic that frame can be no matter which WM we pick. So
the WM choice is the *smaller* lever; the shell is where the makeover is won.

**Window manager — ranked (Wayland tiling only):**

| WM | Win95 chrome | Verdict |
|----|--------------|---------|
| **sway** (current) | Authentic navy/gray title bars via `client.*`, zero hacks; no buttons/icon/bevel | **1st** — best balance, best-maintained, **zero migration** |
| **Hyprland + hyprbars** | Only Wayland path to clickable min/max/close, but no active/inactive color, no icon, no bevel, no real minimize; plugin-ABI churn | 2nd — only if buttons are non-negotiable |
| **niri** | Borders/focus-rings only — no title bar at all | 3rd — most modern WM, but nothing for chrome |
| river / dwl | Borders only | not for this goal |

**Shell framework — ranked:**

| Framework | Fit | Verdict |
|-----------|-----|---------|
| **Quickshell** (current) | Built-in window-list (wlr-toplevel **+** sway IPC), true cascade (general canvas), tray/clock/launcher, retroism base + `NewBorder.qml` already here | **1st** — only framework doing it all in one place |
| **Astal / AGS** (GTK) | Could **inherit Chicago95's GTK CSS** (bevels for free) + native `Gtk.Menu` cascade — but **no sway window-list binding** (turnkey only on Hyprland) | 2nd — compelling *only if* WM = Hyprland |
| waybar + launcher | Great bar (`wlr/taskbar` `button.active`), but **bar-only → no true cascade** | 3rd — fails the Start cascade |
| eww | No cascade, no CSS inheritance, upstream stagnating | not recommended |

**The coupling, and the recommendation.** The two decisions interlock: **sway → Quickshell**
(Astal has no sway window-list); **Hyprland → Quickshell *or* Astal** (Astal gains CSS
inheritance + buttons via hyprbars). Since Hyprland's only real prize (buttons) is itself
compromised and adds migration + churn, and since it would *also* pull us toward a framework
rewrite to realize its benefit — the lean, low-risk, values-aligned choice is to **stay on
sway + Quickshell** and build the Win95 feel in the shell, where it's fully achievable.

> **Recommended stack: sway + Quickshell** (unchanged). Reconsider Hyprland + Astal/AGS *only* if
> clickable window buttons ever become a hard requirement that outweighs stability + migration cost.

## The three real decisions

### A. The Start menu (biggest single choice)
Our current "Start menu" is retroism's **"Your Computer"** panel (system info + 4 big buttons);
actual app-launching is a separate **fuzzy search** popup. Neither resembles Win95. Options:

- **A1 — True Win95 cascade** (what you described): a silver menu that opens upward from Start,
  **Programs ▶** fly-out submenus (built from `.desktop` entries grouped by category), 1 px dark
  border, right-arrow submenu glyphs, sunken hover, the **vertical "Windows 95" banner** down the
  left (Chicago95 ships the banner art). *Most authentic; the largest build.* **L**
- **A2 — Chicago95's actual default**: a single pane with the left banner + category list +
  search (Whisker-style). Less "classic," but it's literally what Chicago95 looks like. **M**
- **A3 — Keep retroism's info panel**, just add the banner + flag button. Cheapest; least Win95. **S**

Recommendation: **A1** if the cascade is the point of the exercise (it's the feature you called
out, and it's the real Win95 article). We can reuse the shipped banner PNG either way.

### B. Window chrome (your "header with minimize and X")
**Hard Wayland reality (research 2026-12-05):** Wayland has no server-side decorations by
default, and GTK apps always draw their own (CSD). So window chrome is inherently **split** —
the compositor decorates Qt/native windows, GTK apps decorate themselves via the GTK theme — and
the two never match pixel-for-pixel. Chicago95 ships an **xfwm4** theme, which **no Wayland WM
can read**, so the frame is hand-built in the WM config regardless. A fully authentic, clickable,
navy/beveled, icon-bearing Win95 frame on *every* window is **not attainable on Wayland by any
tiling WM.** Given that, the options:

- **B1 — sway Win95 title bars, no buttons**: `default_border normal` gives each window a **navy
  active / gray inactive title bar with white left-aligned title text** via `client.focused` /
  `client.unfocused` — the colors are *authentic* and hack-free (we already compute them; we just
  switched them off for pixel borders). Caveats: **no app icon** in the bar (a known sway gap,
  only fakeable with a glyph hack) and **flat** (no 3D bevel). **S**
- **B2 — Hyprland + hyprbars (clickable buttons)**: the **only** Wayland path to real clickable
  min/max/close. But it means **switching WM**, and hyprbars still **can't** do navy-active/
  gray-inactive color (single global `bar_color` — needs an external focus-watching script), has
  **no app icon**, **no bevel**, and **no real minimize** (special-workspace hack); plus
  plugin-ABI churn on every Hyprland release. So it buys compromised buttons at the cost of color
  authenticity + stability. **L, not recommended.**
- **B3 — keep thin borders** (today). **0**

Recommendation: **B1** — authentic Win95 *colors* on button-less title bars, zero migration;
**defer B2**. You said you'd defer the buttons, and the research shows even Hyprland's buttons
are a compromise (no navy/gray, no icon, no bevel, ongoing churn) — not worth a WM migration.

### C. The UI font
Keep **W95FA** (modern, HiDPI-clean, OFL — no licensing issue) vs switch to **MS Sans Serif** to
match Chicago95 exactly (authentic, but `micross.ttf` carries MS font licensing). Recommendation:
**keep W95FA** unless you want byte-exact fidelity.

## Suggested phasing (once triaged)

1. **Quick, high-impact wins (all S):** panel → bottom (#1,4,5,6 restyle), desktop → teal (#10),
   Win95 titlebars (#8/B1). This alone transforms the "feel" and is low-risk.
2. **The window-list (#3, M):** the signature taskbar behavior — per-window buttons, active
   sunken. Build from sway IPC (`get_tree`); Quickshell already uses the sway/i3 IPC module for
   workspaces.
3. **The Start menu (#7, your choice A1/A2/A3).**
4. **Nostalgia layer (optional):** sounds + startup chime (#15), DOS prompt (#18).
5. **Stage 6 (pre/post-session):** greeter (#16), Plymouth boot + shutdown screen (#17).

## Notes on the vendored shell (mergeability)
All of the above means **non-trivial edits to the vendored `quickshell/config/`**. Up to now we
kept edits minimal + marked. A real UX rebuild (bottom panel, tasklist, cascade) will diverge
materially from upstream retroism. Decide deliberately: either (a) keep treating it as vendored
with heavy marked overrides, or (b) **fork it in-repo** and stop tracking upstream. Recommend (b)
if we commit to #3 and #7 — at that point it's our shell, not retroism's.

## Difficulty rollup (essential · easy · hard · impossible)

- **Impossible on Wayland tiling:** a fully authentic Win95 window *frame* on every window —
  clickable buttons **and** navy/gray color **and** app icon **and** 3D bevel, matching across Qt
  and GTK apps. Wayland's CSD/SSD split forbids it. (Hyprland buys *partial* buttons only.)
- **Essential + easy (S) — the high-impact batch:** panel → bottom; desktop → teal `#008080`;
  sway navy/gray title bars (decision B1); clock placement (12 h, sunken); tray/Start restyle.
  All low-risk; together they flip the "feel" the most per unit effort.
- **Essential + medium (M):** the **window-list** (#3) — the signature taskbar behavior, built in
  Quickshell from sway IPC `get_tree` / wlr-toplevel; the sound theme (#15).
- **Essential + hard (L):** the **cascading Start menu** (#7, decision A1) — the single biggest
  build; a Quickshell fly-out from `.desktop` categories with the side-banner.
- **Nice-to-have / deferred:** window buttons (Hyprland-only, compromised — skip); DOS zsh prompt
  (#18); Stage-6 pre/post-session (greeter #16, Plymouth #17).

## Risk & sequencing (how to keep this smooth)

- **Fork the shell in-repo now.** Once we start #3/#7 we diverge hard from retroism; stop
  pretending it's vendored. Record the upstream commit we forked from, then own it.
- **Pin Quickshell to the system nixpkgs/Qt.** Its docs warn a Qt mismatch crashes the shell; if
  we ever need it newer than stable, add it as its own flake input rather than mixing channels.
- **Iterate without rebuilding.** Run `quickshell -p ./config` against the working tree in the
  live session for fast UI feedback; gate each change through `nixos-rebuild dry-build` before the
  owner activates. Keep the shell its own independently-revertible module so a bad taskbar rewrite
  can't break login.
- **Sequence for always-bootable increments:** (1) the easy batch above → switch, eyeball; (2) the
  window-list → switch; (3) the Start cascade → switch; (4) nostalgia layer; (5) Stage 6. Each
  step builds and boots on its own.
- **Single-source theming holds:** keep driving palette/font from `theme.nix` → generated data
  files the shell reads (the pattern already in `quickshell/default.nix`), so the look stays in
  one place as the shell grows.
