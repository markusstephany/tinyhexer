# Tiny Hexer - builds testfloat80 for win32 and win64 and compares the outputs
# Copyright (C) 2001-2027 Markus Stephany
#
# This Source Code Form is subject to the terms of the Mozilla Public
# License, v. 2.0. If a copy of the MPL was not distributed with this
# file, You can obtain one at https://mozilla.org/MPL/2.0/.
param([string]$Fpc = 'C:\lazarus\fpc\3.2.2\bin\x86_64-win64\fpc.exe')
$ErrorActionPreference = 'Stop'
$Here = $PSScriptRoot
$Root = (Resolve-Path (Join-Path $Here '..\..')).Path
$Work = Join-Path ([IO.Path]::GetTempPath()) 'tinyhexer-float80'
New-Item -ItemType Directory -Force $Work | Out-Null
$outs = @{}
foreach ($cpu in 'i386', 'x86_64') {
  $dir = Join-Path $Work $cpu
  New-Item -ItemType Directory -Force $dir | Out-Null
  $exe = Join-Path $dir 'testfloat80.exe'
  $os = if ($cpu -eq 'i386') { 'win32' } else { 'win64' }
  $log = & $Fpc "-P$cpu" "-T$os" -O2 `
    "-Fu$(Join-Path $Root 'src\components')" "-FU$dir" "-o$exe" (Join-Path $Here 'testfloat80.lpr') 2>&1
  if ($LASTEXITCODE -ne 0) { $log | Select-String 'Error|Fatal' | ForEach-Object { Write-Host "  $_" }; exit 1 }
  $txt = Join-Path $dir 'out.txt'
  $proc = Start-Process -FilePath $exe -ArgumentList "`"$txt`"" -PassThru -NoNewWindow
  if (-not $proc.WaitForExit(120000)) { Stop-Process -Id $proc.Id -Force; Write-Host "  ${cpu}: haengt (abgebrochen)"; exit 1 }
  $all = Get-Content $txt
  $outs[$cpu] = @($all | Where-Object { -not $_.StartsWith('  DIGITS') })
  $digits = @($all | Where-Object { $_.StartsWith('  DIGITS ') -and -not $_.StartsWith('  DIGITS count') })
  if ($digits.Count) { Write-Host "  ${cpu}: Str weicht in $($digits.Count) Faellen von den exakten Ziffern ab" }
}
$a = $outs['i386']; $b = $outs['x86_64']
Write-Host "  win32: $($a.Count) Zeilen"
Write-Host "  win64: $($b.Count) Zeilen"
$n = [Math]::Min($a.Count, $b.Count)
# known: TryStrToFloat of fpc on win32 gives 0 instead of infinity for a value
# just above the largest extended; win64 gives infinity
$known = 0
$differ = @(for ($i = 0; $i -lt $n; $i++) {
  if ($a[$i] -ne $b[$i]) {
    if ($a[$i] -match '^text .* = (0000|8000):0000000000000000$' -and $b[$i] -match '^text .* = (7FFF|FFFF):8000000000000000$') { $known++ }
    else { $i }
  }
})
if ($known) { Write-Host "  bekannter FPC-Fehler (0 statt Unendlich beim Einlesen, nur win32): $known" }
Write-Host "  abweichende Zeilen: $($differ.Count)"
# per operation
$differ | ForEach-Object { ($a[$_] -split ' ')[0] } | Group-Object | Sort-Object Count -Descending |
  ForEach-Object { Write-Host ("    {0,-8} {1}" -f $_.Name, $_.Count) }
$differ | Select-Object -First 12 | ForEach-Object { Write-Host "    32: $($a[$_])"; Write-Host "    64: $($b[$_])" }
if ($differ.Count -or $a.Count -ne $b.Count) { exit 1 }
