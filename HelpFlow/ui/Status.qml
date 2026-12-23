import QtQuick
import QtQuick.Layouts

Rectangle {
    id: badge
    property string label: "Новая"
    property int idx: Math.max(0, statuses.indexOf(label))
    implicitWidth: caption.implicitWidth + 32
    implicitHeight: 26
    radius: 13
    color: ["#ebf1ff", "#fff3d8", "#def7ee", "#edf0f5"][idx]
    Row {
        anchors.centerIn: parent
        spacing: 6
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: 6
            height: 6
            radius: 3
            color: caption.color
        }
        Txt {
            id: caption
            text: badge.label
            color: ["#345add", "#995b08", "#097f66", "#5d6a81"][badge.idx]
            px: 12
            strong: true
        }
    }
}
