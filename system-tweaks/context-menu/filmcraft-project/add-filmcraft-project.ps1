<#
  在 Windows 11 的右键「新建」菜单里加一项「FilmCraft Project」（.fcproj）。

  ── 和 new-file-items/ 的做法有何不同 ─────────────────────────────────────
  new-file-items 里 md / c / cpp / py 用的是 ShellNew\NullFile（创建 0 字节文件）——
  对文本源文件是对的（空文件本身就是合法内容）。但 .fcproj 是 JSON 项目档，实测
  0 字节打开直接报：
      filmcraft-cli: x.fcproj: project file is damaged: EOF while parsing a value
  项目档不存在时也不会自动新建。所以这里改用 ShellNew\Data（REG_BINARY）把模板
  内容**内嵌进注册表**：注册表自己带着 735 字节的合法空项目，不依赖仓库路径，
  system-tweaks 搬家也不会失效（Run-Pi-Here 吃过这个亏）。

  ── 三个硬条件（同 new-file-items/README.md）────────────────────────────
  1. 扩展名必须有可用的默认 ProgID（有 shell\open\command），否则 ShellNew 被静默忽略。
     本机 .fcproj 原本完全不存在（ArtCraft 安装器不注册关联），所以本脚本先建 ProgID。
  2. ShellNew 必须挂在「扩展名键」这一层：HKCR\.fcproj\ShellNew。
     挂在 HKCR\FilmCraft.Project\ShellNew（ProgID 外面）无效。
  3. 「新建」菜单里显示的名字 = ProgID 的默认值（本脚本写成 "FilmCraft Project"）。

  ── 副作用 ────────────────────────────────────────────────────────────
  双击 .fcproj 会直接用 FilmCraft 打开（本机原先没有任何关联 = 弹「选择打开方式」）。
  这是「新建」项能出现的硬性前提，不想要就运行 remove-filmcraft-project.ps1。

  全部写在 HKCU 下，不需要管理员权限；可重复运行（幂等）。
  用 pwsh 执行：pwsh -File .\add-filmcraft-project.ps1
#>

param(
    # filmcraft.exe 位置；默认是 ArtCraft 安装器的用户级安装路径
    [string]$ExePath = (Join-Path $env:LOCALAPPDATA 'Programs\ArtCraft\FilmCraft\filmcraft.exe')
)

$ErrorActionPreference = 'Stop'

$base        = 'HKCU:\Software\Classes'
$progId      = 'FilmCraft.Project'
$ext         = '.fcproj'
$displayName = 'FilmCraft Project'
$template    = Join-Path $PSScriptRoot 'empty.fcproj'

# ───────── 0) 前置检查 ─────────
if (-not (Test-Path -LiteralPath $template)) {
    throw "找不到模板：$template"
}
if (-not (Test-Path -LiteralPath $ExePath)) {
    throw "找不到 filmcraft.exe：$ExePath（用 -ExePath 指定实际路径）"
}

# ───────── 1) ProgID：类型名 / 图标 / 打开命令 ─────────
$p = Join-Path $base $progId
New-Item -Path $p -Force | Out-Null
Set-Item -Path $p -Value $displayName

$icon = Join-Path $p 'DefaultIcon'
New-Item -Path $icon -Force | Out-Null
Set-Item -Path $icon -Value ('"{0}",0' -f $ExePath)

$cmd = Join-Path $p 'shell\open\command'
New-Item -Path $cmd -Force | Out-Null
Set-Item -Path $cmd -Value ('"{0}" "%1"' -f $ExePath)

Write-Host ("ok  ProgID {0} -> ""{1}""" -f $progId, $ExePath)

# ───────── 2) 扩展名层：默认 ProgID（ShellNew 能显示的前提）─────────
$extKey = Join-Path $base $ext
New-Item -Path $extKey -Force | Out-Null
Set-Item -Path $extKey -Value $progId
Write-Host ("ok  {0} 默认 ProgID = {1}" -f $ext, $progId)

# ───────── 3) 扩展名层挂 ShellNew，用 Data 内嵌模板 ─────────
$sn = Join-Path $extKey 'ShellNew'
New-Item -Path $sn -Force | Out-Null
# 清掉可能残留的 NullFile / FileName，避免三种来源打架（Data 优先的语义不可靠）
foreach ($n in 'NullFile', 'FileName') {
    Remove-ItemProperty -Path $sn -Name $n -Force -ErrorAction SilentlyContinue
}
$bytes = [System.IO.File]::ReadAllBytes($template)
New-ItemProperty -Path $sn -Name 'Data' -Value $bytes -PropertyType Binary -Force | Out-Null
Write-Host ("ok  {0}\ShellNew\Data = {1} 字节模板（project.name = Untitled）" -f $ext, $bytes.Length)

# ───────── 4) 通知 shell 关联变了（立即刷新菜单）─────────
try {
    Add-Type -Namespace Win32 -Name Shell32 -MemberDefinition @'
[System.Runtime.InteropServices.DllImport("shell32.dll")]
public static extern void SHChangeNotify(int eventId, uint flags, System.IntPtr item1, System.IntPtr item2);
'@ -ErrorAction Stop
} catch {
    # 同一会话里重复 Add-Type 会报 type already exists，忽略
}
[Win32.Shell32]::SHChangeNotify(0x08000000, 0, [IntPtr]::Zero, [IntPtr]::Zero)  # SHCNE_ASSOCCHANGED

Write-Host ''
Write-Host '完成。验证（不用开界面）：'
Write-Host '  powershell -NoProfile -STA -File ..\new-file-items\dump-new-menu.ps1'
Write-Host '  看 %TEMP%\newmenu-dump.txt 的「新建(&W) >」段里有没有 FilmCraft Project'
Write-Host '若菜单没变，重启一次 explorer（任务管理器 → 重启 Windows 资源管理器）。'
