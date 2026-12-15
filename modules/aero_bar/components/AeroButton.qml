import QtQuick

Item {
    id: root

    property alias text: label.text
    signal clicked

    implicitWidth: Math.max(116, label.implicitWidth + 48)
    implicitHeight: 30
    opacity: enabled ? 1 : 0.5

    HoverPress {
        id: hp
        hovered: mouse.containsMouse
        pressed: mouse.pressed && mouse.containsMouse
        hoverDuration: 180
    }

    Rectangle {
        anchors.fill: parent
        anchors.topMargin: 1
        anchors.bottomMargin: -1
        radius: face.radius
        color: "#40062240"
    }

    Rectangle {
        id: face
        anchors.fill: parent
        radius: Math.round(height * 0.32)

        // A fixed reflection on the upper half keeps the glass still at rest.
        gradient: Gradient {
            GradientStop { position: 0; color: hp.shade("#9bcce6", "#b0ddf3", "#235c86") }
            GradientStop { position: 0.15; color: hp.shade("#5495be", "#65abd2", "#28658f") }
            GradientStop { position: 0.48; color: hp.shade("#337cae", "#388dbf", "#2e739e") }
            GradientStop { position: 0.51; color: hp.shade("#166196", "#1974a9", "#175a87") }
            GradientStop { position: 1; color: hp.shade("#3c91bd", "#52a9ce", "#337ba7") }
        }

        Bevel {
            anchors.fill: parent
            radius: face.radius
            outerColor: hp.shade("#14476c", "#19587d", "#103c5f")
            innerColor: hp.shade("#85e3f6ff", "#b0e3f6ff", "#454a91ba")
            outlineOnTop: true
        }
    }

    Text {
        id: label
        anchors.centerIn: parent
        anchors.verticalCenterOffset: hp.pressed ? 1 : 0
        color: "white"
        style: Text.Raised
        styleColor: "#80052948"
        font.pixelSize: 12
        font.weight: Font.DemiBold
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }
}
