import Quickshell
import QtQuick
import QtQuick.Layouts

import ".."
import "../utils" as Utils

/* [nixos fork] Win95 Start menu.
 *
 * Replaces the upstream "Your Computer" info panel with a real cascading Start
 * menu: a vertical "Nix OS" banner, a main column (Programs ▸, Run…, Settings,
 * Shut Down ▸), and hover-opened submenus to the right. Programs cascades into
 * apps grouped by freedesktop category (from Utils.AppSearch); Shut Down into
 * Log Out / Lock / Reboot / Shut Down.
 *
 * Opening-upward from the bottom-left bar is handled by the anchor below; the
 * whole popup is oversized + transparent, with content pinned to the
 * bottom-left and submenus extending up/right inside it. Click-outside closes
 * via the bar's overlay; clicks on empty popup area close via the backing
 * MouseArea; clicks on menu columns are eaten.
 */
PopupWindow {
    id: root

    property int menuWidth: 0
    property var closeCallback: function () {}
    signal runRequested()

    // Cascade state.
    property var programs: []
    property string openL1: "" // "", "programs", "shutdown"
    property string openCat: "" // selected Programs category
    property real l1Y: 0 // submenu top (menuArea coords), from the hovered L1 item
    property real l2Y: 0 // apps-submenu top, from the hovered category item

    anchor.window: taskbar
    anchor.rect.x: menuWidth
    anchor.rect.y: -implicitHeight // open upward (taskbar is at the bottom)
    implicitWidth: 700
    implicitHeight: 470
    color: "transparent"

    function appsFor(cat) {
        for (var i = 0; i < programs.length; i++)
            if (programs[i].category === cat)
                return programs[i].apps;
        return [];
    }
    function clampY(v, h) {
        return Math.max(0, Math.min(v, menuArea.height - h));
    }

    /*=== Inline building blocks ===*/

    // Raised (or sunken) 2-tone Win95 bevel over the parent.
    component Raised: Item {
        id: rz
        property bool sunken: false
        property int bw: 2
        property color tl: sunken ? Config.colors.shadow : Config.colors.highlight
        property color br: sunken ? Config.colors.highlight : Config.colors.shadow
        anchors.fill: parent
        Rectangle {
            anchors { left: parent.left; right: parent.right; top: parent.top }
            height: rz.bw
            color: rz.tl
        }
        Rectangle {
            anchors { left: parent.left; top: parent.top; bottom: parent.bottom }
            width: rz.bw
            color: rz.tl
        }
        Rectangle {
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
            height: rz.bw
            color: rz.br
        }
        Rectangle {
            anchors { right: parent.right; top: parent.top; bottom: parent.bottom }
            width: rz.bw
            color: rz.br
        }
    }

    // Etched Win95 menu separator.
    component Sep: Item {
        Layout.fillWidth: true
        implicitHeight: 8
        Rectangle {
            y: 3
            anchors { left: parent.left; right: parent.right }
            height: 1
            color: Config.colors.shadow
        }
        Rectangle {
            y: 4
            anchors { left: parent.left; right: parent.right }
            height: 1
            color: Config.colors.highlight
        }
    }

    // One menu row: icon (image or glyph) + label + optional cascade arrow,
    // navy/white highlight on hover.
    component MenuItem: Item {
        id: mi
        property string label: ""
        property string glyph: ""
        property string img: ""
        property bool cascade: false
        property bool hovered: hh.hovered
        signal triggered()

        Layout.fillWidth: true
        implicitHeight: 24

        Rectangle {
            anchors.fill: parent
            color: mi.hovered ? Config.colors.accent : "transparent"
        }
        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 6
            anchors.rightMargin: 4
            spacing: 8
            Image {
                visible: mi.img !== ""
                source: mi.img
                sourceSize.width: 16
                sourceSize.height: 16
                Layout.preferredWidth: 16
                Layout.preferredHeight: 16
                fillMode: Image.PreserveAspectFit
                asynchronous: true
            }
            Text {
                visible: mi.img === "" && mi.glyph !== ""
                text: mi.glyph
                font.family: iconFont.name
                font.pixelSize: 16
                color: mi.hovered ? Config.colors.highlight : Config.colors.text
                Layout.preferredWidth: 16
                horizontalAlignment: Text.AlignHCenter
            }
            Text {
                text: mi.label
                font.family: fontMonaco.name
                font.pixelSize: 14
                color: mi.hovered ? Config.colors.highlight : Config.colors.text
                Layout.fillWidth: true
                elide: Text.ElideRight
            }
            Text {
                visible: mi.cascade
                text: "" // chevron_right
                font.family: iconFont.name
                font.pixelSize: 16
                color: mi.hovered ? Config.colors.highlight : Config.colors.text
            }
        }
        HoverHandler {
            id: hh
        }
        TapHandler {
            onTapped: mi.triggered()
        }
    }

    // A bevelled menu column; children go in its ColumnLayout. Eats its own
    // clicks so only empty popup area closes the menu.
    component MenuColumn: Rectangle {
        id: colRoot
        default property alias _content: colLayout.data
        color: Config.colors.base
        implicitWidth: 206
        implicitHeight: colLayout.implicitHeight + 6
        MouseArea {
            anchors.fill: parent
        }
        Raised {}
        ColumnLayout {
            id: colLayout
            anchors { left: parent.left; right: parent.right; top: parent.top }
            anchors.margins: 3
            spacing: 0
        }
    }

    /*=== Menu ===*/
    Item {
        id: menuArea
        anchors.fill: parent
        opacity: 0

        // Click on empty popup area closes everything.
        MouseArea {
            anchors.fill: parent
            onClicked: root.closeCallback()
        }

        // Banner + main column, pinned bottom-left.
        Rectangle {
            id: mainFrame
            anchors.left: parent.left
            anchors.bottom: parent.bottom
            width: 44 + 202
            height: mainCol.implicitHeight + 6
            color: Config.colors.base

            MouseArea {
                anchors.fill: parent
            }
            Raised {}

            Rectangle {
                id: banner
                anchors { left: parent.left; top: parent.top; bottom: parent.bottom }
                width: 44
                gradient: Gradient {
                    GradientStop { position: 0.0; color: Config.colors.accent } // navy
                    GradientStop { position: 1.0; color: "#1084d0" } // Win95 light-blue end
                }
                // "Nix OS" set in Libre Franklin (ITC Franklin Gothic revival =
                // the Windows 95 logo face), reading bottom-to-top like the
                // "Windows 95" banner: heavy "Nix", lighter "OS". Centred in the
                // strip (centerIn + rotation around own centre) so it can't
                // overflow and keeps even padding on both sides.
                Row {
                    anchors.centerIn: parent
                    rotation: -90
                    transformOrigin: Item.Center
                    spacing: 7
                    Text {
                        text: "Nix"
                        font.family: fontFranklinBlack.name
                        font.weight: Font.Black
                        font.pixelSize: 22
                        color: "white"
                    }
                    Text {
                        text: "OS"
                        font.family: fontFranklin.name
                        font.weight: Font.Normal
                        font.pixelSize: 22
                        color: "white"
                    }
                }
            }

            ColumnLayout {
                id: mainCol
                anchors { left: banner.right; right: parent.right; top: parent.top }
                anchors.margins: 3
                spacing: 0

                MenuItem {
                    label: "Programs"
                    glyph: ""
                    cascade: true
                    onHoveredChanged: if (hovered) {
                        root.openL1 = "programs";
                        root.openCat = "";
                        root.l1Y = mapToItem(menuArea, 0, 0).y;
                    }
                }
                MenuItem {
                    label: "Run…"
                    glyph: ""
                    onHoveredChanged: if (hovered)
                        root.openL1 = "";
                    onTriggered: root.runRequested()
                }
                MenuItem {
                    label: "Settings"
                    glyph: ""
                    onHoveredChanged: if (hovered)
                        root.openL1 = "";
                    onTriggered: {
                        Config.openSettingsWindow = true;
                        root.closeCallback();
                    }
                }
                Sep {}
                MenuItem {
                    label: "Shut Down…"
                    glyph: ""
                    cascade: true
                    onHoveredChanged: if (hovered) {
                        root.openL1 = "shutdown";
                        root.openCat = "";
                        root.l1Y = mapToItem(menuArea, 0, 0).y;
                    }
                }
            }
        }

        // Programs → categories.
        MenuColumn {
            id: catCol
            visible: root.openL1 === "programs"
            x: mainFrame.width
            y: root.clampY(root.l1Y, height)
            Repeater {
                model: root.programs
                MenuItem {
                    required property var modelData
                    label: modelData.category
                    img: Quickshell.iconPath("folder", true)
                    glyph: ""
                    cascade: true
                    onHoveredChanged: if (hovered) {
                        root.openCat = modelData.category;
                        root.l2Y = mapToItem(menuArea, 0, 0).y;
                    }
                }
            }
        }

        // Category → apps.
        MenuColumn {
            id: appCol
            visible: root.openL1 === "programs" && root.openCat !== ""
            implicitWidth: 230
            x: mainFrame.width + catCol.width
            y: root.clampY(root.l2Y, height)
            Repeater {
                model: root.appsFor(root.openCat)
                MenuItem {
                    required property var modelData
                    label: modelData.name
                    img: Utils.AppSearch.iconFor(modelData.icon)
                    glyph: ""
                    onTriggered: {
                        modelData.execute();
                        root.closeCallback();
                    }
                }
            }
        }

        // Shut Down submenu.
        MenuColumn {
            id: powerCol
            visible: root.openL1 === "shutdown"
            implicitWidth: 170
            x: mainFrame.width
            y: root.clampY(root.l1Y, height)
            // Save the session (apps per workspace) right before exiting, so a
            // menu logout/reboot/shutdown captures the exact final state. See
            // home/programs/sway-session.nix.
            MenuItem {
                label: "Log Out"
                glyph: ""
                onTriggered: {
                    Quickshell.execDetached(["sh", "-c", "sway-session-save; swaymsg exit"]);
                    root.closeCallback();
                }
            }
            MenuItem {
                label: "Lock"
                glyph: ""
                onTriggered: {
                    Quickshell.execDetached(["swaylock", "-f"]);
                    root.closeCallback();
                }
            }
            MenuItem {
                label: "Reboot"
                glyph: ""
                onTriggered: {
                    Quickshell.execDetached(["sh", "-c", "sway-session-save; systemctl reboot"]);
                    root.closeCallback();
                }
            }
            MenuItem {
                label: "Shut Down"
                glyph: ""
                onTriggered: {
                    Quickshell.execDetached(["sh", "-c", "sway-session-save; systemctl poweroff"]);
                    root.closeCallback();
                }
            }
        }
    }

    /*=== Animations ===*/
    OpacityAnimator {
        id: openAnimation
        target: menuArea
        from: 0
        to: 1
        duration: 120
        easing.type: Easing.OutCubic
    }
    OpacityAnimator {
        id: closeAnimation
        target: menuArea
        from: 1
        to: 0
        duration: 80
        easing.type: Easing.InOutQuad
        onFinished: root.visible = false
    }

    function openStartMenu() {
        root.visible = true;
        root.openL1 = "";
        root.openCat = "";
        root.programs = Utils.AppSearch.programsByCategory();
        openAnimation.start();
    }

    function closeStartMenu() {
        closeAnimation.start();
    }
}
