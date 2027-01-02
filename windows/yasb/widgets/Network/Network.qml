pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Yasb
import Yasb.Bar
import Yasb.Common
import Yasb.Themes

// Network 胶囊组件（保留 YASB 3 原生 Wi-Fi 弹出面板 + 复刻 v2 胶囊底色与图标三态：有外网米白/绿，无外网红，无连接灰）
Item {
    id: network

    component PopupIcons: QtObject {
        property string refresh
        property string wifi
        property list<string> secured
        property list<string> unsecured
    }

    component Settings: QtObject {
        required property Theme theme

        property string label: ""
        property string alternateLabel: "{name}"
        property int signalInterval: 1000
        property bool hideIfEthernet: false
        property int iconSize: theme.bar.iconFont.pixelSize
        property string wifiIcon: "\uF1EB"
        property string ethernetIcon: "\uF1EB"
        property string otherIcon: "\uF1EB"
        property string disconnectedIcon: "\uF1EB"
        property color okColor: "#d3c6aa"
        property color noInternetColor: "#e67e80"
        property color offColor: "#7a8478"
        property color pillColor: Qt.alpha("#d3c6aa", 0.06)
        property color hoverColor: Qt.alpha("#d3c6aa", 0.10)
        property int popupWidth: 344
        property string popupAlignment: "right"
        property int maxListHeight: 320
        property color errorColor: theme.colors.critical
        property var errorTexts: ({
                accessDenied: "Location services are turned off",
                scanFailed: "Could not search for networks",
                radioDenied: "Could not turn Wi-Fi on or off",
                connectFailed: "Could not connect",
                invalidCredential: "Wrong password",
                networkNotAvailable: "Network not available",
                timeout: "The connection timed out",
                accessRevoked: "Access to Wi-Fi was revoked",
                unsupportedAuthenticationProtocol: "This network's security is not supported"
            })
        property color textColor: theme.colors.text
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
        property color popupTextColor: theme.colors.text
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
        property font popupStrongFont
        popupStrongFont.family: theme.popup.font.family
        popupStrongFont.pixelSize: 13
        popupStrongFont.weight: 600
        readonly property PopupIcons popupIcons: PopupIcons {
            refresh: "\ue72c"
            wifi: "\ue701"
            secured: ["\ue670", "\ue671", "\ue672", "\ue673"]
            unsecured: ["\uec3c", "\uec3d", "\uec3e", "\uec3f"]
        }
        property font popupIconFont
        popupIconFont.family: "Segoe Fluent Icons"
        property int wifiIconSize: 20
        property int popupIconSize: 14
        property int popupOpenDuration: theme.popup.openDuration
        property int popupCloseDuration: theme.popup.closeDuration
        property int menuWidth: 200
        property color menuColor: theme.menu.background
        property color menuBorderColor: theme.menu.border
        property color menuTextColor: theme.colors.text
        property real menuRadius: theme.menu.radius
        property font menuFont: theme.menu.font
        property int menuOpenDuration: theme.menu.openDuration
        property int menuIconSize: 16
        property color popupSecondaryBackgroundColor: theme.colors.backgroundSecondary
        property color popupDividerColor: theme.colors.divider
        property color popupSecondaryTextColor: theme.colors.textSecondary
        property color popupTertiaryTextColor: theme.colors.textTertiary
        property color popupHoverColor: theme.colors.hover
        property color popupCardColor: theme.colors.card
        property color popupCardBorderColor: theme.colors.cardBorder
    }

    required property BarBase bar
    readonly property Theme theme: bar.theme
    readonly property Settings settings: Settings {
        theme: network.theme
    }

    property bool clusterExpanded: false
    property bool showAlternate: false
    readonly property string edge: bar.edge
    readonly property var primary: connections.primary
    readonly property bool ethernet: primary.kind === "ethernet"
    readonly property bool online: primary.connectivity === "internet"
    readonly property bool shown: !(settings.hideIfEthernet && ethernet)
    readonly property real fillRatio: {
        if (primary.kind === "none") return 0
        if (primary.kind === "wifi" && primary.signal >= 0)
            return Math.max(0, Math.min(1, primary.signal / 100))
        return online ? 1 : 0.2
    }
    readonly property color fillColor: {
        if (primary.connectivity === "internet") return Qt.alpha("#a7c080", 0.14)
        if (primary.kind === "none") return "transparent"
        return Qt.alpha("#e67e80", 0.24)
    }
    readonly property color statusColor: {
        if (primary.connectivity === "internet") return settings.okColor
        if (primary.kind === "none") return settings.offColor
        return settings.noInternetColor
    }
    readonly property string connectionName: {
        if (primary.kind === "wifi") return primary.ssid || primary.name
        const name = primary.name || primary.adapter
        return primary.mobileType ? `${name} (${primary.mobileType})` : name
    }
    readonly property string connectionStatus: {
        const status = primary.connectivity === "internet" ? "Connected"
            : primary.connectivity === "constrained" ? "Sign-in required" : "No internet"
        return primary.metered ? `${status}, metered` : status
    }
    readonly property string text: format(showAlternate ? settings.alternateLabel : settings.label)

    function level(strength: int, count: int): int {
        return Math.max(-1, Math.min(count - 1, Math.ceil(strength * count / 100) - 1))
    }

    function format(template: string): string {
        const values = {
            name: primary.kind === "none" ? "Disconnected" : connectionName,
            signal: primary.signal >= 0 ? String(primary.signal) : "",
            ip: primary.ipAddress
        }
        return template.replace(/\{(\w+)\}/g, (match, key) => values[key] ?? match)
    }

    function placePopup() {
        popup.place(network, edge, settings.popupGap, settings.popupAlignment)
    }

    function togglePopup() {
        if (popup.visible) {
            popup.close()
            return
        }
        popup.expanded = primary.kind === "wifi" ? primary.ssid : undefined
        placePopup()
        popup.open()
    }

    implicitWidth: shown ? 26 : 0
    implicitHeight: shown ? 25 : 0
    visible: shown

    Component.onDestruction: popup.hide()

    NetworkConnections {
        id: connections
        signalInterval: network.settings.signalInterval
    }

    WifiNetworks {
        id: wifi
        watching: popup.visible
    }

    Connections {
        target: network.Window.window
        function onVisibleChanged() {
            if (!network.Window.window?.visible) popup.hide()
        }
        function onXChanged() { if (popup.visible) network.placePopup() }
        function onYChanged() { if (popup.visible) network.placePopup() }
    }

    Connections {
        target: popup
        function onHeightChanged() { if (popup.visible) network.placePopup() }
    }

    component FieldMenuItem: MenuItem {
        icon.width: network.settings.menuIconSize
        icon.height: network.settings.menuIconSize
    }

    component Glyph: Text {
        textFormat: Text.PlainText
        font.family: network.settings.popupIconFont.family
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
    }

    component SignalIcon: Item {
        id: signal
        property list<string> icons
        property int strength: 0
        property string glyph: ""
        property int size: 16
        property color color
        implicitWidth: size
        implicitHeight: size

        Glyph {
            anchors.fill: parent
            text: signal.glyph || (signal.icons[signal.icons.length - 1] ?? "")
            color: signal.color
            opacity: signal.glyph ? 1 : 0.3
            font.pixelSize: signal.size
        }
        Glyph {
            anchors.fill: parent
            visible: !signal.glyph
            text: signal.icons[network.level(signal.strength, signal.icons.length)] ?? ""
            color: signal.color
            font.pixelSize: signal.size
        }
    }

    component SettingsLink: Text {
        id: settingsLink
        required property string page
        color: linkArea.containsMouse ? network.settings.popupTextColor : network.settings.popupSecondaryTextColor
        font: network.settings.popupSmallFont

        MouseArea {
            id: linkArea
            anchors.fill: parent
            anchors.margins: -8
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                Qt.openUrlExternally(settingsLink.page)
                popup.close()
            }
        }
    }

    Rectangle {
        id: pill
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        height: 25
        radius: 4
        color: area.containsMouse ? network.settings.hoverColor : "transparent"
        Behavior on color { ColorAnimation { duration: 100 } }

        // 底条：显示 Wi-Fi 信号强度（或以太网满格）；无外网变红；断开时显示米白空槽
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
                width: Math.round(parent.width * network.fillRatio)
                radius: 1
                color: network.primary.connectivity === "internet" ? "#a7c080"
                    : (network.primary.kind === "none" ? "transparent" : "#e67e80")
                Behavior on width { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
            }
        }

        Row {
            id: row
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: -2
            spacing: 5

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: network.ethernet ? network.settings.ethernetIcon
                    : network.primary.kind === "none" ? network.settings.disconnectedIcon
                    : network.settings.wifiIcon
                color: network.statusColor
                font.family: network.settings.iconFont.family
                font.weight: network.settings.iconFont.weight
                font.variableAxes: network.settings.iconFont.variableAxes
                font.pixelSize: network.settings.iconSize
            }

            Label {
                anchors.verticalCenter: parent.verticalCenter
                visible: text !== ""
                text: network.text
                textFormat: Text.PlainText
                color: network.settings.textColor
                font: network.settings.font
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
                    network.togglePopup()
                else
                    network.showAlternate = !network.showAlternate
            }
        }
    }

    ToolTip {
        popupType: Popup.Window
        visible: false
        delay: 400
        text: network.primary.kind === "none" ? "未连接" : `${network.connectionName} · ${network.connectionStatus}`
        x: (network.width - implicitWidth) / 2
        y: network.height + 6
    }

    BackdropPopup {
        id: popup
        property real reveal: 0
        property var expanded: undefined
        objectName: "popup"
        title: "Network"
        width: network.settings.popupWidth
        height: popupContent.implicitHeight
        anchor: network
        font: network.settings.popupFont
        theme: network.theme
        backdropItem: surface
        enter: NumberAnimation { target: popup; property: "reveal"; to: 1; duration: 150; easing.type: Easing.OutCubic }
        exit: NumberAnimation { target: popup; property: "reveal"; to: 0; duration: 110; easing.type: Easing.InCubic }
        onVisibleChanged: { if (!visible) reveal = 0 }

        Rectangle {
            id: surface
            anchors.fill: parent
            radius: network.settings.popupRadius
            color: network.settings.popupColor
            border.width: 1
            border.color: network.settings.popupBorderColor
            opacity: popup.reveal
            scale: 0.90 + popup.reveal * 0.10
            transformOrigin: Item.TopRight

            ColumnLayout {
                id: popupContent
                width: parent.width
                spacing: 0

                Text {
                    Layout.fillWidth: true
                    Layout.leftMargin: 16
                    Layout.rightMargin: 10
                    Layout.topMargin: 12
                    Layout.bottomMargin: 10
                    text: "Network"
                    color: network.settings.popupTextColor
                    font: network.settings.popupTitleFont
                }

                LoadingLine {
                    Layout.fillWidth: true
                    running: wifi.scanning || wifi.connecting
                    trackColor: network.settings.popupDividerColor
                }

                RowLayout {
                    id: connectionRow
                    Layout.fillWidth: true
                    Layout.preferredHeight: 48
                    Layout.leftMargin: 18
                    Layout.rightMargin: 18
                    visible: network.primary.kind !== "wifi" && network.primary.kind !== "none"
                    spacing: 12

                    Glyph {
                        Layout.preferredWidth: 20
                        text: "\ue839"
                        color: network.settings.popupTextColor
                        font.pixelSize: 20
                    }

                    Text {
                        Layout.fillWidth: true
                        text: network.connectionName
                        textFormat: Text.PlainText
                        elide: Text.ElideRight
                        color: network.settings.popupTextColor
                        font: network.settings.popupFont
                    }

                    Column {
                        Text {
                            anchors.right: parent.right
                            text: network.connectionStatus
                            color: network.settings.popupSecondaryTextColor
                            font: network.settings.popupSmallFont
                        }
                        Text {
                            anchors.right: parent.right
                            visible: text !== ""
                            text: network.primary.ipAddress
                            color: network.settings.popupTertiaryTextColor
                            font: network.settings.popupSmallFont
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.topMargin: 8
                    Layout.bottomMargin: 8
                    Layout.leftMargin: 16
                    Layout.rightMargin: 16
                    implicitHeight: 1
                    visible: connectionRow.visible && wifi.available
                    color: network.settings.popupDividerColor
                }

                RowLayout {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 44
                    Layout.leftMargin: 18
                    Layout.rightMargin: 12
                    visible: wifi.available
                    spacing: 12

                    Glyph {
                        Layout.preferredWidth: 20
                        Layout.preferredHeight: 20
                        text: network.settings.popupIcons.wifi
                        color: network.settings.popupTextColor
                        opacity: wifi.enabled ? 1 : 0.5
                        font.pixelSize: network.settings.wifiIconSize
                    }

                    Column {
                        Layout.fillWidth: true
                        Text {
                            text: "Wi-Fi"
                            color: network.settings.popupTextColor
                            font: network.settings.popupStrongFont
                        }
                        Text {
                            visible: !wifi.enabled
                            text: "Off"
                            color: network.settings.popupSecondaryTextColor
                            font: network.settings.popupSmallFont
                        }
                    }

                    Item {
                        Layout.preferredWidth: 28
                        Layout.preferredHeight: 28
                        visible: wifi.enabled
                        opacity: wifi.scanning ? 0.4 : 1

                        Rectangle {
                            anchors.fill: parent
                            radius: 4
                            color: refreshArea.containsMouse && !wifi.scanning ? network.settings.popupHoverColor : "transparent"
                        }
                        Glyph {
                            anchors.fill: parent
                            text: network.settings.popupIcons.refresh
                            color: network.settings.popupTextColor
                            font.pixelSize: network.settings.popupIconSize
                        }
                        MouseArea {
                            id: refreshArea
                            anchors.fill: parent
                            hoverEnabled: true
                            enabled: !wifi.scanning
                            cursorShape: Qt.PointingHandCursor
                            onClicked: wifi.scan()
                        }
                    }

                    Switch {
                        checkable: false
                        checked: wifi.enabled
                        onClicked: wifi.setEnabled(!wifi.enabled)
                    }
                }

                Text {
                    Layout.fillWidth: true
                    Layout.topMargin: 24
                    Layout.bottomMargin: 24
                    visible: wifi.available && wifi.enabled && list.count === 0 && wifi.error === ""
                    text: wifi.scanning ? "Looking for networks..." : "No networks found"
                    horizontalAlignment: Text.AlignHCenter
                    color: network.settings.popupTertiaryTextColor
                    font: network.settings.popupFont
                }

                ListView {
                    id: list
                    Layout.fillWidth: true
                    Layout.preferredHeight: Math.min(contentHeight, network.settings.maxListHeight)
                    Layout.margins: 6
                    visible: wifi.available && wifi.enabled && count > 0
                    clip: true
                    model: wifi.networks
                    spacing: 2
                    boundsBehavior: Flickable.StopAtBounds
                    ScrollBar.vertical: ScrollBar {}

                    delegate: Item {
                        id: wifiNetwork
                        required property int index
                        required property string ssid
                        required property bool hidden
                        required property int quality
                        required property bool secured
                        required property bool connected
                        required property bool known
                        required property bool autoConnect

                        readonly property bool expanded: popup.expanded === ssid
                        readonly property bool joining: wifi.connecting && wifi.connectingTo === ssid
                        readonly property bool needsPassword: secured && !known && !connected
                        readonly property string name: hidden ? "Hidden network" : ssid
                        readonly property string ipAddress: connected && network.primary.kind === "wifi"
                            && network.primary.ssid === ssid ? network.primary.ipAddress : ""
                        readonly property bool ready: connected || ((!hidden || ssidField.text !== "")
                            && (!needsPassword || passwordField.text !== ""))
                        readonly property string statusText: {
                            if (joining) return "Connecting..."
                            if (connected) return secured ? "Connected, secured" : "Connected"
                            return secured ? "Secured" : "Open"
                        }

                        function submit() {
                            if (connected) wifi.disconnectNetwork()
                            else if (!ready || wifi.connecting) return
                            else if (hidden) wifi.connectHidden(ssidField.text, passwordField.text, autoBox.checked)
                            else wifi.connectTo(ssid, needsPassword ? passwordField.text : "", autoBox.checked)
                        }

                        width: ListView.view.width
                        height: rows.implicitHeight

                        Rectangle {
                            anchors.fill: parent
                            radius: 8
                            color: wifiNetwork.expanded ? network.settings.popupCardColor : headerArea.containsMouse ? network.settings.popupHoverColor : "transparent"
                            border.width: wifiNetwork.expanded ? 1 : 0
                            border.color: network.settings.popupCardBorderColor
                        }

                        ColumnLayout {
                            id: rows
                            width: parent.width
                            spacing: 0

                            Item {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 48

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 12
                                    anchors.rightMargin: 12
                                    spacing: 12

                                    SignalIcon {
                                        size: 20
                                        icons: wifiNetwork.secured ? network.settings.popupIcons.secured : network.settings.popupIcons.unsecured
                                        strength: wifiNetwork.quality
                                        color: network.settings.popupTextColor
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: wifiNetwork.name
                                        textFormat: Text.PlainText
                                        elide: Text.ElideRight
                                        color: wifiNetwork.hidden ? network.settings.popupSecondaryTextColor : network.settings.popupTextColor
                                        font: network.settings.popupFont
                                    }

                                    Column {
                                        Text {
                                            anchors.right: parent.right
                                            text: wifiNetwork.statusText
                                            color: network.settings.popupSecondaryTextColor
                                            font: network.settings.popupSmallFont
                                        }
                                        Text {
                                            anchors.right: parent.right
                                            text: wifiNetwork.ipAddress ? `${wifiNetwork.quality}%, ${wifiNetwork.ipAddress}` : `${wifiNetwork.quality}%`
                                            color: network.settings.popupTertiaryTextColor
                                            font: network.settings.popupSmallFont
                                        }
                                    }
                                }

                                MouseArea {
                                    id: headerArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                                    onClicked: mouse => {
                                        if (mouse.button === Qt.RightButton)
                                            networkMenu.show(wifiNetwork, wifiNetwork.ssid, wifiNetwork.known, wifiNetwork.autoConnect, mouse.x, mouse.y)
                                        else
                                            popup.expanded = wifiNetwork.expanded ? undefined : wifiNetwork.ssid
                                    }
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                Layout.leftMargin: 44
                                Layout.rightMargin: 12
                                Layout.maximumWidth: Number.POSITIVE_INFINITY
                                Layout.bottomMargin: 10
                                visible: wifiNetwork.expanded
                                spacing: 8

                                TextField {
                                    id: ssidField
                                    Layout.fillWidth: true
                                    visible: wifiNetwork.hidden && !wifiNetwork.connected
                                    placeholderText: "Network name"
                                    onAccepted: wifiNetwork.submit()
                                }
                                TextField {
                                    id: passwordField
                                    Layout.fillWidth: true
                                    visible: (wifiNetwork.needsPassword || wifiNetwork.hidden) && !wifiNetwork.connected
                                    placeholderText: "Password"
                                    echoMode: TextInput.Password
                                    onAccepted: wifiNetwork.submit()
                                }
                                CheckBox {
                                    id: autoBox
                                    visible: !wifiNetwork.connected
                                    text: "Connect automatically"
                                    checked: wifiNetwork.known ? wifiNetwork.autoConnect : true
                                }
                                Button {
                                    Layout.alignment: Qt.AlignRight
                                    Layout.preferredWidth: 140
                                    text: wifiNetwork.connected ? "Disconnect" : wifiNetwork.joining ? "Connecting..." : "Connect"
                                    highlighted: !wifiNetwork.connected
                                    enabled: wifiNetwork.connected || (wifiNetwork.ready && !wifi.connecting)
                                    onClicked: wifiNetwork.submit()
                                }
                            }
                        }
                    }
                }

                Rectangle {
                    id: footer
                    readonly property bool showsError: wifi.available && wifi.error !== ""
                    Layout.fillWidth: true
                    Layout.topMargin: 6
                    Layout.leftMargin: 1
                    Layout.rightMargin: 1
                    Layout.bottomMargin: 1
                    implicitHeight: 40
                    bottomLeftRadius: network.settings.popupRadius - 1
                    bottomRightRadius: network.settings.popupRadius - 1
                    color: network.settings.popupSecondaryBackgroundColor

                    Rectangle {
                        width: parent.width
                        height: 1
                        color: network.settings.popupDividerColor
                    }

                    SettingsLink {
                        anchors.left: parent.left
                        anchors.leftMargin: 15
                        anchors.verticalCenter: parent.verticalCenter
                        visible: !footer.showsError
                        text: "Network settings"
                        page: "ms-settings:network-status"
                    }

                    SettingsLink {
                        anchors.right: parent.right
                        anchors.rightMargin: 15
                        anchors.verticalCenter: parent.verticalCenter
                        visible: !footer.showsError
                        text: wifi.available ? "Wi-Fi settings" : "Advanced network settings"
                        page: wifi.available ? "ms-settings:network-wifi" : "ms-settings:network-advancedsettings"
                    }

                    Text {
                        anchors.fill: parent
                        anchors.margins: 10
                        visible: footer.showsError
                        text: network.settings.errorTexts[wifi.error] ?? wifi.error
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        color: network.settings.errorColor
                        font: network.settings.popupSmallFont
                    }
                }
            }

            Menu {
                id: networkMenu
                property string ssid
                property bool known
                property bool autoConnect
                function show(target: Item, ssid: string, known: bool, autoConnect: bool, x: real, y: real) {
                    networkMenu.ssid = ssid
                    networkMenu.known = known
                    networkMenu.autoConnect = autoConnect
                    networkMenu.popup(target, x, y)
                }
                popupType: Popup.Item
                background: Rectangle {
                    implicitWidth: network.settings.menuWidth
                    radius: network.settings.menuRadius
                    color: network.settings.menuColor
                    border.color: network.settings.menuBorderColor
                }
                MenuItem {
                    text: "Connect automatically"
                    checkable: true
                    checked: networkMenu.autoConnect
                    enabled: networkMenu.known
                    onTriggered: wifi.setAutoConnect(networkMenu.ssid, checked)
                }
                MenuItem {
                    text: "Forget"
                    enabled: networkMenu.known
                    onTriggered: wifi.forget(networkMenu.ssid)
                }
            }
        }
    }
}
