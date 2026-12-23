import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

Sheet {
    id: view
    property var rows: []
    property var winner: rows.length ? rows[0] : null
    property var draft: app.weights.map(x => Math.round(x * 100))
    property int sum: draft[0] + draft[1] + draft[2]
    property bool stale: draft.some((v, i) => v !== Math.round(100 * app.weights[i]))
    function reload() {
        if (sum !== 100) {
            app.notice("Сумма весов должна составлять 100 %.", true);
            return;
        }
        let w = draft.map(v => v / 100);
        app.call("rank", {
            weights: w
        }, r => {
            if (view) {
                app.weights = w;
                rows = r;
            }
        });
    }
    function formula() {
        if (!winner)
            return "";
        return winner.values.map((v, i) => app.weights[i].toFixed(2) + " × " + v.toFixed(3)).join("  +  ") + "  =  " + winner.score.toFixed(3);
    }
    Component.onCompleted: reload()
    Card {
        Layout.fillWidth: true
        Layout.preferredHeight: 216
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 22
            spacing: 13
            RowLayout {
                Layout.fillWidth: true
                Txt {
                    text: "Веса критериев"
                    strong: true
                    px: 18
                    Layout.fillWidth: true
                }
                Txt {
                    text: "Сумма весов   " + view.sum + " %"
                    strong: true
                    px: 13
                    color: view.sum === 100 ? "#0a8970" : "#c13c4b"
                }
            }
            RowLayout {
                spacing: 25
                Layout.fillWidth: true
                Repeater {
                    model: ["Срочность", "Масштаб", "Ожидание"]
                    ColumnLayout {
                        id: weight
                        required property int index
                        required property string modelData
                        Layout.fillWidth: true
                        Layout.preferredWidth: 200
                        RowLayout {
                            Layout.fillWidth: true
                            Txt {
                                text: weight.modelData
                                px: 14
                                Layout.fillWidth: true
                                color: "#536179"
                            }
                            Txt {
                                text: view.draft[weight.index] + " %"
                                strong: true
                                px: 15
                            }
                        }
                        Slider {
                            id: slider
                            objectName: "weight" + weight.index
                            Layout.fillWidth: true
                            from: 0
                            to: 100
                            stepSize: 1
                            value: view.draft[weight.index]
                            snapMode: Slider.SnapAlways
                            leftPadding: 1
                            rightPadding: 1
                            onMoved: {
                                let a = view.draft.slice();
                                a[weight.index] = Math.round(value);
                                view.draft = a;
                            }
                            background: Rectangle {
                                y: slider.height / 2 - 3
                                width: slider.width
                                height: 6
                                radius: 3
                                color: "#e6eaf5"
                                Rectangle {
                                    width: slider.visualPosition * parent.width
                                    height: 6
                                    radius: 3
                                    color: "#4163f0"
                                }
                            }
                            handle: Rectangle {
                                x: slider.leftPadding + slider.visualPosition * (slider.availableWidth - width)
                                y: slider.height / 2 - height / 2
                                width: 19
                                height: 19
                                radius: 10
                                color: "white"
                                border.width: slider.pressed ? 5 : 3
                                border.color: "#395ded"
                                scale: slider.hovered ? 1.13 : 1
                                Behavior on scale {
                                    NumberAnimation {
                                        duration: app.ms(130)
                                    }
                                }
                            }
                        }
                    }
                }
            }
            RowLayout {
                Layout.fillWidth: true
                spacing: 10
                Txt {
                    text: view.stale ? "Изменены веса. Пересчитайте очередь." : "Метод взвешенной суммы"
                    Layout.fillWidth: true
                    px: 13
                    color: "#687a94"
                }
                Act {
                    kind: "ghost"
                    text: "Сбросить"
                    onClicked: {
                        view.draft = [45, 35, 20];
                        view.reload();
                    }
                }
                Act {
                    text: "Рассчитать"
                    objectName: "calculate"
                    onClicked: view.reload()
                }
            }
        }
    }
    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: 112
        color: "#e9efff"
        radius: 15
        border.color: "#d9e3ff"
        RowLayout {
            anchors.fill: parent
            anchors.margins: 22
            spacing: 18
            ColumnLayout {
                spacing: 5
                Layout.fillWidth: true
                Txt {
                    text: "Рекомендуется первой"
                    px: 13
                    strong: true
                    color: "#3b56c5"
                }
                Txt {
                    text: view.winner ? app.ident(view.winner.id) + "    " + view.winner.title : "Нет открытых заявок"
                    strong: true
                    px: 19
                    Layout.fillWidth: true
                }
                Txt {
                    text: view.formula()
                    color: "#4f6387"
                    px: 13
                    Layout.fillWidth: true
                    visible: !!view.winner
                }
            }
            Act {
                text: "Открыть"
                glyph: "arrow"
                visible: !!view.winner
                onClicked: app.ticket(view.winner.id)
            }
        }
    }
    Card {
        Layout.preferredHeight: Math.max(154, Math.min(460, 94 + view.rows.length * 52))
        Layout.fillWidth: true
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 18
            spacing: 5
            RowLayout {
                Layout.fillWidth: true
                Layout.preferredHeight: 32
                spacing: 10
                Repeater {
                    model: ["Место", "Заявка", "Срочность", "Масштаб", "Часов", "Оценка"]
                    Txt {
                        required property int index
                        required property string modelData
                        Layout.preferredWidth: [52, 150, 97, 92, 75, 149][index]
                        Layout.fillWidth: index === 1
                        text: modelData
                        px: 12
                        color: "#6c7b94"
                    }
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
                delegate: Button {
                    id: row
                    required property var modelData
                    required property int index
                    width: list.width
                    height: 52
                    padding: 0
                    hoverEnabled: true
                    onClicked: app.ticket(modelData.id)
                    background: Rectangle {
                        color: row.hovered ? "#f5f8ff" : "transparent"
                        Rectangle {
                            width: parent.width
                            height: 1
                            color: "#eef1f5"
                        }
                    }
                    contentItem: RowLayout {
                        spacing: 10
                        Txt {
                            Layout.preferredWidth: 52
                            text: row.index + 1
                            px: 14
                            strong: true
                            color: row.index === 0 ? "#3659ed" : "#5a6981"
                        }
                        Txt {
                            Layout.fillWidth: true
                            text: app.ident(row.modelData.id) + "   " + row.modelData.title
                            px: 14
                            strong: true
                        }
                        Txt {
                            Layout.preferredWidth: 97
                            text: row.modelData.urgency + " / 5"
                        }
                        Txt {
                            Layout.preferredWidth: 92
                            text: row.modelData.impact + " / 5"
                        }
                        Txt {
                            Layout.preferredWidth: 75
                            text: row.modelData.hours.toFixed(1)
                        }
                        RowLayout {
                            Layout.preferredWidth: 149
                            spacing: 10
                            Meter {
                                Layout.preferredWidth: 78
                                amount: row.modelData.score
                            }
                            Txt {
                                Layout.fillWidth: true
                                text: row.modelData.score.toFixed(3)
                                strong: true
                            }
                        }
                    }
                    HoverHandler {
                        cursorShape: Qt.PointingHandCursor
                    }
                }
            }
        }
    }
    Txt {
        Layout.fillWidth: true
        wrapMode: Text.Wrap
        text: "Срочность и масштаб делятся на 5. Время ожидания делится на 72 часа и ограничивается единицей. Вклад каждого критерия равен его весу, умноженному на полученное значение. При равенстве баллов первой идёт более ранняя заявка, затем заявка с меньшим номером. Окончательный выбор делает инженер."
        color: "#697993"
        px: 13
    }
}
