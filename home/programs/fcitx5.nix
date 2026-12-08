# fcitx5 input methods for kuehlein: US keyboard + Chinese (Pinyin) + Korean
# (Hangul). The engines ship via i18n.inputMethod.fcitx5.addons in
# modules/system/packages.nix (fcitx5-chinese-addons, fcitx5-hangul). Switch
# between them with the fcitx5 hotkey (Ctrl+Space toggles; Super+Space
# enumerates) or the taskbar language indicator's menu.
#
# fcitx5 wants a WRITABLE profile (it persists the active method), so we seed it
# on activation instead of symlinking a read-only store file. This rewrites the
# profile on every `switch`, so change input methods HERE, not in
# fcitx5-configtool (its edits won't survive the next switch). Takes effect
# after a relogin or `fcitx5 -r`.
{ lib, ... }:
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
    run cp -f ${profileFile} "$HOME/.config/fcitx5/profile"
    run chmod 0644 "$HOME/.config/fcitx5/profile"
  '';
}
