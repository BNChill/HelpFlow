import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import QtCore

ApplicationWindow {
    id: app
    width: Math.min(Screen.desktopAvailableWidth - 22, 1380)
    height: Math.min(Screen.desktopAvailableHeight - 48, 890)
    minimumWidth: 920
    minimumHeight: 610
    title: "HelpFlow" + (isDemo ? "   •   Демоверсия" : "")
    visible: true
    color: "#f5f7fb"
    property var user: null
    property string page: "Overview"
    property int seq: 0
    property var requests: ({})
    property int session: 0
    property var weights: [0.45, 0.35, 0.20]
    property string preset: ""
    property bool busy: false
    property bool motion: prefs.motion
    property var current: screen.item
    property bool compact: width < 1160 || height < 650
    Settings {
        id: prefs
        property bool motion: true
    }
    function toggleMotion() {
        prefs.motion = !prefs.motion;
    }
    function ms(n) {
        return motion ? n : 0;
    }
    function stamp(s) {
        if (!s)
            return "—";
        let d = new Date(s);
        return Qt.formatDateTime(d, "dd.MM.yy  HH:mm");
    }
    function ident(i) {
        return "#" + String(i).padStart(3, "0");
    }
    function initials(name) {
        return name.trim().split(/\s+/).slice(0, 2).map(w => w.charAt(0)).join("").toUpperCase();
    }
    function notice(s, error = false) {
        note.text = s;
        note.bad = error;
        toast.open();
        hideTimer.restart();
    }
    function call(op, args, done, block = true) {
        if (block && busy)
            return;
        if (block)
            busy = true;
        const n = ++seq;
        requests[n] = {
            cb: done,
            session: session,
            lock: block
        };
        backend.request(n, op, args);
    }
    Connections {
        target: backend
        function onFinished(n, r) {
            const job = app.requests[n];
            delete app.requests[n];
            if (!job || job.session !== app.session)
                return;
            if (job.lock)
                app.busy = false;
            if (r.expired)
                app.clearSession();
            if (!r.ok) {
                app.notice(r.error, true);
                return;
            }
            if (job.cb)
                job.cb(r.data);
        }
    }
    function enter(u) {
        toast.close();
        page = "Overview";
        user = u;
    }
    function clearSession() {
        session++;
        requests = ({});
        busy = false;
        editor.close();
        user = null;
        page = "Overview";
        weights = [.45, .35, .2];
        preset = "";
        toast.close();
    }
    function leave() {
        if (busy)
            return;
        backend.request(++seq, "logout", {});
        clearSession();
    }
    function go(p, filter = "") {
        if (busy || !user || editor.visible)
            return;
        preset = filter;
        if (page === p) {
            refresh();
            return;
        }
        page = p;
    }
    function refresh() {
        if (current && current.reload)
            current.reload();
    }
    function ticket(id = 0, draft = "", category = "") {
        if (!user || busy || editor.visible)
            return;
        call("open", {
            id: id
        }, d => editor.start(d, draft, category));
    }
    function titleFor(p) {
        return ({
                Overview: "Обзор",
                Tickets: "Заявки",
                Priority: "Приоритеты",
                Assistant: "ИИ-помощник",
                Reports: "Аналитика",
                History: "История",
                Users: "Пользователи",
                Profile: "Профиль"
            })[p];
    }
    Shortcut {
        sequence: "Ctrl+N"
        enabled: !!app.user && !editor.visible
        onActivated: app.ticket()
    }
    Shortcut {
        sequence: "Ctrl+F"
        enabled: !!app.user && !editor.visible
        onActivated: {
            app.go("Tickets");
            Qt.callLater(() => {
                if (app.current && app.current.focusSearch)
                    app.current.focusSearch();
            });
        }
    }
    Shortcut {
        sequence: "F5"
        enabled: !!app.user && !editor.visible && !app.busy
        onActivated: app.refresh()
    }
    Loader {
        active: !app.user
        anchors.fill: parent
        source: "Auth.qml"
    }
    RowLayout {
        visible: !!app.user
        anchors.fill: parent
        spacing: 0
        Sidebar {
            Layout.preferredWidth: app.compact ? 78 : 228
            Layout.fillHeight: true
        }
        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 0
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 78
                color: "#ffffff"
                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: app.compact ? 22 : 34
                    anchors.rightMargin: anchors.leftMargin
                    spacing: 12
                    Txt {
                        text: app.titleFor(app.page)
                        px: 24
                        strong: true
                    }
                    Item {
                        Layout.fillWidth: true
                    }
                    Txt {
                        visible: app.width > 1090
                        text: new Date().toLocaleDateString(Qt.locale("ru_RU"), "d MMMM yyyy")
                        color: "#68758b"
                        px: 13
                    }
                    Act {
                        glyph: "refresh"
                        hint: "Обновить  ·  F5"
                        kind: "ghost"
                        onClicked: app.refresh()
                    }
                    Rectangle {
                        Layout.preferredWidth: 1
                        Layout.preferredHeight: 26
                        color: "#e4e9f0"
                    }
                    Act {
                        objectName: "create"
                        text: "Новая заявка"
                        glyph: "plus"
                        hint: "Ctrl + N"
                        onClicked: app.ticket()
                    }
                }
                Rectangle {
                    width: parent.width
                    height: 1
                    anchors.bottom: parent.bottom
                    color: "#e4e8f2"
                }
            }
            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                Loader {
                    id: screen
                    active: !!app.user
                    width: parent.width
                    height: parent.height
                    source: app.page + ".qml"
                    onLoaded: appear.restart()
                    ParallelAnimation {
                        id: appear
                        NumberAnimation {
                            target: screen
                            property: "opacity"
                            from: 0.25
                            to: 1
                            duration: app.ms(190)
                            easing.type: Easing.OutCubic
                        }
                        NumberAnimation {
                            target: screen
                            property: "y"
                            from: 11
                            to: 0
                            duration: app.ms(245)
                            easing.type: Easing.OutCubic
                        }
                    }
                }
            }
        }
    }
    TicketEditor {
        id: editor
        objectName: "editor"
    }
    Popup {
        id: toast
        parent: Overlay.overlay
        z: 5000
        x: (parent.width - width) / 2
        y: parent.height - height - 24
        width: Math.min(parent.width - 40, Math.max(240, note.implicitWidth + 72))
        height: note.contentHeight + 32
        closePolicy: Popup.NoAutoClose
        padding: 0
        background: Rectangle {
            color: note.bad ? "#a82e43" : "#19253d"
            radius: 13
        }
        contentItem: Item {
            Icon {
                glyph: note.bad ? "alert" : "done"
                ink: "white"
                x: 16
                anchors.verticalCenter: parent.verticalCenter
            }
            Txt {
                id: note
                property bool bad: false
                x: 46
                width: parent.width - 62
                anchors.verticalCenter: parent.verticalCenter
                wrapMode: Text.Wrap
                elide: Text.ElideNone
                color: "white"
                px: 14
            }
            TapHandler {
                onTapped: toast.close()
            }
        }
        enter: Transition {
            NumberAnimation {
                property: "opacity"
                from: 0
                to: 1
                duration: app.ms(160)
            }
        }
        exit: Transition {
            NumberAnimation {
                property: "opacity"
                to: 0
                duration: app.ms(140)
            }
        }
        Timer {
            id: hideTimer
            interval: note.bad ? 5000 : 2900
            onTriggered: toast.close()
        }
    }
    Rectangle {
        parent: Overlay.overlay
        z: 4500
        anchors.fill: parent
        visible: app.busy
        color: "transparent"
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.BusyCursor
        }
        BusyIndicator {
            anchors.centerIn: parent
            running: app.busy
            visible: lag.triggeredOnce
        }
        Timer {
            id: lag
            interval: 330
            running: app.busy
            property bool triggeredOnce: false
            onTriggered: triggeredOnce = true
        }
        onVisibleChanged: if (!visible)
            lag.triggeredOnce = false
    }
}
