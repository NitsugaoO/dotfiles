<#
  撤销 add-filmcraft-project.ps1：
    * 删除 .fcproj 的 ShellNew（内嵌的模板 Data 在它里面，一起没了）
    * 清空 .fcproj 的默认 ProgID（恢复“双击弹选择打开方式”）
    * 删除本脚本建的 ProgID FilmCraft.Project
  只动自己建的键：如果 .fcproj 的默认 ProgID 不是 FilmCraft.Project（说明被别人
  改过，或本来就属于别的程序），就不动它，只清 ShellNew。
#>

$ErrorActionPreference = 'SilentlyContinue'

$base   = 'HKCU:\Software\Classes'
$progId = 'FilmCraft.Project'
$ext    = '.fcproj'
$extKey = Join-Path $base $ext

# ShellNew
$sn = Join-Path $extKey 'ShellNew'
if (Test-Path -LiteralPath $sn) {
    Remove-Item -LiteralPath $sn -Recurse -Force
    Write-Host "removed $ext\ShellNew"
}

# 默认 ProgID
$cur = (Get-ItemProperty -Path $extKey -Name '(default)' -ErrorAction SilentlyContinue).'(default)'
if ($cur -eq $progId) {
    Remove-ItemProperty -Path $extKey -Name '(default)' -Force
    Write-Host "cleared default ProgID of $ext"
} elseif ($cur) {
    Write-Host "keep $ext default ProgID = $cur（不是本脚本建的，没动）"
}

# ProgID
$p = Join-Path $base $progId
if (Test-Path -LiteralPath $p) {
    Remove-Item -LiteralPath $p -Recurse -Force
    Write-Host "removed ProgID $progId"
}

# 扩展名键是脚本建的、现在空着就一起删（恢复“原本不存在”的状态）
if (Test-Path -LiteralPath $extKey) {
    $k = Get-Item -LiteralPath $extKey
    if ($k.SubKeyCount -eq 0 -and $k.ValueCount -eq 0) {
        Remove-Item -LiteralPath $extKey -Force
        Write-Host "removed empty $ext key"
    }
}

# 通知 shell
try {
    Add-Type -Namespace Win32 -Name Shell32 -MemberDefinition @'
[System.Runtime.InteropServices.DllImport("shell32.dll")]
public static extern void SHChangeNotify(int eventId, uint flags, System.IntPtr item1, System.IntPtr item2);
'@ -ErrorAction Stop
} catch { }
[Win32.Shell32]::SHChangeNotify(0x08000000, 0, [IntPtr]::Zero, [IntPtr]::Zero)
