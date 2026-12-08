import Quickshell
import Quickshell.Widgets
import Quickshell.Io
import QtQuick
import QtQuick.Layouts
import Quickshell.Services.SystemTray

import ".."

/* [nixos fork] Win95 notification area, with colourful Chicago95 status icons:
 * a speaker that reflects mute and a battery meter that reflects charge level +
 * charging state, then the SNI tray icons in their own colours, then the clock.
 * Sits inside the sunken well in Bar.qml. */
RowLayout {
    id: sysTrayRow
    anchors.centerIn: parent
    spacing: 8

    readonly property int iconSize: 18

    // Volume: colourful Chicago95 speaker; muted shows the crossed-out icon.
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
    }

    // Battery: colourful Chicago95 meter. The icon name encodes the charge
    // bucket (000/020/.../100) plus charging; caution when critically low.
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
    }

    // SNI tray icons in their own colours (flat, no drop shadow).
    Repeater {
        id: sysTray
        model: SystemTray.items

        MouseArea {
            id: trayItem
            property SystemTrayItem item: modelData
            implicitWidth: Config.settings.bar.trayIconSize
            implicitHeight: Config.settings.bar.trayIconSize

            onClicked: event => {
                if (item.hasMenu)
                    menu.open();
                event.accepted = true;
            }

            // TODO: bespoke Win95 menu instead of QsMenu.
            QsMenuAnchor {
                id: menu
                menu: trayItem.item.menu
                anchor.window: taskbar
                anchor.rect.x: taskbar.width - (sysTrayRow.width - trayItem.x)
                anchor.rect.y: taskbar.height - 10
                anchor.rect.height: trayItem.height
                anchor.edges: Edges.Bottom
            }

            IconImage {
                id: trayIcon
                source: trayItem.item.icon
                anchors.fill: parent
                opacity: mouse.hovered || menu.visible ? 1 : 0.9
            }
            HoverHandler {
                id: mouse
                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                cursorShape: Qt.PointingHandCursor
            }
        }
    }

    ClockWidget {
        id: clockWidget
    }
}
