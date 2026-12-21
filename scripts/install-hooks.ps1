# Run once after cloning: copies versioned hooks from .githooks/ into .git/hooks/
$root = Split-Path $PSScriptRoot -Parent
Copy-Item (Join-Path $root '.githooks\*') (Join-Path $root '.git\hooks') -Force
Write-Host "Hooks installed: " ((Get-ChildItem (Join-Path $root '.githooks') -Name) -join ', ')