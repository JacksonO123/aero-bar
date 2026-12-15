import QtQuick
import "../components"

Item {
    id: win

    required property var overview
    required property int index
    required property string address
    required property string cls
    required property string title
    required property int wsId
    required property real gx
    required property real gy
    required property real gw
    required property real gh
    required property bool floating
    required property bool fullscreen
    required property int focusHistoryId

    // windowRect() is null mid-relayout: keep the last spot instead of 0,0
    readonly property var target: overview.windowRect(wsId, gx, gy, gw, gh)
    property var lastTarget: ({
            x: 0,
            y: 0,
            w: 0,
            h: 0
        })
    onTargetChanged: {
        if (target) {
            lastTarget = target;
        }
    }
    readonly property var geo: target ?? lastTarget

    readonly property bool dragging: overview.dragInfo !== null && overview.dragInfo.address === address
    readonly property var movingCard: overview.movingCards[wsId] ?? null
    readonly property bool animate: !movingCard && !dragging && !overview.resizing
    readonly property bool resizingThis: overview.resizeInfo !== null && overview.resizeInfo.address === address
    readonly property bool focused: overview.focusedAddress === address
    readonly property bool swapTarget: overview.dropTarget !== null && overview.dropTarget.type === "swap" && overview.dropTarget.address === address

    x: {
        if (dragging) {
            return overview.pointer.x - overview.dragInfo.offX;
        }
        if (movingCard?.entry) {
            return movingCard.x + (geo.x - movingCard.entry.x);
        }
        return geo.x;
    }
    y: dragging ? overview.pointer.y - overview.dragInfo.offY : geo.y
    width: geo.w
    height: geo.h

    component Glide: NumberAnimation {
        duration: 300
        easing.type: Easing.OutCubic
    }

    Behavior on x {
        enabled: win.animate
        Glide {}
    }

    Behavior on y {
        enabled: win.animate
        Glide {}
    }

    Behavior on width {
        enabled: win.animate
        Glide {}
    }

    Behavior on height {
        enabled: win.animate
        Glide {}
    }

    visible: target !== null || dragging
    z: dragging ? 1000 : (movingCard?.lifted ? 500 : 0) + (floating ? 300 - Math.min(focusHistoryId, 200) : 10)

    property real hoverT: mouseArea.containsMouse && !overview.interacting ? 1 : 0
    property real swapT: swapTarget ? 1 : 0
    property bool spawned: false
    Component.onCompleted: spawned = true

    Behavior on hoverT {
        NumberAnimation {
            duration: 150
            easing.type: Easing.OutQuad
        }
    }

    Behavior on swapT {
        NumberAnimation {
            duration: 140
            easing.type: Easing.OutQuad
        }
    }

    readonly property real borderW: width > 60 ? 2.5 : 1.5
    readonly property real captionH: height >= 46 ? Math.max(8, Math.min(13, height * 0.12)) : Math.max(2, height * 0.08)
    readonly property real iconSize: Math.max(10, Math.min(44, Math.min(width - 2 * borderW, height - captionH - borderW) * 0.46))

    Item {
        id: body
        anchors.fill: parent
        scale: win.dragging ? 1.06 : 1
        opacity: win.spawned ? (win.dragging ? 0.55 : 1) : 0

        Behavior on scale {
            NumberAnimation {
                duration: 160
                easing.type: Easing.OutBack
            }
        }

        Behavior on opacity {
            NumberAnimation {
                duration: 200
            }
        }

        Rectangle {
            x: 1
            y: win.dragging ? 4 : 2
            width: parent.width
            height: parent.height
            radius: 4
            color: Qt.rgba(0, 0, 0, win.dragging ? 0.45 : win.floating ? 0.32 : 0.2)
        }

        Rectangle {
            anchors.fill: parent
            anchors.margins: -2
            radius: 5
            color: "transparent"
            border.width: 1.5
            border.color: Qt.rgba(0.6, 0.9, 1.0, 0.9)
            visible: win.focused && !win.dragging
        }

        Rectangle {
            anchors.fill: parent
            radius: 3

            gradient: SplitGradient {
                split: 0.45
                splitEnd: 0.451
                colors: {
                    const f = win.focused;
                    const top = Qt.rgba(0.82, 0.92, 1.0, f ? 0.85 : 0.7);
                    const aboveSplit = Qt.rgba(0.58, 0.76, 0.93, f ? 0.75 : 0.6);
                    const belowSplit = Qt.rgba(0.38, 0.58, 0.8, f ? 0.75 : 0.6);
                    const bottom = Qt.rgba(0.48, 0.68, 0.88, f ? 0.8 : 0.65);
                    return [top, aboveSplit, belowSplit, bottom];
                }
            }
        }

        Text {
            x: win.borderW + 2
            width: parent.width - 2 * win.borderW - 4 - (closeButton.visible ? closeButton.width + 2 : 0)
            height: win.captionH
            verticalAlignment: Text.AlignVCenter
            visible: win.captionH >= 9 && width > 18
            text: win.title
            elide: Text.ElideRight
            color: "#0b1a2b"
            font.pixelSize: Math.max(7, win.captionH - 4)
            style: Text.Outline
            styleColor: Qt.rgba(1, 1, 1, 0.45)
        }

        Rectangle {
            id: client
            x: win.borderW
            y: win.captionH
            width: Math.max(0, parent.width - 2 * win.borderW)
            height: Math.max(0, parent.height - win.captionH - win.borderW)
            radius: 1.5
            color: Qt.rgba(0.95, 0.97, 0.99, 0.82)
            border.width: 1
            border.color: Qt.rgba(0.08, 0.18, 0.3, 0.5)

            ImageIcon {
                id: icon
                anchors.centerIn: parent
                anchors.verticalCenterOffset: reflection.visible ? -reflection.height * 0.45 : 0
                size: win.iconSize
                wmClass: win.cls
            }

            Reflection {
                id: reflection
                anchors.top: icon.bottom
                anchors.horizontalCenter: icon.horizontalCenter
                target: icon
                fraction: 0.4
                strength: 0.3
                visible: client.height > win.iconSize * 1.7
            }
        }

        Bevel {
            anchors.fill: parent
            radius: 3
            outerColor: Qt.rgba(0, 0, 0, 0.65)
            innerColor: Qt.rgba(1, 1, 1, 0.45)
        }

        Win7Hover {
            radius: 3
            opacity: win.hoverT * 0.9
            pressedT: mouseArea.pressed ? 1 : 0
        }

        Rectangle {
            anchors.fill: parent
            anchors.margins: -2
            radius: 5
            color: Qt.rgba(0.5, 0.88, 1.0, 0.25)
            border.width: 2
            border.color: "#a8ecff"
            opacity: win.swapT
            visible: opacity > 0

            GlassOrb {
                anchors.centerIn: parent
                size: Math.max(16, Math.min(24, Math.min(parent.width, parent.height) * 0.4))
                lightColor: "#d9fbff"
                baseColor: "#2aa6e6"

                Text {
                    anchors.centerIn: parent
                    text: "⇄"
                    color: "white"
                    font.pixelSize: parent.width * 0.62
                    font.bold: true
                    style: Text.Outline
                    styleColor: Qt.rgba(0, 0.1, 0.25, 0.5)
                }
            }
        }

        Rectangle {
            anchors.centerIn: parent
            visible: win.resizingThis
            width: sizeText.implicitWidth + 10
            height: sizeText.implicitHeight + 4
            radius: 3
            color: Qt.rgba(0.02, 0.06, 0.12, 0.75)
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.3)

            Text {
                id: sizeText
                anchors.centerIn: parent
                text: `${Math.round(win.gw)} × ${Math.round(win.gh)}`
                color: "white"
                font.pixelSize: 10
            }
        }

        SmallClose {
            id: closeButton
            anchors.top: parent.top
            anchors.right: parent.right
            anchors.topMargin: 1
            anchors.rightMargin: win.borderW
            width: 20
            height: Math.max(10, Math.min(13, win.captionH))
            radius: 2
            // hidden on the resize band, so the top-right corner can be grabbed
            visible: win.width >= 44 && win.height >= 30 && (win.hoverT > 0.05 || hovered) && mouseArea.edge === ""
            opacity: Math.max(win.hoverT, hovered ? 1 : 0)
            lit: true
            onClicked: win.overview.closeWindow(win.address)
            onHoveredChanged: {
                if (closeButton.hovered) {
                    win.overview.hoveredWindow = win;
                } else if (win.overview.hoveredWindow === win) {
                    win.overview.hoveredWindow = null;
                }
            }
        }
    }

    MouseArea {
        id: mouseArea
        anchors.fill: parent
        anchors.margins: -2
        hoverEnabled: true
        preventStealing: true
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
        z: -1 // under the close button

        onContainsMouseChanged: {
            if (mouseArea.containsMouse) {
                win.overview.hoveredWindow = win;
            } else if (win.overview.hoveredWindow === win) {
                win.overview.hoveredWindow = null;
            }
        }

        property string edge: ""
        property string mode: ""
        property real pressX: 0
        property real pressY: 0

        readonly property string activeEdge: mode === "resize" ? (win.overview.resizeInfo?.edge ?? edge) : edge

        cursorShape: {
            if (mode === "move") {
                return Qt.ClosedHandCursor;
            }
            switch (activeEdge) {
            case "l":
            case "r":
                return Qt.SizeHorCursor;
            case "t":
            case "b":
                return Qt.SizeVerCursor;
            case "tl":
            case "br":
                return Qt.SizeFDiagCursor;
            case "tr":
            case "bl":
                return Qt.SizeBDiagCursor;
            }
            return Qt.PointingHandCursor;
        }

        function edgeAt(mx, my) {
            const x = mx - 2, y = my - 2;
            const m = Math.max(3, Math.min(6, win.width / 5, win.height / 5));
            // early out: resizableEdges() scans every window
            if (x >= m && x <= win.width - m && y >= m && y <= win.height - m) {
                return "";
            }

            const allowed = win.overview.resizableEdges(win);
            let v = "", h = "";
            if (allowed.t && y < m) {
                v = "t";
            } else if (allowed.b && y > win.height - m) {
                v = "b";
            }
            if (allowed.l && x < m) {
                h = "l";
            } else if (allowed.r && x > win.width - m) {
                h = "r";
            }
            return v + h;
        }

        onPositionChanged: mouse => {
            if (!pressed) {
                edge = win.overview.interacting ? "" : edgeAt(mouse.x, mouse.y);
                return;
            }

            const p = mapToItem(win.overview.windowLayerItem, mouse.x, mouse.y);
            if (mode === "pending" && Math.hypot(p.x - pressX, p.y - pressY) > 4) {
                mode = edge !== "" ? "resize" : "move";
                if (mode === "move") {
                    win.overview.beginDrag(win, pressX, pressY);
                } else {
                    win.overview.beginResize(win, edge, pressX, pressY);
                }
            }

            if (mode === "move") {
                win.overview.updateDrag(win, p.x, p.y);
            } else if (mode === "resize") {
                win.overview.updateResize(p.x, p.y);
            }
        }

        onExited: {
            if (!pressed) {
                edge = "";
            }
        }

        onPressed: mouse => {
            if (mouse.button !== Qt.LeftButton) {
                return;
            }
            edge = win.overview.interacting ? "" : edgeAt(mouse.x, mouse.y);
            const p = mapToItem(win.overview.windowLayerItem, mouse.x, mouse.y);
            pressX = p.x;
            pressY = p.y;
            mode = "pending";
        }

        onReleased: mouse => {
            if (mouse.button === Qt.MiddleButton) {
                if (mode === "") {
                    win.overview.closeWindow(win.address);
                }
                return;
            }

            const p = mapToItem(win.overview.windowLayerItem, mouse.x, mouse.y);
            const finished = mode;
            mode = "";

            if (finished === "move") {
                win.overview.endDrag(win, p.x, p.y, false);
            } else if (finished === "resize") {
                win.overview.updateResize(p.x, p.y);
                win.overview.endResize(false);
            } else if (finished === "pending") {
                win.overview.focusWindow(win.address);
            }
        }

        onCanceled: {
            const finished = mode;
            mode = "";
            if (finished === "move") {
                win.overview.endDrag(win, 0, 0, true);
            } else if (finished === "resize") {
                win.overview.endResize(true);
            }
        }
    }
}
