import QtQuick

Text {
    property int px: 14
    property bool strong: false
    font.family: "Inter"
    font.pixelSize: px
    font.bold: strong
    font.letterSpacing: px > 22 ? -0.75 : (strong ? -0.26 : 0)
    color: "#192237"
    textFormat: Text.PlainText
    verticalAlignment: Text.AlignVCenter
    elide: Text.ElideRight
}
