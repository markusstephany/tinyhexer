(*
  Tiny Hexer - unit tests
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

{ functions of a dll in scripts (DLLFUNC) }
unit tcScriptDll;

{$mode delphi}

interface

uses
  Windows, SysUtils, Types, StrUtils, fpcunit, testregistry, uScript, uCmdEffect, uPermit;

type
  TTestScriptDll = class(TTestCase)
  private
    FScript: TScript;
    // the text r at the end, or ERR and the message
    function Run(const ALines: array of string): string;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure NoTagOfResult;
    procedure TextWithSize;
    procedure StructureArrives;
    procedure SingleByValue;
    procedure FunctionByIndex;
    procedure TextOfOneLetter;
  end;

implementation

const
  NL = #13#10;

procedure TTestScriptDll.SetUp;
begin
  FScript := TScript.Create;
  // a dll is only for the user and own scripts
  PushActor(akUser);
end;

procedure TTestScriptDll.TearDown;
begin
  PopActors(0);
  FreeAndNil(FScript);
end;

function TTestScriptDll.Run(const ALines: array of string): string;
var
  S, L: string;
begin
  S := '';
  for L in ALines do
    S := S + L + NL;
  try
    FScript.LoadFromString(S + 'r = r + ""' + NL, 'unittest');
    try
      FScript.Run;
    except
      FScript.RaiseScriptError;
      raise;
    end;
    Result := FScript.TextVarValue(FScript.LastAssignment);
  except
    on E: Exception do
      Result := 'ERR ' + E.Message;
  end;
end;

// leaves something behind on the stack
procedure Dirty;
var
  A: array[0..16383] of Byte;
begin
  FillChar(A, SizeOf(A), $5A);
  if A[GetTickCount and 1023] = 0 then
    Abort;
end;

procedure TTestScriptDll.NoTagOfResult;
var
  i: Integer;
  Got: string;
begin
  Got := '';
  for i := 1 to 5 do
  begin
    Dirty;
    Got := Got + Run(['dllfunc muldiv kernel32.dll name MulDiv out dword in dword dword dword',
      'var v dword r text', 'v = muldiv(1000, 7, 3)', 'r = dec(v) + "/" + dec(tag_pos(@v))']) + ' ';
  end;
  AssertEquals(Trim(DupeString('2333/-1 ', 5)), Trim(Got));
end;

{ what the script wrote into a parameter of a fixed length arrives }
procedure TTestScriptDll.TextWithSize;
begin
  AssertEquals('without length', '3', Run(['dllfunc slen kernel32.dll name lstrlenA out dword in @text',
    'var t text r text', 't = "abc"', 'r = dec(slen(@t))']));
  AssertEquals('text[8]', '3', Run(['dllfunc slen kernel32.dll name lstrlenA out dword in @text[8]',
    'var t text r text', 't = "abc"', 'r = dec(slen(@t))']));
  AssertEquals('the whole size comes back', '8', Run(['dllfunc slen kernel32.dll name lstrlenA out dword in @text[8]',
    'var t text r text', 't = "abc"', 'slen(@t)', 'r = dec(textlen(t))']));
  AssertEquals('too long', 'ERR', Copy(Run(['dllfunc slen kernel32.dll name lstrlenA out dword in @text[2]',
    'var t text r text', 't = "abc"', 'r = dec(slen(@t))']), 1, 3));
end;

{ GlobalMemoryStatusEx only reads, and only if the first field has the size }
procedure TTestScriptDll.StructureArrives;
begin
  AssertEquals('1 64', Run([
    'structure _MEMORYSTATUSEX dwLength longword dwMemoryLoad longword total qword avail qword totalpage qword ' +
    'availpage qword totalvirtual qword availvirtual qword availext qword',
    'dllfunc memstatus kernel32.dll name GlobalMemoryStatusEx out longword in @_MEMORYSTATUSEX',
    'var m _MEMORYSTATUSEX r text', 'm~dwLength = 64', 'r = dec(memstatus(@m))', 'r = r + " " + dec(m~dwLength)']));
end;

{ VarI4FromR4 rounds a float and changes nothing else }
procedure TTestScriptDll.SingleByValue;
begin
  AssertEquals('text works', '3', Run(['dllfunc slen kernel32.dll name lstrlenA out dword in text',
    'var r text', 'r = dec(slen("abc"))']));
  AssertEquals('7', Run(['dllfunc r4toi4 oleaut32.dll name VarI4FromR4 out longword in single @siglongword',
    'var i siglongword n longword f single r text', 'f = 7.0', 'n = r4toi4(f, @i)', 'r = dec(i)']));
end;

{ GetCurrentProcessId by its number in the dll }
procedure TTestScriptDll.FunctionByIndex;
var
  H: HMODULE;
  Wanted: Pointer;
  i: Integer;
begin
  H := GetModuleHandle('kernel32.dll');
  Wanted := GetProcAddress(H, 'GetCurrentProcessId');
  i := 1;
  while (i < 4000) and (GetProcAddress(H, PChar(PtrUInt(i))) <> Wanted) do
    Inc(i);
  AssertTrue('number found', i < 4000);
  AssertEquals('by name', IntToStr(GetCurrentProcessId), Run([
    'dllfunc pid kernel32.dll name GetCurrentProcessId out longword', 'var r text', 'r = dec(pid)']));
  AssertEquals('by number', IntToStr(GetCurrentProcessId), Run([
    Format('dllfunc pid kernel32.dll index %d out longword', [i]), 'var r text', 'r = dec(pid)']));
  for i in TIntegerDynArray.Create(0, 65536) do
    AssertEquals(IntToStr(i), 'ERR', Copy(Run([Format('dllfunc pid kernel32.dll index %d out longword', [i]),
      'var r text', 'r = dec(pid)']), 1, 3));
end;

{ a text of one letter is passed as a pointer, too. lstrlenA gives 0 for an invalid one }
procedure TTestScriptDll.TextOfOneLetter;

  function Len(const AExpr: string): string;
  begin
    Result := Run(['dllfunc slen kernel32.dll name lstrlenA out dword in text', 'var t text r text', 't = "a"',
      'r = dec(slen(' + AExpr + '))']);
  end;

begin
  AssertEquals('"ab", variable, textcopy, "a"', '2 1 1 1', Len('"ab"') + ' ' + Len('t') + ' ' +
    Len('textcopy("abc", 1, 1)') + ' ' + Len('"a"'));
end;

initialization
  RegisterTest(TTestScriptDll);
end.
