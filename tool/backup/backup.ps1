# Daily encrypted backup on this computer. See docs/BACKUPS.md.
#   backup.ps1 -Setup   asks for the database password, makes the first backup, and
#                       has Windows repeat it every day
#   backup.ps1          makes one backup (what Windows runs)
param([switch]$Setup, [string]$Folder = 'D:\Campus Connect Backups')
$ErrorActionPreference = 'Stop'
$key = Join-Path $Folder 'password.xml'

function Invoke-Backup([securestring]$Password) {
  $env:PGPASSWORD = [Net.NetworkCredential]::new('', $Password).Password
  # Out-Host keeps the text out of the function's answer.
  try { & node (Join-Path $PSScriptRoot 'backup.mjs') save $Folder | Out-Host; return $LASTEXITCODE }
  finally { Remove-Item Env:PGPASSWORD }
}

if (-not $Setup) { exit (Invoke-Backup (Import-Clixml $key)) }

New-Item -ItemType Directory -Force $Folder | Out-Null
# Only this Windows account may open the folder.
& icacls $Folder /inheritance:r /grant:r "$env:USERDOMAIN\${env:USERNAME}:(OI)(CI)F" | Out-Null
if ($LASTEXITCODE) { throw 'The folder could not be protected.' }

Write-Host ''
Write-Host 'Paste the database password, then press Enter. Nothing shows while you paste.' -ForegroundColor Cyan
$password = Read-Host 'Password' -AsSecureString
if ($password.Length -eq 0) { throw 'No password was entered. Run this again.' }

Write-Host 'Making the first backup...'
if ((Invoke-Backup $password) -ne 0) { Write-Host 'Not set up. Nothing was scheduled.' -ForegroundColor Red; exit 1 }

# Windows encrypts this for this account on this computer only.
$password | Export-Clixml $key
if ($PSScriptRoot -ne $Folder) {
  foreach ($f in 'backup.ps1', 'backup.mjs', 'supabase-ca.crt') { Copy-Item (Join-Path $PSScriptRoot $f) $Folder -Force }
}
$action = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument "-NoProfile -NonInteractive -WindowStyle Hidden -ExecutionPolicy Bypass -File `"$Folder\backup.ps1`" -Folder `"$Folder`""
$trigger = New-ScheduledTaskTrigger -Daily -At 13:00
$settings = New-ScheduledTaskSettingsSet -StartWhenAvailable -RunOnlyIfNetworkAvailable -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -RestartCount 3 -RestartInterval (New-TimeSpan -Minutes 30) -ExecutionTimeLimit (New-TimeSpan -Minutes 20)
Register-ScheduledTask -TaskName 'Campus Connect backup' -Action $action -Trigger $trigger -Settings $settings -Description 'Encrypted daily copy of the Campus Connect database' -Force | Out-Null
Write-Host 'DONE. Windows now makes a backup every day at 13:00, or when the laptop is next on.' -ForegroundColor Green
