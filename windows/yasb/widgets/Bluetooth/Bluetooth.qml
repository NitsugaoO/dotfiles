pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Yasb
import Yasb.Bar
import Yasb.Common
import Yasb.Themes

// Bluetooth 极简组件（匹配 b-underline 方案）：
// - 紧凑态：无背景、无文字，只显示蓝牙图标（与右侧图标同宽 26px）；
//   开启且已连接=米白；开启未连接=淡灰；关闭=更淡灰；底部极简状态点/细线（有设备连接=短绿点/线，否则无底线）
// - 交互：左键弹出设备管理面板（开关/已配对/新设备/电量/连接断开）；右键快速开关蓝牙
Item {
    id: bluetooth

    component PopupIcons: QtObject {
        property var devices
        property list<string> battery
        property string refresh
    }

    component Settings: QtObject {
        required property Theme theme

        property int iconSize: theme.bar.iconFont.pixelSize
        property string icon: "\ue702"
        property int popupWidth: 344
        property string popupAlignment: "right"
        property int maxListHeight: 320
        property color errorColor: theme.colors.critical
        property color offColor: Qt.alpha("#7a8478", 0.55)
        property color onColor: "#859289"
        property color connectedColor: "#d3c6aa"
        property color hoverColor: Qt.alpha("#d3c6aa", 0.10)
        property color pillColor: Qt.alpha("#d3c6aa", 0.06)
        property color accentColor: "#a7c080"
        property color popupColor: theme.popup.background
        property color popupBorderColor: theme.popup.border
        property color popupTextColor: theme.colors.text
        property real popupRadius: theme.popup.radius
        property real popupGap: theme.popup.gap
        property font popupFont
        popupFont.family: theme.popup.font.family
        popupFont.pixelSize: 13
        property font popupSmallFont
        popupSmallFont.family: theme.popup.font.family
        popupSmallFont.pixelSize: 12
        property color popupSecondaryBackgroundColor: theme.colors.backgroundSecondary
        property color popupDividerColor: theme.colors.divider
        property color popupSecondaryTextColor: theme.colors.textSecondary
        property color popupTertiaryTextColor: theme.colors.textTertiary
        property color popupHoverColor: theme.colors.hover
        property color popupCardColor: theme.colors.card
        property color popupCardBorderColor: theme.colors.cardBorder
        property font popupTitleFont
        popupTitleFont.family: theme.popup.font.family
        popupTitleFont.pixelSize: 16
        popupTitleFont.weight: 600
        readonly property PopupIcons popupIcons: PopupIcons {
            devices: ({
                headphones: "\ue7f6",
                headset: "\ue95b",
                speaker: "\ue7f5",
                phone: "\ue8ea",
                tablet: "\ue70a",
                laptop: "\ue7f8",
                computer: "\ue950",
                keyboard: "\ue765",
                mouse: "\ue962",
                controller: "\ue7fc",
                watch: "\ue918",
                camera: "\ue722",
                generic: "\ue702"
            })
            battery: ["\ueba0", "\ueba2", "\ueba5", "\ueba8", "\uebaa"]
            refresh: "\ue72c"
        }
        property font popupIconFont
        popupIconFont.family: "Segoe Fluent Icons"
        property int deviceIconSize: 20
        property int batteryIconSize: 16
        property int popupIconSize: 14
    }

    required property BarBase bar
    readonly property Theme theme: bar.theme
    readonly property Settings settings: Settings {
        theme: bluetooth.theme
    }

    property bool clusterExpanded: false
    readonly property bool shown: true
    readonly property bool radioOn: monitor.radioOn
    readonly property int connectedCount: monitor.connected.length
    readonly property color iconColor: !radioOn ? settings.offColor
        : connectedCount > 0 ? settings.connectedColor : settings.onColor

    function batteryIcon(percent: int): string {
        const ceilings = [10, 30, 60, 90]
        const band = ceilings.findIndex(ceiling => percent <= ceiling)
        return settings.popupIcons.battery[Math.min(band < 0 ? 4 : band, settings.popupIcons.battery.length - 1)] ?? ""
    }

    function placePopup() {
        popup.place(bluetooth, bar.edge, settings.popupGap, settings.popupAlignment)
    }

    function togglePopup() {
        if (popup.visible) {
            popup.close()
            return
        }
        popup.expanded = ""
        placePopup()
        popup.open()
    }

    function openSettings() {
        Qt.openUrlExternally("ms-settings:bluetooth")
        popup.close()
    }

    implicitWidth: 26
    implicitHeight: 25

    Component.onDestruction: popup.hide()

    BluetoothMonitor {
        id: monitor
        watching: popup.visible
    }

    Connections {
        target: bluetooth.Window.window
        function onVisibleChanged() {
            if (!bluetooth.Window.window?.visible) popup.hide()
        }
        function onXChanged() { if (popup.visible) bluetooth.placePopup() }
        function onYChanged() { if (popup.visible) bluetooth.placePopup() }
    }

    Connections {
        target: popup
        function onHeightChanged() { if (popup.visible) bluetooth.placePopup() }
    }

    component Glyph: Text {
        property font iconFont: bluetooth.settings.popupIconFont
        textFormat: Text.PlainText
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        font.family: iconFont.family
    }

    component SectionTitle: Text {
        leftPadding: 12
        topPadding: 6
        bottomPadding: 4
        textFormat: Text.PlainText
        color: bluetooth.settings.popupSecondaryTextColor
        font: bluetooth.settings.popupSmallFont
    }

    component DeviceRow: Item {
        id: device
        required property string address
        required property string name
        required property string kind
        required property bool connected
        required property bool known
        required property int battery
        required property var profiles
        required property bool canConnect

        readonly property bool expanded: popup.expanded === address
        readonly property bool working: monitor.pending === address
        readonly property string statusText: !connected ? "未连接"
            : profiles.length > 0 ? `已连接 ${profiles.join(", ")}` : "已连接"
        readonly property bool inSettings: !known || !canConnect
        readonly property string action: {
            if (!known) return "配对"
            if (!canConnect) return "管理"
            if (working) return connected ? "断开中..." : "连接中..."
            return connected ? "断开" : "连接"
        }

        function act() {
            if (inSettings) bluetooth.openSettings()
            else if (connected) monitor.disconnectDevice(address)
            else monitor.connectDevice(address)
        }

        // 同名设备去重：若 monitor.connected（已连接设备名列表）里已存在同名设备，则隐藏未连接的 BLE 伴生条目
        readonly property bool isShadowDuplicate: !connected && monitor.connected.some(n => n.trim() === name.trim())

        width: parent?.width ?? 0
        height: isShadowDuplicate ? 0 : rows.implicitHeight
        visible: !isShadowDuplicate

        Rectangle {
            anchors.fill: parent
            radius: 8
            color: device.expanded ? bluetooth.settings.popupCardColor : headerArea.containsMouse ? bluetooth.settings.popupHoverColor : "transparent"
            border.width: device.expanded ? 1 : 0
            border.color: bluetooth.settings.popupCardBorderColor
        }

        ColumnLayout {
            id: rows
            width: parent.width
            spacing: 0

            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: 46

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    spacing: 12

                    Glyph {
                        Layout.preferredWidth: 20
                        Layout.preferredHeight: 20
                        text: bluetooth.settings.popupIcons.devices[device.kind] ?? bluetooth.settings.popupIcons.devices.generic ?? ""
                        color: bluetooth.settings.popupTextColor
                        font.pixelSize: bluetooth.settings.deviceIconSize
                    }

                    Column {
                        Layout.fillWidth: true
                        Text {
                            width: parent.width
                            text: device.name
                            textFormat: Text.PlainText
                            elide: Text.ElideRight
                            color: bluetooth.settings.popupTextColor
                            font: bluetooth.settings.popupFont
                        }
                        Text {
                            width: parent.width
                            text: device.statusText
                            textFormat: Text.PlainText
                            elide: Text.ElideRight
                            color: bluetooth.settings.popupSecondaryTextColor
                            font: bluetooth.settings.popupSmallFont
                        }
                    }

                    Text {
                        visible: device.battery >= 0
                        text: `${device.battery}%`
                        color: bluetooth.settings.popupSecondaryTextColor
                        font: bluetooth.settings.popupSmallFont
                    }

                    Glyph {
                        visible: device.battery >= 0
                        text: bluetooth.batteryIcon(device.battery)
                        color: bluetooth.settings.popupTextColor
                        font.pixelSize: bluetooth.settings.batteryIconSize
                    }
                }

                MouseArea {
                    id: headerArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (!device.working)
                            popup.expanded = device.expanded ? "" : device.address
                    }
                }
            }

            Button {
                Layout.alignment: Qt.AlignRight
                Layout.preferredWidth: 120
                Layout.rightMargin: 12
                Layout.bottomMargin: 10
                visible: device.expanded
                text: device.action
                highlighted: !device.connected && !device.inSettings
                enabled: !device.working && (device.inSettings || monitor.pending === "")
                onClicked: device.act()
            }
        }
    }

    Rectangle {
        id: pill
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        height: 25
        radius: 4
        color: area.containsMouse ? bluetooth.settings.hoverColor : (bluetooth.clusterExpanded ? bluetooth.settings.pillColor : "transparent")
        Behavior on color { ColorAnimation { duration: 100 } }

        // 图标上移 2px，底部保留 2px 对齐线（已连接设备=鼠尾草绿短条，未连接=透明）
        Glyph {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: -2
            text: bluetooth.settings.icon
            color: bluetooth.iconColor
            iconFont: bluetooth.settings.popupIconFont
            font.pixelSize: 15
        }

        // 底部指示：同款 16px 米白底槽 + 鼠尾草绿连接指示（1 个设备半满、2 个及以上满格）
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 1
            width: 16
            height: 2
            radius: 1
            color: Qt.alpha("#d3c6aa", 0.55)

            Rectangle {
                anchors.left: parent.left
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                width: !bluetooth.radioOn || bluetooth.connectedCount === 0 ? 0
                    : Math.round(parent.width * Math.min(1, bluetooth.connectedCount / 2))
                radius: 1
                color: bluetooth.settings.accentColor
                Behavior on width { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
            }
        }

        MouseArea {
            id: area
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: mouse => {
                if (mouse.button === Qt.LeftButton)
                    bluetooth.togglePopup()
                else
                    monitor.setRadio(!bluetooth.radioOn)
            }
        }
    }

    BackdropPopup {
        id: popup
        property real reveal: 0
        property string expanded: ""

        objectName: "popup"
        title: "Bluetooth"
        width: bluetooth.settings.popupWidth
        height: popupContent.implicitHeight
        anchor: bluetooth
        font: bluetooth.settings.popupFont
        theme: bluetooth.theme
        backdropItem: surface
        enter: NumberAnimation { target: popup; property: "reveal"; to: 1; duration: 150; easing.type: Easing.OutCubic }
        exit: NumberAnimation { target: popup; property: "reveal"; to: 0; duration: 110; easing.type: Easing.InCubic }
        onVisibleChanged: { if (!visible) reveal = 0 }

        Rectangle {
            id: surface
            anchors.fill: parent
            radius: bluetooth.settings.popupRadius
            color: bluetooth.settings.popupColor
            border.width: 1
            border.color: bluetooth.settings.popupBorderColor
            opacity: popup.reveal
            scale: 0.90 + popup.reveal * 0.10
            transformOrigin: Item.TopRight

            ColumnLayout {
                id: popupContent
                width: parent.width
                spacing: 0

                RowLayout {
                    Layout.fillWidth: true
                    Layout.leftMargin: 16
                    Layout.rightMargin: 10
                    Layout.topMargin: 12
                    Layout.bottomMargin: 10

                    Text {
                        Layout.fillWidth: true
                        text: "Bluetooth"
                        font: bluetooth.settings.popupTitleFont
                        color: bluetooth.settings.popupTextColor
                    }

                    Switch {
                        checked: monitor.radioOn
                        onToggled: {
                            monitor.setRadio(checked)
                            checked = Qt.binding(() => monitor.radioOn)
                        }
                    }
                }

                LoadingLine {
                    Layout.fillWidth: true
                    running: monitor.busy || monitor.pending !== ""
                    color: bluetooth.settings.accentColor
                    trackColor: bluetooth.settings.popupDividerColor
                }

                Text {
                    Layout.fillWidth: true
                    Layout.leftMargin: 16
                    Layout.rightMargin: 16
                    Layout.topMargin: 10
                    visible: monitor.error !== ""
                    text: monitor.error
                    wrapMode: Text.WordWrap
                    horizontalAlignment: Text.AlignHCenter
                    color: bluetooth.settings.errorColor
                    font: bluetooth.settings.popupSmallFont
                }

                Text {
                    Layout.fillWidth: true
                    Layout.topMargin: 24
                    Layout.bottomMargin: 24
                    visible: !list.visible
                    text: !monitor.radioOn ? "蓝牙已关闭"
                        : monitor.busy ? "正在搜索设备..." : "未发现设备"
                    horizontalAlignment: Text.AlignHCenter
                    color: bluetooth.settings.popupTertiaryTextColor
                    font: bluetooth.settings.popupFont
                }

                Flickable {
                    id: list
                    Layout.fillWidth: true
                    Layout.preferredHeight: Math.min(contentHeight, bluetooth.settings.maxListHeight)
                    Layout.margins: 6
                    visible: monitor.radioOn && monitor.devices.count + monitor.nearby.count > 0
                    clip: true
                    contentHeight: sections.implicitHeight
                    boundsBehavior: Flickable.StopAtBounds
                    ScrollBar.vertical: ScrollBar {}

                    Column {
                        id: sections
                        width: list.width
                        spacing: 2

                        SectionTitle {
                            visible: monitor.devices.count > 0
                            text: "已配对设备"
                        }

                        Repeater {
                            model: monitor.devices
                            delegate: DeviceRow {}
                        }

                        SectionTitle {
                            visible: monitor.nearby.count > 0
                            text: "新设备"
                        }

                        Repeater {
                            model: monitor.nearby
                            delegate: DeviceRow {}
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.leftMargin: 1
                    Layout.rightMargin: 1
                    Layout.bottomMargin: 1
                    implicitHeight: 40
                    bottomLeftRadius: bluetooth.settings.popupRadius - 1
                    bottomRightRadius: bluetooth.settings.popupRadius - 1
                    color: bluetooth.settings.popupSecondaryBackgroundColor

                    Rectangle {
                        width: parent.width
                        height: 1
                        color: bluetooth.settings.popupDividerColor
                    }

                    Text {
                        anchors.left: parent.left
                        anchors.leftMargin: 15
                        anchors.verticalCenter: parent.verticalCenter
                        text: "更多蓝牙设置"
                        color: settingsArea.containsMouse ? bluetooth.settings.popupTextColor : bluetooth.settings.popupSecondaryTextColor
                        font: bluetooth.settings.popupSmallFont

                        MouseArea {
                            id: settingsArea
                            anchors.fill: parent
                            anchors.margins: -8
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: bluetooth.openSettings()
                        }
                    }

                    Item {
                        anchors.right: parent.right
                        anchors.rightMargin: 8
                        anchors.verticalCenter: parent.verticalCenter
                        width: 28
                        height: 28
                        enabled: monitor.radioOn && !monitor.busy
                        opacity: enabled ? 1 : 0.4

                        Rectangle {
                            anchors.fill: parent
                            radius: 4
                            color: scanArea.containsMouse ? bluetooth.settings.popupHoverColor : "transparent"
                        }

                        Glyph {
                            anchors.fill: parent
                            text: bluetooth.settings.popupIcons.refresh
                            color: bluetooth.settings.popupTextColor
                            font.pixelSize: bluetooth.settings.popupIconSize
                        }

                        MouseArea {
                            id: scanArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: monitor.scan()
                        }
                    }
                }
            }
        }
    }
}
