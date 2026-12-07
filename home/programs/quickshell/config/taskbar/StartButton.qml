import QtQuick
import QtQuick.Layouts
import Quickshell

import ".."

/* [nixos fork] Win95 Start button: Chicago95 flag + "Start", raised bevel
 * (sunken while the Start menu is open or the button is pressed). */
Item {
    id: root

    property bool isToggled: false
    signal clicked()

    property bool pressedLook: isToggled || mouseArea.pressed

    implicitHeight: 27
    implicitWidth: row.implicitWidth + 12

    Rectangle {
        anchors.fill: parent
        color: Config.colors.base
    }
    Bevel { sunken: root.pressedLook }

    RowLayout {
        id: row
        anchors.centerIn: parent
        anchors.horizontalCenterOffset: root.pressedLook ? 1 : 0
        anchors.verticalCenterOffset: root.pressedLook ? 1 : 0
        spacing: 5

        Image {
            source: Quickshell.iconPath("start-here", true)
            sourceSize.width: 18
            sourceSize.height: 18
            Layout.preferredWidth: 18
            Layout.preferredHeight: 18
            Layout.leftMargin: 4
            fillMode: Image.PreserveAspectFit
            asynchronous: true
        }
        Text {
            text: "Start"
            font.family: fontMonaco.name
            renderType: Text.NativeRendering // no subpixel fringing (respects fontconfig rgba=none)
            font.pixelSize: Config.settings.bar.fontSize + 1
            font.bold: true
            color: Config.colors.text
            Layout.rightMargin: 4
        }
    }

    MouseArea {
        id: mouseArea
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }
}
