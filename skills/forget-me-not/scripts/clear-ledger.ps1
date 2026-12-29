# clear-ledger.ps1 - Forget Me Not: completion cleanup.
# Sends ONE finished task's ledger folder to the Recycle Bin (recoverable).
# Refuses anything that is not a finished task folder.
# Exit codes: 0 recycled, 1 recycle failed (folder still present), 2 refused.

param(
    [Parameter(Mandatory = $true)][string]$Task,
    [string]$Root = ''
)

$ErrorActionPreference = 'Stop'

if (-not $Root) { $Root = Join-Path $env:USERPROFILE 'Documents\QwenWork' }
$resume = Join-Path $Root '_resume'

if ($Task -match '[\\/:\*\?"<>\|]' -or $Task -in @('.', '..', '_archive')) {
    Write-Output "REFUSED: bad task slug"
    exit 2
}

$folder = Join-Path $resume $Task
if (-not (Test-Path -LiteralPath $folder -PathType Container)) {
    Write-Output "REFUSED: no ledger folder at $folder"
    exit 2
}

# Must sit directly under _resume (no nested path trick).
$parent = Split-Path -Parent $folder
if ((Split-Path -Leaf $parent) -ne '_resume') {
    Write-Output "REFUSED: folder is not directly under _resume"
    exit 2
}

$taskFile = Join-Path $folder 'task.md'
if (-not (Test-Path -LiteralPath $taskFile)) {
    Write-Output "REFUSED: task.md missing"
    exit 2
}

$taskText = Get-Content -LiteralPath $taskFile -Raw -Encoding UTF8
if ($taskText -notmatch '(?m)^enabled:\s*true\s*$') {
    Write-Output "REFUSED: task is not enabled"
    exit 2
}

$cps = @(Get-ChildItem -LiteralPath $folder -Filter 'cp-*.md' -File | Sort-Object Name)
if ($cps.Count -eq 0) {
    Write-Output "REFUSED: no checkpoints"
    exit 2
}

$names = @{}
foreach ($c in $cps) { $names[$c.Name] = $true }

$tips = @()
foreach ($c in $cps) {
    $t = Get-Content -LiteralPath $c.FullName -Raw -Encoding UTF8
    $p = ''
    if ($t -match '(?m)^parent:\s*(\S+)') { $p = $Matches[1].Trim('"') }
    if (-not $p -or $p -eq 'none' -or -not $names.ContainsKey($p)) { $tips += $c }
}

if ($tips.Count -ne 1) {
    Write-Output "REFUSED: expected exactly one tip checkpoint, found $($tips.Count) (fork or orphan)"
    exit 2
}

$tip = $tips[0]
$tipText = Get-Content -LiteralPath $tip.FullName -Raw -Encoding UTF8
if ($tipText -notmatch '(?m)^status:\s*done\s*$') {
    Write-Output "REFUSED: tip $($tip.Name) is not status: done"
    exit 2
}

# Recoverable removal: Recycle Bin, never a permanent erase.
Add-Type -AssemblyName Microsoft.VisualBasic
[Microsoft.VisualBasic.FileIO.FileSystem]::DeleteDirectory($folder, 'OnlyErrorDialogs', 'SendToRecycleBin')

if (Test-Path -LiteralPath $folder) {
    Write-Output "FAILED: folder still present: $folder"
    exit 1
}

Write-Output "RECYCLED: $folder"
exit 0
