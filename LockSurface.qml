import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

Rectangle {
    id: root

    required property var context
    required property var theme
    required property var config
    property string wallpaperPath: ""

    readonly property var t: config.t

    color: theme.bg

    Image {
        anchors.fill: parent
        source: root.wallpaperPath !== "" ? "file://" + root.wallpaperPath : ""
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        cache: true
        visible: status === Image.Ready
        opacity: 0.35
    }

    Rectangle {
        anchors.fill: parent
        color: "#000000"
        opacity: root.wallpaperPath !== "" ? 0.45 : 0.0
    }

    Rectangle {
        anchors.fill: parent
        color: "transparent"
        border.width: 1
        border.color: theme.border
        opacity: 0.5
    }

    ColumnLayout {
        anchors.centerIn: parent
        spacing: 18

        Text {
            Layout.alignment: Qt.AlignHCenter
            text: Qt.formatDateTime(clock.date, "HH:mm")
            color: theme.fg
            font.family: config.fontFamily
            font.pixelSize: 96
            font.weight: Font.DemiBold
            renderType: Text.NativeRendering

            SystemClock {
                id: clock
                precision: SystemClock.Seconds
            }
        }

        Text {
            Layout.alignment: Qt.AlignHCenter
            text: Qt.formatDateTime(clock.date, "dddd, MMMM d")
            color: theme.dim
            font.family: config.fontFamily
            font.pixelSize: 16
            renderType: Text.NativeRendering
        }

        Item { Layout.preferredHeight: 18 }

        Rectangle {
            Layout.alignment: Qt.AlignHCenter
            Layout.preferredWidth: 420
            Layout.preferredHeight: cardCol.implicitHeight + 36
            radius: 10
            color: theme.panelBgAlpha
            border.width: 1
            border.color: passwordBox.activeFocus ? theme.borderStrong : theme.border

            ColumnLayout {
                id: cardCol
                anchors {
                    left: parent.left
                    right: parent.right
                    verticalCenter: parent.verticalCenter
                    margins: 18
                }
                spacing: 12

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: t.enterPassword
                    color: theme.dim
                    font.family: config.fontFamily
                    font.pixelSize: 12
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 42
                        radius: 6
                        color: theme.hover
                        border.width: 1
                        border.color: passwordBox.activeFocus ? theme.fg : theme.border

                        TextInput {
                            id: passwordBox
                            anchors {
                                fill: parent
                                leftMargin: 12
                                rightMargin: 12
                            }
                            verticalAlignment: TextInput.AlignVCenter
                            color: theme.fg
                            selectionColor: theme.sel
                            selectedTextColor: theme.fg
                            font.family: config.fontFamily
                            font.pixelSize: 13
                            echoMode: TextInput.Password
                            passwordCharacter: "•"
                            inputMethodHints: Qt.ImhSensitiveData
                            enabled: !root.context.unlockInProgress
                            clip: true
                            focus: true

                            onTextChanged: root.context.currentText = this.text
                            onAccepted: root.context.tryUnlock()

                            Connections {
                                target: root.context
                                function onCurrentTextChanged() {
                                    if (passwordBox.text !== root.context.currentText)
                                        passwordBox.text = root.context.currentText;
                                }
                            }
                        }

                        Text {
                            anchors {
                                left: parent.left
                                leftMargin: 12
                                verticalCenter: parent.verticalCenter
                            }
                            visible: passwordBox.text.length === 0
                            text: root.context.unlockInProgress ? t.unlocking : t.password
                            color: theme.faint
                            font.family: config.fontFamily
                            font.pixelSize: 13
                        }
                    }

                    Rectangle {
                        Layout.preferredWidth: 96
                        Layout.preferredHeight: 42
                        radius: 6
                        color: unlockMouse.pressed ? theme.sel : (unlockMouse.containsMouse ? theme.hover : theme.bg)
                        border.width: 1
                        border.color: (root.context.currentText !== "" && !root.context.unlockInProgress) ? theme.fg : theme.border
                        opacity: (root.context.currentText !== "" && !root.context.unlockInProgress) ? 1.0 : 0.6

                        Text {
                            anchors.centerIn: parent
                            text: root.context.unlockInProgress ? "..." : t.unlock
                            color: theme.fg
                            font.family: config.fontFamily
                            font.pixelSize: 12
                        }

                        MouseArea {
                            id: unlockMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            enabled: !root.context.unlockInProgress && root.context.currentText !== ""
                            onClicked: root.context.tryUnlock()
                        }
                    }
                }

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    visible: root.context.showFailure
                    text: root.context.errorMessage === "Password required" ? t.passwordRequired : t.incorrectPassword
                    color: "#d47a7a"
                    font.family: config.fontFamily
                    font.pixelSize: 11
                }
            }
        }

        Text {
            Layout.alignment: Qt.AlignHCenter
            text: t.unlockHint
            color: theme.faint
            font.family: config.fontFamily
            font.pixelSize: 10
        }
    }

    Component.onCompleted: passwordBox.forceActiveFocus()
}
