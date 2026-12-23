import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic
import QtQuick.Dialogs

Sheet {
    id: view
    property var stats: ({})
    property var pdf: ({
            url: "",
            index: 0,
            pages: 1
        })
    function reload() {
        app.call("summary", {
            days: 7
        }, r => {
            if (view)
                stats = r;
        }, false);
    }
    function showPage(p) {
        image.source = "";
        pdf = p;
        reader.contentY = 0;
        image.source = p.url;
    }
    function preview() {
        app.call("preview", {
            weights: app.weights
        }, p => {
            showPage(p);
            previewBox.open();
        });
    }
    Component.onCompleted: reload()
    Metrics {
        stats: view.stats
        Layout.fillWidth: true
    }
    RowLayout {
        Layout.fillWidth: true
        spacing: 18
        Breakdown {
            Layout.fillWidth: true
            Layout.preferredWidth: 436
            Layout.preferredHeight: 260
            names: statuses
            values: view.stats.statuses || ({})
            heading: "Статусы заявок"
            shades: ["#4165f6", "#f3ac3d", "#17b594", "#9caac4"]
        }
        Card {
            Layout.fillWidth: true
            Layout.preferredWidth: 445
            Layout.preferredHeight: 260
            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 23
                spacing: 12
                Txt {
                    text: "Распределение по категориям"
                    strong: true
                    px: 17
                    Layout.fillWidth: true
                }
                Repeater {
                    model: categories
                    ColumnLayout {
                        id: cat
                        required property string modelData
                        required property int index
                        property int n: view.stats.categories?.[modelData] || 0
                        property real ratio: view.stats.total ? n / view.stats.total : 0
                        Layout.fillWidth: true
                        spacing: 6
                        RowLayout {
                            Layout.fillWidth: true
                            Txt {
                                text: cat.modelData
                                Layout.fillWidth: true
                                px: 13
                                color: "#52617a"
                            }
                            Txt {
                                text: cat.n + "   ·   " + Math.round(cat.ratio * 100) + "%"
                                strong: true
                                px: 13
                            }
                        }
                        Meter {
                            amount: cat.ratio
                            ink: ["#4165f6", "#8c67e9", "#19b49b", "#f7ad43"][cat.index]
                            Layout.fillWidth: true
                        }
                    }
                }
            }
        }
    }
    Card {
        Layout.fillWidth: true
        Layout.preferredHeight: content.implicitHeight + 48
        ColumnLayout {
            id: content
            x: 24
            y: 24
            width: parent.width - 48
            spacing: 15
            Txt {
                text: "Отчёт по заявкам"
                px: 18
                strong: true
            }
            Txt {
                Layout.fillWidth: true
                color: "#647489"
                wrapMode: Text.Wrap
                text: "PDF содержит сводку, реестр и очередь открытых заявок. CSV сохраняет таблицу с описаниями и решениями. Веса приоритетов — " + app.weights.map(w => Math.round(w * 100) + "%").join(" / ") + "."
            }
            RowLayout {
                Layout.fillWidth: true
                spacing: 10
                Act {
                    text: "Посмотреть PDF"
                    objectName: "preview"
                    glyph: "eye"
                    kind: "secondary"
                    onClicked: view.preview()
                }
                Item {
                    Layout.fillWidth: true
                }
                Pick {
                    id: format
                    model: ["PDF", "CSV"]
                    implicitWidth: 106
                }
                Act {
                    text: "Сохранить"
                    glyph: "download"
                    onClicked: saveDialog.open()
                }
            }
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 1
                color: "#e5eaf4"
            }
            RowLayout {
                Layout.fillWidth: true
                spacing: 10
                Field {
                    id: to
                    Layout.fillWidth: true
                    implicitHeight: 41
                    glyph: "mail"
                    placeholderText: "Почта получателя PDF"
                }
                Act {
                    text: "Отправить отчёт"
                    glyph: "send"
                    kind: "soft"
                    onClicked: app.call("send", {
                        email: to.text,
                        weights: app.weights
                    }, () => app.notice("Почтовый сервер принял отчёт"))
                }
            }
        }
    }
    FileDialog {
        id: saveDialog
        title: "Сохранить отчёт HelpFlow"
        fileMode: FileDialog.SaveFile
        nameFilters: format.currentIndex ? ["CSV (*.csv)"] : ["PDF (*.pdf)"]
        defaultSuffix: format.currentIndex ? "csv" : "pdf"
        onAccepted: app.call("export", {
            weights: app.weights,
            csv: !!format.currentIndex,
            url: selectedFile.toString()
        }, path => app.notice("Сохранено в " + path))
    }

    Popup {
        id: previewBox
        objectName: "previewBox"
        parent: Overlay.overlay
        anchors.centerIn: parent
        width: Math.min(850, app.width - 60)
        height: app.height - 54
        modal: true
        focus: true
        padding: 15
        background: Rectangle {
            color: "white"
            radius: 14
        }
        ColumnLayout {
            anchors.fill: parent
            RowLayout {
                Layout.fillWidth: true
                Txt {
                    text: "Предпросмотр отчёта"
                    px: 18
                    strong: true
                    Layout.fillWidth: true
                }
                Act {
                    kind: "ghost"
                    glyph: "left"
                    enabled: view.pdf.index > 0
                    onClicked: app.call("pdfPage", {
                        page: view.pdf.index - 1
                    }, p => view.showPage(p))
                }
                Txt {
                    text: (view.pdf.index + 1) + " / " + view.pdf.pages
                }
                Act {
                    kind: "ghost"
                    objectName: "nextPage"
                    glyph: "right"
                    enabled: view.pdf.index + 1 < view.pdf.pages
                    onClicked: app.call("pdfPage", {
                        page: view.pdf.index + 1
                    }, p => view.showPage(p))
                }
                Act {
                    kind: "ghost"
                    glyph: "close"
                    hint: "Закрыть"
                    onClicked: previewBox.close()
                }
            }
            Flickable {
                id: reader
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                contentHeight: image.height
                ScrollBar.vertical: ScrollBar {}
                Image {
                    id: image
                    width: reader.width - 15
                    cache: false
                    fillMode: Image.PreserveAspectFit
                    height: width * 1.415
                    asynchronous: false
                }
            }
        }
        onClosed: image.source = ""
    }
}
