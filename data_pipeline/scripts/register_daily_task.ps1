<#
Registers the Windows Task Scheduler task "MandiMitra daily fetch".
It runs data_pipeline/scripts/daily_job.ps1 every day at 20:00 India time
(converted to this PC's clock), and runs as soon as possible after a missed start
(laptop off/asleep). daily_job.ps1 runs fetch_prices.py (last 7 days, so missed
days are caught up), then on Sundays ml/train.py, then ml/predict.py.
Logs -> data_pipeline/logs/{fetch,train,predict}_YYYY-MM-DD.log.

Run once (normal PowerShell, no admin needed), from the repo root:
  powershell -ExecutionPolicy Bypass -File data_pipeline\scripts\register_daily_task.ps1
Re-running replaces the task. Remove with:
  Unregister-ScheduledTask -TaskName "MandiMitra daily fetch" -Confirm:$false
#>
$ErrorActionPreference = 'Stop'
$TaskName = 'MandiMitra daily fetch'
$Root = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$Python = Join-Path $Root '.venv\Scripts\python.exe'
$Script = Join-Path $Root 'data_pipeline\scripts\daily_job.ps1'
$Logs = Join-Path $Root 'data_pipeline\logs'

if (-not (Test-Path $Python)) { throw "Missing $Python - create the .venv first (see data_pipeline/README.md)." }
if (-not (Test-Path $Script)) { throw "Missing $Script" }
New-Item -ItemType Directory -Force $Logs | Out-Null

# 20:00 IST (UTC+05:30) expressed in this PC's local time zone.
$ist = [TimeZoneInfo]::FindSystemTimeZoneById('India Standard Time')
$todayIst = [TimeZoneInfo]::ConvertTime([DateTime]::UtcNow, $ist).Date
$atIst = [DateTime]::SpecifyKind($todayIst.AddHours(20), 'Unspecified')
$atLocal = [TimeZoneInfo]::ConvertTime($atIst, $ist, [TimeZoneInfo]::Local)

# daily_job.ps1 writes the dated logs itself (stdout+stderr of each step).
$action = New-ScheduledTaskAction -Execute 'powershell.exe' `
  -Argument "-NoProfile -NonInteractive -WindowStyle Hidden -ExecutionPolicy Bypass -File `"$Script`"" `
  -WorkingDirectory $Root
$trigger = New-ScheduledTaskTrigger -Daily -At $atLocal
$settings = New-ScheduledTaskSettingsSet -StartWhenAvailable -AllowStartIfOnBatteries `
  -DontStopIfGoingOnBatteries -RunOnlyIfNetworkAvailable `
  -ExecutionTimeLimit (New-TimeSpan -Hours 2) -MultipleInstances IgnoreNew `
  -RestartCount 2 -RestartInterval (New-TimeSpan -Minutes 30)
$principal = New-ScheduledTaskPrincipal -UserId ([Security.Principal.WindowsIdentity]::GetCurrent().Name) `
  -LogonType Interactive -RunLevel Limited

Register-ScheduledTask -TaskName $TaskName -Action $action -Trigger $trigger -Settings $settings `
  -Principal $principal -Description 'MandiMitra: fetch AP/TS mandi prices, forecast (daily), retrain (Sundays)' `
  -Force | Out-Null

$t = Get-ScheduledTask -TaskName $TaskName
Write-Host "Registered '$TaskName': daily at $($atLocal.ToString('HH:mm')) local (= 20:00 IST): fetch -> (Sun: train) -> predict; catch-up after missed start: $($t.Settings.StartWhenAvailable)"
Write-Host "Logs: $Logs"
Write-Host "Run it now to test:  Start-ScheduledTask -TaskName '$TaskName'"
