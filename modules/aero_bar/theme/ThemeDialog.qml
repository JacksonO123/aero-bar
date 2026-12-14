import Quickshell
import QtQuick
import "../components"
import "../../../services"

Variants {
    model: Quickshell.screens

    component SliderRow: Row {
        id: sliderRow

        property alias label: labelText.text
        property real value

        signal moved(real value)

        spacing: 12

        Text {
            id: labelText
            width: 92
            anchors.verticalCenter: parent.verticalCenter
            color: "#1a1a1a"
            font.pixelSize: 12
        }

        AeroSlider {
            width: 300
            knobSize: 26
            trackHeight: 6
            value: sliderRow.value
            onMoved: value => sliderRow.moved(value)
        }
    }

    DialogWindow {
        id: window
        service: Theme
        title: "Window Color and Appearance"
        dialogWidth: 540

        Item {
            id: body
            width: parent.width
            height: footer.y + footer.height

            Text {
                id: heading
                x: 20
                y: 16
                text: "Change the color of your window borders, Start menu, and taskbar"
                color: "#1e3c78"
                font.pixelSize: 15
            }

            Grid {
                id: swatches
                x: 16
                y: heading.y + heading.height + 14
                columns: 9
                spacing: 2

                Repeater {
                    model: Theme.swatches

                    ColorSwatch {
                        required property var modelData
                        color: modelData.color
                        selected: Theme.colorName === modelData.name
                        onClicked: Theme.pick(modelData.name)
                    }
                }
            }

            Text {
                id: current
                x: 20
                y: swatches.y + swatches.height + 10
                text: "Current color: " + Theme.colorName
                color: "#333"
                font.pixelSize: 12
            }

            CheckBox {
                id: transparency
                x: 20
                y: current.y + current.height + 14
                text: "Enable transparency"
                checked: Theme.transparency
                onToggled: checked => Theme.previewTransparency = checked
            }

            SliderRow {
                id: intensityRow
                x: 20
                y: transparency.y + transparency.height + 12
                label: "Color intensity:"
                value: Theme.intensity
                onMoved: value => Theme.previewIntensity = Math.max(0.1, value)
            }

            DisclosureToggle {
                id: mixerToggle
                x: 20
                y: intensityRow.y + intensityRow.height + 8
                openText: "Hide color mixer"
                closedText: "Show color mixer"
            }

            Column {
                id: mixer
                x: 20
                y: mixerToggle.y + mixerToggle.height + 6
                spacing: 2
                visible: mixerToggle.open
                height: visible ? implicitHeight : 0

                Repeater {
                    model: [
                        {
                            label: "Hue:",
                            key: "hsvHue"
                        },
                        {
                            label: "Saturation:",
                            key: "hsvSaturation"
                        },
                        {
                            label: "Brightness:",
                            key: "hsvValue"
                        }
                    ]

                    SliderRow {
                        required property var modelData
                        label: modelData.label
                        value: Theme.mix[modelData.key]
                        onMoved: value => Theme.setMix(modelData.key, value)
                    }
                }
            }

            CheckBox {
                id: animations
                x: 20
                y: mixer.y + mixer.height + 10
                text: "Enable Spotlight animations"
                checked: Theme.spotlightAnimations
                onToggled: checked => Theme.previewSpotlightAnimations = checked
            }

            DialogFooter {
                id: footer
                y: animations.y + animations.height + 16
                width: parent.width

                leading: Row {
                    spacing: 18

                    LinkText {
                        text: "Desktop Background"
                        onClicked: window.switchTo(Wallpaper)
                    }

                    LinkText {
                        text: "Account Picture"
                        onClicked: window.switchTo(AccountPicture)
                    }
                }

                PushButton {
                    text: "Save changes"
                    isDefault: true
                    onClicked: Theme.save()
                }
                PushButton {
                    text: "Cancel"
                    onClicked: Theme.cancel()
                }
            }
        }
    }
}
