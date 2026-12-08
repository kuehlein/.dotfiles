# mako (Wayland notification daemon) config. Minimal on purpose: it wires up
# the "do-not-disturb" mode that the taskbar bell toggles
# (`makoctl mode -t do-not-disturb`, see home/programs/quickshell/config/
# taskbar/SysTray.qml), so toggling it actually silences notifications. The
# mako package itself lives in home/common.nix; everything else uses mako's
# defaults for now (Win95 theming of the popups is a separate, later concern).
{ ... }: {
  xdg.configFile."mako/config".text = ''
    # Do Not Disturb — toggled from the taskbar bell. Hide every notification
    # while the mode is active.
    [mode=do-not-disturb]
    invisible=1
  '';
}
