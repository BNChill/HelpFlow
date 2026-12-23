import QtQuick
import QtQuick.Layouts

Card {
    id: c
    property var stats: ({})
    property int days: 7
    signal change(int count)
    property var series: stats.series || [[], []]
    property var labels: stats.labels || []
    property real maximum: Math.max(4, Math.ceil(Math.max(...series[0], ...series[1], 0) / 4) * 4)
    property real progress: 1
    onSeriesChanged: {
        draw.restart();
        plot.requestPaint();
    }
    onProgressChanged: plot.requestPaint()
    NumberAnimation {
        id: draw
        target: c
        property: "progress"
        from: 0
        to: 1
        duration: app.ms(520)
        easing.type: Easing.OutCubic
    }
    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 21
        spacing: 12
        RowLayout {
            Layout.fillWidth: true
            Txt {
                text: "Динамика заявок"
                strong: true
                px: 17
                Layout.fillWidth: true
            }
            Pick {
                implicitHeight: 33
                implicitWidth: 120
                model: ["7 дней", "14 дней", "30 дней"]
                onActivated: c.change([7, 14, 30][currentIndex])
            }
        }
        RowLayout {
            spacing: 7
            Repeater {
                model: ["Создано", "Решено"]
                RowLayout {
                    required property int index
                    required property string modelData
                    spacing: 6
                    Layout.rightMargin: 14
                    Rectangle {
                        Layout.preferredWidth: 9
                        Layout.preferredHeight: 9
                        radius: 5
                        color: parent.index ? "#18b596" : "#4165f6"
                    }
                    Txt {
                        text: parent.modelData
                        color: "#6a768e"
                        px: 12
                    }
                }
            }
        }
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.topMargin: 8
            Repeater {
                model: 5
                Item {
                    required property int index
                    y: index * (parent.height - 23) / 4
                    width: parent.width
                    Txt {
                        y: -height / 2
                        text: String(c.maximum * (4 - parent.index) / 4)
                        color: "#8491a6"
                        px: 11
                    }
                    Rectangle {
                        x: 26
                        width: parent.width - 33
                        height: 1
                        color: "#edf0f6"
                    }
                }
            }
            Canvas {
                id: plot
                antialiasing: true
                x: 24
                y: -6
                width: parent.width - 28
                height: parent.height - 11
                onWidthChanged: requestPaint()
                onHeightChanged: requestPaint()
                onPaint: {
                    let ctx = getContext("2d");
                    ctx.reset();
                    if (c.labels.length < 2)
                        return;
                    const w = width - 8, h = height - 12;
                    for (let j = 0; j < 2; j++) {
                        const v = c.series[j], dx = w / (v.length - 1), color = j ? "#18b596" : "#4165f6";
                        function point(i) {
                            return 6 + h - h * v[i] * c.progress / c.maximum;
                        }
                        function path() {
                            ctx.beginPath();
                            ctx.moveTo(4, point(0));
                            for (let i = 1; i < v.length; i++) {
                                let half = 4 + (i - .5) * dx;
                                ctx.bezierCurveTo(half, point(i - 1), half, point(i), 4 + i * dx, point(i));
                            }
                        }
                        path();
                        ctx.lineTo(4 + w, 6 + h);
                        ctx.lineTo(4, 6 + h);
                        ctx.closePath();
                        const g = ctx.createLinearGradient(0, 0, 0, h + 6);
                        g.addColorStop(0, j ? "rgba(24,181,150,.13)" : "rgba(65,101,246,.22)");
                        g.addColorStop(1, "rgba(255,255,255,0)");
                        ctx.fillStyle = g;
                        ctx.fill();
                        path();
                        ctx.lineWidth = 2.7;
                        ctx.strokeStyle = color;
                        ctx.stroke();
                        if (v.length <= 14) {
                            for (let i = 0; i < v.length; i++) {
                                ctx.beginPath();
                                ctx.arc(4 + i * dx, point(i), 3.4, 0, Math.PI * 2);
                                ctx.fillStyle = "white";
                                ctx.fill();
                                ctx.lineWidth = 2;
                                ctx.stroke();
                            }
                        }
                    }
                }
                MouseArea {
                    id: hover
                    anchors.fill: parent
                    hoverEnabled: true
                    property int pos: Math.max(0, Math.min(c.labels.length - 1, Math.round((mouseX - 4) * (c.labels.length - 1) / Math.max(1, width - 8))))
                    Rectangle {
                        visible: hover.containsMouse && c.labels.length > 0
                        radius: 8
                        color: "#19253d"
                        height: 46
                        width: 145
                        x: Math.min(parent.width - width, Math.max(0, hover.mouseX - width / 2))
                        y: Math.max(0, hover.mouseY - 54)
                        Txt {
                            anchors.centerIn: parent
                            color: "white"
                            px: 11
                            text: (c.labels[hover.pos] || "") + "    Создано " + (c.series[0][hover.pos] || 0) + "\nРешено " + (c.series[1][hover.pos] || 0)
                        }
                    }
                }
            }
            Repeater {
                model: c.labels
                Txt {
                    required property int index
                    required property string modelData
                    visible: index % Math.ceil(c.labels.length / 7) === 0
                    x: Math.min(parent.width - width, 28 + index * (parent.width - 36) / Math.max(1, c.labels.length - 1) - width / 2)
                    y: parent.height - height + 3
                    text: modelData
                    px: 11
                    color: "#77859a"
                }
            }
        }
    }
}
