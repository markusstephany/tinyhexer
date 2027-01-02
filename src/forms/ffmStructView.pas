(*
  Tiny Hexer - tool window: structure viewer
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

unit ffmStructView;

{$MODE DELPHI}

interface

uses
  THFields, THThemeCore, uMTHForm, Windows, Messages, SysUtils, Classes, Graphics, Controls,
  Forms, uExpression,
  Dialogs, StdCtrls, ExtCtrls, ComCtrls, Menus, uPlugins, uScript, uDetect,
  uPermit, cmpExWebBrowserLcl, { html view without the ie } clipbrd, uUtils, ActnList, uMacro, THScriptFiles;

type
  TUpdateCancelEvent = procedure(Sender: TScript; var Cancel: boolean)
    of object;

  TUrlNameVal = record
    Name,
      Val: string;
  end;

  TURLParams = record
    TLabel,
      Description: string;
    Args: array of TURLNameVal;
  end;

  TStructScript = class(TScript)
  private
    FUCEvent: TUpdateCancelEvent;
    procedure HyperLinkStart(Params: TURLParams);
  protected
    procedure DoOnCommand; override;
  end;

  // a script in the list
  TStructType = record
    FileName, Title, Group: string;
    Detect: TDetectType;
  end;

  TfmStructView = class(TMTHForm)
    ToolBar1: TToolBar;
    ToolButton1: TToolButton;
    ToolButton2: TToolButton;
    PopupMenu1: TPopupMenu;
    Copy1: TMenuItem;
    SelectAll1: TMenuItem;
    ToolButton3: TToolButton;
    ToolButton4: TToolButton;
    Viewer: TExWebBrowser;
    ToolButton5: TToolButton;
    ToolButton6: TToolButton;
    ToolButton7: TToolButton;
    ToolButton8: TToolButton;
    ToolButton9: TToolButton;
    ActionList1: TActionList;
    acStructLoadScript: TAction;
    acStructUpdate: TAction;
    acStructCopy: TAction;
    acStructSelectAll: TAction;
    acStructSaveOutput: TAction;
    acStructNew: TAction;
    acStructCancelUpdate: TAction;
    acStructHelp: TAction;
    ToolButton11: TToolButton;
    cbScripts: TTHGroupComboBox;
    acStructStartAtZero: TAction;
    ToolButton12: TToolButton;
    ToolButton13: TToolButton;
    acStructMatchingTypes: TAction;
    ToolButton14: TToolButton;
    procedure FormHide(Sender: TObject);
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure ViewerBeforeNavigate2(Sender: TObject; const URL: string;
      var Cancel: Boolean);
    procedure ViewerStatusTextChange(Sender: TObject; const Text: string);
    procedure FormCloseQuery(Sender: TObject; var CanClose: Boolean);
    procedure FormActivate(Sender: TObject);
    procedure ViewerDocumentComplete(Sender: TObject);
    procedure acStructLoadScriptUpdate(Sender: TObject);
    procedure acStructUpdateUpdate(Sender: TObject);
    procedure acStructCopyUpdate(Sender: TObject);
    procedure acStructSelectAllUpdate(Sender: TObject);
    procedure acStructSaveOutputUpdate(Sender: TObject);
    procedure acStructNewUpdate(Sender: TObject);
    procedure acStructCancelUpdateUpdate(Sender: TObject);
    procedure acStructLoadScriptExecute(Sender: TObject);
    procedure acStructUpdateExecute(Sender: TObject);
    procedure acStructCopyExecute(Sender: TObject);
    procedure acStructSelectAllExecute(Sender: TObject);
    procedure acStructSaveOutputExecute(Sender: TObject);
    procedure acStructNewExecute(Sender: TObject);
    procedure acStructCancelUpdateExecute(Sender: TObject);
    procedure acStructHelpExecute(Sender: TObject);
    procedure FormShow(Sender: TObject);
    procedure cbScriptsClick(Sender: TObject);
    procedure acStructStartAtZeroExecute(Sender: TObject);
    procedure acStructMatchingTypesExecute(Sender: TObject);
    procedure cbScriptsDropDown(Sender: TObject);
  protected
    procedure LoadState; override;
    procedure SaveState; override;
    procedure DoShow; override;
    procedure ThemeViewer;
    procedure ThemeChanged; override;
  private
    FOldCaption: string;
    FScript: TStructScript;
    FInQuote: boolean;
    FInitialized: boolean;
    FDone: boolean;
    FLinePos: integer;
    FCancel: Boolean;
    FRunning: Boolean;
    FDelayRun, FScriptFileName: string;
    FParams, FDelayParams: string; // for the next run, '': as the button says
    FCursorRun: Int64;             // where the run began to read, if at the cursor
    // who loaded the script; also later runs (update, links) are theirs
    FActors: TActors;
    // where the data began when the script ran (a drive shows only some sectors,
    // the links count from there)
    FDataStart: Int64;
    FDelayActors: TActors;     // the same for FDelayRun
    // the scripts that started each other, up to the one that runs
    FChain: TStringList;
    FAcceptTags: Boolean;
    FRawMode: boolean;
    FTypes: array of TStructType;
    FComboScripts: array of string;   // those in the list, '' for a heading
    FTimer: TTimer;
    FByAi: Boolean;
    FCursorOnly: TObject;             // the editor for which "Start at offset 0" was switched off
    FShownOf: TObject;                // the editor of the output, only to compare
    // a script of an ai tool runs only while that tool acts, never later
    function MayRun: Boolean;
    procedure LoadOwnScript(const fn: string);
    procedure SetScriptFile(const FName: string);
    procedure ErrorOut;
    procedure Script_OnCommand(Sender: TScript; var Cancel: boolean);
    function CrackURL(Url, PostData: string; var I1, I2: int64; var Params: TURLParams): boolean;
    function CrackCallURL(Url, PostData: string; var Params: TURLParams): boolean;
    procedure UMReRun(var Msg: TMessage); message UM_RERUN;
    procedure SetCaption(s: string);
    procedure PrintText(const s: string);
    procedure CheckSelectedComboScript;
    procedure ClearOld(NoType: Boolean);
    function ReadData(APos: Int64; var Buffer; Count: Integer): Boolean;
    function ListTypes(out OnlyOne: string): Boolean; overload;
    procedure ListTypes; overload;
    procedure TimerTick(Sender: TObject);
  public
    procedure LoadValues; override;
    procedure SaveValues; override;
    procedure DataChanged;
    // the output is of other data now, or of a closed window
    procedure ForgetShown(Editor: TObject = nil);
    procedure UpdateStructure;
    procedure UpdateScriptsCombo;
    // Params: of this run only (run_script, CMD.ScriptExecute), '': "Start at offset 0" decides
    procedure LoadScript(fn: string; const Params: string = '');
    // '': none
    property ScriptFileName: string read FScriptFileName;
    function CanCopy: Boolean;
    procedure CBCopy;
    function CanSelectAll: boolean;
    procedure SelectAll;
    function CanSaveToFile: boolean;
    procedure SaveToFile(const FName: string);
    function HasText: boolean;
    // the output as plain text (for the mcp tools)
    function OutputText: string;
    procedure ClearScript;
    function IsScriptRunning: Boolean;
    procedure Cancel;
    procedure WriteVarToBrowser(const FVar: TPluginVar);
    procedure WriteBufferToBrowser(const Buffer; const iSize: integer);
    procedure OpenBrowser;
    procedure CloseBrowser;
    procedure Loaded; override;
    // of the one tool window of its kind
    class function IsMade: Boolean;
    class procedure GetWindow(var F: TForm);
    property AcceptTags: boolean read FAcceptTags write FAcceptTags;
    property RawMode: boolean read FRawMode write FRawMode;
  end;

function fmStructView: TfmStructView;

var
  SCRIPT_TYPE_STRUCTVIEW: integer = -1;

implementation

uses uStrings, StrUtils, LazUTF8, THAnsiText, uHelpIndices, THHtml, THHexEditor, THGdiColors,
  ffmChild, uDataConv, uPersistence, uMcpText, uRun, uCmdEffect, uCmdSpec, uCmdActions, uModules, uReportPage;

{$R *.lfm}

var
  Host: IModuleHost = nil;

{ the html view paints its page itself, white unless told otherwise }
procedure TfmStructView.ThemeViewer;
begin
  // the colour names of the scripts, in both designs (light: the same colours)
  Viewer.ColorMap.Clear;
  Viewer.ColorMap.Values['blue'] := ColorToHtml(THTheme.HtmlBlue);
  Viewer.ColorMap.Values['navy'] := ColorToHtml(THTheme.HtmlNavy);
  Viewer.ColorMap.Values['teal'] := ColorToHtml(THTheme.HtmlTeal);
  Viewer.ColorMap.Values['red'] := ColorToHtml(THTheme.HtmlRed);
  Viewer.BgColor := THTheme.Window;
  Viewer.TextColor := THTheme.Text;
  Viewer.LinkColor := THTheme.AccFill;
  Viewer.Color := THTheme.Window;
  // also the empty page: its ground is painted from the colours above
  Viewer.RenderAgain;
  Viewer.Invalidate;
end;

procedure TfmStructView.DoShow;
begin
  ThemeViewer;
  inherited DoShow;
end;

procedure TfmStructView.ThemeChanged;
begin
  ThemeViewer;
end;

const
  STR_STRUCT_PAGE = 'Tiny Hexer Structure';
  NR_HEADER = '<!doctype html PUBLIC "-//IETF//DTD HTML 2.0//EN"><html><head><title>' + STR_STRUCT_PAGE + '</title></head><body><pre>';
  NR_FOOTER = '</pre></body></html>';

var
  _fm: TfmStructView = nil;

function fmStructView: TfmStructView;
begin
  if not Assigned(_fm) then
  try
    _fm := TfmStructView.Create(Application);
  except
    _fm := nil;
  end;
  Result := _fm;
end;

class function TfmStructView.IsMade: Boolean;
begin
  Result := Assigned(_fm);
end;

class procedure TfmStructView.GetWindow(var F: TForm);
begin
  f := fmStructView;
end;


{ TMTHForm.DoHide saves the state and reports the hiding }
procedure TfmStructView.FormHide(Sender: TObject);
begin
  if IsScriptRunning then
    Cancel;
end;

procedure TfmStructView.FormCreate(Sender: TObject);
begin
  CmdMissingActions(ActionList1, 'StructView');
  FInitialized := False;
  FComboScripts := nil;
  FTimer := TTimer.Create(Self);
  FTimer.Enabled := False;
  FTimer.Interval := 150;
  FTimer.OnTimer := TimerTick;
  FDone := False;
  PopupMenu1.Images := _MainImageList;
  ToolBar1.Images := _MainImageList;
  ToolBar1.DisabledImages := _MainDisabledImageList;
  Viewer.Silent := True;


  FRunning := False;
  FDelayRun := '';
  FChain := TStringList.Create;
  FScript := TStructScript.Create;
  SetScriptEvents(FScript);
  FRawMode := False;
  FAcceptTags := False;
end;

function TfmStructView.MayRun: Boolean;
begin
  Result := AiActive or not HasActor(FActors, akAi);
end;

// chosen in this window
procedure TfmStructView.LoadOwnScript(const fn: string);
var
  Depth: Integer;
begin
  Depth := RunBegin(akOwnScript, ExtractFileName(fn));
  try
    LoadScript(fn);
  finally
    RunEnd(Depth);
  end;
end;

procedure TfmStructView.LoadScript(fn: string; const Params: string);
var
  sErr: string;
begin
  if FRunning then
  begin
    // a later run would miss the guard of the ai tool
    if AiActive then
      raise Exception.Create('A structure viewer script is running; try again when it has ended.');
    // it would go on for ever
    if FChain.IndexOf(ExpandFileName(fn)) >= 0 then
      raise Exception.CreateFmt(STR_SV_CHAIN, [fn]);
    FDelayRun := fn;
    FDelayParams := Params;
    FDelayActors := CurrentActors;
    Cancel;
  end
  else
  begin
    FDelayRun := '';
    if ScriptGetOptions(fn, sErr).Target <> SCRIPT_TYPE_STRUCTVIEW then
    begin
      if sErr <> '' then
        raise Exception.CreateFmtHelp(STR_SV_NOSVSCRIPT_MSG, [fn, sErr], IDH_2100)
      else
        raise Exception.CreateFmtHelp(STR_SV_NOSVSCRIPT, [fn], IDH_2100);
    end;
    FParams := Params;
    try
      SetScriptFile(fn);
    finally
      FParams := '';
    end;
  end;
end;

procedure TfmStructView.UpdateStructure;
var
  b: Boolean;
  Depth: Integer;
  P: string;
begin
  if FRunning then
    Exit;
  if not MayRun then
    Exit;
  FDone := False;
  Finitialized := False;
  Viewer.OpenDocument;
  SetScriptEvents(FScript);
  FScript.FUCEvent := Script_OnCommand;
  FLinePos := 1;
  FInQuote := False;
  FAcceptTags := False;
  FRawMode := False;
  FRunning := True;
  FCancel := False;
  P := FParams;
  if P = '' then
    P := IntToStr(Ord(acStructStartAtZero.Checked));
  FCursorRun := 0;
  if HasCurrentHChild and (P = '0') then
    FCursorRun := CurrentHEditor.SelStart;
  FDataStart := 0;
  if HasCurrentHChild then
    FDataStart := CurrentHChild.AbsoluteOffset;
  FShownOf := nil;
  if HasCurrentHChild then
    FShownOf := CurrentHEditor;
  NotifyLink(lnUpdateCat, PChar(STR_CAT_STRUCT)^);
  Viewer.Cursor := crAppStart;
  FChain.Add(ExpandFileName(FScriptFileName));
  Depth := RunAgainBegin(FActors);
  try
    try
      b := True;
      FScript.Run(P);
    except
      b := False;
    end;
  finally
    RunEnd(Depth);
    // also a script without any output takes the old one away
    Viewer.Flush;
    FRunning := False;
    FCancel := False;
    if FDelayRun <> '' then
      PostMessage(Handle, UM_RERUN, 0, 0)
    else
      FChain.Clear;
  end;
  if not b then
    ErrorOut
end;

procedure TfmStructView.UpdateScriptsCombo;

  // by the group, those without one at the end, then by the title
  function Before(const A, B: TStructType): Boolean;
  begin
    if not AnsiSameText(A.Group, B.Group) then
      Result := (B.Group = '') or ((A.Group <> '') and (AnsiCompareText(A.Group, B.Group) < 0))
    else
      Result := AnsiCompareText(A.Title, B.Title) < 0;
  end;

var
  i: Integer;
  Folder, Err: string;
  sr: TSearchRec;
  T: TStructType;
  O: TScriptOptions;
begin
  FTypes := nil;
  Folder := ScriptsSubFolder(SCRIPTS_STRUCTVIEW);
  // no directories
  if FindFirst(Folder + '*', faAnyFile - faDirectory, sr) = 0 then
  try
    repeat
      // a pattern '*.ths' would also match '.thsx' by its short name
      if not IsScriptFileName(sr.Name) then
        Continue;
      T := Default(TStructType);
      T.FileName := Folder + sr.Name;
      try
        O := ScriptGetOptions(T.FileName, Err);
        T.Title := O.Title;
        T.Group := O.Group;
        T.Detect.Rules := O.Detect;
      except
        T.Title := ChangeFileExt(sr.Name, '');
      end;
      i := Length(FTypes);
      while (i > 0) and Before(T, FTypes[i - 1]) do
        Dec(i);
      Insert(T, FTypes, i);
    until FindNext(sr) <> 0;
  finally
    SysUtils.FindClose(sr);
  end;
  ListTypes;
end;

function TfmStructView.ReadData(APos: Int64; var Buffer; Count: Integer): Boolean;
begin
  Result := APos <= CurrentHEditor.DataSize - Count;
  if Result then
    CurrentHEditor.ReadBuffer(Buffer, APos, Count);
end;

{ all types by their groups, or only those that fit the data, the most precise
  first: at the
  cursor, without one there at offset 0, which switches "Start at offset 0" on
  (the display for a file type may have moved the cursor). True if
  it is only one: OnlyOne is its script }
function TfmStructView.ListTypes(out OnlyOne: string): Boolean;
var
  Order: array of Integer;

  procedure Collect(AStart: Int64);
  var
    Types: array of TDetectType;
    M: TDetectMatch;
    i: Integer;
  begin
    if not acStructMatchingTypes.Checked then
      for i := 0 to High(FTypes) do
        Insert(i, Order, i)
    else if HasCurrentHChild then
    begin
      Types := nil;
      SetLength(Types, Length(FTypes));
      for i := 0 to High(FTypes) do
        Types[i] := FTypes[i].Detect;
      for M in DetectMatches(Types,
        DetectData(ReadData, KindToSource(CurrentHChild.SourceKind), AStart)) do
        Insert(M.Index, Order, MaxInt);
    end;
  end;

var
  i, j: Integer;
  Cursor: Int64;
begin
  OnlyOne := '';
  Order := nil;
  Cursor := 0;
  if HasCurrentHChild and not acStructStartAtZero.Checked then
    Cursor := CurrentHEditor.SelStart;
  Collect(Cursor);
  if (Order = nil) and (Cursor > 0) and (FCursorOnly <> CurrentHEditor) then
  begin
    Collect(0);
    if Order <> nil then
      acStructStartAtZero.Checked := True;
  end;
  FComboScripts := nil;
  cbScripts.Items.BeginUpdate;
  try
    cbScripts.Items.Clear;
    for j := 0 to High(Order) do
    begin
      i := Order[j];
      if not acStructMatchingTypes.Checked and
        ((j = 0) or not AnsiSameText(FTypes[i].Group, FTypes[i - 1].Group)) then
      begin
        if FTypes[i].Group = '' then
          cbScripts.AddHeading(STR_SV_OTHER)
        else
          cbScripts.AddHeading(FTypes[i].Group);
        Insert('', FComboScripts, MaxInt);
      end;
      cbScripts.Items.Add(FTypes[i].Title);
      Insert(FTypes[i].FileName, FComboScripts, MaxInt);
    end;
    if acStructMatchingTypes.Checked and (Order = nil) then
      cbScripts.Items.Add(STR_SV_NO_TYPE);
  finally
    cbScripts.Items.EndUpdate;
  end;
  CheckSelectedComboScript;
  Result := acStructMatchingTypes.Checked and (Length(Order) = 1);
  if Result then
    OnlyOne := FComboScripts[0];
end;

procedure TfmStructView.ListTypes;
var
  S: string;
begin
  ListTypes(S);
end;

// the data are others, or begin at another place
procedure TfmStructView.DataChanged;
begin
  if not acStructMatchingTypes.Checked or not Visible or RunNoUser then
    Exit;
  // a script of an ai tool does not start others later
  FByAi := FByAi or AiActive;
  FTimer.Enabled := False;
  FTimer.Enabled := True;
end;

procedure TfmStructView.ForgetShown(Editor: TObject);
begin
  if (Editor = nil) or (Editor = FShownOf) then
    FShownOf := nil;
  if (Editor <> nil) and (Editor = FCursorOnly) then
    FCursorOnly := nil;
end;

// takes the output of other data away
procedure TfmStructView.ClearOld(NoType: Boolean);
begin
  if HasCurrentHChild and (FShownOf = CurrentHEditor) then
    Exit;
  ClearScript;
  if NoType then
  begin
    OpenBrowser;
    PrintText(STR_SV_NO_TYPE);
    CloseBrowser;
  end;
end;

procedure TfmStructView.TimerTick(Sender: TObject);
var
  S: string;
  ByAi: Boolean;
begin
  if ProgramBusy or FRunning then
    Exit;
  FTimer.Enabled := False;
  ByAi := FByAi;
  FByAi := False;
  if not Visible or not acStructMatchingTypes.Checked then
    Exit;
  if not ListTypes(S) then
    ClearOld(FComboScripts = nil)
  else if not ByAi then
    LoadOwnScript(S);
end;

procedure TfmStructView.cbScriptsDropDown(Sender: TObject);
begin
  // the cursor may be at another place
  if acStructMatchingTypes.Checked then
    ListTypes;
end;

procedure TfmStructView.acStructMatchingTypesExecute(Sender: TObject);
begin
  FCursorOnly := nil;
  ListTypes;
  ForgetShown;
  DataChanged;
end;


function TfmStructView.CanCopy: Boolean;
begin
  Result := (not FRunning) and Visible and (Viewer.CanCopy);
end;

procedure TfmStructView.CBCopy;
begin
  Viewer.CBCopy;
end;

procedure TfmStructView.SelectAll;
begin
  Viewer.SelectAll;
end;

procedure TfmStructView.SaveToFile(const FName: string);
var
  Doc: string;
begin
  Doc := Viewer.Document;
  // in the look of the reports; a script that writes its own page keeps it
  if StartsStr(NR_HEADER, Doc) then
  begin
    Delete(Doc, 1, Length(NR_HEADER));
    if EndsStr(NR_FOOTER, Doc) then
      SetLength(Doc, Length(Doc) - Length(NR_FOOTER));
    Doc := ReportPage(STR_STRUCT_PAGE, '<pre>' + Doc + '</pre>');
  end;
  Viewer.SaveAs(FName, Doc);
end;

procedure TfmStructView.FormDestroy(Sender: TObject);
begin
  if _fm = Self then
    _fm := nil;
  FScript.Free;
  FChain.Free;
  FComboScripts := nil;
end;

procedure TfmStructView.SetScriptFile(const FName: string);
begin
  cbScripts.ItemIndex := -1;
  FAcceptTags := False;
  FRawMode := False;
  SetScriptEvents(FScript);
  FScriptFileName := FName;
  FCursorRun := 0;
  FActors := CurrentActors;
  try
    if FName = '' then
      FScript.LoadFromString('','')
    else
    begin
      FScript.LoadFromFile(FName);
      CheckSelectedComboScript;
    end;
  except
    // what is there is of another script
    OpenBrowser;
    ErrorOut;
  end;
  SetCaption(FScript.Title);
  if Visible then
    UpdateStructure;
end;

procedure TfmStructView.CheckSelectedComboScript;
var
  j: integer;
begin
  if FScriptFileName <> '' then
    for j := 0 to Pred(Length(FComboScripts)) do
      if AnsiCompareFileName(FScriptFileName, FComboScripts[j]) = 0 then
      begin
        cbScripts.ItemIndex := j;
        Break;
      end;
end;

function TfmStructView.OutputText: string;
begin
  Result := McpHtmlToText(Viewer.Document);
end;

function TfmStructView.HasText: boolean;
begin
  Result := (not FRunning) and (FDone);
end;

procedure TfmStructView.ErrorOut;

  // the output so far stays: the browser is closed already, with its footer
  procedure Reopen;
  var
    Doc: string;
    i: Integer;
  begin
    Doc := Viewer.Document;
    i := RPos('</body>', LowerCase(Doc));
    if i > 0 then
      SetLength(Doc, i - 1);
    if not FRawMode and EndsStr('</pre>', Doc) then
      SetLength(Doc, Length(Doc) - Length('</pre>'));
    Viewer.BeginDoc;
    Viewer.Append(Doc);
    FInitialized := True;
  end;

begin
  try
    FScript.RaiseScriptError;
  except
    on E: EPlugin do
    begin
      if FDone and not FInitialized then
        Reopen;
      if FRawMode then
        PrintText('<pre>');
      PrintText(#10#10'<font color="red">' + HtmlEscape(E.Message) + '</font>');
      if FCursorRun > 0 then
        PrintText(#10#10 + HtmlEscape(Format(STR_SV_FROM_CURSOR, [FCursorRun])));
      PrintText('</pre></body></html>');
      Viewer.EndDoc;
      FInitialized := False;
      Abort;
    end
  else
    raise;
  end;
end;

function TfmStructView.CrackURL(Url, PostData: string; var I1, I2: int64; var Params: TURLParams): boolean;
var
  i: integer;
begin
  Params.TLabel := '';
  Params.Description := '';
  Params.Args := nil;
  Result := False;
  if Pos('https://',Url) = 1 then
  begin
    Delete(URL, 1, 8);
    URL := TrimRight(URL);
    if Copy(URL, Length(URL),1) = '/' then
      Delete(URL, Length(URL), 1);
  end;
  if Pos('about:blank', URL) = 1 then
    Delete(URL, 1, 11);
  if Pos('about:', URL) = 1 then
    Delete(URL, 1, 6);
  if Copy(Url,1,1) = '@' then
  begin
    // call label
    Delete(Url,1,1);
    Result := CrackCallUrl(Url, PostData, Params);
  end
  else
  begin
    I1 := 0;
    I2 := 0;
    i := Pos('_', Url);
    if i > 0 then
    begin
      I1 := StrToInt64Def(Copy(Url, 1, i - 1), 0);
      Delete(URL, 1, i);
      for i := 1 to Length(URL) do
        if not (URL[i] in ['0'..'9']) then
        begin
          Delete(URL, i, MaxInt);
          Break;
        end;
      I2 := StrToInt64Def(URL, 0);
      Result := True;
    end;
  end;
end;

function TfmStructView.CrackCallURL(Url, PostData: string;
  var Params: TURLParams): boolean;

  function UnEscape(s: string): string;
  var
    c: char;
    i: integer;
  begin
    Result := '';
    i := 1;
    while Length(s) >= i do
    begin
      c := s[i];
      case c of
        '+': Result := Result+' ';
        '%':
        begin
          Result := Result+Char(StrToInt('$'+Copy(s,i+1,2)));
          Inc(i,2);
        end;
      else
        Result := Result+c;
      end;
      Inc(i);
    end;
    Result := AnsiString(UTF8Decode(Result));
  end;

var
  i,j: integer;
  n,v: string;
  b: boolean;
begin
  Result := False;
  b := False;
  // split the parameters
  while Copy(Url,1,1) = '@' do
    Delete(Url,1,1);
  if Url <> '' then
  begin
    i := Pos('?', Url);
    if i = 0 then
    begin
      if PostData <> '' then
        Url := Url+'?'+PostData;
    end;
    i := Pos('?', Url);
    if i = 0 then
    begin
      Result := True;
      Params.TLabel := UnEscape(Url);
      Params.Description := '@'+UnEscape(Url);
      Params.Args := nil;
    end
    else
    begin
      Params.TLabel := UnEscape(Copy(Url,1,i-1));
      Params.Description := '@'+Params.TLabel;
      Delete(Url,1,i);
      if Params.TLabel <> '' then
      begin
        Result := True;
        while Url <> '' do
        begin
          i := Pos('&', Url);
          j := Pos(';', Url);
          if (i <> 0) or (j <> 0) then
          begin
            if (j <> 0) and (j < i) then
              i := j;
            n := Copy(Url, 1, i-1);
            Delete(Url, 1, i);
          end
          else
          begin
            n := Url;
            Url := '';
          end;
          if n = '' then
            Break;
          i := Pos('=', n);
          if i = 0 then
            v := ''
          else
          begin
            v := Copy(n,i+1,MaxInt);
            Delete(n, i, MaxInt);
          end;
          SetLength(Params.Args, Succ(Length(Params.Args)));
          with Params.Args[Pred(Length(Params.Args))] do
          begin
            Name := UnEscape(n);
            Val := UnEscape(v);
            if not b then
              Params.Description := Params.Description+'? '
            else
              Params.Description := Params.Description+' & ';
            b := True;
            Params.Description := Params.Description+Name+'='+Val;
          end;
        end;
      end;
    end;
  end;
end;

procedure TfmStructView.ViewerBeforeNavigate2(Sender: TObject;
  const URL: string; var Cancel: Boolean);
var
  iPos,
    iLen: int64;
  p: TURLParams;
  Depth: Integer;
begin
  if URL <> 'about:blank' then
  begin
    Cancel := True;
    p.TLabel := '';
    p.Description := '';
    p.Args := nil;
    try
      if CrackUrl(URL, '', iPos, iLen, p) then
      begin
        if (p.TLabel <> '') and not MayRun then
          // links of a script of an ai tool run no script code later
        else
        if p.TLabel <> '' then
        begin
          FDelayRun := '';
          while FRunning do
          begin
            self.Cancel;
            Application.ProcessMessages;
          end;
          Depth := RunAgainBegin(FActors);
          try
            FScript.HyperLinkStart(p);
          finally
            RunEnd(Depth);
          end;
        end
        else
          // the file of the output, which may be behind another one
          if (FShownOf <> nil) and (Host <> nil) and Host.ShowEditor(FShownOf) and
            (CurrentHEditor = FShownOf) then
          begin
            if CurrentHChild.IsDisk then
              CurrentHChild.GotoRange(FDataStart + iPos, iLen)
            else
              CurrentHChild.GotoRange(iPos, iLen);
            NotifyLink(lnFocusEditor, self);
          end;
      end;
    finally
      p.TLabel := '';
      p.Description := '';
      p.Args := nil;
    end;
  end;
end;

procedure TfmStructView.ViewerStatusTextChange(Sender: TObject;
  const Text: string);
var
  iPos,
    iLen: int64;
  p: TURLParams;
begin
  if (Text = '') or (Text = 'about:blank') or (Pos('about:blank', Text) <> 1)
    then
    Viewer.Hint := ''
  else
  begin
    p.TLabel := '';
    p.Args := nil;
    try
      if CrackUrl(Text, '', iPos, iLen, p) then
      begin
        if p.TLabel <> '' then
        begin
          Viewer.Hint := p.Description;
        end
        // its file is closed
        else if FShownOf = nil then
          Viewer.Hint := ''
        else
          Viewer.Hint := Number2String(iPos) + ' / ' +
            Number2String(iLen)
      end;
    finally
      p.TLabel := '';
      p.Description := '';
      p.Args := nil;
    end;
  end;
end;

procedure TfmStructView.ClearScript;
begin
  FDelayRun := '';
  // a script that runs cannot be changed
  if FRunning then
    Cancel
  else
    SetScriptFile('');
end;

function TfmStructView.IsScriptRunning: Boolean;
begin
  Result := FRunning;
end;

procedure TfmStructView.Cancel;
begin
  FCancel := True;
end;


procedure TfmStructView.FormCloseQuery(Sender: TObject;
  var CanClose: Boolean);
begin
  if IsScriptRunning then
    Cancel;
end;

procedure TfmStructView.Script_OnCommand(Sender: TScript;
  var Cancel: boolean);
begin
  Sleep(0);
  Process_Messages;
  Cancel := FCancel;
end;

procedure TfmStructView.WriteVarToBrowser(const FVar: TPluginVar);

  function CheckTag(S: string; bHasColors: boolean): string;
  begin
    Result := s;
    if FVar._Tag.HasTag then
    begin
      if FInQuote then
        Result := '<a href="' + IntToStr(FVar._Tag.Pos) + '_' +
          IntToStr(FVar._Tag.Len) + '"><font color="teal">' + Result +
          '</font></a>'
      else if bHasColors then
        Result := '<a href="' + IntToStr(FVar._Tag.Pos) + '_' +
          IntToStr(FVar._Tag.Len) + '">' + Result + '</a>'
      else
        Result := '<a href="' + IntToStr(FVar._Tag.Pos) + '_' +
          IntToStr(FVar._Tag.Len) + '"><font color="blue">' + Result +
          '</font></a>'
    end;
  end;

var
  i, j: Integer;
  s: string;
  s1: string;
  s2: string;
  bChange: boolean;
begin
  s := '';
  s2 := FScript.Var2Text(FVar);
  // the bytes of a file as they are: taken as ansi, like a text file
  if FindInvalidUTF8Codepoint(PChar(s2), Length(s2)) >= 0 then
    s2 := AnsiBytesToText(s2);
  s2 := StringReplace(s2, #13#10, #7, [rfReplaceAll]);
  s2 := StringReplace(s2, #10#13, #7, [rfReplaceAll]);
  s2 := StringReplace(s2, #13, #7, [rfReplaceAll]);
  s2 := StringReplace(s2, #7, #10, [rfReplaceAll]);
  if Length(s2) > 0 then
    for i := 1 to Length(s2) do
    begin
      if s2[i] <> #0 then
      begin
        // the text is utf-8: a continuation byte is no new column
        if (Ord(s2[i]) and $C0) <> $80 then
          Inc(FLinePos);
        case s2[i] of
          #10:
            begin
              FLinePos := 1;
              s := s + #10;
            end;
          #9:
            begin
              // add spaces up to a position mod 4
              Dec(FLinePos);
              repeat
                s := s + ' ';
                Inc(FLinePos);
              until (FLinePos mod 8) = 0;
            end;
        else
          // bytes of a character beyond ascii are taken as they are
          if (not FAcceptTags) and (s2[i] < #128) then
            s := s+QuoteHTML(s2[i])
          else
            s := s + s2[i];
        end;
      end;
    end;

  s1 := '';
  if FVar.Kind in [vkByte, vkWord, vkLongWord, vkSigQWord, vkSigByte, vkSigWord, vkSigLongWord,
    vkQWord, vkSingle, vkDouble, vkExtended] then
  begin
    s1 := CheckTag('<font color="navy">' + s + '</font>', True);
  end
  else
  begin
    while s <> '' do
    begin
      j := Pos('''', s);
      if j = 0 then
      begin
        s2 := s;
        s := '';
        bChange := False;
      end
      else
      begin
        s2 := Copy(s, 1, j - 1);
        s := Copy(s, j + 1, MaxInt);
        bChange := True;
      end;
      if s2 <> '' then
        s1 := s1 + CheckTag(s2, True);
      if bChange then
      begin
        FInQuote := not FInQuote;
        if FInQuote then
          s1 := s1 + CheckTag('<font color="teal">''', True)
        else
          s1 := s1 + CheckTag('''</font>', True);
      end;
    end;
  end;
  PrintText(s1);
end;

procedure TfmStructView.WriteBufferToBrowser(const Buffer;
  const iSize: integer);
var
  v: TPluginVar;
begin
  v._Tag.HasTag := False;
  v.Kind := vkText;
  SetString(v.T_Value, PChar(@Buffer), iSize);
  WriteVarToBrowser(v);
end;


procedure TfmStructView.OpenBrowser;
begin
  Viewer.OpenDocument;
  FInitialized := false;
  FDone := False;
end;

procedure TfmStructView.UMReRun(var Msg: TMessage);
var
  s: string;
  Depth: Integer;
begin
  s := FDelayRun;
  FDelayRun := '';
  Depth := RunAgainBegin(FDelayActors);
  try
    LoadScript(s, FDelayParams);
  finally
    RunEnd(Depth);
    // it was not run
    if FDelayRun = '' then
      FChain.Clear;
  end;
end;

procedure TfmStructView.FormActivate(Sender: TObject);
begin
  NotifyLink(lnNonModalActivated, self);
end;

function TfmStructView.CanSaveToFile: boolean;
begin
  Result := HasText and Viewer.CanSaveToFile
end;

function TfmStructView.CanSelectAll: boolean;
begin
  Result := HasText and Viewer.CanSelectAll
end;

procedure TfmStructView.ViewerDocumentComplete(Sender: TObject);
begin
  Viewer.Cursor := crDefault;
end;

{ TStructScript }

procedure TStructScript.DoOnCommand;
var
  C: boolean;
begin
  inherited;
  if Assigned(FUCEvent) then
  begin
    c := False;
    FUCEvent(self, C);
    if C then
      Abort;
  end;
end;

procedure TStructScript.HyperLinkStart(Params: TURLParams);
var
  i, j: integer;
begin
  i := FLabelNames.IndexOf(Params.TLabel);
  if i = -1 then
    UnknownLabel(Params.TLabel);

  if Length(Params.Args) > 0 then
  begin
    for j := 0 to Pred(Length(Params.Args)) do
    begin
      PushText(Params.Args[j].Val);
      PushText(Params.Args[j].Name);
    end;
  end;

  FARGC := Length(Params.Args)*2;

  // call it
  if FScriptOptions.GlobalVars then
  begin
    FScriptData.Position := PtrInt(FLabelNames.Objects[i]);
    DoExecute;
  end
  else
  begin
    MakeVarsLocal;
    try
      FScriptData.Position := PtrInt(FLabelNames.Objects[i]);
      DoExecute;
    finally
      RollbackMakeVarsLocal;
    end;
  end;
end;


procedure TfmStructView.SetCaption(s: string);
begin
  if s = '' then
    Caption := FOldCaption
  else
    Caption := Format('%s - %s', [s, FOldCaption]);
end;

procedure TfmStructView.Loaded;
begin
  inherited;
  FOldCaption := Caption;
  NoMacros(ActionList1);
end;

procedure TfmStructView.CloseBrowser;
begin
  if not FRawMode then
    Viewer.Append(NR_FOOTER);
  Viewer.EndDoc;
  FInitialized := False;
end;

procedure TfmStructView.PrintText(const s: string);
begin
  if not FInitialized then
  begin
    Viewer.BeginDoc;
    if not FRawMode then
      Viewer.Append(NR_HEADER);
    FInitialized := True;
  end;
  Viewer.Append(s);
  FDone := True;
end;

procedure TfmStructView.acStructLoadScriptUpdate(Sender: TObject);
begin
  acStructLoadScript.Enabled := not IsScriptRunning;
end;

procedure TfmStructView.acStructUpdateUpdate(Sender: TObject);
begin
  acStructUpdate.Enabled := not IsScriptRunning
end;

procedure TfmStructView.acStructCopyUpdate(Sender: TObject);
begin
  acStructCopy.Enabled := CanCopy;
end;

procedure TfmStructView.acStructSelectAllUpdate(Sender: TObject);
begin
  acStructSelectAll.Enabled := CanSelectAll;
end;

procedure TfmStructView.acStructSaveOutputUpdate(Sender: TObject);
begin
  acStructSaveOutput.Enabled := CanSaveToFile;
end;

procedure TfmStructView.acStructNewUpdate(Sender: TObject);
begin
  acStructNew.Enabled := not IsScriptRunning;
end;

procedure TfmStructView.acStructCancelUpdateUpdate(Sender: TObject);
begin
  acStructCancelUpdate.Enabled := IsScriptRunning;
end;

procedure TfmStructView.acStructLoadScriptExecute(Sender: TObject);
var
  str: string;
begin
  if LOpen_Dialog(STR_OPEN_SCRIPT_TITLE_STRUCT, STR_OPEN_SCRIPT_FILTER, str)
    then
    LoadOwnScript(str);
end;

procedure TfmStructView.acStructUpdateExecute(Sender: TObject);
begin
  UpdateStructure;
end;

procedure TfmStructView.acStructCopyExecute(Sender: TObject);
begin
  CBCopy;
end;

procedure TfmStructView.acStructSelectAllExecute(Sender: TObject);
begin
  SelectAll
end;

procedure TfmStructView.acStructSaveOutputExecute(Sender: TObject);
var
  str: string;
begin
  if LSave_Dialog(STR_SAVE_OUTPUT_TITLE, STR_SAVE_OUTPUT_FILTER, str) then
    SaveToFile(str);
end;

procedure TfmStructView.acStructNewExecute(Sender: TObject);
begin
  ClearScript;
end;

procedure TfmStructView.acStructCancelUpdateExecute(Sender: TObject);
begin
  Cancel;
end;

procedure TfmStructView.acStructHelpExecute(Sender: TObject);
begin
  Help_Jump(ClassName)
end;

procedure TfmStructView.FormShow(Sender: TObject);
begin
  if Visible then
  begin
    if not acStructMatchingTypes.Checked then
      UpdateStructure;
    UpdateScriptsCombo;
    DataChanged;
  end;
end;


procedure TfmStructView.cbScriptsClick(Sender: TObject);
var
  s: string;
begin
  // STR_SV_NO_TYPE has no script
  if (cbScripts.ItemIndex > -1) and (cbScripts.ItemIndex <= High(FComboScripts)) then
  begin
    s := FComboScripts[cbScripts.ItemIndex];
    if (AnsiCompareFileName(s, FScriptFileName) = 0) or (AnsiCompareFileName(s, FDelayRun) = 0) then
      Exit;
    if acStructLoadScript.Enabled then
      LoadOwnScript(s);
  end;
end;

procedure TfmStructView.acStructStartAtZeroExecute(Sender: TObject);
begin
  FCursorOnly := nil;
  if HasCurrentHChild and not acStructStartAtZero.Checked then
    FCursorOnly := CurrentHEditor;
  ForgetShown;
  DataChanged;
end;

procedure TfmStructView.LoadState;
begin
  inherited;
  LoadValues;
end;

procedure TfmStructView.SaveState;
begin
  inherited;
  SaveValues;
end;

const
  // the name of the form, a second one would have another
  SECTION = 'fmStructView';

procedure TfmStructView.LoadValues;
var
  AtZero, Matching: Boolean;
begin
  AtZero := LoadOptionInt(SECTION, 'StartAtZero', 0) <> 0;
  Matching := LoadOptionInt(SECTION, 'MatchingTypes', 0) <> 0;
  if (AtZero = acStructStartAtZero.Checked) and (Matching = acStructMatchingTypes.Checked) then
    Exit;
  acStructStartAtZero.Checked := AtZero;
  acStructMatchingTypes.Checked := Matching;
  if Visible then
    acStructMatchingTypesExecute(nil);
end;

procedure TfmStructView.SaveValues;
begin
  SaveOptionInt(SECTION, 'StartAtZero', Ord(acStructStartAtZero.Checked));
  SaveOptionInt(SECTION, 'MatchingTypes', Ord(acStructMatchingTypes.Checked));
end;

type
  // tells the window about the editors
  TStructTypes = class(TModule)
  public
    class function Name: string; override;
    procedure AddMenus(const AHost: IModuleHost); override;
    procedure Event(AEvent: TModuleEvent; Editor: TCustomTHHexEditor); override;
  end;

class function TStructTypes.Name: string;
begin
  Result := 'structtypes';
end;

procedure TStructTypes.AddMenus(const AHost: IModuleHost);
begin
  Host := AHost;
end;

procedure TStructTypes.Event(AEvent: TModuleEvent; Editor: TCustomTHHexEditor);
begin
  if not TfmStructView.IsMade then
    Exit;
  if AEvent in [meEditorOpened, meEditorClose] then
    fmStructView.ForgetShown(Editor);
  if AEvent in [meEditorOpened, meEditorActivated, meEditorClose, meLoadSave] then
    fmStructView.DataChanged;
end;

initialization
  // the commands for scripts
  CmdAddWindow('StructView', 'StructLoadScript', 'script',
    'Loads a structure script and runs it.', 'read-file, run-program');
  CmdAddWindow('StructView', 'StructUpdate', 'script',
    'Runs the structure script again.', 'run-program');
  CmdAddWindow('StructView', 'StructCopy', 'edit',
    'Copies the output to the clipboard.', 'write-clipboard');
  CmdAddWindow('StructView', 'StructSelectAll', 'edit',
    'Selects the whole output.', 'ui');
  CmdAddWindow('StructView', 'StructSaveOutput', 'file',
    'Saves the output as html or text.', 'write-file');
  CmdAddWindow('StructView', 'StructNew', 'script',
    'Removes the current structure script.', 'ui');
  CmdAddWindow('StructView', 'StructCancelUpdate', 'script',
    'Cancels the structure script.', 'ui');
  CmdAddWindow('StructView', 'StructHelp', 'help',
    'Shows the help.', 'ui');
  CmdAddWindow('StructView', 'StructStartAtZero', 'view',
    'Switches between decoding at the cursor and at offset 0.', 'settings');
  CmdAddWindow('StructView', 'StructMatchingTypes', 'view',
    'Lists all types or only those that fit the data.', 'settings');
  SCRIPT_TYPE_STRUCTVIEW := RegisterScriptType('STRUCTUREVIEWER');
  RegisterModule(TStructTypes);


end.
