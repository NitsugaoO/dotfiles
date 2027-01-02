pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Yasb
import Yasb.Bar
import Yasb.Common
import Yasb.Themes

// OBS 胶囊组件（基于 YASB 3 原生 ObsStudio 服务）
// 视觉复刻 v2：OBS 未运行隐藏；空闲时灰色 IDLE（左键直接开始录制）；
// 录制中红底 REC/PAUSE 计时（左键暂停/恢复，右键停止录制，中键开控制弹窗）
Item {
    id: obs

    component Settings: QtObject {
        required property Theme theme

        property string host: "localhost"
        property int port: 4455
        // 从 ~/.config/obs-studio 读密码不便直接在 QML 写死，从 .env 的 OBS_PASSWORD 读取；
        // 若未设 .env，也可在下方改或直接用 scripts/obs_status.py。
        property string password: Environment.value("OBS_PASSWORD")
        property int popupWidth: 324
        property color liveColor: "#e67e80"
        property color pausedColor: "#dbbc7f"
        property color idleTextColor: "#859289"
        property color idlePillColor: Qt.alpha("#d3c6aa", 0.06)
        property color idleHoverColor: Qt.alpha("#d3c6aa", 0.10)
        property color recPillColor: Qt.alpha("#e67e80", 0.14)
        property color recHoverColor: Qt.alpha("#e67e80", 0.24)
        property font font
        font.family: theme.bar.font.family
        font.pixelSize: 14
        font.weight: Font.DemiBold
        property color popupColor: theme.popup.background
        property color popupBorderColor: theme.popup.border
        property color popupTextColor: theme.colors.text
        property color popupSecondaryTextColor: theme.colors.textSecondary
        property color popupDividerColor: theme.colors.divider
        property color popupCardColor: theme.colors.card
        property color popupCardBorderColor: theme.colors.cardBorder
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
        popupTitleFont.weight: 600
    }

    required property BarBase bar
    readonly property Theme theme: bar.theme
    readonly property Settings settings: Settings {
        theme: obs.theme
    }

    readonly property bool connected: studio.connected
    readonly property bool recording: studio.recording.active
    readonly property bool paused: studio.recording.paused

    function clock(ms: real): string {
        const seconds = Math.floor(ms / 1000)
        const hours = Math.floor(seconds / 3600)
        const pad = value => String(value).padStart(2, "0")
        const minutes = pad(Math.floor(seconds / 60) % 60)
        return hours > 0 ? `${hours}:${minutes}:${pad(seconds % 60)}` : `${minutes}:${pad(seconds % 60)}`
    }

    function togglePopup() {
        if (popup.visible) {
            popup.close()
            return
        }
        studio.refresh()
        popup.place(obs, bar.edge, settings.popupGap, "right")
        popup.open()
    }

    readonly property bool shown: connected
    implicitWidth: connected ? lbl.implicitWidth + 16 : 0
    implicitHeight: connected ? 25 : 0
    visible: connected

    Component.onDestruction: popup.hide()

    ObsStudio {
        id: studio
        host: obs.settings.host
        port: obs.settings.port
        password: obs.settings.password
    }

    Rectangle {
        id: pill
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        height: 25
        radius: 4
        color: obs.recording
            ? (area.containsMouse ? obs.settings.recHoverColor : obs.settings.recPillColor)
            : (area.containsMouse ? obs.settings.idleHoverColor : obs.settings.idlePillColor)
        Behavior on color { ColorAnimation { duration: 100 } }

        Label {
            id: lbl
            anchors.centerIn: parent
            text: {
                if (!obs.recording) return "IDLE"
                return `${obs.paused ? "PAUSE" : "REC"} ${obs.clock(studio.recording.duration)}`
            }
            textFormat: Text.PlainText
            color: obs.recording ? (obs.paused ? obs.settings.pausedColor : obs.settings.liveColor) : obs.settings.idleTextColor
            font.family: obs.settings.font.family
            font.pixelSize: obs.settings.font.pixelSize
            font.weight: obs.recording ? Font.Bold : Font.DemiBold
            font.letterSpacing: 0.3
        }

        MouseArea {
            id: area
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
            cursorShape: Qt.PointingHandCursor
            onClicked: mouse => {
                if (mouse.button === Qt.LeftButton) {
                    if (obs.recording)
                        studio.toggleRecordPause()
                    else
                        studio.toggleRecord()
                } else if (mouse.button === Qt.RightButton) {
                    if (obs.recording)
                        studio.toggleRecord()
                    else
                        obs.togglePopup()
                } else {
                    obs.togglePopup()
                }
            }
        }
    }

    ToolTip {
        popupType: Popup.Window
        visible: false
        delay: 400
        text: !obs.recording ? "左键开始录制 · 右键打开控制面板" : "左键暂停/恢复 · 右键停止录制 · 中键面板"
        x: (obs.width - implicitWidth) / 2
        y: obs.height + 6
    }

    BackdropPopup {
        id: popup
        property real reveal: 0
        title: "OBS Studio"
        width: obs.settings.popupWidth
        height: content.implicitHeight
        anchor: obs
        font: obs.settings.popupFont
        theme: obs.theme
        backdropItem: surface
        enter: NumberAnimation { target: popup; property: "reveal"; to: 1; duration: 150; easing.type: Easing.OutCubic }
        exit: NumberAnimation { target: popup; property: "reveal"; to: 0; duration: 110; easing.type: Easing.InCubic }
        onVisibleChanged: { if (!visible) reveal = 0 }

        Rectangle {
            id: surface
            anchors.fill: parent
            radius: obs.settings.popupRadius
            color: obs.settings.popupColor
            border.width: 1
            border.color: obs.settings.popupBorderColor
            opacity: popup.reveal
            scale: 0.90 + popup.reveal * 0.10
            transformOrigin: Item.TopRight

            ColumnLayout {
                id: content
                width: parent.width
                spacing: 0

                RowLayout {
                    Layout.fillWidth: true
                    Layout.margins: 14
                    Text {
                        Layout.fillWidth: true
                        text: "OBS Studio"
                        color: obs.settings.popupTextColor
                        font: obs.settings.popupTitleFont
                    }
                    Text {
                        text: studio.scene
                        color: obs.settings.popupSecondaryTextColor
                        font: obs.settings.popupSmallFont
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 1
                    color: obs.settings.popupDividerColor
                }

                RowLayout {
                    Layout.fillWidth: true
                    Layout.margins: 14
                    spacing: 8

                    Text {
                        Layout.fillWidth: true
                        text: obs.recording ? `${obs.paused ? "已暂停" : "录制中"} · ${obs.clock(studio.recording.duration)}` : "未录制"
                        color: obs.recording ? obs.settings.liveColor : obs.settings.popupTextColor
                        font: obs.settings.popupFont
                    }

                    Button {
                        visible: obs.recording
                        text: obs.paused ? "继续" : "暂停"
                        onClicked: studio.toggleRecordPause()
                    }

                    Button {
                        text: obs.recording ? "停止" : "开始"
                        highlighted: obs.recording
                        onClicked: studio.toggleRecord()
                    }
                }
            }
        }
    }
}
