import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

Flickable {
    id: f
    default property alias contents: body.data
    property int gap: app.compact ? 20 : 32
    boundsBehavior: Flickable.StopAtBounds
    contentHeight: body.implicitHeight + 48
    contentWidth: width
    clip: true
    ScrollBar.vertical: ScrollBar {
        policy: ScrollBar.AsNeeded
    }
    ColumnLayout {
        id: body
        width: Math.max(1, f.width - 2 * f.gap)
        x: f.gap
        y: 24
        spacing: 19
    }
}
