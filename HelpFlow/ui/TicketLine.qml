import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

Button {
    id: line
    property var record: ({})
    property bool head: false
    height: head ? 38 : 61
    padding: 0
    hoverEnabled: !head
    focusPolicy: head ? Qt.NoFocus : Qt.StrongFocus
    onClicked: if (!head)
        app.ticket(record.id)
    Accessible.name: head ? "Заголовки" : record.title || ""
    background: Rectangle {
        color: line.head ? "#f7f9fc" : line.down ? "#e8eeff" : line.hovered || line.visualFocus ? "#f2f6ff" : "white"
        Behavior on color {
            ColorAnimation {
                duration: app.ms(120)
            }
        }
        Rectangle {
            width: parent.width
            height: 1
            y: parent.height - 1
            color: "#eef1f6"
        }
    }
    contentItem: RowLayout {
        spacing: 12
        Txt {
            Layout.leftMargin: 20
            Layout.preferredWidth: 54
            px: 12
            color: "#74829a"
            text: line.head ? "Номер" : app.ident(line.record.id)
        }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 3
            Txt {
                Layout.fillWidth: true
                text: line.head ? "Тема и автор" : line.record.title
                strong: !line.head
                px: line.head ? 12 : 14
                color: line.head ? "#74829a" : "#24324a"
            }
            Txt {
                Layout.fillWidth: true
                visible: !line.head
                text: line.record.owner || ""
                px: 12
                color: "#79869b"
            }
        }
        Txt {
            visible: line.width > 875
            Layout.preferredWidth: 123
            text: line.head ? "Категория" : line.record.category || ""
            color: line.head ? "#74829a" : "#46536e"
            px: line.head ? 12 : 13
        }
        Item {
            Layout.preferredWidth: 106
            Layout.preferredHeight: 26
            Status {
                visible: !line.head
                label: line.record.status || ""
            }
            Txt {
                visible: line.head
                anchors.verticalCenter: parent.verticalCenter
                text: "Статус"
                px: 12
                color: "#74829a"
            }
        }
        Item {
            Layout.preferredWidth: 88
            Layout.preferredHeight: 22
            Txt {
                visible: line.head
                text: "Срочность"
                px: 12
                color: "#74829a"
                anchors.verticalCenter: parent.verticalCenter
            }
            Row {
                visible: !line.head
                spacing: 4
                anchors.verticalCenter: parent.verticalCenter
                Repeater {
                    model: 5
                    Rectangle {
                        required property int index
                        width: 6
                        height: 14
                        radius: 2
                        color: index < line.record.urgency ? (line.record.urgency > 3 ? "#ef6878" : line.record.urgency === 3 ? "#eda83e" : "#4f78ef") : "#e8ecf4"
                    }
                }
                Txt {
                    text: " " + (line.record.urgency || "")
                    px: 12
                    color: "#596780"
                }
            }
        }
        Txt {
            Layout.preferredWidth: Math.min(145, line.width * .145)
            text: line.head ? "Исполнитель" : line.record.assignee || "Не назначен"
            color: line.head || !line.record.assignee ? "#79869b" : "#46536e"
            px: line.head ? 12 : 13
        }
        Icon {
            glyph: line.head ? "" : "right"
            size: 16
            ink: "#91a0b9"
            Layout.rightMargin: 16
        }
    }
    ToolTip.visible: hovered && !head
    ToolTip.delay: 700
    ToolTip.text: head ? "" : record.title + "  ·  " + record.category + "  ·  " + app.stamp(record.created)
    HoverHandler {
        cursorShape: line.head ? Qt.ArrowCursor : Qt.PointingHandCursor
    }
}
