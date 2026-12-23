import QtQuick
import QtQuick.Layouts

ColumnLayout {
    id: r
    property string label: ""
    property string hint: ""
    property int value: 3
    property bool locked: false
    spacing: 6
    Txt {
        text: r.label
        strong: true
        px: 13
    }
    RowLayout {
        spacing: 6
        Layout.fillWidth: true
        Repeater {
            model: 5
            Act {
                required property int index
                Layout.fillWidth: true
                Layout.preferredWidth: 34
                implicitHeight: 35
                kind: r.value === index + 1 ? "primary" : "secondary"
                text: String(index + 1)
                enabled: !r.locked
                onClicked: r.value = index + 1
            }
        }
    }
    Txt {
        text: r.hint
        color: "#6c7990"
        px: 11
        Layout.fillWidth: true
    }
}
