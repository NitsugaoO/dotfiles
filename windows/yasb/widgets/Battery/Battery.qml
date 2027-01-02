pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Shapes
import Yasb
import Yasb.Bar
import Yasb.Common
import Yasb.Themes

// Battery 胶囊组件（复刻 v2 Everforest 样式：仅图标按电量变色，保留原生 3.0 电量曲线弹窗）
Item {
    id: battery

    component PopupIcons: QtObject {
        property string energySaver
    }

    component Settings: QtObject {
        required property Theme theme

        property string label: "{percent}%"
        property string alternateLabel: "{percent}% | {time_remaining}"
        property int updateInterval: 5000
        property bool timeRemainingNatural: false
        property string timeRemainingUnlimited: "unlimited"
        property bool hideUnsupported: true
        property int criticalThreshold: 15
        property int lowThreshold: 30
        property int mediumThreshold: 60
        property int highThreshold: 90
        property list<string> batteryIcons: ["\uF244", "\uF243", "\uF242", "\uF241", "\uF240"]
        property string chargingIcon: "\uF0E7"
        property bool blinkCharging: false
        property int blinkInterval: 500
        property color pillColor: Qt.alpha("#d3c6aa", 0.06)
        property color hoverColor: Qt.alpha("#d3c6aa", 0.10)
        property color textColor: theme.colors.text
        property font font
        font.family: theme.bar.font.family
        font.pixelSize: 14
        font.weight: Font.DemiBold
        property int iconSize: theme.bar.iconFont.pixelSize
        property font iconFont
        iconFont.family: theme.bar.iconFont.family
        iconFont.weight: theme.bar.iconFont.weight
        iconFont.variableAxes: theme.bar.iconFont.variableAxes
        // 色阶：critical 红 / low 橙 / medium 黄 / high+full+charging 米白
        property color criticalColor: "#e67e80"
        property color lowColor: "#e69875"
        property color mediumColor: "#dbbc7f"
        property color highColor: "#d3c6aa"
        property color fullColor: "#d3c6aa"
        property color chargingColor: "#a7c080"
        property color blinkingColor: "#83c092"
        property int popupWidth: 400
        property bool countPluggedIn: false
        property int maxListHeight: 140
        property color onBatteryColor: theme.colors.accent
        property color pluggedInColor: theme.colors.success
        property color errorColor: theme.colors.critical
        property color activeColor: theme.colors.accent
        property color popupColor: theme.popup.background
        property color popupBorderColor: theme.popup.border
        property color popupTextColor: theme.colors.text
        property color popupSecondaryTextColor: theme.colors.textSecondary
        property color popupTertiaryTextColor: theme.colors.textTertiary
        property color popupDividerColor: theme.colors.divider
        property color popupHoverColor: theme.colors.hover
        property color popupSelectedColor: theme.colors.selected
        property real popupRadius: theme.popup.radius
        property real popupGap: theme.popup.gap
        property int popupOpenDuration: theme.popup.openDuration
        property int popupCloseDuration: theme.popup.closeDuration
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
        property font percentFont
        percentFont.family: theme.popup.font.family
        percentFont.pixelSize: 28
        percentFont.weight: 500
        property font stateFont
        stateFont.family: theme.popup.font.family
        stateFont.pixelSize: 18
        stateFont.weight: 600
        property font readingFont
        readingFont.family: theme.popup.font.family
        readingFont.pixelSize: 14
        readingFont.weight: 600
        readonly property PopupIcons popupIcons: PopupIcons {
            energySaver: "\uec0a"
        }
        property font popupIconFont
        popupIconFont.family: "Segoe Fluent Icons"
        property int popupIconSize: 16
    }

    required property BarBase bar
    readonly property Theme theme: bar.theme
    readonly property Settings settings: Settings {
        theme: battery.theme
    }

    property bool clusterExpanded: false
    readonly property bool isCritical: !info.charging && !pluggedIn && level === "critical"
    property bool showAlternate: false
    readonly property string edge: bar.edge
    readonly property var info: monitor.data
    readonly property real fillRatio: Math.max(0, Math.min(1, Number(info.percent ?? 0) / 100))
    readonly property color fillColor: Qt.alpha("#a7c080", 0.22)
    readonly property bool shown: monitor.available || !settings.hideUnsupported
    readonly property bool pluggedIn: info.charging || info.pluggedIn
    readonly property string level: {
        const percent = info.percent
        if (percent <= settings.criticalThreshold) return "critical"
        if (percent <= settings.lowThreshold) return "low"
        if (percent <= settings.mediumThreshold) return "medium"
        if (percent <= settings.highThreshold) return "high"
        return "full"
    }
    readonly property string status: info.charging ? "charging" : level
    readonly property color statusColor: ({
        critical: settings.criticalColor,
        low: settings.lowColor,
        medium: settings.mediumColor,
        high: settings.highColor,
        full: settings.fullColor,
        charging: settings.chargingColor
    })[status]
    readonly property string text: monitor.available ? format(showAlternate ? settings.alternateLabel : settings.label) : ""

    function fixed(value: var, digits: int): string {
        return value === null || value === undefined ? "N/A" : Number(value).toFixed(digits)
    }

    function timeRemaining(): string {
        if (info.timeUnlimited) return settings.timeRemainingUnlimited
        if (info.timeUnknown) return "unknown"
        return settings.timeRemainingNatural ? info.timeNatural : info.timeText
    }

    function format(template: string): string {
        if (template === "") return ""
        const values = {
            percent: String(info.percent),
            time_remaining: timeRemaining(),
            is_charging: info.charging ? "yes" : "no",
            power: info.rate === null || info.rate === undefined ? "N/A" : Math.abs(info.rate).toFixed(1),
            voltage: fixed(info.voltage, 2),
            capacity: fixed(info.capacity, 0),
            full_capacity: fixed(info.fullCapacity, 0),
            designed_capacity: fixed(info.designedCapacity, 0),
            temperature: fixed(info.temperature, 1),
            cycle_count: fixed(info.cycleCount, 0),
            health: fixed(info.health, 1),
            chemistry: info.chemistry || "N/A"
        }
        return template.replace(/\{(\w+)\}/g, (match, key) => values[key] ?? match)
    }

    function placePopup() {
        popup.place(battery, edge, settings.popupGap, "right")
    }

    function togglePopup() {
        if (popup.visible) {
            popup.close()
            return
        }
        PowerModes.refresh()
        placePopup()
        popup.open()
    }

    component PopupText: Text {
        textFormat: Text.PlainText
        elide: Text.ElideRight
        color: battery.settings.popupTextColor
        font: battery.settings.popupFont
    }

    component Glyph: Text {
        textFormat: Text.PlainText
        font.family: battery.settings.popupIconFont.family
    }

    component Choice: Rectangle {
        id: choice
        required property string text
        required property bool chosen
        signal clicked

        implicitWidth: choiceText.implicitWidth + 20
        implicitHeight: 26
        radius: 13
        color: chosen ? battery.settings.popupSelectedColor : choiceArea.containsMouse ? battery.settings.popupHoverColor : "transparent"

        PopupText {
            id: choiceText
            anchors.centerIn: parent
            text: choice.text
            color: choice.chosen ? battery.settings.popupTextColor : battery.settings.popupSecondaryTextColor
            font: battery.settings.popupSmallFont
        }

        MouseArea {
            id: choiceArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: choice.clicked()
        }
    }

    implicitWidth: shown ? (clusterExpanded ? Math.max(26, row.implicitWidth + 14) : 26) : 0
    implicitHeight: shown ? 25 : 0
    visible: shown
    Behavior on implicitWidth { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }

    Component.onDestruction: popup.hide()

    BatteryMonitor {
        id: monitor
        updateInterval: battery.settings.updateInterval
    }

    Connections {
        target: battery.Window.window
        function onVisibleChanged() {
            if (!battery.Window.window?.visible) popup.hide()
        }
        function onXChanged() { if (popup.visible) battery.placePopup() }
        function onYChanged() { if (popup.visible) battery.placePopup() }
    }

    Rectangle {
        id: pill
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        height: 25
        radius: 4
        clip: true
        color: area.containsMouse ? battery.settings.hoverColor : (battery.clusterExpanded ? battery.settings.pillColor : "transparent")
        Behavior on color { ColorAnimation { duration: 100 } }

        // 方案 D：胶囊内按电量百分比淡色填充（圆角与外层胶囊对齐）
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 1
            width: battery.clusterExpanded ? parent.width - 12 : 16
            height: 2
            radius: 1
            color: Qt.alpha("#d3c6aa", 0.55)
            opacity: battery.clusterExpanded ? 0.55 : 1.0
            Behavior on opacity { NumberAnimation { duration: 140 } }

            Rectangle {
                anchors.left: parent.left
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                width: Math.round(parent.width * battery.fillRatio)
                radius: 1
                color: battery.isCritical ? battery.settings.criticalColor : "#a7c080"
                Behavior on width { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
            }
            
        }

        Row {
            id: row
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: -2
            spacing: battery.clusterExpanded ? 5 : 0

            Text {
                id: icon
                anchors.verticalCenter: parent.verticalCenter
                visible: monitor.available
                text: {
                    if (battery.info.charging || battery.pluggedIn)
                        return battery.settings.chargingIcon
                    const icons = battery.settings.batteryIcons
                    return icons[Math.max(0, Math.min(icons.length - 1, Math.round(battery.info.percent / 100 * (icons.length - 1))))]
                }
                textFormat: Text.PlainText
                font.family: battery.settings.iconFont.family
                font.weight: battery.settings.iconFont.weight
                font.variableAxes: battery.settings.iconFont.variableAxes
                font.pixelSize: battery.settings.iconSize
                color: battery.clusterExpanded ? battery.statusColor : (battery.isCritical ? battery.settings.criticalColor : "#d3c6aa")
            }

            Label {
                anchors.verticalCenter: parent.verticalCenter
                visible: battery.clusterExpanded && text !== ""
                text: battery.text
                textFormat: Text.PlainText
                color: battery.settings.textColor
                font: battery.settings.font
            }
        }

        MouseArea {
            id: area
            anchors.fill: parent
            hoverEnabled: true
            enabled: monitor.available
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: Qt.PointingHandCursor
            onClicked: mouse => {
                if (mouse.button === Qt.LeftButton)
                    battery.togglePopup()
                else
                    battery.showAlternate = !battery.showAlternate
            }
        }
    }

    BackdropPopup {
        id: popup
        property real reveal: 0
        property bool countPluggedIn: battery.settings.countPluggedIn
        readonly property string powerState: battery.info.charging ? qsTr("Charging")
            : battery.pluggedIn ? qsTr("Plugged in") : qsTr("On battery")
        readonly property string powerDetail: {
            if (battery.info.charging) return ""
            if (battery.pluggedIn) return battery.info.percent === 100 ? qsTr("Fully charged") : qsTr("Not charging")
            const left = battery.info.timeRemaining
            if (left < 0) return qsTr("Estimating the time left")
            const minutes = Math.floor(left % 3600 / 60)
            return left < 3600 ? qsTr("%1 min left").arg(minutes)
                : qsTr("%1 h %2 min left").arg(Math.floor(left / 3600)).arg(minutes)
        }
        readonly property color chargeColor: battery.pluggedIn ? battery.settings.pluggedInColor
            : battery.level === "low" || battery.level === "critical" ? battery.statusColor : battery.settings.onBatteryColor
        readonly property var readings: [
            [qsTr("Power"), battery.info.rate == null ? null : Math.abs(battery.info.rate), 1, " W"],
            [qsTr("Capacity"), battery.info.fullCapacity == null ? null : battery.info.fullCapacity / 1000, 1, " Wh"],
            [qsTr("Health"), battery.info.health, 0, "%"],
            [qsTr("Temp."), battery.info.temperature, 0, "°C"],
            [qsTr("Cycles"), battery.info.cycleCount, 0, ""]
        ].filter(([, value]) => Number.isFinite(value)).map(([name, value, digits, unit]) => [name, value.toFixed(digits) + unit])

        objectName: "popup"
        title: qsTr("Battery")
        width: battery.settings.popupWidth
        height: Math.min(popupContent.implicitHeight, battery.Screen.desktopAvailableHeight - 40)
        anchor: battery
        font: battery.settings.popupFont
        theme: battery.theme
        backdropItem: surface
        enter: NumberAnimation { target: popup; property: "reveal"; to: 1; duration: 150; easing.type: Easing.OutCubic }
        exit: NumberAnimation { target: popup; property: "reveal"; to: 0; duration: 110; easing.type: Easing.InCubic }
        onVisibleChanged: { if (!visible) reveal = 0 }
        onHeightChanged: { if (visible) battery.placePopup() }

        Rectangle {
            id: surface
            anchors.fill: parent
            radius: battery.settings.popupRadius
            color: battery.settings.popupColor
            border.width: 1
            border.color: battery.settings.popupBorderColor
            opacity: popup.reveal
            scale: 0.90 + popup.reveal * 0.10
            transformOrigin: Item.TopRight

            ColumnLayout {
                id: popupContent
                anchors.fill: parent
                spacing: 0

                RowLayout {
                    Layout.fillWidth: true
                    Layout.leftMargin: 16
                    Layout.rightMargin: 10
                    Layout.topMargin: 12
                    Layout.bottomMargin: 12
                    spacing: 8

                    PopupText {
                        Layout.fillWidth: true
                        text: qsTr("Battery")
                        font: battery.settings.popupTitleFont
                    }

                    Glyph {
                        text: battery.settings.popupIcons.energySaver
                        color: EnergySaver.active ? battery.settings.activeColor : battery.settings.popupSecondaryTextColor
                        font.pixelSize: battery.settings.popupIconSize
                    }

                    PopupText {
                        text: qsTr("Energy saver")
                        font: battery.settings.popupSmallFont
                    }

                    Switch {
                        checkable: false
                        checked: EnergySaver.active
                        onClicked: EnergySaver.setActive(!EnergySaver.active)
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 1
                    color: battery.settings.popupDividerColor
                }

                GridLayout {
                    id: summaryGrid
                    readonly property bool beside: popup.readings.length > 0 && popup.readings.length <= 3
                    Layout.fillWidth: true
                    Layout.leftMargin: 16
                    Layout.rightMargin: 16
                    Layout.topMargin: 14
                    columnSpacing: 18
                    rowSpacing: 12
                    columns: 2

                    Rectangle {
                        id: ringTrack
                        Layout.row: 0
                        Layout.column: 0
                        Layout.rowSpan: summaryGrid.beside ? 2 : 1
                        implicitWidth: 100
                        implicitHeight: 100
                        radius: width / 2
                        color: "transparent"
                        border.width: 7
                        border.color: battery.settings.popupDividerColor

                        Shape {
                            anchors.fill: parent
                            visible: battery.info.percent > 0
                            preferredRendererType: Shape.CurveRenderer
                            ShapePath {
                                strokeColor: popup.chargeColor
                                strokeWidth: ringTrack.border.width
                                capStyle: ShapePath.RoundCap
                                fillColor: "transparent"
                                PathAngleArc {
                                    centerX: ringTrack.radius
                                    centerY: ringTrack.radius
                                    radiusX: ringTrack.radius - ringTrack.border.width / 2
                                    radiusY: radiusX
                                    startAngle: -90
                                    sweepAngle: battery.info.percent * 3.6
                                }
                            }
                        }

                        PopupText {
                            anchors.centerIn: parent
                            text: `${battery.info.percent}%`
                            font: battery.settings.percentFont
                        }
                    }

                    ColumnLayout {
                        Layout.row: 0
                        Layout.column: 1
                        Layout.alignment: summaryGrid.beside ? Qt.AlignBottom : Qt.AlignVCenter
                        Layout.fillWidth: true
                        spacing: 1

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8
                            PopupText {
                                Layout.fillWidth: true
                                text: popup.powerState
                                font: battery.settings.stateFont
                            }
                        }

                        PopupText {
                            Layout.fillWidth: true
                            visible: text !== ""
                            text: popup.powerDetail
                            color: battery.settings.popupSecondaryTextColor
                            font: battery.settings.popupFont
                        }
                    }

                    RowLayout {
                        Layout.row: 1
                        Layout.column: summaryGrid.beside ? 1 : 0
                        Layout.columnSpan: summaryGrid.beside ? 1 : 2
                        Layout.alignment: Qt.AlignTop
                        Layout.fillWidth: true
                        visible: popup.readings.length > 0
                        spacing: 4
                        uniformCellSizes: true

                        Repeater {
                            model: popup.readings
                            delegate: ColumnLayout {
                                id: reading
                                required property var modelData
                                Layout.fillWidth: true
                                spacing: 1
                                PopupText {
                                    Layout.fillWidth: true
                                    horizontalAlignment: summaryGrid.beside ? Text.AlignLeft : Text.AlignHCenter
                                    text: reading.modelData[0]
                                    color: battery.settings.popupSecondaryTextColor
                                    font: battery.settings.popupSmallFont
                                }
                                PopupText {
                                    Layout.fillWidth: true
                                    horizontalAlignment: summaryGrid.beside ? Text.AlignLeft : Text.AlignHCenter
                                    text: reading.modelData[1]
                                    font: battery.settings.readingFont
                                }
                            }
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.topMargin: 12
                    implicitHeight: 1
                    color: battery.settings.popupDividerColor
                }

                Loader {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.topMargin: 6
                    active: popup.visible
                    sourceComponent: historyPart
                }
            }
        }
    }

    Component {
        id: historyPart
        ColumnLayout {
            spacing: 0
            BatteryHistory {
                id: history
                hours: 24
                includePluggedIn: popup.countPluggedIn
            }
            LoadingLine {
                Layout.fillWidth: true
                running: history.loading
                color: battery.settings.activeColor
                trackColor: battery.settings.popupDividerColor
            }
            RowLayout {
                Layout.fillWidth: true
                Layout.leftMargin: 16
                Layout.rightMargin: 16
                Layout.topMargin: 8
                Layout.bottomMargin: 8
                spacing: 4
                PopupText {
                    Layout.fillWidth: true
                    text: qsTr("Energy use by app")
                    font: battery.settings.readingFont
                }
                Choice {
                    text: qsTr("On battery")
                    chosen: !popup.countPluggedIn
                    onClicked: popup.countPluggedIn = false
                }
                Choice {
                    text: qsTr("All")
                    chosen: popup.countPluggedIn
                    onClicked: popup.countPluggedIn = true
                }
            }
            ListView {
                id: apps
                Layout.fillWidth: true
                Layout.preferredHeight: battery.settings.maxListHeight
                Layout.bottomMargin: 10
                clip: true
                model: history.apps
                boundsBehavior: Flickable.StopAtBounds
                ScrollBar.vertical: ScrollBar {}
                PopupText {
                    anchors.centerIn: parent
                    visible: apps.count === 0
                    text: history.loading ? qsTr("Reading...") : (history.error || qsTr("No data"))
                    color: history.error ? battery.settings.errorColor : battery.settings.popupTertiaryTextColor
                    font: battery.settings.popupSmallFont
                }
                delegate: Item {
                    id: app
                    required property var modelData
                    width: ListView.view.width
                    height: 28
                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 16
                        anchors.rightMargin: 16
                        spacing: 10
                        Image {
                            Layout.preferredWidth: 16
                            Layout.preferredHeight: 16
                            source: app.modelData.icon.replace(/\/\d+$/, `/${history.iconRevision}`)
                            sourceSize: Qt.size(16, 16)
                        }
                        PopupText {
                            Layout.fillWidth: true
                            text: app.modelData.name
                        }
                        Rectangle {
                            Layout.preferredWidth: 96
                            implicitHeight: 4
                            radius: 2
                            color: battery.settings.popupDividerColor
                            Rectangle {
                                width: parent.width * app.modelData.percent / 100
                                height: parent.height
                                radius: parent.radius
                                color: battery.settings.activeColor
                            }
                        }
                        PopupText {
                            Layout.preferredWidth: 46
                            horizontalAlignment: Text.AlignRight
                            text: `${app.modelData.percent.toFixed(1)}%`
                            color: battery.settings.popupSecondaryTextColor
                            font: battery.settings.popupSmallFont
                        }
                    }
                }
            }
        }
    }
}
