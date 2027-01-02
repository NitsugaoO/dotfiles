pragma ComponentBehavior: Bound

import QtQuick
import Yasb
import Yasb.Bar
import Yasb.Themes

// 右侧复合容器（当前布局顺序）：
//   [Pin] [Obs] [Sta1nUsage] [Volume] [Cpu] [Gpu] [Memory] [Bluetooth] [Network] [Battery]
// - 平时（未悬停且未固定）：极简紧凑底条风格，隐藏 Pin 灰点（仅在悬停或已固定时显形）。
// - 悬停右上角区域：临时平滑展开全部数值，并浮现固定小圆点。
// - 点击小圆点：固定/取消固定详细模式（绿实心点）。
Item {
    id: cluster

    required property BarBase bar
    readonly property Theme theme: bar.theme

    property bool pinnedExpanded: false
    property bool expanded: pinnedExpanded || clusterHover.hovered || keepExpandedTimer.running

    function syncExpanded() {
        const loaders = [obsLoader, sta1nLoader, volLoader, cpuLoader, gpuLoader, memLoader, btLoader, netLoader, batLoader]
        for (const l of loaders) {
            if (l.item && l.item.clusterExpanded !== undefined)
                l.item.clusterExpanded = expanded
        }
    }

    onExpandedChanged: syncExpanded()

    implicitWidth: row.implicitWidth
    implicitHeight: 25

    Timer {
        id: keepExpandedTimer
        interval: 220
    }

    HoverHandler {
        id: clusterHover
        onHoveredChanged: {
            if (!hovered)
                keepExpandedTimer.restart()
            else
                keepExpandedTimer.stop()
        }
    }

    function syncChild(item: var) {
        if (item && item.clusterExpanded !== undefined)
            item.clusterExpanded = cluster.expanded
    }

    Row {
        id: row
        anchors.verticalCenter: parent.verticalCenter
        spacing: 2

        // 极简固定开关：未固定且未悬停时不占位不显示；悬停时浮现淡灰点；固定时显示鼠尾草绿实心点
        Item {
            id: pinToggle
            anchors.verticalCenter: parent.verticalCenter
            visible: cluster.pinnedExpanded || cluster.expanded
            width: visible ? 14 : 0
            height: 25

            Behavior on width { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }

            Rectangle {
                anchors.centerIn: parent
                width: cluster.pinnedExpanded ? 6 : 4
                height: width
                radius: width / 2
                color: cluster.pinnedExpanded
                    ? "#a7c080"
                    : (pinArea.containsMouse ? "#d3c6aa" : Qt.alpha("#7a8478", 0.65))
                Behavior on width { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                Behavior on color { ColorAnimation { duration: 120 } }
            }

            MouseArea {
                id: pinArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: cluster.pinnedExpanded = !cluster.pinnedExpanded
            }
        }

        Loader {
            id: obsLoader
            anchors.verticalCenter: parent.verticalCenter
            visible: item ? item.shown : false
            width: visible ? item.implicitWidth : 0
            height: 25
            Component.onCompleted: setSource(Qt.resolvedUrl("../Obs/Obs.qml"), { bar: cluster.bar })
            onLoaded: cluster.syncChild(item)
        }

        Loader {
            id: sta1nLoader
            anchors.verticalCenter: parent.verticalCenter
            width: item ? item.implicitWidth : 0
            height: 25
            Component.onCompleted: setSource(Qt.resolvedUrl("../Sta1nUsage/Sta1nUsage.qml"), { bar: cluster.bar })
            onLoaded: cluster.syncChild(item)
        }

        Loader {
            id: volLoader
            anchors.verticalCenter: parent.verticalCenter
            width: item ? item.implicitWidth : 0
            height: 25
            Component.onCompleted: setSource(Qt.resolvedUrl("../Volume/Volume.qml"), { bar: cluster.bar })
            onLoaded: cluster.syncChild(item)
        }

        Loader {
            id: cpuLoader
            anchors.verticalCenter: parent.verticalCenter
            width: item ? item.implicitWidth : 0
            height: 25
            Component.onCompleted: setSource(Qt.resolvedUrl("../Cpu/Cpu.qml"), { bar: cluster.bar })
            onLoaded: cluster.syncChild(item)
        }

        Loader {
            id: gpuLoader
            anchors.verticalCenter: parent.verticalCenter
            visible: item ? item.shown : false
            width: visible ? item.implicitWidth : 0
            height: 25
            Component.onCompleted: setSource(Qt.resolvedUrl("../Gpu/Gpu.qml"), { bar: cluster.bar })
            onLoaded: cluster.syncChild(item)
        }

        Loader {
            id: memLoader
            anchors.verticalCenter: parent.verticalCenter
            width: item ? item.implicitWidth : 0
            height: 25
            Component.onCompleted: setSource(Qt.resolvedUrl("../Memory/Memory.qml"), { bar: cluster.bar })
            onLoaded: cluster.syncChild(item)
        }

        Loader {
            id: btLoader
            anchors.verticalCenter: parent.verticalCenter
            visible: item ? item.shown : false
            width: visible ? item.implicitWidth : 0
            height: 25
            Component.onCompleted: setSource(Qt.resolvedUrl("../Bluetooth/Bluetooth.qml"), { bar: cluster.bar })
            onLoaded: cluster.syncChild(item)
        }

        Loader {
            id: netLoader
            anchors.verticalCenter: parent.verticalCenter
            visible: item ? item.shown : false
            width: visible ? item.implicitWidth : 0
            height: 25
            Component.onCompleted: setSource(Qt.resolvedUrl("../Network/Network.qml"), { bar: cluster.bar })
            onLoaded: cluster.syncChild(item)
        }

        Loader {
            id: batLoader
            anchors.verticalCenter: parent.verticalCenter
            visible: item ? item.shown : false
            width: visible ? item.implicitWidth : 0
            height: 25
            Component.onCompleted: setSource(Qt.resolvedUrl("../Battery/Battery.qml"), { bar: cluster.bar })
            onLoaded: cluster.syncChild(item)
        }
    }
}
