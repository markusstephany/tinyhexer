# Tiny Hexer - script probes
# Copyright (C) 2001-2027 Markus Stephany
#
# This Source Code Form is subject to the terms of the Mozilla Public
# License, v. 2.0. If a copy of the MPL was not distributed with this
# file, You can obtain one at https://mozilla.org/MPL/2.0/.

# Runs the script probes against a Tiny Hexer build and compares each output
# with its .expected file. Every probe runs in an own instance in batch mode
# (/NEWINST /NOSETTINGS /BATCH): no window, messages go to <probe>.log, the
# instance ends after the script. A hanging instance is stopped by its id.
# /s runs only scripts of the scripts folder without a question; in /BATCH others
# are refused: every probe is copied to scripts\probes next to the program (removed
# at the end), and a last run checks that a script outside is not run.
# The probes in ask\ call dlls, nobody can allow that here: testorig runs them.
#
#   .\run-probes.ps1                      all probes with an .expected file
#   .\run-probes.ps1 -Probes probe_gui19  single probes
param(
  [string]$Exe = (Join-Path $PSScriptRoot '..\..\bin\tinyhexer.exe'),
  [string[]]$Probes,
  [string]$OutDir = (Join-Path ([IO.Path]::GetTempPath()) 'tinyhexer-probes'),
  [int]$Timeout = 60
)
$ErrorActionPreference = 'Stop'
$T = (Resolve-Path $PSScriptRoot).Path
$Exe = (Resolve-Path $Exe).Path
New-Item -ItemType Directory -Force $OutDir | Out-Null
$cp = [Text.Encoding]::GetEncoding(1252)

# reads a file the instance may still have open
function Read-Shared([string]$Path) {
  $fs = [IO.File]::Open($Path, 'Open', 'Read', 'ReadWrite')
  try { (New-Object IO.StreamReader($fs, $cp)).ReadToEnd() } finally { $fs.Dispose() }
}

# input data of probe_checksums
$bytes = New-Object byte[] 300
for ($i = 0; $i -lt 300; $i++) { $bytes[$i] = [byte](($i * 7 + 3) -band 255) }
[IO.File]::WriteAllBytes((Join-Path $OutDir 'summen.bin'), $bytes)
$env:TH_IN = Join-Path $OutDir 'summen.bin'
$env:TH_DAT = Join-Path $OutDir 'th.dat'

if (-not $Probes) {
  $Probes = Get-ChildItem $T -Filter '*.expected' | Where-Object { Test-Path (Join-Path $T ($_.BaseName + '.ths')) } | ForEach-Object { $_.BaseName } | Sort-Object
}

$failed = 0
$ScriptsDir = Join-Path (Split-Path $Exe) 'scripts\probes'
New-Item -ItemType Directory -Force $ScriptsDir | Out-Null
try {
foreach ($p in $Probes) {
  $out = Join-Path $OutDir "$p.txt"
  $log = Join-Path $OutDir "$p.log"
  Remove-Item -ErrorAction SilentlyContinue $out, $log
  $env:TH_OUT = $out
  $env:TH_SETTINGS = Join-Path $OutDir "$p.dat"
  # the numbered ones change their data files: each gets fresh copies
  $env:PROBE_DIR = if ($p -in 'probe_err', 'probe_sim') { $T } elseif ($p -match '^probe\d+$') { $OutDir } else { '' }
  if ($env:PROBE_DIR -eq $OutDir) {
    Copy-Item "$T\*.bin" $OutDir -Force
    [IO.File]::WriteAllBytes($env:TH_DAT, [byte[]](97, 98, 0, 99, 100))
  }
  Copy-Item "$T\$p.ths" $ScriptsDir -Force
  $proc = Start-Process -FilePath $Exe -ArgumentList @('/NEWINST', '/NOSETTINGS', '/BATCH', "`"$log`"", '/s', "`"$ScriptsDir\$p.ths`"") -PassThru
  $exp = [IO.File]::ReadAllText((Join-Path $T "$p.expected"), $cp)
  $done = $proc.WaitForExit($Timeout * 1000)
  if (-not $done) { Stop-Process -Id $proc.Id -Force -ErrorAction SilentlyContinue; $proc.WaitForExit(5000) | Out-Null }
  $got = ''
  if (Test-Path $out) { $got = (Read-Shared $out).Replace("$T\", '<DIR>\').Replace("$OutDir\", '<OUT>\').Replace("$OutDir\".Replace('\', '\\'), '<OUT>\\') }
  if (-not $done) { "$p ZEITÜBERSCHREITUNG"; $failed++ }
  elseif ($got.Replace("`r`n", "`n") -eq $exp.Replace("`r`n", "`n")) { "$p gleich" }
  else { "$p VERSCHIEDEN ($out)"; $failed++ }
  if ((-not $done -or $got.Replace("`r`n", "`n") -ne $exp.Replace("`r`n", "`n")) -and (Test-Path $log)) {
    Get-Content $log | ForEach-Object { "  $_" }
  }
}

# counter-check: a script outside the scripts folder is refused in batch mode
$out = Join-Path $OutDir 'outside.txt'
$log = Join-Path $OutDir 'outside.log'
Remove-Item -ErrorAction SilentlyContinue $out, $log
$env:TH_OUT = $out
$env:TH_SETTINGS = Join-Path $OutDir 'outside.dat'
$env:PROBE_DIR = ''
$proc = Start-Process -FilePath $Exe -ArgumentList @('/NEWINST', '/NOSETTINGS', '/BATCH', "`"$log`"", '/s', "`"$T\probe1.ths`"") -PassThru
$done = $proc.WaitForExit($Timeout * 1000)
if (-not $done) { Stop-Process -Id $proc.Id -Force -ErrorAction SilentlyContinue; $proc.WaitForExit(5000) | Out-Null }
$text = ''
if (Test-Path $log) { $text = Read-Shared $log }
if ($done -and $proc.ExitCode -eq 1 -and $text.Contains('ERROR: The script') -and
  $text.Contains('was not run: it is not in the scripts folder') -and -not (Test-Path $out)) {
  'outside gleich'
} else {
  "outside VERSCHIEDEN ($log)"
  $failed++
}
} finally {
  Remove-Item $ScriptsDir -Recurse -Force -ErrorAction SilentlyContinue
}
"Fehler: $failed"
exit $failed
