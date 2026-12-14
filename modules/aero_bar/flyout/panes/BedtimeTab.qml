import QtQuick
import "../../components"
import "../../../../utils/colors.js" as Colors

MouseArea {
    id: tab
    required property string title
    required property bool selected
    property int day: 0
    width: parent.width / 2
    height: 36
    z: lift
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor

    property real hover: containsMouse ? 1 : 0
    Behavior on hover {
        NumberAnimation { duration: 150; easing.type: Easing.OutQuad }
    }

    property real lift: selected ? 1 : 0
    Behavior on lift {
        NumberAnimation { duration: 210; easing.type: Easing.InOutCubic }
    }

    function shade(rest, hot, active) {
        return Colors.interpolateColors(Colors.interpolateColors(rest, hot, hover), active, lift);
    }

    Rectangle {
        anchors.bottom: parent.bottom
        width: parent.width
        height: 31 + Math.round(5 * tab.lift)
        topLeftRadius: 5
        topRightRadius: 5
        gradient: Gradient {
            GradientStop { position: 0; color: tab.shade("#939fa9", "#4c98c6", "#367fae") }
            GradientStop { position: 1; color: "#79a2bf" }
        }

        Rectangle {
            id: face
            anchors.fill: parent
            anchors.margins: 1
            anchors.bottomMargin: tab.selected ? -1 : 1
            topLeftRadius: 4
            topRightRadius: 4
            gradient: Gradient {
                GradientStop { position: 0; color: tab.shade("#ffffff", "#ffffff", "#effaff") }
                GradientStop { position: 0.12; color: tab.shade("#f6f7f9", "#f1fbff", "#e8f6fd") }
                GradientStop { position: 0.49; color: tab.shade("#eff1f4", "#ddf1fc", "#d2e9f8") }
                GradientStop { position: 0.51; color: tab.shade("#dfe4e9", "#c6e8fb", "#bbddf1") }
                GradientStop { position: 1; color: tab.shade("#d1d9e0", "#aadaf6", "#bbddf1") }
            }
            Rectangle {
                anchors.fill: parent
                topLeftRadius: 4
                topRightRadius: 4
                color: "transparent"
                border.color: "#bfffffff"
            }
        }

        Row {
            anchors.centerIn: face
            spacing: 7
            CalendarGlyph {
                anchors.verticalCenter: parent.verticalCenter
                day: tab.day
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: tab.title
                color: tab.shade("#344552", "#104570", "#133e63")
                font.pixelSize: 12
                font.weight: Font.DemiBold
                style: Text.Raised
                styleColor: "#cfffffff"
            }
        }
    }
}
