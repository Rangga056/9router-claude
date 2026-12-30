<#
.SYNOPSIS
  Restore Claude Code + Claude Desktop (3P) sessions, config and sidebar state
  exported by backup-claude-chats.ps1. Run on the TARGET machine with Claude Desktop closed.

.PARAMETER Source
  Export folder (or a clone of the backup repo). Default: C:\Users\User-6\RanggaRepo\claude-chat-export

.PARAMETER Force
  Skip confirmation before deleting existing %LOCALAPPDATA%\Claude-3p.

.NOTES
  Install Claude Desktop + 9router first, quit Claude Desktop WITHOUT signing out,
  then run this. Keep project folder paths identical to restore sidebar mapping.
#>
param(
  [string]$Source = (Join-Path $env:USERPROFILE 'RanggaRepo\claude-chat-export'),
  [switch]$Force
)

$ErrorActionPreference = 'Stop'

if (-not (Test-Path (Join-Path $Source 'dot-claude')) -and -not (Test-Path (Join-Path $Source 'Claude-3p'))) {
  throw "Not an export folder (no dot-claude / Claude-3p): $Source"
}

if (Get-Process -Name 'Claude' -ErrorAction SilentlyContinue) {
  throw 'Claude Desktop is running. Quit it completely (check tray), then re-run.'
}

function Invoke-RobocopyCopy {
  param([string]$From, [string]$To)
  if (-not (Test-Path $From)) { Write-Host "skip missing: $From"; return }
  New-Item -ItemType Directory -Force -Path $To | Out-Null
  & robocopy $From $To /E /NFL /NDL /NJH /NJS /R:1 /W:1 | Out-Null
  if ($LASTEXITCODE -ge 8) { throw "robocopy failed ($LASTEXITCODE): $From -> $To" }
  Write-Host "restored: $From -> $To"
}

# 1. ~/.claude and ~/.claude.json
Invoke-RobocopyCopy -From (Join-Path $Source 'dot-claude') -To (Join-Path $env:USERPROFILE '.claude')
$claudeJson = Join-Path $Source 'dot-claude.json'
if (Test-Path $claudeJson) {
  Copy-Item $claudeJson (Join-Path $env:USERPROFILE '.claude.json') -Force
  Write-Host 'restored: dot-claude.json -> ~/.claude.json'
}

# 2. Claude-3p: wipe existing folder so new-device state doesn't hide old chats
$dest3p = Join-Path $env:LOCALAPPDATA 'Claude-3p'
if ((Test-Path $dest3p) -and (Test-Path (Join-Path $Source 'Claude-3p'))) {
  if (-not $Force) {
    $ans = Read-Host "Delete existing $dest3p and replace with backup? [y/N]"
    if ($ans -notmatch '^[yY]') { Write-Host 'Aborted (kept Claude-3p, ~/.claude already restored).'; exit 1 }
  }
  Remove-Item $dest3p -Recurse -Force
}
Invoke-RobocopyCopy -From (Join-Path $Source 'Claude-3p') -To $dest3p

Write-Host 'Done. Start 9router, then Claude Desktop. Re-auth any MCP/plugin servers that ask.'
