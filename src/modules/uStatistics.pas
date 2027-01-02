(*
  Tiny Hexer - module: File/Statistics and the script function STATISTICS
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)
unit uStatistics;

{$mode delphi}

interface

uses
  uPlugins, uModules;

type
  TStatistics = class(TModule)
  private
    FHost: IModuleHost;
    procedure Update(Sender: TObject);
    procedure Execute(Sender: TObject);
    { start, count (-1: up to the end) [, type [, order [, figures [, used range [, @chart]]]]]
      of the current editor }
    procedure Statistics(Sender: TCustomPlugin; const Args: TPluginVars; var Res: TPluginVar);
  public
    class function Name: string; override;
    procedure AddMenus(const Host: IModuleHost); override;
    procedure AddFunctions(Script: TCustomPlugin); override;
  end;

implementation

uses
  SysUtils, Classes, Forms, Math, uMacro, uUtils, uCmdSpec, uCmdEffect, uExpression, THDataTypes, uStatFigures, uStatRun,
  uStatReport, uStrings, fdlgStats;

const
  CMD_STATISTICS = 'FileStatistics';

resourcestring
  STR_STATS = 'Statistics...';
  STR_STATS_HINT = 'Show statistics for the current file';
  STR_STATS_PART = 'STATISTICS(): that part is not in the file';
  STR_STATS_TYPE = 'Unknown data type: %s';

class function TStatistics.Name: string;
begin
  Result := 'statistics';
end;

procedure TStatistics.AddMenus(const Host: IModuleHost);
var
  Cmd: TModuleCommand;
begin
  FHost := Host;
  Cmd := Default(TModuleCommand);
  Cmd.Name := CMD_STATISTICS;
  Cmd.Caption := STR_STATS;
  Cmd.Hint := STR_STATS_HINT;
  Cmd.Beside := 'FilePrint';
  Cmd.Place := mpBelow;
  Cmd.OnUpdate := Update;
  Cmd.OnExecute := Execute;
  Host.AddCommand(Cmd);
  Host.AddLine('FilePrint', mpBelow);
end;

procedure TStatistics.Update(Sender: TObject);
begin
  (Sender as TAction).Enabled := (FHost.CurrentEditor <> nil) and
    (FHost.CurrentEditor.DataSize > 0);
end;

{ parameters: file to export to, close the window after it }
procedure TStatistics.Execute(Sender: TObject);
var
  First, Count: Int64;
  Target: string;
  Selection, CloseIt: Boolean;
  Dlg: TdlgStats;
begin
  Update(Sender);
  if not (Sender as TAction).Enabled then
    Exit;
  Target := '';
  CloseIt := False;
  if FHost.NextArg(Target) then
  begin
    CloseIt := FHost.NextFlag(False);
    // a recorded macro keeps what was passed
    with Sender as TAction do
    begin
      AddParameter(Target);
      AddParameter(CloseIt);
    end;
  end;
  // nobody would close it in ai scripts and /BATCH
  if (Target <> '') and NoDialogs then
    CloseIt := True;
  with FHost.CurrentEditor do
  begin
    Selection := SelCount <> 0;
    First := 0;
    Count := DataSize;
    if Selection then
    begin
      First := Min(SelStart, SelEnd);
      Count := Abs(SelCount);
    end;
  end;
  Dlg := TdlgStats.Create(Application);
  try
    Dlg.Execute(FHost, CurrentEditorName(FHost), Selection, First, Count, Target,
      CloseIt);
  finally
    Dlg.Free;
  end;
end;

procedure TStatistics.AddFunctions(Script: TCustomPlugin);
begin
  Script.AddExtFunc('STATISTICS', 2, 7, vkText, Statistics, nil, [ceEditorRead]);
end;

procedure TStatistics.Statistics(Sender: TCustomPlugin; const Args: TPluginVars;
  var Res: TPluginVar);
var
  First, Count: Int64;
  Kind: TDataType;
  BigEndian: Boolean;
  Figures: TStatFigures;
  Report: TStatReport;
  Calc: TStatCalc;
  Run: TStatRun;
  Data: PByte;

  function Arg(Index: Integer; const Default: string): string;
  begin
    Result := Default;
    if Length(Args) > Index then
      Result := Sender.TextVarValue(Args[Index]);
  end;

  function SameAsShown: Boolean;
  begin
    Result := (ShownReport <> nil) and ShownReport.Valid and (ShownReport.Offset = First) and
      (ShownReport.ByteCount = Count) and (ShownReport.Values.DataType = Kind) and
      (ShownReport.Values.BigEndian = BigEndian) and (ShownReport.Figures = Figures);
  end;

begin
  Res.Kind := vkText;
  Res._Tag.HasTag := False;
  if (Length(Args) > 6) and (Sender.RefVarValue(Args[6])^.Kind <> vkText) then
    Sender.TypeMismatchError;
  if FHost.CurrentEditor = nil then
    raise Exception.Create(STR_ERR_EDIT_NOEDITOR);
  First := Sender.OrdinalVarValue(Args[0]);
  Count := Sender.OrdinalVarValue(Args[1]);
  if Count = -1 then
    Count := FHost.CurrentEditor.DataSize - First;
  if (First < 0) or (Count <= 0) or (First > FHost.CurrentEditor.DataSize - Count) then
    raise Exception.Create(STR_STATS_PART);
  Kind := FindDataType(Arg(2, 'u8'));
  if (Kind = nil) or (Kind.Kind = nkNone) then
    raise Exception.CreateFmt(STR_STATS_TYPE, [Arg(2, '')]);
  BigEndian := SameText(Arg(3, ''), 'big endian');
  Figures := TextToStatFigures(Arg(4, StatFiguresToText(DEFAULT_FIGURES)));
  Report := nil;
  Calc := nil;
  Run := nil;
  try
    if SameAsShown then
      Report := ShownReport
    else
    begin
      Report := TStatReport.Create;
      Data := PByte(FHost.CurrentEditor.GetFastPointer(First, Count));
      Report.Offset := First;
      Report.ByteCount := Count;
      Report.Figures := Figures;
      // numbers with decimals: the whole range shows nothing of the data
      Report.ScaleUsed := (Kind.Kind <> nkWhole) or ((Length(Args) > 5) and (Sender.OrdinalVarValue(Args[5]) <> 0));
      Report.Values.Init(Data, Count, Kind, BigEndian);
      Calc := TStatCalc.Create;
      Run := TStatRun.Create(Calc, Report.Values, Figures, Data, Count);
      while not Run.Finished do
      begin
        Sender.ShowProgress(100, Min(Run.Percent, 99));
        Sleep(5);
      end;
      Sender.HideProgress;
      if not Run.Done then
        raise Exception.Create(Run.Error);
      Report.TakeWhole(Run);
      Report.TakeNumbers(Calc);
    end;
    Res.T_Value := Report.Text;
    if Length(Args) > 6 then
      Args[6].R_Value^.T_Value := Report.ChartSvg;
  finally
    Run.Free;
    Calc.Free;
    if Report <> ShownReport then
      Report.Free;
  end;
end;

initialization
  CmdAddMenu(CMD_STATISTICS, 'file',
    'Shows statistics of the data and exports them if a file is given.',
    'read-editor, ui, write-file?1');
  RegisterModule(TStatistics);

end.
