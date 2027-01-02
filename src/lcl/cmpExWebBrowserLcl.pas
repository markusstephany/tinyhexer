(*
  Tiny Hexer - html view of the structure viewer (TExWebBrowser)
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.

  methods (BeginDoc/Append/EndDoc, CBCopy, CanSaveToFile) and events
  (OnBeforeNavigate2, OnStatusTextChange and OnDocumentComplete) are like those
  of the internet explorer control, with utf-8 strings. it is
  based on TIpHtmlPanel (turbopower internet professional):
  - LoadFromString, OpenDocument, WriteDocument, CloseDocument. ie builds the
    document with every document.write; here a buffer collects the html and a
    timer shows the current state as soon as messages are processed again
    (the structure viewer calls ProcessMessages in its cancel check). the longer
    building takes, the less often it is rebuilt.
  - links: the ie reports targets relative to about:blank, so OnBeforeNavigate2 and
    OnStatusTextChange get 'about:blank' + href.
  - CanCopy/Copy, CanSelectAll/SelectAll, CanSave/SaveToFile (extension
    .htm/.html -> html, else document.body.innerText as utf-8 text).
    there is no printing, the saved html can be printed by a browser.
  - hints: the own hint window of TIpHtml (raw href) is off; the hint set by
    the form in OnStatusTextChange appears in a hint window of its own.
*)

unit cmpExWebBrowserLcl;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Types, Controls, Forms, ExtCtrls, IpHtml;

type
  { the events of the ie, without the parameters that are not needed }
  TExBeforeNavigate2Event = procedure(Sender: TObject; const URL: string;
    var Cancel: Boolean) of object;
  TExStatusTextChangeEvent = procedure(Sender: TObject; const Text: string) of object;

  TExWebBrowser = class(TIpHtmlPanel)
  private
    FDoc: string;
    FColorMap: TStringList;
    FHasDoc: Boolean;
    FNewDoc: Boolean;    // the page shown is still of the document before
    FDirty: Boolean;
    FTimer: TTimer;
    FRenderTime: QWord;
    FHintWin: THintWindow;
    FSilent: Boolean;
    FOnBeforeNavigate2: TExBeforeNavigate2Event;
    FOnStatusTextChange: TExStatusTextChangeEvent;
    FOnDocumentComplete: TNotifyEvent;
    procedure DoDocumentComplete;
    procedure TimerTick(Sender: TObject);
    procedure Render;
    function MapColors(const S: string): string;
    procedure ScheduleRender;
    procedure DoHotClickEvent(Sender: TObject);
    procedure DoHotChangeEvent(Sender: TObject);
    function BodyText: string;
    procedure ShowLinkHint;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    { replace the document and close it }
    procedure LoadFromString(const AHtml: string);
    { the same page anew, in changed colours }
    procedure RenderAgain;
    { an empty document. what is shown stays until the new one is built, so
      that documents in quick succession do not flicker }
    procedure OpenDocument;
    procedure WriteDocument(const AHtml: string);
    procedure CloseDocument;
    { build the output not shown yet now }
    procedure Flush;
    function CanCopy: Boolean;
    procedure CBCopy;
    function CanSelectAll: Boolean;
    function CanSaveToFile: Boolean;
    procedure SaveToFile(const FName: string);
    // for a file name that ends with .htm or .html the document itself, or this one
    procedure SaveAs(const FName, AHtml: string);
    { the document in pieces }
    procedure BeginDoc;
    procedure Append(const S: string);
    procedure EndDoc;
    property Document: string read FDoc;
    { name=#rrggbb: the colour names of font tags shown in other colours
      (the dark theme) }
    property ColorMap: TStringList read FColorMap;
    { no script errors to show here }
    property Silent: Boolean read FSilent write FSilent;
  published
    property OnBeforeNavigate2: TExBeforeNavigate2Event read FOnBeforeNavigate2
      write FOnBeforeNavigate2;
    property OnStatusTextChange: TExStatusTextChangeEvent read FOnStatusTextChange
      write FOnStatusTextChange;
    property OnDocumentComplete: TNotifyEvent read FOnDocumentComplete
      write FOnDocumentComplete;
  end;

implementation

uses
  Windows, Math, StrUtils, Graphics, LazUTF8, THHtmlText,
  THFileGate, THClipGate;

const
  MIN_RENDER_INTERVAL = 100;

{ TIpHtml takes the text in <pre> raw (no entities, empty lines get lost). so for
  display <pre> content is converted into equivalent html: line break -> <br>,
  blank -> &nbsp;, tab -> blanks up to the next column of eight, fixed font
  with <tt>. the document itself (save) stays unchanged. }
function PreToDisplayHtml(const S: string): string;
var
  I, J, Depth, Col: Integer;
  Tag, Low: string;
begin
  Result := '';
  Depth := 0;
  Col := 0;
  I := 1;
  while I <= Length(S) do
  begin
    if (S[I] = '<') and (I < Length(S)) and (S[I + 1] in ['a'..'z', 'A'..'Z', '/', '!']) then
    begin
      J := PosEx('>', S, I);
      if J = 0 then
        J := Length(S);
      Tag := Copy(S, I, J - I + 1);
      Low := LowerCase(Tag);
      if (Copy(Low, 1, 4) = '<pre') and ((Length(Low) = 5) or (Low[5] in [' ', '>', #9, #10, #13])) then
      begin
        Inc(Depth);
        Col := 0;
        if Depth = 1 then
          Result := Result + '<tt><span style="font-size:10pt">';   // like <pre> in ie
      end
      else if Copy(Low, 1, 5) = '</pre' then
      begin
        if Depth = 1 then
          Result := Result + '</span></tt><br>';
        if Depth > 0 then
          Dec(Depth);
      end
      else
        Result := Result + Tag;
      I := J + 1;
      Continue;
    end;
    if Depth = 0 then
      Result := Result + S[I]
    else
      case S[I] of
        #13: ;
        #10:
          begin
            Result := Result + '<br>';
            Col := 0;
          end;
        ' ':
          begin
            Result := Result + '&nbsp;';
            Inc(Col);
          end;
        #9:
          repeat
            Result := Result + '&nbsp;';
            Inc(Col);
          until Col mod 8 = 0;
        '&':
          begin
            { count an entity as one character }
            J := PosEx(';', S, I);
            if (J > 0) and (J - I <= 10) then
            begin
              Result := Result + Copy(S, I, J - I + 1);
              I := J;
            end
            else
              Result := Result + '&amp;';
            Inc(Col);
          end;
      else
        Result := Result + S[I];
        Inc(Col);
      end;
    Inc(I);
  end;
end;

constructor TExWebBrowser.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FTimer := TTimer.Create(Self);
  FTimer.Enabled := False;
  FTimer.Interval := MIN_RENDER_INTERVAL;
  FTimer.OnTimer := @TimerTick;
  OnHotClick := @DoHotClickEvent;
  OnHotChange := @DoHotChangeEvent;
  AllowTextSelect := True;
  ShowHints := False;
  LinksUnderlined := True;     // like ie
  VLinkColor := clPurple;
  DefaultTypeFace := 'Times New Roman';
  { the structure lines need a fixed width: the one of windows 11 (the
    terminal's), else that of vista and later }
  if Screen.Fonts.IndexOf('Cascadia Mono') >= 0 then
    FixedTypeface := 'Cascadia Mono'
  else if Screen.Fonts.IndexOf('Consolas') >= 0 then
    FixedTypeface := 'Consolas'
  else
    FixedTypeface := 'Courier New';
  MarginWidth := 8;
  MarginHeight := 8;
  FColorMap := TStringList.Create;
end;

destructor TExWebBrowser.Destroy;
begin
  FColorMap.Free;
  inherited Destroy;
end;

procedure TExWebBrowser.DoDocumentComplete;
begin
  if Assigned(FOnDocumentComplete) then
    FOnDocumentComplete(Self);
end;

procedure TExWebBrowser.BeginDoc;
begin
  OpenDocument;
end;

procedure TExWebBrowser.Append(const S: string);
begin
  { raw bytes (a struct script printing data) become U+FFFD, as with the
    wide string parameter of the ie: UnicodeString() is that conversion,
    UTF8Decode would give '?' }
  if FindInvalidUTF8Codepoint(PChar(S), Length(S)) >= 0 then
    WriteDocument(UTF8Encode(UnicodeString(S)))
  else
    WriteDocument(S);
end;

procedure TExWebBrowser.EndDoc;
begin
  CloseDocument;
end;

procedure TExWebBrowser.Render;
var
  Start: QWord;
  Pos: Integer;
  Shown: Boolean;
begin
  if Assigned(FHintWin) then
    FHintWin.Hide;
  FTimer.Enabled := False;
  FDirty := False;
  Pos := VScrollPos;
  if FNewDoc then
    Pos := 0;
  FNewDoc := False;
  Start := GetTickCount64;
  // the page is a window in this one, made anew: the old one stays on the
  // screen until the new one is painted
  Shown := HandleAllocated and IsWindowVisible(Handle);
  if Shown then
    SendMessage(Handle, WM_SETREDRAW, 0, 0);
  try
    { like about:blank: a (white) page even without content }
    if FDoc = '' then
      SetHtmlFromStr('<html><body></body></html>')
    else
      SetHtmlFromStr(MapColors(PreToDisplayHtml(FDoc)));
    if Pos > 0 then
      VScrollPos := Pos;
  finally
    if Shown then
    begin
      SendMessage(Handle, WM_SETREDRAW, 1, 0);
      // at once: scripts that follow each other closely (ai tools) leave no
      // time for it
      RedrawWindow(Handle, nil, 0, RDW_INVALIDATE or RDW_ALLCHILDREN or RDW_UPDATENOW);
    end;
  end;
  FRenderTime := GetTickCount64 - Start;
end;

function TExWebBrowser.MapColors(const S: string): string;
var
  i: Integer;
begin
  Result := S;
  for i := 0 to FColorMap.Count - 1 do
    Result := StringReplace(Result, 'color="' + FColorMap.Names[i] + '"',
      'color="' + FColorMap.ValueFromIndex[i] + '"', [rfReplaceAll, rfIgnoreCase]);
end;

procedure TExWebBrowser.ScheduleRender;
begin
  FDirty := True;
  if not FTimer.Enabled then
  begin
    FTimer.Interval := Max(MIN_RENDER_INTERVAL, Integer(Min(FRenderTime * 4, 5000)));
    FTimer.Enabled := True;
  end;
end;

procedure TExWebBrowser.TimerTick(Sender: TObject);
begin
  if FDirty then
    Render
  else
    FTimer.Enabled := False;
end;

procedure TExWebBrowser.Flush;
begin
  if FDirty then
    Render;
end;

procedure TExWebBrowser.RenderAgain;
begin
  Render;
end;

procedure TExWebBrowser.LoadFromString(const AHtml: string);
begin
  FDoc := AHtml;
  FHasDoc := True;
  FNewDoc := True;
  Render;
  DoDocumentComplete;
end;

procedure TExWebBrowser.OpenDocument;
begin
  FDoc := '';
  FHasDoc := True;
  FNewDoc := True;
  ScheduleRender;
end;

procedure TExWebBrowser.WriteDocument(const AHtml: string);
begin
  FDoc := FDoc + AHtml;
  ScheduleRender;
end;

procedure TExWebBrowser.CloseDocument;
begin
  Render;
  DoDocumentComplete;
end;

procedure TExWebBrowser.DoHotClickEvent(Sender: TObject);
var
  Cancel: Boolean;
begin
  if HotURL = '' then
    Exit;
  Cancel := False;
  if Assigned(FOnBeforeNavigate2) then
    FOnBeforeNavigate2(Self, 'about:blank' + HotURL, Cancel);
end;

procedure TExWebBrowser.DoHotChangeEvent(Sender: TObject);
begin
  if Assigned(FOnStatusTextChange) then
    if HotURL = '' then
      FOnStatusTextChange(Self, '')
    else
      FOnStatusTextChange(Self, 'about:blank' + HotURL);
  ShowLinkHint;
end;

{ show the hint of the control (set by the form) at the mouse while it is
  over a link }
procedure TExWebBrowser.ShowLinkHint;
var
  P: TPoint;
  R: TRect;
begin
  if (HotURL = '') or (Hint = '') then
  begin
    if Assigned(FHintWin) then
      FHintWin.Hide;
    Exit;
  end;
  if FHintWin = nil then
    FHintWin := THintWindow.Create(Self);
  P := Mouse.CursorPos;
  R := FHintWin.CalcHintRect(Screen.Width, Hint, nil);
  OffsetRect(R, P.X, P.Y + 20);
  FHintWin.ActivateHint(R, Hint);
end;

function TExWebBrowser.CanCopy: Boolean;
begin
  Result := Visible and HaveSelection;
end;

procedure TExWebBrowser.CBCopy;
begin
  ClipGate(cuWrite);
  CopyToClipboard;
end;

function TExWebBrowser.CanSelectAll: Boolean;
begin
  Result := FHasDoc;
end;

function TExWebBrowser.CanSaveToFile: Boolean;
begin
  Result := Visible and FHasDoc;
end;

{ text of the body like document.body.innerText: tags removed, entities resolved }
function TExWebBrowser.BodyText: string;
var
  S, Ent, Low: string;
  I, P, C: Integer;
begin
  S := FDoc;
  Low := LowerCase(S);
  P := System.Pos('<body', Low);
  if P > 0 then
  begin
    I := PosEx('>', S, P);
    if I > 0 then
      Delete(S, 1, I);
  end;
  Result := '';
  I := 1;
  while I <= Length(S) do
  begin
    if S[I] = '<' then
    begin
      P := PosEx('>', S, I);
      if P = 0 then
        Break;
      I := P + 1;
    end
    else if S[I] = '&' then
    begin
      P := PosEx(';', S, I);
      if (P = 0) or (P - I > 10) then
      begin
        Result := Result + '&';
        Inc(I);
      end
      else
      begin
        Ent := System.Copy(S, I + 1, P - I - 1);
        if (Length(Ent) > 2) and (Ent[1] = '#') and (Ent[2] in ['x', 'X']) then
          C := StrToIntDef('$' + System.Copy(Ent, 3, MaxInt), -1)
        else if (Ent <> '') and (Ent[1] = '#') then
          C := StrToIntDef(System.Copy(Ent, 2, MaxInt), -1)
        else
          C := HtmlEntityCode(Ent);
        if C < 0 then
          Result := Result + System.Copy(S, I, P - I + 1)
        else
          // also code points beyond U+FFFF (emoji, …)
          Result := Result + HtmlCodePointToUTF8(C);
        I := P + 1;
      end;
    end
    else
    begin
      Result := Result + S[I];
      Inc(I);
    end;
  end;
end;

procedure TExWebBrowser.SaveToFile(const FName: string);
begin
  SaveAs(FName, FDoc);
end;

procedure TExWebBrowser.SaveAs(const FName, AHtml: string);
var
  Ext, S: string;
  F: TGateSave;
begin
  Ext := LowerCase(ExtractFileExt(FName));
  if (Ext = '.htm') or (Ext = '.html') then
    S := AHtml
  else
  begin
    { like innerText of ie: non breaking space as blank, lines with CRLF,
      no line break at the end }
    S := StringReplace(BodyText, #$C2#$A0, ' ', [rfReplaceAll]);
    S := StringReplace(S, #13#10, #10, [rfReplaceAll]);
    S := StringReplace(S, #13, #10, [rfReplaceAll]);
    while (S <> '') and (S[Length(S)] = #10) do
      SetLength(S, Length(S) - 1);
    S := StringReplace(S, #10, #13#10, [rfReplaceAll]);
  end;
  F := TGateSave.Create(FName);
  try
    if S <> '' then
      F.Stream.WriteBuffer(S[1], Length(S));
    F.Commit('');
  finally
    F.Free;
  end;
end;

initialization
  Classes.RegisterClass(TExWebBrowser);

end.
