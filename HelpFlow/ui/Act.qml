import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

Button {
    id: b
    property string glyph: ""
    property string kind: "primary"
    property int px: 13
    property string hint: ""
    property bool subtle: kind === "ghost" || kind === "link"
    property color base: kind === "danger" ? "#ce3546" : kind === "primary" ? "#3659ed" : kind === "soft" ? "#eaf0ff" : subtle ? "transparent" : "#ffffff"
    property color ink: kind === "danger" || kind === "primary" ? "white" : kind === "soft" || kind === "link" ? "#3155e7" : "#47556e"
    implicitWidth: text ? contentItem.implicitWidth + (subtle ? 14 : 30) : implicitHeight
    implicitHeight: 40
    padding: 0
    hoverEnabled: true
    opacity: enabled ? 1 : 0.46
    scale: down ? 0.966 : 1
    Behavior on scale {
        NumberAnimation {
            duration: app.ms(105)
            easing.type: Easing.OutCubic
        }
    }
    background: Rectangle {
        radius: 10
        color: b.down ? (b.subtle ? "#dce6ff" : Qt.darker(b.base, 1.13)) : b.hovered ? (b.subtle || b.kind === "secondary" ? "#eef2fc" : Qt.darker(b.base, 1.055)) : b.base
        border.width: b.visualFocus ? 2 : b.kind === "secondary" ? 1 : 0
        border.color: b.visualFocus ? "#81a6ff" : "#dfe4ef"
        Behavior on color {
            ColorAnimation {
                duration: app.ms(135)
            }
        }
    }
    contentItem: RowLayout {
        spacing: 8
        Item {
            Layout.fillWidth: true
        }
        Icon {
            visible: !!b.glyph
            glyph: b.glyph
            ink: b.ink
            size: 18
            Layout.preferredWidth: size
            Layout.preferredHeight: size
        }
        Txt {
            visible: !!b.text
            text: b.text
            color: b.ink
            strong: true
            px: b.px
        }
        Item {
            Layout.fillWidth: true
        }
    }
    ToolTip.visible: hovered && !!hint
    ToolTip.delay: 550
    ToolTip.text: hint
    Accessible.name: text || hint
    HoverHandler {
        cursorShape: Qt.PointingHandCursor
    }
}
