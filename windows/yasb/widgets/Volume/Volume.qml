pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import QtQuick.Layouts
import Yasb
import Yasb.Bar
import Yasb.Common
import Yasb.Themes

// Volume 胶囊组件（复刻 v2 Everforest 样式：外显图标 + 数字，静音/无设备变灰，保留 3.0 音频弹窗）
Item {
    id: volume

    component PopupIcons: QtObject {
        property string check
        property string open
        property string expand
        property string collapse
        property string device
    }

    component Settings: QtObject {
        required property Theme theme

        property string label: "{level}"
        property string mutedText: "mute"
        property string noDeviceText: "No Device"
        property int scrollStep: 2
        property bool invertWheel: false
        property bool beepOnRelease: false
        property int popupWidth: 324
        property list<string> icons: ["\uF026", "\uF027", "\uF027", "\uF028"]
        property string mutedIcon: "\uF026"
        property int iconSize: theme.bar.iconFont.pixelSize
        property bool showApps: true
        property bool appsExpanded: false
        property color pillColor: Qt.alpha("#d3c6aa", 0.06)
        property color hoverColor: Qt.alpha("#d3c6aa", 0.10)
        property color textColor: theme.colors.text
        property color mutedColor: "#7a8478"
        property font font
        font.family: theme.bar.font.family
        font.pixelSize: 14
        font.weight: Font.DemiBold
        property font iconFont
        iconFont.family: theme.bar.iconFont.family
        iconFont.weight: theme.bar.iconFont.weight
        iconFont.variableAxes: theme.bar.iconFont.variableAxes
        property color popupColor: theme.popup.background
        property color popupBorderColor: theme.popup.border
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
        popupTitleFont.pixelSize: 16
        popupTitleFont.weight: 600
        readonly property PopupIcons popupIcons: PopupIcons {
            check: "\ue73e"
            open: "\ue76c"
            expand: "\ue70d"
            collapse: "\ue70e"
            device: "\ue7f5"
        }
        property font popupIconFont
        popupIconFont.family: "Segoe Fluent Icons"
        property int deviceIconSize: 14
        property int checkIconSize: 12
        property int footerIconSize: 10
        property int popupOpenDuration: theme.popup.openDuration
        property int popupCloseDuration: theme.popup.closeDuration
        property color popupTextColor: theme.colors.text
        property color popupSecondaryBackgroundColor: theme.colors.backgroundSecondary
        property color popupDividerColor: theme.colors.divider
        property color popupSecondaryTextColor: theme.colors.textSecondary
        property color popupTertiaryTextColor: theme.colors.textTertiary
        property color popupHoverColor: theme.colors.hover
        property color popupSelectedColor: theme.colors.selected
        property color popupCardColor: theme.colors.card
        property color popupCardBorderColor: theme.colors.cardBorder
        property color accentColor: theme.colors.accent
    }

    required property BarBase bar
    readonly property Theme theme: bar.theme
    readonly property Settings settings: Settings {
        theme: volume.theme
    }

    property bool clusterExpanded: false
    readonly property bool isMuted: !audio.available || audio.muted
    readonly property color fgColor: isMuted ? settings.mutedColor : settings.textColor
    readonly property string text: format(settings.label)
    readonly property real fillRatio: isMuted ? 0 : Math.max(0, Math.min(1, audio.volume / 100))
    readonly property color fillColor: Qt.alpha("#a7c080", 0.22)

    function format(template: string): string {
        const level = !audio.available ? settings.noDeviceText : audio.muted ? settings.mutedText : `${audio.volume}%`
        return template.replace(/\{level\}/g, () => level).replace(/\{device\}/g, () => audio.deviceName)
    }

    function icon(level: int, muted: bool): string {
        if (muted || !audio.available) return settings.mutedIcon
        if (level <= 10) return settings.icons[0]
        if (level <= 30) return settings.icons[1]
        if (level <= 60) return settings.icons[2]
        return settings.icons[3]
    }

    function placePopup() {
        popup.place(volume, bar.edge, settings.popupGap, "right")
    }

    function togglePopup() {
        if (popup.visible)
            popup.close()
        else {
            audio.refreshApps()
            popup.devicesOpen = false
            popup.appsOpen = settings.appsExpanded
            placePopup()
            popup.open()
        }
    }

    implicitWidth: clusterExpanded ? Math.max(26, row.implicitWidth + 14) : 26
    implicitHeight: 25
    Behavior on implicitWidth { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }

    Component.onDestruction: popup.hide()

    AudioOutput { id: audio }

    Connections {
        target: volume.Window.window
        function onVisibleChanged() {
            if (!volume.Window.window?.visible) popup.hide()
        }
        function onXChanged() { if (popup.visible) volume.placePopup() }
        function onYChanged() { if (popup.visible) volume.placePopup() }
    }

    Connections {
        target: popup
        function onHeightChanged() { if (popup.visible) volume.placePopup() }
    }

    Rectangle {
        id: pill
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        height: 25
        radius: 4
        clip: true
        color: area.containsMouse ? volume.settings.hoverColor : (volume.clusterExpanded ? volume.settings.pillColor : "transparent")
        Behavior on color { ColorAnimation { duration: 100 } }

        // 方案 D：胶囊内按音量百分比淡色填充（圆角与外层胶囊对齐）
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 1
            width: volume.clusterExpanded ? parent.width - 12 : 16
            height: 2
            radius: 1
            color: Qt.alpha("#d3c6aa", 0.55)
            opacity: volume.clusterExpanded ? 0.55 : 1.0
            Behavior on opacity { NumberAnimation { duration: 140 } }

            Rectangle {
                anchors.left: parent.left
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                width: Math.round(parent.width * volume.fillRatio)
                radius: 1
                color: volume.isMuted ? "#7a8478" : "#a7c080"
                Behavior on width { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
            }
            
        }

        Row {
            id: row
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: -2
            spacing: volume.clusterExpanded ? 5 : 0

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: volume.icon(audio.volume, audio.muted)
                color: volume.fgColor
                font.family: volume.settings.iconFont.family
                font.weight: volume.settings.iconFont.weight
                font.variableAxes: volume.settings.iconFont.variableAxes
                font.pixelSize: volume.settings.iconSize
            }

            Label {
                anchors.verticalCenter: parent.verticalCenter
                visible: volume.clusterExpanded && text !== ""
                text: volume.text
                textFormat: Text.PlainText
                color: volume.fgColor
                font: volume.settings.font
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
                    volume.togglePopup()
                else
                    audio.toggleMute()
            }
            onWheel: wheel => {
                const delta = wheel.angleDelta.y || wheel.angleDelta.x
                if (delta !== 0)
                    audio.setVolume(audio.volume + ((delta > 0) !== volume.settings.invertWheel ? volume.settings.scrollStep : -volume.settings.scrollStep))
            }
        }
    }

    component IconButton: Item {
        id: button
        property string glyph
        property int iconSize: 14
        property font iconFont: volume.settings.popupIconFont
        property bool checked: false
        property string tip
        signal clicked

        implicitWidth: iconSize + 12
        implicitHeight: iconSize + 12
        opacity: enabled ? 1 : 0.4
        ToolTip.visible: false
        ToolTip.delay: 500
        ToolTip.text: tip

        Rectangle {
            anchors.fill: parent
            radius: 4
            color: btnArea.containsMouse ? volume.settings.popupHoverColor : button.checked ? volume.settings.popupSelectedColor : "transparent"
        }

        Text {
            anchors.centerIn: parent
            text: button.glyph
            color: volume.settings.popupTextColor
            opacity: button.checked || btnArea.containsMouse ? 1 : 0.6
            font.family: button.iconFont.family
            font.pixelSize: button.iconSize
        }

        MouseArea {
            id: btnArea
            anchors.fill: parent
            hoverEnabled: true
            onClicked: button.clicked()
        }
    }

    BackdropPopup {
        id: popup
        property real reveal: 0
        property bool devicesOpen: false
        property bool appsOpen: false
        title: "Volume"
        width: volume.settings.popupWidth
        height: popupContent.implicitHeight
        anchor: volume
        font: volume.settings.popupFont
        theme: volume.theme
        backdropItem: surface
        enter: NumberAnimation { target: popup; property: "reveal"; to: 1; duration: 150; easing.type: Easing.OutCubic }
        exit: NumberAnimation { target: popup; property: "reveal"; to: 0; duration: 110; easing.type: Easing.InCubic }
        onVisibleChanged: { if (!visible) reveal = 0 }

        Rectangle {
            id: surface
            anchors.fill: parent
            radius: volume.settings.popupRadius
            color: volume.settings.popupColor
            border.width: 1
            border.color: volume.settings.popupBorderColor
            palette.active.accent: volume.settings.accentColor
            palette.inactive.accent: volume.settings.accentColor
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
                    spacing: 2

                    Text {
                        Layout.fillWidth: true
                        text: audio.deviceName || "No output device"
                        textFormat: Text.PlainText
                        elide: Text.ElideRight
                        color: volume.settings.popupTextColor
                        font: volume.settings.popupTitleFont
                    }
                    IconButton {
                        visible: audio.devices.length > 1
                        glyph: popup.devicesOpen ? volume.settings.popupIcons.collapse : volume.settings.popupIcons.expand
                        iconSize: 12
                        checked: popup.devicesOpen
                        tip: "Output devices"
                        onClicked: popup.devicesOpen = !popup.devicesOpen
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.bottomMargin: 8
                    implicitHeight: 1
                    color: volume.settings.popupDividerColor
                }

                Column {
                    Layout.fillWidth: true
                    Layout.leftMargin: 8
                    Layout.rightMargin: 8
                    Layout.bottomMargin: 4
                    visible: popup.devicesOpen && audio.devices.length > 1
                    spacing: 2

                    Repeater {
                        model: audio.devices
                        delegate: Rectangle {
                            id: device
                            required property var modelData
                            width: parent.width
                            height: 34
                            radius: 4
                            color: modelData.current ? volume.settings.popupSelectedColor : deviceArea.containsMouse ? volume.settings.popupHoverColor : "transparent"

                            Text {
                                x: 10
                                anchors.verticalCenter: parent.verticalCenter
                                text: volume.settings.popupIcons.device
                                color: volume.settings.popupTextColor
                                opacity: device.modelData.current ? 1 : 0.75
                                font.family: volume.settings.popupIconFont.family
                                font.pixelSize: volume.settings.deviceIconSize
                            }
                            Text {
                                x: 36
                                width: parent.width - 72
                                anchors.verticalCenter: parent.verticalCenter
                                text: device.modelData.name
                                textFormat: Text.PlainText
                                elide: Text.ElideRight
                                color: device.modelData.current ? volume.settings.popupTextColor : volume.settings.popupSecondaryTextColor
                                font: volume.settings.popupFont
                            }
                            Text {
                                anchors.right: parent.right
                                anchors.rightMargin: 10
                                anchors.verticalCenter: parent.verticalCenter
                                visible: device.modelData.current
                                text: volume.settings.popupIcons.check
                                color: volume.settings.accentColor
                                font.family: volume.settings.popupIconFont.family
                                font.pixelSize: volume.settings.checkIconSize
                            }
                            MouseArea {
                                id: deviceArea
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    audio.setDevice(device.modelData.id)
                                    popup.devicesOpen = false
                                }
                            }
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    Layout.leftMargin: 10
                    Layout.rightMargin: 10
                    Layout.topMargin: 4
                    Layout.bottomMargin: 12
                    spacing: 4

                    IconButton {
                        glyph: volume.icon(audio.volume, audio.muted)
                        iconSize: 16
                        iconFont: volume.settings.iconFont
                        enabled: audio.available
                        tip: audio.muted ? "Unmute" : "Mute"
                        onClicked: audio.toggleMute()
                    }
                    Slider {
                        Layout.fillWidth: true
                        from: 0
                        to: 100
                        value: audio.volume
                        enabled: audio.available
                        onMoved: audio.setVolume(Math.round(value))
                    }
                    Text {
                        Layout.preferredWidth: 28
                        horizontalAlignment: Text.AlignRight
                        text: audio.volume
                        color: volume.settings.popupTextColor
                        font: volume.settings.popupFont
                    }
                    IconButton {
                        visible: volume.settings.showApps && audio.apps.length > 0
                        glyph: popup.appsOpen ? volume.settings.popupIcons.collapse : volume.settings.popupIcons.expand
                        iconSize: 12
                        checked: popup.appsOpen
                        tip: "App volumes"
                        onClicked: popup.appsOpen = !popup.appsOpen
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.leftMargin: 12
                    Layout.rightMargin: 12
                    Layout.bottomMargin: 12
                    visible: popup.appsOpen && volume.settings.showApps && audio.apps.length > 0
                    implicitHeight: apps.implicitHeight + 12
                    radius: 8
                    color: volume.settings.popupCardColor
                    border.width: 1
                    border.color: volume.settings.popupCardBorderColor

                    Column {
                        id: apps
                        x: 8
                        y: 6
                        width: parent.width - 22

                        Repeater {
                            model: audio.apps
                            delegate: RowLayout {
                                id: app
                                required property var modelData
                                width: apps.width
                                spacing: 8

                                Rectangle {
                                    Layout.preferredWidth: 36
                                    Layout.preferredHeight: 36
                                    radius: 6
                                    color: iconArea.containsMouse ? volume.settings.popupHoverColor : "transparent"

                                    Image {
                                        anchors.centerIn: parent
                                        width: 20
                                        height: 20
                                        source: app.modelData.icon
                                        sourceSize: Qt.size(40, 40)
                                        opacity: app.modelData.muted ? 0.5 : 1
                                        layer.enabled: app.modelData.muted
                                        layer.effect: MultiEffect { saturation: -1 }
                                    }
                                    MouseArea {
                                        id: iconArea
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: audio.setAppMuted(app.modelData.key, !app.modelData.muted)
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 0
                                    RowLayout {
                                        Layout.fillWidth: true
                                        Layout.topMargin: 6
                                        Text {
                                            Layout.fillWidth: true
                                            text: app.modelData.name
                                            textFormat: Text.PlainText
                                            elide: Text.ElideRight
                                            color: app.modelData.muted ? volume.settings.popupTertiaryTextColor : volume.settings.popupSecondaryTextColor
                                            font: volume.settings.popupSmallFont
                                        }
                                        Text {
                                            text: app.modelData.muted ? "Muted" : Math.round(appSlider.value)
                                            color: volume.settings.popupTertiaryTextColor
                                            font: volume.settings.popupSmallFont
                                        }
                                    }
                                    Slider {
                                        id: appSlider
                                        Layout.fillWidth: true
                                        Layout.leftMargin: -(leftPadding + handle.width / 2)
                                        Layout.rightMargin: -(rightPadding + handle.width / 2)
                                        from: 0
                                        to: 100
                                        value: app.modelData.volume
                                        opacity: app.modelData.muted ? 0.5 : 1
                                        onMoved: audio.setAppVolume(app.modelData.key, Math.round(value))
                                    }
                                }
                            }
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.leftMargin: 1
                    Layout.rightMargin: 1
                    Layout.bottomMargin: 1
                    implicitHeight: 40
                    bottomLeftRadius: volume.settings.popupRadius - 1
                    bottomRightRadius: volume.settings.popupRadius - 1
                    color: footerArea.containsMouse ? Qt.tint(volume.settings.popupSecondaryBackgroundColor, volume.settings.popupHoverColor) : volume.settings.popupSecondaryBackgroundColor

                    Rectangle {
                        width: parent.width
                        height: 1
                        color: volume.settings.popupDividerColor
                    }

                    Text {
                        anchors.left: parent.left
                        anchors.leftMargin: 15
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Sound settings"
                        color: footerArea.containsMouse ? volume.settings.popupTextColor : volume.settings.popupSecondaryTextColor
                        font: volume.settings.popupSmallFont
                    }

                    Text {
                        anchors.right: parent.right
                        anchors.rightMargin: 14
                        anchors.verticalCenter: parent.verticalCenter
                        text: volume.settings.popupIcons.open
                        color: volume.settings.popupTextColor
                        opacity: footerArea.containsMouse ? 1 : 0.75
                        font.family: volume.settings.popupIconFont.family
                        font.pixelSize: volume.settings.footerIconSize
                    }

                    MouseArea {
                        id: footerArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            Qt.openUrlExternally("ms-settings:sound")
                            popup.close()
                        }
                    }
                }
            }
        }
    }
}
