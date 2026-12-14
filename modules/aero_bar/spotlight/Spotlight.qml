import QtQuick
import QtQuick.Controls as Controls
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../../../services"
import "../components"
import "../startmenu"

Scope {
    id: root

    property Socket client: null
    property var rows: []
    property bool images: false
    property bool mathEnabled: false
    property bool launching: false
    property string launchError: ""
    property string query: ""
    property string answer: ""
    function updateSearch(text) {
        launchError = "";
        const trimmed = text.trim();
        if (query !== trimmed) {
            query = trimmed;
            if (client && mathEnabled && query.length > 0)
                send(client, {calculate: query});
            else
                answer = "";
        }
        if (client)
            filterResults(trimmed);
    }

    ListModel { id: results }

    function send(peer, message) {
        peer.write(JSON.stringify(message) + "\n");
        peer.flush();
    }

    function searchName(text) {
        return images ? text : text.toLowerCase();
    }

    function filterResults(text) {
        const needle = searchName(text);
        let index = 0;
        // Both lists follow the source order. Keep matching entries in the
        // model so ListView animates only actual insertions and removals.
        for (const row of rows) {
            if (!row.searchName.includes(needle))
                continue;
            let end = index;
            while (end < results.count && results.get(end).resultId < row.id)
                ++end;
            if (end > index)
                results.remove(index, end - index);
            if (index === results.count || results.get(index).resultId !== row.id)
                results.insert(index, {resultId: row.id, name: row.name, iconSource: row.icon});
            ++index;
        }
        if (index < results.count)
            results.remove(index, results.count - index);
        list.currentIndex = results.count > 0 ? 0 : -1;
        list.forceLayout();
        list.positionViewAtBeginning();
    }

    function dismiss() {
        if (!client)
            return;
        const peer = client;
        client = null;
        send(peer, {cancel: true});
        peer.connected = false;
    }

    function activate(index) {
        if (!client || launching || index < 0 || index >= results.count)
            return;
        launching = true;
        send(client, {id: results.get(index).resultId});
    }

    function openPicker(peer, message) {
        dismiss();
        panel.screen = Quickshell.screens.find(screen => screen.name === Screens.focused) ?? Quickshell.screens[0];
        search.clear();
        answer = "";
        launchError = "";
        launching = false;

        images = message.images;
        mathEnabled = message.math;
        for (const row of message.rows)
            row.searchName = searchName(row.name);
        rows = message.rows;
        client = peer;
        filterResults("");
        search.focusInput();
    }

    function receive(peer, message) {
        switch (message.action) {
        case "open":
            openPicker(peer, message);
            break;
        case "close":
            dismiss();
            peer.connected = false;
            break;
        case "done":
            peer.connected = false;
            break;
        case "answer":
            if (peer === client && message.query === query)
                answer = message.answer;
            break;
        case "error":
            if (peer === client) {
                launching = false;
                launchError = message.message;
            }
            break;
        }
    }

    onClientChanged: {
        if (!client) {
            rows = [];
            results.clear();
        }
    }

    SocketServer {
        active: true
        path: Quickshell.env("XDG_RUNTIME_DIR") + "/aero-spotlight-" + Quickshell.env("WAYLAND_DISPLAY").split("/").pop()
        handler: Socket {
            id: peer
            parser: SplitParser {
                onRead: data => root.receive(peer, JSON.parse(data))
            }
            onConnectionStateChanged: {
                if (!connected && root.client === peer)
                    root.client = null;
            }
        }
    }

    PanelWindow {
        id: panel
        visible: root.client !== null
        color: "transparent"
        anchors { top: true; left: true; right: true; bottom: true }
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.namespace: "aero-spotlight"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
            onPressed: mouse => {
                if (!dialog.contains(mapToItem(dialog, mouse.x, mouse.y)))
                    root.dismiss();
            }
        }

        AeroWindow {
            id: dialog
            anchors.horizontalCenter: parent.horizontalCenter
            // Center the initial results and keep the search box still while filtering.
            readonly property real initialHeight: 40 + searchPane.height + Math.min(list.maxHeight, root.rows.length * list.rowHeight)
            y: Math.max(12, Math.round((parent.height - initialHeight) / 2))
            width: Math.min(720, parent.width - 24)
            height: 40 + body.height
            title: "Spotlight"
            showCloseButton: false
            onCloseClicked: root.dismiss()

            MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }

            Column {
                id: body
                width: parent.width

                Rectangle {
                    id: searchPane
                    width: parent.width
                    height: 56
                    gradient: Gradient {
                        GradientStop { position: 0; color: "#f7fbff" }
                        GradientStop { position: 1; color: "#dae8f5" }
                    }

                    SearchBox {
                        id: search
                        anchors.fill: parent
                        anchors.margins: 10
                        fontSize: 17
                        placeholder: root.images ? "Search images" : "Search programs"
                        onTextChanged: root.updateSearch(text)
                        Keys.onEscapePressed: root.dismiss()
                        Keys.onUpPressed: list.currentIndex = Math.max(list.count ? 0 : -1, list.currentIndex - 1)
                        Keys.onDownPressed: list.currentIndex = Math.min(list.count - 1, list.currentIndex + 1)
                        Keys.onReturnPressed: root.activate(list.currentIndex)
                        Keys.onEnterPressed: root.activate(list.currentIndex)
                    }
                }

                Text {
                    width: parent.width
                    visible: text !== ""
                    text: root.launchError || root.answer
                    textFormat: Text.PlainText
                    horizontalAlignment: Text.AlignHCenter
                    color: root.launchError ? "#983419" : "#174772"
                    padding: 10
                    elide: Text.ElideRight
                    font.pixelSize: root.launchError ? 14 : 24
                }

                ListView {
                    id: list
                    width: parent.width
                    readonly property int maxHeight: 600
                    height: Math.max(0, Math.min(maxHeight, panel.height - dialog.y - y - 56, count * rowHeight))
                    readonly property int rowHeight: root.images ? 148 : 42
                    readonly property int animationDuration: root.client && Theme.spotlightAnimations ? 132 : 0
                    model: root.client ? results : null
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    highlightMoveDuration: 0
                    Controls.ScrollBar.vertical: Controls.ScrollBar {}

                    Behavior on height {
                        enabled: panel.visible && list.animationDuration > 0
                        NumberAnimation { duration: list.animationDuration; easing.type: Easing.OutCubic }
                    }

                    delegate: SpotlightResult {
                        width: list.width
                        images: root.images
                        fullHeight: list.rowHeight
                        animationDuration: list.animationDuration
                        onSelect: index => list.currentIndex = index
                        onActivate: index => root.activate(index)
                    }
                }
            }
        }
    }
}
