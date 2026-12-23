import QtQuick
import QtQuick.Layouts
import "icons.js" as Glyph

Image {
    property string glyph: ""
    property color ink: "#56637b"
    property int size: 19
    source: Glyph.url(glyph, ink)
    sourceSize.width: size * 2
    sourceSize.height: size * 2
    width: size
    Layout.preferredWidth: size
    Layout.preferredHeight: size
    height: size
    fillMode: Image.PreserveAspectFit
    mipmap: true
}
