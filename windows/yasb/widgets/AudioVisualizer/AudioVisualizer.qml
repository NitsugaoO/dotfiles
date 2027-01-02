pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Shapes
import Yasb
import Yasb.Bar
import Yasb.Themes

// 极简音频可视化（放在时钟左侧，无底色，播放时显示，静音自动隐藏）
// 默认 7 根圆角细竖条，从中间对称展开，鼠尾草绿淡色；两端渐变淡出。
Item {
    id: audioVisualizer

    component Settings: QtObject {
        required property Theme theme

        property string source: "auto"
        property int graphHeight: 16
        property int smoothness: 82
        property int sensitivity: 55
        property bool autoGain: true
        property int framerate: 30
        property int freqMin: 60
        property int freqMax: 10000
        property bool hideIdle: true
        property int hideIdleAfter: 2000
        property bool mirror: true
        property int barCount: 7
        property int barWidth: 2
        property int barGap: 3
        property color color: Qt.alpha("#a7c080", 0.85)
    }

    required property BarBase bar
    readonly property Theme theme: bar.theme
    readonly property Settings settings: Settings {
        theme: audioVisualizer.theme
    }

    readonly property bool shown: !settings.hideIdle || levels.playing
    readonly property var samples: levels.levels
    readonly property int graphWidth: settings.barCount * settings.barWidth + (settings.barCount - 1) * settings.barGap
    readonly property real ratio: Screen.devicePixelRatio || 1

    implicitWidth: shown ? graphWidth + 4 : 0
    implicitHeight: shown ? 25 : 0
    visible: shown

    function heightOf(level: real): real {
        return Math.max(2, Math.min(settings.graphHeight, Math.max(0, Math.min(1, level)) * settings.graphHeight))
    }

    AudioLevels {
        id: levels
        source: audioVisualizer.settings.source
        bands: audioVisualizer.settings.barCount
        stereo: false
        sensitivity: audioVisualizer.settings.sensitivity
        smoothness: audioVisualizer.settings.smoothness
        autoGain: audioVisualizer.settings.autoGain
        freqMin: audioVisualizer.settings.freqMin
        freqMax: audioVisualizer.settings.freqMax
        framerate: audioVisualizer.settings.framerate
        idleAfter: audioVisualizer.settings.hideIdleAfter
        running: audioVisualizer.visible
    }

    Item {
        id: graph
        anchors.centerIn: parent
        width: audioVisualizer.graphWidth
        height: audioVisualizer.settings.graphHeight

        Repeater {
            model: audioVisualizer.settings.barCount

            Rectangle {
                required property int index
                readonly property real barH: audioVisualizer.heightOf(audioVisualizer.samples[index] ?? 0)
                // 两端略淡，中间最实，视觉更柔和
                readonly property real edgeFactor: {
                    const mid = (audioVisualizer.settings.barCount - 1) / 2
                    const dist = mid > 0 ? Math.abs(index - mid) / mid : 0
                    return 1.0 - dist * 0.40
                }

                x: index * (audioVisualizer.settings.barWidth + audioVisualizer.settings.barGap)
                y: audioVisualizer.settings.mirror ? (audioVisualizer.settings.graphHeight - barH) / 2
                    : audioVisualizer.settings.graphHeight - barH
                width: audioVisualizer.settings.barWidth
                height: barH
                radius: width / 2
                color: Qt.alpha(audioVisualizer.settings.color, edgeFactor)
            }
        }
    }
}
