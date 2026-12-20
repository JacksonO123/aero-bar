pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Hyprland
import Quickshell.Widgets
import "../flyout"
import "../../../utils/colors.js" as ColorUtils
import "../../../services"
import "../../../utils/constants.js" as Constants

ListView {
    id: root
    orientation: ListView.Horizontal
    interactive: false
    anchors.alignWhenCentered: false
    // Keep the internal current-item highlight out of the width calculation.
    currentIndex: -1
    // ListView.contentWidth can miss a resizing neighbor during delayed removal.
    implicitWidth: contentItem.children.reduce((total, item) => total + item.width, 0)
    implicitHeight: 22
    model: Hyprland.workspaces

    readonly property bool hovered: hoverHandler.hovered
    readonly property var occupied: new Set(Hyprland.toplevels.values.map(t => t.workspace))
    property int highlightWorkspaceId: Constants.NO_WORKSPACE
    required property Flyout flyoutEl
    signal buttonClicked

    function workspaceAt(item, px, py) {
        const p = root.contentItem.mapFromItem(item, px, py);
        if (p.y < -6 || p.y > root.height + 6)
            return null;

        for (let i = 0; i < root.count; ++i) {
            const button = root.itemAtIndex(i);
            if (button?.enabled && button.width > 0 && p.x >= button.x && p.x <= button.x + button.width)
                return root.model.values[i];
        }
        return null;
    }

    HoverHandler {
        id: hoverHandler
    }

    component Glide: NumberAnimation {
        duration: 150
        easing.type: Easing.OutSine
    }

    delegate: Item {
        id: slot

        required property var modelData

        // Include the gap in the animation so adjacent buttons move smoothly.
        width: (frame.implicitWidth + 8) * opacity
        height: root.height
        enabled: !ListView.delayRemove && !!modelData

        ListView.delayRemove: disappear.running
        ListView.onAdd: appear.start()
        ListView.onRemove: {
            appear.stop();
            disappear.start();
        }

        Glide on opacity {
            id: appear
            running: false
            from: 0
            to: 1
        }

        Glide on opacity {
            id: disappear
            running: false
            to: 0
        }

        Win7Frame {
            id: frame

            x: (slot.width - width) / 2

            property real isActive: slot.modelData?.active ? 1 : 0
            property real hasContent: root.occupied.has(slot.modelData) ? 1 : 0
            property real highlightT: slot.modelData && root.highlightWorkspaceId === HyprState.keyOf(slot.modelData) ? 1 : 0

            Behavior on isActive { Glide {} }
            Behavior on hasContent { Glide {} }
            Behavior on highlightT { Glide {} }

            scale: slot.opacity * (1 - 0.05 * frame.pressedT)

            implicitWidth: 46 + (frame.isActive * 12)
            height: slot.height
            frameOpacity: 2 + frame.pressedT + (frame.hoverT / 2) + frame.highlightT

            onClicked: {
                root.flyoutEl.close();
                slot.modelData?.activate();
                root.buttonClicked();
            }

            ClippingRectangle {
                anchors.fill: parent
                color: Qt.rgba(1, 1, 1, 0.2 * frame.hoverT + 0.15 * frame.pressedT)
                radius: frame.radius

                TwoToneBackground {
                    type: "foreground"
                    tintStrength: 0.2
                    bodyAlpha: 0.95
                }

                Rectangle {
                    anchors.fill: parent
                    anchors.margins: 2
                    radius: frame.radius
                    color: Qt.rgba(0.38, 0.56, 0.64, frame.isActive * 0.15625)
                }

                Rectangle {
                    anchors.fill: parent
                    color: Qt.rgba(0.55, 0.88, 1.0, 0.35 * frame.highlightT)
                }

                Rectangle {
                    width: 7
                    height: 7
                    radius: height / 2
                    anchors.centerIn: parent
                    anchors.alignWhenCentered: false
                    color: ColorUtils.interpolateColors("gray", "white", frame.hasContent)
                }
            }
        }
    }
}
