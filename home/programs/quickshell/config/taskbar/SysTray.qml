import Quickshell
import Quickshell.Widgets
import Quickshell.Io
import QtQuick
import QtQuick.Layouts
import Quickshell.Services.SystemTray
import QtQuick.Effects

import ".."

/* [nixos fork] Win95 notification area: volume + battery as themed Material
 * Symbols glyphs (icon-only, like the real Win95 tray — the battery glyph
 * reflects charge level and the speaker reflects mute, no inline numbers), then
 * the SNI tray icons (flat, no drop shadow), then the clock. Sits inside the
 * sunken well in Bar.qml. */
RowLayout {
    id: sysTrayRow
    anchors.centerIn: parent
    spacing: 8

    // Volume: speaker glyph. volume_off when muted, else volume_up.
    Text {
        id: volume
        property bool muted: false
        text: muted ? "" : ""
        font.family: iconFont.name
        font.pixelSize: 18
        color: Config.colors.text
        verticalAlignment: Text.AlignVCenter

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

    // Battery: glyph reflects charge level + charging state (Win95 power-meter
    // style — the icon conveys roughly how full it is; no number).
    Text {
        id: battery
        property int level: 100
        property bool charging: false
        property bool lowNotified: false

        text: charging ? ""      // battery_charging_full
            : level <= 10 ? ""   // battery_alert
            : level <= 24 ? ""   // battery_1_bar
            : level <= 39 ? ""   // battery_2_bar
            : level <= 54 ? ""   // battery_3_bar
            : level <= 69 ? ""   // battery_4_bar
            : level <= 84 ? ""   // battery_5_bar
            : level <= 97 ? ""   // battery_6_bar
            : ""                 // battery_full
        font.family: iconFont.name
        font.pixelSize: 18
        color: Config.colors.text
        verticalAlignment: Text.AlignVCenter

        Process {
            id: batteryNotify
            command: ["notify-send", "-u", "critical", "-i", "battery-low", "Low Battery", "Battery at 10% — plug in your charger."]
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

    // SNI tray icons — flat (no drop shadow); desaturated when monochrome is set.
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
                visible: !Config.settings.bar.monochromeTrayIcons
            }
            Loader {
                anchors.fill: trayIcon
                active: Config.settings.bar.monochromeTrayIcons
                sourceComponent: MultiEffect {
                    source: trayIcon
                    saturation: -1.0
                    contrast: 0.7
                    opacity: mouse.hovered || menu.visible ? 1 : 0.8
                }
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
