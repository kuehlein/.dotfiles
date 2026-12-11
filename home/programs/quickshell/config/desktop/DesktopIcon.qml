import QtQuick

// One Win95 desktop launcher: a 32px icon with a white label on a navy block
// below it. Single-click selects (tints the icon + outlines the label, the Win95
// focus cue); double-click fires activate(). Driven by DesktopIcons.qml.
Item {
    id: root
    property string label: ""
    property string iconSrc: ""
    property bool picked: false
    signal select
    signal activate

    implicitWidth: 100
    implicitHeight: col.implicitHeight

    Column {
        id: col
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: 3

        Item {
            anchors.horizontalCenter: parent.horizontalCenter
            width: 48
            height: 48
            Image {
                anchors.fill: parent
                source: root.iconSrc
                sourceSize.width: 48
                sourceSize.height: 48
                fillMode: Image.PreserveAspectFit
                smooth: false
            }
            // Selected icons get a translucent navy wash, like Win95.
            Rectangle {
                anchors.fill: parent
                color: "#000080"
                opacity: root.picked ? 0.4 : 0
            }
        }

        // Label: white W95FA on a navy block (matches the Chicago95 desktop). A
        // white 1px border appears when selected (stands in for the focus rect).
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            width: lbl.implicitWidth + 6
            height: lbl.implicitHeight + 2
            color: "#000080"
            border.width: root.picked ? 1 : 0
            border.color: "#ffffff"
            Text {
                id: lbl
                anchors.centerIn: parent
                text: root.label
                font.family: "W95FA"
                font.pixelSize: 12
                color: "#ffffff"
                renderType: Text.NativeRendering
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        onClicked: root.select()
        onDoubleClicked: root.activate()
    }
}
