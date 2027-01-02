(*
  Tiny Hexer - utility routines of the main program
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

unit uUtils;

{$MODE DELPHI}

interface
uses
  Windows, Messages, Forms, Classes, StdCtrls, Controls, Graphics, THHexEditor,
  THHexEditorEx, THCharsets, uSettings,
  uPlugins, TypInfo, RTLConsts, StrUtils, Dialogs, ExtCtrls, uexpression;


type
  TCRC16Table = packed array[0..255] of Word;
  PCRC32Table = ^TCRC32Table;
  TCRC32Table = packed array[0..255] of Cardinal;

{ crc tables, filled at start (reflected polynomials $A001 and $EDB88320) }
var
  CRCTable16: TCRC16Table;
  CRCTable32: TCRC32Table;

// the crc-16 of a text, starting with $FFFF
function TextCRC16(const S: string): Word;

var
  // config options
  // default amount of sectors
  DEF_SECTORS: Int64 = 1;

  // several instances
  DEF_FORCENEWINST: boolean = false; // the setting
  OWN_INSTANCE: boolean = false; // started with /newinst, /batch or /nosettings: hands nothing over

  // force No Editing via command line /noed
  DEF_FORCENOEDITING: boolean = False;


  // u3 mode (no registry entries, the settings file is in the program folder)
  DEF_U3: boolean = False;

  // no settings loading/storing
  DEF_FORCENOSETTINGS: boolean = False;

  // batch mode (/BATCH logfile): messages go to the log file instead of a
  // dialog, the program ends after the command line was processed
  DEF_BATCHLOG: string = '';
  // while a script of an ai tool runs (mcp run_script): its MSGBOX and messages
  // that only inform go to this log; questions with a choice (save changes?,
  // overwrite?) are still shown to the user
  SCRIPT_LOG: string = '';
  // the script command that runs now (!CMD.Form.Name), named in
  // the DIALOG line of ScriptNoDialog; empty outside of Plugin_Proc
  SCRIPT_DIALOG_CMD: string = '';

  // maximum memory size in OpenProcessMemory
  DEF_PROCESS_MEM_MAX: Int64 = 1024 * 1024 * 1024;

  // no validate of filenames in open/save dialog, allows file:stream names but avoids proper function of filter setting
  // via file name box
  DEF_ALLOW_ADS_FILENAMES: boolean = False;

  // persistently store custom properties
  DEF_STORECUSTOMPROPS: boolean = True;
  DEF_WATCHFILECHANGES: boolean = False;
  SettingsFile: TSettingsFile = nil;
  // a damaged settings file at the start: what happened to it, shown once to the user
  SettingsBrokenMsg: string = '';


const
  USER_ERROR_PRG_FILE_NOT_FOUND = 65; // could not find spec. file
  USER_ERROR_PRG_DISABLED = 66; // command is not available
  USER_ERROR_PRG_EXT_COMMAND = 67; // invalid external command
  USER_ERROR_PRG_FILE_BROWSER = 68; // browser file (cannot seek or read)
  USER_ERROR_PRG_EDITOR = 69; // no matching/current editor (window)
  USER_ERROR_PRG_DIR_NOT_FOUND = 70; // could not find spec. directory

  IMAGE_BOOKMARK_CHARS = 22;
  IMAGE_BOOKMARK_HEX = 23;

const
  UM_CHECKSTART = WM_APP + 1;
  UM_FOCUSMAIN = WM_APP + 2;
  // applies the mcp settings after the current tool call
  UM_MCPAPPLY = WM_APP + 3;
  UM_AUTOPRINT = WM_APP + 100;
  UM_RERUN = WM_APP + 200;
  UM_KEYUPDATEMACROPOS = WM_APP + 202;

  UM_SAVESTATE = WM_APP + 300;
  UM_LOADSTATE = WM_APP + 301;

  ID_CHECKINSTANCE = $2adfa39;
  ID_SENDPARAMS = $ad34262;
  // WM_COPYDATA tag of the command line sent to a running instance
  // (current directory #0 command line)
  CD_SENDPARAMS = $4D505448;

  UM_GETACTIVE = WM_APP + 400;

var
  UM_CHECKINSTANCE: cardinal;
  // another instance has saved the settings after OK in its dialog
  UM_SETTINGSCHANGED: cardinal;

  // is another instance running?
  OTHER_INSTANCE_RUNNING: boolean = False;
  // 1, 2 ...: the smallest one that was free at the start
  INSTANCE_NUMBER: Integer = 0;

// the smallest number that nobody has with this name; it is taken until the
// program ends or the handle is closed
function TakeInstanceNumber(const Name: string; out Handle: THandle): Integer;

// posts Msg to the main windows of the other instances. one that runs as
// administrator does not get it (windows holds it back)
procedure TellOtherInstances(Msg: cardinal);
// the value of the window property STR_GUID_MAINWND, the same for all instances with the same settings
function SettingsMark: THandle;
// the main window of another instance with the same settings whose title starts with ATitle, 0 if there is none
function FindInstance(const ATitle: string): HWND;


type
  TCancelProgressEvent = procedure(Sender: TObject; Progress: Byte;
    var DoCancel: boolean) of object;

  TPositionType = (ptAbsolute, ptFromEnd, ptPlus, ptMinus);

  TOpenDialogProc = function(const ATitle, AFilter: string; out AFileName:
    string; AAllowMulti: Boolean = False; const ADefFileName: string = ''): Boolean
    of object;

  TLinkNotify = (lnFormShown, lnUpdateCat, lnFocusEditor, lnRepaintEditor,
    lnMDIClosing, lnMDIActivated, lnMDIFocused, lnQueryCanClose, lnNonmodalActivated,
    lnMDITitleChanged, lnMDIIconChanged, lnFileChanged);

  TMsgDlgType = (mdInfo, mdError, mdWarningYN, mdWarningYNC, mdWarningOC,
    mdConfirmYN, mdConfirmYNC,
    mdConfirmYNA, mdAbout);

// fpc refuses TMsgDlgBtn(-1) as default, so "no default button" is an overload
function MsgDlg(const AType: TMsgDlgType; const Msg: string; const HelpIdx:
  Integer): Integer; overload;
function MsgDlg(const AType: TMsgDlgType; const Msg: string; const HelpIdx:
  Integer; const DefaultBtn: TMsgDlgBtn): Integer; overload;

procedure BroadCastSaveState;
procedure BroadCastLoadState;

// the folder of the settings file (with a trailing backslash); '' before
// the settings were opened
function SettingsDir: string;
// batch mode: append a line to the log file; errors set the exit code to 1
// opens a file with its program, or starts one. AVerb 'runas': elevated
function ShellOpen(const AFile: string; const AParams: string = '';
  const AVerb: string = 'open'): Boolean;
procedure ShowInExplorer(const AFile: string);

procedure BatchLog(const Kind, Msg: string; const IsError: boolean);
// AI scripts (run_script) and /BATCH: True when no dialog may be shown; then
// a DIALOG line naming What goes to the log and the caller answers Cancel
function ScriptNoDialog(const What: string): Boolean;
// ai scripts and /BATCH: nobody would answer one
function NoDialogs: Boolean;
// batch mode replacement of MessageBox: logs the text, answers no/cancel
function BatchMessageBox(const Text: string; Flags: Cardinal): Integer;

procedure LoadDefConfig;
procedure SaveDefConfig;


var
  NotifyLink: function(const Kind: TLinkNotify; const Value): integer of object
    = nil;

var
  GetVirtualIcon: function(ico: TIcon = nil): HIcon of object = nil;
  GetDiskIcon: function(ico: TIcon = nil): HIcon of object = nil;



function ShellSearchFile(fname: string): string;
function ShellChangeIcon(var fname: string; var iindex: integer): boolean;
// "file,index"; a comma may also be part of the name
procedure SplitIconName(const S: string; out FileName: string; out Index: Integer);
// the small icon "file,index" on Bmp; False and an empty Bmp without one
function LoadFileIcon(const S: string; Bmp: TBitmap): Boolean;

procedure GetEditorProperty(S: TCustomPlugin; E: TCustomTHHexEditor; var AVar:
  TPluginVar;
  const PropName: string);

procedure SetEditorProperty(S: TCustomPlugin; E: TCustomTHHexEditor; const
  PropName:
  string; const Value: TPluginVar);

function PCharOrNil(const s: string): pChar;




function GetMajorVersionInt(FileName: string = ''): Integer;
function GetMinorVersionInt(FileName: string = ''): Integer;
function GetBuild(FileName: string = ''): string;
function GetCopyright: string;
function IsPackaged: boolean;

// the windows folder with a trailing backslash ('' if unknown)
function WindowsDir: string;
function SubstituteEnvVars(const SIn: string): string;
function GetTempName: string;
// the same with another extension (with the dot)
function GetTempNameExt(const Ext: string; const Prefix: string = ''): string;
// texts of files (scripts, lists) are utf-8: a byte order mark is removed, a
// text without one that is no valid utf-8 is an older one in the ansi code page
// and is converted as a whole; with a byte order mark only the damaged bytes are
// repaired (uSettings.RepairUTF8)
function FileTextToUtf8(const S: string): string;
// the number of characters of a search: a text is utf-8, hex data are bytes
function SearchCharCount(const S: string; const IsText: boolean): integer;
// reads a text file and gives it as utf-8 (see FileTextToUtf8)
function ReadTextFileUtf8(const AName: string): string;
function KeyPressed(const Key: word): Boolean;
function IsEscOrMenuPressed: boolean;
// for work that must not end by accident (Alt+Tab)
function IsEscPressed: boolean;
procedure WaitNoMenuKey;

function Get_Percent(i, j: int64): int64;

function LowHigh64(const hi,lo: cardinal): int64;

function Screen_WaitCursor: TCursor;

const
  APPEXEC_ERR = $FFFFFFFF;

function AppExec(const Prg, Par, Dir: string; const Show: Integer; const Wait:
  boolean): Cardinal; overload;


// run the program, wait and store its output in Output
function AppExec(const Prg, Par, Dir: string; const Show: Integer;
  var Output: string): Cardinal; overload;
function Calculator(var Val: int64): boolean;
var
  IsAdmin: boolean = True;
procedure InitStuff;

// show a textbox message
procedure ShowTextBox(const Msg, Title: string);

// show an input box
function TextInputQuery(const ACaption, APrompt: string; var AText: string):
  boolean;
// show an input box with a calculator
function CalcInputQuery(const ACaption, APrompt, APrefices: string; var AText:
  string): boolean;

// get a file icon handle
function GetFileIconHandle(const strName: string; big: boolean=False;
  pType: PString=nil): HICON;

// check if a file or an alternate data stream
function FileOrADSExists(const FName: string): boolean;


// get a file's size
function GetFileSize(const strName: string): int64;


// application.helpjump wrapper
procedure Help_Jump(const Topic: string);

// a number (all but 0 is True), else True or False
function MyTryStrToBool(const s: string; var b: boolean): boolean;
// the parameter with which a script answers the question of a command: one of
// Words or '' (the user is asked), raises for others
function CheckAnswer(const s: string; const Words: array of string): string;

const
  // unsaved changes
  ANSWER_DISCARD = 'discard';
  ANSWER_SAVE = 'save';
  // the file is open already: open a copy, or go to its window
  ANSWER_COPY = 'copy';
  ANSWER_SWITCH = 'switch';
  // the position list is not empty
  ANSWER_REPLACE = 'replace';
  ANSWER_APPEND = 'append';


// linking from the main form
var
  LShowProgress: procedure(const Value: integer) of object = nil;
var
  LSave_Dialog: function(const ATitle, AFilter: string;
    out AFileName: string; const ADefFileName: string=''): Boolean of object = nil;
var
  LOpen_Dialog: function(const ATitle, AFilter: string; out AFileName: string;
      AAllowMulti: Boolean = False;
      const ADefFileName: string =''): Boolean of object = nil;
var
  LSelectDirectory: function(const ATitle, ASelection: string;
    var ADirectory: string): Boolean of object = nil;
  LGetTempDir: function: string of object = nil;
  // the next parameter of the running script command; False: there is none
  LScriptArg: function(var S: string): Boolean of object = nil;

var
  DontProcessMessages: boolean = False;

function Min64(const a1, a2: int64): int64;
function Random64: int64;

function MatchIntegers(const Index: integer; const A, B, C: array of integer):
  boolean;

procedure Process_Messages;

function MakeValidIdent(sIn: string): string;

// the bytes of a text or hex search; with SetTables the case tables of the
// conversion become those of the editor (for the data to find, not for the
// replace data: those would overwrite the tables the find then uses)
function Prepare_FindReplaceData(Editor: TCustomTHHexEditor;
  StrData: string; const IgnoreCase, IsText: boolean;
  Charset: TTHCharset;
  SetTables: Boolean = True): string;
// the one of the editor for nil (ansi without an editor)
function ResolveCharset(Editor: TCustomTHHexEditor; Charset: TTHCharset): TTHCharset;
// the wildcard byte of a search: 'x = a character of the text (utf-8) as byte
// of the ansi code page (lower case with IgnoreCase, translated like a pattern
// of the character set), otherwise hex digits
function Prepare_FindWildcard(Editor: TCustomTHHexEditor; const Wildcard: string;
  IgnoreCase: Boolean; Charset: TTHCharset): Char;

var
  _MainImageList: TImageList = nil;
  // faded copies of _MainImageList for disabled tool buttons; the same object
  // stays when the icons are rebuilt
  _MainDisabledImageList: TImageList = nil;

// deletes a registry key with its subkeys and gives the windows error code (a
// missing key is ERROR_SUCCESS). the root itself (an empty key) and a key with
// an empty part are refused with ERROR_INVALID_PARAMETER
function RegDeleteKeyTree(Root: HKEY; const Key: string): LongInt;
// is the context menu of the explorer set up (for the current user)?
function ExplorerIntegrated: boolean;
// set up for this program, with the current commands?
function ExplorerIntegrationCurrent: boolean;
// set up for a program of the same file name as this one (maybe moved)?
function ExplorerIntegrationOwned: boolean;
procedure ExplorerIntegration(AEnabled: boolean);
// a script given with /s (command line, explorer double-click, second instance):
// True if it may run; FullName is the checked name the script must be run from.
// Own scripts (scripts folder, no mark of the web) run at once, others are asked
// for (default No); in /BATCH and AI scripts nothing is asked: the script does not
// run and an ERROR is logged
// back to its size if it is minimized; ShowProgram: also to the front
procedure RestoreProgram;
procedure ShowProgram;
function ConfirmExternalScript(const FileName: string; out FullName: string;
  out Own: Boolean): Boolean;
function QuoteHTML(const sIn: widestring; LeaveBlanks: boolean = False): string;

{ a position in a file of Size bytes, '>' in front: from its end. raises if it
  is before the beginning: a stream would stay at 0 without a word }
function FilePosition(const S: string; Size: Int64): Int64;
{ the bytes from AStart to AEnd, the last one included; AEnd: '+' a number of
  bytes, '>' from the end of the file. raises if they are not all in the file,
  or if there are none }
procedure FilePart(const AStart, AEnd: string; Size: Int64; out Start, Count: Int64);
procedure GetPositionAndType64(S: string; var iPos: int64;
  var pt: TPositionType);

function WriteDiskSectors(const Buffer; const sDevice: string; const Position,
  Count: int64; OnProgress: TCancelProgressEvent; IsFile: boolean): Int64;
{ False: the medium is write-protected, or the image cannot be written now.
  nothing is written; for a window that has read it already }
function SectorsWritable(const ADevice: string; AIsFile: Boolean): Boolean;
// ReadDiskSectors and WriteDiskSectors ask themselves; for what must not begin without
procedure PermitSectors(const ADevice: string; AIsFile, AWrite: Boolean);

type
  // a volume with a file system that windows has mounted
  TMountedVolume = record
    Name: string;     // \\?\Volume{...}, without a backslash at the end
    Title: string;    // for the user: the letter or folder and the label
    IsDevice: Boolean; // it is what is written to, not only a part of it
  end;
  TMountedVolumes = array of TMountedVolume;

var
  // asks the user before volumes are unmounted; the tests answer it without a window
  OnAskUnmount: function(const AText: string): Boolean;

{ ADevice is an open drive or partition. the mounted volumes that windows keeps
  from being written to at this place; without the boot sectors of a volume,
  they can be written }
function MountedVolumesAt(ADevice: THandle; const Position, Count: Int64): TMountedVolumes;
// True if a write there touches a volume that begins at AStart
function WriteHitsVolume(const Position, Count, AStart, ASize: Int64): Boolean;
function ReadDiskSectors(var Buffer; const sDevice: string; const Position,
  Count: int64; OnProgress: TCancelProgressEvent; IsFile: boolean): Int64;


function GetFileNameIndex(const Name: string): integer;
{ a name for a file made from a text like the caption of a window: without
  characters and names that windows does not allow }
function FileNameFromText(const AText: string): string;
function GetFileInfo(const Name: string; var Info: TByHandleFileInformation): boolean;

implementation
uses
  Math, THCallbacks, THSysDll, uRun, uTestMode,
  uHelp, SysConst, SysUtils, uStrings, THWinApi,
  commctrl, fFmChild, ShellAPI, uLog
  , fdlgTextBox, uConsoleExec, fdlgCalc,
  uDataConv, THVersion, CalcEditWithButton, uPersistence, uVclDialogs, THButtons, // message dialogs like the vcl
  LazUTF8, THScriptFiles, uPermitRules, uMcpShared, THAnsiText,
  THFileGate, uCmdEffect, uPermit, uProtected;



procedure BroadCastSaveState;
var
  i: integer;
begin
  for i := 0 to Pred(Screen.FormCount) do
    Screen.Forms[i].Perform(UM_SAVESTATE, 0, 0);
  SaveDefConfig;
end;

procedure BroadCastLoadState;
var
  i: integer;
begin
  LoadDefConfig;
  for i := 0 to Pred(Screen.FormCount) do
    Screen.Forms[i].Perform(UM_LOADSTATE, 0, 0)
end;





function ShellSearchFile(fname: string): string;

  function SearchForFile(const fn: string): string;
  var
    buf: array[0..512] of Char;
    p: PChar;
  begin
    p := nil;
    FillChar(buf, sizeof(buf),0);
    if SearchPath(nil, PChar(fn), nil, 512, buf, p) = 0 then
      Result := ''
    else
      Result := buf;
  end;

var
  p, n, e, es: string;
  sl: TStrings;
  i: integer;
begin
  Result := '';
  p := ExtractFilePath(fname);
  n := ExtractFileName(fname);
  e := ExtractFileExt(fname);
  if FileOrADSExists(fname) then
  begin
    Result := fname;
    if p = '' then
      Result := ExpandFileName(Result);
    Exit;
  end;
  if e <> '' then
    es := e
  else
  begin
    es := SubstituteEnvVars('%PATHEXT%');
    if (es = '') or (es = '%PATHEXT%') then
      es := '.COM;.EXE;.BAT;.CMD;.VBS;.VBE;.JS;.JSE;.WSF;.WSH';
  end;
  sl := TStringList.Create;
  try
    sl.Delimiter := ';';
    sl.DelimitedText := es;
    for i := 0 to Pred(sl.Count) do
    begin
      if p <> '' then
      begin
        if FileOrADSExists(p+ChangeFileExt(n, sl[i])) then
        begin
          Result := p+ChangeFileExt(n, sl[i]);
          Break;
        end;
      end
      else
      begin
        Result := SearchForFile(ChangeFileExt(n, sl[i]));
        if Result <> '' then
          Break;
      end;
    end;
  finally
    sl.Free;
  end;
end;

procedure SplitIconName(const S: string; out FileName: string; out Index: Integer);
var
  p: Integer;
begin
  FileName := S;
  Index := 0;
  p := RPos(',', S);
  if (p > 0) and TryStrToInt(Trim(Copy(S, p + 1, MaxInt)), Index) then
    FileName := Copy(S, 1, p - 1)
  else
    Index := 0;
end;

function LoadFileIcon(const S: string; Bmp: TBitmap): Boolean;
var
  FileName: string;
  Index: Integer;
  Small, Large: HIcon;
  Icon: TIcon;
begin
  Bmp.SetSize(0, 0);
  SplitIconName(S, FileName, Index);
  // the result is not 0 without the file, but Small is
  Small := 0;
  Large := 0;
  if FileName <> '' then
    ExtractIconExW(PWideChar(UnicodeString(FileName)), Index, Large, Small, 1);
  if Large <> 0 then
    DestroyIcon(Large);
  Result := Small <> 0;
  if not Result then
    Exit;
  Icon := TIcon.Create;
  try
    Icon.Handle := Small;
    Bmp.SetSize(Icon.Width, Icon.Height);
    Bmp.Canvas.Draw(0, 0, Icon);
  finally
    Icon.Free;
  end;
end;

function ShellChangeIcon(var fname: string; var iindex: integer): boolean;
var
  SHChangeIconW: function(Wnd: THandle; szFileName: PWideChar; Size: Integer;
    var lpIconIndex: Integer): DWORD; stdcall;
  ShellHandle: THandle;
  BufW: array [0..MAX_PATH] of WideChar;
begin
  Result := False;
  ShellHandle := LoadSystemDll(Shell32);
  if ShellHandle > 0 then
  try
    @SHChangeIconW := GetProcAddress(ShellHandle, PChar(62));
    if Assigned(SHChangeIconW) then
    begin
      StringToWideChar(FName, BufW, Length(BufW));
      Result := SHChangeIconW(GetForegroundWindow, BufW, Length(BufW), iindex) = 1;
      if Result then
        FName := BufW;
    end;
  finally
    FreeLibrary(ShellHandle);
  end;
end;


procedure GetEditorProperty(S: TCustomPlugin; E: TCustomTHHexEditor; var AVar:
  TPluginVar;
  const PropName: string);

  procedure CheckEditor;
  begin
    if not Assigned(E) then
      S.Error(STR_ERR_EDIT_NOEDITOR, USER_ERROR_PRG_EDITOR);
  end;

  procedure GetEditorProp(const PropName: string);
  var
    bFound, bOK: boolean;
    sp: string;

    procedure Recurse(Ref: TObject; const Prefix: string);
    var
      LPtrProps: PPropList;
      LIntCount: integer;
    begin
      if (Ref = nil) or bFound then
        Exit;
      LIntCount := GetPropList(Ref, LPTrProps);
      if LIntCount > 0 then
      try
        for LIntCount := 0 to Pred(LIntCount) do
        begin
          if bFound then
            Break;
          with LPtrProps^[LIntCount]^ do
            if PropType^.Kind = tkClass then
            begin
              // a name without a dot is no sub property (asked e.g. for
              // SelStart on every move of the cursor: no walk through Font,
              // Colors and the others)
              if Pos('.', PropName) > 0 then
                Recurse(GetObjectProp(Ref, Name), Prefix + Name + '.');
            end
            else if AnsiCompareText(PropName, Prefix + Name) = 0 then
            begin
              bFound := True;
              bOK := True;
              case PropType^.Kind of
                tkInteger, tkEnumeration, tkBool: // fpc has own kinds for boolean, ansistring, unicodestring, qword
                  begin
                    AVar.Kind := vkSigQWORD;
                    AVar.SQ_Value := GetOrdProp(Ref, LPtrProps^[LIntCount])
                  end;
                tkChar:
                  begin
                    AVar.Kind := vkChar;
                    AVar.C_Value := Char(GetOrdProp(Ref, LPtrProps^[LIntCount]));
                  end;
                tkString,
                  tkLString, tkAString:
                  begin
                    AVar.Kind := vkText;
                    AVar.T_Value := GetStrProp(Ref, LPtrProps^[LIntCount]);
                  end;
                tkWChar:
                  begin
                    // a widechar does not fit into a char: as text (utf-8)
                    AVar.Kind := vkText;
                    AVar.T_Value := UTF8Encode(UnicodeString(WideChar(GetOrdProp(Ref,
                      LPtrProps^[LIntCount]))));
                  end;
                tkWString, tkUString:
                  begin
                    AVar.Kind := vkText;
                    AVar.T_Value := AnsiString(GetWideStrProp(Ref, LPtrProps^[LIntCount]));
                  end;
                tkInt64, tkQWord:
                  begin
                    AVar.Kind := vkSigQWord;
                    AVar.SQ_Value := GetInt64Prop(Ref, LPtrProps^[LIntCount]);
                  end;
              else
                bOK := False;
              end;
              Break;
            end;
        end;
      finally
        FreeMem(LPtrProps);
      end;
    end;

  begin
    CheckEditor;
    AVar._Tag.HasTag := False;
    if Copy(PropName, 1, 1) = '!' then
    begin
      sP := AnsiUpperCase(Copy(PropName, 2, MaxInt));
      if sP = 'OFFSET' then
      begin
        AVar.Kind := vkSigQWORD;
        AVar.SQ_Value := E.VarOffset;
      end
      else
      begin
        if sP = '' then
        begin
          AVar.Kind := vkText;
          AVar.T_Value := E.VarsAsString;
        end
        else
        begin
          if E.IsIVar[sP] then
          begin
            AVar.Kind := vkSigQWord;
            AVar.SQ_Value := E.IVar[sP];
          end
          else if E.IsTVar[sP] then
          begin
            sP := E.TVar[sP];
            if Length(sP) = 1 then
            begin
              AVar.Kind := vkChar;
              AVar.C_Value := sP[1];
            end
            else
            begin
              AVar.Kind := vkText;
              AVar.T_Value := sP;
            end;
          end
          else
            S.Error(STR_UT_UNKNOWN_PROP, PropName,
              PLUGIN_ERROR_PROPERTY);
        end;
      end
    end
    else
    begin

      case AnsiIndexText(PropName, ['HasFile', 'CurrentValue', 'FileName',
        'InCharField', 'Modified', 'ReadOnlyFile', 'SelStart', 'SelCount',
          'FixedSize', 'FillByte', 'CursorPos', 'ReadOnlyDataPointer',
          'Col', 'Row', 'CharacterMode', 'ChangeVersion', 'Caption',
          'Bookmarks', 'TopPosition', 'SecondDigit']) of
       19:
          begin
            AVar.Kind := vkByte;
            AVar.B_Value := Ord(E.OnSecondDigit);
          end;
       17:
          begin
            AVar.Kind := vkText;
            AVar.T_Value := '';
            if E is TTHHexEditorEx then
              AVar.T_Value := TTHHexEditorEx(E).BookMarksAsString;
          end;
       18: SetPositionVar(AVar, E.GetTopPosition);
       16:
          begin
            // what the window shows: for drives and processes FileName is
            // only an internal placeholder (Untitled<n>)
            AVar.Kind := vkText;
            if E.Parent is TfmChild then
              AVar.T_Value := TfmChild(E.Parent).Caption
            else
              AVar.T_Value := E.Filename;
          end;
       15:
          begin
            AVar.Kind := vkSigQWord;
            if not (E.Parent is TfmChild)
            then
              AVar.SQ_Value := 0
            else
              AVar.SQ_Value := TFmChild(E.Parent).ChangeVersion;
          end;
        0:
          begin
            AVar.Kind := vkByte;
            if E.HasFile then
              AVar.B_Value := 1
            else
              AVar.B_Value := 0;
          end;
        1:
          begin
            AVar.Kind := vkSigQWord;
            AVar.SQ_Value := E.CurrentValue;
          end;
        2:
          begin
            AVar.Kind := vkText;
            AVar.T_Value := E.Filename;
          end;
        3:
          begin
            AVar.Kind := vkByte;
            if E.InCharField then
              AVar.B_Value := 1
            else
              AVar.B_Value := 0;
          end;
        4:
          begin
            AVar.Kind := vkByte;
            if E.Modified then
              AVar.B_Value := 1
            else
              AVar.B_Value := 0;
          end;
        5:
          begin
            AVar.Kind := vkByte;
            if E.ReadOnlyFile then
              AVar.B_Value := 1
            else
              AVar.B_Value := 0;
          end;
        6:
          begin
            SetPositionVar(AVar, Min(E.SelStart, E.SelEnd));
            AVar._Tag.HasTag := True;
            AVar._Tag.Pos := Min(E.SelStart, E.SelEnd);
            AVar._Tag.Len := 0;
          end;
        7:
          begin
            SetPositionVar(AVar, Abs(E.SelCount));
          end;
        8:
          begin
            AVar.Kind := vkByte;
            if E.NoSizeChange then
              AVar.B_Value := 1
            else
              AVar.B_Value := 0;
          end;
        9:
          begin
            AVar.Kind := vkByte;
            AVar.B_Value := E.SetDataSizeFillByte;
          end;
        10:
          begin
            SetPositionVar(AVar, E.GetCursorPos);
            AVar._Tag.HasTag := True;
            AVar._Tag.Pos := E.GetCursorPos;
            AVar._Tag.Len := 0;
          end;
        11:
          begin
            // an address: 64 bits wide on win64
            AVar.Kind := vkSigQWord;
            E.PrepareForeignWrite;
            AVar.SQ_Value := Int64(PtrUInt(E.GetFastPointer(0,0)));
          end;
        12:
          begin
            AVar.Kind := vkLongWord;
            AVar.L_Value := Cardinal(E.Col);
          end;
        13:
          begin
            SetPositionVar(AVar, E.Row);
          end;
        14:
          begin
            AVar.Kind := vkByte;
            AVar.B_Value := E.Charset.Id;
          end;
      else
        bFound := False;
        bOK := False;
        Recurse(E, '');
        if not bOK then
          S.Error(STR_UT_UNKNOWN_PROP, PropName,
            PLUGIN_ERROR_PROPERTY);
      end;
    end;
  end;
begin
  GetEditorProp(PropName);
end;


procedure SetEditorProperty(S: TCustomPlugin; E: TCustomTHHexEditor; const
  PropName:
  string; const Value: TPluginVar);

  procedure SetEditorProp(const PropName: string);
  var
    bFound, bOK: boolean;

    procedure Recurse(Ref: TObject; const Prefix: string);

      function RangedValue(const AMin, AMax: Int64): Int64;
      begin
        Result := S.OrdinalVarValue(Value);
        if not InRange(Result, AMin, AMax) then
          raise ERangeError.Create(SRangeError);
      end;

    var
      LPtrProps: PPropList;
      LIntCount: integer;
      TypeData: PTypeData;
      c: Char;
    begin
      if (Ref = nil) or bFound then
        Exit;
      LIntCount := GetPropList(Ref, LPTrProps);
      if LIntCount > 0 then
      try
        for LIntCount := 0 to Pred(LIntCount) do
        begin
          if bFound then
            Break;
          with LPtrProps^[LIntCount]^ do
            if PropType^.Kind = tkClass then
              Recurse(GetObjectProp(Ref, Name), Prefix + Name + '.')
            else if AnsiCompareText(PropName, Prefix + Name) = 0 then
            begin
              bFound := True;
              bOK := True;
              TypeData := GetTypeData(PropType);
              case PropType^.Kind of
                tkEnumeration, tkBool: // fpc has own kinds for boolean, ansistring, unicodestring, qword
                  begin
                    if Value.Kind = vkText then
                      SetEnumProp(Ref, LPtrProps^[LIntCount],
                        S.TextVarValue(Value))
                    else
                      SetOrdProp(Ref, LPtrProps^[LIntCount],
                        RangedValue(TypeData^.MinValue, TypeData^.MaxValue));
                  end;
                tkInteger: SetOrdProp(Ref, LPtrProps^[LIntCount],
                    RangedValue(TypeData^.MinValue, TypeData^.MaxValue));
                tkChar:
                  begin
                    c := (S.TextVarValue(Value) + #0)[1];
                    SetOrdProp(Ref, LPtrProps^[LIntCount], Byte(c));
                  end;
                tkString,
                  tkLString, tkAString: SetStrProp(Ref, LPtrProps^[LIntCount],
                    S.TextVarValue(Value));
                tkWChar:
                  begin
                    c := (S.TextVarValue(Value) + #0)[1];
                    SetOrdProp(Ref, LPtrProps^[LIntCount], Word(WideChar(c)));
                  end;
                tkWString, tkUString: SetWideStrProp(Ref, LPtrProps^[LIntCount],
                    S.TextVarValue(Value));
                tkInt64, tkQWord: SetInt64Prop(Ref, LPtrProps^[LIntCount],
                    RangedValue(TypeData^.MinInt64Value,
                    TypeData^.MaxInt64Value));
              else
                bOK := False;
              end;
              Break;
            end;
        end;
      finally
        FreeMem(LPtrProps);
      end;
    end;

  var
    i: integer;
    cnt: Int64;
    sp: string;
    msg: TWMChar;
    codes: TTypedCharCodes;
  begin
    if Copy(PropName, 1, 1) = '!' then
    begin
      sP := AnsiUpperCase(Copy(PropName, 2, MaxInt));
      if sP = 'OFFSET' then
        E.VarOffset := S.OrdinalVarValue(Value)
      else
      if sP = '' then
        E.VarsAsString := S.TextVarValue(Value)
      else
      begin
        if Value.Kind in [vkByte, vkWord, vkLongWord, vkSigQWord, vkSigByte, vkSigWord, vkSigLongWord,
          vkQWord] then
          E.IVar[sP] := S.OrdinalVarValue(Value)
        else
          E.TVar[sP] := S.TextVarValue(Value)
      end
    end
    else
    begin

      case AnsiIndexText(PropName, ['InCharField',
        'Modified', 'ReadOnlyFile', 'SelStart', 'SelCount',
          'FixedSize', 'FillByte', 'Col', 'Row', 'CharacterMode', 'GotoEOF',
          'SendCharacters', 'CursorPos', 'Bookmarks', 'TopPosition', 'SecondDigit']) of
        0: E.InCharField := S.OrdinalVarValue(Value) <> 0;
        1: E.Modified := S.OrdinalVarValue(Value) <> 0;
        2: E.ReadOnlyFile := S.OrdinalVarValue(Value) <> 0;
        3: E.Seek(S.OrdinalVarValue(Value), soFromBeginning);
        4:
          begin
            cnt := S.OrdinalVarValue(Value);
            if cnt <> 0 then
              E.SelEnd := cnt - 1 + E.SelStart
            else
              E.Seek(E.GetCursorPos, soFromBeginning)
          end;
        5: E.NoSizeChange := S.OrdinalVarValue(Value) <> 0;
        6: E.SetDataSizeFillByte := S.OrdinalVarValue(Value);
        7: E.Col := S.OrdinalVarValue(Value);
        8: E.Row := S.OrdinalVarValue(Value);
        9:
          begin
            E.CharsetId := S.OrdinalVarValue(Value);
          end;
       10: if S.OrdinalVarValue(Value) <> 0 then E.SeekToEOF;
       11:
       begin
         // the characters of the (utf-8) text as if typed, a byte that is no
         // utf-8 (\0xhh) as character code below 256; backspace is
         // typed by the editor itself (TypeChar), not as WM_KEYDOWN
         FillChar(Msg, sizeof(Msg),0);
         MSG.Msg := WM_CHAR;
         codes := TextToTypedChars(S.TextVarValue(Value));
         if Length(codes) > 0 then
           for i := 0 to High(codes) do
           begin
             MSG.CharCode := codes[i];
             E.TypeChar(Msg);
           end;
       end;
       12: E.MoveCursorTo(S.OrdinalVarValue(Value));
       13:
         if not (E is TTHHexEditorEx) or
           not TTHHexEditorEx(E).TryBookmarks(S.TextVarValue(Value)) then
           S.Error(STR_UT_BAD_PROP_VALUE, PropName, PLUGIN_ERROR_PROPERTY);
       14: E.SetTopPosition(S.OrdinalVarValue(Value));
       15: E.SetSecondDigit(S.OrdinalVarValue(Value) <> 0);
      else
        bFound := False;
        bOK := False;
        Recurse(E, '');
        if not bOK then
          S.Error(STR_UT_UNKNOWN_PROP, PropName, PLUGIN_ERROR_PROPERTY);
      end;
    end;
  end;
begin
  if not Assigned(E) then
    S.Error(STR_ERR_EDIT_NOEDITOR, USER_ERROR_PRG_EDITOR);
  SetEditorProp(PropName);
end;

function GetMajorVersionInt(FileName: string = ''): Integer;
var
  Info: TVSFixedFileInfo;
begin
  FileVersionInfo(FileName, Info);
  Result := Integer(Info.dwFileVersionMS);
end;

function GetMinorVersionInt(FileName: string = ''): Integer;
var
  Info: TVSFixedFileInfo;
begin
  FileVersionInfo(FileName, Info);
  Result := Integer(Info.dwFileVersionLS);
end;

function GetBuild(FileName: string = ''): string;
begin
  Result := FileVersionText(FileName);
end;

function GetCopyright: string;
begin
  Result := FileCopyright;
end;

function IsPackaged: boolean;
begin
  Result := False; // no runtime packages
end;

var
  ENVINITIALIZED: boolean = False;

procedure SetEnvVar(const AName, AValue: string);
begin
  SetEnvironmentVariableW(PWideChar(UnicodeString(AName)),
    PWideChar(UnicodeString(AValue)));
end;

function WindowsDir: string;
var
  Buffer: array[0..MAX_PATH] of WideChar;
begin
  if GetWindowsDirectoryW(Buffer, MAX_PATH) <> 0 then
    Result := IncludeTrailingPathDelimiter(UTF8Encode(UnicodeString(PWideChar(@Buffer))))
  else
    Result := '';
end;

function SubstituteEnvVars(const SIn: string): string;
var
  Buffer: array[0..4096] of WideChar;
  Source, W: UnicodeString;
  Size, Len: DWORD;
begin
  if not ENVINITIALIZED then
  begin
    if GetSystemDirectoryW(Buffer, 4096) <> 0 then
      SetEnvVar('sysdir', IncludeTrailingPathDelimiter(UTF8Encode(UnicodeString(PWideChar(@Buffer)))));
    SetEnvVar('apppath', ExtractFilePath(ParamStr(0)));
    SetEnvVar('appregkey', '%appregkey%');
    // another one each time the program starts
    SetEnvVar('runid', IntToHex(GetTickCount64, 1) + '-' + IntToHex(GetCurrentProcessId, 1));
    ENVINITIALIZED := True;
  end;

  SetEnvVar('settingspath', SettingsDir);
  SetEnvVar('instance', IntToStr(INSTANCE_NUMBER));
  SetEnvVar('date', DateToStr(now));
  SetEnvVar('time', TimeToStr(now));

  Source := UnicodeString(SIn);
  // the variables may have got longer meanwhile
  repeat
    Size := ExpandEnvironmentStringsW(PWideChar(Source), nil, 0);
    SetLength(W, Size);
    Len := ExpandEnvironmentStringsW(PWideChar(Source), PWideChar(W), Size);
  until Len <= Size;
  SetLength(W, Len);
  while (W <> '') and (W[Length(W)] = #0) do
    SetLength(W, Pred(Length(W)));
  Result := UTF8Encode(W);
end;

function FileTextToUtf8(const S: string): string;
begin
  Result := StripUtf8Bom(S);
  if FindInvalidUTF8Codepoint(PChar(Result), Length(Result)) >= 0 then
    // the byte order mark says utf-8: the valid characters must stay
    if Length(Result) < Length(S) then
      Result := RepairUTF8(Result)
    else
      Result := AnsiBytesToText(Result);
end;

function SearchCharCount(const S: string; const IsText: boolean): integer;
begin
  if IsText then
    Result := UTF8Length(S)
  else
    Result := Length(S);
end;

function ReadTextFileUtf8(const AName: string): string;
var
  F: TFileStream;
begin
  Result := '';
  F := TOwnFileStream.Create(AName, fmOpenRead or fmShareDenyWrite);
  try
    SetLength(Result, F.Size);
    if Result <> '' then
      F.ReadBuffer(Result[1], Length(Result));
  finally
    F.Free;
  end;
  Result := FileTextToUtf8(Result);
end;

(* an unpredictable name (guid) that is reserved at once: the empty file is
  created with CREATE_NEW, so no other process can take the name between the
  choice and the use (the callers open it with fmCreate) *)
function GetTempNameExt(const Ext: string; const Prefix: string): string;
var
  temp: string;
  g: TGUID;
  i: Integer;
begin
  // the folder of the options; without main window the one of windows
  if Assigned(LGetTempDir) then
    temp := LGetTempDir
  else
    temp := IncludeTrailingPathDelimiter(GetTempDir);
  for i := 1 to 100 do
  begin
    CreateGUID(g);
    Result := temp + Prefix + Copy(GUIDToString(g), 2, 36) + Ext;
    if OwnReserve(Result) then
      Exit;
  end;
  RaiseLastOSError;
end;

function GetTempName: string;
begin
  Result := GetTempNameExt('.THT');
end;

function KeyPressed(const Key: word): Boolean;
begin
  Result := Bool(GetAsyncKeyState(Key) and (not 1));
end;

function IsAppFocused: boolean;
var
  pid: Cardinal;
begin
  GetWindowThreadProcessID(GetForegroundWindow, pid);
  Result := pid = GetCurrentProcessID;
end;

function CancelWanted(AMenuToo: Boolean): Boolean;
begin
  RunStep;
  Result := RunCancelled or ((KeyPressed(VK_ESCAPE) or AMenuToo and KeyPressed(VK_MENU)) and
    IsAppFocused);
  if Result and ProgramBusy then
    RunInterrupted := True;
end;

function IsEscOrMenuPressed: boolean;
begin
  Result := CancelWanted(True);
end;

function IsEscPressed: boolean;
begin
  Result := CancelWanted(False);
end;

procedure WaitNoMenuKey;
begin
  while KeyPressed(VK_MENU) do
    Process_Messages;
end;

function PCharOrNil(const s: string): pChar;
begin
  if S = '' then
    Result := nil
  else
    Result := PChar(s);
end;

procedure PermitProgram(const APrg, APar: string; const ADir: string = '');
var
  P, Folder: string;
begin
  P := APrg;
  if (Pos(' ', P) > 0) and (Copy(P, 1, 1) <> '"') then
    P := '"' + P + '"';
  FlushGateFiles;
  // in full: the same words are another folder when the current one changes
  Folder := ADir;
  if Folder <> '' then
    Folder := ExpandFileName(Folder);
  PermitCheck(ceRunProgram, Trim(P + ' ' + APar), '', Folder);
end;

// a disk image is a file
procedure PermitSectors(const ADevice: string; AIsFile, AWrite: Boolean);
const
  EFFECTS: array[Boolean, Boolean] of TCmdEffect =
    ((ceDriveRead, ceDriveWrite), (ceFileRead, ceFileWrite));
begin
  PermitCheck(EFFECTS[AIsFile, AWrite], ADevice);
end;

function AppExec(const Prg, Par, Dir: string; const Show: Integer; const Wait:
  boolean): Cardinal;
var
  SUInfo: Windows.TStartupInfoW;
  ProcInfo: TProcessInformation;
  Cmd, DirW: UnicodeString;
  PDir: PWideChar;
  P: string;
begin
  PermitProgram(Prg, Par, Dir);
  Result := APPEXEC_ERR;
  DirW := UnicodeString(Dir);
  if DirW = '' then
    PDir := nil
  else
    PDir := PWideChar(DirW);

  FillChar(SUInfo, SizeOf(SUInfo), #0);
  with SUInfo do
  begin
    cb := SizeOf(SUInfo);
    dwFlags := STARTF_USESHOWWINDOW;
    wShowWindow := Show;
  end;

  // a file name has no '"': a quoted name is taken without its quotes
  P := Trim(Prg);
  if (Length(P) >= 2) and (P[1] = '"') and (P[Length(P)] = '"') then
    P := Copy(P, 2, Length(P) - 2);
  Cmd := UnicodeString(Trim('"' + P + '" ' + Par)); // may be written to
  if CreateProcessW(nil, PWideChar(Cmd), nil, nil, False,
    CREATE_NEW_CONSOLE or NORMAL_PRIORITY_CLASS, nil,
    PDir, SUInfo, ProcInfo) then
  begin
    if Wait then
    begin
      WaitForSingleObject(ProcInfo.hProcess, INFINITE);
      GetExitCodeProcess(ProcInfo.hProcess, Result);
    end
    else
      Result := 0;
    CloseHandle(ProcInfo.hProcess);
    CloseHandle(ProcInfo.hThread);
  end;
end;

function AppExec(const Prg, Par, Dir: string; const Show: Integer;
  var Output: string): Cardinal; overload;
begin
  PermitProgram(Prg, Par, Dir);
  try
    Result := ExecConsoleApp(Prg, Par, PCharOrNil(Dir), Output);
  except
    Result := APPEXEC_ERR;
    Output := '';
  end;
end;

function ShellOpen(const AFile: string; const AParams: string; const AVerb: string): Boolean;
begin
  PermitProgram(AFile, AParams);
  Result := ShellExecuteW(0, PWideChar(UnicodeString(AVerb)), PWideChar(UnicodeString(AFile)),
    PWideChar(UnicodeString(AParams)), PWideChar(UnicodeString(ExtractFilePath(AFile))),
    SW_SHOWNORMAL) > 32;
end;

procedure ShowInExplorer(const AFile: string);
begin
  ShellOpen(WindowsDir + 'explorer.exe', '/select,"' + AFile + '"');
end;

function Calculator(var Val: int64): boolean;
begin
  with TdlgCalc.Create(Application) do
  try
    LoadValue := Val;
    Result := ShowModal = mrOK;
    if Result then
    try
      Val := Value;
    except
    end;
  finally
    Free;
  end;
end;


procedure BatchLog(const Kind, Msg: string; const IsError: boolean);
var
  f: TFileStream;
  s, LogFile: string;
begin
  if SCRIPT_LOG <> '' then
    LogFile := SCRIPT_LOG
  else
    LogFile := DEF_BATCHLOG;
  if LogFile = '' then
    Exit;
  if IsError then
    ExitCode := 1;
  // the batch log is the output of the run; the central log gets a copy of
  // what it does not have
  s := Kind + ': ' + StringReplace(StringReplace(Msg, #13#10, ' ', [rfReplaceAll]),
    #10, ' ', [rfReplaceAll]);
  if IsError and not LogKnows(ExceptObject) then
    Log(llWarn, 'Batch', s)
  else if not IsError then
    Log(llInfo, 'Batch', s);
  // an AI reads tables better with their lines; the blanks keep a line of the text from looking like a message
  if SCRIPT_LOG <> '' then
    s := Kind + ': ' + StringReplace(StringReplace(TrimRight(Msg), #13#10, #10, [rfReplaceAll]),
      #10, #13#10'  ', [rfReplaceAll]);
  s := s + #13#10;
  try
    if FileExists(LogFile) then
    begin
      f := TOwnFileStream.Create(LogFile, fmOpenReadWrite or fmShareDenyWrite);
      f.Seek(0, soEnd);
    end
    else
      f := TOwnFileStream.Create(LogFile, fmCreate);
    try
      f.WriteBuffer(s[1], Length(s));
    finally
      f.Free;
    end;
  except
    // a log that cannot be written must not show a dialog either
  end;
end;

function NoDialogs: Boolean;
begin
  Result := (DEF_BATCHLOG <> '') or (SCRIPT_LOG <> '');
end;

function ScriptNoDialog(const What: string): Boolean;
var
  s: string;
begin
  Result := NoDialogs;
  if Result then
  begin
    s := What;
    if SCRIPT_DIALOG_CMD <> '' then
      s := s + ' (' + SCRIPT_DIALOG_CMD + ')';
    BatchLog('DIALOG', s + ': answered with Cancel (no dialogs in AI ' +
      'scripts and /BATCH; pass the value as a parameter)', False);
  end;
end;

function BatchMessageBox(const Text: string; Flags: Cardinal): Integer;
begin
  BatchLog('MSGBOX', Text, (Flags and MB_ICONMASK) = MB_ICONHAND);
  case Flags and MB_TYPEMASK of
    MB_OKCANCEL, MB_RETRYCANCEL, MB_YESNOCANCEL, MB_CANCELTRYCONTINUE:
      Result := IDCANCEL;
    MB_ABORTRETRYIGNORE:
      Result := IDABORT;
    MB_YESNO:
      Result := IDNO;
  else
    Result := IDOK;
  end;
end;

procedure InitStuff;
var
  i: integer;
begin
  for i := 1 to ParamCount - 1 do
    if SameText(ParamStr(i), '/BATCH') then
      DEF_BATCHLOG := ExpandFileName(ParamStr(i + 1));
  RunNoUser := DEF_BATCHLOG <> '';
  // batch mode works without a visible window
  if DEF_BATCHLOG <> '' then
    Application.ShowMainForm := False;
  DEF_FORCENOSETTINGS := IN_UNIT_TESTS or FindCmdlineSwitch('NOSETTINGS', ['/'], True);
  SetLastError(ERROR_SUCCESS);
  Application.Title := STR_APPTITLE;
end;


function DoMsgDlg(const AType: TMsgDlgType; const Msg: string; const HelpIdx:
  Integer; const DefaultBtn: TMsgDlgBtn;
  const AOnlyForUser: boolean = False): Integer; forward;

function MsgDlg(const AType: TMsgDlgType; const Msg: string; const HelpIdx:
  Integer): Integer;
begin
  Result := DoMsgDlg(AType, Msg, HelpIdx, mbOK);
end;

function MsgDlg(const AType: TMsgDlgType; const Msg: string; const HelpIdx:
  Integer; const DefaultBtn: TMsgDlgBtn): Integer;
begin
  Result := DoMsgDlg(AType, Msg, HelpIdx, DefaultBtn);
end;

// a question an ai tool is told nothing about
function AskUser(const Msg: string): Boolean;
begin
  Result := DoMsgDlg(mdWarningYN, Msg, 0, mbNo, True) = mrYes;
end;

function DoMsgDlg(const AType: TMsgDlgType; const Msg: string; const HelpIdx:
  Integer; const DefaultBtn: TMsgDlgBtn;
  const AOnlyForUser: boolean): Integer;

const
  _Types: array[TMsgDlgType] of Dialogs.TMsgDlgType = (
    mtInformation, mtError, mtWarning, mtWarning, mtWarning, mtConfirmation,
    mtConfirmation, mtConfirmation, mtInformation
    );

  _Kinds: array[TMsgDlgType] of Dialogs.TMsgDlgButtons = (
    [mbOK],
    [mbOK],
    [mbYes, mbNo],
    [mbYes, mbNo, mbCancel],
    [mbOK, mbCancel],
    [mbYes, mbNo],
    [mbYes, mbNo, mbCancel],
    [mbYes, mbNo, mbYesToAll],
    [mbOK]
    );

  _Beep: array[TMsgDlgType] of Integer = (
    MB_ICONINFORMATION,
    MB_ICONERROR,
    MB_ICONWARNING,
    MB_ICONWARNING,
    MB_ICONWARNING,
    MB_ICONQUESTION,
    MB_ICONQUESTION,
    MB_ICONQUESTION,
    MB_ICONINFORMATION
    );

var
  _Buttons: Dialogs.TMsgDlgButtons;
  _Dialog: TForm;
begin
  _Buttons := _Kinds[AType];
  if (DEF_BATCHLOG <> '') or ((SCRIPT_LOG <> '') and (_Buttons = [mbOK])) then
  begin
    BatchLog(UpperCase(Copy(GetEnumName(TypeInfo(TMsgDlgType), Ord(AType)), 3, MaxInt)),
      Msg, AType = mdError);
    if mbNo in _Buttons then
      Result := mrNo
    else if mbCancel in _Buttons then
      Result := mrCancel
    else
      Result := mrOk;
    Exit;
  end;
  if HelpIdx <> 0 then
    Include(_Buttons, mbHelp);
  _Dialog := CreateMessageDialog(Msg, _Types[AType], _Buttons, DefaultBtn);
  // the message dialogs of uVclDialogs are TTHSimpleDialog
  with TTHSimpleDialog(_Dialog) do
  try
    Position := poMainFormCenter;
    HelpContext := HelpIdx;
    OnlyForUser := AOnlyForUser;
    if AType = mdAbout then
      ShowAppIcon;
    MessageBeep(_Beep[AType]);
    Result := ShowModal;
  finally
    Free;
  end;
end;


function CheckTokenMembership(TokenHandle: THandle; SidToCheck: PSID;
  var IsMember: BOOL): BOOL; stdcall; external 'advapi32.dll';

// the user is an administrator, and the program runs with these rights
procedure _IsAdmin;
const
  SECURITY_NT_AUTHORITY: TSIDIdentifierAuthority = (Value: (0, 0, 0, 0, 0, 5));
  SECURITY_BUILTIN_DOMAIN_RID = $00000020;
  DOMAIN_ALIAS_RID_ADMINS = $00000220;
var
  Sid: PSID;
  IsMember: BOOL;
begin
  IsAdmin := False;
  if not AllocateAndInitializeSid(SECURITY_NT_AUTHORITY, 2, SECURITY_BUILTIN_DOMAIN_RID,
    DOMAIN_ALIAS_RID_ADMINS, 0, 0, 0, 0, 0, 0, Sid) then
    Exit;
  try
    IsMember := False;
    IsAdmin := CheckTokenMembership(0, Sid, IsMember) and IsMember;
  finally
    FreeSid(Sid);
  end;
end;

// application.helpjump wrapper

procedure Help_Jump(const Topic: string);
begin
  ShowHelpKeyword(Topic); // own html help instead of the vcl help viewer
end;

function CheckAnswer(const s: string; const Words: array of string): string;
var
  i: integer;
  All: string;
begin
  if s = '' then
    Exit('');
  All := '';
  for i := 0 to High(Words) do
  begin
    if SameText(s, Words[i]) then
      Exit(Words[i]);
    if i > 0 then
      All := All + ', ';
    All := All + Words[i];
  end;
  raise Exception.CreateFmt(STR_ERR_ANSWER, [s, All]);
end;

function MyTryStrToBool(const s: string; var b: boolean): boolean;
var
  i: integer;
begin
  try
    i := CheckRadixToInt(s);
    Result := True;
    b := i <> 0;
  except
    Result := TryStrToBool(S, b);
  end;
end;

// show a textbox message

procedure ShowTextBox(const Msg, Title: string);
begin
  TextBox(Msg, Title);
end;

// show an input box

function TextInputQuery(const ACaption, APrompt: string; var AText: string):
  boolean;
begin
  // keep this check first: the unit tests call this function under
  // SCRIPT_LOG and rely on it never opening a window there
  if ScriptNoDialog(ACaption + ' - ' + APrompt) then
    Exit(False);
  Result := InputQuery(ACaption, APrompt, AText);
end;

type
  TCalcInputDialog = class(TTHInputDialog)
  private
    procedure InputChanged(Sender: TObject);
    procedure EnterPressed(Sender: TObject);
  end;

procedure TCalcInputDialog.InputChanged(Sender: TObject);
begin
  OkButton.Enabled := TCalcEditWithButton(Field).IsValidInput;
end;

procedure TCalcInputDialog.EnterPressed(Sender: TObject);
begin
  if OkButton.Enabled then
    OkButton.Click;
end;

// show an input box with a calculator field

function CalcInputQuery(const ACaption, APrompt, APrefices: string; var AText:
  string): boolean;
var
  Dialog: TCalcInputDialog;
  Edit: TCalcEditWithButton;
begin
  // keep this check before the form is created (see TextInputQuery)
  if ScriptNoDialog(ACaption + ' - ' + APrompt) then
    Exit(False);
  Edit := TCalcEditWithButton.Create(nil);
  Edit.Prefices := APrefices;
  Dialog := TCalcInputDialog.CreateInput(ACaption, APrompt, Edit);
  try
    Edit.OnChange := Dialog.InputChanged;
    Edit.OnEnterPress := Dialog.EnterPressed;
    // also right if the text does not change any more
    Dialog.OnShow := Dialog.InputChanged;
    Result := Dialog.Ask(AText);
  finally
    Dialog.Free;
  end;
end;

// get a file icon handle

function GetFileIconHandle(const strName: string; big: boolean=False;
  pType: PString=nil): HICON;
var
  recSFI: TSHFileInfoW;
  F: Integer;
  sy: HIMAGELIST;
const
  _Flags: array[boolean] of integer = (SHGFI_SMALLICON, SHGFI_LARGEICON);
begin
  Result := 0;
  if not FileExists(strName) then
    F := SHGFI_USEFILEATTRIBUTES
  else
    F := 0;
  if pType <> nil then
    F := F or SHGFI_TYPENAME;
  sy := SHGetFileInfoW(PWideChar(UnicodeString(strName)), FILE_ATTRIBUTE_NORMAL, recSFI,
    sizeof(recSFI),
    F or _Flags[big] or SHGFI_SYSICONINDEX);
  if sy <> 0 then
  begin
    Result := ImageList_GetIcon(sy, recSfi.iIcon, ILD_TRANSPARENT);
    if pType <> nil then
      pType^ := UTF8Encode(UnicodeString(recSFI.szTypeName));
  end;
end;

// get a file's size

function GetFileSize(const strName: string): int64;
begin
  Result := GateSize(strName);
end;

// check if a file or an alternate data stream
function FileOrADSExists(const FName: string): boolean;
begin
  Result := GateExists(FName);
end;

var
  // name of the editor properties filename
  DEF_SETTINGSDB: string = '';

const
  SETTINGS_FILE_NAME = 'settings.json';

function SettingsDir: string;
begin
  if DEF_SETTINGSDB = '' then
    Result := ''
  else
    Result := ExtractFilePath(DEF_SETTINGSDB);
end;

procedure LoadDefConfig;
begin
  DEF_SECTORS := LoadConfigInt(nil, 'DEF_SECTORS', 1);
  DEF_PROCESS_MEM_MAX := LoadConfigInt(nil, 'DEF_PROCESS_MEM_MAX', 1024) * Int64(1024*1024);
  if DEF_PROCESS_MEM_MAX < 1024*1024 then
    DEF_PROCESS_MEM_MAX := 1024 * 1024 * 1024;
  DEF_ALLOW_ADS_FILENAMES := LoadConfigBool(nil, 'DEF_ALLOW_ADS_FILENAMES', False);
  DEF_FORCENEWINST := LoadConfigBool(nil, 'DEF_FORCENEWINST', False);
  DEF_STORECUSTOMPROPS := LoadConfigBool(nil, 'DEF_STORECUSTOMPROPS', True);
  DEF_WATCHFILECHANGES := LoadConfigBool(nil, 'DEF_WATCHFILECHANGES', False);
end;

procedure SaveDefConfig;
begin
  SaveConfigInt(nil, 'DEF_SECTORS', DEF_SECTORS);
  SaveConfigInt(nil, 'DEF_ALLOW_ADS_FILENAMES', Integer(DEF_ALLOW_ADS_FILENAMES));
  SaveConfigInt(nil, 'DEF_PROCESS_MEM_MAX', DEF_PROCESS_MEM_MAX div (1024*1024));
  SaveConfigInt(nil, 'DEF_FORCENEWINST', Integer(DEF_FORCENEWINST));
  SaveConfigInt(nil, 'DEF_STORECUSTOMPROPS', Integer(DEF_STORECUSTOMPROPS));
  SaveConfigInt(nil, 'DEF_WATCHFILECHANGES', Integer(DEF_WATCHFILECHANGES));
end;

function Get_Percent(i, j: int64): int64;
begin
  // no total (e.g. a script showing progress for 0 bytes): no progress
  if j = 0 then
    Result := 0
  else
    Result := Round(i * 100 / j);
end;

function LowHigh64(const hi,lo: cardinal): int64;
begin
  Result := Int64((QWord(hi) shl 32) or lo);
end;




function Min64(const a1, a2: int64): int64;
begin
  if a1 < a2 then
    Result := a1
  else
    Result := a2;
end;

function IndexInteger(const Index: integer;
  const AValues: array of integer): Integer;
var
  I: Integer;
begin
  Result := -1;
  for I := Low(AValues) to High(AValues) do
    if Index = AValues[I] then
    begin
      Result := I;
      Break;
    end;
end;

function MatchIntegers(const Index: Integer; const A, B, C: array of integer):
  boolean;
begin
  Result := (IndexInteger(Index, A) > -1) or
    (IndexInteger(Index, B) > 1) or
    (IndexInteger(Index, C) > 1);
end;

procedure Process_Messages;
begin
  if not DontProcessMessages then
    Application.ProcessMessages;
end;

function MakeValidIdent(sIn: string): string;
const
  Alpha = ['A'..'Z', 'a'..'z', '_'];
  AlphaNumeric = Alpha + ['0'..'9'];
var
  i: integer;
begin
  Result := '';
  while (Length(sIn) > 0) and (not (sIn[1] in Alpha)) do Delete(sIn,1,1);
  if Length(sIn) > 0 then
    for i := 1 to Length(sIn) do
      if sIn[i] in AlphaNumeric then
        Result := Result+sIn[i];
end;


function Screen_WaitCursor: TCursor;
begin
  Result := Screen.Cursor;
  Screen.Cursor := crHourglass;
end;


function QuoteHTML(const sIn: widestring; LeaveBlanks: boolean = False): string;
var
  i: integer;
begin
  Result := '';
  for i := 1 to Length(sIn) do
    case sIn[i] of
      #34: Result := Result + '&quot;';
      #38: Result := Result + '&amp;';
      #60: Result := Result + '&lt;';
      #62: Result := Result + '&gt;';
      #160: Result := Result + '&nbsp;';
      #$00A1: Result := Result + '&iexcl;';
      #$00A2: Result := Result + '&cent;';
      #$00A3: Result := Result + '&pound;';
      #$00A4: Result := Result + '&curren;';
      #$00A5: Result := Result + '&yen;';
      #$00A6: Result := Result + '&brvbar;';
      #$00A7: Result := Result + '&sect;';
      #$00A8: Result := Result + '&uml;';
      #$00A9: Result := Result + '&copy;';
      #$00AA: Result := Result + '&ordf;';
      #$00AB: Result := Result + '&laquo;';
      #$00AC: Result := Result + '&not;';
      #$00AD: Result := Result + '&shy;';
      #$00AE: Result := Result + '&reg;';
      #$00AF: Result := Result + '&macr;';
      #$00B0: Result := Result + '&deg;';
      #$00B1: Result := Result + '&plusmn;';
      #$00B2: Result := Result + '&sup2;';
      #$00B3: Result := Result + '&sup3;';
      #$00B4: Result := Result + '&acute;';
      #$00B5: Result := Result + '&micro;';
      #$00B6: Result := Result + '&para;';
      #$00B7: Result := Result + '&middot;';
      #$00B8: Result := Result + '&cedil;';
      #$00B9: Result := Result + '&sup1;';
      #$00BA: Result := Result + '&ordm;';
      #$00BB: Result := Result + '&raquo;';
      #$00BC: Result := Result + '&frac14;';
      #$00BD: Result := Result + '&frac12;';
      #$00BE: Result := Result + '&frac34;';
      #$00BF: Result := Result + '&iquest;';
      #$00C0: Result := Result + '&Agrave;';
      #$00C1: Result := Result + '&Aacute;';
      #$00C2: Result := Result + '&Acirc;';
      #$00C3: Result := Result + '&Atilde;';
      #$00C4: Result := Result + '&Auml;';
      #$00C5: Result := Result + '&Aring;';
      #$00C6: Result := Result + '&AElig;';
      #$00C7: Result := Result + '&Ccedil;';
      #$00C8: Result := Result + '&Egrave;';
      #$00C9: Result := Result + '&Eacute;';
      #$00CA: Result := Result + '&Ecirc;';
      #$00CB: Result := Result + '&Euml;';
      #$00CC: Result := Result + '&Igrave;';
      #$00CD: Result := Result + '&Iacute;';
      #$00CE: Result := Result + '&Icirc;';
      #$00CF: Result := Result + '&Iuml;';
      #$00D0: Result := Result + '&ETH;';
      #$00D1: Result := Result + '&Ntilde;';
      #$00D2: Result := Result + '&Ograve;';
      #$00D3: Result := Result + '&Oacute;';
      #$00D4: Result := Result + '&Ocirc;';
      #$00D5: Result := Result + '&Otilde;';
      #$00D6: Result := Result + '&Ouml;';
      #$00D7: Result := Result + '&times;';
      #$00D8: Result := Result + '&Oslash;';
      #$00D9: Result := Result + '&Ugrave;';
      #$00DA: Result := Result + '&Uacute;';
      #$00DB: Result := Result + '&Ucirc;';
      #$00DC: Result := Result + '&Uuml;';
      #$00DD: Result := Result + '&Yacute;';
      #$00DE: Result := Result + '&THORN;';
      #$00DF: Result := Result + '&szlig;';
      #$00E0: Result := Result + '&agrave;';
      #$00E1: Result := Result + '&aacute;';
      #$00E2: Result := Result + '&acirc;';
      #$00E3: Result := Result + '&atilde;';
      #$00E4: Result := Result + '&auml;';
      #$00E5: Result := Result + '&aring;';
      #$00E6: Result := Result + '&aelig;';
      #$00E7: Result := Result + '&ccedil;';
      #$00E8: Result := Result + '&egrave;';
      #$00E9: Result := Result + '&eacute;';
      #$00EA: Result := Result + '&ecirc;';
      #$00EB: Result := Result + '&euml;';
      #$00EC: Result := Result + '&igrave;';
      #$00ED: Result := Result + '&iacute;';
      #$00EE: Result := Result + '&icirc;';
      #$00EF: Result := Result + '&iuml;';
      #$00F0: Result := Result + '&eth;';
      #$00F1: Result := Result + '&ntilde;';
      #$00F2: Result := Result + '&ograve;';
      #$00F3: Result := Result + '&oacute;';
      #$00F4: Result := Result + '&ocirc;';
      #$00F5: Result := Result + '&otilde;';
      #$00F6: Result := Result + '&ouml;';
      #$00F7: Result := Result + '&divide;';
      #$00F8: Result := Result + '&oslash;';
      #$00F9: Result := Result + '&ugrave;';
      #$00FA: Result := Result + '&uacute;';
      #$00FB: Result := Result + '&ucirc;';
      #$00FC: Result := Result + '&uuml;';
      #$00FD: Result := Result + '&yacute;';
      #$00FE: Result := Result + '&thorn;';
      #$00FF: Result := Result + '&yuml;';
      #$0152: Result := Result + '&OElig;';
      #$0153: Result := Result + '&oelig;';
      #$0160: Result := Result + '&Scaron;';
      #$0161: Result := Result + '&scaron;';
      #$0178: Result := Result + '&Yuml;';
      #$0192: Result := Result + '&fnof;';
      #$02C6: Result := Result + '&circ;';
      #$02DC: Result := Result + '&tilde;';
      #$0391: Result := Result + '&Alpha;';
      #$0392: Result := Result + '&Beta;';
      #$0393: Result := Result + '&Gamma;';
      #$0394: Result := Result + '&Delta;';
      #$0395: Result := Result + '&Epsilon;';
      #$0396: Result := Result + '&Zeta;';
      #$0397: Result := Result + '&Eta;';
      #$0398: Result := Result + '&Theta;';
      #$0399: Result := Result + '&Iota;';
      #$039A: Result := Result + '&Kappa;';
      #$039B: Result := Result + '&Lambda;';
      #$039C: Result := Result + '&Mu;';
      #$039D: Result := Result + '&Nu;';
      #$039E: Result := Result + '&Xi;';
      #$039F: Result := Result + '&Omicron;';
      #$03A0: Result := Result + '&Pi;';
      #$03A1: Result := Result + '&Rho;';
      #$03A3: Result := Result + '&Sigma;';
      #$03A4: Result := Result + '&Tau;';
      #$03A5: Result := Result + '&Upsilon;';
      #$03A6: Result := Result + '&Phi;';
      #$03A7: Result := Result + '&Chi;';
      #$03A8: Result := Result + '&Psi;';
      #$03A9: Result := Result + '&Omega;';
      #$03B1: Result := Result + '&alpha;';
      #$03B2: Result := Result + '&beta;';
      #$03B3: Result := Result + '&gamma;';
      #$03B4: Result := Result + '&delta;';
      #$03B5: Result := Result + '&epsilon;';
      #$03B6: Result := Result + '&zeta;';
      #$03B7: Result := Result + '&eta;';
      #$03B8: Result := Result + '&theta;';
      #$03B9: Result := Result + '&iota;';
      #$03BA: Result := Result + '&kappa;';
      #$03BB: Result := Result + '&lambda;';
      #$03BC: Result := Result + '&mu;';
      #$03BD: Result := Result + '&nu;';
      #$03BE: Result := Result + '&xi;';
      #$03BF: Result := Result + '&omicron;';
      #$03C0: Result := Result + '&pi;';
      #$03C1: Result := Result + '&rho;';
      #$03C2: Result := Result + '&sigmaf;';
      #$03C3: Result := Result + '&sigma;';
      #$03C4: Result := Result + '&tau;';
      #$03C5: Result := Result + '&upsilon;';
      #$03C6: Result := Result + '&phi;';
      #$03C7: Result := Result + '&chi;';
      #$03C8: Result := Result + '&psi;';
      #$03C9: Result := Result + '&omega;';
      #$03D1: Result := Result + '&thetasym;';
      #$03D2: Result := Result + '&upsih;';
      #$03D6: Result := Result + '&piv;';
      #$2002: Result := Result + '&ensp;';
      #$2003: Result := Result + '&emsp;';
      #$2009: Result := Result + '&thinsp;';
      #$200C: Result := Result + '&zwnj;';
      #$200D: Result := Result + '&zwj;';
      #$200E: Result := Result + '&lrm;';
      #$200F: Result := Result + '&rlm;';
      #$2013: Result := Result + '&ndash;';
      #$2014: Result := Result + '&mdash;';
      #$2018: Result := Result + '&lsquo;';
      #$2019: Result := Result + '&rsquo;';
      #$201A: Result := Result + '&sbquo;';
      #$201C: Result := Result + '&ldquo;';
      #$201D: Result := Result + '&rdquo;';
      #$201E: Result := Result + '&bdquo;';
      #$2020: Result := Result + '&dagger;';
      #$2021: Result := Result + '&Dagger;';
      #$2022: Result := Result + '&bull;';
      #$2026: Result := Result + '&hellip;';
      #$2030: Result := Result + '&permil;';
      #$2032: Result := Result + '&prime;';
      #$2033: Result := Result + '&Prime;';
      #$2039: Result := Result + '&lsaquo;';
      #$203A: Result := Result + '&rsaquo;';
      #$203E: Result := Result + '&oline;';
      #$2044: Result := Result + '&frasl;';
      #$20AC: Result := Result + '&euro;';
      #$2111: Result := Result + '&image;';
      #$2118: Result := Result + '&weierp;';
      #$211C: Result := Result + '&real;';
      #$2122: Result := Result + '&trade;';
      #$2135: Result := Result + '&alefsym;';
      #$2190: Result := Result + '&larr;';
      #$2191: Result := Result + '&uarr;';
      #$2192: Result := Result + '&rarr;';
      #$2193: Result := Result + '&darr;';
      #$2194: Result := Result + '&harr;';
      #$21B5: Result := Result + '&crarr;';
      #$21D0: Result := Result + '&lArr;';
      #$21D1: Result := Result + '&uArr;';
      #$21D2: Result := Result + '&rArr;';
      #$21D3: Result := Result + '&dArr;';
      #$21D4: Result := Result + '&hArr;';
      #$2200: Result := Result + '&forall;';
      #$2202: Result := Result + '&part;';
      #$2203: Result := Result + '&exist;';
      #$2205: Result := Result + '&empty;';
      #$2207: Result := Result + '&nabla;';
      #$2208: Result := Result + '&isin;';
      #$2209: Result := Result + '&notin;';
      #$220B: Result := Result + '&ni;';
      #$220F: Result := Result + '&prod;';
      #$2211: Result := Result + '&sum;';
      #$2212: Result := Result + '&minus;';
      #$2217: Result := Result + '&lowast;';
      #$221A: Result := Result + '&radic;';
      #$221D: Result := Result + '&prop;';
      #$221E: Result := Result + '&infin;';
      #$2220: Result := Result + '&ang;';
      #$2227: Result := Result + '&and;';
      #$2228: Result := Result + '&or;';
      #$2229: Result := Result + '&cap;';
      #$222A: Result := Result + '&cup;';
      #$222B: Result := Result + '&int;';
      #$2234: Result := Result + '&there4;';
      #$223C: Result := Result + '&sim;';
      #$2245: Result := Result + '&cong;';
      #$2248: Result := Result + '&asymp;';
      #$2260: Result := Result + '&ne;';
      #$2261: Result := Result + '&equiv;';
      #$2264: Result := Result + '&le;';
      #$2265: Result := Result + '&ge;';
      #$2282: Result := Result + '&sub;';
      #$2283: Result := Result + '&sup;';
      #$2284: Result := Result + '&nsub;';
      #$2286: Result := Result + '&sube;';
      #$2287: Result := Result + '&supe;';
      #$2295: Result := Result + '&oplus;';
      #$2297: Result := Result + '&otimes;';
      #$22A5: Result := Result + '&perp;';
      #$22C5: Result := Result + '&sdot;';
      #$2308: Result := Result + '&lceil;';
      #$2309: Result := Result + '&rceil;';
      #$230A: Result := Result + '&lfloor;';
      #$230B: Result := Result + '&rfloor;';
      #$2329: Result := Result + '&lang;';
      #$232A: Result := Result + '&rang;';
      #$25CA: Result := Result + '&loz;';
      #$2660: Result := Result + '&spades;';
      #$2663: Result := Result + '&clubs;';
      #$2665: Result := Result + '&hearts;';
      #$2666: Result := Result + '&diams;';

      '!', '#'..'%', '('..';', '?'..'~': Result := Result + AnsiChar(sIn[i])
    else
      if sIn[i] = #32 then
      begin
        if LeaveBlanks then
          Result := Result + ' '
        else
          Result := Result + '&nbsp;';
      end
      else
        Result := Result + '&#' + IntToStr(Ord(sIn[i])) + ';';
    end;
end;


function ResolveCharset(Editor: TCustomTHHexEditor; Charset: TTHCharset): TTHCharset;
begin
  if Charset <> nil then
    Result := Charset
  else if Editor <> nil then
    Result := Editor.Charset
  else
    Result := csAnsi;
end;

function Prepare_FindWildcard(Editor: TCustomTHHexEditor; const Wildcard: string;
  IgnoreCase: Boolean; Charset: TTHCharset): Char;
var
  IsText: Boolean;
begin
  Charset := ResolveCharset(Editor, Charset);
  IsText := (Length(Wildcard) > 1) and (Wildcard[1] = '''');
  // one byte
  if Charset.Wide or (Charset.MultiByte and IsText) then
    Charset := csAnsi;
  // in lower case like the data to find
  if IsText then
    Result := (FindReplaceBytes(Copy(Wildcard, 2, MaxInt), IgnoreCase, True, Charset) + #0)[1]
  else
    Result := FindReplaceBytes(Char(StrToIntDef('$' + Wildcard, 0)), IgnoreCase, False, Charset)[1];
end;

function Prepare_FindReplaceData(Editor: TCustomTHHexEditor;
  StrData: string; const IgnoreCase, IsText: boolean;
  Charset: TTHCharset;
  SetTables: Boolean): string;
var
  ft, ftI: TTHFindTable;
  Wide: TTHFindWide;
begin
  // an empty search leaves the tables of the editor as they are
  if StrData = '' then
    Exit('');
  Charset := ResolveCharset(Editor, Charset);
  Result := FindReplaceBytes(StrData, IgnoreCase, IsText, Charset);
  // the tables of the character set replace those of the editor
  if SetTables then
  begin
    MakeFindTables(Charset, ft, ftI);
    Wide := fwNone;
    if IsText then
      Wide := FindWideOf(Charset);
    Editor.SetFindTables(ft, ftI, Wide);
  end;
end;

procedure GetPositionAndType64(S: string; var iPos: int64;
  var pt: TPositionType);
begin
  if s = '' then
  begin
    pt := ptPlus;
    iPos := 0;
  end
  else
  begin
    case s[1] of
      '+':
        begin
          pt := ptPlus;
          Delete(s, 1, 1);
        end;
      '-':
        begin
          pt := ptMinus;
          Delete(s, 1, 1);
        end;
      '>':
        begin
          pt := ptFromEnd;
          Delete(s, 1, 1);
        end;
    else
      pt := ptAbsolute;
    end;
    iPos := CheckRadixToInt64(s);
  end;
end;

function FilePosition(const S: string; Size: Int64): Int64;
var
  Kind: TPositionType;
begin
  GetPositionAndType64(S, Result, Kind);
  if Kind = ptFromEnd then
    Result := Size - Result;
  if (Result < 0) or (Kind = ptMinus) then
    raise Exception.CreateFmt(STR_ERR_FILEPOSITION, [S, Size]);
end;

procedure FilePart(const AStart, AEnd: string; Size: Int64; out Start, Count: Int64);
var
  Kind: TPositionType;
begin
  Start := FilePosition(AStart, Size);
  GetPositionAndType64(AEnd, Count, Kind);
  case Kind of
    ptFromEnd: Count := Size - Count - Start;
    ptAbsolute: Count := Count - Start + 1;
  end;
  if (Kind = ptMinus) or (Count < 1) or (Count > Size - Start) then
    raise Exception.CreateFmt(STR_ERR_FILEPART, [AStart, AEnd, Size]);
end;



function Random64: int64;
var
  A: array [0..3] of word;
  i64: int64 absolute A;
  B: byte;
begin
  for B := 0 to 3 do A[B] := Random(65536);
  Result := i64;
end;

const
  CHUNK_SIZE = 1024 * 1024 * 4; // 4 mb

function ReadDiskSectors(var Buffer; const sDevice: string; const Position,
  Count: int64; OnProgress: TCancelProgressEvent; IsFile: boolean): Int64;

  function ChunkReadFile(hFile: THandle; var Buffer; NumtoRead: Int64;
    var NumRead: Int64): boolean;
  var
    p: pointer;
    n, nErr: Cardinal;
    nr: Int64;
    b: boolean;
  begin
    p := @Buffer;
    Result := False;
    n := 0;
    NumRead := 0;
    nr := NumToRead;
    try
      while NumToRead > CHUNK_SIZE do
      begin
        if not ReadFile(hFile, P^, CHUNK_SIZE, n, nil) then
          Exit;
        Inc(NumRead, n);
        Dec(NumToRead, CHUNK_SIZE);
        p := Pointer(PtrUInt(p) + CHUNK_SIZE);
        if n <> CHUNK_SIZE then
        begin
          // end of the image or medium: a short read, not an error
          Result := True;
          Exit;
        end;
        if Assigned(OnProgress) then
        begin
          b := False;
          OnProgress(nil, Round((NumRead / nr) * 100), b);
          if b then
            Abort;
        end;
      end;
      if NumToRead > 0 then
      begin
        Result := ReadFile(hFile, P^, NumToRead, n, nil);
        if Result then
          Inc(NumRead, n);
      end
      else
        Result := True;
    finally
      nErr := GetLastError;
      if Assigned(OnProgress) then
      begin
        b := False;
        OnProgress(nil, 100, b);
      end;
      SetLastError(nErr);
    end;
  end;

var
  E: Cardinal;
  h: THandle;
  Done: Int64;
begin
  PermitSectors(sDevice, IsFile, False);
  Result := 0;
  E := SetErrorMode(SEM_FAILCRITICALERRORS);
  try
    h := CreateFileW(PWideChar(UnicodeString(sDevice)), GENERIC_READ, FILE_SHARE_READ or
      FILE_SHARE_WRITE, nil,
      OPEN_EXISTING, 0, 0);
    if h <> INVALID_HANDLE_VALUE then
    try
      if not SetFilePointerEx(h, Position, nil, FILE_BEGIN) then
        RaiseLastOSError;
      if not ChunkReadFile(h, Buffer, Count, Done) then
        RaiseLastOSError;  // ReadFile failed: its code is valid
      Result := Done;
      // a successful ReadFile need not reset the last error, so it is not asked here
      if Done < Count then
      begin
        if Done = 0 then
        begin
          // nothing behind Position: a defined code, not whatever was left before
          SetLastError(ERROR_HANDLE_EOF);
          RaiseLastOSError;
        end;
        // the end of the image or medium: what is there, zeros behind it
        ZeroMemory(@(PByteArray(@Buffer)[Done]), Count - Done);
      end;
    finally
      CloseHandle(h);
    end
    else
      RaiseLastOSError;
  finally
    SetErrorMode(E);
  end;
end;

type
  TDiskExtent = record
    Disk: DWORD;
    Start, Size: Int64;
  end;
  TDiskExtents = array of TDiskExtent;

  { locks the volumes and unmounts them. a locked but still mounted volume would
    let raw writes into its file system through, and the cache of the file system
    may write over them later. freed: windows mounts them again }
  TVolumeLocks = class
  private
    FHandles: array of THandle;
    function Lock(AVolume: THandle): Boolean;
  public
    // ADevice: the handle that is written to. raises if a volume is in use
    constructor Create(const AVolumes: TMountedVolumes; ADevice: THandle);
    destructor Destroy; override;
  end;

const
  FSCTL_LOCK_VOLUME = $90018;
  FSCTL_DISMOUNT_VOLUME = $90020;
  IOCTL_VOLUME_GET_VOLUME_DISK_EXTENTS = $560000;
  IOCTL_STORAGE_GET_DEVICE_NUMBER = $2D1080;
  IOCTL_DISK_IS_WRITABLE = $70024;
  FILE_DEVICE_DISK = 7;

constructor TVolumeLocks.Create(const AVolumes: TMountedVolumes; ADevice: THandle);
var
  i: Integer;
  h: THandle;
  All: array of THandle;
  n: DWORD;

  procedure InUse;
  begin
    raise Exception.CreateFmt(STR_VOLUME_LOCKED, [AVolumes[i].Title, SysErrorMessage(GetLastError)]);
  end;

begin
  SetLength(All, Length(AVolumes));
  // first all locks: if one fails nothing has happened to the others
  for i := 0 to High(AVolumes) do
  begin
    // a volume is written with the handle that has the lock
    h := ADevice;
    if not AVolumes[i].IsDevice then
    begin
      h := CreateFileW(PWideChar(UnicodeString(AVolumes[i].Name)), GENERIC_READ or GENERIC_WRITE,
        FILE_SHARE_READ or FILE_SHARE_WRITE, nil, OPEN_EXISTING, 0, 0);
      if h = INVALID_HANDLE_VALUE then
        InUse;
      SetLength(FHandles, Length(FHandles) + 1);
      FHandles[High(FHandles)] := h;
    end;
    All[i] := h;
    if not Lock(h) then
      InUse;
  end;
  for i := 0 to High(AVolumes) do
    if not DeviceIoControl(All[i], FSCTL_DISMOUNT_VOLUME, nil, 0, nil, 0, n, nil) then
      InUse;
end;

function TVolumeLocks.Lock(AVolume: THandle): Boolean;
var
  i: Integer;
  n: DWORD;
begin
  // others (virus scanner, indexer) often have a file open for a moment
  for i := 1 to 10 do
  begin
    Result := DeviceIoControl(AVolume, FSCTL_LOCK_VOLUME, nil, 0, nil, 0, n, nil);
    if Result or (GetLastError <> ERROR_ACCESS_DENIED) then
      Exit;
    if i < 10 then
    begin
      Sleep(100);
      SetLastError(ERROR_ACCESS_DENIED);
    end;
  end;
end;

destructor TVolumeLocks.Destroy;
var
  h: THandle;
begin
  for h in FHandles do
    CloseHandle(h);
  inherited;
end;

function WriteHitsVolume(const Position, Count, AStart, ASize: Int64): Boolean;
const
  // windows lets these be written also while the volume is mounted
  BOOT_AREA = 8192;
begin
  Result := (Position < AStart + ASize) and (Position + Count > AStart) and
    not ((Position >= AStart) and (Position + Count <= AStart + BOOT_AREA));
end;

// where a volume lies; nil if AVolume is none
function VolumeExtents(AVolume: THandle): TDiskExtents;
var
  Buf: array of Int64;
  n, i: DWORD;
  P: PByte;
begin
  Result := nil;
  SetLength(Buf, 1024);
  if not DeviceIoControl(AVolume, IOCTL_VOLUME_GET_VOLUME_DISK_EXTENTS, nil, 0, @Buf[0],
    Length(Buf) * SizeOf(Int64), n, nil) then
    Exit;
  // the number, then for each: the disk, the start and the size, 8 bytes apart
  SetLength(Result, PDWORD(@Buf[0])^);
  P := @Buf[1];
  for i := 1 to Length(Result) do
  begin
    Result[i - 1].Disk := PDWORD(P)^;
    Result[i - 1].Start := PInt64(P + 8)^;
    Result[i - 1].Size := PInt64(P + 16)^;
    Inc(P, 24);
  end;
end;

// ARoot: with a backslash at the end. False if no file system is mounted
function VolumeTitle(const ARoot: UnicodeString; out ATitle: string): Boolean;
var
  Lbl: array[0..MAX_PATH] of WideChar;
  Paths: array[0..1023] of WideChar;
  a, b, n: DWORD;
begin
  FillChar(Lbl, SizeOf(Lbl), 0);
  Result := GetVolumeInformationW(PWideChar(ARoot), Lbl, MAX_PATH, nil, a, b, nil, 0);
  if not Result then
    Exit;
  FillChar(Paths, SizeOf(Paths), 0);
  if not GetVolumePathNamesForVolumeNameW(PWideChar(ARoot), Paths, Length(Paths), n) or
    (Paths[0] = #0) then
    ATitle := STR_VOLUME_NO_LETTER
  else
    ATitle := ExcludeTrailingPathDelimiter(UTF8Encode(UnicodeString(PWideChar(@Paths[0]))));
  if Lbl[0] <> #0 then
    ATitle := ATitle + ' (' + UTF8Encode(UnicodeString(PWideChar(@Lbl[0]))) + ')';
end;

function MountedVolumesAt(ADevice: THandle; const Position, Count: Int64): TMountedVolumes;
var
  Num: packed record Kind, Disk, Partition: DWORD; end;
  Own, Ext: TDiskExtents;
  Root: array[0..MAX_PATH] of WideChar;
  Name, Title: string;
  Search, h: THandle;
  n: DWORD;
  i: Integer;
  Hit, IsDevice: Boolean;
begin
  Result := nil;
  Own := VolumeExtents(ADevice);
  Num.Kind := 0;
  if (Own = nil) and not (DeviceIoControl(ADevice, IOCTL_STORAGE_GET_DEVICE_NUMBER, nil, 0,
    @Num, SizeOf(Num), n, nil) and (Num.Kind = FILE_DEVICE_DISK)) then
    Exit;
  Search := FindFirstVolumeW(Root, Length(Root));
  if Search = INVALID_HANDLE_VALUE then
    Exit;
  try
    repeat
      Name := ExcludeTrailingPathDelimiter(UTF8Encode(UnicodeString(PWideChar(@Root[0]))));
      h := CreateFileW(PWideChar(UnicodeString(Name)), 0, FILE_SHARE_READ or FILE_SHARE_WRITE,
        nil, OPEN_EXISTING, 0, 0);
      if h = INVALID_HANDLE_VALUE then
        Continue;
      try
        Ext := VolumeExtents(h);
      finally
        CloseHandle(h);
      end;
      if Ext = nil then
        Continue;
      Hit := False;
      IsDevice := (Own <> nil) and (Own[0].Disk = Ext[0].Disk) and (Own[0].Start = Ext[0].Start);
      if IsDevice then
        Hit := WriteHitsVolume(Position, Count, 0, High(Int64) div 2)
      else if Own = nil then
        for i := 0 to High(Ext) do
          Hit := Hit or (Ext[i].Disk = Num.Disk) and
            WriteHitsVolume(Position, Count, Ext[i].Start, Ext[i].Size);
      if Hit and VolumeTitle(Root, Title) then
      begin
        SetLength(Result, Length(Result) + 1);
        Result[High(Result)].Name := Name;
        Result[High(Result)].Title := Title;
        Result[High(Result)].IsDevice := IsDevice;
      end;
    until not FindNextVolumeW(Search, Root, Length(Root));
  finally
    FindVolumeClose(Search);
  end;
end;

function AskUnmount(const AText: string): Boolean;
begin
  Result := AskUser(AText);
end;

{ only the user can allow it, at the screen: raises for scripts and ai tools, and
  if the user does not want it }
procedure ConfirmUnmount(const AVolumes: TMountedVolumes);
var
  V: TMountedVolume;
  S: string;
begin
  S := '';
  for V in AVolumes do
    S := S + LineEnding + V.Title;
  Delete(S, 1, Length(LineEnding));
  if (CurrentActor.Kind <> akUser) or NoDialogs or
    not OnAskUnmount(Format(STR_VOLUME_ASK, [S])) then
    raise Exception.CreateFmt(STR_VOLUME_MOUNTED, [S]);
end;

function SectorsWritable(const ADevice: string; AIsFile: Boolean): Boolean;
var
  h: THandle;
  Mode, n, E: DWORD;
begin
  Mode := GENERIC_READ;
  if AIsFile then
    Mode := Mode or GENERIC_WRITE;
  E := SetErrorMode(SEM_FAILCRITICALERRORS);
  try
    // as WriteDiskSectors does it; a drive is only asked, opening it for
    // writing would disturb its volumes
    h := CreateFileW(PWideChar(UnicodeString(ADevice)), Mode, FILE_SHARE_READ or
      FILE_SHARE_WRITE, nil, OPEN_EXISTING, 0, 0);
    Result := h <> INVALID_HANDLE_VALUE;
    if Result then
    try
      n := 0;
      if not AIsFile then
        Result := DeviceIoControl(h, IOCTL_DISK_IS_WRITABLE, nil, 0, nil, 0, n, nil) or
          (GetLastError <> ERROR_WRITE_PROTECT);
    finally
      CloseHandle(h);
    end;
  finally
    SetErrorMode(E);
  end;
end;

function WriteDiskSectors(const Buffer; const sDevice: string; const Position,
  Count: int64; OnProgress: TCancelProgressEvent; IsFile: boolean): Int64;

  function ChunkWriteFile(hFile: THandle; const Buffer; NumtoWrite: Int64;
    var NumWritten: Int64): boolean;
  var
    p: pointer;
    n, nErr: Cardinal;
    nr: Int64;
    b: boolean;
  begin
    p := @Buffer;
    Result := False;
    n := 0;
    NumWritten := 0;
    nr := NumToWrite;
    try
      while NumToWrite > CHUNK_SIZE do
      begin
        if not WriteFile(hFile, P^, CHUNK_SIZE, n, nil) then
          Exit;
        Inc(NumWritten, n);
        Dec(NumToWrite, CHUNK_SIZE);
        p := Pointer(PtrUInt(p) + CHUNK_SIZE);
        if n <> CHUNK_SIZE then
        begin
          // WriteFile succeeded but wrote less: no OS code says why
          SetLastError(ERROR_WRITE_FAULT);
          Exit;
        end;
        if Assigned(OnProgress) then
        begin
          b := False;
          OnProgress(nil, Round((NumWritten / nr) * 100), b);
          // the sectors written so far cannot be taken back: say how far it got
          if b then
            raise Exception.CreateFmt(STR_ERR_DISK_WRITE_CANCELLED, [NumWritten, nr]);
        end;
      end;
      if NumToWrite > 0 then
      begin
        Result := WriteFile(hFile, P^, NumToWrite, n, nil);
        if Result then
          Inc(NumWritten, n);
      end
      else
        Result := True;
    finally
      nErr := GetLastError;
      if Assigned(OnProgress) then
      begin
        b := False;
        OnProgress(nil, 100, b);
      end;
      SetLastError(nErr);
    end;
  end;

var
  E: Cardinal;
  h: THandle;
  Done: Int64;
  Vols: TMountedVolumes;
  Locks: TVolumeLocks;
begin
  PermitSectors(sDevice, IsFile, True);
  Locks := nil;
  E := SetErrorMode(SEM_FAILCRITICALERRORS);
  Result := 0;
  try
    h := CreateFileW(PWideChar(UnicodeString(sDevice)), GENERIC_READ or GENERIC_WRITE,
      FILE_SHARE_READ or FILE_SHARE_WRITE, nil,
      OPEN_EXISTING, 0, 0);
    if h <> INVALID_HANDLE_VALUE then
    try
      if not IsFile then
      begin
        Vols := MountedVolumesAt(h, Position, Count);
        if Vols <> nil then
        begin
          ConfirmUnmount(Vols);
          Locks := TVolumeLocks.Create(Vols, h);
        end;
      end;
      if not SetFilePointerEx(h, Position, nil, FILE_BEGIN) then
        RaiseLastOSError;
      if not ChunkWriteFile(h, Buffer, Count, Done) then
      begin
        if (not IsFile) and (GetLastError = ERROR_ACCESS_DENIED) then
          raise Exception.CreateFmt(STR_ERR_DISK_WRITE_DENIED, [Done, Count]);
        RaiseLastOSError;
      end;
      if Done <> Count then
      begin
        // a short last piece: WriteFile succeeded, so there is no OS code
        SetLastError(ERROR_WRITE_FAULT);
        RaiseLastOSError;
      end;
      Result := Done;
      // the data should be on the drive, not in a cache, when the editor says "saved"; some
      // drivers know no flush, the data are written all the same then
      FlushFileBuffers(h);
    finally
      CloseHandle(h);
      // only now: windows mounts the volumes again and sees the new data
      Locks.Free;
    end
    else
      RaiseLastOSError;
  finally
    SetErrorMode(E);
  end;
end;


function SHDeleteKeyW(hKey: HKEY; pszSubKey: PWideChar): DWORD; stdcall;
  external 'shlwapi.dll' name 'SHDeleteKeyW';
procedure SHChangeNotify(wEventId: LongInt; uFlags: UINT; dwItem1, dwItem2: Pointer);
  stdcall; external 'shell32.dll' name 'SHChangeNotify';

const
  SHCNE_ASSOCCHANGED = $08000000;
  SHCNF_IDLIST = 0;


const
  // all keys below HKEY_CURRENT_USER: no administrator rights needed
  EXPL_CLASSES = 'Software\Classes\';
  EXPL_MENU = EXPL_CLASSES + '*\shell\TinyHexer1';
  EXPL_SCRIPT = 'TinyHexer.Script';

procedure ExplSetValue(const AKey, AName, AValue: string);
var
  c: LongInt;
  hk: HKEY;
  K, N, W: UnicodeString;
  P: PWideChar;
begin
  K := UTF8Decode(AKey);
  c := RegCreateKeyExW(HKEY_CURRENT_USER, PWideChar(K), 0, nil, 0, KEY_WRITE, nil,
    hk, nil);
  if c <> ERROR_SUCCESS then
    raise Exception.Create(SysErrorMessage(c));
  try
    N := UTF8Decode(AName);
    if N = '' then
      P := nil
    else
      P := PWideChar(N);
    W := UTF8Decode(AValue);
    c := RegSetValueExW(hk, P, 0, REG_SZ, PWideChar(W), (Length(W) + 1) * 2);
    if c <> ERROR_SUCCESS then
      raise Exception.Create(SysErrorMessage(c));
  finally
    RegCloseKey(hk);
  end;
end;

function ExplGetValue(const AKey: string): string;
var
  hk: HKEY;
  K: UnicodeString;
  Buf: array[0..259] of WideChar;
  Size, Typ: DWORD;
begin
  Result := '';
  K := UTF8Decode(AKey);
  if RegOpenKeyExW(HKEY_CURRENT_USER, PWideChar(K), 0, KEY_READ, hk) <> ERROR_SUCCESS then
    Exit;
  try
    Size := SizeOf(Buf) - SizeOf(WideChar);
    FillChar(Buf, SizeOf(Buf), 0);
    if (RegQueryValueExW(hk, nil, nil, @Typ, @Buf[0], @Size) = ERROR_SUCCESS) and
      (Typ = REG_SZ) then
      Result := UTF8Encode(UnicodeString(PWideChar(@Buf[0])));
  finally
    RegCloseKey(hk);
  end;
end;

function RegDeleteKeyTree(Root: HKEY; const Key: string): LongInt;
var
  s: string;
  W: UnicodeString;
begin
  s := Key;
  while (s <> '') and (s[1] = '\') do
    Delete(s, 1, 1);
  W := UTF8Decode(s);
  // an empty name would delete everything below the root, an empty part (an
  // unset variable in "Software\" + name) the parent of the key that was meant
  if (W = '') or (W[Length(W)] = '\') or (Pos('\\', W) > 0) or (Pos(#0, W) > 0) then
    Exit(ERROR_INVALID_PARAMETER);
  Result := SHDeleteKeyW(Root, PWideChar(W));
  if Result = ERROR_FILE_NOT_FOUND then
    Result := ERROR_SUCCESS;
end;

procedure ExplDeleteKey(const AKey: string);
begin
  RegDeleteKeyTree(HKEY_CURRENT_USER, AKey);
end;

function ExplOpenCommand: string;
begin
  Result := '"' + ParamStr(0) + '" "%1"';
end;

function ExplRunCommand: string;
begin
  // a script is run on a double-click
  Result := '"' + ParamStr(0) + '" /s "%1"';
end;

procedure RestoreProgram;
begin
  // without a look at IsIconic it would also make a maximized window smaller
  if Assigned(Application.MainForm) and Application.MainForm.HandleAllocated and
    IsIconic(Application.MainFormHandle) then
    Application.Restore;
end;

procedure ShowProgram;
begin
  RestoreProgram;
  Application.BringToFront;
end;

function ConfirmExternalScript(const FileName: string; out FullName: string;
  out Own: Boolean): Boolean;
var
  Origin: TScriptOrigin;
  sWhy: string;
begin
  FullName := FullScriptPath(FileName);
  Origin := ScriptOrigin(FullName, ScriptsFolder);
  Own := (Origin = soOwn) or ((Origin = soOutside) and IsAddedScript(FullName));
  Result := Own;
  if Result then
    Exit;
  if Origin = soInternet then
    sWhy := STR_SCRIPT_WHY_INTERNET
  else
    sWhy := Format(STR_SCRIPT_WHY_OUTSIDE, [ExcludeTrailingPathDelimiter(ScriptsFolder)]);
  // before MsgDlg: it shows questions with a choice even while SCRIPT_LOG is set
  if (DEF_BATCHLOG <> '') or (SCRIPT_LOG <> '') then
  begin
    BatchLog('ERROR', Format(STR_SCRIPT_NOT_RUN, [FullName, sWhy]), True);
    Exit;
  end;
  ShowProgram;
  Result := AskUser(Format(STR_SCRIPT_CONFIRM_RUN, [FullName, sWhy]));
end;

function ExplorerIntegrated: boolean;
begin
  Result := ExplGetValue(EXPL_MENU + '\command') <> '';
end;

function ExplorerIntegrationCurrent: boolean;
begin
  Result := (ExplGetValue(EXPL_MENU + '\command') = ExplOpenCommand) and
    (ExplGetValue(EXPL_CLASSES + EXPL_SCRIPT + '\shell\open\command') = ExplRunCommand);
end;

function ExplorerIntegrationOwned: boolean;
var
  s: string;
  i: Integer;
begin
  { the command starts with the quoted program path }
  s := ExplGetValue(EXPL_MENU + '\command');
  Result := False;
  if (s = '') or (s[1] <> '"') then
    Exit;
  i := Pos('"', Copy(s, 2, MaxInt));
  Result := (i > 1) and SameText(ExtractFileName(Copy(s, 2, i - 1)),
    ExtractFileName(ParamStr(0)));
end;

procedure ExplorerIntegration(AEnabled: boolean);
var
  Exe: string;
begin
  Exe := ParamStr(0);
  if not AEnabled then
  begin
    ExplDeleteKey(EXPL_MENU);
    // a script extension is only taken back while it still points to us
    if SameText(ExplGetValue(EXPL_CLASSES + SCRIPT_EXT), EXPL_SCRIPT) then
      ExplDeleteKey(EXPL_CLASSES + SCRIPT_EXT);
    ExplDeleteKey(EXPL_CLASSES + EXPL_SCRIPT);
  end
  else
  begin
    // "open with tiny hexer" in the context menu of every file
    ExplSetValue(EXPL_MENU, '', STR_EXPL_CONTEXT_MENU);
    ExplSetValue(EXPL_MENU, 'Icon', '"' + Exe + '",0');
    ExplSetValue(EXPL_MENU + '\command', '', ExplOpenCommand);
    // the script files: own type with the script icon (the second icon of the exe)
    ExplSetValue(EXPL_CLASSES + EXPL_SCRIPT, '', STR_EXPL_SCRIPT_TYPE);
    ExplSetValue(EXPL_CLASSES + EXPL_SCRIPT + '\DefaultIcon', '', '"' + Exe + '",1');
    ExplSetValue(EXPL_CLASSES + EXPL_SCRIPT + '\shell\open\command', '',
      ExplRunCommand);
    ExplSetValue(EXPL_CLASSES + SCRIPT_EXT, '', EXPL_SCRIPT);
  end;
  SHChangeNotify(SHCNE_ASSOCCHANGED, SHCNF_IDLIST, nil, nil);
end;



var
  prsTested: boolean = False;

function FileNameFromText(const AText: string): string;
const
  DEVICE_PREFIX = '\\.\';
  RESERVED: array[0..5] of string = ('CON', 'PRN', 'AUX', 'NUL', 'CONIN$', 'CONOUT$');
var
  S, Base: string;
  C: Char;
begin
  Result := '';
  S := StringReplace(AText, DEVICE_PREFIX, '', [rfReplaceAll]);
  for C in S do
    if not (C in [#0..#32, #127, '\', '/', ':', '*', '?', '"', '<', '>', '|']) then
      Result := Result + C
    else if (Result <> '') and (Result[Length(Result)] <> ' ') then
      Result := Result + ' ';
  while (Result <> '') and (Result[Length(Result)] in ['.', ' ']) do
    SetLength(Result, Length(Result) - 1);
  // reserved also with an extension
  Base := UpperCase(TrimRight(Copy(Result, 1, Pos('.', Result + '.') - 1)));
  if AnsiMatchStr(Base, RESERVED) or ((Copy(Base, 1, 3) = 'COM') or (Copy(Base, 1, 3) = 'LPT')) and
    AnsiMatchStr(Copy(Base, 4, MaxInt), ['0', '1', '2', '3', '4', '5', '6', '7', '8', '9', '¹', '²', '³']) then
    Result := '_' + Result;
end;

function GetFileNameIndex(const Name: string): integer;
var
  i,j: integer;
begin
  i := LastDelimiter(PathDelim, Name);
  j := LastDelimiter(DriveDelim, Name);
  if (i < j) and (i > 0) then
    Result := i+1
  else
    Result := Length(Name)-Length(ExtractFileName(Name))+1;
end;

function GetFileInfo(const Name: string; var Info: TByHandleFileInformation): boolean;
begin
  Result := GateInfo(Name, Info);
end;


var
  wndOther: HWND = 0;
  mRes: DWORD_PTR;
  bRes: Boolean;
  sU3: string;
  CmdData: string;
  CopyData: TCopyDataStruct;
  InstanceMutex: THandle;
  pid: DWORD;

// the lcl gives every window the class "Window" and ignores the class
// name of CreateParams, so FindWindow(STR_GUID_MAINWND) finds nothing. the main
// window carries a window property with this name instead
function EnumFindMainWnd(Wnd: HWND; Param: LPARAM): BOOL; stdcall;
begin
  try
    Result := GetProp(Wnd, STR_GUID_MAINWND) = 0;
    if not Result then
      HWND(Pointer(Param)^) := Wnd;
  except
    CallbackFailed;
    Result := False;
  end;
end;

// not declared in the Windows unit of fpc
function AllowSetForegroundWindow(dwProcessId: DWORD): BOOL; stdcall;
  external 'user32.dll' name 'AllowSetForegroundWindow';

function FindOtherMainWindow: HWND;
begin
  Result := 0;
  EnumWindows(@EnumFindMainWnd, LPARAM(@Result));
end;

function TakeInstanceNumber(const Name: string; out Handle: THandle): Integer;
begin
  Result := 0;
  repeat
    Inc(Result);
    Handle := CreateMutex(nil, False, PChar(Name + IntToStr(Result)));
    if (Handle <> 0) and (GetLastError <> ERROR_ALREADY_EXISTS) then
      Exit;
    // 0: that of an instance with administrator rights
    if Handle <> 0 then
      CloseHandle(Handle);
  until Result >= 1000;
  Handle := 0;
end;

function EnumTellMainWnd(Wnd: HWND; Param: LPARAM): BOOL; stdcall;
var
  pid: DWORD;
begin
  Result := True;
  try
    pid := 0;
    if GetProp(Wnd, STR_GUID_MAINWND) <> 0 then
    begin
      GetWindowThreadProcessId(Wnd, @pid);
      if pid <> GetCurrentProcessId then
        PostMessage(Wnd, Param, 0, 0);
    end;
  except
    CallbackFailed;
  end;
end;

procedure TellOtherInstances(Msg: cardinal);
begin
  EnumWindows(@EnumTellMainWnd, Msg);
end;

function SettingsMark: THandle;
begin
  Result := 1 + TextCRC16(UTF8LowerCase(DEF_SETTINGSDB));
end;

type
  TInstanceSearch = record
    Title: string;
    Wnd: HWND;
  end;

function EnumFindInstance(Wnd: HWND; Param: LPARAM): BOOL; stdcall;
var
  pid: DWORD;
  Buffer: array[0..1023] of WideChar;
begin
  Result := True;
  try
    if GetProp(Wnd, STR_GUID_MAINWND) <> SettingsMark then
      Exit;
    pid := 0;
    GetWindowThreadProcessId(Wnd, @pid);
    if (pid = GetCurrentProcessId) or (GetWindowTextW(Wnd, Buffer, Length(Buffer)) = 0) then
      Exit;
    if Pos(TInstanceSearch(Pointer(Param)^).Title, UTF8LowerCase(UTF8Encode(UnicodeString(PWideChar(@Buffer))))) = 1 then
    begin
      TInstanceSearch(Pointer(Param)^).Wnd := Wnd;
      Result := False;
    end;
  except
    CallbackFailed;
  end;
end;

function FindInstance(const ATitle: string): HWND;
var
  Search: TInstanceSearch;
begin
  Search.Title := UTF8LowerCase(ATitle);
  Search.Wnd := 0;
  EnumWindows(@EnumFindInstance, LPARAM(@Search));
  Result := Search.Wnd;
end;

procedure MakeCRCTables;
var
  n, b: Integer;
  c16: Word;
  c32: Cardinal;
begin
  for n := 0 to 255 do
  begin
    c16 := n;
    c32 := n;
    for b := 1 to 8 do
    begin
      if c16 and 1 <> 0 then
        c16 := (c16 shr 1) xor $A001
      else
        c16 := c16 shr 1;
      if c32 and 1 <> 0 then
        c32 := (c32 shr 1) xor $EDB88320
      else
        c32 := c32 shr 1;
    end;
    CRCTable16[n] := c16;
    CRCTable32[n] := c32;
  end;
end;

function TextCRC16(const S: string): Word;
var
  i: Integer;
begin
  Result := $FFFF;
  for i := 1 to Length(S) do
    Result := (Result shr 8) xor CRCTable16[Byte(Result) xor Ord(S[i])];
end;

initialization
  OnAskUnmount := @AskUnmount;
  DialogAsUser := @PermitAsUser;
  MakeCRCTables;
  UM_CHECKINSTANCE := RegisterWindowMessage(STR_UM_CHECKINSTANCE);
  UM_SETTINGSCHANGED := RegisterWindowMessage(STR_UM_SETTINGSCHANGED);
  // /BATCH runs here: a running instance has no batch log and would ask
  // /NOSETTINGS: a running instance keeps its settings, the switch would do nothing there
  // the unit tests never talk to a running Tiny Hexer
  if IN_UNIT_TESTS or FindCmdLineSwitch('NEWINST', ['/'], True) or
    FindCmdLineSwitch('BATCH', ['/'], True) or FindCmdLineSwitch('NOSETTINGS', ['/'], True) then
    OWN_INSTANCE := True;

  CreateMutex(nil, False, PChar(STR_MUTEX_NAME));

  OTHER_INSTANCE_RUNNING := (GetLastError = ERROR_ALREADY_EXISTS);
  if OTHER_INSTANCE_RUNNING and (not OWN_INSTANCE)
    and (not (KeyPressed(VK_SHIFT) and KeyPressed(VK_CONTROL))) then
  begin
    // check if we can find another hexer and send a message to it
    wndOther := FindOtherMainWindow;
    if wndOther <> 0 then
    begin

      bRes := SendMessageTimeout (wndOther, UM_CHECKINSTANCE, GetMajorVersionInt,
        GetMinorVersionInt, SMTO_BLOCK or SMTO_ABORTIFHUNG, 3000, mRes) <> 0;

      if bRes and (mRes = ID_CHECKINSTANCE) then
      begin
        // WM_COPYDATA instead of an atom: no limit of 255 characters,
        // and the current directory is sent for relative file names
        // in utf-8 (GetCommandLine has the ansi code page)
        CmdData := GetCurrentDir + #0 + UTF8Encode(UnicodeString(GetCommandLineW));
        CopyData.dwData := CD_SENDPARAMS;
        CopyData.cbData := Length(CmdData) + 1;
        CopyData.lpData := PChar(CmdData);
        // the running instance may bring a question (script from outside) to the front
        pid := 0;
        GetWindowThreadProcessId(wndOther, @pid);
        if pid <> 0 then
          AllowSetForegroundWindow(pid);
        if SendMessage(wndOther, WM_COPYDATA, 0, LPARAM(@CopyData)) = ID_SENDPARAMS then
          Halt(0);
      end;
    end;
  end;
  // a start that has handed over its files to another instance does not get here.
  // the unit tests take no number away from the program
  if IN_UNIT_TESTS then
    INSTANCE_NUMBER := 1
  else
    INSTANCE_NUMBER := TakeInstanceNumber(STR_INSTANCE_MUTEX, InstanceMutex);
  TH_GetTempFileName := GetTempName;
  prsTested := True;
  _IsAdmin;
  // known before the settings file is opened (InitStuff runs later), so
  // /NOSETTINGS neither reads nor writes it; the unit tests never do
  DEF_FORCENOSETTINGS := IN_UNIT_TESTS or FindCmdlineSwitch('NOSETTINGS', ['/'], True);
  DEF_U3 := FindCmdlineSwitch('U3', ['/'], True);
  if not DEF_U3 then
    DEF_SETTINGSDB := IncludeTrailingPathDelimiter(SubstituteEnvVars('%APPDATA%')) +
      TH_SETTINGS_FOLDER+'\'+SETTINGS_FILE_NAME
  else
  begin
    sU3 := ExcludeTrailingPathDelimiter(SubstituteEnvVars('%U3_APP_DATA_PATH%'));
    try
      if sU3 <> '%U3_APP_DATA_PATH%' then
        OwnFolder(sU3)
      else
        sU3 := '';
    except
      sU3 := '';
    end;
    if (sU3 <> '') and DirectoryExists(sU3) then
      DEF_SETTINGSDB := sU3+'\'+SETTINGS_FILE_NAME
    else
      DEF_SETTINGSDB := ExtractFilePath(ParamStr(0))+SETTINGS_FILE_NAME;
  end;
  ProtectFolder(SettingsDir, prProgram);
  if not DEF_FORCENOSETTINGS then
  begin
    SettingsFile := TSettingsFile.Create(DEF_SETTINGSDB);
    // a damaged file is kept as <name>.broken (.broken2, ...), the program starts with
    // defaults; if it cannot be moved aside, nothing is saved over it
    if not SettingsFile.Load then
    begin
      if MoveBrokenFile(DEF_SETTINGSDB, sU3) then
        SettingsBrokenMsg := Format(STR_SETTINGS_BROKEN, [DEF_SETTINGSDB, sU3])
      else
      begin
        SettingsFile.ReadOnly := True;
        SettingsBrokenMsg := Format(STR_SETTINGS_BROKEN_KEPT, [DEF_SETTINGSDB]);
      end;
    end;
    CheckDatabase;
  end;
  LoadDefConfig;

finalization
  if prsTested then
  begin
    if Assigned(SettingsFile) and not DEF_FORCENOSETTINGS then
    begin
      SaveDefConfig;
      try
        SettingsFile.Save;
      except
      end;
    end;
    FreeAndNil(SettingsFile);
  end;
end.


