import QtQuick
import ".."

/* [nixos fork] Win95 etched vertical separator: a 1px shadow groove with a
 * 1px highlight to its right — the carved divider Win95 uses between toolbar
 * sections. The caller sets height + a vertical anchor. */
Item {
    implicitWidth: 2

    Rectangle {
        anchors { top: parent.top; bottom: parent.bottom; left: parent.left }
        width: 1
        color: Config.colors.shadow
    }
    Rectangle {
        anchors { top: parent.top; bottom: parent.bottom; right: parent.right }
        width: 1
        color: Config.colors.highlight
    }
}
