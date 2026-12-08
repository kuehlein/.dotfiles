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
    spacing: 6

    readonly property int iconSize: 16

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

    // --- Network: colourful Chicago95 "Network Neighborhood" icon — two
    //     computers when connected, the red-X variant when offline ---
    Image {
        id: network
        property bool connected: false
        source: Quickshell.iconPath(connected ? "network-idle" : "network-offline", true)
        sourceSize.width: sysTrayRow.iconSize
        sourceSize.height: sysTrayRow.iconSize
        Layout.preferredWidth: sysTrayRow.iconSize
        Layout.preferredHeight: sysTrayRow.iconSize
        fillMode: Image.PreserveAspectFit
        smooth: true

        // Primary connected device type (prefer wired over wifi).
        Process {
            id: netProcess
            running: true
            command: ["sh", "-c", "nmcli -t -f TYPE,STATE device status"]
            stdout: StdioCollector {
                onStreamFinished: {
                    var c = false;
                    var lines = this.text.split("\n");
                    for (var i = 0; i < lines.length; i++) {
                        var p = lines[i].split(":");
                        if (p.length >= 2 && p[1] === "connected" && p[0] !== "loopback") {
                            c = true;
                            break;
                        }
                    }
                    network.connected = c;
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
