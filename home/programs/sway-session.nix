# Simple sway session restore (option 1): reopen the apps that were open onto
# the workspaces they were on. Processes don't survive logout/reboot on Wayland,
# so apps come back as FRESH instances — in-app state (tabs, unsaved work) is
# each app's own job. No exact tiling layout; just the right workspaces.
#
# How it works:
#   * sway-session-save   snapshots `swaymsg -t get_tree` -> "<ws>\t<app_id>\t
#                         <cwd>" lines in $XDG_STATE_HOME/sway-session/windows
#                         (cwd only for kitty, read from the shell via /proc).
#                         Skips writing an empty snapshot so a mid-teardown
#                         capture can't wipe a good one.
#   * sway-session-restore (run from sway-config `exec` at startup) relaunches
#                         all saved apps at once and, via one event listener,
#                         moves each new window to a saved workspace for its app.
#                         kitty reopens in its saved directory; self-restoring
#                         apps (browsers) launch once and reopen their own
#                         windows + tabs (see browsers.nix); everything else via
#                         its .desktop (or the app_id as a binary).
# Saves happen (a) just before logout/reboot/shutdown from the Start menu, and
# (b) on a 30s backstop timer for exits that bypass the menu (CLI, power key).
{ pkgs, lib, ... }:
let
  save = pkgs.writeShellScriptBin "sway-session-save" ''
    export PATH=${lib.makeBinPath [ pkgs.sway pkgs.jq pkgs.coreutils pkgs.procps ]}:$PATH
    set -uo pipefail

    dir="''${XDG_STATE_HOME:-$HOME/.local/state}/sway-session"
    out="$dir/windows"
    mkdir -p "$dir"

    tree="$(swaymsg -t get_tree 2>/dev/null)" || exit 0
    [ -n "$tree" ] || exit 0

    # "<ws>\t<app_id>\t<pid>" per window.
    raw="$(printf '%s' "$tree" | jq -r '
      def walk($ws):
        if .type == "workspace" then
          (if .name == "__i3_scratch" then empty
           else (.num as $n | (.nodes[]?, .floating_nodes[]?) | walk($n)) end)
        elif ((.app_id // (.window_properties?.class)) != null) then
          "\($ws)\t\(.app_id // .window_properties.class)\t\(.pid // 0)"
        else
          (.nodes[]?, .floating_nodes[]?) | walk($ws)
        end;
      walk(null) | select(startswith("null") | not)
    ')"
    [ -n "$raw" ] || exit 0  # skip-on-zero: don't clobber a good snapshot

    # Emit "<ws>\t<app_id>\t<cwd>". For kitty we capture the working directory
    # from the shell (kitty's child) via /proc, so restore can reopen there.
    tmp="$out.tmp"
    : > "$tmp"
    while IFS=$'\t' read -r ws app pid; do
      [ -n "$ws" ] && [ -n "$app" ] || continue
      cwd=""
      if [ "$app" = "kitty" ] && [ "''${pid:-0}" -gt 0 ]; then
        # kitty has several children (shell + `kitten` helpers); read the cwd
        # from the shell, which is the directory the user is actually in.
        for child in $(pgrep -P "$pid" 2>/dev/null); do
          case "$(cat "/proc/$child/comm" 2>/dev/null)" in
            zsh|bash|fish|sh|dash)
              cwd="$(readlink "/proc/$child/cwd" 2>/dev/null || true)"
              break
              ;;
          esac
        done
      fi
      printf '%s\t%s\t%s\n' "$ws" "$app" "$cwd" >> "$tmp"
    done <<< "$raw"

    if [ -s "$tmp" ]; then mv "$tmp" "$out"; else rm -f "$tmp"; fi
  '';

  restore = pkgs.writeShellScriptBin "sway-session-restore" ''
    export PATH=${lib.makeBinPath [ pkgs.sway pkgs.jq pkgs.coreutils pkgs.gtk3 pkgs.util-linux ]}:$PATH
    set -uo pipefail

    state="''${XDG_STATE_HOME:-$HOME/.local/state}/sway-session/windows"
    [ -r "$state" ] || exit 0

    # Apps that reopen their own windows from one launch (don't relaunch per
    # window). Brave is configured to resume its last session in browsers.nix;
    # we launch it once and its own restore reopens every window + tab, which the
    # listener below still places onto the saved workspaces.
    SELF_RESTORE=" brave-browser chromium chromium-browser google-chrome google-chrome-stable firefox "

    # queue: per app, the saved workspaces (for placement). entries: every saved
    # window (for launching), carrying its cwd.
    declare -A queue
    entries=()
    total=0
    while IFS=$'\t' read -r ws app cwd; do
      [ -n "''${ws:-}" ] && [ -n "''${app:-}" ] || continue
      queue["$app"]="''${queue["$app"]:-} $ws"
      entries+=("$ws"$'\t'"$app"$'\t'"''${cwd:-}")
      total=$(( total + 1 ))
    done < "$state"
    [ "$total" -gt 0 ] || exit 0

    # Attach ONE event listener BEFORE launching, so a burst of new windows is
    # never missed (a per-app re-subscribe would drop events and strand windows).
    exec {sub}< <(timeout 90 swaymsg -t subscribe -m '["window"]' 2>/dev/null \
      | jq -rc --unbuffered 'select(.change == "new") | [(.container.app_id // .container.window_properties.class // ""), (.container.pid // 0), .container.id] | @tsv' 2>/dev/null)

    # Launch everything at once (parallel). For apps we launch directly (kitty)
    # we record the launched PID -> target workspace, so each window lands on its
    # OWN workspace (the window event carries the pid). Self-restoring apps
    # (browsers) launch once and are placed first-come by app_id, since we can't
    # tie their self-opened windows to a pid; everything else likewise.
    declare -A pid2ws launched_self
    for e in "''${entries[@]}"; do
      IFS=$'\t' read -r ws app cwd <<< "$e"
      case "$SELF_RESTORE" in
        *" $app "*)
          [ -n "''${launched_self[$app]:-}" ] && continue
          launched_self["$app"]=1
          # Chromium marks the profile "Crashed" after the SIGKILL at logout and
          # then shows a restore PROMPT instead of silently restoring — which
          # defeats the RestoreOnStartup policy. Reset exit_type to Normal first
          # so Brave reopens its session with no prompt.
          if [ "$app" = "brave-browser" ]; then
            pref="$HOME/.config/BraveSoftware/Brave-Browser/Default/Preferences"
            if [ -f "$pref" ]; then
              ptmp="$(mktemp)"
              if jq '.profile.exit_type = "Normal" | .profile.exited_cleanly = true' "$pref" > "$ptmp" 2>/dev/null; then
                mv "$ptmp" "$pref"
              else
                rm -f "$ptmp"
              fi
            fi
          fi
          setsid sh -c "gtk-launch \"$app\" >/dev/null 2>&1 || exec \"$app\"" >/dev/null 2>&1 &
          ;;
        *)
          if [ "$app" = "kitty" ]; then
            if [ -n "''${cwd:-}" ]; then
              kitty --directory "$cwd" >/dev/null 2>&1 &
            else
              kitty >/dev/null 2>&1 &
            fi
            pid2ws[$!]="$ws"
            disown
          else
            setsid sh -c "gtk-launch \"$app\" >/dev/null 2>&1 || exec \"$app\"" >/dev/null 2>&1 &
          fi
          ;;
      esac
    done

    # Place each new window: by its launched PID when we tracked it (exact), else
    # first-come by app_id. An 8s idle gap ends it (covers apps that reopen fewer
    # windows than were saved).
    placed=0
    while [ "$placed" -lt "$total" ]; do
      IFS=$'\t' read -r -t 8 -u "$sub" app pid cid || break
      [ -n "''${cid:-}" ] || continue
      target=""
      if [ -n "''${pid:-}" ] && [ -n "''${pid2ws[$pid]:-}" ]; then
        target="''${pid2ws[$pid]}"
        unset "pid2ws[$pid]"
      else
        q="''${queue["$app"]:-}"
        # shellcheck disable=SC2086
        set -- $q
        if [ "$#" -gt 0 ]; then target="$1"; shift; queue["$app"]="$*"; fi
      fi
      [ -n "$target" ] || continue
      swaymsg "[con_id=$cid] move container to workspace number $target" >/dev/null 2>&1
      placed=$(( placed + 1 ))
    done
    exec {sub}<&-
  '';
in
{
  home.packages = [ save restore ];

  # Backstop snapshot for exits that bypass the Start menu (CLI reboot, power
  # key). The Start menu saves explicitly right before it exits, so this only
  # needs to be occasional.
  systemd.user.services.sway-session-save = {
    Unit = {
      Description = "Snapshot open sway windows per workspace";
      PartOf = [ "sway-session.target" ];
    };
    Service = {
      Type = "oneshot";
      ExecStart = "${save}/bin/sway-session-save";
    };
  };
  systemd.user.timers.sway-session-save = {
    Unit.Description = "Periodically snapshot open sway windows";
    Timer = {
      OnActiveSec = "1m";
      OnUnitActiveSec = "30s";
    };
    Install.WantedBy = [ "sway-session.target" ];
  };
}
