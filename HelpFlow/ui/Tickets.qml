import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

Item {
    id: view
    property var stats: ({
            rows: [],
            page: 0,
            total: 0
        })
    property int serial: 0
    property int page: 0
    function focusSearch() {
        search.forceActiveFocus();
        search.selectAll();
    }
    function reload() {
        let n = ++serial;
        app.call("list", {
            query: search.text,
            status: status.currentIndex > 0 ? status.currentText : "",
            category: category.currentIndex > 0 ? category.currentText : "",
            sort: ["created", "urgency", "title", "updated", "oldest"][order.currentIndex],
            page: page,
            mine: mine.checked
        }, r => {
            if (view && n === serial) {
                stats = r;
                page = r.page;
                list.positionViewAtBeginning();
            }
        }, false);
    }
    function reset() {
        page = 0;
        reload();
    }
    Component.onCompleted: {
        if (categories.indexOf(app.preset) >= 0)
            category.currentIndex = 1 + categories.indexOf(app.preset);
        if (status.model.indexOf(app.preset) > 0)
            status.currentIndex = status.model.indexOf(app.preset);
        reload();
    }
    Timer {
        id: delay
        interval: 190
        onTriggered: view.reset()
    }
    ColumnLayout {
        anchors.fill: parent
        anchors.margins: app.compact ? 20 : 30
        spacing: 16
        RowLayout {
            Layout.fillWidth: true
            spacing: 10
            Field {
                id: search
                objectName: "search"
                Layout.fillWidth: true
                implicitHeight: 40
                glyph: "search"
                placeholderText: "Тема, имя или номер"
                onTextEdited: delay.restart()
                onAccepted: {
                    delay.stop();
                    view.reset();
                }
            }
            Pick {
                id: category
                model: ["Все категории"].concat(categories)
                onActivated: view.reset()
            }
            Pick {
                id: status
                model: ["Все статусы"].concat(statuses).concat(["Открытые", "Завершённые"])
                implicitWidth: 144
                onActivated: view.reset()
            }
            Pick {
                id: order
                model: ["Сначала новые", "По срочности", "По теме", "По обновлению", "Сначала старые"]
                implicitWidth: 165
                onActivated: view.reset()
            }
        }
        Card {
            Layout.fillWidth: true
            Layout.fillHeight: true
            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 1
                spacing: 0
                RowLayout {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 65
                    spacing: 10
                    Txt {
                        text: "Реестр заявок"
                        strong: true
                        px: 17
                        Layout.leftMargin: 20
                    }
                    Txt {
                        text: String(view.stats.total)
                        color: "#6a7a94"
                        px: 15
                    }
                    Item {
                        Layout.fillWidth: true
                    }
                    Act {
                        kind: "link"
                        text: "Сбросить"
                        visible: !!search.text || status.currentIndex > 0 || category.currentIndex > 0 || order.currentIndex > 0 || mine.checked
                        onClicked: {
                            search.clear();
                            category.currentIndex = 0;
                            status.currentIndex = 0;
                            order.currentIndex = 0;
                            mine.checked = false;
                            view.reset();
                        }
                    }
                    Act {
                        id: mine
                        visible: app.user?.role !== "employee"
                        text: "Назначены мне"
                        checkable: true
                        kind: checked ? "soft" : "ghost"
                        glyph: checked ? "check" : "user"
                        onClicked: view.reset()
                        Layout.rightMargin: 14
                    }
                }
                TicketLine {
                    head: true
                    Layout.fillWidth: true
                    Layout.preferredHeight: 38
                }
                ListView {
                    id: list
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    model: view.stats.rows
                    boundsBehavior: Flickable.StopAtBounds
                    delegate: TicketLine {
                        required property var modelData
                        record: modelData
                        width: list.width
                    }
                    ScrollBar.vertical: ScrollBar {}
                    Txt {
                        visible: !list.count
                        anchors.centerIn: parent
                        color: "#6b7891"
                        text: "Нет заявок по этим условиям"
                    }
                    populate: Transition {
                        NumberAnimation {
                            property: "opacity"
                            from: .2
                            to: 1
                            duration: app.ms(175)
                        }
                    }
                }
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 1
                    color: "#edf1f6"
                }
                RowLayout {
                    Layout.preferredHeight: 55
                    Layout.fillWidth: true
                    Txt {
                        Layout.leftMargin: 20
                        Layout.fillWidth: true
                        text: "На странице " + list.count + " из " + view.stats.total
                        px: 13
                        color: "#697790"
                    }
                    Act {
                        glyph: "left"
                        hint: "Назад"
                        kind: "ghost"
                        enabled: view.page > 0
                        onClicked: {
                            view.page--;
                            view.reload();
                        }
                    }
                    Txt {
                        text: (view.page + 1) + " / " + Math.max(1, Math.ceil(view.stats.total / 40))
                        px: 13
                    }
                    Act {
                        glyph: "right"
                        hint: "Далее"
                        kind: "ghost"
                        enabled: 40 * (view.page + 1) < view.stats.total
                        onClicked: {
                            view.page++;
                            view.reload();
                        }
                        Layout.rightMargin: 12
                    }
                }
            }
        }
    }
}
