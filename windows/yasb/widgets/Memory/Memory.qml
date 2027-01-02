pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import Yasb
import Yasb.Bar
import Yasb.Themes

// Memory 胶囊组件（极简版：无弹窗；外显剩余可用内存，仅图标按占用率变色）
Item {
    id: memory

    component Settings: QtObject {
        required property Theme theme

        property int updateInterval: 5000
        // 阈值按 virtual.percent 判定：≤60 米白 / 60-75 黄 / 75-90 橙 / >90 红
        property real lowThreshold: 60
        property real mediumThreshold: 75
        property real highThreshold: 90
        property color lowColor: "#d3c6aa"
        property color mediumColor: "#dbbc7f"
        property color highColor: "#e69875"
        property color criticalColor: "#e67e80"
        property color pillColor: Qt.alpha("#d3c6aa", 0.06)
        property color hoverColor: Qt.alpha("#d3c6aa", 0.10)
        property string icon: "\uEFC5"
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
        theme: memory.theme
    }

    property bool clusterExpanded: false
    readonly property bool isCritical: monitor.data.virtual.percent > settings.highThreshold
    property bool showPercent: false
    readonly property real fillRatio: Math.max(0, Math.min(1, monitor.data.virtual.percent / 100))
    readonly property color fillColor: Qt.alpha("#a7c080", 0.22)
    readonly property color statusColor: {
        const pct = monitor.data.virtual.percent
        if (pct > settings.highThreshold) return settings.criticalColor
        if (pct > settings.mediumThreshold) return settings.highColor
        if (pct > settings.lowThreshold) return settings.mediumColor
        return settings.lowColor
    }

    function sizeGB(bytes: real): string {
        return `${Math.round(bytes / (1024 * 1024 * 1024))}G`
    }

    implicitWidth: clusterExpanded ? Math.max(26, row.implicitWidth + 14) : 26
    implicitHeight: 25
    Behavior on implicitWidth { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }

    MemoryMonitor {
        id: monitor
        updateInterval: memory.settings.updateInterval
    }

    Rectangle {
        id: pill
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        height: 25
        radius: 4
        clip: true
        color: area.containsMouse ? memory.settings.hoverColor : (memory.clusterExpanded ? memory.settings.pillColor : "transparent")
        Behavior on color { ColorAnimation { duration: 100 } }

        // 方案 D：胶囊内按内存占用率淡色填充（圆角与外层胶囊对齐）
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 1
            width: memory.clusterExpanded ? parent.width - 12 : 16
            height: 2
            radius: 1
            color: Qt.alpha("#d3c6aa", 0.55)
            opacity: memory.clusterExpanded ? 0.55 : 1.0
            Behavior on opacity { NumberAnimation { duration: 140 } }

            Rectangle {
                anchors.left: parent.left
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                width: Math.round(parent.width * memory.fillRatio)
                radius: 1
                color: memory.isCritical ? memory.settings.criticalColor : "#a7c080"
                Behavior on width { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
            }
            
        }

        Row {
            id: row
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: -2
            spacing: memory.clusterExpanded ? 5 : 0

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: 16
                height: 16
                radius: 3
                color: "transparent"
                border.width: 1
                border.color: memory.clusterExpanded ? memory.statusColor : (memory.isCritical ? memory.settings.criticalColor : "#d3c6aa")

                Text {
                    anchors.centerIn: parent
                    text: "M"
                    color: memory.clusterExpanded ? memory.statusColor : (memory.isCritical ? memory.settings.criticalColor : "#d3c6aa")
                    font.family: memory.settings.font.family
                    font.pixelSize: 12
                    font.weight: Font.DemiBold
                }
            }

            Label {
                anchors.verticalCenter: parent.verticalCenter
                visible: memory.clusterExpanded
                text: memory.showPercent
                    ? `${Math.round(monitor.data.virtual.percent)}%`
                    : memory.sizeGB(monitor.data.virtual.free)
                textFormat: Text.PlainText
                color: memory.settings.textColor
                font: memory.settings.font
            }
        }

        MouseArea {
            id: area
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton
            cursorShape: Qt.PointingHandCursor
            onClicked: memory.showPercent = !memory.showPercent
        }
    }

    ToolTip {
        popupType: Popup.Window
        visible: false
        delay: 400
        text: `可用内存：${(monitor.data.virtual.free / (1024 * 1024 * 1024)).toFixed(1)} GB / ${(monitor.data.virtual.total / (1024 * 1024 * 1024)).toFixed(1)} GB（${Math.round(monitor.data.virtual.percent)}%）\n左键切换显示百分比`
        x: (memory.width - implicitWidth) / 2
        y: memory.height + 6
    }
}
