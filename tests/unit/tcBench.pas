(*
  Tiny Hexer - unit tests: how fast scripts run
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.

  no limits, the times depend on the computer: they are in the output and in
  %TEMP%\th_bench.txt, to be compared by hand
*)
unit tcBench;

{$mode delphi}

interface

uses
  Windows, SysUtils, Classes, fpcunit, testregistry, uScript;

type
  TTestBench = class(TTestCase)
  published
    procedure Measure;
  end;

implementation

const
  NL = #13#10;

var
  Report: TStringList;

function Join(const Lines: array of string): string;
var
  i: Integer;
begin
  Result := '';
  for i := 0 to High(Lines) do
    Result := Result + Lines[i] + NL;
end;

// AResult: what must be true at the end of the script
procedure Bench(const Name: string; Steps: Int64; const AResult: string; const Lines: array of string);
var
  S: TScript;
  T0, TC, T1, Freq: Int64;
begin
  S := TScript.Create;
  try
    QueryPerformanceFrequency(Freq);
    QueryPerformanceCounter(T0);
    S.LoadFromString(Join(Lines) + 'if not (' + AResult + '): error ''wrong result'': endif' + NL, 'bench');
    QueryPerformanceCounter(TC);
    try
      S.Run;
    except
      S.RaiseScriptError;
      raise;
    end;
    QueryPerformanceCounter(T1);
  finally
    S.Free;
  end;
  Report.Add(Format('%-34s %7.1f ms  %6.3f us per step', [Name, (T1 - TC) * 1000 / Freq,
    (T1 - TC) * 1E6 / Freq / Steps]));
end;

procedure TTestBench.Measure;
const
  N = 300000;
var
  F: string;
  M: TFileStream;
  Buf: array of Byte;
  i: Integer;
begin
  Report := TStringList.Create;
  try
    // 2 statements per round: compare + increment
    Bench('empty loop (while, i = i + 1)', 2 * N, 'i == 300000',
        ['var i longword', 'i = 0',
      'while i < ' + IntToStr(N), 'i = i + 1', 'endwhile']);
    // 3 per round
    Bench('arithmetic (s = s + i * 3 - 1)', 3 * N, 's == 134999250000',
        ['var i longword s sigqword', 'i = 0', 's = 0',
      'while i < ' + IntToStr(N), 's = s + i * 3 - 1', 'i = i + 1', 'endwhile']);
    // 3 per round
    Bench('if/else in a loop', 3 * N, 'a == 450001',
        ['var i longword a longword', 'i = 0', 'a = 0',
      'while i < ' + IntToStr(N), 'if i > 150000: a = a + 1: else: a = a + 2: endif', 'i = i + 1',
      'endwhile']);
    // 3 per round
    Bench('built-in functions (textlen, hex)', 3 * N, 'i == 300000',
        ['var i longword a sigqword', 'i = 0',
      'while i < ' + IntToStr(N), 'a = textlen(hex(i))', 'i = i + 1', 'endwhile']);
    // 3 per round, 50000 rounds
    Bench('text append (t = t + "ab")', 3 * 50000, 'textlen(t) == 100000',
        ['var i longword t text', 'i = 0',
      'while i < 50000', 't = t + "ab"', 'i = i + 1', 'endwhile']);
    // fileread of single bytes from a file on disk
    F := GetTempDir + 'th_bench.bin';
    SetLength(Buf, N);
    for i := 0 to N - 1 do
      Buf[i] := Byte(i * 7);
    M := TFileStream.Create(F, fmCreate);
    try
      M.WriteBuffer(Buf[0], N);
    finally
      M.Free;
    end;
    try
      Bench('fileread byte by byte (file)', 3 * N, 's == 38249584',
        ['var f file b byte i longword s longword',
        'f = fileopen(''' + F + ''', ''r'')', 'i = 0', 's = 0',
        'while i < ' + IntToStr(N), 'fileread f, b', 's = s + b', 'i = i + 1', 'endwhile',
        'fileclose f']);
      Bench('fileread longword by longword', 3 * (N div 4), 's == 160431384619504',
        ['var f file b longword i longword s sigqword',
        'f = fileopen(''' + F + ''', ''r'')', 'i = 0', 's = 0',
        'while i < ' + IntToStr(N div 4), 'fileread f, b', 's = s + b', 'i = i + 1', 'endwhile',
        'fileclose f']);
      Bench('filepos and filesize', 2 * (N div 4), 'filepos(f) == 75000',
        ['var f file b byte p sigqword',
        'f = fileopen(''' + F + ''', ''r'')', 'p = filesize(f) / 4',
        'while filepos(f) < p', 'fileread f, b', 'endwhile']);
      Bench('fileseek all over the file', 4 * (N div 4), 's == 161034278373604',
        ['var f file b longword i longword s sigqword',
        'f = fileopen(''' + F + ''', ''r'')', 'i = 0', 's = 0',
        'while i < ' + IntToStr(N div 4), 'fileseek f, (i * 7919) mod 290000', 'fileread f, b', 's = s + b',
        'i = i + 1', 'endwhile', 'fileclose f']);
    finally
      SysUtils.DeleteFile(F);
    end;
    Report.SaveToFile(GetTempDir + 'th_bench.txt');
    WriteLn;
    Write(Report.Text);
  finally
    FreeAndNil(Report);
  end;
end;

initialization
  RegisterTest(TTestBench);

end.
