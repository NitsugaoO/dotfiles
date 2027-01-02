# -*- coding: utf-8 -*-
"""YASB 轻量 PawnIO 温度 Helper（Intel Panther Lake / Core Ultra X7 358H + Arc B390）。

原理（复用本机已安装的 PawnIO 2.2.0.0 与官方签名模块）：
  - IntelMSR.bin:
      * MSR 0x1A2 (MSR_IA32_TEMPERATURE_TARGET) -> bits [23:16] = TjMax（一般为 100°C）
      * MSR 0x1B1 (MSR_IA32_PACKAGE_THERM_STATUS) -> bit 31 有效位，bits [22:16] = 距 TjMax 度数
      * MSR 0x19C (MSR_IA32_THERM_STATUS) -> 单核温度（备用）
  - IntelMCHBAR.bin:
      * offset 0x59C0 (THERM_STATUS_GT) -> bit 31 有效位，bits [23:16] = 距 TjMax 度数
        （Meteor Lake / Panther Lake 实测可用，参考 LiteMonitor PR #629）

需要管理员权限才能打开 \\\\.\\PawnIO；建议通过「最高权限」计划任务在登录时静默启动，
每 2 秒原子写入 ~/.config/yasb/temp-helper/temps.json 供非提权的 YASB QML 直接读取。
"""

from __future__ import annotations

import ctypes
import json
import os
import sys
import time
from ctypes import wintypes
from pathlib import Path

BASE_DIR = Path(__file__).resolve().parent
OUT_FILE = BASE_DIR / "temps.json"
TMP_FILE = BASE_DIR / "temps.json.tmp"
LOG_FILE = BASE_DIR / "helper.log"
PAWNIO_DLL = Path(r"C:\Program Files\PawnIO\PawnIOLib.dll")
MSR_BIN = BASE_DIR / "IntelMSR.bin"
MCHBAR_BIN = BASE_DIR / "IntelMCHBAR.bin"

MSR_IA32_TEMPERATURE_TARGET = 0x1A2
MSR_IA32_PACKAGE_THERM_STATUS = 0x1B1
MSR_IA32_THERM_STATUS = 0x19C
MCHBAR_THERM_STATUS_GT = 0x59C0

POLL_SECONDS = 2.0


def log(msg: str) -> None:
    try:
        ts = time.strftime("%Y-%m-%d %H:%M:%S")
        with LOG_FILE.open("a", encoding="utf-8") as f:
            f.write(f"[{ts}] {msg}\n")
    except OSError:
        pass


class PawnSession:
    def __init__(self, dll: ctypes.CDLL, bin_path: Path):
        self.dll = dll
        self.handle = ctypes.c_void_p()
        hr = dll.pawnio_open(ctypes.byref(self.handle))
        if hr != 0 or not self.handle.value:
            raise OSError(f"pawnio_open failed: hr=0x{hr & 0xFFFFFFFF:08x}")
        blob = bin_path.read_bytes()
        buf = (ctypes.c_ubyte * len(blob)).from_buffer_copy(blob)
        hr = dll.pawnio_load(self.handle, buf, len(blob))
        if hr != 0:
            dll.pawnio_close(self.handle)
            self.handle = ctypes.c_void_p()
            raise OSError(f"pawnio_load({bin_path.name}) failed: hr=0x{hr & 0xFFFFFFFF:08x}")

    def execute(self, name: str, inputs: list[int]) -> int:
        in_arr = (ctypes.c_uint64 * max(1, len(inputs)))(*inputs)
        out_arr = (ctypes.c_uint64 * 1)(0)
        ret_sz = ctypes.c_size_t(0)
        hr = self.dll.pawnio_execute(
            self.handle,
            name.encode("ascii"),
            in_arr,
            len(inputs),
            out_arr,
            1,
            ctypes.byref(ret_sz),
        )
        if hr != 0:
            raise OSError(f"pawnio_execute({name}, {[hex(x) for x in inputs]}) hr=0x{hr & 0xFFFFFFFF:08x}")
        return int(out_arr[0])

    def close(self) -> None:
        if self.handle and self.handle.value:
            try:
                self.dll.pawnio_close(self.handle)
            except Exception:
                pass
            self.handle = ctypes.c_void_p()


def setup_dll() -> ctypes.CDLL:
    dll = ctypes.WinDLL(str(PAWNIO_DLL))
    dll.pawnio_open.argtypes = [ctypes.POINTER(ctypes.c_void_p)]
    dll.pawnio_open.restype = ctypes.c_long
    dll.pawnio_load.argtypes = [ctypes.c_void_p, ctypes.POINTER(ctypes.c_ubyte), ctypes.c_size_t]
    dll.pawnio_load.restype = ctypes.c_long
    dll.pawnio_execute.argtypes = [
        ctypes.c_void_p,
        ctypes.c_char_p,
        ctypes.POINTER(ctypes.c_uint64),
        ctypes.c_size_t,
        ctypes.POINTER(ctypes.c_uint64),
        ctypes.c_size_t,
        ctypes.POINTER(ctypes.c_size_t),
    ]
    dll.pawnio_execute.restype = ctypes.c_long
    dll.pawnio_close.argtypes = [ctypes.c_void_p]
    dll.pawnio_close.restype = ctypes.c_long
    return dll


def decode_cpu_temp(raw: int, tj_max: int) -> int | None:
    if not (raw & (1 << 31)):
        return None
    readout = (raw >> 16) & 0x7F
    temp = tj_max - readout
    return temp if 0 < temp < 130 else None


def decode_gpu_temp(raw: int, tj_max: int) -> int | None:
    if not (raw & (1 << 31)):
        return None
    readout = (raw >> 16) & 0xFF
    temp = tj_max - readout
    return temp if 0 < temp < 130 else None


def write_payload(payload: dict) -> None:
    data = json.dumps(payload, ensure_ascii=False)
    TMP_FILE.write_text(data, encoding="utf-8")
    os.replace(TMP_FILE, OUT_FILE)


def main() -> int:
    once = "--once" in sys.argv[1:]
    if not PAWNIO_DLL.exists():
        msg = f"PawnIOLib.dll not found at {PAWNIO_DLL}"
        log(msg)
        write_payload({"ok": False, "error": msg, "cpu_temp": -1, "gpu_temp": -1, "ts": time.time()})
        return 1

    dll = setup_dll()
    msr_sess: PawnSession | None = None
    mch_sess: PawnSession | None = None
    tj_max = 100
    gpu_enabled = False

    try:
        msr_sess = PawnSession(dll, MSR_BIN)
        try:
            tgt = msr_sess.execute("ioctl_read_msr", [MSR_IA32_TEMPERATURE_TARGET])
            cand = (tgt >> 16) & 0xFF
            if 60 <= cand <= 125:
                tj_max = cand
        except Exception as exc:
            log(f"read tj_max failed, fallback 100: {exc}")
        log(f"IntelMSR ready, tj_max={tj_max}")
    except Exception as exc:
        log(f"IntelMSR init failed: {exc}")
        write_payload({"ok": False, "error": str(exc), "cpu_temp": -1, "gpu_temp": -1, "ts": time.time()})
        return 1

    try:
        mch_sess = PawnSession(dll, MCHBAR_BIN)
        raw_gt = mch_sess.execute("ioctl_read_dword", [MCHBAR_THERM_STATUS_GT])
        gt_temp = decode_gpu_temp(raw_gt, tj_max)
        if gt_temp is not None:
            gpu_enabled = True
            log(f"IntelMCHBAR ready, offset=0x{MCHBAR_THERM_STATUS_GT:x}, raw=0x{raw_gt:08x}, temp={gt_temp}C")
        else:
            log(f"IntelMCHBAR probe invalid raw=0x{raw_gt:08x}, gpu temp disabled")
    except Exception as exc:
        log(f"IntelMCHBAR init failed (gpu temp disabled): {exc}")

    try:
        while True:
            cpu_temp = -1
            gpu_temp = -1
            try:
                raw_pkg = msr_sess.execute("ioctl_read_msr", [MSR_IA32_PACKAGE_THERM_STATUS])
                val = decode_cpu_temp(raw_pkg, tj_max)
                if val is None:
                    raw_core = msr_sess.execute("ioctl_read_msr", [MSR_IA32_THERM_STATUS])
                    val = decode_cpu_temp(raw_core, tj_max)
                if val is not None:
                    cpu_temp = val
            except Exception as exc:
                log(f"cpu read error: {exc}")

            if gpu_enabled and mch_sess is not None:
                try:
                    raw_gt = mch_sess.execute("ioctl_read_dword", [MCHBAR_THERM_STATUS_GT])
                    val = decode_gpu_temp(raw_gt, tj_max)
                    if val is not None:
                        gpu_temp = val
                except Exception as exc:
                    log(f"gpu read error: {exc}")

            write_payload({
                "ok": True,
                "tj_max": tj_max,
                "cpu_temp": cpu_temp,
                "gpu_temp": gpu_temp,
                "ts": time.time(),
            })
            if once:
                print(json.dumps({"ok": True, "tj_max": tj_max, "cpu_temp": cpu_temp, "gpu_temp": gpu_temp}))
                break
            time.sleep(POLL_SECONDS)
    except KeyboardInterrupt:
        pass
    finally:
        if msr_sess:
            msr_sess.close()
        if mch_sess:
            mch_sess.close()
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
