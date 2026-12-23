import QtQuick
import QtQuick.Layouts

Sheet {
    id: view
    property var stats: ({})
    property int days: 7
    property int serial: 0
    function reload() {
        let n = ++serial;
        app.call("summary", {
            days: days
        }, r => {
            if (view && n === serial)
                stats = r;
        }, false);
    }
    Component.onCompleted: reload()
    Metrics {
        stats: view.stats
        Layout.fillWidth: true
    }
    RowLayout {
        spacing: 18
        Layout.fillWidth: true
        Trend {
            Layout.fillWidth: true
            Layout.preferredWidth: 570
            Layout.preferredHeight: 284
            stats: view.stats
            onChange: count => {
                view.days = count;
                view.reload();
            }
        }
        Breakdown {
            Layout.fillWidth: true
            Layout.preferredWidth: 418
            Layout.minimumWidth: 326
            Layout.preferredHeight: 284
            values: view.stats.categories || ({})
        }
    }
    Card {
        Layout.fillWidth: true
        Layout.preferredHeight: 68 + 38 + Math.max(1, (view.stats.latest || []).length) * 61 + 12
        Column {
            x: 1
            width: parent.width - 2
            RowLayout {
                height: 68
                width: parent.width
                Txt {
                    text: "Последние заявки"
                    strong: true
                    px: 17
                    Layout.leftMargin: 20
                    Layout.fillWidth: true
                }
                Act {
                    text: "Все заявки"
                    glyph: "arrow"
                    kind: "link"
                    Layout.rightMargin: 14
                    onClicked: app.go("Tickets")
                }
            }
            TicketLine {
                head: true
                width: parent.width
            }
            Repeater {
                model: view.stats.latest || []
                TicketLine {
                    required property var modelData
                    record: modelData
                    width: parent.width
                }
            }
            Txt {
                visible: view.stats.total === 0
                text: "Заявок пока нет. Нажмите «Новая заявка», чтобы создать первую."
                width: parent.width
                height: 60
                color: "#718099"
                horizontalAlignment: Text.AlignHCenter
            }
        }
    }
}
