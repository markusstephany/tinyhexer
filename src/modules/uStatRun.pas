(*
  Tiny Hexer - the calculation of the statistics dialog in the background
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.

  the data must stay where they are until the run is freed, which waits for the
  thread. what the run works on (Calc, Bytes, Overview) is only read by others
  when Finished is set.
*)

unit uStatRun;

{$mode delphi}

interface

uses
  Classes, SysUtils, Math, uStatValues, uStatFigures;

type
  TByteCounts = array[Byte] of Int64;

  { the smallest and largest values of up to MAX_BLOCKS parts of the data: the
    graph is drawn from it, without reading all values for each new size }
  TStatOverview = record
  private
    FLo, FHi: array of Double;
  public
    Count: Int64;               // values
    procedure Init(ACount: Int64);
    procedure Add(Index: Int64; Value: Double);
    // of the values First..Last and 0, where the bars begin
    procedure GetRange(First, Last: Int64; out Lo, Hi: Double);
  end;

  TStatRun = class(TThread)
  private
    FData: TStatData;
    FBytes: PByte;
    FByteCount: Int64;
    FWanted: TStatFigures;
    FWhole, FDone: Boolean;
    FError: string;
    FPercent: Integer;
    FFirst, FLast: Integer;     // the percents of the current part
    function Progress(Percent: Byte): Boolean;
    procedure CountBytes;
    procedure MakeOverview;
  protected
    procedure Execute; override;
  public
    Calc: TStatCalc;            // not owned
    Bytes: TByteCounts;
    Overview: TStatOverview;
    // all figures of the data, the bytes and the overview
    constructor Create(ACalc: TStatCalc; const Data: TStatData; AWanted: TStatFigures;
      ABytes: PByte; AByteCount: Int64);
    // only figures Calc does not know yet
    constructor CreateMore(ACalc: TStatCalc; AWanted: TStatFigures);
    destructor Destroy; override;
    property Percent: Integer read FPercent;
    property Whole: Boolean read FWhole;
    // False: cancelled, or Error is set
    property Done: Boolean read FDone;
    property Error: string read FError;
  end;

const
  MAX_BLOCKS = 65536;

implementation

{ TStatOverview }

procedure TStatOverview.Init(ACount: Int64);
begin
  Count := ACount;
  FLo := nil;
  FHi := nil;
  SetLength(FLo, Min(Count, MAX_BLOCKS));
  SetLength(FHi, Length(FLo));
end;

procedure TStatOverview.Add(Index: Int64; Value: Double);
var
  B: Integer;
begin
  if IsNan(Value) then
    Exit;
  B := Index;
  if Count > MAX_BLOCKS then
    B := Trunc(Index / Count * MAX_BLOCKS);
  B := Min(B, High(FLo));
  if Value < FLo[B] then
    FLo[B] := Value;
  if Value > FHi[B] then
    FHi[B] := Value;
end;

procedure TStatOverview.GetRange(First, Last: Int64; out Lo, Hi: Double);
var
  B, B1, B2: Integer;
begin
  Lo := 0;
  Hi := 0;
  if (First >= Count) or (Last < First) then
    Exit;
  Last := Min(Last, Count - 1);
  if Count <= MAX_BLOCKS then
  begin
    B1 := First;
    B2 := Last;
  end
  else
  begin
    B1 := Min(Trunc(First / Count * MAX_BLOCKS), High(FLo));
    B2 := Min(Trunc(Last / Count * MAX_BLOCKS), High(FLo));
  end;
  for B := B1 to B2 do
  begin
    Lo := Min(Lo, FLo[B]);
    Hi := Max(Hi, FHi[B]);
  end;
end;

{ TStatRun }

constructor TStatRun.Create(ACalc: TStatCalc; const Data: TStatData; AWanted: TStatFigures;
  ABytes: PByte; AByteCount: Int64);
begin
  Calc := ACalc;
  FData := Data;
  FWanted := AWanted;
  FBytes := ABytes;
  FByteCount := AByteCount;
  FWhole := True;
  inherited Create(False);
end;

constructor TStatRun.CreateMore(ACalc: TStatCalc; AWanted: TStatFigures);
begin
  Calc := ACalc;
  FWanted := AWanted;
  inherited Create(False);
end;

destructor TStatRun.Destroy;
begin
  Terminate;
  WaitFor;
  inherited Destroy;
end;

function TStatRun.Progress(Percent: Byte): Boolean;
begin
  FPercent := FFirst + Percent * (FLast - FFirst) div 100;
  Result := not Terminated;
end;

procedure TStatRun.CountBytes;
var
  i, Stop: Int64;
begin
  FillChar(Bytes, SizeOf(Bytes), 0);
  i := 0;
  while i < FByteCount do
  begin
    if not Progress(i * 100 div FByteCount) then
      Abort;
    Stop := Min(i + $100000, FByteCount);
    while i < Stop do
    begin
      Inc(Bytes[FBytes[i]]);
      Inc(i);
    end;
  end;
end;

procedure TStatRun.MakeOverview;
var
  OldMask: TFPUExceptionMask;
  i: Int64;
begin
  Overview.Init(FData.Count);
  OldMask := BeginQuietFpu;
  try
    i := 0;
    while i < FData.Count do
    begin
      if (i and $FFF = 0) and not Progress(i * 100 div FData.Count) then
        Abort;
      Overview.Add(i, FData.Number(i));
      Inc(i);
    end;
  finally
    EndQuietFpu(OldMask);
  end;
end;

procedure TStatRun.Execute;
begin
  try
    if FWhole then
    begin
      FLast := 5;
      CountBytes;
      FFirst := 5;
      FLast := 25;
      MakeOverview;
      FFirst := 25;
      FLast := 100;
      Calc.Calculate(FData, FWanted, Progress);
    end
    else
    begin
      FLast := 100;
      Calc.Complete(FWanted, Progress);
    end;
    FDone := not Terminated;
  except
    on EAbort do
      ;
    on E: Exception do
      FError := E.Message;
  end;
end;

end.
