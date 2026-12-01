# OSPRI developer starter for Windows. In PowerShell:
#
#   irm https://get.ospribrain.com/win | iex
#
# This file is public on purpose. It holds no secrets and no company details: it installs Git
# and the GitHub CLI, signs you in to GitHub, fetches the private setup kit
# (Ospri-Bio/ospri-dev-setup) and hands over to it. Read it before you run it.

& {
  $ErrorActionPreference = 'Continue'
  $KitRepo = 'Ospri-Bio/ospri-dev-setup'
  $Root = if ($env:OSPRI_HOME) { $env:OSPRI_HOME } else { Join-Path $HOME 'Developer\ospri' }
  $Dest = Join-Path $Root 'ospri-dev-setup'
  function Step($t) { Write-Host "`n* $t" -ForegroundColor Cyan }
  function Note($t) { Write-Host "  $t" -ForegroundColor DarkGray }
  function Die($t)  { Write-Host "  x $t" -ForegroundColor Red; throw $t }
  function Refresh-Path { $env:Path = [Environment]::GetEnvironmentVariable('Path', 'Machine') + ';' + [Environment]::GetEnvironmentVariable('Path', 'User') }

  Write-Host "`nOSPRI  developer setup" -ForegroundColor Cyan
  Note 'Gets this machine ready to work on OSPRI code. Safe to run again.'

  Step 'Before we start'
  $problems = 0
  $gb = [math]::Floor((Get-PSDrive -Name ($HOME.Substring(0, 1))).Free / 1GB)
  if ($gb -ge 25) { Write-Host "  [ok] Free disk space: $gb GB" -ForegroundColor Green } else { Write-Host "  [!]  Only $gb GB free; setup needs about 25 GB." -ForegroundColor Yellow; $problems++ }
  try { Invoke-WebRequest https://github.com -UseBasicParsing -TimeoutSec 8 | Out-Null; Write-Host '  [ok] Internet reaches GitHub' -ForegroundColor Green }
  catch { Write-Host "  [!]  Can't reach github.com. Check the connection or VPN." -ForegroundColor Yellow; $problems++ }
  $hints = [ordered]@{
    'A GitHub account in the Ospri-Bio organisation' = 'Make a free account at github.com/signup, then ask an Ospri-Bio admin to invite you.'
    'Your OSPRI AWS sign-in (ospri.awsapps.com), if you work on Brain' = 'Ask an OSPRI admin to add you in AWS IAM Identity Center. You can skip Brain for now.'
    'An administrator account on this PC, for installing tools' = 'Ask IT to make your account an administrator.'
    'About 45 minutes and a steady connection' = 'Best done when you have time: the downloads are large.'
  }
  foreach ($q in $hints.Keys) {
    if ((Read-Host "  Do you have: $q? [y/n]") -match '^[Yy]') { Write-Host "  [ok] $q" -ForegroundColor Green }
    else { Write-Host "  [!]  $($hints[$q])" -ForegroundColor Yellow; $problems++ }
  }
  if ($problems -gt 0 -and (Read-Host '  Carry on anyway? [y/N]') -notmatch '^[Yy]') { Die "Stopped. Run the same line again when you're ready." }
  $env:OSPRI_PREFLIGHT_DONE = '1'

  Step 'Git and the GitHub CLI'
  if (-not (Get-Command winget -ErrorAction SilentlyContinue)) { Die 'winget is missing. Install "App Installer" from the Microsoft Store, then run this again.' }
  foreach ($pkg in 'Git.Git', 'GitHub.cli') {
    winget list --id $pkg -e --accept-source-agreements *> $null
    if ($LASTEXITCODE -ne 0) { Note "installing $pkg"; winget install --id $pkg -e --silent | Out-Null }
  }
  Refresh-Path
  Note 'ready'

  Step 'GitHub sign-in'
  gh auth status *> $null
  if ($LASTEXITCODE -ne 0) {
    if ($env:SSH_CONNECTION) { Note 'No browser here. GitHub will show a one-time code: open github.com/login/device on your phone or laptop.' }
    else { Note 'Sign in in the browser that opens.' }
    gh auth login --hostname github.com --git-protocol https --web
    if ($LASTEXITCODE -ne 0) { Die 'GitHub sign-in did not finish.' }
  }
  gh auth setup-git *> $null
  Note "signed in as $(gh api user --jq .login 2>$null)"

  Step 'Setup kit'
  if (Test-Path (Join-Path $Dest '.git')) { git -C $Dest pull --ff-only -q 2>$null }
  else {
    New-Item -ItemType Directory -Force $Root | Out-Null
    gh repo clone $KitRepo $Dest -- -q -c core.autocrlf=false
    if ($LASTEXITCODE -ne 0) { Die "Could not fetch $KitRepo. Ask for access to the Ospri-Bio GitHub organisation." }
  }
  # `ospri` works from any new PowerShell window after this.
  $userPath = [Environment]::GetEnvironmentVariable('Path', 'User')
  if ($userPath -notlike "*$Dest*") { [Environment]::SetEnvironmentVariable('Path', "$userPath;$Dest", 'User') }
  Note $Dest

  & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $Dest 'ospri.ps1') setup
}
