import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic

Item {
    id: view
    property var rows: []
    property var keys: ["employee", "engineer", "admin"]
    function reload() {
        app.call("users", {}, r => {
            if (view)
                rows = r;
        }, false);
    }
    Component.onCompleted: reload()
    ColumnLayout {
        anchors.fill: parent
        anchors.margins: app.compact ? 20 : 30
        spacing: 17
        Field {
            id: query
            glyph: "search"
            Layout.fillWidth: true
            placeholderText: "Найти пользователя по имени или почте"
        }
        Card {
            Layout.fillWidth: true
            Layout.fillHeight: true
            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 21
                spacing: 9
                Txt {
                    text: "Управление доступом"
                    strong: true
                    px: 18
                }
                Txt {
                    text: "Менять свою роль и блокировать собственный аккаунт нельзя."
                    color: "#687993"
                    px: 13
                    Layout.bottomMargin: 10
                }
                ListView {
                    id: list
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    model: view.rows.filter(u => (u.name + " " + u.email).toLowerCase().includes(query.text.toLowerCase()))
                    ScrollBar.vertical: ScrollBar {}
                    delegate: Item {
                        id: person
                        required property var modelData
                        property bool own: app.user?.id === modelData.id
                        width: list.width
                        height: 83
                        Rectangle {
                            width: parent.width
                            height: 1
                            color: "#eef1f6"
                        }
                        RowLayout {
                            anchors.fill: parent
                            anchors.rightMargin: 10
                            spacing: 12
                            Rectangle {
                                Layout.preferredWidth: 40
                                Layout.preferredHeight: 40
                                radius: 20
                                color: "#e9efff"
                                Txt {
                                    anchors.centerIn: parent
                                    text: app.initials(person.modelData.name)
                                    strong: true
                                    color: "#3856c0"
                                }
                            }
                            ColumnLayout {
                                Layout.fillWidth: true
                                Txt {
                                    text: person.modelData.name + (person.own ? "  ·  Вы" : "")
                                    strong: true
                                    Layout.fillWidth: true
                                }
                                Txt {
                                    text: person.modelData.email
                                    color: "#697890"
                                    px: 13
                                    Layout.fillWidth: true
                                }
                            }
                            Pick {
                                id: role
                                model: view.keys.map(k => roles[k])
                                currentIndex: view.keys.indexOf(person.modelData.role)
                                enabled: !person.own
                                implicitWidth: 171
                            }
                            Pick {
                                id: active
                                model: ["Активен", "Заблокирован"]
                                currentIndex: person.modelData.active ? 0 : 1
                                enabled: !person.own
                                implicitWidth: 150
                            }
                            Act {
                                text: "Сохранить"
                                kind: "soft"
                                enabled: !person.own && (view.keys[role.currentIndex] !== person.modelData.role || active.currentIndex !== 1 - person.modelData.active)
                                onClicked: app.call("user", {
                                    id: person.modelData.id,
                                    role: view.keys[role.currentIndex],
                                    active: !active.currentIndex
                                }, () => {
                                    view.reload();
                                    app.notice("Права обновлены");
                                })
                            }
                        }
                    }
                    Txt {
                        visible: !list.count
                        text: "Пользователи не найдены"
                        anchors.centerIn: parent
                        color: "#748199"
                    }
                }
            }
        }
    }
}
