import Quickshell
import Quickshell.I3
import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

import ".."
import "../utils" as Utils

/* [nixos fork] Win95-style workspace tabs, labelled with their *content*:
 * each tab shows its workspace number + the app icons of the windows on it,
 * and the active tab additionally shows the focused window's title. The active
 * tab is drawn sunken. Window/content data comes from SwayTree; the workspace
 * list + focus + switching come from Quickshell.I3. */
RowLayout {
    id: workspaces
    spacing: 4

    property var currentWorkspaces: I3.workspaces.values
        .filter(w => w.monitor && w.monitor.name === taskbar.screen.name)
        .sort((a, b) => a.number - b.number)
    property int focusedWs: I3.focusedWorkspace ? I3.focusedWorkspace.number : -1
    property int maxTabIcons: 5 // app icons shown per tab before a "+N" overflow

    Repeater {
        model: workspaces.currentWorkspaces
        delegate: Item {
            id: tab
            required property var modelData
            property bool active: modelData.number === workspaces.focusedWs
            property var wins: SwayTree.windowsFor(modelData.number)

            Layout.alignment: Qt.AlignVCenter
            implicitHeight: 27
            implicitWidth: row.implicitWidth + 14

            Rectangle {
                anchors.fill: parent
                color: Config.colors.base
            }
            Bevel { sunken: tab.active }

            RowLayout {
                id: row
                anchors.centerIn: parent
                anchors.horizontalCenterOffset: tab.active ? 1 : 0
                anchors.verticalCenterOffset: tab.active ? 1 : 0
                spacing: 5

                Text {
                    text: tab.modelData.number
                    font.family: fontMonaco.name
                    font.styleStrategy: Font.NoAntialias
                    font.pixelSize: Config.settings.bar.fontSize
                    color: Config.colors.text
                    Layout.leftMargin: 3
                }
                Repeater {
                    model: tab.wins.slice(0, workspaces.maxTabIcons)
                    delegate: Image {
                        required property var modelData
                        source: Utils.AppSearch.iconFor(modelData.appId)
                        sourceSize.width: 16
                        sourceSize.height: 16
                        Layout.preferredWidth: 16
                        Layout.preferredHeight: 16
                        fillMode: Image.PreserveAspectFit
                        asynchronous: true
                        visible: source != ""
                    }
                }
                Text {
                    visible: tab.wins.length > workspaces.maxTabIcons
                    text: "+" + (tab.wins.length - workspaces.maxTabIcons)
                    font.family: fontMonaco.name
                    font.styleStrategy: Font.NoAntialias
                    font.pixelSize: Config.settings.bar.fontSize
                    color: Config.colors.text
                }
                Text {
                    visible: tab.active && SwayTree.focusedTitle.length > 0
                    text: SwayTree.focusedTitle
                    font.family: fontMonaco.name
                    font.styleStrategy: Font.NoAntialias
                    font.pixelSize: Config.settings.bar.fontSize
                    color: Config.colors.text
                    elide: Text.ElideRight
                    Layout.maximumWidth: 180
                    Layout.rightMargin: 3
                }
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: I3.dispatch("workspace number " + tab.modelData.number)
            }
        }
    }
}
