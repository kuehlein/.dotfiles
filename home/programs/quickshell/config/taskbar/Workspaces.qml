import Quickshell.I3
import QtQuick
import QtQuick.Layouts

import ".."
import "../utils" as Utils

/* [nixos fork] Hybrid Win95 task buttons, grouped by workspace. Each tab is a
 * wide raised button labelled like a Win95 taskbar button — the workspace
 * number, then the icon + title of that workspace's representative window (the
 * focused one if present, else the first), with a "+N" when the workspace
 * holds more than one window. The active workspace is drawn sunken. Window
 * data comes from SwayTree; the workspace list + focus + switching from
 * Quickshell.I3. */
RowLayout {
    id: workspaces
    spacing: 4

    property var currentWorkspaces: I3.workspaces.values
        .filter(w => w.monitor && w.monitor.name === taskbar.screen.name)
        .sort((a, b) => a.number - b.number)
    property int focusedWs: I3.focusedWorkspace ? I3.focusedWorkspace.number : -1

    Repeater {
        model: workspaces.currentWorkspaces
        delegate: Item {
            id: tab
            required property var modelData
            property bool active: modelData.number === workspaces.focusedWs
            property var wins: SwayTree.windowsFor(modelData.number)
            // Representative window: the focused one if this workspace has it,
            // else the first. Its icon + title label the button.
            property var repWin: {
                for (var i = 0; i < wins.length; i++)
                    if (wins[i].focused)
                        return wins[i];
                return wins.length > 0 ? wins[0] : null;
            }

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
                    renderType: Text.NativeRendering
                    font.pixelSize: Config.settings.bar.fontSize
                    color: Config.colors.text
                    Layout.leftMargin: 4
                }
                Image {
                    visible: source != ""
                    source: tab.repWin ? Utils.AppSearch.iconFor(tab.repWin.appId) : ""
                    sourceSize.width: 16
                    sourceSize.height: 16
                    Layout.preferredWidth: 16
                    Layout.preferredHeight: 16
                    fillMode: Image.PreserveAspectFit
                    asynchronous: true
                }
                Text {
                    visible: text.length > 0
                    text: tab.repWin ? tab.repWin.title : ""
                    font.family: fontMonaco.name
                    renderType: Text.NativeRendering
                    font.pixelSize: Config.settings.bar.fontSize
                    color: Config.colors.text
                    elide: Text.ElideRight
                    Layout.maximumWidth: 150
                    Layout.rightMargin: tab.wins.length > 1 ? 0 : 4
                }
                Text {
                    visible: tab.wins.length > 1
                    text: "+" + (tab.wins.length - 1)
                    font.family: fontMonaco.name
                    renderType: Text.NativeRendering
                    font.pixelSize: Config.settings.bar.fontSize
                    color: Config.colors.shadow
                    Layout.rightMargin: 4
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
