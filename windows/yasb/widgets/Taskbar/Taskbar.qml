pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Yasb
import Yasb.Bar
import Yasb.Themes

// Taskbar 胶囊组件（在 YASB 3 原生 Taskbar 上加上 Everforest 胶囊外底与鼠尾草绿激活条）
Item {
    id: taskbar

    component PreviewIcons: QtObject {
        property string close
    }

    component Settings: QtObject {
        required property Theme theme

        property bool grouping: true
        property bool showCount: true
        property bool showIndicator: true
        property string titles: "never"
        property int titleMaxWidth: 64
        property bool tooltip: true
        property string middleClick: "launch"
        property bool animation: true
        property int animationDuration: 220
        property int iconSize: 16
        property bool onlyThisScreen: false
        property bool onlyVisible: true
        property bool strictFiltering: true
        property list<string> ignoreClasses: []
        property list<string> ignoreProcesses: []
        property list<string> ignoreTitles: []
        property bool preview: true
        property int previewDelay: 400
        property int previewWidth: 240
        property bool peek: true
        property bool hideWhenEmpty: true
        property int spacing: 2
        property int buttonPadding: 4
        property int buttonMargin: 0
        property int buttonRadius: 5
        property color pillColor: "transparent"
        property color textColor: theme.colors.text
        property color hoverColor: Qt.alpha("#d3c6aa", 0.10)
        property color pressedColor: Qt.alpha("#d3c6aa", 0.16)
        property color selectedColor: Qt.alpha("#d3c6aa", 0.10)
        property font font
        property color indicatorColor: "#a7c080"
        property color attentionColor: "#e67e80"
        property color countColor: "#414b50"
        property color countTextColor: "#d3c6aa"
        property font countFont
        countFont.pixelSize: 9
        property int menuWidth: 260
        property font menuFont: theme.menu.font
        property font menuIconFont
        menuIconFont.family: "Segoe Fluent Icons"
        property font emojiFont
        emojiFont.family: "Segoe UI Emoji"
        property color menuColor: theme.menu.background
        property color menuBorderColor: theme.menu.border
        property color menuTextColor: theme.colors.text
        property real menuRadius: theme.menu.radius
        property int menuOpenDuration: theme.menu.openDuration
        property color previewColor: theme.popup.background
        property color previewTextColor: theme.colors.text
        property color previewSecondaryTextColor: theme.colors.textSecondary
        property color previewHoverColor: theme.colors.hover
        property color previewPressedColor: theme.colors.pressed
        property real previewRadius: theme.popup.radius
        property font previewFont
        previewFont.family: theme.bar.font.family
        previewFont.pixelSize: 12
        readonly property PreviewIcons previewIcons: PreviewIcons {
            close: "\ue8bb"
        }
        property font previewIconFont
        previewIconFont.family: "Segoe Fluent Icons"
        previewIconFont.pixelSize: 10
        property color previewCloseColor: "#e67e80"
        property color previewCloseTextColor: "#272e33"
        property int previewOpenDuration: theme.popup.openDuration
        property int previewCloseDuration: theme.popup.closeDuration
    }

    required property BarBase bar
    readonly property Theme theme: bar.theme
    readonly property Settings settings: Settings {
        theme: taskbar.theme
    }

    readonly property string edge: bar.edge
    readonly property bool vertical: bar.vertical

    readonly property var buttons: {
        const pinned = []
        const others = []
        for (const app of apps.apps) {
            const into = app.pinned ? pinned : others
            if (settings.grouping || app.windows.length === 0)
                into.push({ key: app.id, app: app, windows: app.windows })
            else
                for (const window of app.windows)
                    into.push({ key: `window:${window.hwnd}`, app: app, windows: [window] })
        }
        const rank = button => {
            const index = order.indexOf(button.key)
            return index === -1 ? order.length + others.indexOf(button) : index
        }
        return pinned.concat(others.slice().sort((a, b) => rank(a) - rank(b)))
    }
    readonly property var buttonsByKey: {
        const byKey = {}
        for (const button of buttons)
            byKey[button.key] = button
        return byKey
    }
    property var order: []
    property bool ready: false
    readonly property string mimeType: "application/x-yasb-taskbar-button"
    property string draggedKey: ""
    property var placed: []
    property var lengths: ({})
    readonly property var layout: {
        const at = {}
        let offset = 0
        for (const key of placed) {
            at[key] = offset
            const length = lengths[key] ?? 0
            offset += length > 0 ? length + settings.spacing : 0
        }
        return { offsets: at, extent: Math.max(0, offset - settings.spacing) }
    }
    readonly property var offsets: layout.offsets
    readonly property real extent: layout.extent
    property real shownExtent: extent
    Behavior on shownExtent {
        enabled: taskbar.settings.animation && taskbar.ready
        NumberAnimation { duration: taskbar.settings.animationDuration; easing.type: Easing.OutCubic }
    }
    property var leaving: ({})

    function setLength(key: string, length: real) {
        if (lengths[key] === length) return
        const changed = Object.assign({}, lengths)
        changed[key] = length
        lengths = changed
    }

    function syncModel(model: ListModel, keys: var) {
        const wanted = new Set(keys)
        for (let i = model.count - 1; i >= 0; i--) {
            if (!wanted.has(model.get(i).key)) model.remove(i)
        }
        for (let i = 0; i < keys.length; i++) {
            const found = modelIndex(model, keys[i], i)
            if (found === -1) model.insert(i, { key: keys[i] })
            else if (found !== i) model.move(found, i, 1)
        }
    }

    function modelIndex(model: ListModel, key: string, from: int): int {
        for (let i = from; i < model.count; i++) {
            if (model.get(i).key === key) return i
        }
        return -1
    }

    function modelKeys(model: ListModel): var {
        const keys = []
        for (let i = 0; i < model.count; i++) keys.push(model.get(i).key)
        return keys
    }

    function sync() {
        if (draggedKey !== "") return
        const live = buttons.map(button => button.key)
        const liveSet = new Set(live)
        const now = Date.now()
        const stillLeaving = {}
        for (const key of Object.keys(leaving)) {
            if (!liveSet.has(key) && leaving[key] > now) stillLeaving[key] = leaving[key]
        }
        const current = modelKeys(buttonModel)
        const after = {}
        current.forEach((key, i) => {
            if (liveSet.has(key)) return
            if (!(key in stillLeaving)) {
                if (!(key in leaving) && settings.animation && ready)
                    stillLeaving[key] = now + settings.animationDuration
                else return
            }
            let before = ""
            for (let j = i - 1; j >= 0; j--) {
                if (liveSet.has(current[j])) { before = current[j]; break }
            }
            after[key] = before
        })
        leaving = stillLeaving
        const keys = []
        const placeLeaving = before => {
            for (const key of Object.keys(after)) {
                if (after[key] === before) keys.push(key)
            }
        }
        placeLeaving("")
        for (const key of live) {
            keys.push(key)
            placeLeaving(key)
        }
        syncModel(buttonModel, keys)
        placed = keys
        const soonest = Math.min(...Object.values(stillLeaving))
        if (Number.isFinite(soonest)) {
            leaveTimer.interval = Math.max(1, soonest - now)
            leaveTimer.restart()
        }
        const kept = {}
        for (const key of keys) {
            if (key in lengths) kept[key] = lengths[key]
        }
        lengths = kept
    }

    function keyAt(x: real, y: real): string {
        for (const key of placed) {
            const start = offsets[key]
            const length = lengths[key] ?? 0
            if (length > 0 && x >= start && x < start + length + settings.spacing) return key
        }
        return ""
    }

    function dragTo(x: real, y: real) {
        const over = keyAt(x, y)
        const from = modelIndex(buttonModel, draggedKey, 0)
        const to = modelIndex(buttonModel, over, 0)
        if (over !== "" && from !== -1 && to !== -1 && to !== from) {
            buttonModel.move(from, to, 1)
            placed = modelKeys(buttonModel)
        }
    }

    function drop() {
        const entry = buttonsByKey[draggedKey]
        if (!entry) return
        const keys = modelKeys(buttonModel)
        const index = keys.indexOf(draggedKey)
        let lastPinned = -1
        const pinnedBefore = new Set()
        keys.forEach((key, i) => {
            const other = buttonsByKey[key]
            if (key === draggedKey || !other?.app.pinned || other.app.id === entry.app.id) return
            lastPinned = i
            if (i < index) pinnedBefore.add(other.app.id)
        })
        if (entry.app.pinned) apps.move(entry.app.id, pinnedBefore.size)
        else if (index < lastPinned) apps.pin(entry.app.id, pinnedBefore.size)
        else order = keys.filter(key => !(buttonsByKey[key]?.app.pinned ?? true))
    }

    function endDrag() {
        draggedKey = ""
        sync()
    }

    onButtonsChanged: sync()
    Component.onCompleted: {
        sync()
        ready = true
    }
    Component.onDestruction: previewPopup.dismiss()

    readonly property bool shown: !settings.hideWhenEmpty || buttons.length > 0

    implicitWidth: shown ? shownExtent + 12 : 0
    implicitHeight: shown ? 25 : 0
    visible: shown

    Timer {
        id: leaveTimer
        onTriggered: taskbar.sync()
    }

    TaskbarApps {
        id: apps
        screenName: taskbar.settings.onlyThisScreen ? taskbar.bar.screenName : ""
        onlyVisible: taskbar.settings.onlyVisible
        strictFiltering: taskbar.settings.strictFiltering
        ignoreClasses: taskbar.settings.ignoreClasses
        ignoreProcesses: taskbar.settings.ignoreProcesses
        ignoreTitles: taskbar.settings.ignoreTitles
    }

    ListModel { id: buttonModel }

    function menuEntries(button: Item): var {
        const app = button.app
        const offered = apps.jumpList(app.id)
        const entries = []
        const glyphs = { window: "\ue78b", private: "\ue727", profile: "\ue756", folder: "\ue8b7", explorer: "\ue8b7" }
        const folders = offered.items.filter(item => item.kind === "folder")
        if (folders.length > 0) entries.push({ type: "label", text: qsTr("Pinned") })
        for (const item of folders.concat(offered.items.filter(item => item.kind !== "folder")))
            entries.push({ type: "item", text: item.text, action: "launch", target: item.target,
                arguments: item.arguments, glyph: glyphs[item.kind], icon: item.icon, iconText: item.iconText })
        if (entries.length > 0) entries.push({ type: "separator" })
        const known = !app.id.startsWith("window:")
        if (known)
            entries.push({ type: "item", icon: button.icon, text: offered.name || button.window?.title || app.name,
                action: "launch", target: app.id, arguments: "" })
        if (app.pinned)
            entries.push({ type: "item", glyph: "\ue77a", text: qsTr("Unpin from taskbar"), action: "unpin" })
        else if (known)
            entries.push({ type: "item", glyph: "\ue718", text: qsTr("Pin to taskbar"), action: "pin" })
        if (button.running) {
            entries.push({ type: "separator" })
            entries.push({ type: "item", glyph: "\ue8bb", iconSize: 11, action: "close",
                text: button.windows.length > 1 ? qsTr("Close all %1 windows").arg(button.windows.length) : qsTr("Close window") })
        }
        return entries
    }

    function runEntry(entry: var, button: var) {
        switch (entry.action) {
        case "launch": apps.launch(entry.target, entry.arguments); break
        case "pin": apps.pin(button.app.id); break
        case "unpin": apps.unpin(button.app.id); break
        case "close": for (const window of button.windows) apps.close(window.hwnd); break
        }
    }

    function openMenu(button: Item) {
        menu?.close()
        const start = button.mapToGlobal(0, 0)
        const screen = taskbar.Screen
        menu = menuComponent.createObject(null, {
            entries: menuEntries(button),
            button: { app: button.app, windows: button.windows },
            anchor: Qt.rect(start.x, start.y, button.width, button.height),
            area: Qt.rect(screen.virtualX, screen.virtualY, screen.width, screen.height)
        })
    }

    property Window menu: null

    Component {
        id: menuComponent
        Window {
            id: menuHost
            required property var entries
            required property var button
            required property rect anchor
            required property rect area
            readonly property int gap: 6
            readonly property int iconSize: 16

            flags: Qt.Tool | Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint | Qt.NoDropShadowWindowHint
            color: "transparent"
            width: menu.width
            height: menu.implicitHeight
            x: Math.round(Math.max(area.x, Math.min(anchor.x + (anchor.width - width) / 2, area.x + area.width - width)))
            y: Math.round(Math.max(area.y, Math.min(anchor.y + anchor.height + gap, area.y + area.height - height)))

            Component.onCompleted: {
                for (const entry of entries) {
                    const item = entry.type === "separator" ? separatorComponent.createObject(menu.contentItem)
                        : itemComponent.createObject(menu.contentItem, { entry: entry })
                    menu.addItem(item)
                }
                menu.contentItem.forceLayout?.()
                show()
                requestActivate()
                menu.open()
            }
            onActiveChanged: { if (!active) close() }
            onVisibleChanged: {
                if (!visible) {
                    if (taskbar.menu === menuHost) taskbar.menu = null
                    destroy()
                }
            }

            Component {
                id: itemComponent
                MenuItem {
                    id: menuItem
                    required property var entry
                    readonly property int iconSize: entry.iconSize ?? menuHost.iconSize
                    text: entry.text
                    enabled: entry.type === "item"
                    contentItem: RowLayout {
                        spacing: 8
                        Item {
                            visible: menuItem.enabled
                            Layout.preferredWidth: menuHost.iconSize
                            Layout.preferredHeight: menuHost.iconSize
                            Image {
                                id: image
                                anchors.centerIn: parent
                                width: menuItem.iconSize
                                height: menuItem.iconSize
                                source: (menuItem.entry.icon ?? "").startsWith("image://icon/")
                                    ? menuItem.entry.icon.replace(/\/\d+$/, "/" + apps.iconRevision)
                                    : (menuItem.entry.icon ?? "")
                                sourceSize: Qt.size(menuItem.iconSize, menuItem.iconSize)
                                fillMode: Image.PreserveAspectFit
                            }
                            Text {
                                anchors.centerIn: parent
                                visible: image.status !== Image.Ready
                                text: menuItem.entry.iconText ?? menuItem.entry.glyph ?? ""
                                font.family: menuItem.entry.iconText ? taskbar.settings.emojiFont.family : taskbar.settings.menuIconFont.family
                                font.pixelSize: menuItem.iconSize
                                color: menuItem.palette.text
                            }
                        }
                        Label {
                            Layout.fillWidth: true
                            text: menuItem.text
                            font: menuItem.font
                            color: menuItem.palette.text
                            elide: Text.ElideRight
                        }
                    }
                    onTriggered: Qt.callLater(taskbar.runEntry, entry, menuHost.button)
                }
            }

            Component { id: separatorComponent; MenuSeparator {} }

            Menu {
                id: menu
                font: taskbar.settings.menuFont
                topInset: 0; leftInset: 0; rightInset: 0; bottomInset: 0
                popupType: Popup.Item
                palette.active.text: taskbar.settings.menuTextColor
                palette.inactive.text: taskbar.settings.menuTextColor
                onClosed: menuHost.close()
                background: Rectangle {
                    implicitWidth: taskbar.settings.menuWidth
                    radius: taskbar.settings.menuRadius
                    color: taskbar.settings.menuColor
                    border.color: taskbar.settings.menuBorderColor
                }
            }
        }
    }

    TaskbarPreview {
        id: previewPopup
        host: taskbar
        backend: apps
        buttonsByKey: taskbar.buttonsByKey
        syncModel: taskbar.syncModel
        allowed: taskbar.settings.preview && taskbar.draggedKey === "" && taskbar.menu === null
        peek: taskbar.settings.peek
        previewDelay: taskbar.settings.previewDelay
        previewWidth: taskbar.settings.previewWidth
        animation: taskbar.settings.animation
        animationDuration: taskbar.settings.animationDuration
        edge: taskbar.edge
        vertical: false
        hoveredRunning: (previewPopup.hovered as AppButton)?.running ?? false
        pendingRunning: (previewPopup.previewPending as AppButton)?.running ?? false
        pendingKey: (previewPopup.previewPending as AppButton)?.key ?? ""
        tint: taskbar.settings.previewColor
        textColor: taskbar.settings.previewTextColor
        secondaryTextColor: taskbar.settings.previewSecondaryTextColor
        hoverColor: taskbar.settings.previewHoverColor
        pressedColor: taskbar.settings.previewPressedColor
        radius: taskbar.settings.previewRadius
        titleFont: taskbar.settings.previewFont
        iconFont: taskbar.settings.previewIconFont
        closeIcon: taskbar.settings.previewIcons.close
        closeColor: taskbar.settings.previewCloseColor
        closeTextColor: taskbar.settings.previewCloseTextColor
        attentionColor: taskbar.settings.attentionColor
        openDuration: taskbar.settings.previewOpenDuration
        closeDuration: taskbar.settings.previewCloseDuration
    }

    // 整块胶囊底色（固定 25px 高并垂直居中，不被 WidgetSlot 的 slot.height 拉满）
    Rectangle {
        id: pill
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        height: 25
        radius: 4
        color: taskbar.settings.pillColor

        Item {
            id: strip
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: -1
            x: 6
            width: taskbar.extent
            height: 21

        Repeater {
            model: buttonModel

            component AppButton: Item {
                id: button
                required property string key
                readonly property var current: taskbar.buttonsByKey[key] ?? null
                property var kept: null
                readonly property var entry: current ?? kept
                readonly property bool leaving: key in taskbar.leaving
                readonly property var app: entry?.app ?? null
                readonly property var windows: entry?.windows ?? []
                readonly property bool running: windows.length > 0
                readonly property var activeWindow: windows.find(window => window.active) ?? null
                readonly property bool active: activeWindow !== null && !activeWindow.minimized
                readonly property bool flashing: windows.some(window => window.flashing)
                readonly property bool minimized: running && windows.every(window => window.minimized)
                readonly property var window: activeWindow ?? windows[0] ?? null
                readonly property string icon: app?.pinned || !window ? (app?.icon ?? "") : window.icon
                readonly property real length: leaving ? 0 : taskbar.settings.iconSize + 2 * taskbar.settings.buttonPadding
                property real shown: 1
                property bool placedOnce: false

                function click() {
                    if (!running) { apps.launch(app.id); return }
                    if (windows.length === 1) { apps.activate(windows[0].hwnd); return }
                    const index = windows.findIndex(window => window.active)
                    apps.activate(windows[(index + 1) % windows.length].hwnd)
                }

                function place() { placedOnce = true }

                onCurrentChanged: { if (current) kept = current }
                onLeavingChanged: {
                    if (leaving) { appear.stop(); fade.start() }
                    else { fade.stop(); shown = 1 }
                }
                onLengthChanged: taskbar.setLength(key, length)
                Component.onCompleted: {
                    kept = current
                    taskbar.setLength(key, length)
                    if (taskbar.settings.animation && taskbar.ready) { shown = 0; appear.start() }
                    Qt.callLater(button.place)
                }

                property real along: taskbar.offsets[key] ?? 0
                property real size: length
                x: along
                y: 0
                width: size
                height: strip.height
                enabled: !leaving
                clip: false
                opacity: (taskbar.draggedKey === key ? 0.3 : 1) * shown

                Behavior on along {
                    enabled: taskbar.settings.animation && button.placedOnce
                    NumberAnimation { duration: taskbar.settings.animationDuration; easing.type: Easing.OutCubic }
                }
                Behavior on size {
                    enabled: taskbar.settings.animation && button.placedOnce
                    NumberAnimation { duration: taskbar.settings.animationDuration; easing.type: Easing.OutCubic }
                }
                NumberAnimation { id: fade; target: button; property: "shown"; to: 0; duration: taskbar.settings.animationDuration; easing.type: Easing.OutCubic }
                NumberAnimation { id: appear; target: button; property: "shown"; to: 1; duration: taskbar.settings.animationDuration; easing.type: Easing.OutCubic }

                Rectangle {
                    anchors.fill: parent
                    anchors.topMargin: taskbar.settings.buttonMargin
                    anchors.bottomMargin: taskbar.settings.buttonMargin
                    radius: taskbar.settings.buttonRadius
                    color: button.flashing ? Qt.alpha(taskbar.settings.attentionColor, 0.25)
                        : tap.pressed ? taskbar.settings.pressedColor
                        : button.active ? taskbar.settings.selectedColor
                        : hover.hovered ? taskbar.settings.hoverColor : "transparent"
                }

                // 图标略微上移，给底部指示条留出呼吸空间
                Image {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.verticalCenterOffset: -2
                    source: button.icon
                    width: taskbar.settings.iconSize
                    height: taskbar.settings.iconSize
                    sourceSize: Qt.size(taskbar.settings.iconSize, taskbar.settings.iconSize)
                }

                // 底部指示条：放在 21px 按钮下方 2px（距状态栏底边约 2px），不再遮挡图标
                Rectangle {
                    readonly property real len: button.active || button.flashing ? 16 : 6
                    visible: taskbar.settings.showIndicator && button.running
                    x: (parent.width - width) / 2
                    y: parent.height + 2
                    width: len
                    height: 2
                    radius: 1
                    color: button.flashing ? taskbar.settings.attentionColor
                        : button.active ? taskbar.settings.indicatorColor
                        : Qt.alpha(taskbar.settings.textColor, button.minimized ? 0.3 : 0.5)
                    Behavior on width { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                }

                Rectangle {
                    visible: taskbar.settings.grouping && taskbar.settings.showCount && button.windows.length > 1
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: 2
                    width: Math.max(height, countText.implicitWidth + 4)
                    height: 11
                    radius: 5.5
                    color: taskbar.settings.countColor
                    Text {
                        id: countText
                        anchors.centerIn: parent
                        text: String(button.windows.length)
                        color: taskbar.settings.countTextColor
                        font: taskbar.settings.countFont
                    }
                }

                HoverHandler {
                    id: hover
                    onHoveredChanged: previewPopup.hoverButton(button, hovered)
                }

                TapHandler {
                    id: tap
                    acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                    onTapped: (point, mouseButton) => {
                        previewPopup.pressButton(button)
                        if (mouseButton === Qt.LeftButton) button.click()
                        else if (mouseButton === Qt.RightButton) taskbar.openMenu(button)
                        else if (taskbar.settings.middleClick === "launch") apps.launch(button.app.id)
                        else if (taskbar.settings.middleClick === "close" && button.window) apps.close(button.window.hwnd)
                    }
                }
            }

            delegate: AppButton {}
        }
        }
    }
}
