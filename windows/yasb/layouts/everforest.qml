import QtQuick
import Yasb.Bar

// 贴顶全宽状态栏 + 底部 1px 边框 + 左右 14px 内边距
// 关键：把 Clock 死死锚定在整条状态栏的正中央，Notifications 贴 Clock 左侧、
// AudioVisualizer 贴 Clock 右侧 —— 无论波形出现/隐藏或通知数量变化，时间 1px 都不会晃！
Bar {
    id: bar

    // 供外部引用（继承自 Bar，显式保留以免 Bar 内部告警）
    property alias leftSlot: bar.children
    property alias centerSlot: bar.children
    property alias rightSlot: bar.children

    color: theme.bar.background
    radius: 0
    leftPadding: 14
    rightPadding: 14
    topPadding: 0
    bottomPadding: 0
    spacing: 4

    // 底部（或顶部）1px 细边
    Rectangle {
        parent: bar.background
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: bar.edge === "bottom" ? parent.top : undefined
        anchors.bottom: bar.edge === "bottom" ? undefined : parent.bottom
        height: 1
        color: bar.border.color
    }
}
