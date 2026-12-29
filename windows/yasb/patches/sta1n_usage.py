# -*- coding: utf-8 -*-
"""STA1N API 订阅用量组件（注入 yasb 的 lib/library.zip）。

设计
----
- 状态栏外显：饼干图标 + 每 7 天额度已用百分比（如 `35.1%`；无周期限制时回退为总额度），
  图标按该额度使用率变色（low / medium / high / critical），数字保持米白，
  与 CPU/GPU/内存/电池同款胶囊风格。
- 二级菜单（点击左键弹出 PopupWidget）：
  - 套餐标题（如 Pro）、生效/优先状态、手动刷新按钮、打开钱包页按钮
  - 每 7 天额度进度条（已用 / 总额、百分比、重置倒计时）
  - 总额度进度条（已用 / 总额、百分比、到期倒计时）
  - 钱包余额 / 总用量 / API 请求数
  - 错误提示（缺少 Token、请求失败等）

凭据
----
默认从 `~/.config/yasb/scripts/sta1n_token.txt` 读取 System Access Token
（一行纯文本，**切勿提交进 git**）。可在 config.yaml 通过 `token_file` 覆盖。

安装方式
--------
由同目录 `install_patches.py` 注入到：

    <yasb>/lib/library.zip  ->  core/widgets/yasb/sta1n_usage.py

config.yaml 里配置 `type: yasb.sta1n_usage.Sta1nUsageWidget`。
"""

from __future__ import annotations

import json
import logging
import math
import threading
import time
import urllib.error
import urllib.request
import webbrowser
from pathlib import Path
from typing import Any

from pydantic import Field
from PyQt6.QtCore import Qt, QTimer, pyqtSignal
from PyQt6.QtWidgets import QFrame, QGridLayout, QHBoxLayout, QLabel, QPushButton, QVBoxLayout

from core.utils.qobject import is_valid_qobject
from core.utils.tooltip import set_tooltip
from core.utils.utilities import PopupWidget, refresh_widget_style
from core.validation.widgets.base_model import (
    CallbacksConfig,
    CustomBaseModel,
    KeybindingConfig,
)
from core.widgets.base import BaseWidget

logger = logging.getLogger("sta1n_usage")

DEFAULT_BASE_URL = "https://sta1n.ai"
DEFAULT_TOKEN_FILE = str(Path.home() / ".config" / "yasb" / "scripts" / "sta1n_token.txt")
# quota -> 🍪 的换算（500000 / 10 = 50000，启动时若 /api/status 可用会动态更新）
DEFAULT_QUOTA_PER_COOKIE = 50000.0
DEFAULT_COOKIE_ICON = "\U000F0198"  # nf-md-cookie (已用字体预览确认；之前 F019A 是 md-cow)


class Sta1nCallbacksConfig(CallbacksConfig):
    on_left: str = "toggle_menu"
    on_middle: str = "refresh"
    on_right: str = "open_wallet"


class Sta1nMenuConfig(CustomBaseModel):
    blur: bool = True
    round_corners: bool = True
    round_corners_type: str = "normal"
    border_color: str = "System"
    alignment: str = "right"
    direction: str = "down"
    offset_top: int = 6
    offset_left: int = 0


class Sta1nThresholdsConfig(CustomBaseModel):
    medium: float = Field(default=50, ge=0, le=100)
    high: float = Field(default=75, ge=0, le=100)
    critical: float = Field(default=90, ge=0, le=100)


class Sta1nUsageConfig(CustomBaseModel):
    label: str = f"<span class='icon'>{DEFAULT_COOKIE_ICON}</span> {{percent}}%"
    label_alt: str = f"<span class='icon'>{DEFAULT_COOKIE_ICON}</span> {{plan}} {{percent}}%"
    base_url: str = DEFAULT_BASE_URL
    token_file: str = DEFAULT_TOKEN_FILE
    update_interval: int = Field(default=300000, ge=10000, le=3600000)
    timeout: float = Field(default=8.0, ge=1.0, le=30.0)
    tooltip: bool = True
    thresholds: Sta1nThresholdsConfig = Sta1nThresholdsConfig()
    menu: Sta1nMenuConfig = Sta1nMenuConfig()
    keybindings: list[KeybindingConfig] = []
    callbacks: Sta1nCallbacksConfig = Sta1nCallbacksConfig()


def _detect_proxies() -> dict[str, str]:
    """探测 HTTP/HTTPS 代理，绕过 Python urllib 的一个经典坑：

    当 Windows 用户环境变量只设了 `NO_PROXY` 而没设 `HTTP_PROXY`/`HTTPS_PROXY`
    时（从桌面/启动器启动的 GUI 进程就是这样），`urllib.request.getproxies()`
    会因为 `getproxies_environment()` 返回了非空字典 `{'no': ...}` 而**直接
    跳过** `getproxies_registry()`，导致实际上没有使用任何代理。
    """
    env_proxies = urllib.request.getproxies_environment()
    reg_proxies = (
        urllib.request.getproxies_registry()
        if hasattr(urllib.request, "getproxies_registry")
        else {}
    )
    # 以注册表系统代理打底，环境变量中有显式 http/https 时覆盖
    proxies: dict[str, str] = {}
    proxies.update(reg_proxies)
    proxies.update(env_proxies)

    # 兜底：若仍没有 http/https 代理，探测本机 Clash 常见端口 7890
    if not proxies.get("https") and not proxies.get("http"):
        import socket

        try:
            with socket.create_connection(("127.0.0.1", 7890), timeout=0.2):
                proxies["http"] = "http://127.0.0.1:7890"
                proxies["https"] = "http://127.0.0.1:7890"
        except OSError:
            pass
    return proxies


def _http_get_json(url: str, headers: dict[str, str], timeout: float) -> dict[str, Any]:
    req = urllib.request.Request(url, headers=headers)
    proxies = _detect_proxies()
    logger.debug("sta1n_usage proxies=%r url=%s", proxies, url)
    if proxies.get("https") or proxies.get("http"):
        opener = urllib.request.build_opener(urllib.request.ProxyHandler(proxies))
    else:
        opener = urllib.request.build_opener()
    with opener.open(req, timeout=timeout) as resp:
        return json.loads(resp.read().decode("utf-8", "replace"))


def _fmt_number(value: float, decimals: int = 2) -> str:
    if decimals == 0:
        return f"{int(round(value)):,}"
    text = f"{value:,.{decimals}f}"
    if "." in text:
        text = text.rstrip("0").rstrip(".")
    return text


def _fmt_remaining(target_ts: int, now_ts: float) -> str:
    if target_ts <= 0:
        return "-"
    diff = int(target_ts - now_ts)
    if diff <= 0:
        return "即将重置"
    mins = diff // 60
    days, rem_m = divmod(mins, 1440)
    hours, minutes = divmod(rem_m, 60)
    if mins == 0:
        return "不足 1 分钟"
    if days > 0:
        return f"{days}天{hours}小时{minutes}分钟"
    if hours > 0:
        return f"{hours}小时{minutes}分钟"
    return f"{minutes}分钟"


def _fmt_period_label(period_seconds: int) -> str:
    if period_seconds <= 0:
        return "总额度"
    if period_seconds % 86400 == 0:
        return f"每{period_seconds // 86400}天额度"
    if period_seconds % 3600 == 0:
        return f"每{period_seconds // 3600}小时额度"
    if period_seconds % 60 == 0:
        return f"每{period_seconds // 60}分钟额度"
    return f"每{period_seconds}秒额度"


class UsageBar(QFrame):
    """圆角进度条，颜色由 CSS 的 .progress.<level> .fill 控制。"""

    def __init__(self, value: float = 0.0, level: str = "low", parent=None):
        super().__init__(parent)
        self._value = max(0.0, min(100.0, value))
        self.setProperty("class", f"progress {level}")
        self._fill = QFrame(self)
        self._fill.setProperty("class", "fill")
        self._update_fill()

    def set_value(self, value: float, level: str) -> None:
        self._value = max(0.0, min(100.0, value))
        new_cls = f"progress {level}"
        if self.property("class") != new_cls:
            self.setProperty("class", new_cls)
            refresh_widget_style(self)
            refresh_widget_style(self._fill)
        self._update_fill()

    def _update_fill(self) -> None:
        w = self.width()
        h = self.height()
        if w <= 0 or h <= 0:
            return
        fill_w = int(round(w * (self._value / 100.0)))
        if self._value > 0 and fill_w < 4:
            fill_w = 4
        self._fill.setGeometry(0, 0, min(w, fill_w), h)

    def resizeEvent(self, event) -> None:
        super().resizeEvent(event)
        self._update_fill()


class Sta1nUsageWidget(BaseWidget):
    validation_schema = Sta1nUsageConfig

    _data_ready = pyqtSignal(dict)
    _fetch_failed = pyqtSignal(str)

    def __init__(self, config: Sta1nUsageConfig):
        super().__init__(timer_interval=0, class_name="sta1n-usage-widget")
        self.config = config
        self._show_alt_label = False
        self._fetching = False
        self._data: dict[str, Any] | None = None
        self._error: str | None = None
        self._last_updated: float = 0.0
        self._quota_per_cookie: float = DEFAULT_QUOTA_PER_COOKIE
        self._cookie_symbol: str = "🍪"

        self._menu: PopupWidget | None = None
        self._menu_plan_label: QLabel | None = None
        self._menu_badge_label: QLabel | None = None
        self._menu_status_label: QLabel | None = None
        self._menu_bars_layout: QVBoxLayout | None = None
        self._menu_bar_widgets: dict[str, dict[str, Any]] = {}
        self._menu_expire_label: QLabel | None = None
        self._menu_balance_val: QLabel | None = None
        self._menu_used_val: QLabel | None = None
        self._menu_req_val: QLabel | None = None
        self._menu_updated_label: QLabel | None = None
        self._menu_error_label: QLabel | None = None
        self._menu_refresh_btn: QPushButton | None = None

        self._init_container()
        self.build_widget_label(self.config.label, self.config.label_alt)

        self.register_callback("toggle_menu", self._toggle_menu)
        self.register_callback("toggle_label", self._toggle_label)
        self.register_callback("refresh", self._refresh_now)
        self.register_callback("open_wallet", self._open_wallet)

        self.callback_left = self.config.callbacks.on_left
        self.callback_middle = self.config.callbacks.on_middle
        self.callback_right = self.config.callbacks.on_right

        self._data_ready.connect(self._on_data)
        self._fetch_failed.connect(self._on_error)

        self._update_bar_labels()

        self._poll_timer = QTimer(self)
        self._poll_timer.setInterval(self.config.update_interval)
        self._poll_timer.timeout.connect(self._refresh_now)
        self._poll_timer.start()

        # 弹窗打开期间每秒刷新一次倒计时文本
        self._tick_timer = QTimer(self)
        self._tick_timer.setInterval(1000)
        self._tick_timer.timeout.connect(self._on_countdown_tick)

        QTimer.singleShot(200, self._refresh_now)

    def _level_for_percent(self, percent: float) -> str:
        t = self.config.thresholds
        if percent >= t.critical:
            return "critical"
        if percent >= t.high:
            return "high"
        if percent >= t.medium:
            return "medium"
        return "low"

    def _load_token(self) -> str:
        path = Path(self.config.token_file).expanduser()
        if not path.exists():
            raise FileNotFoundError(f"未找到 Token 文件：{path}")
        raw = path.read_text(encoding="utf-8").strip()
        if raw.lower().startswith("bearer "):
            raw = raw[7:].strip()
        if not raw:
            raise ValueError(f"Token 文件为空：{path}")
        return raw

    def _refresh_now(self) -> None:
        if self._fetching:
            return
        self._fetching = True
        if is_valid_qobject(self._menu_refresh_btn):
            self._menu_refresh_btn.setEnabled(False)
        thread = threading.Thread(target=self._fetch_worker, daemon=True)
        thread.start()

    def _fetch_worker(self) -> None:
        try:
            token = self._load_token()
            base = self.config.base_url.rstrip("/")
            headers = {
                "Authorization": f"Bearer {token}",
                "Accept": "application/json",
                "User-Agent": "yasb-sta1n-usage/1.0",
            }
            timeout = self.config.timeout

            sub_resp = _http_get_json(f"{base}/api/subscription/self", headers, timeout)
            if not sub_resp.get("success"):
                raise RuntimeError(sub_resp.get("message") or "订阅接口返回失败")

            user_resp = _http_get_json(f"{base}/api/user/self", headers, timeout)
            if not user_resp.get("success"):
                raise RuntimeError(user_resp.get("message") or "用户接口返回失败")

            plan_titles: dict[int, str] = {}
            try:
                plans_resp = _http_get_json(f"{base}/api/subscription/plans", headers, timeout)
                if plans_resp.get("success"):
                    for item in plans_resp.get("data") or []:
                        plan = item.get("plan") or {}
                        if "id" in plan and plan.get("title"):
                            plan_titles[int(plan["id"])] = str(plan["title"])
            except Exception as exc:
                logger.debug("fetch plans failed: %s", exc)

            quota_per_cookie = self._quota_per_cookie
            cookie_symbol = self._cookie_symbol
            try:
                status_resp = _http_get_json(f"{base}/api/status", {"Accept": "application/json"}, timeout)
                if status_resp.get("success"):
                    st = status_resp.get("data") or {}
                    qpu = float(st.get("quota_per_unit") or 500000)
                    rate = float(st.get("custom_currency_exchange_rate") or st.get("usd_exchange_rate") or 10)
                    if qpu > 0 and rate > 0:
                        quota_per_cookie = qpu / rate
                    sym = str(st.get("custom_currency_symbol") or "").strip()
                    if sym:
                        cookie_symbol = sym
            except Exception as exc:
                logger.debug("fetch status failed: %s", exc)

            payload = self._parse_payload(
                sub_resp.get("data") or {},
                user_resp.get("data") or {},
                plan_titles,
                quota_per_cookie,
                cookie_symbol,
            )
            self._data_ready.emit(payload)
        except urllib.error.HTTPError as exc:
            self._fetch_failed.emit(f"HTTP {exc.code}（请检查 Token 是否有效）")
        except Exception as exc:
            self._fetch_failed.emit(str(exc))

    def _parse_payload(
        self,
        sub_data: dict[str, Any],
        user_data: dict[str, Any],
        plan_titles: dict[int, str],
        quota_per_cookie: float,
        cookie_symbol: str,
    ) -> dict[str, Any]:
        now_ts = time.time()
        all_subs = sub_data.get("all_subscriptions") or sub_data.get("subscriptions") or []
        active_subs = []
        for entry in all_subs:
            sub = entry.get("subscription") or {}
            if sub.get("status") == "active" and (sub.get("end_time", 0) == 0 or sub.get("end_time", 0) > now_ts):
                active_subs.append(sub)
        active_subs.sort(key=lambda s: int(bool(s.get("is_preferred"))), reverse=True)

        chosen = active_subs[0] if active_subs else None
        bars: list[dict[str, Any]] = []
        plan_name = "无订阅"
        is_preferred = False
        end_time = 0
        primary_pct = 0.0
        has_active = chosen is not None

        if chosen:
            plan_id = int(chosen.get("plan_id") or 0)
            plan_name = plan_titles.get(plan_id) or f"Plan #{plan_id}"
            is_preferred = bool(chosen.get("is_preferred"))
            end_time = int(chosen.get("end_time") or 0)
            start_time = int(chosen.get("start_time") or 0)

            for ql in chosen.get("quota_limits") or []:
                period = int(ql.get("period_seconds") or 0)
                total_q = float(ql.get("amount_total") or 0)
                used_q = max(0.0, float(ql.get("amount_used") or 0))
                pct = 0.0 if total_q <= 0 else max(0.0, min(100.0, used_q / total_q * 100.0))
                reset_ts = int((ql.get("last_reset_time") or start_time) + period) if period > 0 else 0
                bars.append(
                    {
                        "key": f"period_{period}",
                        "label": _fmt_period_label(period),
                        "used": used_q / quota_per_cookie,
                        "total": total_q / quota_per_cookie,
                        "percent": round(pct, 1),
                        "reset_ts": reset_ts if 0 < reset_ts < end_time else 0,
                        "period": period,
                    }
                )

            total_q = float(chosen.get("amount_total") or 0)
            used_q = max(0.0, float(chosen.get("amount_used") or 0))
            total_pct = 0.0 if total_q <= 0 else max(0.0, min(100.0, used_q / total_q * 100.0))
            bars.append(
                {
                    "key": "total",
                    "label": "总额度",
                    "used": used_q / quota_per_cookie,
                    "total": total_q / quota_per_cookie,
                    "percent": round(total_pct, 1),
                    "reset_ts": 0,
                    "period": math.inf,
                }
            )
            bars.sort(key=lambda b: b["period"])

            # 外显优先级：优先选 7 天额度（604800s），其次最短周期额度，最后回退到总额度
            primary_bar = next(
                (b for b in bars if b["period"] == 604800),
                bars[0],
            )
            primary_pct = primary_bar["percent"]
            primary_label = primary_bar["label"]
        else:
            total_pct = 0.0
            primary_label = "总额度"

        balance = float(user_data.get("quota") or 0) / quota_per_cookie
        used_total = float(user_data.get("used_quota") or 0) / quota_per_cookie
        requests = int(user_data.get("request_count") or 0)

        return {
            "has_active": has_active,
            "plan": plan_name,
            "is_preferred": is_preferred,
            "billing_preference": str(sub_data.get("billing_preference") or ""),
            "percent": round(primary_pct, 1),
            "primary_label": primary_label,
            "total_percent": round(total_pct, 1),
            "end_time": end_time,
            "bars": bars,
            "balance": balance,
            "used_total": used_total,
            "requests": requests,
            "quota_per_cookie": quota_per_cookie,
            "cookie_symbol": cookie_symbol,
            "fetched_at": now_ts,
        }

    def _on_data(self, payload: dict[str, Any]) -> None:
        self._fetching = False
        self._error = None
        self._data = payload
        self._quota_per_cookie = payload["quota_per_cookie"]
        self._cookie_symbol = payload["cookie_symbol"]
        self._last_updated = payload["fetched_at"]
        if is_valid_qobject(self._menu_refresh_btn):
            self._menu_refresh_btn.setEnabled(True)
        self._update_bar_labels()
        self._sync_menu()

    def _on_error(self, message: str) -> None:
        self._fetching = False
        self._error = message
        logger.warning("sta1n_usage fetch error: %s", message)
        if is_valid_qobject(self._menu_refresh_btn):
            self._menu_refresh_btn.setEnabled(True)
        self._update_bar_labels()
        self._sync_menu()

    def _set_icon_status(self, status: str) -> None:
        for label in (*self._widgets, *self._widgets_alt):
            classes = (label.property("class") or "").split()
            if "icon" not in classes:
                continue
            kept = [c for c in classes if not c.startswith("status-")]
            new_cls = " ".join(kept + [f"status-{status}"])
            if label.property("class") != new_cls:
                label.setProperty("class", new_cls)
                refresh_widget_style(label)

    def _format_label_parts(self, template: str, values: dict[str, str]) -> list[str]:
        import re

        parts = re.split(r"(<span.*?>.*?</span>)", template)
        result = []
        for part in parts:
            part = part.strip()
            if not part:
                continue
            if part.startswith("<span") and part.endswith("</span>"):
                inner = re.sub(r"<span.*?>|</span>", "", part)
                result.append(inner.format(**values))
            else:
                result.append(part.format(**values))
        return result

    def _update_bar_labels(self) -> None:
        if self._data is None:
            pct_str = "--"
            total_pct_str = "--"
            plan_str = "STA1N"
            balance_str = "--"
            status = "idle"
            tip = f"STA1N 订阅：{self._error}" if self._error else "STA1N 订阅：加载中..."
        elif not self._data["has_active"]:
            pct_str = "--"
            total_pct_str = "--"
            plan_str = "无订阅"
            balance_str = _fmt_number(self._data["balance"], 2)
            status = "idle"
            tip = f"无活跃订阅\n钱包余额：{balance_str}"
        else:
            d = self._data
            pct_str = f"{d['percent']:.1f}"
            total_pct_str = f"{d.get('total_percent', d['percent']):.1f}"
            primary_label = d.get("primary_label", "每7天额度")
            plan_str = d["plan"]
            balance_str = _fmt_number(d["balance"], 2)
            status = self._level_for_percent(d["percent"])
            tip = f"{plan_str} · {primary_label}已用 {pct_str}%\n总额度已用 {total_pct_str}%\n钱包余额：{balance_str}"
            if self._error:
                tip += f"\n(上次更新失败：{self._error})"

        values = {
            "percent": pct_str,
            "total_percent": total_pct_str,
            "plan": plan_str,
            "balance": balance_str,
        }

        for widget, text in zip(self._widgets, self._format_label_parts(self.config.label, values)):
            if "icon" not in (widget.property("class") or "").split():
                widget.setText(text)
            widget.setVisible(not self._show_alt_label)

        for widget, text in zip(self._widgets_alt, self._format_label_parts(self.config.label_alt, values)):
            if "icon" not in (widget.property("class") or "").split():
                widget.setText(text)
            widget.setVisible(self._show_alt_label)

        self._set_icon_status(status)

        if self.config.tooltip:
            set_tooltip(self, tip)

    def _toggle_label(self) -> None:
        self._show_alt_label = not self._show_alt_label
        self._update_bar_labels()

    def _open_wallet(self) -> None:
        webbrowser.open(f"{self.config.base_url.rstrip('/')}/wallet")

    def _toggle_menu(self) -> None:
        if is_valid_qobject(self._menu) and self._menu.isVisible():
            self._menu.hide_animated()
            self._tick_timer.stop()
        else:
            self._show_menu()

    def _show_menu(self) -> None:
        if not is_valid_qobject(self._menu):
            self._build_menu()
        self._sync_menu()
        mc = self.config.menu
        self._menu.setPosition(
            alignment=mc.alignment,
            direction=mc.direction,
            offset_left=mc.offset_left,
            offset_top=mc.offset_top,
        )
        self._menu.show()
        self._tick_timer.start()

    def _on_countdown_tick(self) -> None:
        if not is_valid_qobject(self._menu) or not self._menu.isVisible():
            self._tick_timer.stop()
            return
        self._update_countdown_labels()

    def _build_menu(self) -> None:
        mc = self.config.menu
        popup = PopupWidget(
            self,
            blur=mc.blur,
            round_corners=mc.round_corners,
            round_corners_type=mc.round_corners_type,
            border_color=mc.border_color,
            persistent=True,
        )
        popup.setProperty("class", "sta1n-usage-menu")
        self._menu = popup

        root = QVBoxLayout()
        root.setContentsMargins(16, 14, 16, 14)
        root.setSpacing(12)
        popup.setLayout(root)

        # 头部：标题 + 钱包按钮 + 刷新按钮
        header = QFrame()
        header.setProperty("class", "header")
        hl = QHBoxLayout(header)
        hl.setContentsMargins(0, 0, 0, 0)
        hl.setSpacing(8)

        title = QLabel("STA1N 订阅")
        title.setProperty("class", "text")
        hl.addWidget(title)
        hl.addStretch()

        wallet_btn = QPushButton("\U000F0584")  # nf-md-wallet (钱包图标)
        wallet_btn.setProperty("class", "icon-btn")
        wallet_btn.setCursor(Qt.CursorShape.PointingHandCursor)
        set_tooltip(wallet_btn, "打开 sta1n.ai/wallet")
        wallet_btn.clicked.connect(self._open_wallet)
        hl.addWidget(wallet_btn)

        refresh_btn = QPushButton("\U000F0450")  # nf-md-refresh
        refresh_btn.setProperty("class", "icon-btn")
        refresh_btn.setCursor(Qt.CursorShape.PointingHandCursor)
        set_tooltip(refresh_btn, "立即刷新")
        refresh_btn.clicked.connect(self._refresh_now)
        self._menu_refresh_btn = refresh_btn
        hl.addWidget(refresh_btn)

        root.addWidget(header)

        # 错误条（平时隐藏）
        err = QLabel("")
        err.setProperty("class", "error-banner")
        err.setWordWrap(True)
        err.hide()
        self._menu_error_label = err
        root.addWidget(err)

        # 套餐主卡片
        plan_card = QFrame()
        plan_card.setProperty("class", "plan-card")
        pl = QVBoxLayout(plan_card)
        pl.setContentsMargins(12, 10, 12, 12)
        pl.setSpacing(10)

        plan_top = QHBoxLayout()
        plan_top.setContentsMargins(0, 0, 0, 0)
        plan_top.setSpacing(6)

        plan_lbl = QLabel("加载中...")
        plan_lbl.setProperty("class", "plan-name")
        self._menu_plan_label = plan_lbl
        plan_top.addWidget(plan_lbl)

        status_lbl = QLabel("")
        status_lbl.setProperty("class", "plan-status")
        self._menu_status_label = status_lbl
        plan_top.addWidget(status_lbl)

        plan_top.addStretch()

        badge_lbl = QLabel("优先使用中")
        badge_lbl.setProperty("class", "badge")
        badge_lbl.hide()
        self._menu_badge_label = badge_lbl
        plan_top.addWidget(badge_lbl)

        pl.addLayout(plan_top)

        bars_layout = QVBoxLayout()
        bars_layout.setContentsMargins(0, 0, 0, 0)
        bars_layout.setSpacing(10)
        self._menu_bars_layout = bars_layout
        self._menu_bar_widgets = {}
        pl.addLayout(bars_layout)

        expire_row = QHBoxLayout()
        expire_row.setContentsMargins(0, 4, 0, 0)
        expire_title = QLabel("到期时间")
        expire_title.setProperty("class", "meta-label")
        expire_val = QLabel("-")
        expire_val.setProperty("class", "meta-value")
        self._menu_expire_label = expire_val
        expire_row.addWidget(expire_title)
        expire_row.addStretch()
        expire_row.addWidget(expire_val)
        pl.addLayout(expire_row)

        root.addWidget(plan_card)

        # 底部钱包三栏统计
        stats_grid = QGridLayout()
        stats_grid.setContentsMargins(0, 0, 0, 0)
        stats_grid.setHorizontalSpacing(8)
        stats_grid.setVerticalSpacing(0)

        def _make_stat(label_text: str) -> tuple[QFrame, QLabel]:
            box = QFrame()
            box.setProperty("class", "stat-box")
            bl = QVBoxLayout(box)
            bl.setContentsMargins(10, 8, 10, 8)
            bl.setSpacing(2)
            lbl = QLabel(label_text)
            lbl.setProperty("class", "stat-label")
            val = QLabel("-")
            val.setProperty("class", "stat-value")
            bl.addWidget(lbl)
            bl.addWidget(val)
            return box, val

        bal_box, self._menu_balance_val = _make_stat("钱包余额")
        used_box, self._menu_used_val = _make_stat("总用量")
        req_box, self._menu_req_val = _make_stat("API 请求")
        stats_grid.addWidget(bal_box, 0, 0)
        stats_grid.addWidget(used_box, 0, 1)
        stats_grid.addWidget(req_box, 0, 2)
        root.addLayout(stats_grid)

        # 页脚更新时间
        updated = QLabel("")
        updated.setProperty("class", "footer")
        updated.setAlignment(Qt.AlignmentFlag.AlignRight)
        self._menu_updated_label = updated
        root.addWidget(updated)

        popup.adjustSize()

    def _clear_bars(self) -> None:
        if self._menu_bars_layout is None:
            return
        while self._menu_bars_layout.count():
            item = self._menu_bars_layout.takeAt(0)
            w = item.widget()
            if w is not None:
                w.deleteLater()
        self._menu_bar_widgets.clear()

    def _ensure_bar_rows(self, bars: list[dict[str, Any]]) -> None:
        if self._menu_bars_layout is None:
            return
        keys = [b["key"] for b in bars]
        if list(self._menu_bar_widgets.keys()) == keys:
            return
        self._clear_bars()
        for bar_info in bars:
            container = QFrame()
            container.setProperty("class", "quota-section")
            vl = QVBoxLayout(container)
            vl.setContentsMargins(0, 0, 0, 0)
            vl.setSpacing(4)

            top = QHBoxLayout()
            top.setContentsMargins(0, 0, 0, 0)
            top.setSpacing(6)

            name_lbl = QLabel(bar_info["label"])
            name_lbl.setProperty("class", "quota-label")
            amt_lbl = QLabel("")
            amt_lbl.setProperty("class", "quota-amount")
            pct_lbl = QLabel("")
            pct_lbl.setProperty("class", "quota-percent")

            top.addWidget(name_lbl)
            top.addWidget(amt_lbl)
            top.addStretch()
            top.addWidget(pct_lbl)
            vl.addLayout(top)

            bar = UsageBar(bar_info["percent"], self._level_for_percent(bar_info["percent"]))
            bar.setFixedHeight(6)
            vl.addWidget(bar)

            hint_lbl = QLabel("")
            hint_lbl.setProperty("class", "meta-label")
            vl.addWidget(hint_lbl)

            self._menu_bars_layout.addWidget(container)
            self._menu_bar_widgets[bar_info["key"]] = {
                "name": name_lbl,
                "amount": amt_lbl,
                "percent": pct_lbl,
                "bar": bar,
                "hint": hint_lbl,
                "reset_ts": bar_info["reset_ts"],
            }

    def _update_countdown_labels(self) -> None:
        if not self._data:
            return
        now_ts = time.time()
        for info in self._menu_bar_widgets.values():
            reset_ts = info.get("reset_ts") or 0
            if reset_ts > 0:
                info["hint"].setText(f"重置 {_fmt_remaining(reset_ts, now_ts)}")
            else:
                info["hint"].setText("订阅到期前有效")

        if is_valid_qobject(self._menu_expire_label):
            end_ts = self._data.get("end_time") or 0
            if self._data["has_active"] and end_ts > 0:
                self._menu_expire_label.setText(f"剩余 {_fmt_remaining(end_ts, now_ts)}")
            else:
                self._menu_expire_label.setText("-")

    def _sync_menu(self) -> None:
        if not is_valid_qobject(self._menu):
            return

        if is_valid_qobject(self._menu_error_label):
            if self._error:
                self._menu_error_label.setText(self._error)
                self._menu_error_label.show()
            else:
                self._menu_error_label.hide()

        d = self._data
        if d is None:
            self._menu_plan_label.setText("等待数据" if not self._error else "加载失败")
            self._menu_status_label.setText("")
            self._menu_badge_label.hide()
            self._menu.adjustSize()
            return

        if d["has_active"]:
            self._menu_plan_label.setText(d["plan"])
            self._menu_status_label.setText("生效")
            self._menu_badge_label.setVisible(bool(d["is_preferred"]))
            self._ensure_bar_rows(d["bars"])
            for bar_info in d["bars"]:
                w = self._menu_bar_widgets[bar_info["key"]]
                level = self._level_for_percent(bar_info["percent"])
                w["name"].setText(bar_info["label"])
                if bar_info["total"] <= 0:
                    w["amount"].setText("无限")
                    w["percent"].setText("")
                else:
                    w["amount"].setText(
                        f"{_fmt_number(bar_info['used'], 2)} / {_fmt_number(bar_info['total'], 0)}"
                    )
                    w["percent"].setText(f"{bar_info['percent']:.1f}%")
                pct_cls = f"quota-percent status-{level}"
                if w["percent"].property("class") != pct_cls:
                    w["percent"].setProperty("class", pct_cls)
                    refresh_widget_style(w["percent"])
                w["bar"].set_value(bar_info["percent"], level)
                w["reset_ts"] = bar_info["reset_ts"]
        else:
            self._menu_plan_label.setText("无活跃订阅")
            self._menu_status_label.setText("")
            self._menu_badge_label.hide()
            self._clear_bars()

        self._menu_balance_val.setText(_fmt_number(d["balance"], 2))
        self._menu_used_val.setText(_fmt_number(d["used_total"], 2))
        self._menu_req_val.setText(_fmt_number(d["requests"], 0))

        self._update_countdown_labels()

        if is_valid_qobject(self._menu_updated_label) and self._last_updated > 0:
            ts_str = time.strftime("%H:%M:%S", time.localtime(self._last_updated))
            self._menu_updated_label.setText(f"更新于 {ts_str}")

        self._menu.adjustSize()
