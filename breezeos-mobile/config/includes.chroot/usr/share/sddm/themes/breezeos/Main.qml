import QtQuick 2.15
import QtQuick.Controls 2.15
import QtQuick.Layouts 1.15
import SddmComponents 2.0

Rectangle {
    id: root
    width: 1024
    height: 600
    color: "#10182b"
    property string selectedSession: sessionModel.lastIndex >= 0 ? sessionModel.lastIndex : 0

    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0.0; color: "#10182b" }
            GradientStop { position: 1.0; color: "#263d61" }
        }
    }

    Column {
        anchors.centerIn: parent
        width: Math.min(parent.width - 40, 390)
        spacing: 18

        Text {
            text: "BreezeOS"
            color: "white"
            font.pixelSize: 42
            font.bold: true
            anchors.horizontalCenter: parent.horizontalCenter
        }
        Text {
            text: "Welcome back"
            color: "#d7e4ff"
            font.pixelSize: 17
            anchors.horizontalCenter: parent.horizontalCenter
        }

        Rectangle {
            width: parent.width
            height: 310
            radius: 28
            color: "#30ffffff"
            border.color: "#65ffffff"
            border.width: 1

            Column {
                anchors.fill: parent
                anchors.margins: 22
                spacing: 14

                TextField {
                    id: username
                    width: parent.width
                    placeholderText: "Username"
                    color: "white"
                    focus: true
                    background: Rectangle { radius: 14; color: "#25ffffff"; border.color: "#55ffffff" }
                    Keys.onReturnPressed: password.forceActiveFocus()
                }
                TextField {
                    id: password
                    width: parent.width
                    placeholderText: "Password"
                    echoMode: TextInput.Password
                    color: "white"
                    background: Rectangle { radius: 14; color: "#25ffffff"; border.color: "#55ffffff" }
                    Keys.onReturnPressed: sddm.login(username.text, password.text, sessionBox.currentIndex)
                }
                ComboBox {
                    id: sessionBox
                    width: parent.width
                    model: sessionModel
                    textRole: "name"
                }
                Button {
                    width: parent.width
                    text: "Sign in"
                    onClicked: sddm.login(username.text, password.text, sessionBox.currentIndex)
                    background: Rectangle { radius: 14; color: "#8bbcff" }
                    contentItem: Text { text: parent.text; color: "#10182b"; font.bold: true; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
                }
                Text {
                    width: parent.width
                    text: root.loginMessage
                    color: "#ffb8b8"
                    wrapMode: Text.WordWrap
                    horizontalAlignment: Text.AlignHCenter
                }
            }
        }
        Text {
            text: Qt.formatDateTime(new Date(), "dddd, d MMMM  •  hh:mm")
            color: "#d7e4ff"
            anchors.horizontalCenter: parent.horizontalCenter
        }
    }

    property string loginMessage: ""
    Connections {
        target: sddm
        function onLoginFailed() { root.loginMessage = "Sign-in failed. Check your username and password." }
        function onLoginSucceeded() { root.loginMessage = "" }
    }

    Row {
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: 18
        spacing: 10
        Button { text: "Restart"; onClicked: sddm.reboot() }
        Button { text: "Power off"; onClicked: sddm.powerOff() }
    }
}
