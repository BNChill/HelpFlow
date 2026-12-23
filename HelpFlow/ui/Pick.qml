import QtQuick
import QtQuick.Controls.Basic

ComboBox {
    id: c
    implicitHeight: 40
    implicitWidth: 155
    leftPadding: 13
    rightPadding: 34
    hoverEnabled: true
    font.family: "Inter"
    font.pixelSize: 13
    delegate: ItemDelegate {
        id: opt
        required property var modelData
        required property int index
        width: c.popup.width - 10
        height: 36
        contentItem: Txt {
            text: opt.modelData
            px: 13
            color: opt.index === c.currentIndex ? "#3559ed" : "#344259"
        }
        background: Rectangle {
            radius: 7
            color: opt.highlighted || opt.hovered ? "#eff3ff" : "white"
        }
        highlighted: c.highlightedIndex === index
    }
    contentItem: Txt {
        text: c.displayText
        px: 13
        color: "#3e4d65"
    }
    indicator: Icon {
        glyph: "down"
        size: 16
        x: c.width - 27
        anchors.verticalCenter: parent.verticalCenter
        rotation: c.down ? 180 : 0
        Behavior on rotation {
            NumberAnimation {
                duration: app.ms(140)
            }
        }
    }
    background: Rectangle {
        color: "white"
        radius: 9
        border.color: c.activeFocus || c.hovered ? "#7191fa" : "#dce2ec"
    }
    popup: Popup {
        y: c.height + 4
        width: Math.max(c.width, 166)
        implicitHeight: Math.min(contentItem.implicitHeight + 10, 300)
        padding: 5
        margins: 8
        background: Rectangle {
            color: "white"
            radius: 10
            border.color: "#dce2ee"
        }
        contentItem: ListView {
            implicitHeight: contentHeight
            clip: true
            model: c.popup.visible ? c.delegateModel : null
            currentIndex: c.highlightedIndex
            ScrollIndicator.vertical: ScrollIndicator {}
        }
        enter: Transition {
            NumberAnimation {
                property: "opacity"
                from: 0
                to: 1
                duration: app.ms(100)
            }
        }
    }
}
