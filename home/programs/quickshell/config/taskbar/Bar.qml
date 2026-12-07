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
                Item {
                    id: taskbarBackground
                    anchors.fill: parent
                    NewBorder {
                        commonBorderWidth: 4
                        commonBorder: false
                        lBorderwidth: 10
                        rBorderwidth: 1
                        tBorderwidth: 10
                        bBorderwidth: 1
                        borderColor: Config.colors.shadow
                    }
                    NewBorder {
                        commonBorderWidth: 4
                        commonBorder: false
                        lBorderwidth: 10
                        rBorderwidth: 10
                        tBorderwidth: 1
                        bBorderwidth: 10
                        borderColor: Config.colors.highlight
                    }

                    Rectangle {
                        id: barBackground
                        anchors {
                            fill: parent
                            margins: 0
                        }
                        color: "transparent"
                        radius: 0
                        border.width: 1
                        border.color: Config.colors.outline
                    }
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
                Workspaces {
                    id: workspaces
                    anchors.left: startButton.right
                    anchors.leftMargin: 8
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
                Popups.AppLauncher {
                    id: appLauncher
                    closeCallback: taskbar.closeAllPopups
                    menuWidth: taskbar.width / 2
                    popupWidth: 500
                    screenHeight: modelData.height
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
                }

                /*=== ============================= ===*/

                /*=== Clock (far right, sunken frame) — Win95 ===*/
                Item {
                    id: clockArea
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.right: parent.right
                    anchors.rightMargin: 12
                    height: parent.height - root.wellInset
                    width: clock.width + 20
                    Rectangle {
                        anchors.fill: parent
                        anchors.bottomMargin: -2
                        color: "transparent"
                        Rectangle {
                            anchors.fill: parent
                            color: Config.colors.shadow
                        }
                        Rectangle {
                            anchors.fill: parent
                            color: "transparent"
                            border.width: 1
                            z: -5
                            anchors.margins: -1
                            anchors.bottomMargin: 1
                        }
                    }
                    ClockWidget {
                        id: clock
                        anchors.centerIn: parent
                    }
                }

                /*=== LOCAL FORK (Chicago95): scratchpad indicator ===*/
                Scratchpad {
                    id: scratchpad
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.right: test.left
                    anchors.rightMargin: scratchpad.visible ? 6 : 0
                }
                /*=== ============================== ===*/

                /*=== System Tray & Background for it ===*/
                Item {
                    id: test
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.right: clockArea.left
                    anchors.rightMargin: 6
                    height: parent.height - root.wellInset
                    width: sysTray.width + 18
                    Rectangle {
                        id: background
                        anchors.fill: test

                        anchors.bottomMargin: -2
                        color: "transparent"
                        Rectangle {
                            anchors.fill: background
                            border.width: 0
                            color: Config.colors.shadow
                        }
                        Rectangle {
                            anchors.fill: background
                            color: "transparent"
                            border.width: 1
                            z: -5
                            anchors.margins: -1
                            anchors.bottomMargin: 1
                        }
                    }
                    SysTray {
                        id: sysTray
                    }
                }
                /*=== =============================== ===*/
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
