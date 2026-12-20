pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import "../utils/bedtime.js" as Schedule
import "../utils/constants.js" as Constants

Singleton {
    id: root

    readonly property var daily: Schedule.readDaily(saved.daily)
    readonly property var exception: Schedule.readException(saved.exception, daily)
    readonly property double now: Clock.date.getTime()
    readonly property var night: Schedule.upcoming(now, daily, exception)
    readonly property bool overridden: night.base !== undefined
    readonly property double slot: Schedule.slot(now, night.start)
    readonly property double nextReminder: slot + Schedule.interval
    readonly property bool inSleepPeriod: daily.enabled && now >= night.start
    readonly property bool awake: saved.awakeStart === night.start
    readonly property bool showing: inSleepPeriod && !awake && slot !== saved.dismissed
                                    && !SessionEnd.active && !LockState.locked

    FileView {
        path: Quickshell.statePath("bedtime.json")
        blockLoading: true
        blockWrites: true
        onLoadFailed: error => {
            if (error === FileViewError.FileNotFound)
                writeAdapter();
        }
        onAdapterUpdated: writeAdapter()

        adapter: JsonAdapter {
            id: saved
            property var daily: Schedule.defaults()
            property var exception: null
            property double warned: 0
            property double dismissed: 0
            property double awakeStart: 0
            property int temperature: 4000
        }
    }

    function setDaily(settings, enabled = daily.enabled) {
        saved.exception = null;
        saved.daily = Object.assign({}, settings, { enabled });
    }

    function setException(value) {
        saved.exception = value;
    }

    function toggleAwake() {
        if (inSleepPeriod)
            saved.awakeStart = awake ? 0 : night.start;
    }

    function snooze() {
        saved.dismissed = slot;
    }

    function checkWarning() {
        if (daily.enabled && Schedule.shouldWarn(now, night.start, saved.warned)) {
            saved.warned = night.start;
            const time = Qt.formatDateTime(new Date(night.start), Constants.TIME_FORMAT);
            Quickshell.execDetached(["notify-send", "-a", "Bedtime", "Time to wind down",
                "Please save your work and prepare to shut down at " + time + "."]);
        }
    }

    onNightChanged: Qt.callLater(checkWarning)
    Component.onCompleted: Qt.callLater(checkWarning)

    readonly property NightLight nightLight: NightLight {
        preferredTemperature: saved.temperature
        onSaveTemperature: kelvin => saved.temperature = kelvin
    }
}
