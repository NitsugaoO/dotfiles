# wsl

给 WSL（`Ubuntu-24.04`）用的**通用**小命令。**权威源在这里**，部署到 WSL 内的 `~/.local/bin/`。

| 文件 | 作用 |
| --- | --- |
| [`bin/here`](./bin/here) | 在 **Windows 资源管理器**里打开 WSL 的当前目录 |

> pwn 相关的东西（`ida`、gdb/pwndbg 分屏、`tmux.conf`）已迁到 **pwn-env**：
> 源在 `pwn-env/tools/ida`、`pwn-env/gdb/`、`pwn-env/env/tmux.conf`，
> 部署用 `pwn-env/tools/deploy-wsl.sh`，说明见 `pwn-env/env/wsl-pwn.md`。

## 部署

```powershell
cd %USERPROFILE%\Projects\dotfiles
.\sync-dotfiles.ps1            # 部署（-WhatIf 可预演）
```

WSL 那段用 `wsl.exe -- install -m 755 -D <源> <目标>`，而不是 `Copy-Item` 直接写
`\\wsl.localhost\...` —— 后者会把**可执行位丢掉**，写过去是个 644 的脚本，
`here: command not found` 或 `Permission denied`。用 `install` 一次到位。

- 发行版名写死在脚本顶部的 `$wslDistro`；家目录由 `wsl.exe -- sh -c 'echo $HOME'` 自动探测，换用户名不用改
- 源路径用 `ConvertTo-WslPath` 从 `C:\...` 换算成 `/mnt/c/...`
- 改完不需要热重载，新开一个 shell（或 `hash -r`）即可

## here

```bash
here                # 在资源管理器里打开当前目录
here ~/ctf          # 打开指定目录
here ./chall        # 打开所在目录并选中该文件
here -n             # 强制开新窗口
```

用的是 `explorer.exe` —— 它只把请求转交给已在运行的 explorer 进程、自己立刻退出，
所以**不会**遇到 `ida` 那种 interop 占终端的问题（成功时它也返回 1，退出码不能当错误判断）。

- 目录 → `explorer.exe <Win路径>`（不带 `-n` 时按系统“在同一窗口打开”的设置）
- 文件 → `explorer.exe /select,<Win路径>`（打开所在目录并高亮该文件）
- 路径换算：由 `wslpath` 处理，WSL 内 → `\\wsl.localhost\...`，`/mnt/c` 下 → `C:\...`

资源管理器窗口会被 GlazeWM 自动浮动 —— 靠 `glazewm/config.yaml` 里 `explorer` + `CabinetWClass` 那条规则。

## 故障排除

### `/mnt/c`、`/mnt/d` 挂载失效（Input/output error）

**症状**：`ls /mnt/c` 报 `Input/output error`；`mount` 仍然显示挂载着（9p/drvfs）；
从 Windows 侧启动 wsl 时报 `WSL (xxxx - Relay) ERROR: CreateProcessCommon:810: chdir(...) failed 5`；
`ida` 莫名报“没找到 ida.exe”（其实 `find_ida` 里 `ls` 拿到的是空 stdout）。

**成因**：DrvFs/9p 通道断掉。已知诱因是**在 /mnt/c 上做 I/O 时进程被 Ctrl+C / 被杀**
（[microsoft/WSL#4377](https://github.com/microsoft/WSL/issues/4377)）。

**修复（不用重启 WSL）**：

```bash
wsl.exe -d Ubuntu-24.04 -u root -- bash -c 'umount -l /mnt/c && mount -t drvfs C: /mnt/c'
# D 盘同理（C: 坏时 D: 通常一起坏）：
#   ... bash -c 'mount -t drvfs D: /mnt/d'
```

> ⚠️ 在 **Git Bash** 里敲这条要小心：`/mnt/c` 会被 MSYS 的路径转换改写成
> `C:/Program Files/Git/mnt/c`，umount/mount 就变成了空打（报 “no mount point specified”）。
> 务必像上面那样把路径包在 `bash -c '...'` 里交给 WSL 自己解析，或加 `MSYS_NO_PATHCONV=1`。

**兜底**：`wsl --shutdown` 后重进（⚠️ 会杀掉 WSL 内所有进程，tmux/后台任务一起没）。

**预防**：`here` 里的 `timeout 30` 只是兜底，别在它跑的时候按 Ctrl+C。
