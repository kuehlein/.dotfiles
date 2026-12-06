# Simple sway session restore (option 1): reopen the apps that were open onto
# the workspaces they were on. Processes don't survive logout/reboot on Wayland,
# so apps come back as FRESH instances — in-app state (tabs, unsaved work) is
# each app's own job. No exact tiling layout; just the right workspaces.
#
# How it works:
#   * sway-session-save   snapshots `swaymsg -t get_tree` -> "<ws>\t<app_id>"
#                         lines in $XDG_STATE_HOME/sway-session/windows. Skips
#                         writing an empty snapshot so a mid-teardown capture
#                         can't wipe a good one.
#   * sway-session-restore (run from sway-config `exec` at startup) relaunches
#                         all saved apps at once (gtk-launch by desktop id, else
#                         the app_id as a binary) and, via one event listener,
#                         moves each new window to a saved workspace for its app.
# Saves happen (a) just before logout/reboot/shutdown from the Start menu, and
# (b) on a 30s backstop timer for exits that bypass the menu (CLI, power key).
{ pkgs, lib, ... }:
let
  save = pkgs.writeShellScriptBin "sway-session-save" ''
    export PATH=${lib.makeBinPath [ pkgs.sway pkgs.jq pkgs.coreutils ]}:$PATH
    set -uo pipefail

    dir="''${XDG_STATE_HOME:-$HOME/.local/state}/sway-session"
    out="$dir/windows"
    mkdir -p "$dir"

    tree="$(swaymsg -t get_tree 2>/dev/null)" || exit 0
    [ -n "$tree" ] || exit 0

    lines="$(printf '%s' "$tree" | jq -r '
      def walk($ws):
        if .type == "workspace" then
          (if .name == "__i3_scratch" then empty
           else (.num as $n | (.nodes[]?, .floating_nodes[]?) | walk($n)) end)
        elif ((.app_id // (.window_properties?.class)) != null) then
          "\($ws)\t\(.app_id // .window_properties.class)"
        else
          (.nodes[]?, .floating_nodes[]?) | walk($ws)
        end;
      walk(null) | select(startswith("null") | not)
    ')"

    # skip-on-zero: never clobber a good snapshot with an empty one.
    [ -n "$lines" ] || exit 0
    printf '%s\n' "$lines" > "$out.tmp" && mv "$out.tmp" "$out"
  '';

  restore = pkgs.writeShellScriptBin "sway-session-restore" ''
    export PATH=${lib.makeBinPath [ pkgs.sway pkgs.jq pkgs.coreutils pkgs.gtk3 pkgs.util-linux ]}:$PATH
    set -uo pipefail

    state="''${XDG_STATE_HOME:-$HOME/.local/state}/sway-session/windows"
    [ -r "$state" ] || exit 0

    # Build, per app, a queue of target workspaces + a launch count.
    declare -A queue cnt
    total=0
    while IFS=$'\t' read -r ws app; do
      [ -n "''${ws:-}" ] && [ -n "''${app:-}" ] || continue
      queue["$app"]="''${queue["$app"]:-} $ws"
      cnt["$app"]=$(( ''${cnt["$app"]:-0} + 1 ))
      total=$(( total + 1 ))
    done < "$state"
    [ "$total" -gt 0 ] || exit 0

    # Attach ONE event listener BEFORE launching, so a burst of new windows is
    # never missed (the per-app re-subscribe was the bug that left windows on
    # the wrong workspace).
    exec {sub}< <(timeout 90 swaymsg -t subscribe -m '["window"]' 2>/dev/null \
      | jq -rc --unbuffered 'select(.change == "new") | [(.container.app_id // .container.window_properties.class // ""), .container.id] | @tsv' 2>/dev/null)

    # Launch everything at once (parallel), prefer the .desktop entry, else the
    # app_id as a binary.
    for app in "''${!cnt[@]}"; do
      i=0
      while [ "$i" -lt "''${cnt[$app]}" ]; do
        setsid sh -c "gtk-launch \"$app\" >/dev/null 2>&1 || exec \"$app\"" >/dev/null 2>&1 &
        i=$(( i + 1 ))
      done
    done

    # Move each new window to the next saved workspace for its app. Windows of
    # the same app are interchangeable, so match by app_id (handles e.g. several
    # terminals across different workspaces). An 8s idle gap ends it (covers
    # single-instance apps that can't reopen a 2nd window, e.g. browsers).
    placed=0
    while [ "$placed" -lt "$total" ]; do
      IFS=$'\t' read -r -t 8 -u "$sub" app cid || break
      [ -n "''${app:-}" ] && [ -n "''${cid:-}" ] || continue
      q="''${queue["$app"]:-}"
      # shellcheck disable=SC2086
      set -- $q
      [ "$#" -gt 0 ] || continue
      ws="$1"; shift
      queue["$app"]="$*"
      swaymsg "[con_id=$cid] move container to workspace number $ws" >/dev/null 2>&1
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
