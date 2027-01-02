pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Yasb
import Yasb.Bar
import Yasb.Themes

// GlazeWM 工作区胶囊（复刻 v2 Everforest 视觉）
// 每个工作区自身是一个圆角胶囊：激活且有窗口=绿底深字，激活但空=绿字灰底，其他=灰底淡字
Item {
    id: glazewmWorkspaces

    component Settings: QtObject {
        required property Theme theme

        property string serverUri: "ws://localhost:6123"
        property bool monitorExclusive: false
        property bool hideIfOffline: true
        property bool enableScrollSwitching: true
        property bool reverseScrollDirection: false
        property color pillColor: Qt.alpha("#d3c6aa", 0.06)
        property color hoveredColor: Qt.alpha("#d3c6aa", 0.12)
        property color activeColor: "#a7c080"
        property color activeTextColor: "#272e33"
        property color mutedTextColor: "#859289"
        property int spacing: 4
        property font font
        font.family: theme.bar.font.family
        font.pixelSize: 13
        font.weight: Font.DemiBold
    }

    required property BarBase bar
    readonly property Theme theme: bar.theme
    readonly property Settings settings: Settings {
        theme: glazewmWorkspaces.theme
    }

    readonly property bool shown: workspaceList.connected || !settings.hideIfOffline

    implicitWidth: shown && workspaceList.connected ? buttons.implicitWidth + 12 : 0
    implicitHeight: shown && workspaceList.connected ? 20 : 0
    visible: shown

    function label(workspace: var): string {
        return workspace.displayName || workspace.name
    }

    function scroll(delta: int): void {
        if (settings.enableScrollSwitching)
            workspaceList.switchWorkspace(settings.reverseScrollDirection ? -delta : delta)
    }

    GlazewmWorkspaceList {
        id: workspaceList

        serverUri: glazewmWorkspaces.settings.serverUri
        screenName: glazewmWorkspaces.bar.screenName
        monitorExclusive: glazewmWorkspaces.settings.monitorExclusive
    }

    RowLayout {
        id: buttons

        anchors.centerIn: parent
        spacing: glazewmWorkspaces.settings.spacing
        visible: workspaceList.connected

        Repeater {
            model: workspaceList.workspaces

            delegate: Control {
                id: button

                required property var modelData
                readonly property bool populated: modelData.windowCount > 0
                readonly property bool focused: modelData.focused
                readonly property bool active: modelData.displayed || modelData.focused

                Layout.alignment: Qt.AlignVCenter
                implicitHeight: 20
                leftPadding: 8
                rightPadding: 8
                topPadding: 0
                bottomPadding: 0

                background: Rectangle {
                    radius: 6
                    color: {
                        if (button.active && button.populated)
                            return glazewmWorkspaces.settings.activeColor
                        if (button.hovered)
                            return glazewmWorkspaces.settings.hoveredColor
                        return glazewmWorkspaces.settings.pillColor
                    }

                    Behavior on color {
                        ColorAnimation { duration: 100 }
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: workspaceList.activateWorkspace(button.modelData.name)
                }

                contentItem: Label {
                    verticalAlignment: Text.AlignVCenter
                    horizontalAlignment: Text.AlignHCenter
                    text: glazewmWorkspaces.label(button.modelData)
                    textFormat: Text.PlainText
                    font: glazewmWorkspaces.settings.font
                    color: {
                        if (button.active && button.populated)
                            return glazewmWorkspaces.settings.activeTextColor
                        if (button.active && !button.populated)
                            return glazewmWorkspaces.settings.activeColor
                        return glazewmWorkspaces.settings.mutedTextColor
                    }
                }
            }
        }
    }

    WheelHandler {
        enabled: glazewmWorkspaces.settings.enableScrollSwitching && workspaceList.connected
        onWheel: event => {
            const delta = event.angleDelta.y || event.angleDelta.x
            if (delta !== 0) {
                glazewmWorkspaces.scroll(delta)
                event.accepted = true
            }
        }
    }
}
