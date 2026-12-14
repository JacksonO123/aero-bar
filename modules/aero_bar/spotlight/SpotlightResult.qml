import QtQuick
import "../components"

Item {
    id: row
    required property string name
    required property string iconSource
    required property int index
    required property bool images
    required property int animationDuration
    required property int fullHeight

    signal select(int index)
    signal activate(int index)

    readonly property bool animated: animationDuration > 0

    height: fullHeight
    clip: true
    ListView.onAdd: {
        if (row.animated)
            expand.start();
    }
    ListView.onRemove: {
        expand.stop();
        if (row.animated)
            collapse.start();
    }
    NumberAnimation {
        id: expand
        target: row
        property: "height"
        from: 0
        to: row.fullHeight
        duration: row.animationDuration
        easing.type: Easing.OutCubic
    }
    SequentialAnimation {
        id: collapse
        PropertyAction { target: row; property: "ListView.delayRemove"; value: true }
        NumberAnimation {
            target: row
            property: "height"
            to: 0
            duration: row.animationDuration
            easing.type: Easing.OutCubic
        }
        PropertyAction { target: row; property: "ListView.delayRemove"; value: false }
    }
    RowHighlight {
        anchors.fill: parent
        anchors.margins: 2
        anchors.rightMargin: 10
        selected: row.ListView.isCurrentItem
        hot: mouse.containsMouse
        glass: true
        animated: row.animated
    }
    Item {
        id: icon
        x: 12
        width: row.images ? 136 : 28
        height: width
        anchors.verticalCenter: parent.verticalCenter

        ImageIcon {
            anchors.fill: parent
            visible: !row.images || preview.status !== Image.Ready
            desktopIcon: row.images ? "image-x-generic" : row.iconSource
            size: icon.width
        }
        Image {
            id: preview
            anchors.fill: parent
            asynchronous: true
            fillMode: Image.PreserveAspectFit
            sourceSize: Qt.size(136, 136)
            source: row.images ? row.iconSource : ""
        }
    }
    Text {
        anchors.left: icon.right
        anchors.leftMargin: 12
        anchors.right: parent.right
        anchors.rightMargin: 16
        anchors.verticalCenter: parent.verticalCenter
        text: row.name
        textFormat: Text.PlainText
        color: "#162737"
        font.pixelSize: 15
        elide: Text.ElideRight
    }
    MouseArea {
        id: mouse
        anchors.fill: parent
        enabled: row.index >= 0 && !row.ListView.delayRemove
        hoverEnabled: true
        onClicked: row.select(row.index)
        onDoubleClicked: row.activate(row.index)
    }
}
