pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import Yasb
import Yasb.Bar
import Yasb.Themes

// GPU 胶囊组件（极简版：无弹窗；仅图标按利用率变色，左键切换利用率 / 温度）
// 温度优先读 YASB 内置 GpuMonitor，若为 0（如 Intel Arc B390）则自动读 PawnIO helper 的 temps.json。
Item {
    id: gpu

    component Settings: QtObject {
        required property Theme theme

        property int updateInterval: 2000
        property int gpuIndex: 0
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
        property string icon: "\uEABE"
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
        theme: gpu.theme
    }

    property bool clusterExpanded: false
    readonly property bool isCritical: (showTemp && activeTemp >= 85) || (!showTemp && monitor.data.utilization > settings.highThreshold)
    property bool showTemp: false
    property real helperTemp: -1
    readonly property real nativeTemp: Math.round(monitor.data.temp || 0)
    readonly property real activeTemp: nativeTemp > 0 ? nativeTemp : helperTemp
    readonly property real fillRatio: {
        if (showTemp && activeTemp > 0)
            return Math.max(0, Math.min(1, (activeTemp - 30) / 70))
        return Math.max(0, Math.min(1, monitor.data.utilization / 100))
    }
    readonly property color fillColor: Qt.alpha("#a7c080", 0.22)
    readonly property string text: {
        if (showTemp)
            return activeTemp > 0 ? `${Math.round(activeTemp)}°C` : "N/A"
        return `${Math.round(monitor.data.utilization)}%`
    }
    readonly property color statusColor: {
        if (showTemp && activeTemp > 0) {
            if (activeTemp >= 85) return settings.criticalColor
            if (activeTemp >= 75) return settings.highColor
            if (activeTemp >= 60) return settings.mediumColor
            return settings.lowColor
        }
        const pct = monitor.data.utilization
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
            helperTemp = (fresh && obj.ok && Number(obj.gpu_temp) > 0) ? Number(obj.gpu_temp) : -1
        } catch (e) {
            helperTemp = -1
        }
    }

    readonly property bool shown: monitor.available
    implicitWidth: shown ? (clusterExpanded ? Math.max(26, row.implicitWidth + 14) : 26) : 0
    implicitHeight: shown ? 25 : 0
    visible: shown
    Behavior on implicitWidth { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }

    GpuMonitor {
        id: monitor
        gpuIndex: gpu.settings.gpuIndex
        updateInterval: gpu.settings.updateInterval
    }

    Timer {
        interval: 2000
        repeat: true
        running: gpu.showTemp && gpu.nativeTemp <= 0
        triggeredOnStart: true
        onTriggered: gpu.readHelperTemp()
    }

    Rectangle {
        id: pill
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        height: 25
        radius: 4
        clip: true
        color: area.containsMouse ? gpu.settings.hoverColor : (gpu.clusterExpanded ? gpu.settings.pillColor : "transparent")
        Behavior on color { ColorAnimation { duration: 100 } }

        // 方案 D：胶囊内按利用率/温度淡色填充（圆角与外层胶囊对齐）
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 1
            width: gpu.clusterExpanded ? parent.width - 12 : 16
            height: 2
            radius: 1
            color: Qt.alpha("#d3c6aa", 0.55)
            opacity: gpu.clusterExpanded ? 0.55 : 1.0
            Behavior on opacity { NumberAnimation { duration: 140 } }

            Rectangle {
                anchors.left: parent.left
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                width: Math.round(parent.width * gpu.fillRatio)
                radius: 1
                color: gpu.isCritical ? gpu.settings.criticalColor : "#a7c080"
                Behavior on width { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
            }
            
        }

        Row {
            id: row
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: -2
            spacing: gpu.clusterExpanded ? 5 : 0

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: 16
                height: 16
                radius: 3
                color: "transparent"
                border.width: 1
                border.color: gpu.clusterExpanded ? gpu.statusColor : (gpu.isCritical ? gpu.settings.criticalColor : "#d3c6aa")

                Text {
                    anchors.centerIn: parent
                    text: "G"
                    color: gpu.clusterExpanded ? gpu.statusColor : (gpu.isCritical ? gpu.settings.criticalColor : "#d3c6aa")
                    font.family: gpu.settings.font.family
                    font.pixelSize: 12
                    font.weight: Font.DemiBold
                }
            }

            Label {
                anchors.verticalCenter: parent.verticalCenter
                visible: gpu.clusterExpanded
                text: gpu.text
                textFormat: Text.PlainText
                color: gpu.settings.textColor
                font: gpu.settings.font
            }
        }

        MouseArea {
            id: area
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                gpu.showTemp = !gpu.showTemp
                if (gpu.showTemp) gpu.readHelperTemp()
            }
        }
    }
}
