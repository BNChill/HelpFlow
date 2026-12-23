import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic

Item {
    id: view
    property var rows: []
    property int serial: 0
    function reload() {
        let n = ++serial;
        app.call("history", {
            query: query.text,
            action: filter.currentIndex > 0 ? filter.currentText : ""
        }, r => {
            if (view && n === serial) {
                rows = r;
                list.positionViewAtBeginning();
            }
        }, false);
    }
    Component.onCompleted: reload()
    Timer {
        id: delay
        interval: 180
        onTriggered: view.reload()
    }
    ColumnLayout {
        anchors.fill: parent
        anchors.margins: app.compact ? 20 : 30
        spacing: 17
        RowLayout {
            Layout.fillWidth: true
            spacing: 12
            Field {
                id: query
                implicitHeight: 40
                Layout.fillWidth: true
                glyph: "search"
                placeholderText: "Событие, имя, номер заявки или результат"
                onTextEdited: delay.restart()
                onAccepted: view.reload()
            }
            Pick {
                id: filter
                implicitWidth: 246
                model: ["Все действия", "Запрос к агенту", "Создание заявки", "Изменение заявки", "Удаление заявки", "ИИ-классификация", "Сравнение вариантов", "Экспорт отчёта", "Отправка отчёта", "Изменение профиля", "Смена пароля", "Регистрация", "Вход", "Выход", "Запрос восстановления", "Восстановление пароля", "Управление пользователем", "Создание демо-заявки"]
                onActivated: view.reload()
            }
        }
        Card {
            Layout.fillWidth: true
            Layout.fillHeight: true
            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 15
                spacing: 3
                RowLayout {
                    Layout.preferredHeight: 40
                    Layout.fillWidth: true
                    Layout.leftMargin: 6
                    Layout.rightMargin: 6
                    Txt {
                        text: "Журнал действий"
                        strong: true
                        px: 17
                        Layout.fillWidth: true
                    }
                    Txt {
                        text: "Показано " + view.rows.length + "   ·   до 1000 событий"
                        color: "#718099"
                        px: 13
                    }
                }
                ListView {
                    id: list
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    model: view.rows
                    boundsBehavior: Flickable.StopAtBounds
                    ScrollBar.vertical: ScrollBar {}
                    delegate: Item {
                        id: event
                        required property var modelData
                        width: list.width
                        height: Math.max(74, info.implicitHeight + 25)
                        Rectangle {
                            width: parent.width
                            height: 1
                            color: "#eef1f6"
                        }
                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 6
                            anchors.rightMargin: 10
                            spacing: 15
                            Rectangle {
                                Layout.preferredWidth: 35
                                Layout.preferredHeight: 35
                                radius: 11
                                color: "#eff3ff"
                                Icon {
                                    anchors.centerIn: parent
                                    glyph: event.modelData.ticket_id ? "ticket" : event.modelData.action.startsWith("ИИ") ? "spark" : "history"
                                    size: 18
                                    ink: "#4864d7"
                                }
                            }
                            ColumnLayout {
                                id: info
                                Layout.fillWidth: true
                                spacing: 5
                                Txt {
                                    text: event.modelData.action + (event.modelData.ticket_id ? "  " + app.ident(event.modelData.ticket_id) : "")
                                    strong: true
                                    Layout.fillWidth: true
                                }
                                Txt {
                                    visible: !!event.modelData.detail
                                    text: event.modelData.detail
                                    Layout.fillWidth: true
                                    wrapMode: Text.Wrap
                                    px: 13
                                    color: "#67758d"
                                }
                            }
                            ColumnLayout {
                                Layout.preferredWidth: 175
                                spacing: 5
                                Txt {
                                    text: event.modelData.actor || "Система"
                                    px: 13
                                    Layout.fillWidth: true
                                    horizontalAlignment: Text.AlignRight
                                }
                                Txt {
                                    text: app.stamp(event.modelData.created)
                                    Layout.fillWidth: true
                                    horizontalAlignment: Text.AlignRight
                                    px: 12
                                    color: "#75829b"
                                }
                            }
                        }
                    }
                    Txt {
                        visible: !list.count
                        text: "Событий не найдено"
                        anchors.centerIn: parent
                        color: "#748199"
                    }
                }
            }
        }
    }
}
