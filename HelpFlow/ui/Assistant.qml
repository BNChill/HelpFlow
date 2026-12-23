import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic

Sheet {
    id: view
    property bool agentMode: false
    property var result: null
    property string last: ""
    function reload() {
        if (!agentMode && input.value.trim())
            analyze();
    }
    function analyze() {
        let q = input.value.trim();
        app.call("ai", {
            value: q
        }, r => {
            if (view && input.value.trim() === q) {
                last = q;
                result = r;
            }
        });
    }
    RowLayout {
        Layout.fillWidth: true
        spacing: 8
        Act {
            objectName: "analysisTab"
            text: "Разбор текста"
            kind: view.agentMode ? "secondary" : "primary"
            enabled: !app.busy
            onClicked: view.agentMode = false
        }
        Act {
            objectName: "agentTab"
            text: "ИИ-агент"
            glyph: "spark"
            kind: view.agentMode ? "primary" : "secondary"
            enabled: !app.busy
            onClicked: view.agentMode = true
        }
        Item { Layout.fillWidth: true }
        Txt { text: "Gemini  /  локальный режим"; px: 13; color: "#62758d" }
    }
    AgentPanel {
        visible: view.agentMode
        Layout.fillWidth: true
    }
    RowLayout {
        visible: !view.agentMode
        spacing: 19
        Layout.fillWidth: true
        Card {
            Layout.fillWidth: true
            Layout.preferredWidth: 480
            Layout.preferredHeight: 372
            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 23
                spacing: 12
                RowLayout {
                    spacing: 10
                    Icon {
                        glyph: "spark"
                        ink: "#395fea"
                        size: 23
                    }
                    Txt {
                        text: "Разбор обращения"
                        px: 18
                        strong: true
                    }
                }
                Txt {
                    text: "Опишите проблему. Модель предложит категорию и найдёт похожие заявки."
                    wrapMode: Text.Wrap
                    Layout.fillWidth: true
                    px: 14
                    color: "#687993"
                }
                Memo {
                    id: input
                    objectName: "inputAI"
                    Layout.fillHeight: true
                    Layout.fillWidth: true
                    prompt: "Например, после обновления не запускается Excel…"
                    onEdited: view.result = null
                }
                RowLayout {
                    Layout.fillWidth: true
                    Pick {
                        model: ["Примеры", "Интернет", "Пароль", "Принтер", "Excel"]
                        implicitWidth: 130
                        onActivated: {
                            let sample = ["", "Wi-Fi пропал, не работает интернет в отделе", "Забыл пароль, аккаунт заблокирован", "Принтер зажевал бумагу и закончился тонер", "Excel зависает и выдает ошибку"][currentIndex];
                            if (sample)
                                input.value = sample;
                            currentIndex = 0;
                        }
                    }
                    Item {
                        Layout.fillWidth: true
                    }
                    Act {
                        objectName: "analyze"
                        text: "Анализировать"
                        onClicked: view.analyze()
                    }
                }
            }
        }
        Card {
            Layout.fillWidth: true
            Layout.preferredWidth: 440
            Layout.preferredHeight: 372
            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 23
                spacing: 10
                Txt {
                    text: "Рекомендация"
                    px: 18
                    strong: true
                }
                Txt {
                    Layout.fillWidth: true
                    text: view.result ? (view.result.category || "Нужны подробности") : "Введите текст заявки"
                    strong: true
                    px: 21
                    color: view.result?.category ? "#3659e7" : "#65738a"
                }
                Repeater {
                    model: categories
                    RowLayout {
                        id: r
                        required property string modelData
                        property real value: view.result?.scores[modelData] || 0
                        Layout.fillWidth: true
                        spacing: 9
                        Txt {
                            Layout.preferredWidth: 111
                            text: r.modelData
                            px: 13
                            color: "#53627a"
                        }
                        Meter {
                            Layout.fillWidth: true
                            amount: r.value
                            ink: r.modelData === view.result?.category ? "#405ff0" : "#aebdf5"
                        }
                        Txt {
                            Layout.preferredWidth: 43
                            text: view.result ? Math.round(r.value * 100) + "%" : "—"
                            horizontalAlignment: Text.AlignRight
                            px: 13
                        }
                    }
                }
                Txt {
                    Layout.fillWidth: true
                    wrapMode: Text.Wrap
                    px: 13
                    color: "#54627b"
                    text: view.result ? (view.result.evidence.length ? "Слова в пользу категории — " + view.result.evidence.join(", ") + ". " : "") + view.result.message : "Здесь появятся оценки модели и слова, которые повлияли на ответ."
                    maximumLineCount: 4
                }
                Act {
                    visible: !!view.result
                    text: "Создать по описанию"
                    kind: "soft"
                    glyph: "plus"
                    onClicked: app.ticket(0, view.last, view.result.category || "")
                }
            }
        }
    }
    Card {
        visible: !view.agentMode
        Layout.fillWidth: true
        Layout.preferredHeight: similar.implicitHeight + 42
        ColumnLayout {
            id: similar
            width: parent.width - 44
            x: 22
            y: 21
            spacing: 12
            Txt {
                text: "Похожие заявки"
                strong: true
                px: 17
            }
            Txt {
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                visible: !view.result?.similar.length
                text: view.result ? "Среди доступных заявок близких совпадений нет." : "Сравнение учитывает общие слова и части слов в доступных вам обращениях."
                color: "#687993"
            }
            Repeater {
                model: view.result?.similar || []
                ColumnLayout {
                    id: match
                    required property var modelData
                    Layout.fillWidth: true
                    spacing: 7
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 1
                        color: "#edf1f6"
                    }
                    RowLayout {
                        spacing: 16
                        Layout.fillWidth: true
                        Txt {
                            Layout.preferredWidth: 52
                            px: 18
                            strong: true
                            color: "#3659ed"
                            text: match.modelData.similarity + "%"
                        }
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 4
                            Txt {
                                Layout.fillWidth: true
                                strong: true
                                text: app.ident(match.modelData.id) + "    " + match.modelData.title
                            }
                            Txt {
                                Layout.fillWidth: true
                                px: 13
                                color: "#697790"
                                text: match.modelData.match
                            }
                            Txt {
                                Layout.fillWidth: true
                                visible: !!match.modelData.resolution
                                px: 13
                                color: "#08816b"
                                text: "Решение — " + match.modelData.resolution
                            }
                        }
                        Status {
                            label: match.modelData.status
                        }
                        Act {
                            kind: "ghost"
                            glyph: "arrow"
                            hint: "Открыть заявку"
                            onClicked: app.ticket(match.modelData.id)
                        }
                    }
                }
            }
        }
    }
    Txt {
        visible: !view.agentMode
        Layout.fillWidth: true
        wrapMode: Text.Wrap
        px: 13
        color: "#65748c"
        text: "Наивный байесовский классификатор обучен на " + (view.result?.size || 64) + " учебных примерах. Оценки не калиброваны. При опечатках или нескольких проблемах модель может ошибаться. Процент сходства TF-IDF показывает близость текстов, а не вероятность решения."
    }
}
