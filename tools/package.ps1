# Tiny Hexer - package script
# Copyright (C) 2001-2027 Markus Stephany
#
# This Source Code Form is subject to the terms of the Mozilla Public
# License, v. 2.0. If a copy of the MPL was not distributed with this
# file, You can obtain one at https://mozilla.org/MPL/2.0/.

# Builds the release files in dist\:
#
#   TinyHexer-<version>.msi                 installer, current user only
#   TinyHexer-<version>-portable.zip        unpack and run
#
#   .\tools\package.ps1            rebuild everything first (build.ps1 -Clean)
#   .\tools\package.ps1 -NoBuild   package what is in bin\ and help\ (build.ps1)
#
# The version is taken from src\tinyhexer.lpi. The MSI needs the WiX Toolset 5,
# installed as local dotnet tool (dotnet-tools.json, "dotnet tool restore"),
# and its UI and Util extensions, which the script adds itself.

param([switch]$NoBuild)

$ErrorActionPreference = 'Stop'
$Root = Split-Path -Parent $PSScriptRoot
$Bin = Join-Path $Root 'bin'
$Dist = Join-Path $Root 'dist'

if (-not $NoBuild) {
  & (Join-Path $PSScriptRoot 'build.ps1') -Clean
  if ($LASTEXITCODE) { throw 'build failed' }
}

# version from the project: major.minor.revision (the build number is not used)
[xml]$lpi = Get-Content (Join-Path $Root 'src\tinyhexer.lpi')
$vi = $lpi.CONFIG.ProjectOptions.VersionInfo
function VerPart($n) { if ($n) { [int]$n.Value } else { 0 } }
$Version = '{0}.{1}.{2}' -f (VerPart $vi.MajorVersionNr), (VerPart $vi.MinorVersionNr), (VerPart $vi.RevisionNr)
Write-Host "Tiny Hexer $Version"

# a rest of the script probes would be published with bin\scripts
if (Test-Path (Join-Path $Bin 'scripts\probes')) { throw 'run-probes left bin\scripts\probes' }

# stage: program, scripts, help, license
$Stage = Join-Path $Dist 'stage'
$App = Join-Path $Stage 'Tiny Hexer'
if (Test-Path $Stage) { Remove-Item $Stage -Recurse -Force }
New-Item -ItemType Directory -Force $App | Out-Null
Get-ChildItem $Bin -File | Where-Object { $_.Extension -in '.exe', '.hlt' } |
  Copy-Item -Destination $App
Copy-Item (Join-Path $Bin 'scripts') -Destination $App -Recurse
Copy-Item (Join-Path $Root 'help') -Destination $App -Recurse
Copy-Item (Join-Path $Root 'LICENSE') -Destination (Join-Path $App 'LICENSE.txt')

# remove the debug information from the programs
$strip = 'C:\lazarus\fpc\3.2.2\bin\x86_64-win64\strip.exe'
if ($env:FPCSTRIP) { $strip = $env:FPCSTRIP }
Get-ChildItem $App -File -Recurse | Where-Object { $_.Extension -eq '.exe' } | ForEach-Object {
  & $strip --strip-all $_.FullName
  if ($LASTEXITCODE) { throw "strip failed: $($_.Name)" }
}

# portable zip
$Zip = Join-Path $Dist "TinyHexer-$Version-portable.zip"
if (Test-Path $Zip) { Remove-Item $Zip -Force }
Compress-Archive -Path $App -DestinationPath $Zip
Write-Host "  $Zip"

# msi
$Msi = Join-Path $Dist "TinyHexer-$Version.msi"
Push-Location $Root
try {
  dotnet tool restore | Out-Null
  # the wizard dialogs and the "launch" action (wix keeps them in its own cache)
  foreach ($ext in 'WixToolset.UI.wixext', 'WixToolset.Util.wixext') {
    dotnet tool run wix extension add -g "$ext/5.0.2" | Out-Null
    if ($LASTEXITCODE) { throw "wix extension $ext failed" }
  }
  dotnet tool run wix build (Join-Path $PSScriptRoot 'installer\TinyHexer.wxs') -arch x64 `
    -ext WixToolset.UI.wixext -ext WixToolset.Util.wixext `
    -d "Version=$Version" -d "SourceDir=$App" -o $Msi
  if ($LASTEXITCODE) { throw 'wix build failed' }
} finally { Pop-Location }
Remove-Item ([IO.Path]::ChangeExtension($Msi, '.wixpdb')) -ErrorAction SilentlyContinue
Write-Host "  $Msi"
