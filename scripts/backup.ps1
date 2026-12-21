# Backup the whole repo (all branches and tags) as ONE git bundle, then prove it restores.
# No git config is touched and no remote is added. Usage:
#   powershell -File scripts\backup.ps1 -Dest "<folder>"          # e.g. a NAS share folder you choose
#   powershell -File scripts\backup.ps1 -Dest "<folder>" -SkipRestoreTest
param([Parameter(Mandatory = $true)][string]$Dest, [switch]$SkipRestoreTest)
$ErrorActionPreference = "Continue"   # git prints success text on stderr; we check exit codes explicitly
$root = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
Set-Location $root
$godot = $(if ($env:GODOT_EXE) { $env:GODOT_EXE } else { "godot" })
$bp = Join-Path $root ".githooks\boundary-patterns.local"
if (Test-Path $bp) { $other = (Get-Content $bp | Where-Object { $_.Trim() -and -not $_.StartsWith("#") } | ForEach-Object { [regex]::Escape($_.Trim()) }) -join "|"; if ($other -and $Dest -match $other) { throw "Refusing: destination looks like another project." } }
New-Item -ItemType Directory -Force $Dest | Out-Null
$stamp = Get-Date -Format "yyyyMMdd-HHmmss"
$bundle = Join-Path $Dest ("ai-dev-harness-" + $stamp + ".bundle")
git bundle create $bundle --all 2>&1 | Out-Null
if ($LASTEXITCODE -ne 0) { throw "bundle create failed" }
$v = git bundle verify $bundle 2>&1 | Out-String
if ($LASTEXITCODE -ne 0) { throw "bundle verify failed: $v" }
$size = [math]::Round((Get-Item $bundle).Length / 1MB, 2)
$head = git rev-parse HEAD
$count = [int](git rev-list --count --all)
"bundle: $bundle ($size MB)  HEAD=$head  commits(all refs)=$count"
if (-not $SkipRestoreTest) {
    $tmp = Join-Path $env:TEMP ("restore-test-" + $stamp)
    git clone $bundle $tmp 2>&1 | Out-Null
    if ($LASTEXITCODE -ne 0) { throw "clone from bundle failed" }
    $rc = [int](git -C $tmp rev-list --count --all)
    $th = git -C $tmp rev-parse HEAD
    if ($th -ne $head) { throw "restored HEAD $th != $head" }
    Push-Location (Join-Path $tmp "project")
    & $godot --headless --import 2>&1 | Out-Null
    $o = & $godot --headless -s addons/gut/gut_cmdln.gd "-gdir=res://tests/" -gprefix=test_ -gexit 2>&1 | Out-String
    $gx = $LASTEXITCODE
    Pop-Location
    $t = [regex]::Match($o, '(?m)^\s*Tests\s+(\d+)'); $n = if ($t.Success) { [int]$t.Groups[1].Value } else { 0 }
    "restore: HEAD match=$($th -eq $head) commits=$rc (source all-refs=$count) GUT exit=$gx tests=$n"
    Remove-Item $tmp -Recurse -Force
    if ($gx -ne 0 -or $n -lt 1) { throw "restore test FAILED" }
}
# Only a different volume or a network path counts as a recorded backup (same-disk copies protect nothing).
$projDrive = (Split-Path $root -Qualifier).TrimEnd(":").ToUpper()
$full = (Resolve-Path $Dest).Path
$destDrive = if ($full.StartsWith("\\")) { "UNC" } else { (Split-Path $full -Qualifier).TrimEnd(":").ToUpper() }
if ($destDrive -eq $projDrive) {
    "WARNING: destination is on the project drive (${projDrive}:). Bundle written but NOT recorded as a backup. Use another drive or a NAS path."
    exit 2
}
New-Item -ItemType Directory -Force (Join-Path $root "docs\verify") | Out-Null
[IO.File]::WriteAllText((Join-Path $root "docs\verify\last-backup.txt"), "$bundle  HEAD=$head  at $(Get-Date -Format s)", (New-Object Text.UTF8Encoding $false))
"BACKUP OK"
