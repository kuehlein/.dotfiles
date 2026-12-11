import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import QtQuick

import "../popups" as Popups
import ".."

Scope {
    // Taskbar variants, we have one taskber per screen.
    Variants {
        model: Quickshell.screens
        Item {
            id: root
            required property var modelData
            property int currentPopup: Config.SystemPopup.None
            // Win95 taskbar geometry (hoisted from scattered literals).
            readonly property int barHeight: 35
            readonly property int wellInset: 8 // clock/tray well height = bar height - this

            PanelWindow {
                id: taskbar
                screen: root.modelData
                WlrLayershell.layer: WlrLayer.Bottom
                WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand

                // LOCAL EDIT (Chicago95): taskbar at the BOTTOM, like Win95.
                anchors {
                    bottom: true
                    left: true
                    right: true
                }
                implicitHeight: root.barHeight

                /*=== Taskbar Background (colors & shading) ===*/
                color: Config.colors.base
                // Win95 raised top edge: a 1px white highlight lifts the bar
                // off the desktop. The sides and bottom sit on screen edges,
                // so they need no bevel.
                Rectangle {
                    anchors { left: parent.left; right: parent.right; top: parent.top }
                    height: 1
                    color: Config.colors.highlight
                }
                /*=== ===================================== ===*/

                /*=== LOCAL FORK (Chicago95): Start button + workspace tabs ===*/
                // Win95 taskbar order: [Start][workspace tabs] .... [scratchpad][tray][clock]
                StartButton {
                    id: startButton
                    anchors.left: parent.left
                    anchors.leftMargin: 4
                    anchors.verticalCenter: parent.verticalCenter
                    isToggled: root.currentPopup == Config.SystemPopup.Startmenu
                    onClicked: {
                        if (root.currentPopup == Config.SystemPopup.None) {
                            startMenu.openStartMenu();
                            root.currentPopup = Config.SystemPopup.Startmenu;
                        } else {
                            taskbar.closeAllPopups();
                        }
                    }
                }
                Separator {
                    id: startSep
                    anchors.left: startButton.right
                    anchors.leftMargin: 6
                    anchors.verticalCenter: parent.verticalCenter
                    height: root.barHeight - 12
                }
                Workspaces {
                    id: workspaces
                    anchors.left: startSep.right
                    anchors.leftMargin: 6
                    anchors.verticalCenter: parent.verticalCenter
                }
                /*=== ============================== ===*/

                /*=== StartMenu & Other popup Stuff ===*/
                Popups.StartMenu {
                    id: startMenu
                    menuWidth: 0 // opens at the far left, above the Start button
                    closeCallback: taskbar.closeAllPopups
                    onRunRequested: {
                        taskbar.closeAllPopups();
                        appLauncher.openAppLauncher();
                        root.currentPopup = Config.SystemPopup.AppLauncher;
                    }
                }
                Popups.Osd {
                    id: osd
                    bar: taskbar
                }
                function closeAllPopups() {
                    switch (root.currentPopup) {
                    case Config.SystemPopup.Startmenu:
                        startMenu.closeStartMenu();
                        break;
                    case Config.SystemPopup.AppLauncher:
                        appLauncher.closeAppLauncher();
                        break;
                    }
                    root.currentPopup = Config.SystemPopup.None;
                }

                // Start button lives in the left cluster above. The app
                // launcher has no bar button (not a Win95 element); it's opened
                // with $mod+d via the IPC handler below, and will fold into the
                // Start menu in the next batch.
                Scope {
                    id: appLauncherIpc
                    property string screenName: taskbar.screen.name
                    IpcHandler {
                        target: "appLauncher_" + appLauncherIpc.screenName
                        function toggleAppLauncher() {
                            if (root.currentPopup == Config.SystemPopup.None) {
                                appLauncher.openAppLauncher();
                                root.currentPopup = Config.SystemPopup.AppLauncher;
                            } else {
                                taskbar.closeAllPopups();
                                root.currentPopup = Config.SystemPopup.None;
                            }
                        }
                    }
                    IpcHandler {
                        target: "osd_" + appLauncherIpc.screenName
                        function showVolume() { osd.showVolume(); }
                        function showMic() { osd.showMic(); }
                        function showBrightness() { osd.showBrightness(); }
                    }
                }

                /*=== ============================= ===*/

                /*=== LOCAL FORK (Chicago95): scratchpad indicator ===*/
                Scratchpad {
                    id: scratchpad
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.right: sysTray.left
                    anchors.rightMargin: scratchpad.visible ? 6 : 0
                }
                /*=== ============================== ===*/

                /*=== Notification area (Chicago95): flat status icons, then the
                     clock alone in its own sunken box at the far right. Matches
                     the Chicago95 panel, where only the clock plugin is framed. ===*/
                Item {
                    id: clockWell
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.right: parent.right
                    anchors.rightMargin: 12
                    height: parent.height - root.wellInset
                    width: clock.implicitWidth + 14
                    Rectangle {
                        anchors.fill: parent
                        color: Config.colors.base
                    }
                    Bevel {
                        sunken: true
                    }
                    ClockWidget {
                        id: clock
                        anchors.centerIn: parent
                    }
                }
                SysTray {
                    id: sysTray
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.right: clockWell.left
                    anchors.rightMargin: 8
                }
                /*=== =============================== ===*/
            }

            // App launcher — a full-screen overlay. Lives here as a SIBLING of the taskbar
            // window (like `overlay` below), not nested inside it. It grabs the keyboard via
            // Exclusive focus (see AppLauncher.qml) so the search field can be typed into;
            // OnDemand wouldn't steal focus from the terminal with the taskbar also present.
            // Per-screen via the Variants.
            Popups.AppLauncher {
                id: appLauncher
                closeCallback: taskbar.closeAllPopups
                popupWidth: 500
            }

            /*=== POPUP CLOSING PANEL ===*/
            // This panel is strictly for detecting clicks
            // outside of popups in order to close them.
            PanelWindow {
                id: overlay
                screen: root.modelData
                color: "transparent"

                implicitHeight: screen.height

                // Better UX to not have it close on hotbar press? idk. TODO: Figure this out
                //implicitHeight: screen.height - taskbar.implicitHeight

                anchors {
                    bottom: true
                    left: true
                    right: true
                }

                visible: root.currentPopup != Config.SystemPopup.None ? true : false

                exclusionMode: ExclusionMode.Ignore

                MouseArea {
                    id: popupArea
                    width: Screen.width
                    height: Screen.height
                    visible: root.currentPopup != Config.SystemPopup.None ? true : false
                    onClicked: {
                        taskbar.closeAllPopups();
                    }
                }
            }
            /*=== =================== ===*/
        }
    }
}
