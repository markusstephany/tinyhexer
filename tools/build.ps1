# Tiny Hexer - build script
# Copyright (C) 2001-2027 Markus Stephany
#
# This Source Code Form is subject to the terms of the Mozilla Public
# License, v. 2.0. If a copy of the MPL was not distributed with this
# file, You can obtain one at https://mozilla.org/MPL/2.0/.

# Builds Tiny Hexer (64 bit): the program, the runtime files and the help.
#
#   .\tools\build.ps1              build what changed
#   .\tools\build.ps1 -Clean       rebuild everything (lazbuild -B)
#   .\tools\build.ps1 -DebugBuild  also build bin\dbg\tinyhexer.exe (with debug info)
#   .\tools\build.ps1 -Test        afterwards run the unit tests, then testorig and the script
#                                  probes in the dark design (another one if the environment
#                                  variable TH_THEME names it)
#   .\tools\build.ps1 -Test -BothThemes
#                                  the same in the dark and in the light design: before a
#                                  release and after changes to drawing (theme engine, colors,
#                                  owner drawing)
#   .\tools\build.ps1 -UiTest      afterwards run the user interface tests (tests\ui);
#                                  they use the real mouse and keyboard for some
#                                  minutes: do not use the computer meanwhile
#
# The result is in bin\ (tinyhexer.exe, thmcp.exe, scripts, alphanumeric.hlt) and
# bin\dev (thcheck.exe, checks scripts without the program; not in the package); the
# help pages stay in help\, the program finds them there when it runs from bin\.
#
# lazbuild is taken from -Lazbuild, the environment variable LAZBUILD,
# C:\lazarus\lazbuild.exe or the PATH, in this order.
param(
  [switch]$Clean,
  [switch]$DebugBuild,
  [switch]$Test,
  [switch]$UiTest,
  [switch]$BothThemes,
  [switch]$NoHelp,
  [string]$Lazbuild
)
$ErrorActionPreference = 'Stop'
$Root = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$Bin = Join-Path $Root 'bin'

function Find-Tool([string[]]$Candidates, [string]$Name) {
  foreach ($c in $Candidates) {
    if ($c -and (Test-Path $c)) { return (Resolve-Path $c).Path }
  }
  $cmd = Get-Command $Name -ErrorAction SilentlyContinue
  if ($cmd) { return $cmd.Source }
  throw "$Name not found"
}

$Laz = Find-Tool @($Lazbuild, $env:LAZBUILD, 'C:\lazarus\lazbuild.exe') 'lazbuild'

# programs that are still those of the last build, because they run
$Locked = @()

function Test-Locked([string]$File) {
  if (-not (Test-Path $File)) { return $false }
  try { [IO.File]::Open($File, 'Open', 'ReadWrite', 'None').Close(); return $false } catch { return $true }
}

# builds one project; stops the script on a compile error and returns the
# warnings of our own sources. $Exe: it may be running (an ai tool keeps thmcp),
# then it stays as it is and the script goes on
function Build-Project([string]$Project, [string]$Exe) {
  $name = [IO.Path]::GetFileNameWithoutExtension($Project)
  $lzArgs = @('--verbose')
  if ($Clean) { $lzArgs += '-B' }
  $out = & $Laz @lzArgs $Project 2>&1 | ForEach-Object { "$_" }
  $failed = $LASTEXITCODE -ne 0
  $own = $out | Where-Object { $_ -like "*$Root*" -or $_ -match '^[^:]+\.(pas|dpr|inc|lpr)\(' }
  $errors = $own | Where-Object { $_ -match '\b(Error|Fatal): ' }
  $warnings = @($own | Where-Object { $_ -match '\bWarning: \(\d+\)' } | Sort-Object -Unique)
  $label = "  {0,-22}" -f $name
  if ($failed -and $Exe -and (Test-Locked $Exe) -and
      -not ($errors | Where-Object { $_ -match '\.(pas|inc|lpr)\(\d+' })) {
    Write-Host "$label läuft gerade, nicht erneuert" -ForegroundColor Yellow
    $script:Locked += $Exe
    return $warnings
  }
  if ($failed -or $errors) {
    Write-Host "$label FEHLER" -ForegroundColor Red
    ($errors + ($out | Where-Object { $_ -match '\b(Error|Fatal): ' })) | Sort-Object -Unique | Select-Object -First 20 | ForEach-Object { Write-Host "    $_" }
    exit 1
  }
  if ($warnings.Count) { Write-Host "$label ok, $($warnings.Count) Warnung(en)" -ForegroundColor Yellow }
  else { Write-Host "$label ok" }
  return $warnings
}

$started = Get-Date
$warnings = @()

# the compiler does not see that only the images of the modules have changed:
# without its unit the resources are made again
$images = Get-Item (Join-Path $Root 'src\modules\modules.rc')
Get-ChildItem (Join-Path $Root 'src'), (Join-Path $Root 'tests') -Recurse -Filter 'uAllModules.ppu' |
  Where-Object { $_.LastWriteTime -lt $images.LastWriteTime } | Remove-Item
# nor that only a form (.lfm) has changed
$forms = @{}
Get-ChildItem (Join-Path $Root 'src') -Recurse -Filter '*.lfm' | ForEach-Object { $forms[$_.BaseName] = $_.LastWriteTime }
Get-ChildItem (Join-Path $Root 'src'), (Join-Path $Root 'tests') -Recurse -Filter '*.ppu' |
  Where-Object { $forms.ContainsKey($_.BaseName) -and $_.LastWriteTime -lt $forms[$_.BaseName] } | Remove-Item

Write-Host 'Programm'
$warnings += @(Build-Project (Join-Path $Root 'src\tinyhexer.lpi'))
if ($DebugBuild) { $warnings += @(Build-Project (Join-Path $Root 'src\tinyhexer_dbg.lpi')) }
# the stdio bridge for ai tools
$warnings += @(Build-Project (Join-Path $Root 'src\thmcp\thmcp.lpi') (Join-Path $Bin 'thmcp.exe'))

Write-Host 'Laufzeitdateien'
$runtime = Join-Path $Root 'runtime'
$targets = @($Bin)
if ($DebugBuild) { $targets += (Join-Path $Bin 'dbg') }
foreach ($t in $targets) {
  New-Item -ItemType Directory -Force $t | Out-Null
  # bin\scripts mirrors runtime\scripts: scripts removed there go here as well
  $scripts = Join-Path $t 'scripts'
  if (Test-Path $scripts) { Remove-Item $scripts -Recurse -Force }
  Copy-Item -Path (Join-Path $runtime '*') -Destination $t -Recurse -Force
}
Write-Host ("  {0} Dateien nach $(Split-Path $Bin -Leaf) kopiert" -f (Get-ChildItem $runtime -Recurse -File).Count)

# every script compiles (checked as in the program, without running it)
Write-Host 'Skripte'
New-Item -ItemType Directory -Force (Join-Path $Bin 'dev') | Out-Null
$warnings += @(Build-Project (Join-Path $Root 'src\thcheck\thcheck.lpi'))
$check = & (Join-Path $Bin 'dev\thcheck.exe') (Join-Path $runtime 'scripts') 2>&1 | ForEach-Object { "$_" }
$checkExit = $LASTEXITCODE
$check | ForEach-Object { Write-Host "  $_" }
if ($checkExit -ne 0) { exit 1 }

# debug info whose program is gone
foreach ($t in $targets) {
  Get-ChildItem $t -Filter '*.dbg' | Where-Object {
    -not (Test-Path (Join-Path $t ($_.BaseName + '.exe')))
  } | Remove-Item
}

if (-not $NoHelp) {
  Write-Host 'Hilfe'
  $py = Find-Tool @() 'python'
  $h = & $py -I (Join-Path $Root 'tools\helpbuild.py') 2>&1
  if ($LASTEXITCODE -ne 0) { $h | ForEach-Object { Write-Host "    $_" }; exit 1 }
  Write-Host "  $($h | Select-Object -Last 1)"
}

if ($Test) {
  Write-Host 'Tests'
  # unit tests (FPCUnit, no window); thunit itself never touches the settings
  # file or a running Tiny Hexer (tests\unit\uTestRun)
  $warnings += @(Build-Project (Join-Path $Root 'tests\unit\thunit.lpi'))
  $unit = & (Join-Path $Root 'tests\unit\thunit.exe') --all --format=plainnotiming 2>&1 | ForEach-Object { "$_" }
  $unitExit = $LASTEXITCODE
  $n = ($unit | Where-Object { $_ -match '^Number of run tests:' }) -replace '\D', ''
  if ($unitExit -ne 0) {
    $unit | Where-Object { $_ -match 'Failed:|Error:' } | ForEach-Object { Write-Host "    $_" -ForegroundColor Red }
    Write-Host "  Unit-Tests: FEHLER ($n Tests)" -ForegroundColor Red
  } else {
    Write-Host "  Unit-Tests: $n OK"
  }
  $warnings += @(Build-Project (Join-Path $Root 'tests\orig\testorig.lpi'))
  # testorig and the probes run in the dark design, with -BothThemes also in the light one;
  # TH_THEME set from outside picks one design
  $oldTheme = $env:TH_THEME
  $themes = if ($BothThemes) { @('dark', 'light') } elseif ($oldTheme) { @($oldTheme) } else { @('dark') }
  $failed = $unitExit -ne 0
  foreach ($theme in $themes) {
    $env:TH_THEME = $theme
    Write-Host "  Design $theme"
    $work = Join-Path ([IO.Path]::GetTempPath()) 'tinyhexer-testorig'
    New-Item -ItemType Directory -Force $work | Out-Null
    $log = Join-Path $work 'out.txt'
    $env:U3_APP_DATA_PATH = $work
    $testorig = Join-Path $Root 'tests\orig\testorig.exe'
    $p = Start-Process -FilePath $testorig -ArgumentList '/U3' `
      -WorkingDirectory (Join-Path $Root 'tests\orig') -RedirectStandardOutput $log -PassThru -WindowStyle Normal
    # a design takes about 5 minutes on a slow machine
    if (-not $p.WaitForExit(900000)) {
      # with the programs it has started, they would lock the files of the next build
      & taskkill.exe /PID $p.Id /T /F 2>&1 | Out-Null
      Write-Host '  testorig: Zeitüberschreitung' -ForegroundColor Red
      $env:TH_THEME = $oldTheme
      exit 1
    }
    $lines = Get-Content $log
    $ok = @($lines | Where-Object { $_ -like 'OK*' }).Count
    $fail = $lines | Where-Object { $_ -match '^Fehler:' } | Select-Object -Last 1
    Write-Host "  testorig: $ok OK, $fail"
    $lines | Where-Object { $_ -clike 'FEHLER*' } | ForEach-Object { Write-Host "    $_" -ForegroundColor Red }
    $probes = & (Join-Path $Root 'tests\script\run-probes.ps1') -Exe (Join-Path $Bin 'tinyhexer.exe') 2>&1 | ForEach-Object { "$_" }
    $probes | Where-Object { $_ -notmatch ' gleich$' -and $_ -notmatch '^Fehler: 0$' } | ForEach-Object { Write-Host "  $_" }
    Write-Host ("  Proben: {0} gleich" -f @($probes | Where-Object { $_ -match ' gleich$' }).Count)
    if ($fail -ne 'Fehler: 0' -or ($probes | Where-Object { $_ -match '^Fehler: [1-9]' })) { $failed = $true }
  }
  $env:TH_THEME = $oldTheme
  if ($failed) { exit 1 }
}

if ($UiTest) {
  Write-Host 'Bedienungstests (Maus und Tastatur nicht benutzen)'
  $ui = Join-Path $Root 'tests\ui\UiTest.csproj'
  $out = & dotnet run --project $ui -c Release -- (Join-Path $Bin 'tinyhexer.exe') 2>&1 | ForEach-Object { "$_" }
  $out | Where-Object { $_ -notlike 'OK*' } | ForEach-Object { Write-Host "  $_" }
  if ($LASTEXITCODE) { exit 1 }
}

if ($warnings.Count) {
  Write-Host "Warnungen ($($warnings.Count)):" -ForegroundColor Yellow
  $warnings | ForEach-Object { Write-Host "  $_" }
}
if ($Locked.Count) {
  Write-Host 'Nicht erneuert, weil das Programm läuft (beenden und noch einmal bauen):' -ForegroundColor Yellow
  $Locked | ForEach-Object { Write-Host "  $_" }
}
Write-Host ("Fertig in {0:mm\:ss}" -f ((Get-Date) - $started))
