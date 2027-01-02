(*
  Tiny Hexer - module: highlight values
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.

  specific data values have their own colors in the editor
*)
unit uHighlights;

{$mode delphi}

interface

uses
  Classes, Graphics, THHexEditor, uModules;

type
  THighlightPane = (hpBoth, hpHex, hpChars);
  THighlightPatternKind = (hpkSequence, hpkAny);

  THighlight = record
    Pattern: string;
    Fore: Cardinal; // clNone: the color of the editor
    Back: Cardinal;
    Kind: THighlightPatternKind;
    Pane: THighlightPane;
    Bold: Boolean;
  end;

  THighlights = array of THighlight;

  TValueHighlights = class(TModule)
  private
    FHost: IModuleHost;
    FItems: THighlights;
    FOn: Boolean;
    procedure Switch(Value: Boolean);
    procedure GetColors(Editor: TCustomTHHexEditor; var Fore, Back: TColor; var Bold: Boolean;
      Data: PChar; Position, Size: Int64; HexPane: Boolean);
    procedure ViewUpdate(Sender: TObject);
    procedure ViewExecute(Sender: TObject);
  public
    class function Name: string; override;
    procedure AddMenus(const Host: IModuleHost); override;
    procedure Start; override;
    // new ones are switched on
    procedure SetItems(const Items: THighlights);
    property Items: THighlights read FItems;
    property Host: IModuleHost read FHost;
    procedure Stop; override;
    procedure LoadSettings; override;
    procedure SaveSettings; override;
    procedure Event(AEvent: TModuleEvent; Editor: TCustomTHHexEditor); override;
  end;

var
  ValueHighlights: TValueHighlights = nil;

const
  // the page of the settings
  PAGE_HIGHLIGHTS = 'highlights';

// the item that colors the byte at Position, -1 without
function FindHighlight(const Items: THighlights; Data: PChar;
  Position, Size: Int64; HexPane: Boolean): Integer;

// *.hlt; loading raises an exception if it is no such file
function LoadHighlights(const FileName: string): THighlights;
procedure SaveHighlights(const Items: THighlights; const FileName: string);

implementation

uses
  SysUtils, uMacro, uPersistence, uDataFile, fpjson, uCmdSpec, uSettings, uUtils, uLog;

const
  CMD_VIEW = 'ViewHighlightValues';
  SECTION = 'Highlighted values';
  KIND = 'list of highlighted values';
  KEY_VALUES = 'values';
  KEY_BYTES = 'bytes';
  KEY_ANY = 'anyOfThem';
  KEY_PANE = 'pane';
  KEY_FORE = 'textColor';
  KEY_BACK = 'backColor';
  KEY_BOLD = 'bold';
  PANES: array[THighlightPane] of string = ('both', 'hex', 'text');

resourcestring
  STR_VIEW = 'Highlight values';
  STR_VIEW_HINT = 'Enable/disable value highlighting';

function FindHighlight(const Items: THighlights; Data: PChar;
  Position, Size: Int64; HexPane: Boolean): Integer;

  function InPane(const H: THighlight): Boolean;
  begin
    if HexPane then
      Result := H.Pane in [hpBoth, hpHex]
    else
      Result := H.Pane in [hpBoth, hpChars];
  end;

  function PatternAt(const Pattern: string; Start: Int64): Boolean;
  begin
    Result := (Pattern <> '') and (Start >= 0) and
      (Length(Pattern) <= Size - Start) and
      CompareMem(@Data[Start], Pointer(Pattern), Length(Pattern));
  end;

var
  i, j: Integer;
begin
  if (Position >= 0) and (Position < Size) then
  begin
    // a value that begins here goes before one that began earlier
    for i := 0 to High(Items) do
      if InPane(Items[i]) then
        if Items[i].Kind = hpkAny then
        begin
          if Pos(Data[Position], Items[i].Pattern) > 0 then
            Exit(i);
        end
        else if PatternAt(Items[i].Pattern, Position) then
          Exit(i);
    for i := 0 to High(Items) do
      if (Items[i].Kind = hpkSequence) and InPane(Items[i]) then
        for j := 1 to Length(Items[i].Pattern) - 1 do
          if (Items[i].Pattern[j + 1] = Data[Position]) and
            PatternAt(Items[i].Pattern, Position - j) then
            Exit(i);
  end;
  Result := -1;
end;

// #rrggbb or the name of a system color
function ColorText(AColor: Cardinal): string;
begin
  if AColor > $FFFFFF then
    Result := ColorToString(TColor(AColor))
  else
    Result := '#' + HexStr(Red(AColor), 2) + HexStr(Green(AColor), 2) + HexStr(Blue(AColor), 2);
end;

function TextColor(const S: string; out AColor: Cardinal): Boolean;
var
  N: LongInt;
begin
  if Copy(S, 1, 1) = '#' then
  begin
    Result := (Length(S) = 7) and TryStrToInt('$' + Copy(S, 2, 6), N) and (N >= 0);
    if Result then
      AColor := Cardinal(RGBToColor(N shr 16, N shr 8, N));
  end
  else
  begin
    Result := IdentToColor(S, N);
    AColor := Cardinal(N);
  end;
end;

function LoadHighlights(const FileName: string): THighlights;
var
  D: TDataFile;
  L: TJSONArray;
  O: TJSONObject;
  i: Integer;

  function Pattern: string;
  var
    S: string;
    n, k: Integer;
  begin
    S := StringReplace(D.Text(O, KEY_BYTES), ' ', '', [rfReplaceAll]);
    if (S = '') or Odd(Length(S)) then
      D.Bad(KEY_BYTES);
    SetLength(Result, Length(S) div 2);
    for n := 1 to Length(Result) do
    begin
      if not TryStrToInt('$' + Copy(S, n * 2 - 1, 2), k) then
        D.Bad(KEY_BYTES);
      Result[n] := Chr(k);
    end;
  end;

  function Color(const Key: string): Cardinal;
  var
    S: string;
  begin
    S := D.Text(O, Key, '');
    if S = '' then
      Result := Cardinal(clNone)
    else if not TextColor(S, Result) then
      D.Bad(Key);
  end;

  function Pane: THighlightPane;
  var
    S: string;
  begin
    S := D.Text(O, KEY_PANE, PANES[hpBoth]);
    for Result in THighlightPane do
      if PANES[Result] = S then
        Exit;
    D.Bad(KEY_PANE);
  end;

begin
  Result := nil;
  D := TDataFile.Load(FileName, KIND);
  try
    L := D.List(D.Root, KEY_VALUES);
    SetLength(Result, L.Count);
    for i := 0 to L.Count - 1 do
    begin
      O := D.ObjectAt(L, i, KEY_VALUES);
      Result[i].Pattern := Pattern;
      Result[i].Kind := hpkSequence;
      if D.Flag(O, KEY_ANY, False) then
        Result[i].Kind := hpkAny;
      Result[i].Pane := Pane;
      Result[i].Fore := Color(KEY_FORE);
      Result[i].Back := Color(KEY_BACK);
      Result[i].Bold := D.Flag(O, KEY_BOLD, False);
    end;
  finally
    D.Free;
  end;
end;

// what is not there has its default: both panes, the colors of the editor
procedure SaveHighlights(const Items: THighlights; const FileName: string);
var
  D: TDataFile;
  L: TJSONArray;
  O: TJSONObject;
  H: THighlight;
  S: string;
  C: Char;
begin
  D := TDataFile.Create(KIND);
  try
    L := TJSONArray.Create;
    D.Root.Add(KEY_VALUES, L);
    for H in Items do
    begin
      O := TJSONObject.Create;
      L.Add(O);
      S := '';
      for C in H.Pattern do
        S := S + ' ' + HexStr(Ord(C), 2);
      O.Add(KEY_BYTES, Copy(S, 2, MaxInt));
      if H.Kind = hpkAny then
        O.Add(KEY_ANY, True);
      if H.Pane <> hpBoth then
        O.Add(KEY_PANE, PANES[H.Pane]);
      if H.Fore <> Cardinal(clNone) then
        O.Add(KEY_FORE, ColorText(H.Fore));
      if H.Back <> Cardinal(clNone) then
        O.Add(KEY_BACK, ColorText(H.Back));
      if H.Bold then
        O.Add(KEY_BOLD, True);
    end;
    D.Save(FileName);
  finally
    D.Free;
  end;
end;

{ TValueHighlights }

class function TValueHighlights.Name: string;
begin
  Result := 'highlighter';
end;

procedure TValueHighlights.AddMenus(const Host: IModuleHost);
var
  Cmd: TModuleCommand;
begin
  FHost := Host;
  Cmd := Default(TModuleCommand);
  Cmd.Name := CMD_VIEW;
  Cmd.Caption := STR_VIEW;
  Cmd.Hint := STR_VIEW_HINT;
  Cmd.Beside := 'ViewSynchronize';
  Cmd.Place := mpBelow;
  Cmd.OnUpdate := ViewUpdate;
  Cmd.OnExecute := ViewExecute;
  Host.AddCommand(Cmd);
  Host.AddLine(CMD_VIEW, mpAbove);
end;

procedure TValueHighlights.Start;
begin
  ValueHighlights := Self;
end;

procedure TValueHighlights.SetItems(const Items: THighlights);
begin
  FItems := Items;
  Switch(FItems <> nil);
end;

procedure TValueHighlights.Stop;
begin
  ValueHighlights := nil;
  if FHost <> nil then
    Switch(False);
end;

procedure TValueHighlights.Switch(Value: Boolean);
begin
  FOn := Value;
  if FOn then
    FHost.SetHighlighter(Self, GetColors)
  else
    FHost.SetHighlighter(Self, nil);
end;

procedure TValueHighlights.GetColors(Editor: TCustomTHHexEditor; var Fore, Back: TColor; var Bold: Boolean;
  Data: PChar; Position, Size: Int64; HexPane: Boolean);
var
  i: Integer;
begin
  i := FindHighlight(FItems, Data, Position, Size, HexPane);
  if i < 0 then
    Exit;
  if FItems[i].Fore <> Cardinal(clNone) then
    Fore := TColor(FItems[i].Fore);
  if FItems[i].Back <> Cardinal(clNone) then
    Back := TColor(FItems[i].Back);
  Bold := FItems[i].Bold;
end;

procedure TValueHighlights.ViewUpdate(Sender: TObject);
begin
  (Sender as TAction).Enabled := FHost.CurrentEditor <> nil;
  (Sender as TAction).Checked := FOn;
end;

procedure TValueHighlights.ViewExecute(Sender: TObject);
var
  S: string;
begin
  if FHost.NextArg(S) then
    Switch(StrToBoolDef(S, not FOn))
  // something to highlight is needed; entered there it is switched on
  else if not FOn and (FItems = nil) then
  begin
    FHost.ShowEditorSettings(PAGE_HIGHLIGHTS);
    if not FOn then
      Exit;
  end
  else
    Switch(not FOn);
  (Sender as TAction).AddParameter(FOn);
end;

procedure TValueHighlights.LoadSettings;
var
  i: Integer;
  H: THighlight;

  function Num(const Key: string; Default: Int64): Int64;
  begin
    Result := LoadOptionInt(SECTION, Key + IntToStr(i), Default);
  end;

  function Pattern: string;
  var
    M: TMemoryStream;
  begin
    M := TMemoryStream.Create;
    try
      LoadConfigData(nil, M, 'Pattern' + IntToStr(i), SECTION);
      SetString(Result, PChar(M.Memory), M.Size);
    finally
      M.Free;
    end;
  end;

begin
  FItems := nil;
  for i := 0 to LoadOptionInt(SECTION, 'Count', 0) - 1 do
  begin
    // left out, and no window while the program starts
    if JSONHalfByte(SettingsFile.GetValue(SECTION, 'Pattern' + IntToStr(i))) then
    begin
      LogFmt(llWarn, 'Settings', 'highlighted value %d left out: odd number of hexadecimal digits', [i + 1]);
      Continue;
    end;
    H.Pattern := Pattern;
    // the number may be wrong in an edited file
    if H.Pattern = '' then
      Break;
    H.Fore := Cardinal(Num('Fore', clNone));
    H.Back := Cardinal(Num('Back', clNone));
    H.Kind := hpkSequence;
    if Num('Kind', 0) = Ord(hpkAny) then
      H.Kind := hpkAny;
    H.Pane := hpBoth;
    case Num('Pane', 0) of
      Ord(hpHex): H.Pane := hpHex;
      Ord(hpChars): H.Pane := hpChars;
    end;
    H.Bold := Num('Bold', 0) <> 0;
    SetLength(FItems, Length(FItems) + 1);
    FItems[High(FItems)] := H;
  end;
  Switch((FItems <> nil) and (LoadOptionInt(SECTION, 'DoHilite', 0) <> 0));
end;

procedure TValueHighlights.SaveSettings;
var
  i: Integer;
  S: TStringStream;

  procedure Num(const Key: string; Value: Int64);
  begin
    SaveOptionInt(SECTION, Key + IntToStr(i), Value);
  end;

begin
  DeleteConfigSection(nil, SECTION);
  SaveOptionInt(SECTION, 'Count', Length(FItems));
  for i := 0 to High(FItems) do
    with FItems[i] do
    begin
      S := TStringStream.Create(Pattern);
      try
        SaveConfigData(nil, S, 'Pattern' + IntToStr(i), SECTION);
      finally
        S.Free;
      end;
      Num('Fore', Fore);
      Num('Back', Back);
      Num('Kind', Ord(Kind));
      Num('Pane', Ord(Pane));
      Num('Bold', Ord(Bold));
    end;
  SaveOptionInt(SECTION, 'DoHilite', Ord(FOn));
end;

procedure TValueHighlights.Event(AEvent: TModuleEvent;
  Editor: TCustomTHHexEditor);
begin
  // a byte also changes the colors of its neighbours
  if (AEvent = meEditorChanged) and FOn and (Editor <> nil) then
    Editor.Invalidate;
end;

initialization
  CmdAddMenu(CMD_VIEW, 'view', 'Switches the highlighting of values on or off.',
    'settings');
  RegisterModule(TValueHighlights);

end.
