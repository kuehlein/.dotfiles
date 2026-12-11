import Quickshell
import Quickshell.Io
import QtQuick

import ".."
import "../taskbar" as Taskbar

// Win95 on-screen display for the hardware keys (volume / mic / brightness).
// Triggered via IPC from the media keybinds (Bar.qml osd_<screen> handler); it reads
// the current value itself (wpctl / brightnessctl, like SysTray's volume popup), shows
// the real Chicago95 icon + a navy Win95 bar on a raised silver panel, then auto-hides.
// Replaces SwayOSD, whose icons can't be Chicago95 and whose bar refuses Win95 CSS.
PopupWindow {
    id: osd
    required property var bar

    property string kind: "volume" // volume | mic | brightness
    property int value: 0
    property bool muted: false
    readonly property bool hasBar: !osd.muted && (osd.kind === "volume" || osd.kind === "brightness")

    visible: false
    anchor.window: bar
    anchor.rect.x: Math.round((bar.width - osd.implicitWidth) / 2)
    anchor.rect.y: -osd.implicitHeight - 24
    implicitWidth: row.implicitWidth + 28
    implicitHeight: 64
    color: Config.colors.base

    Taskbar.Bevel {} // raised silver panel

    function showVolume() { volProc.running = true; }
    function showMic() { micProc.running = true; }
    function showBrightness() { brightProc.running = true; }
    function present() { osd.visible = true; hideTimer.restart(); }

    Timer { id: hideTimer; interval: 1500; onTriggered: osd.visible = false }

    Process {
        id: volProc
        command: ["sh", "-c", "wpctl get-volume @DEFAULT_AUDIO_SINK@"]
        stdout: StdioCollector {
            onStreamFinished: {
                var t = this.text; // "Volume: 0.65 [MUTED]"
                osd.kind = "volume";
                osd.muted = t.indexOf("MUTED") >= 0;
                var m = t.match(/([0-9]*\.?[0-9]+)/);
                osd.value = m ? Math.round(parseFloat(m[1]) * 100) : 0;
                osd.present();
            }
        }
    }
    Process {
        id: micProc
        command: ["sh", "-c", "wpctl get-volume @DEFAULT_AUDIO_SOURCE@"]
        stdout: StdioCollector {
            onStreamFinished: {
                osd.kind = "mic";
                osd.muted = this.text.indexOf("MUTED") >= 0;
                osd.present();
            }
        }
    }
    Process {
        id: brightProc
        command: ["sh", "-c", "brightnessctl -m | cut -d, -f4 | tr -d %"]
        stdout: StdioCollector {
            onStreamFinished: {
                osd.kind = "brightness";
                osd.muted = false;
                osd.value = parseInt(this.text.trim()) || 0;
                osd.present();
            }
        }
    }

    function iconName() {
        if (osd.kind === "brightness")
            return "notification-display-brightness-high";
        if (osd.kind === "mic")
            return osd.muted ? "microphone-sensitivity-muted" : "audio-input-microphone";
        if (osd.muted)
            return "audio-volume-muted";
        return osd.value > 66 ? "audio-volume-high"
             : osd.value > 33 ? "audio-volume-medium"
             : osd.value > 0 ? "audio-volume-low"
             : "audio-volume-muted";
    }

    Row {
        id: row
        anchors.centerIn: parent
        spacing: 12

        Image {
            anchors.verticalCenter: parent.verticalCenter
            source: Quickshell.iconPath(osd.iconName(), true)
            sourceSize.width: 32
            sourceSize.height: 32
            width: 32
            height: 32
            smooth: false
        }

        // Win95 level bar: a sunken white well with a navy fill.
        Item {
            anchors.verticalCenter: parent.verticalCenter
            width: 200
            height: 18
            visible: osd.hasBar

            Rectangle {
                id: well
                anchors.fill: parent
                color: Config.colors.highlight
                Taskbar.Bevel { sunken: true }
            }
            Rectangle {
                anchors { left: well.left; top: well.top; bottom: well.bottom; margins: 3 }
                width: Math.max(0, (well.width - 6) * osd.value / 100)
                color: Config.colors.accent
            }
        }

        // Status text for mute / mic (no meaningful bar).
        Text {
            anchors.verticalCenter: parent.verticalCenter
            visible: !osd.hasBar
            text: osd.muted ? "Muted" : "Microphone"
            font.family: "W95FA"
            font.pixelSize: 14
            renderType: Text.NativeRendering
            color: Config.colors.text
        }
    }
}
