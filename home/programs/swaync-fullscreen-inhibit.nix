# Silence swaync popups while any window is fullscreen (a presenterm talk, a
# video). A tiny daemon subscribes to sway's window events and adds/removes ONE
# swaync inhibitor named "fullscreen" (an inhibitor suppresses popups but still
# files them in the control center; Critical still bypasses).
#
# Design notes (why it's shaped this way):
#   * Reconciles from `swaymsg -t get_tree` on each relevant event rather than
#     trusting the event payload — so multiple / floating / scratchpad fullscreen
#     windows all resolve correctly, and it SELF-HEALS if swaync restarts.
#   * `swaync-client -Ia` dedups by id and `-Ir` on a missing id is a no-op, so
#     the reconcile is idempotent — a plain on/off flag, no bookkeeping.
#   * Only wakes on events that can change fullscreen presence (new/close/
#     fullscreen_mode/move/floating); the noisy title/focus/mark changes are
#     filtered out by jq so we don't re-query the tree on every keystroke.
#   * Restart=always: a sway reload/exit ends the subscribe stream as a CLEAN EOF
#     (exit 0), so Restart=on-failure would NOT bring it back.
#   * ExecStopPost + a clear-on-start drop any inhibitor stranded by a crash, so
#     a dead daemon can never leave notifications permanently silenced.
{ pkgs, lib, ... }:
let
  swaync = pkgs.swaynotificationcenter;
  inhibit = pkgs.writeShellScriptBin "swaync-fullscreen-inhibit" ''
    export PATH=${lib.makeBinPath [ pkgs.sway pkgs.jq swaync ]}:$PATH
    set -u
    id="fullscreen"

    any_fullscreen() {
      swaymsg -t get_tree 2>/dev/null | jq -e '
        [ .. | objects
          | select((.type? == "con" or .type? == "floating_con")
                   and .pid != null
                   and ((.fullscreen_mode // 0) > 0)) ] | length > 0' >/dev/null
    }

    cur=""
    reconcile() {
      if any_fullscreen; then want=on; else want=off; fi
      [ "$want" = "$cur" ] && return
      cur="$want"
      if [ "$want" = on ]; then swaync-client -sw -Ia "$id" >/dev/null 2>&1
      else                      swaync-client -sw -Ir "$id" >/dev/null 2>&1; fi
    }

    swaync-client -sw -Ir "$id" >/dev/null 2>&1   # clear any stranded inhibitor
    reconcile                                     # sync to the current tree

    swaymsg -t subscribe -m '["window"]' \
      | jq --unbuffered -c 'select(.change | IN("new","close","fullscreen_mode","move","floating"))' \
      | while read -r _; do reconcile; done
  '';
in {
  home.packages = [ inhibit ];

  systemd.user.services.swaync-fullscreen-inhibit = {
    Unit = {
      Description = "Inhibit swaync popups while a window is fullscreen";
      PartOf = [ "sway-session.target" ];
      After = [ "sway-session.target" ];
    };
    Service = {
      ExecStart = "${inhibit}/bin/swaync-fullscreen-inhibit";
      Restart = "always";
      RestartSec = 1;
      ExecStopPost = "${swaync}/bin/swaync-client -sw -Ir fullscreen";
    };
    Install.WantedBy = [ "sway-session.target" ];
  };
}
