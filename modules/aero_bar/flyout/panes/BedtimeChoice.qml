import QtQuick
import "../../components"

// Two related choices share a sliding glass selection.
Rectangle {
    id: root
    required property string first
    required property string second
    required property bool secondSelected
    signal selected(bool second)

    height: 28
    radius: height / 2
    border.color: "#829aaf"
    gradient: Gradient {
        GradientStop { position: 0; color: "#b6c7d4" }
        GradientStop { position: 0.24; color: "#e4edf5" }
        GradientStop { position: 1; color: "#fafcfe" }
    }

    Rectangle {
        width: parent.width / 2 - 2
        height: parent.height - 4
        y: 2
        x: root.secondSelected ? parent.width / 2 : 2
        radius: height / 2
        gradient: SplitGradient {
            colors: ["#effaff", "#d2e9f8", "#acd2ea", "#c9e7f7"]
        }
        Behavior on x {
            NumberAnimation { duration: 190; easing.type: Easing.InOutCubic }
        }
        Bevel {
            anchors.fill: parent
            radius: parent.radius
            outerColor: "#5686a7"
            innerColor: "#b3ffffff"
        }
        Rectangle {
            x: 5
            y: 2
            width: parent.width - 10
            height: parent.height * 0.4
            radius: height / 2
            gradient: Gradient {
                GradientStop { position: 0; color: "#8affffff" }
                GradientStop { position: 1; color: "#00ffffff" }
            }
        }
    }

    Repeater {
        model: [root.first, root.second]
        MouseArea {
            id: option
            required property int index
            required property string modelData
            width: root.width / 2
            height: root.height
            x: index * width
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.selected(index === 1)
            Text {
                anchors.centerIn: parent
                readonly property bool selected: root.secondSelected === (option.index === 1)
                color: option.containsMouse ? "#0a2034" : selected ? "#143853" : "#405366"
                style: Text.Raised
                styleColor: "#caffffff"
                Behavior on color { ColorAnimation { duration: 180 } }
                font.pixelSize: root.height >= 32 ? 13 : 12
                text: option.modelData
            }
        }
    }
}
