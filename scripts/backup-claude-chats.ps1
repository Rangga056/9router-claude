<#
.SYNOPSIS
  Export Claude Code + Claude Desktop (3P) sessions, config and sidebar state to a folder.
  Run on the SOURCE machine. Close Claude Desktop first for a clean copy.

.PARAMETER Dest
  Output folder. Default: C:\Users\User-6\RanggaRepo\claude-chat-export
  If it is a git repo and -Push is set, commits and pushes the copy.

.PARAMETER StopClaude
  Kill Claude Desktop before copying (do not use from inside Claude Desktop).

.PARAMETER Push
  Commit and push to origin after copying (requires Dest to be a git repo).

.NOTES
  Transcripts (.jsonl) contain raw prompts, code and tool output, and .claude
  contains your live settings/token. Keep the repo PRIVATE if you push.
#>
param(
  [string]$Dest = (Join-Path $env:USERPROFILE 'RanggaRepo\claude-chat-export'),
  [switch]$StopClaude,
  [switch]$Push
)

$ErrorActionPreference = 'Stop'

if ($StopClaude) {
  Stop-Process -Name 'Claude' -Force -ErrorAction SilentlyContinue
  Start-Sleep -Seconds 2
} elseif (Get-Process -Name 'Claude' -ErrorAction SilentlyContinue) {
  Write-Warning 'Claude Desktop is running. Locked files may be skipped. Close it and re-run (or use -StopClaude) for a full copy.'
}

New-Item -ItemType Directory -Force -Path $Dest | Out-Null

function Invoke-RobocopyCopy {
  param([string]$From, [string]$To, [string[]]$ExcludeDirs = @(), [string[]]$ExcludeFiles = @())
  if (-not (Test-Path $From)) { Write-Host "skip missing: $From"; return }
  New-Item -ItemType Directory -Force -Path $To | Out-Null
  $args = @($From, $To, '/E', '/NFL', '/NDL', '/NJH', '/NJS', '/R:1', '/W:1')
  if ($ExcludeDirs)  { $args += '/XD'; $args += $ExcludeDirs }
  if ($ExcludeFiles) { $args += '/XF'; $args += $ExcludeFiles }
  & robocopy @args | Out-Null
  if ($LASTEXITCODE -ge 8) { throw "robocopy failed ($LASTEXITCODE): $From -> $To" }
  Write-Host "copied: $From -> $To"
}

# 1. ~/.claude (transcripts, sessions, settings, plugins)
Invoke-RobocopyCopy -From (Join-Path $env:USERPROFILE '.claude') -To (Join-Path $Dest 'dot-claude') `
  -ExcludeDirs 'cache', 'downloads', 'tmp', 'telemetry'

# 2. ~/.claude.json (MCP servers, project list, onboarding state)
$claudeJson = Join-Path $env:USERPROFILE '.claude.json'
if (Test-Path $claudeJson) {
  Copy-Item $claudeJson (Join-Path $Dest 'dot-claude.json') -Force
  Write-Host "copied: $claudeJson -> dot-claude.json"
}

# 3. Claude Desktop 3P data (chats, sidebar titles, pins, working dirs)
#    Excludes machine-specific secrets / auth / reset triggers (Claude regenerates them)
Invoke-RobocopyCopy -From (Join-Path $env:LOCALAPPDATA 'Claude-3p') -To (Join-Path $Dest 'Claude-3p') `
  -ExcludeDirs 'ccd-session-secrets', 'plugin-mcp-auth', 'plugin-mcp', 'Cache', 'Code Cache', 'GPUCache', 'DawnGraphiteCache', 'DawnWebGPUCache' `
  -ExcludeFiles 'link-key', 'ccd-environment-config.json', 'cowork-enabled-cli-ops.json', 'host-creds-*.json', 'reset-app-data', 'Cookies', 'Cookies-journal'

if ($Push) {
  if (-not (Test-Path (Join-Path $Dest '.git'))) { throw "Not a git repo: $Dest" }
  Push-Location $Dest
  try {
    git add -A
    git status --short
    git commit -m "backup: claude desktop 3p and code sessions $(Get-Date -Format 'yyyy-MM-dd HH:mm')"
    if ($LASTEXITCODE -ne 0) { Write-Host 'nothing to commit' }
    git push origin HEAD
  } finally { Pop-Location }
}

Write-Host "Done. Export at: $Dest"
