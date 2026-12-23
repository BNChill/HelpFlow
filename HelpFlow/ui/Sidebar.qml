import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

Rectangle {
    id: rail
    property bool slim: app.compact
    color: "white"
    Rectangle {
        width: 1
        height: parent.height
        anchors.right: parent.right
        color: "#e4e8f1"
    }
    ColumnLayout {
        anchors.fill: parent
        anchors.margins: rail.slim ? 12 : 16
        spacing: 5
        RowLayout {
            Layout.topMargin: 6
            Layout.bottomMargin: rail.slim ? 12 : 29
            Layout.leftMargin: rail.slim ? 9 : 9
            spacing: 10
            Image {
                source: "assets/mark.svg"
                sourceSize: Qt.size(76, 76)
                Layout.preferredWidth: 36
                Layout.preferredHeight: 36
            }
            Txt {
                text: "HelpFlow"
                strong: true
                px: 23
                visible: !rail.slim
                font.letterSpacing: -1.1
            }
        }
        Repeater {
            model: [["Обзор", "overview", "Overview"], ["Заявки", "inbox", "Tickets"], ["Приоритеты", "priority", "Priority"], ["ИИ-помощник", "spark", "Assistant"], ["Аналитика", "graph", "Reports"], ["История", "history", "History"], ["Пользователи", "user", "Users"]]
            delegate: Button {
                id: nav
                required property var modelData
                required property int index
                visible: index !== 6 || app.user?.role === "admin"
                objectName: modelData[2]
                property bool chosen: app.page === modelData[2]
                Layout.fillWidth: true
                Layout.preferredHeight: rail.slim ? 42 : 45
                Layout.topMargin: index === 4 ? 24 : 0
                Rectangle {
                    visible: nav.index === 4
                    y: -15
                    width: nav.width
                    height: 1
                    color: "#edf0f5"
                }
                padding: 0
                hoverEnabled: true
                scale: down ? .96 : 1
                Behavior on scale {
                    NumberAnimation {
                        duration: app.ms(110)
                    }
                }
                onClicked: app.go(modelData[2])
                background: Rectangle {
                    color: nav.chosen ? "#eaf0ff" : nav.hovered || nav.visualFocus ? "#f4f6fb" : "transparent"
                    radius: 11
                    Behavior on color {
                        ColorAnimation {
                            duration: app.ms(165)
                        }
                    }
                }
                contentItem: RowLayout {
                    spacing: 12
                    Icon {
                        glyph: nav.modelData[1]
                        size: 19
                        ink: nav.chosen ? "#3259ec" : "#67758a"
                        Layout.leftMargin: rail.slim ? 17 : 14
                    }
                    Txt {
                        visible: !rail.slim
                        text: nav.modelData[0]
                        px: 14
                        strong: nav.chosen
                        color: nav.chosen ? "#3156e2" : "#43516a"
                        Layout.fillWidth: true
                    }
                    Item {
                        Layout.fillWidth: rail.slim
                    }
                }
                ToolTip.visible: rail.slim && hovered
                ToolTip.text: modelData[0]
                Accessible.name: modelData[0]
                HoverHandler {
                    cursorShape: Qt.PointingHandCursor
                }
            }
        }
        Item {
            Layout.fillHeight: true
        }
        Rectangle {
            visible: isDemo && !rail.slim
            Layout.fillWidth: true
            Layout.preferredHeight: 36
            Layout.bottomMargin: 8
            color: "#f5f7fb"
            radius: 9
            Txt {
                anchors.centerIn: parent
                text: "Демонстрационная база"
                color: "#67758b"
                px: 12
            }
        }
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 1
            color: "#e9edf4"
        }
        Button {
            id: profile
            objectName: "Profile"
            Layout.fillWidth: true
            Layout.preferredHeight: 60
            padding: 0
            hoverEnabled: true
            background: Rectangle {
                color: app.page === "Profile" ? "#eef2ff" : profile.hovered ? "#f6f8fb" : "white"
                radius: 10
            }
            contentItem: RowLayout {
                spacing: 10
                Rectangle {
                    Layout.leftMargin: 8
                    Layout.preferredWidth: 36
                    Layout.preferredHeight: 36
                    radius: 18
                    color: "#e8edfd"
                    Txt {
                        anchors.centerIn: parent
                        text: app.user ? app.initials(app.user.name) : ""
                        strong: true
                        color: "#3e58af"
                        px: 13
                    }
                }
                ColumnLayout {
                    spacing: 3
                    visible: !rail.slim
                    Layout.fillWidth: true
                    Txt {
                        text: app.user?.name || ""
                        px: 13
                        strong: true
                        Layout.fillWidth: true
                    }
                    Txt {
                        text: app.user ? roles[app.user.role] : ""
                        px: 12
                        color: "#69758b"
                        Layout.fillWidth: true
                    }
                }
                Icon {
                    visible: !rail.slim
                    glyph: "right"
                    size: 15
                    Layout.rightMargin: 6
                }
            }
            onClicked: app.go("Profile")
            ToolTip.visible: hovered
            ToolTip.text: "Профиль"
            HoverHandler {
                cursorShape: Qt.PointingHandCursor
            }
        }
        Act {
            objectName: "exit"
            Layout.fillWidth: true
            glyph: "logout"
            kind: "ghost"
            text: rail.slim ? "" : "Выйти из аккаунта"
            hint: "Выйти"
            onClicked: app.leave()
        }
    }
}
