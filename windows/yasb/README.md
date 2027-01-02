# yasb 3 状态栏配置

YASB 3.0.0（Qt Quick / QML）布局与自定义组件。配色主题由 `everforest-themes` 生成，**本目录只管行为与结构**，不再修改 YASB 本体（`library.zip`）。

## 目录结构

| 路径 | 说明 |
| --- | --- |
| `config.yaml` | 34px 顶部状态栏配置（左：`GlazewmWorkspaces` / `Taskbar`；中：`CenterCluster`；右：`RightCluster`） |
| `layouts/everforest.qml` | 贴顶全宽 + 底部 1px 边框 + 左右 14px 内边距 |
| `widgets/CenterCluster/` | 锁定 `Clock` 在屏幕几何正中央；左贴 `Notifications`（呼吸点群，仅新通知闪 3 次），右贴极简 `AudioVisualizer` |
| `widgets/RightCluster/` | 右侧复合容器：平时紧凑底条（`b-underline`），悬停整区展开数值；点击悬停时浮现的小圆点可**固定详细模式** |
| `widgets/Clock/` | 极简时钟（`HH:mm`，点击切换 `HH:mm:ss`，无日期无弹窗） |
| `widgets/Notifications/` | 呼吸点群（无通知 1 颗淡灰点；有通知 1~3 颗绿点；免打扰空心环），点击弹出原生分组通知中心 |
| `widgets/AudioVisualizer/` | 极简 7 根圆角细竖条（无底色、鼠尾草绿两端淡出，静音隐藏） |
| `widgets/GlazewmWorkspaces/` | 独立圆角胶囊工作区（激活且有窗=绿底深字，激活空=绿字灰底），支持滚轮切换 |
| `widgets/Taskbar/` | 无外框透明底 + 图标下移 2px + 底部鼠尾草绿激活指示条（保留 `TaskbarPreview.qml`） |
| `widgets/Obs/` | 基于原生 `ObsStudio` 服务（密码从 `.env` 的 `OBS_PASSWORD` 读取）；未开 OBS 隐藏 |
| `widgets/Sta1nUsage/` | 饼干图标 + 7 天额度 %（`Process` 调 `scripts/sta1n_fetch.py`，保留代理探测） |
| `widgets/Volume/` | 原生音量混音弹窗 + 底部进度槽 |
| `widgets/Cpu/` / `Gpu/` / `Memory/` | 紧凑态 `[C]`/`[G]`/`[M]` 细框字母 + 底条进度（无弹窗）；左键切温度/百分比 |
| `widgets/Bluetooth/` | 极简蓝牙图标 + 底条（已对双模耳机同名伴生条目去重）；左键设备面板，右键开关 |
| `widgets/Network/` | 保留原生 Wi-Fi 扫描连接面板 + 信号强度底条（有外网绿 / 无外网红 / 断开灰） |
| `widgets/Battery/` | 电量/充电闪电图标 + 电量底条 + 原生耗电曲线弹窗 |
| `scripts/sta1n_fetch.py` | STA1N 接口拉取脚本（Token 读取 `~/.config/yasb/scripts/sta1n_token.txt`） |
| `temp-helper/` | PawnIO 温度 Helper（Intel Panther Lake X7 358H + Arc B390）：`temp_helper.py`、`install_task.ps1`、`IntelMSR.bin`、`IntelMCHBAR.bin` |

> ⚠️ `themes/everforest.qml` **不归本目录管** —— 由 `everforest-themes` 的 `src/yasb_theme.qml` 渲染后直接写入 `~\.config\yasb\themes\everforest.qml`。

## 部署

```powershell
cd %USERPROFILE%\Projects\dotfiles-backup
.\sync-dotfiles.ps1
```

## 本机需单独准备的敏感/提权项（不入库）

1. **`~\.config\yasb\.env`**：写入 `OBS_PASSWORD=<你的 obs-websocket 密码>`
2. **`~\.config\yasb\scripts\sta1n_token.txt`**：一行纯文本 System Access Token
3. **真实温度 Helper（可选，需管理员执行一次）**：
   前提：本机已安装 PawnIO 2.x（`C:\Program Files\PawnIO\PawnIOLib.dll`）。
   在管理员 PowerShell 中运行：
   ```powershell
   & "$env:USERPROFILE\.config\yasb\temp-helper\install_task.ps1"
   ```
   会注册开机自启的最高权限计划任务 `YASBTempHelper`，每 2 秒原子写入 `temps.json` 供非提权的 YASB 读取。
