import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import ".."

// Win95 desktop icons: a transparent layer-shell surface per screen. On the BOTTOM
// layer, NOT background — sway's wallpaper is drawn by swaybg, which is itself a
// Background-layer client, so a Background surface here renders UNDER the opaque
// wallpaper and vanishes. Bottom sits above swaybg and below app windows, so (like
// the real Win95 desktop) the icons show when nothing covers them — an empty
// workspace. shell.qml instantiates this BEFORE the taskbar so the taskbar (also
// Bottom) stacks on top and stays clickable. List: ../default.nix → ../desktop-icons.json.
Scope {
    id: root

    // Defaults are the real desktop (Bottom, above swaybg). A throwaway can force
    // Overlay + a solid bg to screenshot the layout over existing windows.
    property int layerMode: WlrLayer.Bottom
    property color bgColor: "transparent"

    Variants {
        model: Quickshell.screens
        Item {
            id: screenRoot
            required property var modelData
            property int selected: -1 // selected left-column index, -1 = none

            FileView {
                path: Qt.resolvedUrl("../desktop-icons.json")
                watchChanges: true
                onFileChanged: reload()
                JsonAdapter {
                    id: cfg
                    property var left: []
                    property var right: []
                }
            }

            PanelWindow {
                screen: screenRoot.modelData
                WlrLayershell.layer: root.layerMode
                WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
                anchors {
                    top: true
                    left: true
                    right: true
                    bottom: true
                }
                color: root.bgColor

                // Click empty desktop → clear selection.
                MouseArea {
                    anchors.fill: parent
                    onClicked: screenRoot.selected = -1
                }

                // Left column (apps).
                Column {
                    x: 16
                    y: 16
                    spacing: 18
                    Repeater {
                        model: cfg.left
                        DesktopIcon {
                            label: modelData.label
                            iconSrc: "file://" + modelData.icon
                            picked: screenRoot.selected === index
                            onSelect: screenRoot.selected = index
                            onActivate: root.activate(modelData)
                        }
                    }
                }

                // Upper-right column (Keymaps / Manual).
                Column {
                    anchors {
                        right: parent.right
                        top: parent.top
                        rightMargin: 16
                        topMargin: 16
                    }
                    spacing: 18
                    Repeater {
                        model: cfg.right
                        DesktopIcon {
                            label: modelData.label
                            iconSrc: "file://" + modelData.icon
                            onActivate: root.activate(modelData)
                        }
                    }
                }
            }
        }
    }

    function activate(item) {
        if (item.action === "keymaps") {
            Config.openKeymapsWindow = true;
        } else if (item.exec) {
            Quickshell.execDetached(item.exec);
        }
    }
}
