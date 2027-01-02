import QtQuick
import Yasb.Themes

// AUTO-GENERATED from tokens.yaml — 不要手改，改 tokens 后跑 generate.py
// Everforest Dark (Hard) 主题 —— 对应 YASB 3.0.0 Qt Quick (QML)
// 注意：bar.background 保留 0.50 透明度以配合 Windhawk Translucent Windows 的 DWM 模糊层，
// 避免两层暗度叠加导致状态栏发灰。
Theme {
    colors {
        text: "#d3c6aa"
        textSecondary: "#9da9a0"
        textTertiary: "#859289"
        textDisabled: "#7a8478"
        textOnAccent: "#272e33"

        background: "#272e33"
        backgroundSecondary: "#1e2326"
        card: Qt.alpha("#d3c6aa", 0.04)
        cardBorder: "#414b50"
        border: "#374145"
        divider: "#414b50"

        hover: Qt.alpha("#d3c6aa", 0.08)
        pressed: Qt.alpha("#d3c6aa", 0.14)
        selected: Qt.alpha("#d3c6aa", 0.10)

        control: Qt.alpha("#d3c6aa", 0.06)
        controlHover: Qt.alpha("#d3c6aa", 0.10)
        controlPressed: Qt.alpha("#d3c6aa", 0.04)
        controlBorder: "#414b50"
        smoke: Qt.alpha("#1e2326", 0.45)

        accent: "#a7c080"
        success: "#83c092"
        warning: "#dbbc7f"
        critical: "#e67e80"
    }

    bar {
        background: Qt.alpha("#272e33", 0.50)
        border: "#374145"
        font.family: "JetBrains Maple Mono"
        font.pixelSize: 14
        font.weight: 600
        iconFont.family: "JetBrainsMono NFP"
        iconFont.pixelSize: 16
        iconFont.weight: 400
    }

    popup {
        background: Qt.alpha("#272e33", 0.90)
        border: "#414b50"
        radius: 8
        gap: 6
        openDuration: 160
        closeDuration: 120
        font.family: "JetBrains Maple Mono"
        font.pixelSize: 13
        iconFont.family: "JetBrainsMono NFP"
    }

    menu {
        background: Qt.alpha("#272e33", 0.88)
        border: "#414b50"
        radius: 8
        font.family: "JetBrains Maple Mono"
        font.pixelSize: 13
        font.weight: 600
        openDuration: 140
    }
}
