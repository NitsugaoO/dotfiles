pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import Yasb
import Yasb.Bar
import Yasb.Themes

// 极简时钟（复刻 v2：居中无底，字号 16px，左键/中键切换主备格式，无日历弹窗）
Label {
    id: clock

    component Settings: QtObject {
        required property Theme theme

        property string format: "HH:mm"
        property string alternateFormat: "HH:mm:ss"
        property string locale: ""
        property color textColor: theme.colors.text
        property int pixelSize: 16
        property int weight: Font.DemiBold
    }

    required property BarBase bar
    readonly property Theme theme: bar.theme
    readonly property Settings settings: Settings {
        theme: clock.theme
    }

    property bool showAlternate: false
    readonly property string activeFormat: showAlternate ? settings.alternateFormat : settings.format

    function nextTick(): int {
        const time = new Date()
        if (activeFormat.includes("s"))
            return 1000 - time.getMilliseconds()
        return 60000 - time.getSeconds() * 1000 - time.getMilliseconds()
    }

    function refresh() {
        text = zones.format("", activeFormat, settings.locale)
        tick.interval = nextTick()
        tick.restart()
    }

    color: settings.textColor
    font.family: theme.bar.font.family
    font.pixelSize: settings.pixelSize
    font.weight: settings.weight
    verticalAlignment: Text.AlignVCenter
    horizontalAlignment: Text.AlignHCenter

    Component.onCompleted: refresh()
    onActiveFormatChanged: refresh()

    TimeZones {
        id: zones
    }

    Timer {
        id: tick
        onTriggered: clock.refresh()
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
        cursorShape: Qt.PointingHandCursor
        onClicked: clock.showAlternate = !clock.showAlternate
    }
}
