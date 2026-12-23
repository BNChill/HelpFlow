import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic

Sheet {
    id: view
    function reload() {
        person.text = app.user.name;
        address.text = app.user.email;
    }
    Component.onCompleted: reload()
    Card {
        Layout.fillWidth: true
        Layout.preferredHeight: 111
        RowLayout {
            anchors.fill: parent
            anchors.margins: 24
            spacing: 17
            Rectangle {
                Layout.preferredWidth: 60
                Layout.preferredHeight: 60
                radius: 30
                color: "#e9efff"
                Txt {
                    anchors.centerIn: parent
                    text: app.user ? app.initials(app.user.name) : ""
                    strong: true
                    px: 21
                    color: "#3658df"
                }
            }
            ColumnLayout {
                Layout.fillWidth: true
                Txt {
                    Layout.fillWidth: true
                    text: app.user?.name || ""
                    px: 21
                    strong: true
                }
                Txt {
                    Layout.fillWidth: true
                    text: app.user ? roles[app.user.role] + "    ·    " + app.user.email : ""
                    px: 14
                    color: "#65748c"
                }
            }
            Act {
                text: "Выйти из аккаунта"
                glyph: "logout"
                kind: "secondary"
                onClicked: app.leave()
            }
        }
    }
    RowLayout {
        spacing: 18
        Layout.fillWidth: true
        Card {
            Layout.fillWidth: true
            Layout.preferredWidth: 450
            Layout.preferredHeight: 398
            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 23
                spacing: 10
                Txt {
                    text: "Личные данные"
                    px: 18
                    strong: true
                    Layout.bottomMargin: 8
                }
                Txt {
                    text: "Имя и фамилия"
                    px: 13
                    strong: true
                }
                Field {
                    id: person
                    objectName: "profileName"
                    Layout.fillWidth: true
                    maximumLength: 100
                    glyph: "user"
                }
                Txt {
                    text: "Почта"
                    px: 13
                    strong: true
                }
                Field {
                    id: address
                    Layout.fillWidth: true
                    glyph: "mail"
                }
                Txt {
                    text: "Этот адрес используется для входа и восстановления пароля."
                    Layout.fillWidth: true
                    wrapMode: Text.Wrap
                    px: 13
                    color: "#687993"
                }
                Item {
                    Layout.fillHeight: true
                }
                Act {
                    objectName: "saveProfile"
                    text: "Сохранить изменения"
                    onClicked: app.call("profile", {
                        name: person.text,
                        email: address.text
                    }, r => {
                        app.user = r;
                        view.reload();
                        app.notice("Данные профиля обновлены");
                    })
                }
            }
        }
        Card {
            Layout.fillWidth: true
            Layout.preferredWidth: 450
            Layout.preferredHeight: 398
            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 23
                spacing: 10
                Txt {
                    text: "Смена пароля"
                    strong: true
                    px: 18
                    Layout.bottomMargin: 8
                }
                Txt {
                    text: "Текущий пароль"
                    px: 13
                    strong: true
                }
                Field {
                    id: oldPw
                    Layout.fillWidth: true
                    secret: true
                }
                Txt {
                    text: "Новый пароль"
                    px: 13
                    strong: true
                }
                Field {
                    id: newPw
                    Layout.fillWidth: true
                    secret: true
                    placeholderText: "От 10 символов, с буквой и цифрой"
                }
                Txt {
                    text: "Повторите новый пароль"
                    px: 13
                    strong: true
                }
                Field {
                    id: repeatPw
                    Layout.fillWidth: true
                    secret: true
                }
                Item {
                    Layout.fillHeight: true
                }
                Act {
                    text: "Изменить пароль"
                    kind: "secondary"
                    glyph: "lock"
                    onClicked: app.call("password", {
                        old: oldPw.text,
                        password: newPw.text,
                        repeat: repeatPw.text
                    }, () => {
                        oldPw.clear();
                        newPw.clear();
                        repeatPw.clear();
                        app.notice("Пароль изменён");
                    })
                }
            }
        }
    }
    Card {
        Layout.fillWidth: true
        Layout.preferredHeight: 90
        RowLayout {
            anchors.fill: parent
            anchors.margins: 22
            ColumnLayout {
                Layout.fillWidth: true
                Txt {
                    text: "Анимации интерфейса"
                    strong: true
                    px: 15
                }
                Txt {
                    text: "Переходы между разделами, движение кнопок и построение графиков."
                    px: 13
                    color: "#687790"
                    Layout.fillWidth: true
                }
            }
            Act {
                kind: app.motion ? "soft" : "secondary"
                text: app.motion ? "Включены" : "Отключены"
                glyph: app.motion ? "check" : "box"
                onClicked: app.toggleMotion()
            }
        }
    }
}
