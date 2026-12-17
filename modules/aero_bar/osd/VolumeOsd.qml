import Quickshell
import Quickshell.Wayland
import QtQuick
import "../components"
import "../../../services"
import "../../../utils/constants.js" as Constants

Scope {
    id: root

    property bool shown: false
    property var lastSink: null

    Component.onCompleted: lastSink = Audio.sink

    function poke() {
        // at startup or after a sink switch, the "changes" are the new sink's values
        if (Audio.sink !== lastSink) {
            lastSink = Audio.sink;
            settle.restart();
            return;
        }
        if (settle.running || !Audio.available || Audio.panesInUse > 0) {
            return;
        }
        root.shown = true;
        hideTimer.restart();
    }

    Connections {
        target: Audio

        function onVolumeChanged() {
            root.poke();
        }

        function onMutedChanged() {
            root.poke();
        }

        // needed when the new sink has the same volume and mute
        function onSinkChanged() {
            root.poke();
        }

        function onPanesInUseChanged() {
            if (Audio.panesInUse > 0) {
                root.shown = false;
            }
        }
    }

    Timer {
        id: settle
        running: true
        interval: 1500
    }

    Timer {
        id: hideTimer
        interval: Constants.OSD_TIMEOUT
        onTriggered: root.shown = false
    }

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: window

            required property var modelData
            screen: modelData

            readonly property bool wanted: root.shown && Screens.focused === modelData.name

            visible: wanted || panel.opacity > 0.01
            anchors.bottom: true
            margins.bottom: 60
            exclusiveZone: 0
            implicitWidth: panel.width
            implicitHeight: panel.height + 10
            color: "transparent"
            mask: Region {}

            WlrLayershell.namespace: "aero-osd"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

            Item {
                id: panel

                width: 280
                height: 54
                y: window.wanted ? 0 : 10
                opacity: window.wanted ? 1 : 0
                scale: window.wanted ? 1 : 0.92
                transformOrigin: Item.Center

                Behavior on opacity {
                    NumberAnimation {
                        duration: window.wanted ? 90 : 220
                    }
                }
                Behavior on y {
                    NumberAnimation {
                        duration: 140
                        easing.type: Easing.OutCubic
                    }
                }
                Behavior on scale {
                    NumberAnimation {
                        duration: window.wanted ? 90 : 220
                        easing.type: Easing.OutCubic
                    }
                }

                Aeroframe {
                    anchors.fill: parent
                    radius: 8
                    frameWidth: 0
                    topFrameWidth: 0
                    showContentFrame: false
                    sheenPeak: 0.5
                }

                GlossySpeaker {
                    x: 10
                    anchors.verticalCenter: parent.verticalCenter
                    width: 24
                    height: 32
                    muted: Audio.muted
                }

                Row {
                    id: segments
                    x: 42
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 2

                    Repeater {
                        model: 20

                        Item {
                            required property int index
                            readonly property bool lit: Audio.volume > index * 0.05 + 0.001

                            width: 7
                            height: 16

                            Rectangle {
                                anchors.fill: parent
                                radius: 2
                                color: Qt.rgba(0, 0, 0, 0.4)
                                border.width: 1
                                border.color: Qt.rgba(1, 1, 1, 0.12)
                            }

                            Rectangle {
                                anchors.fill: parent
                                radius: 2
                                opacity: parent.lit ? 1 : 0
                                border.width: 1
                                border.color: Audio.muted ? Qt.rgba(0.2, 0.22, 0.25, 0.9) : Qt.rgba(0.02, 0.25, 0.5, 0.9)
                                gradient: SplitGradient {
                                    split: 0.48
                                    splitEnd: 0.52
                                    colors: [
                                        Audio.muted ? "#e3e7eb" : "#c8f4ff",
                                        Audio.muted ? "#b2bac2" : "#5cc6f5",
                                        Audio.muted ? "#8a949e" : "#1d8fe0",
                                        Audio.muted ? "#a3abb3" : "#3fb0f0"
                                    ]
                                }

                                Behavior on opacity {
                                    NumberAnimation {
                                        duration: 90
                                    }
                                }
                            }
                        }
                    }
                }

                CaptionText {
                    anchors.right: parent.right
                    anchors.rightMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    text: Audio.muted ? "Muted" : Math.round(Audio.volume * 100)
                    font.pixelSize: Audio.muted ? 11 : 16
                    font.bold: true
                }
            }
        }
    }
}
