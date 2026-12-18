// Chicago95 SDDM theme — Qt6 port of grassmunk's Qt5 theme (QtQuick.Controls 1.4
// won't load on Qt6 sddm). Reuses the original SVG assets; the username field is a
// Win95 combobox (profiles as options, last user default); background is charcoal.
import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import SddmComponents 2.0 as Sddm

Rectangle {
    id: container
    width: 1024
    height: 768
    color: "#1b1b1b" // charcoal (stock theme used Win95 teal #008080)

    property string uiFont: "W95FA"

    // Land focus in the password field so you can type immediately (the username is
    // already selected); Enter there submits via password.onAccepted below.
    Component.onCompleted: password.forceActiveFocus()

    Sddm.TextConstants {
        id: textConstants
    }

    Connections {
        target: sddm
        function onLoginFailed() {
            password.text = "";
            password.focus = true;
        }
    }

    Sddm.Background {
        anchors.fill: parent
        source: config.background
        fillMode: Image.PreserveAspectCrop
    }

    // ---- the "Enter Network Password" dialog ----
    Rectangle {
        id: dialog
        width: 640
        height: 175
        anchors.centerIn: parent
        color: "transparent"

        BorderImage {
            anchors.fill: parent
            border {
                left: 3
                right: 4
                top: 3
                bottom: 4
            }
            smooth: false
            source: "greeter.svg"
        }

        // ---- navy title bar ----
        Rectangle {
            id: titleBar
            anchors {
                left: parent.left
                right: parent.right
                top: parent.top
                // Equal 1px reveal of the silver frame on each inner side. greeter.svg
                // is asymmetric (2px white highlight left/top, 4px gray+black shadow
                // right/bottom), so the margins differ to sit the bar 1px inside each
                // bevel; the original margins:3 overlapped the heavier right shadow.
                leftMargin: 3
                rightMargin: 5
                topMargin: 3
            }
            height: 19
            color: "#000080"

            Text {
                anchors {
                    left: parent.left
                    verticalCenter: parent.verticalCenter
                    leftMargin: 5
                }
                text: "Enter Network Password"
                color: "#ffffff"
                font.bold: true
                font.family: container.uiFont
                font.pixelSize: 12
            }
            Row {
                anchors {
                    right: parent.right
                    verticalCenter: parent.verticalCenter
                    rightMargin: 2
                }
                spacing: 2
                Image {
                    anchors.verticalCenter: parent.verticalCenter
                    source: "help.svg"
                }
                Image {
                    anchors.verticalCenter: parent.verticalCenter
                    source: "close.svg"
                    MouseArea {
                        anchors.fill: parent
                        onClicked: sddm.powerOff()
                    }
                }
            }
        }

        // ---- body ----
        Image {
            id: logo
            source: "start.png"
            anchors {
                left: parent.left
                top: titleBar.bottom
                leftMargin: 20
                topMargin: 24
            }
        }

        Text {
            id: msg
            anchors {
                left: logo.right
                top: titleBar.bottom
                leftMargin: 18
                topMargin: 14
            }
            text: "Enter your network password for Microsoft Networking."
            color: "#000000"
            font.family: container.uiFont
            font.pixelSize: 12
        }

        GridLayout {
            id: fields
            anchors {
                left: logo.right
                top: msg.bottom
                leftMargin: 18
                topMargin: 12
            }
            columns: 2
            rowSpacing: 6
            columnSpacing: 8

            Label {
                text: "User name"
                color: "#000000"
                font.family: container.uiFont
                font.pixelSize: 12
                Layout.alignment: Qt.AlignRight
            }
            // Win95 username combobox — profiles as options, last user default.
            ComboBox {
                id: userCombo
                model: userModel
                textRole: "name"
                currentIndex: userModel.lastIndex
                Layout.preferredWidth: 220
                Layout.preferredHeight: 24
                font.family: container.uiFont
                font.pixelSize: 12

                contentItem: Text {
                    leftPadding: 4
                    text: userCombo.displayText
                    color: "#000000"
                    font: userCombo.font
                    verticalAlignment: Text.AlignVCenter
                    elide: Text.ElideRight
                }
                indicator: Image {
                    x: userCombo.width - width - 3
                    y: (userCombo.height - height) / 2
                    source: "combo-indicator.svg"
                }
                background: BorderImage {
                    border {
                        left: 2
                        right: 2
                        top: 2
                        bottom: 2
                    }
                    smooth: false
                    source: "entry.svg"
                }
                // Win95 dropdown list: compact rows, white well, navy selection.
                delegate: ItemDelegate {
                    id: userItem
                    width: userCombo.width
                    height: 18
                    padding: 0
                    highlighted: userCombo.highlightedIndex === index
                    contentItem: Text {
                        leftPadding: 4
                        text: model[userCombo.textRole]
                        color: userItem.highlighted ? "#ffffff" : "#000000"
                        font.family: container.uiFont
                        font.pixelSize: 12
                        verticalAlignment: Text.AlignVCenter
                        elide: Text.ElideRight
                    }
                    background: Rectangle {
                        color: userItem.highlighted ? "#000080" : "#ffffff"
                    }
                }
                popup: Popup {
                    y: userCombo.height - 1
                    width: userCombo.width
                    padding: 1
                    implicitHeight: Math.min(userList.contentHeight + 2, 150)
                    contentItem: ListView {
                        id: userList
                        clip: true
                        model: userCombo.delegateModel
                        currentIndex: userCombo.highlightedIndex
                        boundsBehavior: Flickable.StopAtBounds
                    }
                    background: Rectangle {
                        color: "#ffffff"
                        border.color: "#000000"
                        border.width: 1
                    }
                }
            }

            Label {
                text: "Password"
                color: "#000000"
                font.family: container.uiFont
                font.pixelSize: 12
                Layout.alignment: Qt.AlignRight
            }
            TextField {
                id: password
                echoMode: TextInput.Password
                passwordCharacter: "*" // authentic Win95 (bullets are a Win2000+ style)
                verticalAlignment: TextInput.AlignVCenter
                Layout.preferredWidth: 220
                Layout.preferredHeight: 24
                leftPadding: 4
                color: "#000000"
                font.family: container.uiFont
                font.pixelSize: 12
                focus: true
                onAccepted: sddm.login(userCombo.currentText, password.text, sessionCombo.currentIndex)
                background: BorderImage {
                    border {
                        left: 2
                        right: 2
                        top: 2
                        bottom: 2
                    }
                    smooth: false
                    source: password.activeFocus ? "entry-focused.svg" : "entry.svg"
                }
            }
        }

        // ---- right column: OK / Cancel / session ----
        ColumnLayout {
            anchors {
                top: titleBar.bottom
                right: parent.right
                topMargin: 18
                rightMargin: 12
            }
            spacing: 6

            // a Win95 raised button
            component W95Button: Button {
                id: btn
                Layout.preferredWidth: 80
                Layout.preferredHeight: 26
                font.family: container.uiFont
                font.pixelSize: 12
                contentItem: Text {
                    text: btn.text
                    color: "#000000"
                    opacity: btn.enabled ? 1 : 0.5
                    font: btn.font
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
                background: BorderImage {
                    border {
                        left: 2
                        right: 2
                        top: 2
                        bottom: 2
                    }
                    smooth: false
                    source: btn.down ? "button-pressed.svg" : (btn.hovered ? "button-hover.svg" : "button.svg")
                }
            }

            W95Button {
                text: "OK"
                enabled: password.text !== ""
                onClicked: sddm.login(userCombo.currentText, password.text, sessionCombo.currentIndex)
            }
            W95Button {
                text: "Cancel"
                onClicked: sddm.powerOff()
            }
            ComboBox {
                id: sessionCombo
                model: sessionModel
                textRole: "name"
                currentIndex: sessionModel.lastIndex
                visible: sessionModel.rowCount(undefined) > 1
                Layout.preferredWidth: 80
                Layout.preferredHeight: 26
                font.family: container.uiFont
                font.pixelSize: 12
                contentItem: Text {
                    leftPadding: 4
                    text: sessionCombo.displayText
                    color: "#000000"
                    font: sessionCombo.font
                    verticalAlignment: Text.AlignVCenter
                    elide: Text.ElideRight
                }
                indicator: Image {
                    x: sessionCombo.width - width - 3
                    y: (sessionCombo.height - height) / 2
                    source: "combo-indicator.svg"
                }
                background: BorderImage {
                    border {
                        left: 2
                        right: 2
                        top: 2
                        bottom: 2
                    }
                    smooth: false
                    source: "button.svg"
                }
            }
        }
    }
}
