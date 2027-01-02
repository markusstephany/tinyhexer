(*
  Tiny Hexer - TMetaFile and TMetaFileCanvas of the vcl for the lcl
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

unit LclMetafile;

{ TMetaFile and TMetaFileCanvas of the vcl (Graphics) for the lcl on
  windows, as far as the print preview of TTHHexEditorEx needs them: record, draw and save enhanced metafiles. }

{$mode delphi}

interface

uses
  Windows, SysUtils, Classes, Graphics;

type
  TMetaFile = class(TGraphic)
  private
    FHandle: HENHMETAFILE;
    FWidth, FHeight: Integer;
    FEnhanced: Boolean;
    procedure SetHandle(Value: HENHMETAFILE);
    function GetMMWidth: Integer;
    function GetMMHeight: Integer;
  protected
    procedure Draw(ACanvas: TCanvas; const Rect: TRect); override;
    function GetEmpty: Boolean; override;
    function GetHeight: Integer; override;
    function GetWidth: Integer; override;
    procedure SetHeight(Value: Integer); override;
    procedure SetWidth(Value: Integer); override;
    function GetTransparent: Boolean; override;
    procedure SetTransparent(Value: Boolean); override;
  public
    destructor Destroy; override;
    procedure Clear; override;
    procedure LoadFromStream(Stream: TStream); override;
    procedure SaveToStream(Stream: TStream); override;
    property Enhanced: Boolean read FEnhanced write FEnhanced;
    property Handle: HENHMETAFILE read FHandle write SetHandle;
    { size in 0.01 mm, from the frame in the header }
    property MMWidth: Integer read GetMMWidth;
    property MMHeight: Integer read GetMMHeight;
  end;

  TMetaFileCanvas = class(TCanvas)
  private
    FMetafile: TMetaFile;
    FDC: HDC;
  public
    constructor Create(AMetafile: TMetaFile; ReferenceDevice: HDC);
    destructor Destroy; override;
  end;

implementation

{ TMetaFile }

destructor TMetaFile.Destroy;
begin
  Clear;
  inherited Destroy;
end;

procedure TMetaFile.Clear;
begin
  SetHandle(0);
end;

procedure TMetaFile.SetHandle(Value: HENHMETAFILE);
begin
  if FHandle = Value then
    Exit;
  if FHandle <> 0 then
    DeleteEnhMetaFile(FHandle);
  FHandle := Value;
  Changed(Self);
end;

function TMetaFile.GetMMWidth: Integer;
var
  H: TEnhMetaHeader;
begin
  Result := 0;
  if (FHandle <> 0) and (GetEnhMetaFileHeader(FHandle, SizeOf(H), @H) <> 0) then
    Result := H.rclFrame.Right - H.rclFrame.Left;
end;

function TMetaFile.GetMMHeight: Integer;
var
  H: TEnhMetaHeader;
begin
  Result := 0;
  if (FHandle <> 0) and (GetEnhMetaFileHeader(FHandle, SizeOf(H), @H) <> 0) then
    Result := H.rclFrame.Bottom - H.rclFrame.Top;
end;

procedure TMetaFile.Draw(ACanvas: TCanvas; const Rect: TRect);
begin
  if FHandle <> 0 then
    PlayEnhMetaFile(ACanvas.Handle, FHandle, Rect);
end;

function TMetaFile.GetEmpty: Boolean;
begin
  Result := FHandle = 0;
end;

function TMetaFile.GetHeight: Integer;
begin
  Result := FHeight;
end;

function TMetaFile.GetWidth: Integer;
begin
  Result := FWidth;
end;

procedure TMetaFile.SetHeight(Value: Integer);
begin
  FHeight := Value;
end;

procedure TMetaFile.SetWidth(Value: Integer);
begin
  FWidth := Value;
end;

function TMetaFile.GetTransparent: Boolean;
begin
  Result := True;
end;

procedure TMetaFile.SetTransparent(Value: Boolean);
begin
end;

procedure TMetaFile.LoadFromStream(Stream: TStream);
var
  Buf: TBytes;
begin
  SetLength(Buf, Stream.Size - Stream.Position);
  if Length(Buf) > 0 then
    Stream.ReadBuffer(Buf[0], Length(Buf));
  SetHandle(SetEnhMetaFileBits(Length(Buf), @Buf[0]));
end;

procedure TMetaFile.SaveToStream(Stream: TStream);
var
  Buf: TBytes;
  N: UINT;
begin
  if FHandle = 0 then
    Exit;
  N := GetEnhMetaFileBits(FHandle, 0, nil);
  SetLength(Buf, N);
  if N > 0 then
  begin
    GetEnhMetaFileBits(FHandle, N, @Buf[0]);
    Stream.WriteBuffer(Buf[0], N);
  end;
end;

{ TMetaFileCanvas }

constructor TMetaFileCanvas.Create(AMetafile: TMetaFile; ReferenceDevice: HDC);
var
  LDevice: HDC;
  LFrame: TRect;
  LFramePtr: PRect;
begin
  inherited Create;
  FMetafile := AMetafile;
  LDevice := ReferenceDevice;
  if LDevice = 0 then
    LDevice := GetDC(0);
  try
    LFramePtr := nil;
    if (AMetafile.Width > 0) and (AMetafile.Height > 0) then
    begin
      // pixels to 0.01 mm
      LFrame := Rect(0, 0,
        MulDiv(AMetafile.Width, GetDeviceCaps(LDevice, HORZSIZE) * 100, GetDeviceCaps(LDevice, HORZRES)),
        MulDiv(AMetafile.Height, GetDeviceCaps(LDevice, VERTSIZE) * 100, GetDeviceCaps(LDevice, VERTRES)));
      LFramePtr := @LFrame;
    end;
    FDC := CreateEnhMetaFile(LDevice, nil, LFramePtr, nil);
    if FDC = 0 then
      RaiseLastOSError;
  finally
    if ReferenceDevice = 0 then
      ReleaseDC(0, LDevice);
  end;
  Handle := FDC;
end;

destructor TMetaFileCanvas.Destroy;
var
  H: HENHMETAFILE;
begin
  Handle := 0;
  H := CloseEnhMetaFile(FDC);
  FMetafile.Handle := H;
  inherited Destroy;
end;

end.
