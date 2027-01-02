pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import Yasb
import Yasb.Bar
import Yasb.Themes

// CPU 胶囊组件（极简版：无弹窗；仅图标按负载变色，左键切换占用率 / 温度）
// 温度优先读 PawnIO helper 生成的 temps.json（真实 Package 温度）；若 helper 未运行则自动回退 ACPI 热区。
Item {
    id: cpu

    component Settings: QtObject {
        required property Theme theme

        // 统一从 temp_helper 读真实温度；无论是否展开，每 2 秒静默刷新一次温度数据以便悬停立即可见
        // （Cpu.qml 同样支持左键在占用率 ↔ 温度之间切换）
        property int updateInterval: 2000
        property string tempFile: "%USERPROFILE%/.config/yasb/temp-helper/temps.json"
        // 阈值：≤30 米白 / 30-60 黄 / 60-85 橙 / >85 红
        property real lowThreshold: 30
        property real mediumThreshold: 60
        property real highThreshold: 85
        property color lowColor: "#d3c6aa"
        property color mediumColor: "#dbbc7f"
        property color highColor: "#e69875"
        property color criticalColor: "#e67e80"
        property color pillColor: Qt.alpha("#d3c6aa", 0.06)
        property color hoverColor: Qt.alpha("#d3c6aa", 0.10)
        property string icon: "\uF4BC"
        property int iconSize: theme.bar.iconFont.pixelSize
        property color textColor: theme.colors.text
        property font font
        font.family: theme.bar.font.family
        font.pixelSize: 14
        font.weight: Font.DemiBold
        property font iconFont
        iconFont.family: theme.bar.iconFont.family
        iconFont.weight: theme.bar.iconFont.weight
        iconFont.variableAxes: theme.bar.iconFont.variableAxes
    }

    required property BarBase bar
    readonly property Theme theme: bar.theme
    readonly property Settings settings: Settings {
        theme: cpu.theme
    }

    property bool clusterExpanded: false
    readonly property bool isCritical: (showTemp && activeTemp >= 90) || (!showTemp && monitor.data.percent.total > settings.highThreshold)
    property bool showTemp: false
    property real helperTemp: -1
    property real acpiTemp: -1
    readonly property real activeTemp: helperTemp > 0 ? helperTemp : acpiTemp
    readonly property real fillRatio: {
        if (showTemp && activeTemp > 0)
            return Math.max(0, Math.min(1, (activeTemp - 30) / 70))
        return Math.max(0, Math.min(1, monitor.data.percent.total / 100))
    }
    readonly property color fillColor: Qt.alpha("#a7c080", 0.22)
    readonly property string text: {
        if (showTemp)
            return activeTemp > 0 ? `${Math.round(activeTemp)}°C` : "N/A"
        return `${Math.round(monitor.data.percent.total)}%`
    }
    readonly property color statusColor: {
        if (showTemp && activeTemp > 0) {
            if (activeTemp >= 90) return settings.criticalColor
            if (activeTemp >= 80) return settings.highColor
            if (activeTemp >= 65) return settings.mediumColor
            return settings.lowColor
        }
        const pct = monitor.data.percent.total
        if (pct > settings.highThreshold) return settings.criticalColor
        if (pct > settings.mediumThreshold) return settings.highColor
        if (pct > settings.lowThreshold) return settings.mediumColor
        return settings.lowColor
    }

    function readHelperTemp() {
        const raw = FileStore.read(settings.tempFile)
        if (!raw) { helperTemp = -1; return }
        try {
            const obj = JSON.parse(raw)
            const fresh = obj && obj.ts && (Date.now() / 1000 - Number(obj.ts) < 15)
            helperTemp = (fresh && obj.ok && Number(obj.cpu_temp) > 0) ? Number(obj.cpu_temp) : -1
        } catch (e) {
            helperTemp = -1
        }
    }

    implicitWidth: clusterExpanded ? Math.max(26, row.implicitWidth + 14) : 26
    implicitHeight: 25
    Behavior on implicitWidth { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }

    CpuMonitor {
        id: monitor
        updateInterval: cpu.settings.updateInterval
    }

    Timer {
        interval: 2000
        repeat: true
        running: cpu.showTemp
        triggeredOnStart: true
        onTriggered: cpu.readHelperTemp()
    }

    // 兜底：helper 未运行时读免提权 ACPI 热区温度
    Process {
        id: acpiProc
        command: ["powershell", "-NoProfile", "-Command",
            "$t = (Get-CimInstance -Namespace root/cimv2 -ClassName Win32_PerfFormattedData_Counters_ThermalZoneInformation -ErrorAction SilentlyContinue | Select-Object -First 1 -ExpandProperty HighPrecisionTemperature); if ($t) { [math]::Round($t/10 - 273.15, 1) } else { -1 }"]
        shell: false
        format: "text"
        interval: 4000
        active: cpu.showTemp && cpu.helperTemp <= 0
        onFinished: {
            const v = parseFloat(String(output).trim())
            if (!isNaN(v)) cpu.acpiTemp = v
        }
    }

    Rectangle {
        id: pill
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        height: 25
        radius: 4
        clip: true
        color: area.containsMouse ? cpu.settings.hoverColor : (cpu.clusterExpanded ? cpu.settings.pillColor : "transparent")
        Behavior on color { ColorAnimation { duration: 100 } }

        // 方案 D：胶囊内按占用率/温度淡色填充（圆角与外层胶囊对齐）
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 1
            width: cpu.clusterExpanded ? parent.width - 12 : 16
            height: 2
            radius: 1
            color: Qt.alpha("#d3c6aa", 0.55)
            opacity: cpu.clusterExpanded ? 0.55 : 1.0
            Behavior on opacity { NumberAnimation { duration: 140 } }

            Rectangle {
                anchors.left: parent.left
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                width: Math.round(parent.width * cpu.fillRatio)
                radius: 1
                color: cpu.isCritical ? cpu.settings.criticalColor : "#a7c080"
                Behavior on width { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
            }
            
        }

        Row {
            id: row
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: -2
            spacing: cpu.clusterExpanded ? 5 : 0

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: 16
                height: 16
                radius: 3
                color: "transparent"
                border.width: 1
                border.color: cpu.clusterExpanded ? cpu.statusColor : (cpu.isCritical ? cpu.settings.criticalColor : "#d3c6aa")

                Text {
                    anchors.centerIn: parent
                    text: "C"
                    color: cpu.clusterExpanded ? cpu.statusColor : (cpu.isCritical ? cpu.settings.criticalColor : "#d3c6aa")
                    font.family: cpu.settings.font.family
                    font.pixelSize: 12
                    font.weight: Font.DemiBold
                }
            }

            Label {
                anchors.verticalCenter: parent.verticalCenter
                visible: cpu.clusterExpanded
                text: cpu.text
                textFormat: Text.PlainText
                color: cpu.settings.textColor
                font: cpu.settings.font
            }
        }

        MouseArea {
            id: area
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                cpu.showTemp = !cpu.showTemp
                if (cpu.showTemp) cpu.readHelperTemp()
            }
        }
    }
}
