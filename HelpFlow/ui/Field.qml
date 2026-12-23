import QtQuick
import QtQuick.Controls.Basic

TextField {
    id: f
    property bool secret: false
    property bool reveal: false
    property string glyph: ""
    implicitHeight: 44
    font.family: "Inter"
    font.pixelSize: 14
    leftPadding: glyph ? 41 : 14
    rightPadding: secret ? 44 : 12
    selectByMouse: true
    maximumLength: secret ? 256 : 254
    color: "#1b233b"
    placeholderTextColor: "#8792a7"
    selectionColor: "#4266f6"
    echoMode: secret && !reveal ? TextInput.Password : TextInput.Normal
    background: Rectangle {
        radius: 10
        color: f.readOnly ? "#f6f8fc" : "#ffffff"
        border.width: f.activeFocus ? 2 : 1
        border.color: f.activeFocus ? "#5275fa" : (f.hovered ? "#b6c5e4" : "#dae1eb")
        Behavior on border.color {
            ColorAnimation {
                duration: app.ms(125)
            }
        }
    }
    Icon {
        visible: !!f.glyph
        glyph: f.glyph
        size: 18
        ink: "#78879d"
        x: 14
        anchors.verticalCenter: parent.verticalCenter
    }
    Act {
        visible: f.secret
        anchors.right: parent.right
        anchors.rightMargin: 3
        anchors.verticalCenter: parent.verticalCenter
        implicitHeight: 34
        glyph: f.reveal ? "hide" : "eye"
        kind: "ghost"
        hint: f.reveal ? "Скрыть пароль" : "Показать пароль"
        onClicked: f.reveal = !f.reveal
    }
}
