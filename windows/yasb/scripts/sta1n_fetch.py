# -*- coding: utf-8 -*-
"""为 YASB 3 Sta1nUsage QML 组件提供 HTTP JSON 拉取（保留系统代理探测逻辑）。

输出单行 JSON 到 stdout，供 Process { format: "json" } 消费。
Token 从 ~/.config/yasb/scripts/sta1n_token.txt 读取（不入库）。
"""

from __future__ import annotations

import json
import math
import socket
import sys
import time
import urllib.error
import urllib.request
from pathlib import Path
from typing import Any

if hasattr(sys.stdout, "reconfigure"):
    sys.stdout.reconfigure(encoding="utf-8")

DEFAULT_BASE_URL = "https://sta1n.ai"
DEFAULT_TOKEN_FILE = Path.home() / ".config" / "yasb" / "scripts" / "sta1n_token.txt"
DEFAULT_TIMEOUT = 8.0


def _detect_proxies() -> dict[str, str]:
    env_proxies = urllib.request.getproxies_environment()
    reg_proxies = (
        urllib.request.getproxies_registry()
        if hasattr(urllib.request, "getproxies_registry")
        else {}
    )
    proxies: dict[str, str] = {}
    proxies.update(reg_proxies)
    proxies.update(env_proxies)

    if not proxies.get("https") and not proxies.get("http"):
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
    if proxies.get("https") or proxies.get("http"):
        opener = urllib.request.build_opener(urllib.request.ProxyHandler(proxies))
    else:
        opener = urllib.request.build_opener()
    with opener.open(req, timeout=timeout) as resp:
        return json.loads(resp.read().decode("utf-8", "replace"))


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


def _load_token() -> str:
    if not DEFAULT_TOKEN_FILE.exists():
        raise FileNotFoundError(f"未找到 Token 文件：{DEFAULT_TOKEN_FILE}")
    raw = DEFAULT_TOKEN_FILE.read_text(encoding="utf-8").strip()
    if raw.lower().startswith("bearer "):
        raw = raw[7:].strip()
    if not raw:
        raise ValueError(f"Token 文件为空：{DEFAULT_TOKEN_FILE}")
    return raw


def main() -> int:
    try:
        token = _load_token()
        base = DEFAULT_BASE_URL.rstrip("/")
        headers = {
            "Authorization": f"Bearer {token}",
            "Accept": "application/json",
            "User-Agent": "yasb-sta1n-usage/2.0",
        }

        sub_resp = _http_get_json(f"{base}/api/subscription/self", headers, DEFAULT_TIMEOUT)
        if not sub_resp.get("success"):
            raise RuntimeError(sub_resp.get("message") or "订阅接口返回失败")

        user_resp = _http_get_json(f"{base}/api/user/self", headers, DEFAULT_TIMEOUT)
        if not user_resp.get("success"):
            raise RuntimeError(user_resp.get("message") or "用户接口返回失败")

        plan_titles: dict[int, str] = {}
        try:
            plans_resp = _http_get_json(f"{base}/api/subscription/plans", headers, DEFAULT_TIMEOUT)
            if plans_resp.get("success"):
                for item in plans_resp.get("data") or []:
                    plan = item.get("plan") or {}
                    if "id" in plan and plan.get("title"):
                        plan_titles[int(plan["id"])] = str(plan["title"])
        except Exception:
            pass

        quota_per_cookie = 50000.0
        cookie_symbol = "🍪"
        try:
            status_resp = _http_get_json(f"{base}/api/status", {"Accept": "application/json"}, DEFAULT_TIMEOUT)
            if status_resp.get("success"):
                st = status_resp.get("data") or {}
                qpu = float(st.get("quota_per_unit") or 500000)
                rate = float(st.get("custom_currency_exchange_rate") or st.get("usd_exchange_rate") or 10)
                if qpu > 0 and rate > 0:
                    quota_per_cookie = qpu / rate
                sym = str(st.get("custom_currency_symbol") or "").strip()
                if sym:
                    cookie_symbol = sym
        except Exception:
            pass

        now_ts = time.time()
        sub_data = sub_resp.get("data") or {}
        user_data = user_resp.get("data") or {}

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
        primary_label = "总额度"
        total_pct = 0.0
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
                        "used": round(used_q / quota_per_cookie, 2),
                        "total": round(total_q / quota_per_cookie, 0),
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
                    "used": round(used_q / quota_per_cookie, 2),
                    "total": round(total_q / quota_per_cookie, 0),
                    "percent": round(total_pct, 1),
                    "reset_ts": 0,
                    "period": 999999999,
                }
            )
            bars.sort(key=lambda b: b["period"])
            primary_bar = next((b for b in bars if b["period"] == 604800), bars[0])
            primary_pct = primary_bar["percent"]
            primary_label = primary_bar["label"]

        balance = round(float(user_data.get("quota") or 0) / quota_per_cookie, 2)
        used_total = round(float(user_data.get("used_quota") or 0) / quota_per_cookie, 2)
        requests = int(user_data.get("request_count") or 0)

        payload = {
            "ok": True,
            "error": "",
            "has_active": has_active,
            "plan": plan_name,
            "is_preferred": is_preferred,
            "percent": round(primary_pct, 1),
            "primary_label": primary_label,
            "total_percent": round(total_pct, 1),
            "end_time": end_time,
            "bars": bars,
            "balance": balance,
            "used_total": used_total,
            "requests": requests,
            "cookie_symbol": cookie_symbol,
            "fetched_at": now_ts,
        }
    except urllib.error.HTTPError as exc:
        payload = {"ok": False, "error": f"HTTP {exc.code}（请检查 Token 是否有效）"}
    except Exception as exc:
        payload = {"ok": False, "error": str(exc)}

    print(json.dumps(payload, ensure_ascii=False))
    return 0


if __name__ == "__main__":
    sys.exit(main())
