pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import QtQuick.Layouts
import Yasb
import Yasb.Bar
import Yasb.Common
import Yasb.Themes

// Notifications 胶囊组件（保留 YASB 3 原生分组通知弹窗 + Everforest 胶囊外观）
Item {
    id: notifications

    component PopupIcons: QtObject {
        property string doNotDisturb
        property string clearAll
        property string dismiss
        property string empty
        property string open
    }

    component Settings: QtObject {
        required property Theme theme

        property bool hideEmpty: false
        property int popupWidth: 364
        property int popupHeight: 544
        property string icon: "\uea8f"
        property string doNotDisturbIcon: "\ue7ed"
        property int iconSize: 15
        property color pillColor: "transparent"
        property color hoverColor: Qt.alpha("#d3c6aa", 0.10)
        property color textColor: theme.colors.text
        property font iconFont
        iconFont.family: "Segoe Fluent Icons"
        property color badgeColor: "#a7c080"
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
            doNotDisturb: "\ue7ed"
            clearAll: "\ue74d"
            dismiss: "\ue711"
            empty: "\uea8f"
            open: "\ue76c"
        }
        property font popupIconFont
        popupIconFont.family: "Segoe Fluent Icons"
        property int emptyIconSize: 28
        property int footerIconSize: 10
        property font appNameFont
        appNameFont.family: theme.popup.font.family
        appNameFont.pixelSize: 12
        appNameFont.weight: 600
        property font notificationTitleFont
        notificationTitleFont.family: theme.popup.font.family
        notificationTitleFont.pixelSize: 13
        notificationTitleFont.weight: 600
        property font timeFont
        timeFont.family: theme.popup.font.family
        timeFont.pixelSize: 11
        property font attributionFont
        attributionFont.family: theme.popup.font.family
        attributionFont.pixelSize: 11
        property int popupOpenDuration: theme.popup.openDuration
        property int popupCloseDuration: theme.popup.closeDuration
        property color popupSecondaryTextColor: theme.colors.textSecondary
        property color popupTextColor: theme.colors.text
        property color popupSecondaryBackgroundColor: theme.colors.backgroundSecondary
        property color popupDividerColor: theme.colors.divider
        property color popupHoverColor: theme.colors.hover
        property color popupCardColor: theme.colors.card
        property color popupCardBorderColor: theme.colors.cardBorder
    }

    required property BarBase bar
    readonly property Theme theme: bar.theme
    readonly property Settings settings: Settings {
        theme: notifications.theme
    }

    readonly property string edge: bar.edge
    property real now: Date.now()
    readonly property var groups: {
        const groups = []
        const byApp = new Map()
        for (const item of center.notifications) {
            const key = `${item.appId}|${item.appName}`
            let group = byApp.get(key)
            if (!group) {
                group = { appId: item.appId, appName: item.appName, icon: item.icon, items: [] }
                byApp.set(key, group)
                groups.push(group)
            }
            group.items.push(item)
        }
        return groups
    }

    function age(time: real): string {
        const seconds = Math.max(0, (now - time) / 1000)
        if (seconds < 60) return "now"
        if (seconds < 3600) return `${Math.floor(seconds / 60)}m`
        if (seconds < 86400) return `${Math.floor(seconds / 3600)}h`
        return `${Math.floor(seconds / 86400)}d`
    }

    function placePopup() {
        popup.place(notifications, edge, settings.popupGap, "center")
    }

    function togglePopup() {
        if (popup.visible)
            popup.close()
        else {
            now = Date.now()
            center.refresh()
            placePopup()
            popup.open()
        }
    }

    readonly property bool shown: !settings.hideEmpty || center.notifications.length > 0

    implicitWidth: shown ? 28 : 0
    implicitHeight: shown ? 25 : 0
    visible: shown

    Component.onDestruction: popup.hide()

    NotificationCenter { id: center }

    Connections {
        target: notifications.Window.window
        function onVisibleChanged() {
            if (!notifications.Window.window?.visible) popup.hide()
        }
        function onXChanged() { if (popup.visible) notifications.placePopup() }
        function onYChanged() { if (popup.visible) notifications.placePopup() }
    }

    Connections {
        target: popup
        function onHeightChanged() { if (popup.visible) notifications.placePopup() }
    }

    Timer {
        interval: 30000
        repeat: true
        running: popup.visible
        onTriggered: notifications.now = Date.now()
    }

    Rectangle {
        id: pill
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        height: 25
        radius: 4
        color: area.containsMouse ? notifications.settings.hoverColor : notifications.settings.pillColor
        Behavior on color { ColorAnimation { duration: 100 } }

        // 呼吸点群（方案 1）：无通知时 1 颗极淡灰点（静默入口）；
        // 有通知时显示 1~3 颗常亮鼠尾草绿圆点；仅新通知到来时闪烁 3 次后静止。
        Row {
            id: dots
            anchors.centerIn: parent
            spacing: 4

            property int lastCount: 0
            readonly property int count: center.notifications.length
            readonly property int shownDots: count === 0 ? 1 : Math.min(3, count)

            onCountChanged: {
                if (count > lastCount && !center.doNotDisturb)
                    newNotifPulse.restart()
                lastCount = count
            }

            SequentialAnimation {
                id: newNotifPulse
                loops: 3
                NumberAnimation { target: dots; property: "opacity"; to: 0.30; duration: 360; easing.type: Easing.InOutSine }
                NumberAnimation { target: dots; property: "opacity"; to: 1.00; duration: 360; easing.type: Easing.InOutSine }
                onStopped: dots.opacity = 1.0
            }

            Repeater {
                model: dots.shownDots

                Rectangle {
                    id: dot
                    required property int index
                    readonly property bool hasNotif: dots.count > 0
                    width: hasNotif ? 5 : 4
                    height: width
                    radius: width / 2
                    anchors.verticalCenter: parent.verticalCenter
                    color: hasNotif
                        ? (center.doNotDisturb ? "transparent" : notifications.settings.badgeColor)
                        : Qt.alpha("#7a8478", 0.55)
                    border.width: hasNotif && center.doNotDisturb ? 1.2 : 0
                    border.color: "#7a8478"
                }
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
                    notifications.togglePopup()
                else
                    center.openNotificationCenter()
            }
        }
    }

    component IconButton: Item {
        id: button
        property string glyph
        property int iconSize: 14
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
            color: btnArea.containsMouse ? notifications.settings.popupHoverColor : button.checked ? Qt.alpha("#d3c6aa", 0.10) : "transparent"
        }

        Text {
            anchors.centerIn: parent
            text: button.glyph
            color: notifications.settings.popupTextColor
            opacity: button.checked || btnArea.containsMouse ? 1 : 0.6
            font.family: notifications.settings.popupIconFont.family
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
        readonly property real listHeight: notifications.groups.length > 0
            ? Math.min(column.implicitHeight, notifications.settings.popupHeight - header.implicitHeight - footer.implicitHeight - 28) : 120
        title: "Notifications"
        width: notifications.settings.popupWidth
        height: popupContent.implicitHeight
        anchor: notifications
        font: notifications.settings.popupFont
        theme: notifications.theme
        backdropItem: surface
        enter: NumberAnimation { target: popup; property: "reveal"; to: 1; duration: 150; easing.type: Easing.OutCubic }
        exit: NumberAnimation { target: popup; property: "reveal"; to: 0; duration: 110; easing.type: Easing.InCubic }
        onVisibleChanged: { if (!visible) reveal = 0 }

        Rectangle {
            id: surface
            anchors.fill: parent
            radius: notifications.settings.popupRadius
            color: notifications.settings.popupColor
            border.width: 1
            border.color: notifications.settings.popupBorderColor
            opacity: popup.reveal
            scale: 0.90 + popup.reveal * 0.10
            transformOrigin: Item.Top

            ColumnLayout {
                id: popupContent
                width: parent.width
                spacing: 0

                RowLayout {
                    id: header
                    Layout.fillWidth: true
                    Layout.leftMargin: 16
                    Layout.rightMargin: 10
                    Layout.topMargin: 12
                    Layout.bottomMargin: 10
                    spacing: 2

                    Text {
                        Layout.fillWidth: true
                        text: "Notifications"
                        color: notifications.settings.popupTextColor
                        font: notifications.settings.popupTitleFont
                    }
                    IconButton {
                        visible: center.doNotDisturbAvailable
                        glyph: notifications.settings.popupIcons.doNotDisturb
                        checked: center.doNotDisturb
                        tip: center.doNotDisturb ? "Do not disturb is on" : "Do not disturb"
                        onClicked: center.setDoNotDisturb(!center.doNotDisturb)
                    }
                    IconButton {
                        glyph: notifications.settings.popupIcons.clearAll
                        enabled: center.notifications.length > 0
                        tip: "Clear all"
                        onClicked: center.clearAll()
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.bottomMargin: 8
                    implicitHeight: 1
                    color: notifications.settings.popupDividerColor
                }

                Item {
                    Layout.fillWidth: true
                    Layout.leftMargin: 8
                    Layout.rightMargin: 8
                    Layout.preferredHeight: popup.listHeight

                    Column {
                        anchors.centerIn: parent
                        width: parent.width - 32
                        spacing: 10
                        visible: notifications.groups.length === 0
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: notifications.settings.popupIcons.empty
                            color: notifications.settings.popupSecondaryTextColor
                            font.family: notifications.settings.popupIconFont.family
                            font.pixelSize: notifications.settings.emptyIconSize
                        }
                        Text {
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            wrapMode: Text.WordWrap
                            text: center.allowed ? "No new notifications"
                                : "Notification access is turned off in Windows privacy settings"
                            color: notifications.settings.popupSecondaryTextColor
                            font: notifications.settings.popupFont
                        }
                    }

                    Flickable {
                        id: list
                        anchors.fill: parent
                        visible: notifications.groups.length > 0
                        contentHeight: column.implicitHeight
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds
                        ScrollBar.vertical: ScrollBar {}

                        Column {
                            id: column
                            width: list.width
                            spacing: 14

                            Repeater {
                                model: notifications.groups
                                delegate: Column {
                                    id: group
                                    required property var modelData
                                    width: column.width
                                    spacing: 6

                                    RowLayout {
                                        width: parent.width
                                        spacing: 8
                                        Image {
                                            Layout.leftMargin: 4
                                            Layout.preferredWidth: 16
                                            Layout.preferredHeight: 16
                                            visible: group.modelData.icon !== ""
                                            source: group.modelData.icon
                                            sourceSize: Qt.size(16, 16)
                                        }
                                        Text {
                                            Layout.fillWidth: true
                                            text: group.modelData.appName
                                            textFormat: Text.PlainText
                                            color: notifications.settings.popupSecondaryTextColor
                                            font: notifications.settings.appNameFont
                                            elide: Text.ElideRight
                                        }
                                        IconButton {
                                            visible: group.modelData.appId !== ""
                                            glyph: notifications.settings.popupIcons.dismiss
                                            iconSize: 10
                                            tip: `Clear ${group.modelData.appName}`
                                            onClicked: center.clearApp(group.modelData.appId)
                                        }
                                    }

                                    Repeater {
                                        model: group.modelData.items
                                        delegate: Rectangle {
                                            id: card
                                            required property var modelData
                                            width: group.width
                                            height: body.implicitHeight + 20
                                            radius: 8
                                            color: hover.hovered ? Qt.tint(notifications.settings.popupCardColor, notifications.settings.popupHoverColor) : notifications.settings.popupCardColor
                                            border.width: 1
                                            border.color: notifications.settings.popupCardBorderColor

                                            HoverHandler { id: hover }
                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    center.activate(card.modelData.id)
                                                    popup.close()
                                                }
                                            }

                                            ColumnLayout {
                                                id: body
                                                x: 10
                                                y: 10
                                                width: parent.width - 20
                                                spacing: 8

                                                Image {
                                                    Layout.fillWidth: true
                                                    Layout.preferredHeight: Math.round(width / 2)
                                                    visible: card.modelData.hero !== ""
                                                    source: card.modelData.hero
                                                    sourceSize.width: width * 2
                                                    fillMode: Image.PreserveAspectCrop
                                                    asynchronous: true
                                                    clip: true
                                                }

                                                RowLayout {
                                                    Layout.fillWidth: true
                                                    spacing: 10

                                                    Item {
                                                        Layout.preferredWidth: 36
                                                        Layout.preferredHeight: 36
                                                        Layout.alignment: Qt.AlignTop
                                                        visible: card.modelData.logo !== ""
                                                        Image {
                                                            id: logo
                                                            anchors.fill: parent
                                                            visible: !card.modelData.logoCircle
                                                            source: card.modelData.logo
                                                            sourceSize: Qt.size(72, 72)
                                                            fillMode: Image.PreserveAspectCrop
                                                            asynchronous: true
                                                        }
                                                        MultiEffect {
                                                            anchors.fill: parent
                                                            visible: card.modelData.logoCircle
                                                            source: logo
                                                            maskEnabled: true
                                                            maskSource: circle
                                                        }
                                                        Rectangle {
                                                            id: circle
                                                            anchors.fill: parent
                                                            radius: width / 2
                                                            visible: false
                                                            layer.enabled: true
                                                        }
                                                    }

                                                    ColumnLayout {
                                                        Layout.fillWidth: true
                                                        spacing: 2
                                                        RowLayout {
                                                            Layout.fillWidth: true
                                                            spacing: 6
                                                            Text {
                                                                Layout.fillWidth: true
                                                                text: card.modelData.title
                                                                textFormat: Text.PlainText
                                                                color: notifications.settings.popupTextColor
                                                                font: notifications.settings.notificationTitleFont
                                                                elide: Text.ElideRight
                                                            }
                                                            Item {
                                                                Layout.preferredWidth: 24
                                                                Layout.preferredHeight: 20
                                                                Text {
                                                                    anchors.right: parent.right
                                                                    anchors.verticalCenter: parent.verticalCenter
                                                                    visible: !hover.hovered
                                                                    text: notifications.age(card.modelData.time)
                                                                    color: notifications.settings.popupSecondaryTextColor
                                                                    font: notifications.settings.timeFont
                                                                }
                                                                IconButton {
                                                                    anchors.centerIn: parent
                                                                    implicitWidth: 22
                                                                    implicitHeight: 22
                                                                    visible: hover.hovered
                                                                    glyph: notifications.settings.popupIcons.dismiss
                                                                    iconSize: 10
                                                                    onClicked: center.dismiss(card.modelData.id)
                                                                }
                                                            }
                                                        }
                                                        Text {
                                                            Layout.fillWidth: true
                                                            visible: text !== ""
                                                            text: card.modelData.body
                                                            textFormat: Text.PlainText
                                                            color: notifications.settings.popupSecondaryTextColor
                                                            font: notifications.settings.popupSmallFont
                                                            wrapMode: Text.Wrap
                                                            maximumLineCount: 4
                                                            elide: Text.ElideRight
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                Rectangle {
                    id: footer
                    Layout.fillWidth: true
                    Layout.topMargin: 8
                    Layout.leftMargin: 1
                    Layout.rightMargin: 1
                    Layout.bottomMargin: 1
                    implicitHeight: 40
                    bottomLeftRadius: notifications.settings.popupRadius - 1
                    bottomRightRadius: notifications.settings.popupRadius - 1
                    color: footerArea.containsMouse ? Qt.tint(notifications.settings.popupSecondaryBackgroundColor, notifications.settings.popupHoverColor) : notifications.settings.popupSecondaryBackgroundColor

                    Rectangle {
                        width: parent.width
                        height: 1
                        color: notifications.settings.popupDividerColor
                    }

                    Text {
                        anchors.left: parent.left
                        anchors.leftMargin: 15
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Open Notification Center"
                        color: footerArea.containsMouse ? notifications.settings.popupTextColor : notifications.settings.popupSecondaryTextColor
                        font: notifications.settings.popupSmallFont
                    }

                    Text {
                        anchors.right: parent.right
                        anchors.rightMargin: 14
                        anchors.verticalCenter: parent.verticalCenter
                        text: notifications.settings.popupIcons.open
                        color: notifications.settings.popupTextColor
                        opacity: footerArea.containsMouse ? 1 : 0.75
                        font.family: notifications.settings.popupIconFont.family
                        font.pixelSize: notifications.settings.footerIconSize
                    }

                    MouseArea {
                        id: footerArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            center.openNotificationCenter()
                            popup.close()
                        }
                    }
                }
            }
        }
    }
}
