<#
Daily pipeline run by the "MandiMitra daily fetch" scheduled task (see
register_daily_task.ps1). Steps, each with its own dated log in data_pipeline/logs/:
  1. fetch_prices.py               -> fetch_YYYY-MM-DD.log
  2. Sundays (India date) only: ml/train.py  -> train_YYYY-MM-DD.log
  3. ml/predict.py                  -> predict_YYYY-MM-DD.log
  4. src/alerts_daily.py            -> alerts_YYYY-MM-DD.log (price rules, digest,
                                       forecast alerts, payment reminders -> pushes)
Predict runs even if the fetch failed (it then forecasts from the prices already in
the DB); a failed train leaves last week's model in place. Alerts run even if an
earlier step failed (payment reminders don't need fresh prices; a re-run never
pushes twice). Exit code = first failure.
Manual run from the repo root:
  powershell -ExecutionPolicy Bypass -File data_pipeline\scripts\daily_job.ps1
#>
$Root = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$Python = Join-Path $Root '.venv\Scripts\python.exe'
$Logs = Join-Path $Root 'data_pipeline\logs'
New-Item -ItemType Directory -Force $Logs | Out-Null
Set-Location $Root

$ist = [TimeZoneInfo]::FindSystemTimeZoneById('India Standard Time')
$nowIst = [TimeZoneInfo]::ConvertTime([DateTime]::UtcNow, $ist)
$d = $nowIst.ToString('yyyy-MM-dd')

# Python writes its logging to stderr. cmd.exe does the redirection so the bytes go
# to the log unchanged: PowerShell 5 would wrap each stderr line in a red
# NativeCommandError record and write the file as UTF-16. Logs are plain UTF-8.
$env:PYTHONUTF8 = '1'
$env:PYTHONIOENCODING = 'utf-8'
$Utf8 = New-Object System.Text.UTF8Encoding($false)

function Invoke-Step([string]$Name, [string]$Script) {
  $log = Join-Path $Logs "${Name}_$d.log"
  $py = Join-Path $Root $Script
  & cmd.exe /d /s /c "`"`"$Python`" `"$py`" >> `"$log`" 2>&1`""
  $code = $LASTEXITCODE
  [IO.File]::AppendAllText($log, "$(Get-Date -Format s) $Name exit code $code`r`n", $Utf8)
  return $code
}

$codes = @()
$codes += Invoke-Step 'fetch' 'data_pipeline\src\fetch_prices.py'
if ($nowIst.DayOfWeek -eq [DayOfWeek]::Sunday) {
  $codes += Invoke-Step 'train' 'data_pipeline\ml\train.py'
}
$codes += Invoke-Step 'predict' 'data_pipeline\ml\predict.py'
$codes += Invoke-Step 'alerts' 'data_pipeline\src\alerts_daily.py'

$failed = $codes | Where-Object { $_ -ne 0 } | Select-Object -First 1
if ($failed) { exit $failed } else { exit 0 }
