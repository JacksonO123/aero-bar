import QtQuick
import Quickshell.Widgets
import "../components"
import "../../../services"
import "../../../utils/path.js" as PathUtils
import "../../../utils/aurora.js" as Aurora

Item {
    id: card

    required property var overview
    required property int wsId

    readonly property var entry: overview.layout.byId[wsId] ?? null
    readonly property real headerH: overview.headerH
    readonly property bool active: entry?.active ?? false
    readonly property bool focusedWs: entry?.focused ?? false
    readonly property bool dropHot: overview.dropTarget !== null && overview.dropTarget.wsId === wsId && overview.dropTarget.type === "move"
    readonly property int windowCount: entry?.count ?? 0

    property real hoverT: hover.hovered && !overview.interacting ? 1 : 0
    property real dropT: dropHot ? 1 : 0
    property real activeT: focusedWs ? 1 : active ? 0.55 : 0

    readonly property var reserved: entry ? entry.mon.reserved : [0, 0, 0, 0]
    readonly property real s: entry ? entry.scale : 0
    readonly property string wallpaper: entry ? Wallpaper.pathFor(entry.mon.name) : ""

    property bool carrying: false
    readonly property bool lifted: overview.liftedCard === card
    property real previewX: NaN
    readonly property bool sliding: slide.running
    x: isNaN(previewX) ? (entry?.x ?? 0) : previewX
    z: lifted ? 400 : 0
    y: entry ? entry.y - headerH : 0
    width: entry ? entry.deskW : 0
    height: entry ? entry.deskH + headerH : 0
    opacity: entry ? 1 : 0

    component Glide: NumberAnimation {
        duration: 280
        easing.type: Easing.OutCubic
    }

    Behavior on x {
        enabled: !card.carrying
        NumberAnimation {
            id: slide
            duration: 190
            easing.type: Easing.OutCubic
            onRunningChanged: {
                if (!running) {
                    Qt.callLater(card.overview.finishWorkspaceMotion);
                }
            }
        }
    }

    Behavior on y {
        Glide {}
    }

    Behavior on width {
        Glide {}
    }

    Behavior on height {
        Glide {}
    }

    Behavior on hoverT {
        NumberAnimation {
            duration: 150
            easing.type: Easing.OutQuad
        }
    }

    Behavior on dropT {
        NumberAnimation {
            duration: 140
            easing.type: Easing.OutQuad
        }
    }

    Behavior on activeT {
        NumberAnimation {
            duration: 200
            easing.type: Easing.OutQuad
        }
    }

    Text {
        anchors.horizontalCenter: parent.horizontalCenter
        y: 1
        width: parent.width
        horizontalAlignment: Text.AlignHCenter
        elide: Text.ElideRight
        text: card.entry?.name ?? ""
        color: "white"
        font.pixelSize: 11
        font.bold: card.focusedWs
        style: Text.Raised
        styleColor: Qt.rgba(0, 0, 0, 0.6)
        opacity: 0.75 + 0.25 * Math.max(card.activeT, card.hoverT)
    }

    Item {
        id: desk
        y: card.headerH
        width: card.width
        height: card.height - card.headerH

        Rectangle {
            anchors.fill: parent
            anchors.margins: -3
            radius: 6
            color: "transparent"
            border.width: 2
            border.color: Qt.rgba(0.55, 0.86, 1.0, 0.85)
            opacity: card.activeT
        }

        ClippingRectangle {
            anchors.fill: parent
            radius: 3
            color: "#1b5f9c"

            Image {
                id: wallpaperImage
                anchors.fill: parent
                source: width > 0 && height > 0 ? PathUtils.fileUrl(card.wallpaper) : ""
                sourceSize: Qt.size(width, height)
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                opacity: status === Image.Ready ? 1 : 0
            }

            Rectangle {
                anchors.fill: parent
                visible: wallpaperImage.opacity < 1

                gradient: Gradient {
                    GradientStop {
                        position: 0.0
                        color: "#2c86cf"
                    }
                    GradientStop {
                        position: 0.55
                        color: "#5fb2e6"
                    }
                    GradientStop {
                        position: 0.8
                        color: "#3f9b6a"
                    }
                    GradientStop {
                        position: 1.0
                        color: "#2b7a4b"
                    }
                }
            }

            Canvas {
                id: aurora
                anchors.fill: parent
                visible: wallpaperImage.opacity < 1
                onWidthChanged: requestPaint()
                onHeightChanged: requestPaint()

                onPaint: {
                    const ctx = getContext("2d");
                    ctx.reset();
                    const w = width, h = height;
                    if (w <= 0 || h <= 0) {
                        return;
                    }

                    Aurora.bubble(ctx, w, h, 0.2, 0.1, w * 0.6, 0.35, "255,255,255");

                    const ribbon = (y0, y1, y2, thickness, color) => {
                        const g = ctx.createLinearGradient(0, 0, w, 0);
                        g.addColorStop(0, Qt.rgba(1, 1, 1, 0));
                        g.addColorStop(0.5, color);
                        g.addColorStop(1, Qt.rgba(1, 1, 1, 0));
                        ctx.fillStyle = g;
                        ctx.beginPath();
                        ctx.moveTo(0, y0 * h);
                        ctx.bezierCurveTo(w * 0.35, y1 * h, w * 0.65, y2 * h, w, y0 * h * 0.8);
                        ctx.lineTo(w, y0 * h * 0.8 + thickness * h);
                        ctx.bezierCurveTo(w * 0.65, y2 * h + thickness * h * 1.6, w * 0.35, y1 * h + thickness * h * 0.4, 0, y0 * h + thickness * h);
                        ctx.closePath();
                        ctx.fill();
                    };

                    ribbon(0.62, 0.35, 0.8, 0.06, Qt.rgba(0.85, 0.97, 1, 0.45));
                    ribbon(0.7, 0.5, 0.95, 0.04, Qt.rgba(0.7, 1, 0.75, 0.35));
                }
            }

            Rectangle {
                visible: card.reserved[3] > 0
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                height: Math.max(2, card.reserved[3] * card.s)

                gradient: SplitGradient {
                    colors: {
                        const top = Qt.rgba(0.75, 0.75, 0.75, 0.9);
                        const aboveSplit = Qt.rgba(0.2, 0.2, 0.2, 0.85);
                        const belowSplit = Qt.rgba(0.06, 0.06, 0.06, 0.85);
                        return [top, aboveSplit, belowSplit, belowSplit];
                    }
                }

                Rectangle {
                    x: 2
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.max(2, parent.height * 0.75)
                    height: width
                    radius: width / 2
                    color: "#4aa8ff"
                }
            }

            Rectangle {
                visible: card.reserved[1] > 0
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                height: Math.max(2, card.reserved[1] * card.s)
                color: Qt.rgba(0.08, 0.08, 0.08, 0.8)
            }

            Text {
                anchors.centerIn: parent
                visible: card.windowCount === 0
                text: "Empty"
                color: "white"
                opacity: 0.55
                font.pixelSize: 11
                font.italic: true
                style: Text.Raised
                styleColor: Qt.rgba(0, 0, 0, 0.4)
            }

            Win7Hover {
                radius: 3
                opacity: card.hoverT * 0.8
                pressedT: deskMouse.pressed ? 1 : 0
            }

            Rectangle {
                anchors.fill: parent
                color: Qt.rgba(0.55, 0.88, 1.0, 0.22)
                opacity: card.dropT
            }
        }

        Bevel {
            anchors.fill: parent
            radius: 3
            outerColor: Qt.rgba(0, 0, 0, 0.7)
            innerColor: Qt.rgba(1, 1, 1, 0.3 + 0.25 * card.hoverT)
        }

        Rectangle {
            anchors.fill: parent
            anchors.margins: -2
            radius: 5
            color: "transparent"
            border.width: 2
            border.color: "#a8ecff"
            opacity: card.dropT
        }
    }

    HoverHandler {
        id: hover

        onHoveredChanged: {
            if (hovered) {
                card.overview.hoveredCard = card;
            } else if (card.overview.hoveredCard === card) {
                card.overview.hoveredCard = null;
            }
        }
    }

    MouseArea {
        id: deskMouse
        anchors.fill: parent
        property point start
        property real grabX
        preventStealing: true
        cursorShape: card.carrying ? Qt.ClosedHandCursor : card.wsId > 0 ? Qt.OpenHandCursor : Qt.PointingHandCursor
        onPressed: mouse => {
            grabX = mouse.x;
            start = mapToItem(card.overview.windowLayerItem, mouse.x, mouse.y);
        }
        onPositionChanged: mouse => {
            if (!pressed || card.wsId <= 0) {
                return;
            }
            const p = mapToItem(card.overview.windowLayerItem, mouse.x, mouse.y);
            if (card.carrying || Math.abs(p.x - start.x) > 4) {
                card.overview.updateWorkspaceDrag(card, p.x - grabX);
            }
        }
        onReleased: mouse => {
            if (card.carrying) {
                const p = mapToItem(card.overview.windowLayerItem, mouse.x, mouse.y);
                card.overview.updateWorkspaceDrag(card, p.x - grabX);
                card.overview.endWorkspaceDrag(p.y < 0 || p.y > card.overview.layout.height);
            } else if (containsMouse) {
                card.overview.activateWorkspace(card.wsId);
            }
        }
        onCanceled: {
            if (card.carrying) {
                card.overview.endWorkspaceDrag(true);
            }
        }
    }
}
