param([string]$GamePath)
$ErrorActionPreference = 'Stop'
$files = Join-Path $PSScriptRoot 'files'

if (-not $GamePath) {
    $steam = (Get-ItemProperty 'HKCU:\Software\Valve\Steam' -ErrorAction SilentlyContinue).SteamPath
    $libs = @($steam)
    $vdf = "$steam\steamapps\libraryfolders.vdf"
    if ($steam -and (Test-Path $vdf)) {
        $libs += [regex]::Matches((Get-Content $vdf -Raw -Encoding UTF8), '"path"\s+"([^"]+)"') |
            ForEach-Object { $_.Groups[1].Value.Replace('\\', '\') }
    }
    $GamePath = $libs | Where-Object { $_ } | ForEach-Object { "$_\steamapps\common\Icarus" } |
        Where-Object { Test-Path -LiteralPath "$_\Icarus\Binaries\Win64" } | Select-Object -First 1
    if (-not $GamePath) { $GamePath = (Read-Host 'Icarus not found. Paste the Icarus game folder path').Trim('" ') }
    if (Get-Process 'Icarus-Win64-Shipping' -ErrorAction SilentlyContinue) { throw 'Close Icarus first, then run this again.' }
}

$win64 = Join-Path $GamePath 'Icarus\Binaries\Win64'
if (-not (Test-Path -LiteralPath $win64)) { throw "Not an Icarus folder: $GamePath" }
Write-Host "Installing to $GamePath"

if ((Test-Path -LiteralPath "$win64\dwmapi.dll") -or (Test-Path -LiteralPath "$win64\ue4ss")) {
    Write-Host 'UE4SS (or another dwmapi.dll) is already there, so it was left as it is.'
} else {
    Copy-Item -LiteralPath "$files\ue4ss" -Destination $win64 -Recurse
    Copy-Item -LiteralPath "$files\dwmapi.dll" -Destination $win64
    Write-Host 'UE4SS installed.'
}

if (-not (Test-Path -LiteralPath "$win64\ue4ss\UE4SS.dll")) {
    throw "There is an older or different dwmapi.dll setup here. Remove it from $win64, then run this again."
}

# Base Chest Crafting: update the mod but keep any settings.txt they already changed
$src = "$files\ue4ss\Mods\BaseChestCrafting"
$dst = "$win64\ue4ss\Mods\BaseChestCrafting"
New-Item -ItemType Directory -Force "$dst\Scripts" | Out-Null
Get-ChildItem -LiteralPath $src -Recurse -File | ForEach-Object {
    $to = Join-Path $dst $_.FullName.Substring((Get-Item -LiteralPath $src).FullName.Length + 1)
    if ($_.Name -ne 'settings.txt' -or -not (Test-Path -LiteralPath $to)) {
        Copy-Item -LiteralPath $_.FullName -Destination $to -Force
    }
}
Write-Host 'Base Chest Crafting installed.'

$mods = Join-Path $GamePath 'Icarus\Content\Paks\mods'
New-Item -ItemType Directory -Force $mods | Out-Null
Copy-Item "$files\paks\*.pak" -Destination $mods -Force
Write-Host 'MapMarkers installed. You can start Icarus.'
