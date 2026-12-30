#!/usr/bin/env python3
"""YASB 上 OBS 组件的点击动作。

用法：
    obs_action.py left    未录制 → 开始录制；录制中 → 暂停 / 恢复
    obs_action.py right   录制中 → 停止录制

依赖同目录的 obs_status.py 提供的配置读取、认证与请求封装。
OBS 未运行（连不上 WebSocket）时静默返回，不弹任何错误。

**不再自动打开录像目录**（2026-11-16 去掉）。原来右键停止后会打开
`D:/Videos/素材` 并选中最新的 mp4，但现在：

- Celeste 的录像已迁到 `D:/Videos/Celeste/素材`，`D:/Videos/素材` 只剩历史 CATO 录像，
  打开的是一个过时的地方；
- 查看 / 归档 / 生成时间线统一交给 CeleClip（`~/Projects/CeleClip/tui`），
  它有一键精确到文件的「打开文件夹」。

去掉这段还顺带修掉一个老问题：以前 `main()` 一进来就 `connect()`，OBS 没开时
直接 `return 1`，右键点下去什么都不会发生（见 dotfiles-backup STATE 未完成第 4 条）。
"""

from __future__ import annotations

import sys

from obs_status import connect, load_obs_config, request


def main() -> int:
    action = sys.argv[1].lower() if len(sys.argv) > 1 else "left"
    host, port, password = load_obs_config()

    try:
        ws = connect(host, port, password)
    except Exception:
        return 1  # OBS 没开 / websocket 没启用：静默失败

    try:
        if action == "left":
            status = request(ws, "GetRecordStatus", "before")
            if status.get("outputActive"):
                request(ws, "ToggleRecordPause", "act")  # 暂停 / 恢复
            else:
                request(ws, "StartRecord", "act")        # 开始录制
        elif action == "right":
            status = request(ws, "GetRecordStatus", "before")
            if status.get("outputActive"):
                request(ws, "StopRecord", "act")
    except Exception:
        return 1
    finally:
        try:
            ws.close()
        except Exception:
            pass
    return 0


if __name__ == "__main__":
    sys.exit(main())
