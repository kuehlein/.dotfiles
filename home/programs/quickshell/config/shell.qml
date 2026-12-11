//@ pragma UseQApplication
//@ pragma Env QS_NO_RELOAD_POPUP=1
//@ pragma Env QT_QUICK_CONTROLS_STYLE=Basic
//@ pragma Env QT_QUICK_FLICKABLE_WHEEL_DECELERATION=10000

/* NOTE: CHANGE THESE IF YOU WANT TO USE A DIFFERENT ICON THEME:*/
/* LOCAL EDIT (Chicago95 migration): RetroismIcons -> Chicago95 (pkgs.chicago95) */
//@ pragma IconTheme Chicago95
//@ pragma Env QS_ICON_THEME=Chicago95

import QtQuick
import Quickshell

import "taskbar" as Taskbar
import "popups" as Popups
import "desktop" as Desktop

Scope {
    id: root
    FontLoader {
        id: iconFont
        source: "fonts/MaterialSymbolsSharp_Filled_36pt-Regular.ttf"
    }
    // LOCAL EDIT (Chicago95 migration): the vendored Monaco/Charcoal UI fonts
    // now load W95FA (the Win95 UI typeface, placed by ../default.nix). Ids are
    // kept so the call sites (fontMonaco.name / fontCharcoal.name) are unchanged.
    FontLoader {
        id: fontMonaco
        source: "fonts/W95FA.otf"
    }
    FontLoader {
        id: fontCharcoal
        source: "fonts/W95FA.otf"
    }
    // LOCAL FORK (Chicago95): Libre Franklin (ITC Franklin Gothic revival = the
    // Windows 95 logo face) for the "Nix OS" Start-menu banner. Both weights
    // register under the family "Libre Franklin"; the banner picks per word.
    FontLoader {
        id: fontFranklinBlack
        source: "fonts/LibreFranklin-Black.otf"
    }
    FontLoader {
        id: fontFranklin
        source: "fonts/LibreFranklin-Regular.otf"
    }
    // Desktop icons BEFORE the taskbar: both are Bottom-layer, and the later-created
    // surface stacks on top, so this keeps the taskbar clickable above the desktop.
    Desktop.DesktopIcons {}
    Taskbar.Bar {}

    FloatingWindow {
        id: settingsWindow
        title: "RetroismSettingsWindow"
        reloadableId: "RetroismSettingsWindow"
        visible: Config.openSettingsWindow
        Popups.PopupWindowFrame {
            id: settingsWindowFrame
            windowTitle: "Settings"
            windowTitleIcon: "\ue8b8"
            windowTitleDecorationWidth: (settingsWindow.width / 2) - 70

            anchors.leftMargin: -1
            anchors.bottomMargin: -1
            anchors.rightMargin: -1
            Item {
                id: content
                anchors.fill: settingsWindowFrame
                anchors.margins: 18
                anchors.topMargin: 20 + 18
                clip: true
                Rectangle {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    color: Config.colors.highlight
                    border.width: 1
                    border.color: Config.colors.outline
                    height: 148
                    Text {
                        anchors.fill: parent
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        font.family: fontMonaco.name
                        font.pixelSize: 28
                        text: "Linux Retroism " + Config.settings.version
                    }
                    Text {
                        anchors.fill: parent
                        anchors.bottomMargin: 16
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignBottom
                        font.family: fontMonaco.name
                        font.pixelSize: 12
                        text: "Version 0.1 is very early and does not yet have a proper settings menu.\nPlease look forward for future releases on github ~ diinki"
                    }
                }
            }
        }
        onClosed: {
            Config.openSettingsWindow = false;
        }
    }

    Popups.KeymapsWindow {
        shown: Config.openKeymapsWindow
        onCloseRequested: Config.openKeymapsWindow = false
    }
}
