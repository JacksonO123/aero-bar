import QtQuick

// Keep the children laid out at full size while the section slides open.
Item {
    id: root
    default property alias contents: rows.data
    required property bool expanded
    property alias spacing: rows.spacing
    property alias topPadding: rows.topPadding
    property real progress: expanded ? 1 : 0

    width: parent.width
    height: Math.round(rows.height * progress)
    clip: progress < 1
    enabled: expanded
    visible: height > 0

    Behavior on progress {
        NumberAnimation { duration: 210; easing.type: Easing.InOutCubic }
    }

    Column {
        id: rows
        width: parent.width
        opacity: root.progress
    }
}
