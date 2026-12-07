# Push notifications setup (Module 9)

Secrets never go in git: `app/android/app/google-services.json` is gitignored, the FCM
service-account key lives only in Supabase secrets, the webhook secret only in Supabase
secrets + Vault.

## 1. Firebase project + Android app
1. https://console.firebase.google.com → **Add project** (e.g. `mandimitra`). Analytics not needed.
2. Project overview → **Add app → Android**
   - package name: `com.nikhila.mandimitra`
   - debug SHA-1 (PowerShell):
     `keytool -list -v -keystore "$env:USERPROFILE\.android\debug.keystore" -alias androiddebugkey -storepass android -keypass android`
     (copy the `SHA1:` line)
3. Download **google-services.json** → save as `app/android/app/google-services.json`.
   It is gitignored; each developer downloads their own copy from the console
   (Project settings → Your apps → google-services.json).

## 2. FCM service account → Supabase secret
1. Firebase console → Project settings → **Service accounts** → **Generate new private key**.
   Save the JSON outside the repo (e.g. `C:\keys\mandimitra-fcm.json`).
2. From the repo root (Supabase CLI already linked):
   ```powershell
   $sa = [Convert]::ToBase64String([IO.File]::ReadAllBytes('C:\keys\mandimitra-fcm.json'))
   npx supabase secrets set "FCM_SERVICE_ACCOUNT=$sa"
   Remove-Variable sa
   ```
   send-push accepts raw JSON or base64; base64 avoids quoting problems on Windows.

## 3. Shared webhook secret (pg_net → send-push)
```powershell
$b = New-Object byte[] 32; [Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($b)
$hook = ($b | ForEach-Object { $_.ToString('x2') }) -join ''
npx supabase secrets set "PUSH_WEBHOOK_SECRET=$hook"
Set-Clipboard $hook   # paste it into the SQL below, then clear the clipboard
```
Supabase SQL Editor (after running `010_alerts.sql`, which enables pg_net):
```sql
select vault.create_secret('<paste hook>', 'push_webhook_secret');
select vault.create_secret('https://<project-ref>.supabase.co/functions/v1/send-push', 'send_push_url');
```
To rotate: `select vault.update_secret(id, '<new>') from vault.secrets where name = 'push_webhook_secret';`
and `npx supabase secrets set` again.

## 4. Deploy
```powershell
npx supabase functions deploy send-push --no-verify-jwt
```
`--no-verify-jwt`: the function checks callers itself (webhook secret header, or the
service-role key the daily job already has).

## 5. Daily job
`data_pipeline/scripts/daily_job.ps1` runs `src/alerts_daily.py` after predict (log:
`data_pipeline/logs/alerts_YYYY-MM-DD.log`). The scheduled task runs the script file, so
it doesn't need re-registering.
