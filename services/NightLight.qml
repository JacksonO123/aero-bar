import QtQuick
import Quickshell
import Quickshell.Io

// The Control Center can also start, stop, or adjust Hyprsunset.
Scope {
    id: root

    required property int preferredTemperature
    property int temperature: preferredTemperature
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
        id: startup
        property int remaining: 6
        running: remaining > 0 && !root.active
        repeat: true
        interval: 500
        onTriggered: {
            remaining--;
            root.poll();
        }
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
                const wasActive = root.active;
                root.active = Number.isFinite(kelvin) && kelvin > 0;
                if (!root.active) {
                    root.temperature = root.preferredTemperature;
                    return;
                }

                startup.remaining = 0;
                if (!wasActive && kelvin === 4000 && kelvin !== root.preferredTemperature) {
                    root.temperature = root.preferredTemperature;
                    root.applyTemperature();
                } else {
                    root.temperature = kelvin;
                }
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

    function applyTemperature() {
        control.command = ["hyprctl", "hyprsunset", "temperature", String(temperature)];
        control.running = true;
    }

    // Control Center restores Hyprsunset at login and shares this file with Wi-Fi and Bluetooth.
    FileView {
        id: loginState
        path: Quickshell.env("HOME") + "/.config/jotto-utils/control-center/state"
        blockAllReads: true
        blockWrites: true

        function saveSunset(enabled) {
            reload();
            const current = text();
            if (!loaded)
                return;
            const setting = "sunset=" + enabled;
            const updated = /^sunset=/m.test(current)
                ? current.replace(/^sunset=.*$/gm, setting)
                : current.trimEnd() + "\n" + setting + "\n";
            if (updated !== current)
                setText(updated);
        }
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
        loginState.saveSunset(active);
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
            if (root.active)
                root.applyTemperature();
        }
    }
}
