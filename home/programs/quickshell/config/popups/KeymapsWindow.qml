import Quickshell
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts

import ".."

// Opened by the desktop "Keymaps" launcher (DesktopIcons.qml → Config.openKeymapsWindow).
// A Win95 window listing the sway shortcuts (from home/programs/sway-config) plus the
// app launcher's own keys (from AppLauncher.qml); keep in sync when either changes.
// Rendered as a CENTERED
// layer-shell overlay (not a FloatingWindow) so it carries no sway title/border — just
// the Win95 frame; the × or a click on the backdrop closes it. shown/closeRequested
// keep it decoupled from Config so it can be screenshot-tested in isolation.
PanelWindow {
    id: win
    property bool shown: false
    signal closeRequested

    visible: win.shown
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    anchors {
        top: true
        left: true
        right: true
        bottom: true
    }
    color: "transparent"

    readonly property var sections: [
        {
            title: "Launch",
            binds: [
                { k: "Super + Enter", d: "Terminal" },
                { k: "Super + D", d: "App launcher" },
                { k: "Super + E", d: "Files" },
                { k: "Super + N", d: "Notification center" }
            ]
        },
        {
            title: "App Launcher",
            binds: [
                { k: "Type", d: "Filter apps" },
                { k: "↑ / ↓", d: "Move selection" },
                { k: "Ctrl+J/K  ·  Ctrl+N/E", d: "Move selection (Qwerty / Colemak)" },
                { k: "Enter", d: "Launch highlighted app" },
                { k: "Esc", d: "Close" }
            ]
        },
        {
            title: "Windows",
            binds: [
                { k: "Super + Q", d: "Close window" },
                { k: "Super + F", d: "Fullscreen" },
                { k: "Super + Shift + Space", d: "Toggle floating" },
                { k: "Super + H / J / K / L", d: "Focus left / down / up / right" },
                { k: "Super + Shift + H J K L", d: "Move window" },
                { k: "Super + Ctrl + H J K L", d: "Resize window" },
                { k: "Super + A", d: "Focus parent" },
                { k: "Super + Minus", d: "Scratchpad — show" },
                { k: "Super + Shift + Minus", d: "Scratchpad — stash" }
            ]
        },
        {
            title: "Workspaces",
            binds: [
                { k: "Super + 1 … 0", d: "Switch workspace" },
                { k: "Super + Shift + 1 … 0", d: "Move window to workspace" },
                { k: "Three-finger swipe", d: "Previous / next workspace" }
            ]
        },
        {
            title: "System",
            binds: [
                { k: "Super + Shift + S", d: "Screenshot (region)" },
                { k: "Super + Shift + C", d: "Reload sway config" },
                { k: "Super + Shift + N", d: "Do Not Disturb" },
                { k: "Super + Shift + E", d: "Exit sway" },
                { k: "Volume / Brightness", d: "On-screen display" }
            ]
        }
    ]

    // Backdrop — a click anywhere outside the window closes it.
    MouseArea {
        anchors.fill: parent
        onClicked: win.closeRequested()
    }

    // The window itself, centered. Its own MouseArea swallows clicks so clicking the
    // window (not a button) doesn't fall through to the backdrop and close it.
    Item {
        id: frameHost
        anchors.centerIn: parent
        width: 472
        height: 540

        MouseArea {
            anchors.fill: parent
        }

        PopupWindowFrame {
            id: frame
            windowTitle: "Keymaps"
            windowTitleIcon: "" // keyboard (Material Symbols)
            windowTitleDecorationWidth: (frameHost.width / 2) - 90

            Flickable {
                anchors.fill: parent
                anchors.margins: 16
                anchors.topMargin: 20 + 14
                contentHeight: body.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds

                ColumnLayout {
                    id: body
                    width: frameHost.width - 32
                    spacing: 12

                    Repeater {
                        model: win.sections
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 3

                            Text {
                                text: modelData.title
                                font.family: fontCharcoal.name
                                font.pixelSize: 13
                                font.bold: true
                                color: Config.colors.text
                            }
                            Rectangle {
                                Layout.fillWidth: true
                                height: 1
                                color: Config.colors.shadow
                            }
                            Repeater {
                                model: modelData.binds
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 8
                                    Text {
                                        text: modelData.k
                                        font.family: fontCharcoal.name
                                        font.pixelSize: 12
                                        color: Config.colors.text
                                        Layout.preferredWidth: 192
                                    }
                                    Text {
                                        text: modelData.d
                                        font.family: fontCharcoal.name
                                        font.pixelSize: 12
                                        color: Config.colors.text
                                        Layout.fillWidth: true
                                        elide: Text.ElideRight
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // Win95 close box (raised silver, top-right).
            Rectangle {
                anchors {
                    right: parent.right
                    top: parent.top
                    rightMargin: 8
                    topMargin: 5
                }
                width: 20
                height: 18
                color: Config.colors.base
                border.width: 2
                border.color: Config.colors.highlight
                Rectangle {
                    anchors.fill: parent
                    anchors.topMargin: parent.height - 2
                    color: Config.colors.shadow
                }
                Rectangle {
                    anchors.fill: parent
                    anchors.leftMargin: parent.width - 2
                    anchors.topMargin: 2
                    color: Config.colors.shadow
                }
                Text {
                    anchors.centerIn: parent
                    text: "×"
                    font.family: fontCharcoal.name
                    font.pixelSize: 13
                    color: Config.colors.text
                }
                MouseArea {
                    anchors.fill: parent
                    onClicked: win.closeRequested()
                }
            }
        }
    }
}
