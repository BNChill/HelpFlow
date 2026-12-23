import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

Drawer {
    id: d
    property var t: ({})
    property var agents: []
    property var result: null
    property bool staff: !!app.user && app.user.role !== "employee"
    property bool locked: !!t.id && !staff && t.status !== "Новая"
    property bool confirming: false
    property string original: ""
    property bool discard: false
    function start(data, draft, cat) {
        t = data.data;
        agents = data.agents;
        subject.text = t.title || "";
        problem.value = t.description || draft;
        group.currentIndex = Math.max(0, categories.indexOf(t.category || cat));
        urgency.value = t.urgency || 3;
        impact.value = t.impact || 3;
        status.currentIndex = Math.max(0, statuses.indexOf(t.status));
        agent.currentIndex = agents.findIndex(a => a.id === t.assignee_id) + 1;
        solution.value = t.resolution || "";
        confirming = false;
        discard = false;
        result = null;
        sc.contentY = 0;
        original = JSON.stringify(values());
        open();
    }
    function values() {
        return {
            id: t.id || 0,
            expected: t.updated || null,
            title: subject.text,
            description: problem.value,
            category: group.currentText,
            urgency: urgency.value,
            impact: impact.value,
            status: staff ? status.currentText : "Новая",
            agent: staff && agent.currentIndex > 0 ? agents[agent.currentIndex - 1].id : 0,
            resolution: staff ? solution.value : ""
        };
    }
    function cancel() {
        if (!locked && !discard && JSON.stringify(values()) !== original) {
            confirming = false;
            discard = true;
            return;
        }
        close();
    }
    function analyze() {
        const v = (subject.text + " " + problem.value).trim();
        app.call("ai", {
            value: v,
            id: t.id || 0
        }, r => {
            if (v === (subject.text + " " + problem.value).trim())
                result = r;
        });
    }
    function save() {
        if (!locked)
            app.call("save", values(), id => {
                d.close();
                app.refresh();
                app.notice("Заявка " + app.ident(id) + " сохранена");
            });
    }
    width: Math.min(622, app.width - 48)
    height: app.height
    edge: Qt.RightEdge
    interactive: false
    modal: true
    focus: true
    padding: 0
    closePolicy: Popup.NoAutoClose
    Overlay.modal: Rectangle {
        color: "#53304060"
    }
    background: Rectangle {
        color: "white"
    }
    enter: Transition {
        NumberAnimation {
            property: "position"
            duration: app.ms(255)
            easing.type: Easing.OutCubic
        }
    }
    exit: Transition {
        NumberAnimation {
            property: "position"
            duration: app.ms(195)
            easing.type: Easing.InCubic
        }
    }
    Shortcut {
        sequence: "Esc"
        enabled: d.visible && !app.busy
        onActivated: d.cancel()
    }
    Shortcut {
        sequence: "Ctrl+Return"
        enabled: d.visible && !d.confirming && !d.discard
        onActivated: d.save()
    }
    contentItem: ColumnLayout {
        spacing: 0
        RowLayout {
            Layout.fillWidth: true
            Layout.margins: 22
            ColumnLayout {
                Layout.fillWidth: true
                Txt {
                    text: d.t.id ? "Заявка " + app.ident(d.t.id) : "Новая заявка"
                    strong: true
                    px: 23
                }
                Txt {
                    text: d.t.id ? d.t.owner + "   ·   " + app.stamp(d.t.created) : "Укажите тему и опишите, что произошло."
                    px: 13
                    color: "#718099"
                    Layout.fillWidth: true
                }
            }
            Act {
                kind: "ghost"
                glyph: "close"
                hint: "Закрыть"
                onClicked: d.cancel()
            }
        }
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 1
            color: "#e9edf5"
        }
        Flickable {
            id: sc
            Layout.fillWidth: true
            Layout.fillHeight: true
            contentHeight: form.implicitHeight + 42
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            ScrollBar.vertical: ScrollBar {}
            ColumnLayout {
                id: form
                x: 24
                y: 18
                width: sc.width - 48
                spacing: 9
                Txt {
                    text: "Тема"
                    strong: true
                    px: 13
                }
                Field {
                    id: subject
                    objectName: "ticketTitle"
                    Layout.fillWidth: true
                    placeholderText: "Например, нет доступа к общему диску"
                    maximumLength: 160
                    readOnly: d.locked
                    onTextChanged: d.result = null
                }
                Txt {
                    text: "Описание"
                    strong: true
                    px: 13
                    Layout.topMargin: 4
                }
                Memo {
                    id: problem
                    objectName: "ticketText"
                    Layout.fillWidth: true
                    Layout.preferredHeight: 94
                    prompt: "Что не работает и с какого момента?"
                    locked: d.locked
                    onEdited: d.result = null
                }
                Txt {
                    text: "Категория"
                    strong: true
                    px: 13
                    Layout.topMargin: 4
                }
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10
                    Pick {
                        id: group
                        objectName: "category"
                        model: categories
                        Layout.fillWidth: true
                        enabled: !d.locked
                    }
                    Act {
                        objectName: "ticketAI"
                        text: "Подсказать категорию"
                        glyph: "spark"
                        kind: "soft"
                        onClicked: d.analyze()
                    }
                }
                Rectangle {
                    visible: !!d.result
                    Layout.fillWidth: true
                    Layout.preferredHeight: info.implicitHeight + 24
                    color: "#f1f4ff"
                    radius: 10
                    ColumnLayout {
                        id: info
                        anchors.centerIn: parent
                        width: parent.width - 24
                        spacing: 4
                        RowLayout {
                            Layout.fillWidth: true
                            Txt {
                                text: d.result?.category ? "Предложение ИИ · " + d.result.category + "   " + Math.round(d.result.confidence * 100) + "%" : "Категория не определена"
                                strong: true
                                px: 14
                                color: "#314cc9"
                                Layout.fillWidth: true
                            }
                            Act {
                                objectName: "applyAI"
                                visible: !!d.result?.category && !d.locked
                                kind: "link"
                                text: "Применить"
                                implicitHeight: 28
                                onClicked: group.currentIndex = categories.indexOf(d.result.category)
                            }
                        }
                        Txt {
                            text: (d.result?.evidence?.length ? "Признаки — " + d.result.evidence.join(", ") + ". " : "") + (d.result?.message || "") + " Оценка модели не гарантирует точность."
                            wrapMode: Text.Wrap
                            Layout.fillWidth: true
                            color: "#53648a"
                            px: 12
                        }
                    }
                }
                RowLayout {
                    Layout.fillWidth: true
                    Layout.topMargin: 9
                    spacing: 24
                    Rating {
                        id: urgency
                        Layout.fillWidth: true
                        Layout.preferredWidth: 250
                        label: "Срочность"
                        hint: "1 — может ждать, 5 — работа встала"
                        locked: d.locked
                    }
                    Rating {
                        id: impact
                        Layout.fillWidth: true
                        Layout.preferredWidth: 250
                        label: "Масштаб"
                        hint: "1 — один человек, 5 — вся компания"
                        locked: d.locked
                    }
                }
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 1
                    color: "#e9edf5"
                    Layout.topMargin: 12
                    Layout.bottomMargin: 8
                    visible: d.staff || !!d.t.id
                }
                RowLayout {
                    Layout.fillWidth: true
                    visible: d.staff || !!d.t.id
                    spacing: 18
                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.preferredWidth: 210
                        Txt {
                            text: "Статус"
                            strong: true
                            px: 13
                        }
                        Pick {
                            id: status
                            objectName: "ticketStatus"
                            model: statuses
                            Layout.fillWidth: true
                            enabled: d.staff
                        }
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.preferredWidth: 300
                        Txt {
                            text: "Исполнитель"
                            strong: true
                            px: 13
                        }
                        Pick {
                            id: agent
                            objectName: "agent"
                            model: ["Не назначен"].concat(d.agents.map(x => x.name))
                            visible: d.staff
                            Layout.fillWidth: true
                        }
                        Txt {
                            visible: !d.staff
                            text: d.t.assignee || "Не назначен"
                            Layout.fillWidth: true
                        }
                    }
                }
                Txt {
                    visible: d.staff || !!d.t.resolution
                    text: "Решение"
                    strong: true
                    px: 13
                    Layout.topMargin: 6
                }
                Memo {
                    id: solution
                    objectName: "solution"
                    visible: d.staff || !!d.t.resolution
                    Layout.fillWidth: true
                    Layout.preferredHeight: 80
                    prompt: "Как устранили проблему? Обязательно для решённых и закрытых заявок."
                    locked: !d.staff
                }
            }
        }
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 1
            color: "#e9edf5"
        }
        RowLayout {
            Layout.margins: 20
            Layout.fillWidth: true
            spacing: 10
            visible: !d.confirming && !d.discard
            Act {
                visible: app.user?.role === "admin" && !!d.t.id
                objectName: "askDelete"
                glyph: "trash"
                kind: "ghost"
                hint: "Удалить заявку"
                ink: "#d04054"
                onClicked: d.confirming = true
            }
            Item {
                Layout.fillWidth: true
            }
            Act {
                kind: "secondary"
                text: d.locked ? "Закрыть" : "Отмена"
                onClicked: d.cancel()
            }
            Act {
                objectName: "saveTicket"
                visible: !d.locked
                text: d.t.id ? "Сохранить" : "Создать заявку"
                glyph: "check"
                onClicked: d.save()
            }
        }
        RowLayout {
            Layout.margins: 20
            Layout.fillWidth: true
            visible: d.confirming || d.discard
            Txt {
                text: d.confirming ? "Удалить заявку безвозвратно?" : "Не сохранять изменения?"
                strong: true
                Layout.fillWidth: true
            }
            Act {
                kind: "secondary"
                text: "Назад"
                onClicked: {
                    d.confirming = false;
                    d.discard = false;
                }
            }
            Act {
                objectName: "confirmDiscard"
                kind: "danger"
                text: d.confirming ? "Удалить" : "Закрыть"
                onClicked: if (d.confirming)
                    app.call("delete", {
                        id: d.t.id
                    }, () => {
                        d.close();
                        app.refresh();
                        app.notice("Заявка удалена");
                    })
                else
                    d.close()
            }
        }
    }
}
