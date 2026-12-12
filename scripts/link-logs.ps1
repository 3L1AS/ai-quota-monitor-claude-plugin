# AI Quota Monitor - Claude Code tokens plugin, PowerShell version.
#
# Same job as link-logs.sh, for Windows computers where Claude Code has no
# Git Bash and runs its hooks in PowerShell. Keeps a hard link (a second
# name for the same file: no copy, no extra space) to every Claude Code
# transcript in a normal folder, default %USERPROFILE%\claude-usage, because
# Chrome 159+ no longer lets extensions read the hidden .claude folder.
#
# Only projects\**\*.jsonl is linked; nothing else from .claude ever is.
# Links whose transcript Claude Code deleted are removed again. Shares the
# lock folder with link-logs.sh, so the two never run at the same time.
# Works in Windows PowerShell 5.1 and PowerShell 7.

$ErrorActionPreference = 'SilentlyContinue'

# Started from Git Bash (it passes MSYSTEM on): then link-logs.sh, the other
# hook, does the work. This script is for Claude Code running hooks in
# PowerShell because Git for Windows isn't installed.
if ($env:MSYSTEM) { exit 0 }

$cfg = if ($env:CLAUDE_CONFIG_DIR) { $env:CLAUDE_CONFIG_DIR } else { Join-Path $HOME '.claude' }
$src = Join-Path $cfg 'projects'
$dst = if ($env:AQM_CLAUDE_LOGS) { $env:AQM_CLAUDE_LOGS } else { Join-Path $HOME 'claude-usage' }
$out = Join-Path $dst 'projects'

if (-not (Test-Path -LiteralPath $src -PathType Container)) { exit 0 }
New-Item -ItemType Directory -Force -Path $out | Out-Null
if (-not (Test-Path -LiteralPath $out -PathType Container)) { exit 0 }

# One run at a time; a lock older than 10 minutes is left over from a killed run.
$lock = Join-Path $dst '.link-logs.lock'
try { New-Item -ItemType Directory -Path $lock -ErrorAction Stop | Out-Null }
catch {
  $l = Get-Item -LiteralPath $lock
  if ($l -and $l.LastWriteTime -lt (Get-Date).AddMinutes(-10)) {
    Remove-Item -LiteralPath $lock -Force
    try { New-Item -ItemType Directory -Path $lock -ErrorAction Stop | Out-Null } catch { exit 0 }
  } else { exit 0 }
}

$total = 0; $linked = 0; $failed = 0; $removed = 0; $err = ''
try {
  $srcRoot = (Get-Item -LiteralPath $src).FullName.TrimEnd('\') + '\'
  $outRoot = (Get-Item -LiteralPath $out).FullName.TrimEnd('\') + '\'

  # What is linked already: relative path -> size. A hard link always has
  # the size of its transcript, so a different size means a replaced file.
  $have = @{}
  foreach ($f in Get-ChildItem -LiteralPath $out -Recurse -File -Filter '*.jsonl' -Force) {
    $have[$f.FullName.Substring($outRoot.Length)] = $f.Length
  }

  foreach ($f in Get-ChildItem -LiteralPath $src -Recurse -File -Filter '*.jsonl' -Force) {
    $total++
    $rel = $f.FullName.Substring($srcRoot.Length)
    if ($have.ContainsKey($rel) -and $have[$rel] -eq $f.Length) { $have.Remove($rel); continue }
    $have.Remove($rel)
    $target = Join-Path $out $rel
    $dir = Split-Path -Parent $target
    if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Force -Path $dir | Out-Null }
    if (Test-Path -LiteralPath $target) { Remove-Item -LiteralPath $target -Force }
    try {
      New-Item -ItemType HardLink -Path $target -Value $f.FullName -ErrorAction Stop | Out-Null
      $linked++
    } catch {
      $failed++; if (-not $err) { $err = $_.Exception.Message }
    }
  }

  # Whatever is left in $have has no transcript anymore.
  foreach ($rel in @($have.Keys)) {
    Remove-Item -LiteralPath (Join-Path $out $rel) -Force
    $removed++
  }
  # Empty folders, deepest first.
  Get-ChildItem -LiteralPath $out -Recurse -Directory -Force |
    Sort-Object { $_.FullName.Length } -Descending |
    Where-Object { -not (Get-ChildItem -LiteralPath $_.FullName -Force | Select-Object -First 1) } |
    ForEach-Object { Remove-Item -LiteralPath $_.FullName -Force }

  $status = @(
    'AI Quota Monitor - Claude Code log links'
    ('last run: ' + (Get-Date).ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ssZ'))
    "logs: $total, newly linked: $linked, removed: $removed, failed: $failed"
  )
  if ($err) { $status += "first error: $err" }
  if ($failed) { $status += "Hard links need this folder on the same drive as $src." }
  Set-Content -LiteralPath (Join-Path $dst 'status.txt') -Value $status -Encoding UTF8

  $readme = Join-Path $dst 'README.txt'
  if (-not (Test-Path -LiteralPath $readme)) {
    Set-Content -LiteralPath $readme -Encoding UTF8 -Value @'
This folder is kept by the "ai-quota-monitor-logs" Claude Code plugin of
AI Quota Monitor. It holds hard links to your Claude Code logs (the same
files, not copies, so no extra disk space), because Chrome no longer lets
extensions read them inside the hidden .claude folder.

Choose this folder in AI Quota Monitor's Settings to see your Claude Code
tokens. Uninstalling the plugin stops the updates; you can then delete this
folder - your Claude Code logs themselves stay untouched.
'@
  }
} finally {
  Remove-Item -LiteralPath $lock -Force
}
exit 0
