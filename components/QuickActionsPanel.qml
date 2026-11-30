import QtQuick

// Right-click quick actions panel: Sleep / Restart / Power Off, Keep Awake, DND, and CPU stats.
Column {
    id: root

    required property var tools
    property color accent: "#f2f2f7"
    signal closeRequested()

    property string confirmAction: ""

    readonly property bool lightAccent: (0.299 * accent.r + 0.587 * accent.g + 0.114 * accent.b) > 0.55

    spacing: 10

    function reset() {
        confirmAction = ""
        confirmTimer.stop()
    }

    function triggerPower(action) {
        if (action === "sleep") {
            reset()
            root.closeRequested()
            tools.sleepSystem()
            return
        }
        if (confirmAction === action) {
            reset()
            root.closeRequested()
            if (action === "restart") tools.restartSystem()
            else if (action === "poweroff") tools.poweroffSystem()
        } else {
            confirmAction = action
            confirmTimer.restart()
        }
    }

    Timer {
        id: confirmTimer
        interval: 3000
        onTriggered: root.confirmAction = ""
    }

    // Header: clickable area to close the island (matches main panel header behavior)
    Item {
        width: parent.width
        height: 26

        Text {
            anchors.left: parent.left
            anchors.leftMargin: 4
            anchors.verticalCenter: parent.verticalCenter
            text: "Quick Actions"
            color: Qt.rgba(1, 1, 1, 0.55)
            font.pixelSize: 12
            font.weight: Font.DemiBold
        }

        Rectangle {
            anchors.centerIn: parent
            width: 36
            height: 4
            radius: 2
            color: Qt.rgba(1, 1, 1, closeMa.containsMouse ? 0.35 : 0.18)
            Behavior on color { ColorAnimation { duration: 150 } }
        }

        MouseArea {
            id: closeMa
            anchors.fill: parent
            anchors.topMargin: -18
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.closeRequested()
        }
    }

    // Row 1: Sleep, Restart, Power Off
    Row {
        width: parent.width
        spacing: 10

        Repeater {
            model: [
                { id: "sleep", label: "Sleep", icon: "moon", danger: false },
                { id: "restart", label: "Restart", icon: "refresh", danger: true },
                { id: "poweroff", label: "Power Off", icon: "power", danger: true }
            ]

            Rectangle {
                id: pBtn
                required property var modelData
                readonly property bool armed: root.confirmAction === modelData.id

                width: (parent.width - 20) / 3
                height: 68
                radius: 20
                color: armed
                    ? Qt.rgba(0.94, 0.27, 0.27, 0.28)
                    : Qt.rgba(1, 1, 1, pMa.containsMouse ? 0.14 : 0.08)
                border.width: armed ? 1 : 0
                border.color: Qt.rgba(0.94, 0.27, 0.27, 0.55)
                scale: pMa.pressed ? 0.96 : (pMa.containsMouse ? 1.02 : 1)

                Behavior on color { ColorAnimation { duration: 150 } }
                Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutBack } }

                Column {
                    anchors.centerIn: parent
                    spacing: 6

                    Icon {
                        anchors.horizontalCenter: parent.horizontalCenter
                        name: pBtn.modelData.icon
                        size: 20
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: pBtn.armed ? "Confirm?" : pBtn.modelData.label
                        color: pBtn.armed ? "#fca5a5" : "#ffffff"
                        font.pixelSize: 12
                        font.weight: Font.DemiBold
                    }
                }

                MouseArea {
                    id: pMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.triggerPower(pBtn.modelData.id)
                }
            }
        }
    }

    // Row 2: Keep Awake & Do Not Disturb
    Row {
        width: parent.width
        spacing: 10

        Tile {
            width: (parent.width - 10) / 2
            height: 62
            icon: "coffee"
            title: "Keep Awake"
            subtitle: root.tools.keepAwake ? "Active" : "Off"
            active: root.tools.keepAwake
            accent: root.accent
            onClicked: root.tools.toggleKeepAwake()
        }

        Tile {
            width: (parent.width - 10) / 2
            height: 62
            icon: "bell-off"
            title: "DND"
            subtitle: root.tools.dnd ? "Muted" : "Off"
            active: root.tools.dnd
            accent: root.accent
            onClicked: root.tools.toggleDnd()
        }
    }

    // Row 3 (Bottom): CPU performance & temperature
    Rectangle {
        width: parent.width
        height: 46
        radius: 18
        color: Qt.rgba(1, 1, 1, 0.07)

        Row {
            anchors.left: parent.left
            anchors.leftMargin: 14
            anchors.right: tempText.left
            anchors.rightMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            spacing: 10

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "CPU"
                color: Qt.rgba(1, 1, 1, 0.55)
                font.pixelSize: 12
                font.weight: Font.Medium
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: root.tools.cpuUsage + "%"
                color: "#ffffff"
                font.pixelSize: 13
                font.weight: Font.DemiBold
                width: 36
            }

            // Mini CPU usage bar
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: Math.max(40, parent.width - 110)
                height: 6
                radius: 3
                color: Qt.rgba(1, 1, 1, 0.10)

                Rectangle {
                    height: parent.height
                    width: parent.width * (root.tools.cpuUsage / 100)
                    radius: 3
                    color: root.tools.cpuUsage >= 85 ? "#f87171" : root.accent
                    Behavior on width { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
                }
            }
        }

        Text {
            id: tempText
            anchors.right: parent.right
            anchors.rightMargin: 14
            anchors.verticalCenter: parent.verticalCenter
            text: root.tools.cpuTemp >= 0 ? (root.tools.cpuTemp + "°C") : "--"
            color: {
                if (root.tools.cpuTemp >= 85) return "#f87171"
                if (root.tools.cpuTemp >= 70) return "#fbbf24"
                return "#ffffff"
            }
            font.pixelSize: 13
            font.weight: Font.DemiBold
        }
    }
}
