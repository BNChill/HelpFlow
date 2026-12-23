import QtQuick

Rectangle {
    id: gauge
    property real amount: 0
    property color ink: "#4164ee"
    implicitHeight: 7
    radius: height / 2
    color: "#ebeff7"
    Rectangle {
        id: part
        radius: parent.radius
        height: parent.height
        width: Math.max(0, Math.min(1, gauge.amount)) * parent.width
        color: gauge.ink
        Behavior on width {
            NumberAnimation {
                duration: app.ms(360)
                easing.type: Easing.OutCubic
            }
        }
    }
}
