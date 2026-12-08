# fcitx5 input methods for kuehlein: US keyboard + Chinese (Pinyin) + Korean
# (Hangul). The engines ship via i18n.inputMethod.fcitx5.addons in
# modules/system/packages.nix (fcitx5-chinese-addons, fcitx5-hangul).
#
# Switch at runtime with the fcitx5 hotkey (Ctrl+Space toggles the last-used
# method; Super+Space enumerates all three) or the taskbar language indicator's
# menu. The DefaultIM in the profile only decides which one is active at login.
#
# We SEED the profile with the three methods only if it doesn't already list
# them, so we never clobber the user's own fcitx5 changes (default method,
# order, per-program state) on a later `switch`. The profile stays a normal
# writable file that fcitx5 and fcitx5-configtool own. Takes effect on the next
# relogin (or `fcitx5 -r`).
#
# We also force Behavior/ShareInputState=All (one global input method, not
# per-window), so the taskbar language indicator can read + switch the method
# reliably — without it the method is per-window and the bar always sees
# keyboard-us.
{ lib, pkgs, ... }:
let
  profileFile = builtins.toFile "fcitx5-profile" ''
    [Groups/0]
    Name=Default
    Default Layout=us
    DefaultIM=keyboard-us

    [Groups/0/Items/0]
    Name=keyboard-us
    Layout=

    [Groups/0/Items/1]
    Name=pinyin
    Layout=

    [Groups/0/Items/2]
    Name=hangul
    Layout=

    [GroupOrder]
    0=Default
  '';
in {
  home.activation.fcitx5Profile = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    run mkdir -p "$HOME/.config/fcitx5"
    if ! ${pkgs.gnugrep}/bin/grep -q '^Name=pinyin' "$HOME/.config/fcitx5/profile" 2>/dev/null; then
      run cp -f ${profileFile} "$HOME/.config/fcitx5/profile"
      run chmod 0644 "$HOME/.config/fcitx5/profile"
    fi

    cfg="$HOME/.config/fcitx5/config"
    if ! ${pkgs.gnugrep}/bin/grep -q '^ShareInputState=All' "$cfg" 2>/dev/null; then
      if ${pkgs.gnugrep}/bin/grep -q '^ShareInputState=' "$cfg" 2>/dev/null; then
        run ${pkgs.gnused}/bin/sed -i 's/^ShareInputState=.*/ShareInputState=All/' "$cfg"
      elif ${pkgs.gnugrep}/bin/grep -q '^\[Behavior\]' "$cfg" 2>/dev/null; then
        run ${pkgs.gnused}/bin/sed -i '/^\[Behavior\]/a ShareInputState=All' "$cfg"
      else
        run sh -c "printf '[Behavior]\nShareInputState=All\n' >> '$cfg'"
      fi
    fi

    # Reload fcitx5 so config/profile changes apply without a full relogin
    # (no-op if fcitx5 isn't running, e.g. activating from a TTY).
    run sh -c "fcitx5-remote -r >/dev/null 2>&1 || true"
  '';
}
