import Quickshell
import Quickshell.Wayland
import QtQuick
import "components"
import "lock"
import "../../services"
import "../../utils/constants.js" as Constants

Variants {
    model: Bedtime.showing ? Quickshell.screens : []

    PanelWindow {
        id: window
        required property var modelData
        property bool confirming: false

        screen: modelData
        visible: Bedtime.showing
        exclusionMode: ExclusionMode.Ignore
        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }
        WlrLayershell.namespace: "aero-bedtime"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

        LogonBackground { anchors.fill: parent }

        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: 0; color: "#99040728" }
                GradientStop { position: 0.55; color: "#66091b44" }
                GradientStop { position: 1; color: "#30133865" }
            }
        }

        Column {
            anchors.centerIn: parent
            spacing: 16
            Item {
                anchors.horizontalCenter: parent.horizontalCenter
                width: 94
                height: width
                SoftGlow {
                    anchors.fill: parent
                    radius: width / 2
                    spread: 40
                    color: "#996bdfff"
                }
                GlassOrb {
                    size: parent.width
                    MoonGlyph {
                        anchors.centerIn: parent
                        width: 68
                        height: width
                    }
                }
            }
            CaptionText {
                anchors.horizontalCenter: parent.horizontalCenter
                text: Qt.formatDateTime(Clock.date, Constants.TIME_FORMAT)
                color: "white"
                font.pixelSize: 72
                font.weight: Font.Light
            }
            CaptionText {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "Time to call it a night."
                color: "#fff4c2"
                font.pixelSize: 30
            }
            CaptionText {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "Save your work and get some rest."
                color: "#dceaff"
                font.pixelSize: 18
            }
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                topPadding: 16
                spacing: 12
                AeroButton {
                    height: 36
                    text: "Close apps and shut down"
                    onClicked: window.confirming = true
                }
                AeroButton {
                    height: 36
                    text: "Snooze until " + Qt.formatDateTime(new Date(Bedtime.nextReminder), Constants.TIME_FORMAT)
                    onClicked: Bedtime.snooze()
                }
            }
        }

        Rectangle {
            anchors.fill: parent
            visible: window.confirming
            color: "#99061121"
            MouseArea { anchors.fill: parent }
            Aeroframe {
                anchors.centerIn: parent
                width: 328
                height: 166
                contentColor: "white"
                Rectangle {
                    anchors.bottom: parent.bottom
                    width: parent.width
                    height: 50
                    color: "#f0f0f0"
                    Rectangle { width: parent.width; height: 1; color: "#dfdfdf" }
                }
                Column {
                    anchors.centerIn: parent
                    spacing: 18
                    Text {
                        text: "Are you sure?"
                        color: "#154881"
                        font.pixelSize: 20
                    }
                    Text { text: "Close your apps and shut down now?" }
                    Row {
                        spacing: 8
                        PushButton {
                            text: "Yes, shut down"
                            onClicked: SessionEnd.start("shutDown")
                        }
                        PushButton {
                            text: "Cancel"
                            isDefault: true
                            onClicked: window.confirming = false
                        }
                    }
                }
            }
        }
    }
}
