import Quickshell
import Quickshell.Widgets
import Quickshell.Io
import QtQuick
import QtQuick.Layouts
import Quickshell.Services.SystemTray

import ".."

/* [nixos fork] Chicago95 notification area: flat status icons on the panel
 * (only the clock gets a sunken box, in Bar.qml). Order L->R: the notification
 * sparkle (toggles Do Not Disturb), network signal bars, battery, volume, and
 * the language / input-method indicator on the far right. Every icon shows a
 * Win95 tooltip on hover; most are clickable, volume also takes scroll. */
Item {
    id: root
    implicitWidth: row.width
    implicitHeight: row.height

    readonly property int iconSize: 16

    // Shared Win95 tooltip, shown just above the hovered icon.
    function showTip(item, txt) {
        tooltip.centerX = item.mapToItem(null, 0, 0).x + item.width / 2;
        tooltip.text = txt;
    }
    function hideTip() {
        tooltip.text = "";
    }

    RowLayout {
        id: row
        spacing: 12

        // --- Notification sparkle: toggles mako do-not-disturb (grey + slash
        //     when silenced) ---
        Image {
            id: notif
            property bool dnd: false
            source: Qt.resolvedUrl(dnd ? "../icons/notification-dnd.png" : "../icons/notification.png")
            sourceSize.width: root.iconSize
            sourceSize.height: root.iconSize
            Layout.preferredWidth: root.iconSize
            Layout.preferredHeight: root.iconSize
            fillMode: Image.PreserveAspectFit
            smooth: false // crisp pixel-art — extracted from the Chicago95 panel

            Process {
                id: dndProcess
                running: true
                command: ["sh", "-c", "makoctl mode"]
                stdout: StdioCollector {
                    onStreamFinished: notif.dnd = this.text.indexOf("do-not-disturb") !== -1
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
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onEntered: root.showTip(notif, notif.dnd ? "Do Not Disturb (on)" : "Notifications")
                onExited: root.hideTip()
                onClicked: {
                    Quickshell.execDetached(["makoctl", "mode", "-t", "do-not-disturb"]);
                    notif.dnd = !notif.dnd; // optimistic; the poll corrects it
                    root.showTip(notif, notif.dnd ? "Do Not Disturb (on)" : "Notifications");
                }
            }
        }

        // --- Network: Chicago95 wifi signal bars (coloured by strength) ---
        Image {
            id: network
            property string iconName: "network-wireless-disconnected"
            property string detail: "Disconnected"
            source: Quickshell.iconPath(iconName, true)
            sourceSize.width: root.iconSize
            sourceSize.height: root.iconSize
            Layout.preferredWidth: root.iconSize
            Layout.preferredHeight: root.iconSize
            fillMode: Image.PreserveAspectFit
            smooth: true

            // "W yes:<sig>:<ssid>" on wifi, "E" on ethernet, "N" when down.
            Process {
                id: netProcess
                running: true
                command: ["sh", "-c", "w=$(nmcli -t -f ACTIVE,SIGNAL,SSID device wifi | grep \"^yes:\" | head -1); if [ -n \"$w\" ]; then echo \"W $w\"; elif nmcli -t -f TYPE,STATE device status | grep -q \"^ethernet:connected\"; then echo E; else echo N; fi"]
                stdout: StdioCollector {
                    onStreamFinished: {
                        var s = this.text.trim();
                        if (s.indexOf("W ") === 0) {
                            var parts = s.substring(2).split(":");
                            var sig = parseInt(parts[1]);
                            var ssid = parts.slice(2).join(":");
                            var b = sig >= 80 ? "100" : sig >= 55 ? "75"
                                : sig >= 30 ? "50" : sig >= 10 ? "25" : "00";
                            network.iconName = "network-wireless-" + b;
                            network.detail = (ssid || "Wi-Fi") + " — " + sig + "%";
                        } else if (s === "E") {
                            network.iconName = "network-wired";
                            network.detail = "Wired connection";
                        } else {
                            network.iconName = "network-wireless-disconnected";
                            network.detail = "Disconnected";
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
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onEntered: root.showTip(network, network.detail)
                onExited: root.hideTip()
                onClicked: Quickshell.execDetached(["notify-send", "-i", "network-wireless", "Network", network.detail])
            }
        }

        // --- Battery: Chicago95 meter (level + charging) ---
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
            sourceSize.width: root.iconSize
            sourceSize.height: root.iconSize
            Layout.preferredWidth: root.iconSize
            Layout.preferredHeight: root.iconSize
            fillMode: Image.PreserveAspectFit
            smooth: true

            Process {
                id: batteryNotify
                command: ["notify-send", "-u", "critical", "-i", "battery-caution", "Low Battery", "Battery at 10% — plug in your charger."]
            }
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

            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onEntered: root.showTip(battery, battery.level + "%" + (battery.charging ? " — charging" : ""))
                onExited: root.hideTip()
                onClicked: Quickshell.execDetached(["notify-send", "-i", battery.iconName(),
                    "Battery", battery.level + "% — " + (battery.charging ? "charging" : "on battery")])
            }
        }

        // --- Volume: Chicago95 speaker; click = mute, scroll = adjust ---
        Image {
            id: volume
            property bool muted: false
            source: Quickshell.iconPath(muted ? "audio-volume-muted" : "audio-volume-high", true)
            sourceSize.width: root.iconSize
            sourceSize.height: root.iconSize
            Layout.preferredWidth: root.iconSize
            Layout.preferredHeight: root.iconSize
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
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onEntered: root.showTip(volume, volume.muted ? "Volume (muted)" : "Volume")
                onExited: root.hideTip()
                onClicked: {
                    Quickshell.execDetached(["pactl", "set-sink-mute", "@DEFAULT_SINK@", "toggle"]);
                    volume.muted = !volume.muted; // optimistic; the poll corrects it
                    root.showTip(volume, volume.muted ? "Volume (muted)" : "Volume");
                }
            }
            WheelHandler {
                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                onWheel: event => Quickshell.execDetached(["pactl", "set-sink-volume", "@DEFAULT_SINK@",
                    event.angleDelta.y > 0 ? "+5%" : "-5%"])
            }
        }

        // --- Language / input-method indicator (SNI, e.g. fcitx5), far right.
        //     Left-click opens its menu (switch IM / configure). ---
        Repeater {
            id: sysTray
            model: SystemTray.items

            MouseArea {
                id: trayItem
                property SystemTrayItem item: modelData
                Layout.preferredWidth: root.iconSize
                Layout.preferredHeight: root.iconSize
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                cursorShape: Qt.PointingHandCursor

                onEntered: root.showTip(trayItem, item.title && item.title.length > 0 ? item.title : "Input method")
                onExited: root.hideTip()
                onClicked: event => {
                    if (item.hasMenu)
                        menu.open();
                    else
                        item.activate();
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
                    opacity: trayItem.containsMouse || menu.visible ? 1 : 0.9
                }
            }
        }
    }

    // --- Shared Win95 tooltip (pale yellow, black border), above the icon ---
    PopupWindow {
        id: tooltip
        property string text: ""
        property real centerX: 0
        anchor.window: taskbar
        anchor.rect.x: Math.max(2, tooltip.centerX - tooltip.implicitWidth / 2)
        anchor.rect.y: -tooltip.implicitHeight - 3
        implicitWidth: tipLabel.implicitWidth + 12
        implicitHeight: tipLabel.implicitHeight + 7
        visible: tooltip.text.length > 0
        color: "transparent"

        Rectangle {
            anchors.fill: parent
            color: "#ffffe1" // classic Win95 tooltip pale yellow
            border.width: 1
            border.color: Config.colors.outline
            Text {
                id: tipLabel
                anchors.centerIn: parent
                text: tooltip.text
                color: Config.colors.text
                font.family: fontMonaco.name
                renderType: Text.NativeRendering
                font.pixelSize: Config.settings.bar.fontSize
            }
        }
    }
}
