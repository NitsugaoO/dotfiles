<#
.SYNOPSIS
    Register and start the YASB PawnIO Temperature Helper scheduled task.
    Run this script once in an elevated (Administrator) PowerShell window.
#>
$ErrorActionPreference = "Stop"

$TaskName = "YASBTempHelper"
$PythonW = (Get-Command pythonw.exe -ErrorAction Stop).Source
$Script = Join-Path $env:USERPROFILE ".config\yasb\temp-helper\temp_helper.py"
$WorkDir = Split-Path $Script
$OutFile = Join-Path $WorkDir "temps.json"
$LogFile = Join-Path $WorkDir "helper.log"

if (-not (Test-Path $PythonW)) {
    throw "pythonw.exe not found: $PythonW"
}
if (-not (Test-Path $Script)) {
    throw "temp_helper.py not found: $Script"
}

$Action = New-ScheduledTaskAction -Execute $PythonW -Argument "`"$Script`"" -WorkingDirectory $WorkDir
$Trigger = New-ScheduledTaskTrigger -AtLogOn -User $env:USERNAME
$Principal = New-ScheduledTaskPrincipal -UserId $env:USERNAME -LogonType Interactive -RunLevel Highest
$Settings = New-ScheduledTaskSettingsSet `
    -AllowStartIfOnBatteries `
    -DontStopIfGoingOnBatteries `
    -ExecutionTimeLimit ([TimeSpan]::Zero) `
    -MultipleInstances IgnoreNew `
    -RestartCount 3 `
    -RestartInterval (New-TimeSpan -Minutes 1)

Register-ScheduledTask -TaskName $TaskName -Action $Action -Trigger $Trigger -Principal $Principal -Settings $Settings -Force | Out-Null
Start-ScheduledTask -TaskName $TaskName

Start-Sleep -Seconds 2
Write-Host "Registered and started scheduled task '$TaskName'."
if (Test-Path $OutFile) {
    Write-Host "Current reading:" (Get-Content $OutFile -Raw)
} else {
    Write-Host "temps.json not generated yet. Check log: $LogFile"
}
