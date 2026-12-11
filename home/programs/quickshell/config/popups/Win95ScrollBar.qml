import QtQuick

import ".."
import "../taskbar" as Taskbar

// [nixos] A Win95 vertical scrollbar bound to a Flickable/ListView via `target`:
// a white trough (Chicago95 `scrollbar_trough_bg_color` #ffffff) + a raised
// buttonface thumb + up/down arrow buttons drawn with the real Chicago95 arrow art
// (placed at ../assets by ../default.nix). Always present, like a real Win95
// scrollbar: when the content fits, the thumb fills the track and the arrows gray
// out. Reusable — the Start menu can adopt it for long categories (ROADMAP L16).
Item {
    id: root

    property Flickable target
    property int buttonSize: 16
    property int stepPx: 28 // scroll distance per arrow click / auto-repeat
    property int minThumb: 18

    implicitWidth: buttonSize

    readonly property real scrollable: target ? Math.max(0, target.contentHeight - target.height) : 0
    readonly property real ratio: scrollable > 0 ? Math.max(0, Math.min(1, target.contentY / scrollable)) : 0
    readonly property real trackH: Math.max(0, height - 2 * buttonSize)
    readonly property real thumbH: scrollable > 0 ? Math.max(minThumb, Math.min(trackH, trackH * (target.height / target.contentHeight))) : trackH
    readonly property real thumbOffset: (trackH - thumbH) * ratio
    readonly property bool atTop: !target || target.contentY <= 0.5
    readonly property bool atBottom: scrollable <= 0 || (target && target.contentY >= scrollable - 0.5)

    function scrollBy(dy) {
        if (!target || scrollable <= 0)
            return;
        target.contentY = Math.max(0, Math.min(scrollable, target.contentY + dy));
    }

    // White trough behind everything.
    Rectangle {
        anchors.fill: parent
        color: Config.colors.highlight
    }

    // A stepper button: raised buttonface + the real Chicago95 arrow art; it sinks
    // and nudges on press, grays out (disabled art) at the scroll extent, and
    // auto-repeats while held (300 ms, then every 55 ms) like a real scrollbar.
    component ArrowButton: Rectangle {
        id: btn

        property url art
        property url artDisabled
        property bool disabled: false
        property bool held: false
        signal step

        width: root.buttonSize
        height: root.buttonSize
        color: Config.colors.base

        Taskbar.Bevel {
            sunken: btn.held && !btn.disabled
        }
        Image {
            anchors.centerIn: parent
            anchors.horizontalCenterOffset: btn.held && !btn.disabled ? 1 : 0
            anchors.verticalCenterOffset: btn.held && !btn.disabled ? 1 : 0
            source: btn.disabled ? btn.artDisabled : btn.art
            sourceSize.width: 10
            sourceSize.height: 10
            smooth: false
        }
        MouseArea {
            anchors.fill: parent
            enabled: !btn.disabled
            onPressed: {
                btn.held = true;
                btn.step();
                repeatDelay.restart();
            }
            onReleased: {
                btn.held = false;
                repeatDelay.stop();
                repeatRun.stop();
            }
            onCanceled: {
                btn.held = false;
                repeatDelay.stop();
                repeatRun.stop();
            }
        }
        Timer {
            id: repeatDelay
            interval: 300
            onTriggered: repeatRun.start()
        }
        Timer {
            id: repeatRun
            interval: 55
            repeat: true
            onTriggered: btn.step()
        }
    }

    ArrowButton {
        anchors.top: parent.top
        art: Qt.resolvedUrl("../assets/arrow-up.png")
        artDisabled: Qt.resolvedUrl("../assets/arrow-up-disabled.png")
        disabled: root.atTop
        onStep: root.scrollBy(-root.stepPx)
    }
    ArrowButton {
        anchors.bottom: parent.bottom
        art: Qt.resolvedUrl("../assets/arrow-down.png")
        artDisabled: Qt.resolvedUrl("../assets/arrow-down-disabled.png")
        disabled: root.atBottom
        onStep: root.scrollBy(root.stepPx)
    }

    // Click the track above/below the thumb to page toward the click.
    MouseArea {
        y: root.buttonSize
        width: parent.width
        height: root.trackH
        onPressed: event => {
            if (root.scrollable <= 0)
                return;
            if (event.y < root.thumbOffset)
                root.scrollBy(-(root.target.height * 0.9));
            else if (event.y > root.thumbOffset + root.thumbH)
                root.scrollBy(root.target.height * 0.9);
        }
    }

    // Draggable raised thumb. `y` binds to the scroll position while idle; during a
    // drag the binding freezes (y: y) and the drag writes contentY back — no loop.
    Rectangle {
        id: thumb

        x: 0
        width: parent.width
        height: root.thumbH
        y: thumb.dragging ? thumb.y : root.buttonSize + root.thumbOffset
        color: Config.colors.base

        property bool dragging: false

        Taskbar.Bevel {}

        MouseArea {
            anchors.fill: parent
            enabled: root.scrollable > 0
            drag.target: thumb
            drag.axis: Drag.YAxis
            drag.minimumY: root.buttonSize
            drag.maximumY: root.buttonSize + root.trackH - root.thumbH
            onPressed: thumb.dragging = true
            onReleased: thumb.dragging = false
            onPositionChanged: {
                if (thumb.dragging && root.trackH - root.thumbH > 0) {
                    let t = (thumb.y - root.buttonSize) / (root.trackH - root.thumbH);
                    root.target.contentY = Math.max(0, Math.min(root.scrollable, t * root.scrollable));
                }
            }
        }
    }
}
