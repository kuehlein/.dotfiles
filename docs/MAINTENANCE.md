# NixOS Configuration Maintenance Notes

This document tracks maintenance considerations for third-party packages and forks used in this configuration.

---

## SwayFX (Window Manager Fork)

**Package:** `swayfx`
**Upstream:** https://github.com/WillPower3309/swayfx
**Status as of May 2026:** Active maintenance

### Why We Use It
SwayFX is a fork of Sway that adds visual effects (shadows, rounded corners, blur). It's a drop-in replacement that uses the exact same configuration file as Sway. NOTE: the Chicago95 / Win95 migration (see `docs/ROADMAP.md`) will flatten these effects for the Win95 look — at which point reverting to vanilla Sway is worth reconsidering.

### Maintenance Risk Assessment
- **Risk Level:** Low-Medium
- **Primary Maintainer:** WillPower3309
- **Community:** 2,244 stars, 104 forks (as of May 2026)
- **Recent Activity:** Last commit April 2026, actively maintained
- **Package Availability:** Maintained in nixpkgs

### Exit Strategy
If SwayFX becomes unmaintained or problematic:

1. **Switch back to Sway** (one-line change in flake.nix):
   ```nix
   # In modules/programs/sway.nix or similar
   # Change: programs.sway.package = pkgs.swayfx;
   # To:     programs.sway.package = pkgs.sway;
   ```

2. **Remove SwayFX-specific config** from `home/programs/sway-config`:
   ```bash
   # Remove these lines:
   shadows enable
   shadow_offset 4 4
   shadow_color #000000
   shadow_blur_radius 1
   # (and any other SwayFX-only options)
   ```

3. **Rebuild:**
   ```bash
   sudo nixos-rebuild switch --flake "/etc/nixos#t490"
   ```

4. **Restart Sway:** Log out and back in, or press `Super+Shift+C`

### What to Monitor
- Check GitHub activity quarterly: https://github.com/WillPower3309/swayfx/commits/main
- Watch for nixpkgs issues: `nix search nixpkgs swayfx` should still work
- If Sway makes breaking changes upstream, SwayFX may lag behind

### Alternative Options
If SwayFX is abandoned:
- **Hyprland** - Another Wayland compositor with effects (heavier, different config)
- **Regular Sway** - No effects, but rock-solid and upstream-maintained
- **Wayfire** - Compiz-like effects, different paradigm

---

## Future Maintenance Items

### Quickshell (taskbar / start menu / launcher)
- **Status:** Active (check https://github.com/outfoxxed/quickshell). Our config is vendored
  from the linux-retroism project (diinki) under `home/programs/quickshell/config/`.
- **Risk:** Low (QML-based). The vendored config is being re-skinned to Chicago95 in the
  migration; keep local edits minimal/marked so upstream stays mergeable.

### Chicago95 theme (GTK / icons / cursor) + W95FA font
- Packaged via Nix — no more `~/.local` hand-installs. `pkgs.chicago95` provides the GTK +
  icon theme; in-repo derivations `home/packages/w95fa.nix` (W95FA UI font) and
  `home/packages/chicago95-cursors.nix` (cursors lifted from the Chicago95 source) fill the
  gaps. `home/programs/gtk.nix` wires them, reading theme/icon/cursor names from `theme.nix`.

---

## Maintenance Schedule

### Quarterly (every 3 months)
- [ ] Check SwayFX GitHub for recent commits
- [ ] Verify nixpkgs still includes swayfx: `nix search nixpkgs swayfx`
- [ ] Review open issues for critical bugs

### After Major NixOS Updates
- [ ] Test SwayFX still builds and runs
- [ ] Check for Sway version compatibility issues
- [ ] Verify all effects still work (shadows, corners, etc.)

### Annual Review
- [ ] Reassess SwayFX maintenance status
- [ ] Consider alternatives if maintenance has stalled
- [ ] Update this document with current status

---

## Last Updated
**Date:** December 5, 2026
**Reviewer:** kuehlein
**Status:** Active; mid Chicago95 migration (see `docs/ROADMAP.md` + `docs/AUDIT.md`)
