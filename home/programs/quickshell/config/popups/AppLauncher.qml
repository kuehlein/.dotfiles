import Quickshell
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic
import ".."
import "../utils" as Utils
import "../taskbar" as Taskbar

// [nixos] Win95 "Search" app launcher ($mod+d, or Start > Run...). A layer-shell
// OVERLAY, not a PopupWindow — an xdg-popup can't take the keyboard without an input
// grab that the IPC toggle never provides, which is why typing and nav silently did
// nothing. keyboardFocus Exclusive grabs the keyboard unconditionally so the field
// receives input (OnDemand won't steal focus from the terminal while the taskbar is up).
// It also captures $mod+d, so the launcher closes itself on that key (handled below). A
// sunken entry over
// a sunken white list well with flat navy-highlight rows (matching the Start menu)
// and a real Win95 scrollbar. Type to filter; the highlight follows the mouse or the
// keyboard — arrows, plus Ctrl+J/K (Qwerty) and Ctrl+N/E (Colemak DH); Enter launches,
// Esc or a click outside closes. openAppLauncher/closeAppLauncher + closeCallback/
// popupWidth are driven by taskbar/Bar.qml.
PanelWindow {
    id: root

    property int popupWidth: 500
    property var currentApps: []
    property int selectedIndex: 0
    property var closeCallback: function () {}

    screen: taskbar.screen
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    anchors {
        top: true
        left: true
        right: true
        bottom: true
    }
    color: "transparent"
    visible: false

    function moveSelection(d) {
        if (root.currentApps.length === 0)
            return;
        root.selectedIndex = Math.max(0, Math.min(root.currentApps.length - 1, root.selectedIndex + d));
        appsView.positionViewAtIndex(root.selectedIndex, ListView.Contain);
    }
    function launchSelection() {
        if (root.currentApps.length === 0)
            return;
        root.currentApps[root.selectedIndex].execute();
        root.closeCallback();
    }

    // Click outside the frame → close.
    MouseArea {
        anchors.fill: parent
        onClicked: root.closeCallback()
    }

    Rectangle {
        id: frame
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: taskbar.implicitHeight + 4 // sit just above the taskbar
        implicitWidth: root.popupWidth
        implicitHeight: 380
        color: Config.colors.base

        // Swallow clicks so clicking the frame doesn't fall through to the backdrop.
        MouseArea {
            anchors.fill: parent
        }

        PopupWindowFrame {
            id: searchFrame
            windowTitle: "Search"
            windowTitleIcon: ""
            windowTitleDecorationWidth: 190

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 9
                anchors.topMargin: 32 // clear the Win95 title bar
                spacing: 8

                // --- sunken search entry ---
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 26
                    color: Config.colors.highlight // white (Chicago95 bg_bright)
                    Taskbar.Bevel {
                        sunken: true
                    }
                    TextField {
                        id: searchInput
                        anchors.fill: parent
                        anchors.margins: 4
                        text: ""
                        font.family: fontMonaco.name // W95FA
                        font.pixelSize: 14
                        color: Config.colors.text
                        selectionColor: Config.colors.accent
                        selectedTextColor: Config.colors.highlight
                        selectByMouse: true
                        verticalAlignment: Text.AlignVCenter
                        horizontalAlignment: Text.AlignLeft
                        focus: true
                        background: Rectangle {
                            color: "transparent"
                        }

                        Component.onCompleted: searchInput.forceActiveFocus()
                        onTextChanged: {
                            root.currentApps = Utils.AppSearch.fuzzyQuery(searchInput.text);
                            root.selectedIndex = 0;
                            appsView.positionViewAtBeginning();
                        }
                        Keys.onUpPressed: root.moveSelection(-1)
                        Keys.onDownPressed: root.moveSelection(1)
                        Keys.onReturnPressed: root.launchSelection()
                        Keys.onEnterPressed: root.launchSelection()
                        Keys.onEscapePressed: root.closeCallback()
                        // Vim navigation. Ctrl+ keeps bare letters typing into the
                        // filter; both clusters bound so it tracks the system layout.
                        Keys.onPressed: event => {
                            // Exclusive keyboard focus captures $mod+d too, so sway never
                            // sees it to toggle the launcher closed — handle it here instead.
                            if ((event.modifiers & Qt.MetaModifier) && event.key === Qt.Key_D) {
                                root.closeCallback();
                                event.accepted = true;
                            } else if (event.modifiers & Qt.ControlModifier) {
                                if (event.key === Qt.Key_J || event.key === Qt.Key_N) {
                                    root.moveSelection(1);
                                    event.accepted = true;
                                } else if (event.key === Qt.Key_K || event.key === Qt.Key_E) {
                                    root.moveSelection(-1);
                                    event.accepted = true;
                                }
                            }
                        }
                    }
                }

                // --- sunken white list well: rows + Win95 scrollbar ---
                Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    color: Config.colors.highlight // white
                    Taskbar.Bevel {
                        sunken: true
                    }
                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 2
                        spacing: 0

                        ListView {
                            id: appsView
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            model: root.currentApps
                            clip: true
                            spacing: 0
                            boundsBehavior: Flickable.StopAtBounds

                            // Flat navy-highlight row (matches Start-menu MenuItem).
                            delegate: Item {
                                required property var modelData
                                required property int index
                                width: ListView.view ? ListView.view.width : 0
                                height: 24

                                readonly property bool active: index === root.selectedIndex

                                Rectangle {
                                    anchors.fill: parent
                                    color: parent.active ? Config.colors.accent : "transparent"
                                }
                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 6
                                    anchors.rightMargin: 4
                                    spacing: 8
                                    Image {
                                        source: Utils.AppSearch.getIcon(modelData.icon)
                                        sourceSize.width: 16
                                        sourceSize.height: 16
                                        Layout.preferredWidth: 16
                                        Layout.preferredHeight: 16
                                        fillMode: Image.PreserveAspectFit
                                        asynchronous: true
                                    }
                                    Text {
                                        text: modelData.name
                                        font.family: fontMonaco.name
                                        font.pixelSize: 14
                                        color: active ? Config.colors.highlight : Config.colors.text
                                        Layout.fillWidth: true
                                        elide: Text.ElideRight
                                        verticalAlignment: Text.AlignVCenter
                                    }
                                }
                                HoverHandler {
                                    onHoveredChanged: if (hovered)
                                        root.selectedIndex = index
                                }
                                TapHandler {
                                    onTapped: {
                                        modelData.execute();
                                        root.closeCallback();
                                    }
                                }
                            }
                        }

                        Win95ScrollBar {
                            Layout.fillHeight: true
                            Layout.preferredWidth: 16
                            target: appsView
                        }
                    }
                }
            }
        }
    }

    function openAppLauncher() {
        root.currentApps = Utils.AppSearch.fuzzyQuery(""); // all apps (Fuzzy all:true)
        root.selectedIndex = 0;
        searchInput.text = "";
        root.visible = true;
        appsView.positionViewAtBeginning();
        // Focus after the surface maps; doing it synchronously doesn't take.
        Qt.callLater(() => searchInput.forceActiveFocus());
    }

    function closeAppLauncher() {
        root.visible = false;
    }
}
