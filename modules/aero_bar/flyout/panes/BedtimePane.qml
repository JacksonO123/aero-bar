import QtQuick
import ".."
import "../../components"
import "../../../../services"
import "../../../../utils/bedtime.js" as Schedule

FlyoutPane {
    id: root
    wantsKeyboard: true
    animatesHeight: true
    width: 340
    height: content.height + 14

    readonly property NightLight nightLight: Bedtime.nightLight

    property bool once: false
    property bool wake: false
    property bool pm: false
    readonly property int time: Schedule.parseClock(clockField.text, pm)
    readonly property int sleep: Schedule.parse(sleepField.text)
    readonly property int buffer: Schedule.parse(bufferField.text)
    readonly property bool validDuration: Schedule.validDuration(sleep, buffer)
    readonly property bool valid: time >= 0 && validDuration
    readonly property var current: once ? Bedtime.night : Bedtime.daily
    readonly property var settings: ({ wake, time, sleep, buffer })
    readonly property bool modified: wake !== current.wake || time !== current.time
                                     || sleep !== current.sleep || buffer !== current.buffer
    readonly property var preview: {
        if (!valid)
            return null;
        // Reuse the scheduled night unless the editor needs a different calculation.
        if (!modified && (once || !Bedtime.overridden))
            return Bedtime.night;
        if (once)
            return Schedule.replacement(current.base ?? current.start, settings);
        return Schedule.upcoming(Bedtime.now, settings, null);
    }
    readonly property bool past: once && valid && preview.start <= Bedtime.now
    readonly property bool canSave: valid && !past

    function save() {
        debounce.stop();
        if (!canSave || !modified)
            return;

        if (once)
            Bedtime.setException(preview);
        else
            Bedtime.setDaily(settings);
    }

    onSettingsChanged: {
        if (active)
            debounce.restart();
    }

    Timer {
        id: debounce
        interval: 500
        onTriggered: root.save()
    }

    function flush() {
        if (debounce.running)
            save();
    }

    function setEnabledDaily(checked) {
        debounce.stop();
        Bedtime.setDaily(!once && valid ? settings : Bedtime.daily, checked);
        edit(false);
    }

    function setClock(minutes) {
        pm = minutes >= 720;
        clockField.text = Schedule.formatClock(minutes);
    }

    function restoreDurations() {
        sleepField.text = Schedule.format(current.sleep);
        bufferField.text = Schedule.format(current.buffer);
    }

    function edit(single) {
        flush();
        once = single;
        wake = current.wake;
        setClock(current.time);
        restoreDurations();
        // Populating the fields is not a user edit.
        debounce.stop();
    }

    function changeMode(useWake) {
        if (wake === useWake)
            return;
        // Never leave an invalid duration hidden in direct-time mode.
        if (!useWake && !validDuration)
            restoreDurations();
        if (valid) {
            const date = new Date(useWake ? preview.end : preview.start);
            setClock(date.getHours() * 60 + date.getMinutes());
        }
        wake = useWake;
    }

    function stamp(timestamp) {
        return Qt.formatDateTime(new Date(timestamp), "ddd h:mm AP");
    }

    onActiveChanged: {
        if (active)
            edit(Bedtime.overridden);
        else
            flush();
    }

    OpenCounter {
        target: root.nightLight
        counter: "panesOpen"
        when: root.active
    }

    component Label: Text {
        font.pixelSize: 13
        color: "#233849"
        height: 24
        verticalAlignment: Text.AlignVCenter
    }

    Column {
        id: content
        x: 14
        width: parent.width - 28
        spacing: 9

        Rectangle {
            x: -14
            width: root.width
            height: 60
            gradient: Gradient {
                GradientStop { position: 0; color: "#123462" }
                GradientStop { position: 1; color: "#237fb2" }
            }
            GlassOrb {
                x: 12
                anchors.verticalCenter: parent.verticalCenter
                size: 42
                MoonGlyph { anchors.centerIn: parent; width: 30; height: 30 }
            }
            Column {
                x: 64
                anchors.verticalCenter: parent.verticalCenter
                CaptionText {
                    text: "Bedtime"
                    font.pixelSize: 17
                }
                CaptionText {
                    text: !Bedtime.daily.enabled ? "Reminders are off"
                        : (Bedtime.overridden ? "Tonight only" : "Daily") + " · " + root.stamp(Bedtime.night.start)
                    color: "#dcf6ff"
                }
            }
            CheckBox {
                anchors.right: parent.right
                anchors.rightMargin: 14
                y: 13
                text: "Enable"
                textColor: "white"
                checked: Bedtime.daily.enabled
                onToggled: checked => root.setEnabledDaily(checked)
            }
        }

        BedtimeSection {
            expanded: Bedtime.daily.enabled

            BedtimeSection {
                expanded: Bedtime.inSleepPeriod
                Row {
                    spacing: 10
                    bottomPadding: 9
                    PushButton {
                        text: Bedtime.awake ? "Resume alerts" : "I’m awake"
                        onClicked: Bedtime.toggleAwake()
                    }
                    Label {
                        text: Bedtime.awake ? "Alerts stopped for this night" : "Stop this night’s alerts"
                    }
                }
            }

            Item {
                width: parent.width
                height: page.y + page.height + 7

                Rectangle {
                    id: page
                    y: tabs.height - 1
                    width: parent.width
                    height: fields.height + durations.height + 22
                    border.color: "#79a2bf"
                    color: "white"

                    Column {
                        id: fields
                        x: 12
                        y: 11
                        width: parent.width - 24
                        spacing: 11

                        BedtimeChoice {
                            width: parent.width
                            height: 34
                            first: "Get off at"
                            second: "Wake up at"
                            secondSelected: root.wake
                            onSelected: second => root.changeMode(second)
                        }

                        Row {
                            spacing: 4
                            Label {
                                width: 118
                                anchors.verticalCenter: parent.verticalCenter
                                text: root.wake ? "Wake-up time" : "Get-off time"
                            }
                            TextField {
                                id: clockField
                                anchors.verticalCenter: parent.verticalCenter
                                width: 68
                                placeholder: "h:mm"
                            }
                            BedtimeChoice {
                                width: 94
                                first: "AM"
                                second: "PM"
                                secondSelected: root.pm
                                onSelected: second => root.pm = second
                            }
                        }
                    }

                    BedtimeSection {
                        id: durations
                        x: fields.x
                        y: fields.y + fields.height
                        width: fields.width
                        topPadding: 8
                        spacing: 8
                        expanded: root.wake
                        SectionHeader {
                            width: parent.width
                            text: "Sleep and preparation  (hours:minutes)"
                        }
                        Row {
                            Label { width: 212; text: "Target sleep" }
                            TextField { id: sleepField; width: 76 }
                        }
                        Row {
                            Label { width: 212; text: "Get-ready buffer" }
                            TextField { id: bufferField; width: 76 }
                        }
                    }
                }

                Row {
                    id: tabs
                    width: parent.width
                    BedtimeTab {
                        title: "Daily schedule"
                        selected: !root.once
                        onClicked: root.edit(false)
                    }
                    BedtimeTab {
                        title: "Tonight only"
                        day: new Date(Bedtime.night.start).getDate()
                        selected: root.once
                        onClicked: root.edit(true)
                    }
                }
            }

            Label {
                color: root.canSave ? "#154881" : "#a32b18"
                text: root.time < 0 ? "Enter a time from 1:00 to 12:59."
                    : !root.valid ? "Use HH:mm and a total under 24 hours."
                    : root.past ? "Choose a future time for this night."
                    : "Alerts from " + root.stamp(root.preview.start) + " · every 5 min"
            }

            BedtimeSection {
                expanded: root.canSave
                topPadding: 7
                Label {
                    height: 16
                    font.pixelSize: 12
                    text: root.preview ? "15 min warning · Alerts stop at " + root.stamp(root.preview.end) : ""
                }
            }

            BedtimeSection {
                expanded: Bedtime.overridden
                topPadding: 7
                Label {
                    visible: !root.once
                    text: "Editing the daily schedule clears tonight’s change."
                    font.pixelSize: 12
                }
                PushButton {
                    visible: root.once
                    text: "Clear exception"
                    onClicked: {
                        debounce.stop();
                        Bedtime.setException(null);
                        root.edit(false);
                    }
                }
            }
        }

        SectionHeader { width: parent.width; text: "Night light" }

        Row {
            spacing: 10
            PushButton {
                width: 98
                text: root.nightLight.active ? "Turn off" : "Turn on"
                onClicked: root.nightLight.toggle()
            }
            Label { text: "Warmth · " + root.nightLight.temperature + " K" }
        }

        AeroSlider {
            width: parent.width
            value: root.nightLight.strength
            onMoved: value => root.nightLight.setStrength(value)
        }
    }
}
