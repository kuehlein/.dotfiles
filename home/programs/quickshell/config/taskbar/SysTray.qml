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

        // --- Notification bell: left-click opens the control center, right-click
        //     toggles do-not-disturb (grey + slash when silenced). The current
        //     notification count shows in the hover tooltip. ---
        Image {
            id: notif
            property bool dnd: false
            property int count: 0
            function tip() {
                return dnd ? "Do Not Disturb (on)"
                    : count > 0 ? count + (count === 1 ? " Notification" : " Notifications")
                    : "Notifications";
            }
            source: Qt.resolvedUrl(dnd ? "../icons/notification-dnd.png" : "../icons/notification.png")
            sourceSize.width: root.iconSize
            sourceSize.height: root.iconSize
            Layout.preferredWidth: root.iconSize
            Layout.preferredHeight: root.iconSize
            fillMode: Image.PreserveAspectFit
            smooth: false // crisp pixel-art — extracted from the Chicago95 panel

            // Live DND + count from swaync's subscribe stream ({count,dnd,...} per
            // change) — instant, vs the old 3s poll that lagged the icon + tooltip
            // after a keybind/menu toggle.
            Process {
                id: subProcess
                running: true
                command: ["swaync-client", "-s"]
                stdout: SplitParser {
                    onRead: line => {
                        try {
                            var s = JSON.parse(line);
                            notif.dnd = s.dnd;
                            notif.count = s.count;
                        } catch (e) {}
                    }
                }
                // Reconnect if swaync restarts (the stream ends -> running goes false).
                onRunningChanged: if (!running) subRetry.start()
            }
            Timer {
                id: subRetry
                interval: 3000
                onTriggered: subProcess.running = true
            }

            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                cursorShape: Qt.PointingHandCursor
                onEntered: root.showTip(notif, notif.tip())
                onExited: root.hideTip()
                onClicked: event => {
                    if (event.button === Qt.RightButton) {
                        // Win95 tray idiom: right-click opens a small context menu.
                        bellMenu.anchorX = notif.mapToItem(null, 0, 0).x + notif.width / 2;
                        bellMenu.visible = !bellMenu.visible;
                        root.hideTip();
                    } else {
                        Quickshell.execDetached(["swaync-client", "-sw", "-t"]); // open control center
                    }
                    event.accepted = true;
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
            property int level: 50
            source: Quickshell.iconPath(muted ? "audio-volume-muted" : "audio-volume-high", true)
            sourceSize.width: root.iconSize
            sourceSize.height: root.iconSize
            Layout.preferredWidth: root.iconSize
            Layout.preferredHeight: root.iconSize
            fillMode: Image.PreserveAspectFit
            smooth: true

            // pipewire's wpctl (pactl isn't installed). One call gives both
            // mute + level, e.g. "Volume: 0.90" or "Volume: 0.90 [MUTED]".
            Process {
                id: audioProcess
                running: true
                command: ["sh", "-c", "wpctl get-volume @DEFAULT_AUDIO_SINK@"]
                stdout: SplitParser {
                    onRead: data => {
                        volume.muted = data.indexOf("MUTED") !== -1;
                        var m = data.match(/([0-9.]+)/);
                        if (m)
                            volume.level = Math.round(parseFloat(m[1]) * 100);
                    }
                }
            }
            Timer {
                interval: 2000
                running: true
                repeat: true
                onTriggered: audioProcess.running = true
            }

            // Click opens the Win95 volume slider; scroll still nudges volume.
            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onEntered: root.showTip(volume, "Volume " + volume.level + "%" + (volume.muted ? " (muted)" : ""))
                onExited: root.hideTip()
                onClicked: {
                    volPopup.volCenterX = volume.mapToItem(null, 0, 0).x + volume.width / 2;
                    audioProcess.running = true;
                    volPopup.visible = !volPopup.visible;
                }
            }
            WheelHandler {
                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                onWheel: event => Quickshell.execDetached(["wpctl", "set-volume", "-l", "1.0", "@DEFAULT_AUDIO_SINK@",
                    event.angleDelta.y > 0 ? "5%+" : "5%-"])
            }
        }

        // --- Generic SNI tray icons. fcitx5 ("Fcitx") is filtered out here and
        //     shown as the custom language indicator below instead. ---
        Repeater {
            id: sysTray
            model: SystemTray.items

            MouseArea {
                id: trayItem
                property SystemTrayItem item: modelData
                property bool hidden: item.id === "Fcitx"
                visible: !hidden
                Layout.preferredWidth: hidden ? 0 : root.iconSize
                Layout.preferredHeight: root.iconSize
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                cursorShape: Qt.PointingHandCursor

                onEntered: root.showTip(trayItem, item.title && item.title.length > 0 ? item.title : "")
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

        // --- Language indicator, far right: the flag of the CHOSEN input
        //     method. Click opens a menu to pick a language; the menu switches
        //     via fcitx5's D-Bus controller. We deliberately DON'T poll the live
        //     method: its name flips to keyboard-us whenever the method is
        //     deactivated — nvim's modal toggle (neovim-config lua/ime.lua) or a
        //     focus-follows-mouse hover landing on a context with no method —
        //     which made the flag flicker. So the indicator tracks the choice,
        //     and starts on the login default (English); it won't reflect a
        //     switch made with the fcitx5 hotkey rather than this menu. ---
        Item {
            id: lang
            property string im: "keyboard-us" // chosen method; set from the menu

            implicitWidth: root.iconSize + 4
            implicitHeight: root.iconSize
            Layout.preferredWidth: implicitWidth
            Layout.preferredHeight: root.iconSize

            function flag(im) {
                return im === "pinyin" ? "🇨🇳" : im === "hangul" ? "🇰🇷" : "🇺🇸";
            }
            function label(im) {
                return im === "pinyin" ? "Chinese (Pinyin)"
                    : im === "hangul" ? "Korean (Hangul)" : "English (US)";
            }

            Text {
                anchors.centerIn: parent
                text: lang.flag(lang.im)
                font.family: "Noto Color Emoji"
                font.pixelSize: root.iconSize
            }

            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onEntered: root.showTip(lang, lang.label(lang.im))
                onExited: root.hideTip()
                onClicked: {
                    langMenu.anchorX = lang.mapToItem(null, 0, 0).x + lang.width / 2;
                    langMenu.visible = !langMenu.visible;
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

    // --- Win95 volume control, opened by clicking the speaker ---
    PopupWindow {
        id: volPopup
        property real volCenterX: 0
        visible: false
        grabFocus: true // first click hits the slider/mute, not just focus (see langMenu)
        anchor.window: taskbar
        anchor.rect.x: Math.max(2, volPopup.volCenterX - volPopup.implicitWidth / 2)
        anchor.rect.y: -volPopup.implicitHeight - 3
        implicitWidth: 58
        implicitHeight: 154
        color: Config.colors.base

        Bevel {}

        Column {
            anchors.centerIn: parent
            spacing: 6

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "Volume"
                font.family: fontMonaco.name
                renderType: Text.NativeRendering
                font.pixelSize: Config.settings.bar.fontSize
                color: Config.colors.text
            }

            // Vertical slider: sunken track + raised thumb; click/drag to set.
            Item {
                width: 24
                height: 82
                anchors.horizontalCenter: parent.horizontalCenter

                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 6
                    height: parent.height
                    color: Config.colors.base
                    Bevel { sunken: true }
                }
                Rectangle {
                    width: 20
                    height: 9
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: (1 - volume.level / 100) * (parent.height - height)
                    color: Config.colors.base
                    Bevel {}
                }
                MouseArea {
                    anchors.fill: parent
                    function setLevel(my) {
                        var frac = 1 - (my / height);
                        var v = Math.round(Math.max(0, Math.min(1, frac)) * 100);
                        volume.level = v;
                        Quickshell.execDetached(["wpctl", "set-volume", "@DEFAULT_AUDIO_SINK@", (v / 100).toFixed(2)]);
                    }
                    onPressed: mouse => setLevel(mouse.y)
                    onPositionChanged: mouse => {
                        if (pressed)
                            setLevel(mouse.y);
                    }
                }
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: volume.level + "%"
                font.family: fontMonaco.name
                renderType: Text.NativeRendering
                font.pixelSize: Config.settings.bar.fontSize
                color: Config.colors.text
            }

            // Mute checkbox.
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 4
                Rectangle {
                    width: 12
                    height: 12
                    color: Config.colors.base
                    Bevel { sunken: true }
                    Rectangle {
                        anchors.centerIn: parent
                        width: 6
                        height: 6
                        color: Config.colors.text
                        visible: volume.muted
                    }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: {
                            Quickshell.execDetached(["wpctl", "set-mute", "@DEFAULT_AUDIO_SINK@", "toggle"]);
                            volume.muted = !volume.muted;
                        }
                    }
                }
                Text {
                    text: "Mute"
                    font.family: fontMonaco.name
                    renderType: Text.NativeRendering
                    font.pixelSize: Config.settings.bar.fontSize
                    color: Config.colors.text
                }
            }
        }
    }

    // --- Language selection menu, opened from the language indicator ---
    PopupWindow {
        id: langMenu
        property real anchorX: 0
        visible: false
        // Grab input while open so the FIRST click selects. Without a grab, sway
        // spends the first click focusing this new surface and only the second
        // one reaches the menu item; a grab also closes it on an outside click.
        grabFocus: true
        anchor.window: taskbar
        anchor.rect.x: Math.max(2, langMenu.anchorX - langMenu.implicitWidth / 2)
        anchor.rect.y: -langMenu.implicitHeight - 3
        implicitWidth: 138
        implicitHeight: menuCol.implicitHeight + 6
        color: Config.colors.base

        Bevel {}

        Column {
            id: menuCol
            anchors.centerIn: parent
            width: parent.width - 6

            Repeater {
                model: [
                    { im: "keyboard-us", flag: "🇺🇸", name: "English" },
                    { im: "pinyin", flag: "🇨🇳", name: "Chinese" },
                    { im: "hangul", flag: "🇰🇷", name: "Korean" }
                ]
                delegate: Rectangle {
                    required property var modelData
                    width: menuCol.width
                    height: 24
                    color: itemHover.hovered ? Config.colors.accent : "transparent"

                    Row {
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.left: parent.left
                        anchors.leftMargin: 6
                        spacing: 8
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: modelData.flag
                            font.family: "Noto Color Emoji"
                            font.pixelSize: 15
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: modelData.name
                            font.family: fontMonaco.name
                            renderType: Text.NativeRendering
                            font.pixelSize: Config.settings.bar.fontSize
                            color: itemHover.hovered ? Config.colors.highlight : Config.colors.text
                        }
                    }
                    HoverHandler {
                        id: itemHover
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            Quickshell.execDetached(["busctl", "--user", "call", "org.fcitx.Fcitx5",
                                "/controller", "org.fcitx.Fcitx.Controller1", "SetCurrentIM", "s", modelData.im]);
                            lang.im = modelData.im;
                            langMenu.visible = false;
                            // grabFocus took the keyboard for the menu; sway won't return it on
                            // its own, so hand it back to the window you were in (e.g. nvim) —
                            // otherwise you can't type or hit Esc until you click it. See SwayTree.
                            if (SwayTree.focusedConId >= 0)
                                Quickshell.execDetached(["swaymsg", "[con_id=" + SwayTree.focusedConId + "]", "focus"]);
                        }
                    }
                }
            }
        }
    }

    // Right-click menu for the notification bell (Win95 tray idiom; mirrors langMenu).
    PopupWindow {
        id: bellMenu
        property real anchorX: 0
        visible: false
        grabFocus: true // first click lands; outside click dismisses (see langMenu)
        anchor.window: taskbar
        anchor.rect.x: Math.max(2, bellMenu.anchorX - bellMenu.implicitWidth / 2)
        anchor.rect.y: -bellMenu.implicitHeight - 3
        implicitWidth: 190
        implicitHeight: bellCol.implicitHeight + 6
        color: Config.colors.base

        Bevel {}

        Column {
            id: bellCol
            anchors.centerIn: parent
            width: parent.width - 6

            Repeater {
                model: [
                    { key: "dnd",   label: "Do Not Disturb" },
                    { key: "clear", label: "Clear All" },
                    { key: "open",  label: "Notification Center" }
                ]
                delegate: Rectangle {
                    required property var modelData
                    width: bellCol.width
                    height: 24
                    color: bellItemHover.hovered ? Config.colors.accent : "transparent"

                    Row {
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.left: parent.left
                        anchors.leftMargin: 6
                        spacing: 4
                        Text { // check column: a tick for Do Not Disturb when it's on
                            anchors.verticalCenter: parent.verticalCenter
                            width: 12
                            text: (modelData.key === "dnd" && notif.dnd) ? "✓" : ""
                            renderType: Text.NativeRendering
                            font.pixelSize: Config.settings.bar.fontSize
                            color: bellItemHover.hovered ? Config.colors.highlight : Config.colors.text
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: modelData.label
                            font.family: fontMonaco.name
                            renderType: Text.NativeRendering
                            font.pixelSize: Config.settings.bar.fontSize
                            color: bellItemHover.hovered ? Config.colors.highlight : Config.colors.text
                        }
                    }
                    HoverHandler { id: bellItemHover }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (modelData.key === "dnd")
                                Quickshell.execDetached(["swaync-client", "-d"]);
                            else if (modelData.key === "clear")
                                Quickshell.execDetached(["swaync-client", "-C"]);
                            else
                                Quickshell.execDetached(["swaync-client", "-sw", "-t"]);
                            bellMenu.visible = false;
                            // grabFocus took the keyboard; hand it back to your window (see langMenu).
                            if (SwayTree.focusedConId >= 0)
                                Quickshell.execDetached(["swaymsg", "[con_id=" + SwayTree.focusedConId + "]", "focus"]);
                        }
                    }
                }
            }
        }
    }
}
