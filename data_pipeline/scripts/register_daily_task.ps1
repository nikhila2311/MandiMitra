<#
Registers the Windows Task Scheduler task "MandiMitra daily fetch".
It runs data_pipeline/src/fetch_prices.py with the project .venv every day at
20:00 India time (converted to this PC's clock), and runs as soon as possible
after a missed start (laptop off/asleep). fetch_prices.py fetches the last 7 days,
so missed days are caught up. Output -> data_pipeline/logs/fetch_YYYY-MM-DD.log.

Run once (normal PowerShell, no admin needed), from the repo root:
  powershell -ExecutionPolicy Bypass -File data_pipeline\scripts\register_daily_task.ps1
Re-running replaces the task. Remove with:
  Unregister-ScheduledTask -TaskName "MandiMitra daily fetch" -Confirm:$false
#>
$ErrorActionPreference = 'Stop'
$TaskName = 'MandiMitra daily fetch'
$Root = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$Python = Join-Path $Root '.venv\Scripts\python.exe'
$Script = Join-Path $Root 'data_pipeline\src\fetch_prices.py'
$Logs = Join-Path $Root 'data_pipeline\logs'

if (-not (Test-Path $Python)) { throw "Missing $Python - create the .venv first (see CLAUDE.md)." }
if (-not (Test-Path $Script)) { throw "Missing $Script" }
New-Item -ItemType Directory -Force $Logs | Out-Null

# 20:00 IST (UTC+05:30) expressed in this PC's local time zone.
$ist = [TimeZoneInfo]::FindSystemTimeZoneById('India Standard Time')
$todayIst = [TimeZoneInfo]::ConvertTime([DateTime]::UtcNow, $ist).Date
$atIst = [DateTime]::SpecifyKind($todayIst.AddHours(20), 'Unspecified')
$atLocal = [TimeZoneInfo]::ConvertTime($atIst, $ist, [TimeZoneInfo]::Local)

# Locale-independent dated log file; stdout+stderr both captured.
$ps = "& { `$d = Get-Date -Format 'yyyy-MM-dd'; & '$Python' '$Script' *>> ('$Logs\fetch_' + `$d + '.log'); exit `$LASTEXITCODE }"
$action = New-ScheduledTaskAction -Execute 'powershell.exe' `
  -Argument "-NoProfile -NonInteractive -WindowStyle Hidden -ExecutionPolicy Bypass -Command `"$ps`"" `
  -WorkingDirectory $Root
$trigger = New-ScheduledTaskTrigger -Daily -At $atLocal
$settings = New-ScheduledTaskSettingsSet -StartWhenAvailable -AllowStartIfOnBatteries `
  -DontStopIfGoingOnBatteries -RunOnlyIfNetworkAvailable `
  -ExecutionTimeLimit (New-TimeSpan -Hours 1) -MultipleInstances IgnoreNew `
  -RestartCount 2 -RestartInterval (New-TimeSpan -Minutes 30)
$principal = New-ScheduledTaskPrincipal -UserId ([Security.Principal.WindowsIdentity]::GetCurrent().Name) `
  -LogonType Interactive -RunLevel Limited

Register-ScheduledTask -TaskName $TaskName -Action $action -Trigger $trigger -Settings $settings `
  -Principal $principal -Description 'MandiMitra: fetch last 7 days of AP/TS mandi prices into Supabase' `
  -Force | Out-Null

$t = Get-ScheduledTask -TaskName $TaskName
Write-Host "Registered '$TaskName': daily at $($atLocal.ToString('HH:mm')) local (= 20:00 IST), catch-up after missed start: $($t.Settings.StartWhenAvailable)"
Write-Host "Logs: $Logs"
Write-Host "Run it now to test:  Start-ScheduledTask -TaskName '$TaskName'"
