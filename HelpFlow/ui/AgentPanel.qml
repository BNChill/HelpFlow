import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic

ColumnLayout {
    id: panel
    spacing: 17
    property var report: null
    property bool cloud: remote.currentIndex === 1
    function ask() {
        if (app.busy)
            return
        report = null
        const q = question.value.trim()
        const usingCloud = cloud
        app.call("agent", {
            mode: usingCloud ? "gemini" : "local",
            key: usingCloud ? secret.text : "",
            consent: consent.checked,
            question: q,
            weights: app.weights
        }, r => {
            if (panel && q === question.value.trim() && usingCloud === cloud)
                report = r
        })
        secret.clear()
        secret.reveal = false
        consent.checked = false
    }
    Card {
        Layout.fillWidth: true
        Layout.preferredHeight: settings.implicitHeight + 42
        ColumnLayout {
            id: settings
            x: 23
            y: 21
            width: parent.width - 46
            spacing: 12
            RowLayout {
                Layout.fillWidth: true
                Icon { glyph: "spark"; ink: "#3556e8"; size: 22 }
                Txt { text: "Агент поддержки"; px: 19; strong: true; Layout.fillWidth: true }
                Pick {
                    id: remote
                    objectName: "provider"
                    implicitWidth: 220
                    model: ["Локально", "Gemini 3.1 Flash-Lite"]
                    enabled: !app.busy
                    onCurrentIndexChanged: {
                        panel.report = null
                        if (secret) secret.clear()
                        if (consent) consent.checked = false
                    }
                }
            }
            Txt {
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                color: "#53627d"
                text: panel.cloud ? "В Google уйдут вопрос и результаты вызванных функций. В них могут быть номера, статусы и оценки заявок. Не вводите личные данные, пароли или служебные сведения. Возможны расходы по тарифу проекта." : "Анализ без интернета по локальной модели и правилам. Агент видит только доступные вам записи и не изменяет их."
            }
            RowLayout {
                visible: panel.cloud
                Field {
                    Layout.fillWidth: true
                    objectName: "agentKey"
                    id: secret
                    secret: true
                    placeholderText: geminiConfigured ? "Ключ задан через GEMINI_API_KEY" : "API-ключ для одного запроса"
                    enabled: !app.busy
                }
                Act {
                    kind: "soft"
                    text: "Google AI Studio"
                    onClicked: Qt.openUrlExternally("https://aistudio.google.com/apikey")
                }
            }
            RowLayout {
                spacing: 10
                Act {
                    text: "Что взять первым?"
                    kind: "soft"
                    enabled: !app.busy
                    onClicked: question.value = "Какую заявку взять первой и почему?"
                }
                Act {
                    text: "Проблема с печатью"
                    kind: "soft"
                    enabled: !app.busy
                    onClicked: question.value = "Принтер зажевал бумагу и закончился тонер"
                }
                Item { Layout.fillWidth: true }
                Txt { text: question.value.length + " / 1200"; px: 12; color: "#60748e" }
            }
            Memo {
                id: question
                objectName: "agentQuestion"
                Layout.fillWidth: true
                Layout.preferredHeight: 85
                prompt: "Опишите неисправность или спросите об очереди…"
                locked: app.busy
                onEdited: {
                    panel.report = null
                    if (consent) consent.checked = false
                }
            }
            CheckBox {
                id: consent
                visible: panel.cloud
                objectName: "agentConsent"
                enabled: !app.busy
                font.family: "Inter"
                font.pixelSize: 14
                text: "Разрешаю отправить вопрос и результаты инструментов в Google"
            }
            RowLayout {
                Layout.fillWidth: true
                Txt {
                    Layout.fillWidth: true
                    color: "#63718d"
                    wrapMode: Text.Wrap
                    text: panel.cloud ? "До 4 обращений к API за один запуск. Ключ не сохраняется." : "Локальный режим работает без API-ключа."
                    px: 13
                }
                Act {
                    objectName: "askAgent"
                    text: app.busy ? "Анализ…" : (panel.cloud ? "Спросить Gemini" : "Запустить анализ")
                    enabled: !app.busy && question.value.trim().length >= 3 && question.value.length <= 1200 && (!panel.cloud || consent.checked)
                    onClicked: panel.ask()
                }
            }
        }
    }
    Card {
        Layout.fillWidth: true
        Layout.preferredHeight: reply.implicitHeight + 44
        ColumnLayout {
            id: reply
            x: 23
            y: 22
            width: parent.width - 46
            spacing: 13
            RowLayout {
                Txt { text: "Результат"; px: 17; strong: true; Layout.fillWidth: true }
                Txt { text: panel.report?.engine || ""; px: 13; strong: true; color: "#237b6c" }
            }
            Txt {
                Layout.fillWidth: true
                objectName: "agentOutput"
                wrapMode: Text.Wrap
                elide: Text.ElideNone
                color: panel.report ? "#23365b" : "#63738d"
                text: panel.report?.answer || (app.busy ? "Выполняется запрос…" : "Здесь появятся рекомендации и список использованных инструментов.")
                lineHeight: 1.22
                px: 15
            }
            Txt {
                visible: !!panel.report
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                strong: true
                color: "#3659ed"
                text: "Инструменты   ·   " + (panel.report?.steps.join("   /   ") || "")
                px: 13
            }
            Txt {
                visible: !!panel.report
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                text: "Проверьте вывод по данным заявки. Решение принимает специалист."
                px: 13
                color: "#63738d"
            }
        }
    }
}
