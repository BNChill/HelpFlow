import QtQuick
import QtQuick.Layouts

Card {
    id: box
    property var values: ({})
    property var names: categories
    property var shades: ["#4063ef", "#8c67e9", "#19b49b", "#f7ad43"]
    property string heading: "По категориям"
    property int total: names.reduce((n, k) => n + (values[k] || 0), 0)
    property real fraction: 1
    onValuesChanged: {
        anim.restart();
        ring.requestPaint();
    }
    onFractionChanged: ring.requestPaint()
    NumberAnimation {
        id: anim
        target: box
        property: "fraction"
        from: .03
        to: 1
        duration: app.ms(620)
        easing.type: Easing.OutCubic
    }
    Txt {
        text: box.heading
        strong: true
        px: 17
        x: 21
        y: 26
    }
    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 20
        anchors.rightMargin: 20
        anchors.topMargin: 52
        spacing: parent.width < 380 ? 11 : 21
        Item {
            Layout.preferredWidth: Math.min(154, box.width * .38)
            Layout.preferredHeight: width
            Canvas {
                id: ring
                anchors.fill: parent
                antialiasing: true
                onWidthChanged: requestPaint()
                onPaint: {
                    let ctx = getContext("2d");
                    ctx.reset();
                    let r = width / 2, pos = -Math.PI / 2;
                    ctx.lineWidth = width * .119;
                    if (!box.total) {
                        ctx.beginPath();
                        ctx.arc(r, r, r * .85, 0, 2 * Math.PI);
                        ctx.strokeStyle = "#e9edf6";
                        ctx.stroke();
                        return;
                    }
                    for (let i = 0; i < box.names.length; i++) {
                        let n = box.values[box.names[i]] || 0;
                        if (n <= 0)
                            continue;
                        let a = Math.PI * 2 * n / box.total * box.fraction, gap = n === box.total ? 0 : Math.min(.045, a * .18);
                        ctx.beginPath();
                        ctx.arc(r, r, r * .85, pos + gap / 2, pos + a - gap / 2);
                        ctx.strokeStyle = box.shades[i];
                        ctx.stroke();
                        pos += a;
                    }
                }
            }
            Column {
                anchors.centerIn: parent
                spacing: 1
                Txt {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: String(box.total)
                    strong: true
                    px: 26
                }
                Txt {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "Всего"
                    px: 12
                    color: "#7a869b"
                }
            }
        }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 17
            Repeater {
                model: box.names
                RowLayout {
                    id: item
                    required property string modelData
                    required property int index
                    Layout.fillWidth: true
                    spacing: 7
                    Rectangle {
                        Layout.preferredHeight: 9
                        Layout.preferredWidth: 9
                        radius: 5
                        color: box.shades[item.index]
                    }
                    Txt {
                        text: item.modelData
                        px: box.width < 390 ? 12 : 13
                        color: "#54627a"
                        Layout.fillWidth: true
                    }
                    HoverHandler {
                        cursorShape: Qt.PointingHandCursor
                    }
                    TapHandler {
                        onTapped: app.go("Tickets", item.modelData)
                    }
                    Txt {
                        text: String(box.values[item.modelData] || 0)
                        strong: true
                        px: 13
                    }
                }
            }
        }
    }
}
