import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic

Item {
    id: auth
    property int mode: 0
    function switchMode(n) {
        mode = n;
        pw.text = "";
        repeatPw.text = "";
        otp.text = "";
        pw.reveal = false;
        repeatPw.reveal = false;
        sc.contentY = 0;
        reveal.restart();
    }
    function signIn() {
        if (app.busy)
            return;
        let data = {
            email: address.text,
            password: pw.text,
            name: person.text,
            repeat: repeatPw.text,
            code: otp.text
        };
        if (mode === 0)
            app.call("login", data, u => app.enter(u));
        if (mode === 1)
            app.call("register", data, () => {
                switchMode(0);
                app.notice("Аккаунт создан. Введите пароль для входа.");
            });
        if (mode === 2)
            app.call("request", data, () => {
                switchMode(3);
                app.notice("Если адрес зарегистрирован, код отправлен.");
            });
        if (mode === 3)
            app.call("reset", data, () => {
                switchMode(0);
                app.notice("Пароль обновлён. Войдите с новым паролем.");
            });
    }
    Rectangle {
        id: blue
        width: parent.width * .46
        height: parent.height
        clip: true
        gradient: Gradient {
            GradientStop {
                position: 0
                color: "#243cbb"
            }
            GradientStop {
                position: .54
                color: "#3a5beb"
            }
            GradientStop {
                position: 1
                color: "#557cfe"
            }
        }
        Repeater {
            model: 6
            Rectangle {
                required property int index
                x: -width * .47
                y: blue.height * .56 - width * .22
                width: blue.width * (1.0 + index * .24)
                height: width
                color: "transparent"
                border.width: 1
                border.color: "#30ffffff"
                radius: width / 2
            }
        }
        RowLayout {
            x: 46
            y: 40
            spacing: 10
            Image {
                source: "assets/mark.svg"
                sourceSize: Qt.size(80, 80)
                Layout.preferredWidth: 40
                Layout.preferredHeight: 40
            }
            Txt {
                text: "HelpFlow"
                px: 26
                strong: true
                color: "white"
            }
        }
        Item {
            width: 370
            height: 260
            x: (parent.width - width) / 2
            y: parent.height * .42 - 128
            scale: Math.min(1, blue.width / 540, blue.height / 760)
            Repeater {
                model: 3
                Rectangle {
                    required property int index
                    width: 318
                    height: 186
                    radius: 25
                    x: 26
                    y: 34 + (2 - index) * 25
                    rotation: -10 + (2 - index) * 6
                    color: index === 2 ? "white" : index === 1 ? "#b1cbff" : "#83a7ff"
                    visible: true
                    Item {
                        anchors.fill: parent
                        visible: parent.index === 2
                        Rectangle {
                            x: 26
                            y: 29
                            width: 60
                            height: 60
                            radius: 19
                            color: "#e8efff"
                            Icon {
                                anchors.centerIn: parent
                                glyph: "ticket"
                                size: 32
                                ink: "#3d5fec"
                            }
                        }
                        Rectangle {
                            x: 105
                            y: 41
                            width: 157
                            height: 12
                            radius: 6
                            color: "#2c406e"
                        }
                        Rectangle {
                            x: 105
                            y: 64
                            width: 113
                            height: 9
                            radius: 4
                            color: "#c2cfea"
                        }
                        Repeater {
                            model: 21
                            Rectangle {
                                required property int index
                                x: 22 + index * 13.4
                                y: 110
                                width: 7
                                height: 2
                                color: "#cfdbf3"
                            }
                        }
                        Rectangle {
                            x: 26
                            y: 137
                            width: 93
                            height: 23
                            radius: 11
                            color: "#d5eee9"
                            Rectangle {
                                x: 11
                                y: 8
                                width: 7
                                height: 7
                                radius: 4
                                color: "#189f84"
                            }
                            Rectangle {
                                x: 25
                                y: 9
                                width: 55
                                height: 5
                                radius: 3
                                color: "#52b8a7"
                            }
                        }
                        Rectangle {
                            x: 194
                            y: 144
                            width: 94
                            height: 8
                            radius: 4
                            color: "#dee6fa"
                        }
                    }
                }
            }
            Rectangle {
                x: 275
                y: 110
                width: 92
                height: 92
                radius: 46
                color: "#36c7a2"
                border.width: 6
                border.color: "#ffffff"
                Icon {
                    anchors.centerIn: parent
                    glyph: "check"
                    size: 52
                    ink: "white"
                }
                SequentialAnimation on y {
                    running: app.motion
                    loops: Animation.Infinite
                    NumberAnimation {
                        from: 110
                        to: 99
                        duration: 2050
                        easing.type: Easing.InOutSine
                    }
                    NumberAnimation {
                        from: 99
                        to: 110
                        duration: 2050
                        easing.type: Easing.InOutSine
                    }
                }
            }
            Icon {
                glyph: "spark"
                ink: "white"
                x: 8
                y: 6
                size: 38
            }
        }
        Column {
            x: 46
            y: parent.height - height - 55
            spacing: 10
            width: parent.width - 90
            Txt {
                text: "Служба поддержки"
                px: blue.width > 510 ? 33 : 27
                strong: true
                color: "white"
                width: parent.width
            }
            Txt {
                text: "Заявки, решения и аналитика в одном окне."
                color: "#e4ebff"
                px: 16
                width: parent.width
                wrapMode: Text.Wrap
            }
        }
    }
    Rectangle {
        anchors.left: blue.right
        anchors.right: parent.right
        height: parent.height
        color: "white"
        Flickable {
            id: sc
            anchors.fill: parent
            boundsBehavior: Flickable.StopAtBounds
            clip: true
            contentHeight: Math.max(height, form.implicitHeight + 48)
            ScrollBar.vertical: ScrollBar {}
            ColumnLayout {
                id: form
                spacing: 11
                width: Math.min(392, sc.width - 70)
                x: (sc.width - width) / 2
                y: (sc.contentHeight - height) / 2
                NumberAnimation {
                    id: reveal
                    target: form
                    property: "opacity"
                    from: .25
                    to: 1
                    duration: app.ms(200)
                }
                Txt {
                    text: ["Вход в HelpFlow", "Регистрация", "Забыли пароль?", "Новый пароль"][auth.mode]
                    px: 30
                    strong: true
                }
                Txt {
                    text: [isDemo ? "Выберите роль для быстрого входа или введите данные." : "Введите почту и пароль от вашего аккаунта.", "Первый пользователь новой базы получит права администратора.", "Укажите почту аккаунта. Мы отправим код для сброса пароля.", "Введите шестизначный код из письма. Он действует 10 минут."][auth.mode]
                    px: 14
                    color: "#69758b"
                    wrapMode: Text.Wrap
                    Layout.fillWidth: true
                    Layout.bottomMargin: 13
                }
                Txt {
                    visible: auth.mode === 1
                    text: "Имя и фамилия"
                    strong: true
                    px: 13
                }
                Field {
                    id: person
                    objectName: "authName"
                    visible: auth.mode === 1
                    Layout.fillWidth: true
                    placeholderText: "Имя и фамилия"
                    glyph: "user"
                    maximumLength: 100
                    onAccepted: address.forceActiveFocus()
                }
                Txt {
                    text: "Электронная почта"
                    strong: true
                    px: 13
                }
                Field {
                    id: address
                    objectName: "authEmail"
                    Layout.fillWidth: true
                    placeholderText: "name@example.com"
                    glyph: "mail"
                    readOnly: auth.mode === 3
                    onAccepted: auth.mode === 2 ? auth.signIn() : pw.forceActiveFocus()
                }
                Txt {
                    visible: auth.mode === 3
                    text: "Код из письма"
                    strong: true
                    px: 13
                }
                Field {
                    id: otp
                    visible: auth.mode === 3
                    Layout.fillWidth: true
                    maximumLength: 6
                    placeholderText: "000000"
                    onAccepted: pw.forceActiveFocus()
                }
                RowLayout {
                    visible: auth.mode !== 2
                    Layout.fillWidth: true
                    Txt {
                        text: auth.mode === 3 ? "Новый пароль" : "Пароль"
                        strong: true
                        px: 13
                    }
                    Item {
                        Layout.fillWidth: true
                    }
                    Act {
                        text: "Забыли пароль?"
                        kind: "link"
                        implicitHeight: 28
                        visible: auth.mode === 0
                        onClicked: auth.switchMode(2)
                    }
                }
                Field {
                    id: pw
                    objectName: "authPassword"
                    visible: auth.mode !== 2
                    Layout.fillWidth: true
                    secret: true
                    glyph: "lock"
                    placeholderText: auth.mode === 0 ? "Введите пароль" : "От 10 символов, с буквой и цифрой"
                    onAccepted: auth.mode === 0 ? auth.signIn() : repeatPw.forceActiveFocus()
                }
                Txt {
                    visible: repeatPw.visible
                    text: "Повторите пароль"
                    strong: true
                    px: 13
                }
                Field {
                    id: repeatPw
                    objectName: "authRepeat"
                    visible: auth.mode === 1 || auth.mode === 3
                    secret: true
                    glyph: "lock"
                    Layout.fillWidth: true
                    placeholderText: "Пароль ещё раз"
                    onAccepted: auth.signIn()
                }
                Act {
                    objectName: "submitAuth"
                    text: ["Войти", "Создать аккаунт", "Отправить код", "Сохранить пароль"][auth.mode]
                    implicitHeight: 46
                    Layout.fillWidth: true
                    Layout.topMargin: 10
                    onClicked: auth.signIn()
                }
                Act {
                    objectName: "switchAuth"
                    kind: "link"
                    text: auth.mode === 0 ? "Создать аккаунт" : "Вернуться ко входу"
                    Layout.alignment: Qt.AlignHCenter
                    onClicked: auth.switchMode(auth.mode === 0 ? 1 : 0)
                }
                Rectangle {
                    visible: isDemo && auth.mode === 0
                    Layout.fillWidth: true
                    Layout.preferredHeight: 1
                    color: "#e9edf5"
                    Layout.topMargin: 12
                }
                Txt {
                    visible: isDemo && auth.mode === 0
                    text: "Демонстрационная база"
                    strong: true
                    px: 13
                    Layout.topMargin: 8
                }
                RowLayout {
                    visible: isDemo && auth.mode === 0
                    Layout.fillWidth: true
                    spacing: 7
                    Repeater {
                        model: ["employee", "engineer", "admin"]
                        Act {
                            required property string modelData
                            objectName: "demo_" + modelData
                            Layout.fillWidth: true
                            kind: "secondary"
                            text: roles[modelData]
                            px: 12
                            onClicked: app.call("login", {
                                email: modelData + "@helpflow.test",
                                password: demoSecret
                            }, u => app.enter(u))
                        }
                    }
                }
            }
        }
    }
}
