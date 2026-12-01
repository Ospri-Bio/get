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
