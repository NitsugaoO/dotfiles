pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Yasb
import Yasb.Bar
import Yasb.Common
import Yasb.Themes

// STA1N 订阅用量胶囊组件（YASB 3 纯 QML + Process 调用 sta1n_fetch.py，无需改 library.zip）
// 外显：饼干图标（\U000F0198）+ 每 7 天额度已用 %（仅图标按阈值变色，数字保持米白）
// 左键=弹出二级菜单；中键=立即刷新；右键=打开 sta1n.ai/wallet
Item {
    id: sta1n

    component Settings: QtObject {
        required property Theme theme

        property string pythonExe: "pythonw.exe"
        property string scriptPath: "%USERPROFILE%/.config/yasb/scripts/sta1n_fetch.py"
        property string walletUrl: "https://sta1n.ai/wallet"
        property int updateInterval: 300000
        property real mediumThreshold: 50
        property real highThreshold: 75
        property real criticalThreshold: 90
        property string icon: "󰆘"
        property int iconSize: theme.bar.iconFont.pixelSize
        property color lowColor: "#d3c6aa"
        property color mediumColor: "#dbbc7f"
        property color highColor: "#e69875"
        property color criticalColor: "#e67e80"
        property color idleColor: "#7a8478"
        property color pillColor: Qt.alpha("#d3c6aa", 0.06)
        property color hoverColor: Qt.alpha("#d3c6aa", 0.10)
        property color textColor: theme.colors.text
        property font font
        font.family: theme.bar.font.family
        font.pixelSize: 14
        font.weight: Font.DemiBold
        property font iconFont
        iconFont.family: theme.bar.iconFont.family
        iconFont.weight: theme.bar.iconFont.weight
        iconFont.variableAxes: theme.bar.iconFont.variableAxes
        property int popupWidth: 360
        property color popupColor: theme.popup.background
        property color popupBorderColor: theme.popup.border
        property color popupTextColor: theme.colors.text
        property color popupSecondaryTextColor: theme.colors.textSecondary
        property color popupTertiaryTextColor: theme.colors.textTertiary
        property color popupCardColor: theme.colors.card
        property color popupCardBorderColor: theme.colors.cardBorder
        property color popupDividerColor: theme.colors.divider
        property real popupRadius: theme.popup.radius
        property real popupGap: theme.popup.gap
        property font popupFont
        popupFont.family: theme.popup.font.family
        popupFont.pixelSize: 13
        property font popupSmallFont
        popupSmallFont.family: theme.popup.font.family
        popupSmallFont.pixelSize: 12
        property font popupTitleFont
        popupTitleFont.family: theme.popup.font.family
        popupTitleFont.pixelSize: 15
        popupTitleFont.weight: 700
    }

    required property BarBase bar
    readonly property Theme theme: bar.theme
    readonly property Settings settings: Settings {
        theme: sta1n.theme
    }

    property var payload: null
    property string fetchError: ""
    property real nowSec: Date.now() / 1000
    property bool clusterExpanded: false
    readonly property bool isCritical: hasActive && percent >= settings.criticalThreshold

    readonly property bool hasData: payload !== null && payload.ok === true
    readonly property bool hasActive: hasData && payload.has_active === true
    readonly property real percent: hasActive ? Number(payload.percent ?? 0) : 0
    readonly property real fillRatio: hasActive ? Math.max(0, Math.min(1, percent / 100)) : 0
    readonly property color fillColor: hasActive ? Qt.alpha("#a7c080", 0.22) : "transparent"
    readonly property color iconColor: {
        if (!hasActive) return settings.idleColor
        if (percent >= settings.criticalThreshold) return settings.criticalColor
        if (percent >= settings.highThreshold) return settings.highColor
        if (percent >= settings.mediumThreshold) return settings.mediumColor
        return settings.lowColor
    }

    function levelColor(pct: real): color {
        if (pct >= settings.criticalThreshold) return "#e67e80"
        if (pct >= settings.highThreshold) return "#e69875"
        if (pct >= settings.mediumThreshold) return "#dbbc7f"
        return "#83c092"
    }

    function fmtNumber(val: real, decimals: int): string {
        if (val === undefined || val === null || isNaN(val)) return "-"
        if (decimals === 0) return Math.round(val).toLocaleString(Qt.locale("en_US"), 'f', 0)
        return Number(val).toFixed(decimals).replace(/\.?0+$/, "")
    }

    function fmtRemaining(targetTs: real): string {
        if (!targetTs || targetTs <= 0) return "-"
        const diff = Math.floor(targetTs - nowSec)
        if (diff <= 0) return "即将重置"
        const mins = Math.floor(diff / 60)
        const days = Math.floor(mins / 1440)
        const hours = Math.floor((mins % 1440) / 60)
        const m = mins % 60
        if (mins === 0) return "不足 1 分钟"
        if (days > 0) return `${days}天${hours}小时${m}分钟`
        if (hours > 0) return `${hours}小时${m}分钟`
        return `${m}分钟`
    }

    function fmtTime(ts: real): string {
        if (!ts || ts <= 0) return ""
        const d = new Date(ts * 1000)
        const p = n => String(n).padStart(2, "0")
        return `${p(d.getHours())}:${p(d.getMinutes())}:${p(d.getSeconds())}`
    }

    function refresh() {
        fetcher.run()
    }

    function togglePopup() {
        if (popup.visible) {
            popup.close()
            return
        }
        nowSec = Date.now() / 1000
        popup.place(sta1n, bar.edge, settings.popupGap, "right")
        popup.open()
    }

    implicitWidth: clusterExpanded ? Math.max(26, row.implicitWidth + 14) : 26
    implicitHeight: 25
    Behavior on implicitWidth { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }

    Component.onDestruction: popup.hide()

    Process {
        id: fetcher
        command: [sta1n.settings.pythonExe, FileStore.resolve(sta1n.settings.scriptPath)]
        shell: false
        format: "json"
        encoding: "utf-8"
        interval: sta1n.settings.updateInterval
        timeout: 20000
        active: true
        onFinished: {
            if (data && data.ok) {
                sta1n.payload = data
                sta1n.fetchError = ""
            } else if (data && data.error) {
                sta1n.fetchError = String(data.error)
            }
        }
        onFailed: err => {
            sta1n.fetchError = err
        }
    }

    Timer {
        interval: 1000
        repeat: true
        running: popup.visible
        onTriggered: sta1n.nowSec = Date.now() / 1000
    }

    Rectangle {
        id: pill
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        height: 25
        radius: 4
        clip: true
        color: area.containsMouse ? sta1n.settings.hoverColor : (sta1n.clusterExpanded ? sta1n.settings.pillColor : "transparent")
        Behavior on color { ColorAnimation { duration: 100 } }

        // 方案 D：胶囊内按百分比从左往右淡色填充（圆角与外层胶囊对齐）
        // 底条进度槽（对齐紧凑宽度 18px，与左右图标留出呼吸空间）
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 1
            width: sta1n.clusterExpanded ? parent.width - 12 : 16
            height: 2
            radius: 1
            color: Qt.alpha("#d3c6aa", 0.55)
            opacity: sta1n.clusterExpanded ? 0.55 : 1.0
            Behavior on opacity { NumberAnimation { duration: 140 } }

            Rectangle {
                anchors.left: parent.left
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                width: Math.round(parent.width * sta1n.fillRatio)
                radius: 1
                color: sta1n.isCritical ? sta1n.settings.criticalColor : "#a7c080"
                Behavior on width { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
            }
            
        }

        Row {
            id: row
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: -2
            spacing: sta1n.clusterExpanded ? 5 : 0

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: sta1n.settings.icon
                color: sta1n.clusterExpanded ? sta1n.iconColor : (sta1n.isCritical ? sta1n.settings.criticalColor : "#d3c6aa")
                font.family: sta1n.settings.iconFont.family
                font.weight: sta1n.settings.iconFont.weight
                font.variableAxes: sta1n.settings.iconFont.variableAxes
                font.pixelSize: sta1n.settings.iconSize
            }

            Label {
                anchors.verticalCenter: parent.verticalCenter
                visible: sta1n.clusterExpanded
                text: sta1n.hasActive ? `${sta1n.percent.toFixed(1)}%` : "--%"
                textFormat: Text.PlainText
                color: sta1n.settings.textColor
                font: sta1n.settings.font
            }
        }

        MouseArea {
            id: area
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
            cursorShape: Qt.PointingHandCursor
            onClicked: mouse => {
                if (mouse.button === Qt.LeftButton)
                    sta1n.togglePopup()
                else if (mouse.button === Qt.MiddleButton)
                    sta1n.refresh()
                else
                    Qt.openUrlExternally(sta1n.settings.walletUrl)
            }
        }
    }

    ToolTip {
        popupType: Popup.Window
        visible: false
        delay: 400
        text: {
            if (!sta1n.hasData)
                return sta1n.fetchError ? `STA1N 订阅：${sta1n.fetchError}` : "STA1N 订阅：加载中..."
            if (!sta1n.hasActive)
                return `无活跃订阅\n钱包余额：${sta1n.fmtNumber(sta1n.payload.balance, 2)}`
            const base = `${sta1n.payload.plan} · ${sta1n.payload.primary_label}已用 ${sta1n.percent.toFixed(1)}%\n总额度已用 ${Number(sta1n.payload.total_percent).toFixed(1)}%\n钱包余额：${sta1n.fmtNumber(sta1n.payload.balance, 2)}`
            return sta1n.fetchError ? `${base}\n(上次更新失败：${sta1n.fetchError})` : base
        }
        x: (sta1n.width - implicitWidth) / 2
        y: sta1n.height + 6
    }

    BackdropPopup {
        id: popup
        property real reveal: 0
        title: "STA1N 订阅"
        width: sta1n.settings.popupWidth
        height: content.implicitHeight + 28
        anchor: sta1n
        font: sta1n.settings.popupFont
        theme: sta1n.theme
        backdropItem: surface
        enter: NumberAnimation { target: popup; property: "reveal"; to: 1; duration: 150; easing.type: Easing.OutCubic }
        exit: NumberAnimation { target: popup; property: "reveal"; to: 0; duration: 110; easing.type: Easing.InCubic }
        onVisibleChanged: { if (!visible) reveal = 0 }

        Rectangle {
            id: surface
            anchors.fill: parent
            radius: sta1n.settings.popupRadius
            color: sta1n.settings.popupColor
            border.width: 1
            border.color: sta1n.settings.popupBorderColor
            opacity: popup.reveal
            scale: 0.90 + popup.reveal * 0.10
            transformOrigin: Item.TopRight

            ColumnLayout {
                id: content
                x: 16
                y: 14
                width: parent.width - 32
                spacing: 12

                // 头部
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    Text {
                        Layout.fillWidth: true
                        text: "STA1N 订阅"
                        color: sta1n.settings.popupTextColor
                        font: sta1n.settings.popupTitleFont
                    }

                    Rectangle {
                        implicitWidth: 26
                        implicitHeight: 26
                        radius: 4
                        color: walletArea.containsMouse ? Qt.alpha("#d3c6aa", 0.10) : "transparent"
                        Text {
                            anchors.centerIn: parent
                            text: "󰖄"
                            font.family: sta1n.settings.iconFont.family
                            font.pixelSize: 14
                            color: walletArea.containsMouse ? "#d3c6aa" : "#9da9a0"
                        }
                        MouseArea {
                            id: walletArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Qt.openUrlExternally(sta1n.settings.walletUrl)
                        }
                    }

                    Rectangle {
                        implicitWidth: 26
                        implicitHeight: 26
                        radius: 4
                        opacity: fetcher.running ? 0.5 : 1
                        color: refreshArea.containsMouse ? Qt.alpha("#d3c6aa", 0.10) : "transparent"
                        Text {
                            anchors.centerIn: parent
                            text: "󰑐"
                            font.family: sta1n.settings.iconFont.family
                            font.pixelSize: 14
                            color: refreshArea.containsMouse ? "#d3c6aa" : "#9da9a0"
                        }
                        MouseArea {
                            id: refreshArea
                            anchors.fill: parent
                            hoverEnabled: true
                            enabled: !fetcher.running
                            cursorShape: Qt.PointingHandCursor
                            onClicked: sta1n.refresh()
                        }
                    }
                }

                // 错误条
                Rectangle {
                    Layout.fillWidth: true
                    visible: sta1n.fetchError !== ""
                    implicitHeight: errText.implicitHeight + 12
                    radius: 6
                    color: Qt.alpha("#e67e80", 0.14)
                    border.width: 1
                    border.color: Qt.alpha("#e67e80", 0.35)

                    Text {
                        id: errText
                        x: 10
                        y: 6
                        width: parent.width - 20
                        wrapMode: Text.Wrap
                        text: sta1n.fetchError
                        color: "#e67e80"
                        font: sta1n.settings.popupSmallFont
                    }
                }

                // 套餐主卡片
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: planCol.implicitHeight + 22
                    radius: 8
                    color: sta1n.settings.popupCardColor
                    border.width: 1
                    border.color: sta1n.settings.popupCardBorderColor

                    ColumnLayout {
                        id: planCol
                        x: 12
                        y: 10
                        width: parent.width - 24
                        spacing: 10

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6

                            Text {
                                text: sta1n.hasActive ? sta1n.payload.plan : (sta1n.hasData ? "无活跃订阅" : (sta1n.fetchError ? "加载失败" : "加载中..."))
                                color: sta1n.settings.popupTextColor
                                font.family: sta1n.settings.popupFont.family
                                font.pixelSize: 14
                                font.weight: Font.Bold
                            }

                            Text {
                                visible: sta1n.hasActive
                                text: "生效"
                                color: "#a7c080"
                                font.family: sta1n.settings.popupSmallFont.family
                                font.pixelSize: 12
                                font.weight: Font.DemiBold
                            }

                            Item { Layout.fillWidth: true }

                            Rectangle {
                                visible: sta1n.hasActive && sta1n.payload.is_preferred
                                implicitWidth: badgeText.implicitWidth + 16
                                implicitHeight: badgeText.implicitHeight + 4
                                radius: 999
                                color: Qt.alpha("#d3c6aa", 0.08)
                                border.width: 1
                                border.color: "#414b50"
                                Text {
                                    id: badgeText
                                    anchors.centerIn: parent
                                    text: "优先使用中"
                                    color: "#9da9a0"
                                    font.family: sta1n.settings.popupSmallFont.family
                                    font.pixelSize: 11
                                    font.weight: Font.DemiBold
                                }
                            }
                        }

                        Repeater {
                            model: sta1n.hasActive ? (sta1n.payload.bars ?? []) : []
                            delegate: ColumnLayout {
                                id: qRow
                                required property var modelData
                                readonly property real pct: Number(modelData.percent ?? 0)
                                readonly property color barColor: sta1n.levelColor(pct)
                                Layout.fillWidth: true
                                spacing: 4

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 6
                                    Text {
                                        text: qRow.modelData.label
                                        color: "#9da9a0"
                                        font.family: sta1n.settings.popupSmallFont.family
                                        font.pixelSize: 12
                                    }
                                    Text {
                                        text: Number(qRow.modelData.total) <= 0 ? "无限"
                                            : `${sta1n.fmtNumber(qRow.modelData.used, 2)} / ${sta1n.fmtNumber(qRow.modelData.total, 0)}`
                                        color: "#d3c6aa"
                                        font.family: sta1n.settings.popupSmallFont.family
                                        font.pixelSize: 12
                                    }
                                    Item { Layout.fillWidth: true }
                                    Text {
                                        visible: Number(qRow.modelData.total) > 0
                                        text: `${qRow.pct.toFixed(1)}%`
                                        color: qRow.barColor
                                        font.family: sta1n.settings.popupSmallFont.family
                                        font.pixelSize: 12
                                        font.weight: Font.Bold
                                    }
                                }

                                Rectangle {
                                    Layout.fillWidth: true
                                    implicitHeight: 6
                                    radius: 3
                                    color: Qt.alpha("#d3c6aa", 0.08)

                                    Rectangle {
                                        width: qRow.pct <= 0 ? 0 : Math.max(4, Math.min(parent.width, parent.width * qRow.pct / 100))
                                        height: parent.height
                                        radius: 3
                                        color: qRow.barColor
                                    }
                                }

                                Text {
                                    text: Number(qRow.modelData.reset_ts) > 0
                                        ? `重置 ${sta1n.fmtRemaining(Number(qRow.modelData.reset_ts))}`
                                        : "订阅到期前有效"
                                    color: "#859289"
                                    font.family: sta1n.settings.popupSmallFont.family
                                    font.pixelSize: 11
                                }
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            visible: sta1n.hasActive
                            Text {
                                text: "到期时间"
                                color: "#859289"
                                font.family: sta1n.settings.popupSmallFont.family
                                font.pixelSize: 11
                            }
                            Item { Layout.fillWidth: true }
                            Text {
                                text: Number(sta1n.payload?.end_time ?? 0) > 0
                                    ? `剩余 ${sta1n.fmtRemaining(Number(sta1n.payload.end_time))}` : "-"
                                color: "#9da9a0"
                                font.family: sta1n.settings.popupSmallFont.family
                                font.pixelSize: 11
                            }
                        }
                    }
                }

                // 底部三栏统计
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    uniformCellSizes: true

                    Repeater {
                        model: [
                            ["钱包余额", sta1n.hasData ? sta1n.fmtNumber(sta1n.payload.balance, 2) : "-"],
                            ["总用量", sta1n.hasData ? sta1n.fmtNumber(sta1n.payload.used_total, 2) : "-"],
                            ["API 请求", sta1n.hasData ? sta1n.fmtNumber(sta1n.payload.requests, 0) : "-"]
                        ]
                        delegate: Rectangle {
                            required property var modelData
                            Layout.fillWidth: true
                            implicitHeight: statCol.implicitHeight + 16
                            radius: 6
                            color: sta1n.settings.popupCardColor
                            border.width: 1
                            border.color: sta1n.settings.popupCardBorderColor

                            ColumnLayout {
                                id: statCol
                                x: 10
                                y: 8
                                width: parent.width - 20
                                spacing: 2
                                Text {
                                    text: modelData[0]
                                    color: "#859289"
                                    font.family: sta1n.settings.popupSmallFont.family
                                    font.pixelSize: 11
                                }
                                Text {
                                    text: modelData[1]
                                    color: "#d3c6aa"
                                    font.family: sta1n.settings.popupFont.family
                                    font.pixelSize: 13
                                    font.weight: Font.Bold
                                }
                            }
                        }
                    }
                }

                Text {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignRight
                    visible: sta1n.hasData && Number(sta1n.payload.fetched_at ?? 0) > 0
                    text: `更新于 ${sta1n.fmtTime(Number(sta1n.payload?.fetched_at ?? 0))}`
                    color: "#7a8478"
                    font.family: sta1n.settings.popupSmallFont.family
                    font.pixelSize: 11
                }
            }
        }
    }
}
