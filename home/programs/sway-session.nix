# Simple sway session restore (option 1): reopen the apps that were open onto
# the workspaces they were on. Processes don't survive logout/reboot on Wayland,
# so apps come back as FRESH instances — in-app state (tabs, unsaved work) is
# each app's own job. No exact tiling layout; just the right workspaces.
#
# How it works:
#   * sway-session-save   snapshots `swaymsg -t get_tree` -> "<ws>\t<app_id>\t
#                         <cwd>\t<prog>\t<title>" lines in the state dir (cwd and
#                         prog only for kitty, read from the shell/editor via
#                         /proc). Skips writing an empty snapshot so a mid-teardown
#                         capture can't wipe a good one.
#   * sway-session-restore (run from sway-config `exec` at startup) relaunches
#                         all saved apps at once and, via one event listener,
#                         moves each new window to a saved workspace for its app.
#                         kitty reopens in its saved directory (and relaunches
#                         nvim when it was running — its own per-dir session then
#                         restores buffers/splits, see neovim-config); self-
#                         restoring apps (browsers) launch once and reopen their
#                         own windows + tabs (see browsers.nix); everything else
#                         via its .desktop (or the app_id as a binary).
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

    # "<ws>\t<app_id>\t<pid>\t<title>" per window.
    raw="$(printf '%s' "$tree" | jq -r '
      def walk($ws):
        if .type == "workspace" then
          (if .name == "__i3_scratch" then empty
           else (.num as $n | (.nodes[]?, .floating_nodes[]?) | walk($n)) end)
        elif ((.app_id // (.window_properties?.class)) != null) then
          "\($ws)\t\(.app_id // .window_properties.class)\t\(.pid // 0)\t\(.name // "")"
        else
          (.nodes[]?, .floating_nodes[]?) | walk($ws)
        end;
      walk(null) | select(startswith("null") | not)
    ')"
    [ -n "$raw" ] || exit 0  # skip-on-zero: don't clobber a good snapshot

    # Emit "<ws>\t<app_id>\t<cwd>\t<prog>\t<title>". For kitty we capture the
    # working directory from the shell (kitty's child) via /proc so restore can
    # reopen there, and note when an editor (nvim) is running in it so restore
    # can relaunch it (its own per-dir session then restores buffers/splits).
    # The title is kept for browsers (matched back to their workspace).
    # Unique temp per run + atomic same-dir rename: the Start-menu save (the binary)
    # and the 30s backstop (the systemd unit) are uncoordinated, so a fixed temp path
    # could let one truncate the other's partial write at the logout save.
    tmp="$(mktemp "$dir/windows.XXXXXX")"
    trap 'rm -f "$tmp"' EXIT  # no orphan temp if we're killed mid-write
    # Brave is matched back to its workspace by window title at restore. A Brave
    # window with no title yet is mid-load (typically just after its OWN session
    # restore on the previous boot): snapshotting it would store a blank,
    # unmatchable title. Track that so the guard below refuses to overwrite a good
    # snapshot with one taken before Brave settled — the race that was blanking
    # titles and scrambling Brave placement on restore.
    brave_unready=0
    brave_titles=""
    while IFS=$'\t' read -r ws app pid title; do
      [ -n "$ws" ] && [ -n "$app" ] || continue
      if [ "$app" = "brave-browser" ]; then
        brave_titles="$brave_titles|''${title:-}"
        # Blank OR all-whitespace => the window hasn't settled (mid session-restore,
        # or being torn down at reboot). Its title can't be matched on restore, so
        # flag the snapshot and let the guard below keep the prior good one.
        [[ "''${title:-}" =~ ^[[:space:]]*$ ]] && brave_unready=1
      fi
      cwd=""; prog=""
      if [ "$app" = "kitty" ] && [ "''${pid:-0}" -gt 0 ]; then
        # kitty has several children (shell + `kitten` helpers); read the cwd
        # from the shell, which is the directory the user is actually in.
        for child in $(pgrep -P "$pid" 2>/dev/null); do
          case "$(cat "/proc/$child/comm" 2>/dev/null)" in
            zsh|bash|fish|sh|dash)
              cwd="$(readlink "/proc/$child/cwd" 2>/dev/null || true)"
              # Editor running in that shell? Record it so restore relaunches it,
              # and prefer its own cwd (where its session is keyed) over the shell's.
              for gchild in $(pgrep -P "$child" 2>/dev/null); do
                case "$(cat "/proc/$gchild/comm" 2>/dev/null)" in
                  nvim|neovim)
                    prog="nvim"
                    gcwd="$(readlink "/proc/$gchild/cwd" 2>/dev/null || true)"
                    [ -n "$gcwd" ] && cwd="$gcwd"
                    break
                    ;;
                esac
              done
              break
              ;;
          esac
        done
      fi
      printf '%s\t%s\t%s\t%s\t%s\n' "$ws" "$app" "$cwd" "$prog" "''${title:-}" >> "$tmp"
    done <<< "$raw"

    # Skip-on-zero (above) stops an empty snapshot from clobbering a good one;
    # this adds: don't let a snapshot taken while a Brave window has no title yet
    # overwrite a good one either. Either way a prior good snapshot survives, and
    # the 30s backstop takes a clean one moments later once Brave has settled.
    # Diagnostic log (bounded): one line per run recording the decision and the
    # Brave titles seen, so a post-reboot read of save.log shows exactly what the
    # last pre-reboot snapshot captured. Trimmed to the most recent lines.
    log="$dir/save.log"
    ts="$(date '+%F %T')"
    if [ ! -s "$tmp" ]; then
      rm -f "$tmp"
      printf '%s SKIP empty-snapshot\n' "$ts" >> "$log"
    elif [ "$brave_unready" = "1" ] && [ -s "$out" ]; then
      rm -f "$tmp"
      printf '%s SKIP brave-unready titles=%s\n' "$ts" "$brave_titles" >> "$log"
    else
      mv "$tmp" "$out"
      printf '%s WROTE brave=%s\n' "$ts" "$brave_titles" >> "$log"
    fi
    if [ -f "$log" ]; then tail -n 200 "$log" > "$log.t" 2>/dev/null && mv "$log.t" "$log" || rm -f "$log.t"; fi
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

    # queue: per app, the saved workspaces (first-come placement for generic
    # apps). entries: every saved window (for launching), carrying its cwd.
    # braveWanted: "<title>\t<ws>" per saved Brave window, matched back by title
    # after Brave self-restores (it reopens windows in its own order).
    declare -A queue
    entries=()
    braveWanted=()
    total=0
    # Split each line on TAB by hand rather than `IFS=$'\t' read`: tab is an
    # IFS-whitespace character, so read collapses the empty cwd field of a Brave
    # line ("<ws>\t<app>\t\t<title>") into a single delimiter — the title then
    # lands in cwd and the real title is lost. That silently blanked every Brave
    # title and sent restore to random first-come placement (the whole shuffle).
    while IFS= read -r line; do
      [ -n "$line" ] || continue
      ws="''${line%%$'\t'*}";   line="''${line#*$'\t'}"
      app="''${line%%$'\t'*}";  line="''${line#*$'\t'}"
      cwd="''${line%%$'\t'*}";  line="''${line#*$'\t'}"
      prog="''${line%%$'\t'*}"; title="''${line#*$'\t'}"
      [ -n "''${ws:-}" ] && [ -n "''${app:-}" ] || continue
      entries+=("$ws"$'\t'"$app"$'\t'"''${cwd:-}"$'\t'"''${prog:-}")
      total=$(( total + 1 ))
      queue["$app"]="''${queue["$app"]:-} $ws"
      case "$SELF_RESTORE" in
        *" $app "*)
          [ "$app" = "brave-browser" ] && braveWanted+=("''${title:-}"$'\t'"$ws")
          ;;
      esac
    done < "$state"
    [ "$total" -gt 0 ] || exit 0

    # Wait for the Quickshell taskbar to reserve its bottom exclusive zone before
    # launching/placing anything — otherwise windows map at full height and then
    # visibly reflow ("jump") once the bar appears. Detect it from the focused
    # workspace rect: the bar shrinks the usable area from the bottom, so
    # output.height - (ws.y + ws.height) rises from ~a gap (no bar) to gap + ~35
    # (bar). Poll up to ~8s, then proceed regardless.
    wait_for_bar() {
      local deadline=$(( SECONDS + 8 )) oh wy wh
      while [ "$SECONDS" -lt "$deadline" ]; do
        oh="$(swaymsg -t get_outputs 2>/dev/null | jq -r 'map(select(.focused))|.[0].rect.height // empty' 2>/dev/null)"
        read -r wy wh <<< "$(swaymsg -t get_workspaces 2>/dev/null | jq -r 'map(select(.focused))|.[0].rect|"\(.y) \(.height)"' 2>/dev/null)"
        [ -n "''${oh:-}" ] && [ -n "''${wh:-}" ] && [ "$(( oh - wy - wh ))" -ge 30 ] && return 0
        sleep 0.2
      done
    }
    wait_for_bar

    # Attach ONE event listener BEFORE launching, so a burst of new windows is
    # never missed (a per-app re-subscribe would drop events and strand windows).
    exec {sub}< <(timeout 90 swaymsg -t subscribe -m '["window"]' 2>/dev/null \
      | jq -rc --unbuffered 'select(.change == "new") | [(.container.app_id // .container.window_properties.class // ""), (.container.pid // 0), .container.id] | @tsv' 2>/dev/null)

    # Hide the restore "flash": a new window normally maps on the *current*
    # workspace and we move it afterwards, so it's briefly visible in the wrong
    # place. Install a temporary rule that drops every app we're about to restore
    # onto an off-screen holding workspace at map time (before it's drawn); the
    # passes below then move each to its real workspace, all off the focused one.
    # The rules are torn down by the `teardown` EXIT trap installed just below.
    HOLD=99
    for app in "''${!queue[@]}"; do
      swaymsg "for_window [app_id=\"$app\"] move container to workspace number $HOLD" >/dev/null 2>&1
    done

    # Always tear the hold rules down — even on an early/killed exit, which would
    # otherwise leave every app opening invisibly on ws $HOLD. Sweep anything
    # stranded on $HOLD onto a real workspace, then `swaymsg reload` drops the
    # runtime rules (sway has no per-rule removal) and restarts the exec_always bar
    # (a brief blink). Run from an EXIT trap so it fires on every exit path.
    teardown() {
      mapfile -t stray < <(swaymsg -t get_tree 2>/dev/null | jq -rc --argjson n "$HOLD" \
        '.. | objects | select(.type == "workspace" and .num == $n)
           | recurse(.nodes[]?, .floating_nodes[]?)
           | select((.app_id // .window_properties.class // "") != "") | .id' 2>/dev/null)
      for cid in "''${stray[@]}"; do
        swaymsg "[con_id=$cid] move container to workspace number 1" >/dev/null 2>&1
      done
      swaymsg reload >/dev/null 2>&1 || true
    }
    trap teardown EXIT

    # Launch a generic app detached: prefer its .desktop (gtk-launch), else exec
    # the app_id as a binary. Used for self-restoring browsers and non-kitty apps.
    launch_app() {
      setsid sh -c "gtk-launch \"$1\" >/dev/null 2>&1 || exec \"$1\"" >/dev/null 2>&1 &
    }

    # Launch everything at once (parallel). For apps we launch directly (kitty)
    # we record the launched PID -> target workspace, so each window lands on its
    # OWN workspace (the window event carries the pid). Self-restoring apps
    # (browsers) launch once and are placed first-come by app_id, since we can't
    # tie their self-opened windows to a pid; everything else likewise.
    declare -A pid2ws launched_self
    for e in "''${entries[@]}"; do
      ws="''${e%%$'\t'*}";    rest="''${e#*$'\t'}"
      app="''${rest%%$'\t'*}"; rest="''${rest#*$'\t'}"
      cwd="''${rest%%$'\t'*}"; prog="''${rest#*$'\t'}"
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
          launch_app "$app"
          ;;
        *)
          if [ "$app" = "kitty" ]; then
            if [ "''${prog:-}" = "nvim" ]; then
              # Reopen nvim in its directory; persistence.nvim auto-loads that
              # dir's session (buffers/splits/tabs/folds — see neovim-config).
              # Drop back to the login shell when nvim is quit, as a normal
              # terminal would. kitty keeps app_id=kitty, so flash-hold and
              # PID placement below still apply.
              kitty --directory "''${cwd:-$HOME}" sh -c 'nvim; exec "''${SHELL:-zsh}"' >/dev/null 2>&1 &
            elif [ -n "''${cwd:-}" ]; then
              kitty --directory "$cwd" >/dev/null 2>&1 &
            else
              kitty >/dev/null 2>&1 &
            fi
            pid2ws[$!]="$ws"
            disown
          else
            launch_app "$app"
          fi
          ;;
      esac
    done

    # Place each window as it appears (so they leave the current workspace fast):
    # by launched PID when we tracked it (exact, kitty), else first-come by
    # app_id. Brave is placed first-come here too, then corrected by title in the
    # pass below. The loop ends once all are placed, or after an 8s idle gap.
    placed=0
    while [ "$placed" -lt "$total" ]; do
      # Hand-split on tab (not `IFS=$'\t' read`): an event with an empty leading
      # app_id field would otherwise collapse and shift pid/cid (same trap as the
      # saved-file parser above).
      IFS= read -r -t 8 -u "$sub" line || break
      app="''${line%%$'\t'*}";  rest="''${line#*$'\t'}"
      pid="''${rest%%$'\t'*}";  cid="''${rest#*$'\t'}"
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

    # Brave title pass: Brave self-restores its windows in an arbitrary order, so
    # match each reopened window to its saved workspace by the active tab's title
    # (exact), then place any leftovers first-come. Wait for the windows to
    # appear and their restored titles to settle first.
    if [ "''${#braveWanted[@]}" -gt 0 ]; then
      log="''${XDG_STATE_HOME:-$HOME/.local/state}/sway-session/restore.log"
      { echo "[restore $(date '+%F %T')] want:"; printf '  %s\n' "''${braveWanted[@]}"; } >> "$log" 2>/dev/null

      # Brave reopens its windows in an arbitrary order and their titles load
      # over a second or two, so retry: each round, move any Brave window whose
      # title matches a still-unplaced saved window to that window's workspace.
      # Keep going (up to ~15s) until all are placed or no more titles appear.
      # Windows whose title never matches (changed since save) keep their
      # first-come workspace from the loop above.
      # usedWin persists ACROSS rounds: once a live window is placed it must not be
      # re-grabbed (and double-moved) by another saved entry with the same title in a
      # later round — resetting it per round caused exactly that.
      declare -A usedWin
      remaining=( "''${braveWanted[@]}" )
      deadline=$(( SECONDS + 15 ))
      while [ "''${#remaining[@]}" -gt 0 ] && [ "$SECONDS" -lt "$deadline" ]; do
        mapfile -t bwins < <(swaymsg -t get_tree 2>/dev/null | jq -rc '.. | objects | select((.app_id // "") == "brave-browser") | [.id, (.name // "")] | @tsv' 2>/dev/null)
        next=()
        for w in "''${remaining[@]}"; do
          wtitle="''${w%$'\t'*}"; wws="''${w##*$'\t'}"
          hit=""
          for row in "''${bwins[@]}"; do
            cid="''${row%%$'\t'*}"; ctitle="''${row#*$'\t'}"
            if [ -z "''${usedWin[$cid]:-}" ] && [ "$ctitle" = "$wtitle" ]; then
              usedWin["$cid"]=1; hit="$cid"
              swaymsg "[con_id=$cid] move container to workspace number $wws" >/dev/null 2>&1
              echo "  round: id=$cid -> ws $wws  \"$ctitle\"" >> "$log" 2>/dev/null
              break
            fi
          done
          [ -z "$hit" ] && next+=("$w")
        done
        remaining=( "''${next[@]}" )
        [ "''${#remaining[@]}" -gt 0 ] && sleep 0.5
      done
      if [ "''${#remaining[@]}" -gt 0 ]; then
        { echo "  unmatched after 15s (kept first-come):"; printf '    %s\n' "''${remaining[@]}"
          echo "  live titles were:"; printf '    %s\n' "''${bwins[@]}"; } >> "$log" 2>/dev/null
      fi

      # Within-workspace order: Brave self-restores its windows in an arbitrary
      # order, so two that share a workspace can come back swapped left-to-right.
      # braveWanted is in saved (tree, left-to-right) order, so for each workspace
      # holding more than one Brave window, sort the live windows to match using
      # `swap container with`, which exchanges two containers' positions exactly
      # (no fragile layout reconstruction).
      declare -A desiredByWs
      for w in "''${braveWanted[@]}"; do
        wt="''${w%$'\t'*}"; ww="''${w##*$'\t'}"
        desiredByWs["$ww"]="''${desiredByWs["$ww"]:-}$wt"$'\n'
      done
      for ww in "''${!desiredByWs[@]}"; do
        mapfile -t want < <(printf '%s' "''${desiredByWs[$ww]}")
        [ "''${#want[@]}" -gt 1 ] || continue   # single-window workspaces are already ordered
        mapfile -t live < <(swaymsg -t get_tree 2>/dev/null | jq -rc --argjson n "$ww" \
          '.. | objects | select(.type == "workspace" and .num == $n)
             | [recurse(.nodes[]?, .floating_nodes[]?) | select((.app_id // "") == "brave-browser") | [.id, (.name // "")]]
             | .[] | @tsv' 2>/dev/null)
        n=''${#live[@]}
        for (( i=0; i < ''${#want[@]} && i < n; i++ )); do
          [ "''${live[i]#*$'\t'}" = "''${want[i]}" ] && continue
          for (( j=i+1; j < n; j++ )); do
            if [ "''${live[j]#*$'\t'}" = "''${want[i]}" ]; then
              swaymsg "[con_id=''${live[i]%%$'\t'*}] swap container with con_id ''${live[j]%%$'\t'*}" >/dev/null 2>&1
              t="''${live[i]}"; live[i]="''${live[j]}"; live[j]="$t"
              break
            fi
          done
        done
      done

      # Keep restore.log bounded (it is appended every login that has Brave windows).
      [ -f "$log" ] && { tail -n 200 "$log" > "$log.t" 2>/dev/null && mv "$log.t" "$log" || rm -f "$log.t"; }
    fi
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
