import Quickshell
import Quickshell.Io
import QtQuick

// Power actions, Keep Awake (systemd-inhibit), Do Not Disturb, and live CPU usage / temperature.
Scope {
    id: root

    property bool active: false
    property bool keepAwake: false
    property bool dnd: false
    property int cpuUsage: 0
    property int cpuTemp: -1
    property string cpuGov: ""

    property real _prevIdle: 0
    property real _prevTotal: 0
    property bool _primedCpu: false

    function refresh() {
        if (!statsProc.running) statsProc.running = true
        if (!dndReadProc.running) dndReadProc.running = true
    }

    function toggleKeepAwake() {
        keepAwake = !keepAwake
        inhibitProc.running = keepAwake
    }

    function toggleDnd() {
        const next = !dnd
        dnd = next
        Quickshell.execDetached([
            "busctl", "--user", "set-property",
            "org.freedesktop.Notifications",
            "/org/freedesktop/Notifications",
            "org.freedesktop.Notifications",
            "Inhibited", "b", next ? "true" : "false"
        ])
    }

    function sleepSystem() {
        Quickshell.execDetached(["systemctl", "suspend"])
    }

    function restartSystem() {
        Quickshell.execDetached(["sh", "-c",
            "qdbus-qt6 org.kde.Shutdown /Shutdown logoutAndReboot 2>/dev/null || systemctl reboot"])
    }

    function poweroffSystem() {
        Quickshell.execDetached(["sh", "-c",
            "qdbus-qt6 org.kde.Shutdown /Shutdown logoutAndShutdown 2>/dev/null || systemctl poweroff"])
    }

    onActiveChanged: {
        if (active) {
            _primedCpu = false
            refresh()
            pollTimer.restart()
        } else {
            pollTimer.stop()
        }
    }

    Timer {
        id: pollTimer
        interval: 1500
        repeat: true
        onTriggered: {
            if (root.active) root.refresh()
        }
    }

    // Holds idle+sleep inhibitor while Keep Awake is active.
    Process {
        id: inhibitProc
        command: ["systemd-inhibit", "--what=idle:sleep", "--who=KDE Island", "--why=Keep Awake", "sleep", "infinity"]
        onExited: root.keepAwake = false
    }

    // Reads current KDE Do Not Disturb (Inhibited) state.
    Process {
        id: dndReadProc
        command: ["busctl", "--user", "get-property",
            "org.freedesktop.Notifications",
            "/org/freedesktop/Notifications",
            "org.freedesktop.Notifications",
            "Inhibited"]
        stdout: StdioCollector {
            onStreamFinished: {
                const t = text.trim()
                if (t.indexOf("true") >= 0) root.dnd = true
                else if (t.indexOf("false") >= 0) root.dnd = false
            }
        }
    }

    // Samples /proc/stat for CPU %, hwmon/thermal_zone for CPU temp, and scaling_governor.
    Process {
        id: statsProc
        command: ["sh", "-c",
            "head -n1 /proc/stat;" +
            "temp='';" +
            "for f in /sys/class/hwmon/hwmon*/temp1_input; do" +
            "  [ -r \"$f\" ] || continue;" +
            "  n=$(cat \"$(dirname \"$f\")/name\" 2>/dev/null);" +
            "  case \"$n\" in k10temp|coretemp|zenpower|cpu_thermal|acpitz) temp=$(cat \"$f\"); break;; esac;" +
            "done;" +
            "if [ -z \"$temp\" ] && [ -r /sys/class/thermal/thermal_zone0/temp ]; then" +
            "  temp=$(cat /sys/class/thermal/thermal_zone0/temp);" +
            "fi;" +
            "echo \"TEMP:$temp\";" +
            "gov=$(cat /sys/devices/system/cpu/cpu0/cpufreq/scaling_governor 2>/dev/null);" +
            "echo \"GOV:$gov\""]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.split("\n")
                for (let i = 0; i < lines.length; i++) {
                    const line = lines[i].trim()
                    if (line.startsWith("cpu ")) {
                        const cols = line.split(/\s+/).slice(1).map(Number)
                        if (cols.length >= 4) {
                            const idle = cols[3] + (cols[4] || 0)
                            let total = 0
                            for (let j = 0; j < cols.length; j++) total += cols[j]
                            if (root._primedCpu && total > root._prevTotal) {
                                const dt = total - root._prevTotal
                                const di = idle - root._prevIdle
                                root.cpuUsage = Math.max(0, Math.min(100, Math.round((1 - di / dt) * 100)))
                            }
                            root._prevIdle = idle
                            root._prevTotal = total
                            root._primedCpu = true
                        }
                    } else if (line.startsWith("TEMP:")) {
                        const raw = parseInt(line.slice(5))
                        if (!isNaN(raw) && raw > 0) {
                            root.cpuTemp = raw > 1000 ? Math.round(raw / 1000) : Math.round(raw)
                        } else {
                            root.cpuTemp = -1
                        }
                    } else if (line.startsWith("GOV:")) {
                        root.cpuGov = line.slice(4).trim()
                    }
                }
            }
        }
    }
}
