import QtQuick
import QtQuick.Layouts
import Quickshell

import ".."

/* [nixos fork] Compact indicator for sway's (global) scratchpad. Sway has one
 * shared scratchpad across all workspaces; its windows are hidden, so this is
 * the one genuinely useful thing a tiling bar can surface. Shows a count and,
 * on click, cycles the hidden windows back onto the current workspace. Hidden
 * entirely when the scratchpad is empty. Same raised Win95 bevel as the rest
 * of the bar. */
Item {
    id: root

    property int count: SwayTree.scratchpad.length

    visible: count > 0
    implicitHeight: 27
    implicitWidth: visible ? row.implicitWidth + 12 : 0

    Rectangle {
        anchors.fill: parent
        color: Config.colors.base
    }
    Bevel { sunken: mouseArea.pressed }

    RowLayout {
        id: row
        anchors.centerIn: parent
        anchors.horizontalCenterOffset: mouseArea.pressed ? 1 : 0
        anchors.verticalCenterOffset: mouseArea.pressed ? 1 : 0
        spacing: 4

        Text {
            text: "" // Material Symbols: inbox (hidden window drawer)
            font.family: iconFont.name
            font.pixelSize: 18
            color: Config.colors.text
            Layout.leftMargin: 4
        }
        Text {
            text: root.count
            font.family: fontMonaco.name
            font.styleStrategy: Font.NoAntialias
            font.pixelSize: Config.settings.bar.fontSize
            color: Config.colors.text
            Layout.rightMargin: 4
        }
    }

    MouseArea {
        id: mouseArea
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: Quickshell.execDetached(["swaymsg", "scratchpad", "show"])
    }
}
