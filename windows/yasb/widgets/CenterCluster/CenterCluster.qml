pragma ComponentBehavior: Bound

import QtQuick
import Yasb
import Yasb.Bar
import Yasb.Themes

// 中央复合容器：把 Clock 死死锁定在几何正中央！
// Notifications 贴左侧固定距离，AudioVisualizer 贴右侧固定距离。
// 无论波形出现/隐藏或宽度变化，Clock 一像素都不会移动。
Item {
    id: cluster

    required property BarBase bar
    readonly property Theme theme: bar.theme

    readonly property int gap: 14
    // 左右各自预留对称宽度（按实际最大值取大），保证整个 cluster 的中心就是 Clock 的中心！
    readonly property real sideWidth: 56

    implicitWidth: sideWidth + gap + clockLoader.implicitWidth + gap + sideWidth
    implicitHeight: 25

    Loader {
        id: notifLoader
        anchors.verticalCenter: parent.verticalCenter
        anchors.right: clockLoader.left
        anchors.rightMargin: cluster.gap
        Component.onCompleted: setSource(Qt.resolvedUrl("../Notifications/Notifications.qml"), { bar: cluster.bar })
    }

    Loader {
        id: clockLoader
        anchors.centerIn: parent
        Component.onCompleted: setSource(Qt.resolvedUrl("../Clock/Clock.qml"), { bar: cluster.bar })
    }

    Loader {
        id: visLoader
        anchors.verticalCenter: parent.verticalCenter
        anchors.left: clockLoader.right
        anchors.leftMargin: cluster.gap
        Component.onCompleted: setSource(Qt.resolvedUrl("../AudioVisualizer/AudioVisualizer.qml"), { bar: cluster.bar })
    }
}
