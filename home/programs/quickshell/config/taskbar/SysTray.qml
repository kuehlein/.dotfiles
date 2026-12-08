import Quickshell
import Quickshell.Widgets
import Quickshell.Io
import QtQuick
import QtQuick.Layouts
import Quickshell.Services.SystemTray

import ".."

/* [nixos fork] Chicago95 notification area: FLAT status icons on the panel
 * (no frame — only the clock gets a sunken box, over in Bar.qml), in Win95
 * order: the SNI application icons, then network, battery and volume as
 * colourful Chicago95 status icons. Each icon is clickable; volume also takes
 * scroll. The clock lives in its own box in Bar.qml, to our right. */
RowLayout {
    id: sysTrayRow
    spacing: 10

    readonly property int iconSize: 16

    // --- Notification bell: toggles mako do-not-disturb (slashed when on) ---
    Image {
        id: bell
        property bool dnd: false
        source: Qt.resolvedUrl(dnd ? "../icons/bell-dnd.svg" : "../icons/bell.svg")
        sourceSize.width: sysTrayRow.iconSize
        sourceSize.height: sysTrayRow.iconSize
        Layout.preferredWidth: sysTrayRow.iconSize
        Layout.preferredHeight: sysTrayRow.iconSize
        fillMode: Image.PreserveAspectFit
        smooth: true

        Process {
            id: dndProcess
            running: true
            command: ["sh", "-c", "makoctl mode"]
            stdout: StdioCollector {
                onStreamFinished: bell.dnd = this.text.indexOf("do-not-disturb") !== -1
            }
        }
        Timer {
            interval: 3000
            running: true
            repeat: true
            onTriggered: dndProcess.running = true
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                Quickshell.execDetached(["makoctl", "mode", "-t", "do-not-disturb"]);
                bell.dnd = !bell.dnd; // optimistic; the poll corrects it
            }
        }
    }

    // --- SNI application tray icons (e.g. fcitx5), in their own colours ---
    Repeater {
        id: sysTray
        model: SystemTray.items

        MouseArea {
            id: trayItem
            property SystemTrayItem item: modelData
            Layout.preferredWidth: sysTrayRow.iconSize
            Layout.preferredHeight: sysTrayRow.iconSize
            acceptedButtons: Qt.LeftButton | Qt.RightButton

            // Left-click activates the item (Win95); right-click (or a
            // menu-only item) opens its context menu.
            onClicked: event => {
                if (event.button === Qt.RightButton || item.onlyMenu) {
                    if (item.hasMenu)
                        menu.open();
                } else {
                    item.activate();
                }
                event.accepted = true;
            }

            QsMenuAnchor {
                id: menu
                menu: trayItem.item.menu
                anchor.window: taskbar
                anchor.rect.x: trayItem.mapToItem(null, 0, 0).x
                anchor.rect.y: taskbar.height - 10
                anchor.rect.height: trayItem.height
                anchor.edges: Edges.Bottom
            }

            IconImage {
                id: trayIcon
                source: trayItem.item.icon
                anchors.fill: parent
                opacity: trayHover.hovered || menu.visible ? 1 : 0.9
            }
            HoverHandler {
                id: trayHover
                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                cursorShape: Qt.PointingHandCursor
            }
        }
    }

    // --- Network: Chicago95 wifi signal bars (coloured by strength), the
    //     wired icon on ethernet, the disconnected icon when down ---
    Image {
        id: network
        property string iconName: "network-wireless-disconnected"
        source: Quickshell.iconPath(iconName, true)
        sourceSize.width: sysTrayRow.iconSize
        sourceSize.height: sysTrayRow.iconSize
        Layout.preferredWidth: sysTrayRow.iconSize
        Layout.preferredHeight: sysTrayRow.iconSize
        fillMode: Image.PreserveAspectFit
        smooth: true

        // Emits "wifi:<signal%>" on wifi, else "ethernet" or "none".
        Process {
            id: netProcess
            running: true
            command: ["sh", "-c", "sig=$(nmcli -t -f ACTIVE,SIGNAL device wifi | grep \"^yes:\" | cut -d: -f2 | head -1); if [ -n \"$sig\" ]; then echo \"wifi:$sig\"; elif nmcli -t -f TYPE,STATE device status | grep -q \"^ethernet:connected\"; then echo ethernet; else echo none; fi"]
            stdout: StdioCollector {
                onStreamFinished: {
                    var s = this.text.trim();
                    if (s.indexOf("wifi:") === 0) {
                        var sig = parseInt(s.substring(5));
                        var b = sig >= 80 ? "100" : sig >= 55 ? "75"
                            : sig >= 30 ? "50" : sig >= 10 ? "25" : "00";
                        network.iconName = "network-wireless-" + b;
                    } else if (s === "ethernet") {
                        network.iconName = "network-wired";
                    } else {
                        network.iconName = "network-wireless-disconnected";
                    }
                }
            }
        }
        Timer {
            interval: 8000
            running: true
            repeat: true
            onTriggered: netProcess.running = true
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: Quickshell.execDetached(["sh", "-c",
                "c=$(nmcli -t -f TYPE,STATE,CONNECTION device status | grep -m1 ':connected:' | cut -d: -f3); notify-send -i network-wireless Network \"${c:-Disconnected}\""])
        }
    }

    // --- Battery: colourful Chicago95 meter (level + charging) ---
    Image {
        id: battery
        property int level: 100
        property bool charging: false
        property bool lowNotified: false

        function iconName() {
            if (!charging && level <= 10)
                return "battery-caution";
            var bucket = Math.min(100, Math.max(0, Math.round(level / 20) * 20));
            var name = "battery-" + ("00" + bucket).slice(-3);
            return charging ? name + "-charging" : name;
        }

        source: Quickshell.iconPath(iconName(), true)
        sourceSize.width: sysTrayRow.iconSize
        sourceSize.height: sysTrayRow.iconSize
        Layout.preferredWidth: sysTrayRow.iconSize
        Layout.preferredHeight: sysTrayRow.iconSize
        fillMode: Image.PreserveAspectFit
        smooth: true

        Process {
            id: batteryNotify
            command: ["notify-send", "-u", "critical", "-i", "battery-caution", "Low Battery", "Battery at 10% — plug in your charger."]
        }
        // Charge %.
        Process {
            id: capacityProcess
            running: true
            command: ["sh", "-c", "cat /sys/class/power_supply/BAT0/capacity 2>/dev/null || echo 100"]
            stdout: SplitParser {
                onRead: data => {
                    var n = parseInt(data.trim());
                    if (isNaN(n))
                        return;
                    battery.level = n;
                    if (n > 20)
                        battery.lowNotified = false;
                    if (n <= 10 && !battery.charging && !battery.lowNotified) {
                        batteryNotify.running = true;
                        battery.lowNotified = true;
                    }
                }
            }
        }
        // Charging / discharging.
        Process {
            id: statusProcess
            running: true
            command: ["sh", "-c", "cat /sys/class/power_supply/BAT0/status 2>/dev/null || echo Unknown"]
            stdout: SplitParser {
                onRead: data => battery.charging = data.trim() === "Charging"
            }
        }
        Timer {
            interval: 5000
            running: true
            repeat: true
            onTriggered: {
                capacityProcess.running = true;
                statusProcess.running = true;
            }
        }

        // Click shows the exact charge % (Win95 power meter detail).
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: Quickshell.execDetached(["notify-send", "-i", battery.iconName(),
                "Battery", battery.level + "% — " + (battery.charging ? "charging" : "on battery")])
        }
    }

    // --- Volume: colourful Chicago95 speaker; click = mute, scroll = adjust ---
    Image {
        id: volume
        property bool muted: false
        source: Quickshell.iconPath(muted ? "audio-volume-muted" : "audio-volume-high", true)
        sourceSize.width: sysTrayRow.iconSize
        sourceSize.height: sysTrayRow.iconSize
        Layout.preferredWidth: sysTrayRow.iconSize
        Layout.preferredHeight: sysTrayRow.iconSize
        fillMode: Image.PreserveAspectFit
        smooth: true

        Process {
            id: volumeProcess
            running: true
            command: ["sh", "-c", "pactl get-sink-mute @DEFAULT_SINK@"]
            stdout: SplitParser {
                onRead: data => volume.muted = data.indexOf("yes") !== -1
            }
        }
        Timer {
            interval: 2000
            running: true
            repeat: true
            onTriggered: volumeProcess.running = true
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                Quickshell.execDetached(["pactl", "set-sink-mute", "@DEFAULT_SINK@", "toggle"]);
                volume.muted = !volume.muted; // optimistic; the poll corrects it
            }
        }
        WheelHandler {
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: event => {
                Quickshell.execDetached(["pactl", "set-sink-volume", "@DEFAULT_SINK@",
                    event.angleDelta.y > 0 ? "+5%" : "-5%"]);
            }
        }
    }
}
