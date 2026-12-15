import QtQuick

// With no specific day, show the recurring schedule grid.
Rectangle {
    id: root
    required property int day

    width: 16
    height: root.day ? 17 : 15
    radius: 2
    border.color: "#647e96"
    gradient: Gradient {
        GradientStop { position: 0; color: "white" }
        GradientStop { position: 1; color: "#dce9f4" }
    }
    Rectangle {
        width: parent.width
        height: 5
        topLeftRadius: 2
        topRightRadius: 2
        border.color: root.day ? "#a34326" : "#286692"
        gradient: Gradient {
            GradientStop { position: 0; color: root.day ? "#ffbc89" : "#88d7ff" }
            GradientStop { position: 1; color: root.day ? "#d7592c" : "#297cba" }
        }
    }
    Text {
        visible: root.day > 0
        anchors.horizontalCenter: parent.horizontalCenter
        y: 5
        height: parent.height - 6
        verticalAlignment: Text.AlignVCenter
        text: root.day
        color: "#1a3956"
        font.pixelSize: 10
        font.bold: true
    }
    Grid {
        visible: !root.day
        x: 3
        y: 7
        columns: 3
        spacing: 2
        Repeater {
            model: 6
            Rectangle { width: 2; height: 2; color: index === 2 ? "#d36b36" : "#527b9e" }
        }
    }
}
