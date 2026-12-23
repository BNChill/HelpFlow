import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

RowLayout {
    id: m
    property var stats: ({})
    spacing: 15
    Repeater {
        model: [["Всего заявок", "layers", "#395fea", "#ecf1ff", "total"], ["Открыто", "inbox", "#d88416", "#fff4da", "open"], ["Решено", "done", "#11997c", "#e0f7ef", "resolved"], ["До решения", "clock", "#8455de", "#f2ecff", "average_hours"]]
        delegate: Card {
            id: metric
            required property var modelData
            required property int index
            Layout.preferredWidth: 200
            Layout.fillWidth: true
            Layout.preferredHeight: 112
            RowLayout {
                anchors.left: parent.left
                anchors.leftMargin: 19
                anchors.right: parent.right
                anchors.rightMargin: 17
                anchors.verticalCenter: parent.verticalCenter
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 7
                    Txt {
                        text: metric.modelData[0]
                        color: "#66748c"
                        px: 13
                        Layout.fillWidth: true
                    }
                    Txt {
                        property var n: m.stats[metric.modelData[4]]
                        text: n == null ? "—" : metric.index === 3 ? Number(n).toFixed(1).replace(".", ",") + " ч" : String(n)
                        px: app.compact ? 26 : 30
                        strong: true
                        Layout.fillWidth: true
                    }
                }
                Rectangle {
                    Layout.alignment: Qt.AlignTop
                    Layout.preferredWidth: 38
                    Layout.preferredHeight: 38
                    radius: 12
                    color: metric.modelData[3]
                    Icon {
                        anchors.centerIn: parent
                        glyph: metric.modelData[1]
                        ink: metric.modelData[2]
                        size: 21
                    }
                }
            }
            HoverHandler {
                id: hover
                cursorShape: metric.index !== 3 ? Qt.PointingHandCursor : Qt.ArrowCursor
            }
            TapHandler {
                enabled: metric.index !== 3
                onTapped: app.go("Tickets", ["", "Открытые", "Завершённые"][metric.index])
            }
            color: hover.hovered && metric.index !== 3 ? "#fafbff" : "white"
            border.color: hover.hovered && metric.index !== 3 ? "#abc0ff" : "#e4e8f1"
            Behavior on border.color {
                ColorAnimation {
                    duration: app.ms(150)
                }
            }
            ToolTip.visible: hover.hovered
            ToolTip.delay: 500
            ToolTip.text: ["Все доступные вам заявки", "Новые и в работе", "Решённые и закрытые", "Среднее время до решения"][index]
        }
    }
}
