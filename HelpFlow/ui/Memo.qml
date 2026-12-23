import QtQuick
import QtQuick.Controls.Basic

ScrollView {
    id: v
    property alias value: input.text
    property alias prompt: input.placeholderText
    property alias locked: input.readOnly
    property alias field: input
    signal edited
    clip: true
    ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
    background: Rectangle {
        color: input.readOnly ? "#f6f8fc" : "white"
        border.color: input.activeFocus ? "#5275fa" : "#dae1eb"
        border.width: input.activeFocus ? 2 : 1
        radius: 10
    }
    TextArea {
        id: input
        font.family: "Inter"
        font.pixelSize: 14
        wrapMode: TextEdit.Wrap
        selectByMouse: true
        textFormat: TextEdit.PlainText
        padding: 12
        rightPadding: 18
        color: "#1d2941"
        placeholderTextColor: "#8792a7"
        background: null
        onTextChanged: v.edited()
    }
}
