(*
  Tiny Hexer - the statistics as they are shown and exported
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.

  the results and the chart: for the dialog (fdlgStats) and for the script
  function STATISTICS, which writes the report (export\ex-statistics.ths)
*)
unit uStatReport;

{$mode delphi}

interface

uses
  Graphics, uStatChart, uStatValues, uStatFigures, uStatRun, THDataTypes;

const
  // which colour of the design, -1: no line
  LINE_COLOR: array[TStatFigure] of Integer = (0, -1, 5, -1, 3, 4, 1, 2, -1, -1, -1, 6, 6, -1, -1);
  // some lines are dashed
  LINE_DASH: array[TStatFigure] of Integer = (0, 0, 10, 0, 0, 6, 0, 0, 0, 0, 0, 3, 3, 0, 0);

type
  TStatColor = (scBack, scText, scBars);

  TStatReport = class
  private
    // the range of the graph
    procedure GetScale(out Lo, Hi: Double);
  public
    Values: TStatData;        // of the chosen type
    Offset, ByteCount: Int64; // the part of the file
    Figures: TStatFigures;    // the chosen ones
    ScaleUsed: Boolean;       // the graph from the smallest to the largest value
    Valid: Boolean;           // the results belong to Values
    Results: array[TStatFigure] of TStatResult;
    Totals: TStatNumbers;
    Overview: TStatOverview;
    Bytes: TByteCounts;
    procedure TakeWhole(Run: TStatRun);
    procedure TakeNumbers(Calc: TStatCalc);
    // how exact the figures are
    function Note: string;
    // Light: for a page, else in the colours of the design
    procedure Draw(Chart: TStatChart; Light: Boolean = False);
    function ChartSvg: string;
    { for STATISTICS, one thing in each line, its parts with tabs between:
      type, name / note, text / figure, name, value (or why there is none), 1 with a value,
      number of the colour ('': no line), length of a dash / byte, name, count, percent }
    function Text: string;
  end;

function StatColor(C: TStatColor; Light: Boolean = False): TColor;
function LineColor(F: TStatFigure; Light: Boolean): TColor;
function BytePercent(Count, Total: Int64): string;
function ByteName(B: Byte): string;

var
  // the one an open window shows, so that nothing is calculated twice for its export
  ShownReport: TStatReport = nil;

implementation

uses
  SysUtils, Math, Forms, THThemeCore;

const
  // of the picture in a report
  SVG_WIDTH = 960;
  SVG_HEIGHT = 300;

resourcestring
  STR_STAT_POS = 'Pos';
  STR_STAT_VAL = 'Val';
  STR_STAT_NOTE_INT = 'Sum, minimum and maximum are exact; the figures ' +
    'are rounded to double precision.';
  STR_STAT_NOTE_INT_INVALID = 'Minimum and maximum are exact; with values that are ' +
    'no number there is no sum and no mean.';
  STR_STAT_NOTE_FLOAT = 'Minimum and maximum are exact; the sum is rounded to ' +
    '80 bit floats, the figures to double precision.';
  STR_STAT_NOTE_FLOAT_NAN = 'Minimum and maximum are exact; with NaN or infinite ' +
    'values there is no sum and no mean.';
  STR_STAT_NOTE_ROUND = 'Sum, minimum and maximum are rounded to 80 bit floats, ' +
    'the figures to double precision.';
  STR_STAT_NOTE_ROUND_NAN = 'Minimum and maximum are rounded to 80 bit floats; with ' +
    'NaN or infinite values there is no sum and no mean.';

{ the colours of the chart and of the labels that name its lines: those of
  the shown design, or of the light one for a page }
function StatColor(C: TStatColor; Light: Boolean): TColor;
var
  T: TTHTheme;
begin
  if Light then
    T := ThemeColorsOf(False)
  else
    T := THTheme;
  case C of
    scBack: Result := T.ChartBack;
    scText: Result := T.ChartText;
  else
    Result := T.ChartBars;
  end;
end;

function LineColor(F: TStatFigure; Light: Boolean): TColor;
begin
  if Light then
    Result := ThemeColorsOf(False).ChartLines[LINE_COLOR[F]]
  else
    Result := THTheme.ChartLines[LINE_COLOR[F]];
end;

function BytePercent(Count, Total: Int64): string;
var
  Dot: TFormatSettings;
begin
  Dot := DefaultFormatSettings;
  Dot.DecimalSeparator := '.';
  Result := Format('%.3f%%', [Count / Total * 100], Dot);
end;

function ByteName(B: Byte): string;
begin
  Result := '0x' + IntToHex(B, 2) + ' (' + IntToStr(B) + ')';
end;

{ TStatReport }

procedure TStatReport.TakeWhole(Run: TStatRun);
begin
  Overview := Run.Overview;
  Bytes := Run.Bytes;
end;

procedure TStatReport.TakeNumbers(Calc: TStatCalc);
var
  F: TStatFigure;
begin
  for F := Low(F) to High(F) do
    Results[F] := Calc[F];
  Totals := Calc.Numbers;
  Valid := True;
end;

function TStatReport.Note: string;
var
  Rounded, HasSum: Boolean;
begin
  // the other types with decimals have more than the 80 bits
  Rounded := not Totals.IsWhole and not (Values.DataType is TFloatType);
  HasSum := Results[sfSum].Valid;
  if Totals.Count = 0 then
    Result := ''
  else if Totals.IsWhole and HasSum then
    Result := STR_STAT_NOTE_INT
  else if Totals.IsWhole then
    Result := STR_STAT_NOTE_INT_INVALID
  else if Rounded and not HasSum then
    Result := STR_STAT_NOTE_ROUND_NAN
  else if Rounded then
    Result := STR_STAT_NOTE_ROUND
  else if not HasSum then
    Result := STR_STAT_NOTE_FLOAT_NAN
  else
    Result := STR_STAT_NOTE_FLOAT;
end;

// without values the whole range of the type
procedure TStatReport.GetScale(out Lo, Hi: Double);
begin
  if not (ScaleUsed and Totals.HasMinMax) then
    Values.DataType.GetRange(Lo, Hi)
  else if Totals.IsWhole then
  begin
    Lo := WholeToDouble(Totals.WholeMin);
    Hi := WholeToDouble(Totals.WholeMax);
  end
  else
  begin
    Lo := EnsureRange(StatF80ToDouble(Totals.FltMin), -MaxDouble, MaxDouble);
    Hi := EnsureRange(StatF80ToDouble(Totals.FltMax), -MaxDouble, MaxDouble);
  end;
end;

procedure TStatReport.Draw(Chart: TStatChart; Light: Boolean);
var
  OldMask: TFPUExceptionMask;
  i, w, es: Integer;
  n, i1, i2: Int64;
  mi, ma: Double;
  cur: Extended;
  vmin, vmax: Double;
  F: TStatFigure;
  Level: Double;
begin
  OldMask := BeginQuietFpu;
  try
  with Chart do
  begin
    Pen.Color := StatColor(scBars, Light);
    Brush.Color := StatColor(scBack, Light);
    Clear;
    if (Values.Count = 0) or not Valid then
      Exit;
    GetScale(mi, ma);
    if mi = ma then
    begin
      mi := mi - 1;
      ma := ma + 1;
    end;
    // the x axis shows byte positions; each pixel column shows the smallest
    // and largest value of its elements, so no peak between the columns is lost
    n := Values.Count;
    es := Values.DataType.Size;
    SetWorld(Offset, mi, Offset + Int64(n) * es, ma);
    Font.Color := StatColor(scText, Light);
    DrawAxes(STR_STAT_POS, STR_STAT_VAL); // axes with arrows, no zero lines
    w := Max(1, Width);
    for i := 0 to Pred(w) do
    begin
      i1 := Int64(i) * n div w;
      i2 := Int64(i + 1) * n div w - 1;
      if i2 < i1 then
        i2 := i1;
      if i1 >= n then
        Break;
      Overview.GetRange(i1, i2, vmin, vmax);
      cur := Offset + i1 * es;
      DrawLine(cur, vmin, cur, vmax);
    end;
    for F in Figures do
      if LINE_COLOR[F] >= 0 then
        for Level in Results[F].Levels do
          DrawLevel(Level, LineColor(F, Light), LINE_DASH[F], 'line' + IntToStr(LINE_COLOR[F]));
    Repaint;
  end;
  finally
    EndQuietFpu(OldMask);
  end;
end;

function TStatReport.ChartSvg: string;
var
  Chart: TStatChart;
begin
  Chart := TStatChart.Create(nil);
  try
    Chart.Font.Name := 'Segoe UI';
    Chart.Font.Height := -12;
    Chart.SetBounds(0, 0, SVG_WIDTH, SVG_HEIGHT);
    Chart.BeginSvg;
    Draw(Chart, True);
    Result := Chart.EndSvg;
  finally
    Chart.Free;
  end;
end;

function TStatReport.Text: string;

  procedure Line(const Parts: array of string);
  var
    i: Integer;
  begin
    for i := 0 to High(Parts) do
    begin
      if i > 0 then
        Result := Result + #9;
      Result := Result + Parts[i];
    end;
    Result := Result + #13#10;
  end;

var
  F: TStatFigure;
  i: Integer;
  Color: string;
begin
  Result := '';
  Line(['type', Values.DataType.Name + BoolToStr(Values.BigEndian, ', Big Endian', '')]);
  Line(['note', Note]);
  for F in Figures do
  begin
    Color := '';
    if Length(Results[F].Levels) > 0 then
      Color := IntToStr(LINE_COLOR[F]);
    Line(['figure', StatFigureName(F, Values.DataType), Results[F].Text,
      IntToStr(Ord(Results[F].Valid)), Color, IntToStr(LINE_DASH[F])]);
  end;
  if ByteCount > 0 then
    for i := 0 to 255 do
      Line(['byte', ByteName(i), IntToStr(Bytes[i]), BytePercent(Bytes[i], ByteCount)]);
end;

end.
