import QtQuick
import Quickshell
import Quickshell.Io

// The Control Center can also start, stop, or adjust Hyprsunset.
Scope {
    id: root

    required property int temperature
    signal saveTemperature(int kelvin)

    property int panesOpen: 0
    property bool active: false
    readonly property int neutral: 6500
    readonly property int warmest: 2000
    readonly property real strength: Math.max(0, Math.min(1, (neutral - temperature) / (neutral - warmest)))
    readonly property bool busy: control.running || refresh.running || adjust.running

    function poll() {
        if (!busy && !query.running)
            query.running = true;
    }

    Timer {
        running: root.panesOpen > 0
        triggeredOnStart: true
        repeat: true
        interval: 2000
        onTriggered: root.poll()
    }

    Process {
        id: query
        command: ["hyprctl", "hyprsunset", "temperature"]
        stdout: StdioCollector {
            onStreamFinished: {
                // A slider edit or toggle can supersede an in-flight read.
                if (root.busy)
                    return;
                const kelvin = Number(text.trim());
                root.active = Number.isFinite(kelvin) && kelvin > 0;
                if (root.active)
                    root.temperature = kelvin;
            }
        }
    }

    // Give the daemon time to create or remove its socket before checking it.
    Timer {
        id: refresh
        interval: 300
        onTriggered: Qt.callLater(root.poll)
    }

    Process {
        id: control
        onExited: refresh.restart()
    }

    function toggle() {
        if (control.running || (!active && refresh.running))
            return;
        if (active) {
            control.command = ["pkill", "-INT", "-u", Quickshell.env("USER"), "-x", "hyprsunset"];
            control.running = true;
        } else {
            Quickshell.execDetached(["hyprsunset", "--temperature", String(temperature)]);
            refresh.restart();
        }
        // Edits made before the next poll must follow the requested state.
        active = !active;
    }

    function setStrength(value) {
        temperature = neutral - Math.round(value * (neutral - warmest) / 100) * 100;
        adjust.restart();
    }

    Timer {
        id: adjust
        interval: 80
        onTriggered: {
            if (control.running) {
                restart();
                return;
            }
            root.saveTemperature(root.temperature);
            if (root.active) {
                control.command = ["hyprctl", "hyprsunset", "temperature", String(root.temperature)];
                control.running = true;
            }
        }
    }
}
