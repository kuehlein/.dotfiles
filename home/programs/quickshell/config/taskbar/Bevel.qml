import QtQuick

import ".."

/* [nixos fork] A 2-tone Win95 bevel drawn as four edge rectangles over the
 * parent. Raised = highlight on top/left, shadow on bottom/right; `sunken`
 * inverts it (the pressed/active look). */
Item {
    id: root

    property bool sunken: false
    property int bevelWidth: 2
    property color topLeft: sunken ? Config.colors.shadow : Config.colors.highlight
    property color bottomRight: sunken ? Config.colors.highlight : Config.colors.shadow

    anchors.fill: parent

    Rectangle { // top
        anchors { left: parent.left; right: parent.right; top: parent.top }
        height: root.bevelWidth
        color: root.topLeft
    }
    Rectangle { // left
        anchors { left: parent.left; top: parent.top; bottom: parent.bottom }
        width: root.bevelWidth
        color: root.topLeft
    }
    Rectangle { // bottom
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        height: root.bevelWidth
        color: root.bottomRight
    }
    Rectangle { // right
        anchors { right: parent.right; top: parent.top; bottom: parent.bottom }
        width: root.bevelWidth
        color: root.bottomRight
    }
}
