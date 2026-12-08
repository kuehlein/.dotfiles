# AGENTS.md

Canonical agent guide for this repository. `CLAUDE.md` imports this file, so Claude Code
and every other agent share one source of truth — **edit `AGENTS.md`, not `CLAUDE.md`.**
Human-facing docs live in `README.md` and `docs/`.

## Project

Personal **NixOS** configuration (flakes + home-manager) for a single host, **`t490`**
(Lenovo ThinkPad T490, Wayland). Primary user `kuehlein` (admin), plus sandboxed non-admin
per-contract users (`modules/system/contracts.nix`). The config is deliberately
**lightweight and ergonomic** — keep it lean: don't add packages, services, or abstraction
without a clear reason, and prefer modern, well-maintained, Wayland-native tools. The owner
reads this config directly, so **keep everything scannable and human-readable.**

## Entry point & layout

- `flake.nix` → `nixosConfigurations.t490`. Inputs: `nixpkgs` (nixos-unstable),
  `home-manager`, `sops-nix`, `neovim-config`.
- `configuration.nix` — base system; imports `hardware-configuration.nix`.
- `modules/{system,services,programs,packages}/*.nix` — system modules. Each is wired in
  **explicitly** in `flake.nix`'s `modules = [ … ]` list; adding a module means adding the
  file *and* that line.
- `home/{common,personal,work}.nix` + `home/programs/*` + `home/packages/*` — home-manager.
  `common.nix` is the neutral shared base; `personal.nix` (kuehlein) and `work.nix`
  (per-contract) import it. A new home module → add the file *and* import it in
  `home/common.nix`.
- `home/programs/sway-config` — raw Sway config (plain text, read via `builtins.readFile`
  by `home/programs/sway.nix`; **not** Nix).
- `home/programs/quickshell/config/` — the QML taskbar / start menu / app launcher,
  **forked** from linux-retroism by diinki (see `home/programs/quickshell/FORK.md`). We've
  diverged structurally (Chicago95 taskbar) and no longer track upstream — edit freely;
  `[nixos fork]` / `LOCAL FORK` markers flag where we differ from upstream.
- `theme.nix` — design tokens; the single source for sway/kitty/gtk/Quickshell theming (Win95
  palette; the flip is complete in-tree, pending the owner's `switch` — see `docs/ROADMAP.md`).
- `secrets/` — sops-nix encrypted. `assets/` — wallpapers. `docs/` — SETUP / SECRETS /
  REFERENCE / TROUBLESHOOTING / MAINTENANCE / ROADMAP / AUDIT / CHICAGO95-UX.

## Validate your changes (before handing back)

Agents **cannot** activate the system — `switch` / `boot` / `test` need root and mutate the
live machine; **leave those to the owner.** Validate without activating (no sudo):

- **Quick eval smoke test** (fast; proves the flake + config evaluate):
  `nix eval /etc/nixos#nixosConfigurations.t490.config.system.stateVersion`
- **Fast build check** (catches eval/type errors):
  `nixos-rebuild dry-build --flake /etc/nixos#t490`
- **Full closure build, no activation** (catches build errors; drops a gitignored `result`
  symlink): `nixos-rebuild build --flake /etc/nixos#t490`
- Owner applies changes with: `sudo nixos-rebuild switch --flake /etc/nixos#t490`
- Update inputs: `nix flake update` (all) or `nix flake update neovim-config` (one input).

## Conventions

- Nix: 2-space indent, `{ pkgs, ... }:` headers, one concern per file, grouped attrsets —
  **match the surrounding file.**
- **No formatter is configured.** Don't reformat existing files wholesale. (If one is ever
  adopted, prefer `nixfmt-rfc-style` or `alejandra`.)
- `nixpkgs` tracks **nixos-unstable**; unfree packages are **denied except** an explicit
  allowlist in `flake.nix` (currently just `claude-code`).

## Critical gotchas (these will bite)

- **Never run `git` or edit repo files under `sudo`.** `sudo nixos-rebuild` is fine, but
  editing as root leaves **root-owned files** that later break git with `Permission denied`
  on `.git/logs/…`. Always edit as `kuehlein`. If you find root-owned files under `.git/` or
  the working tree, fix with `sudo chown -R kuehlein:users <path>`.
- **Secrets are encrypted; agents can't decrypt them.** `secrets/secrets.yaml` is sops/age,
  and the age key is **derived from `/etc/ssh/ssh_host_ed25519_key`** (see `.sops.yaml` and
  `modules/system/secrets.nix`). Never write plaintext secrets into the repo. If the machine
  is ever reinstalled, that host key **must be preserved** or every secret becomes
  permanently undecryptable. Per-user age keys (`~/.config/sops/age/keys.txt` for each user)
  are **separate and not derivable** — back those up too (see `docs/SECRETS.md`).
- **`hardware-configuration.nix` is generated** by `nixos-generate-config` — don't hand-edit;
  regenerate it instead.
- **Work in progress:** there is **no disk encryption yet**. The Chicago95 / Win95 theming flip
  is **complete in-tree** (pending the owner's `switch`); `theme.nix` is the single-source token
  model. Read `docs/ROADMAP.md` before touching theming, boot, or disk configuration.
- **Replicating Chicago95 — use the real source, not memory.** When matching Chicago95's look
  (icons, spacing, colours, geometry), **cross-reference and measure/extract from the actual
  artifacts** instead of recreating from memory: the installed Chicago95 icon theme
  (`/etc/profiles/per-user/kuehlein/share/icons/Chicago95` — search by name, then render
  candidates with a throwaway `qs -p <dir>` and compare by screenshot), real Chicago95
  screenshots, `theme.nix`, and existing in-repo assets. Hand-drawing icons or eyeballing
  spacing from memory has repeatedly been wrong and cost iterations — **look it up and measure.**

## Safety / boundaries

- **Don't commit or push unless asked.** When committing, this repo uses the owner's GitHub
  noreply identity (`home/personal.nix`).
- Never commit `secrets/` plaintext, `.claude/settings.local.json`, `CLAUDE.local.md`, or
  `result*` build symlinks (see `.gitignore`).
- Outward-facing or hard-to-reverse actions — `nixos-rebuild switch`, `git push`, disk
  operations — are the **owner's to run**. Propose them; don't execute them.
