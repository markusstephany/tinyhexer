(*
  Tiny Hexer - dialog: open the memory of a process
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

unit fdlgOpenProcess;

{$MODE DELPHI}

interface

uses
  uMTHForm, Windows, SysUtils, Classes, Graphics, Controls,
  Forms,
  Dialogs, ComCtrls, StdCtrls, jwatlhelp32, THHexEditor, uUtils,
  Buttons, SysConst, CalcEditWithButton, uElevation, THButtons, THPanels, THLists;


type
  TMyProcessMemoryInfo = record
    cPID: Cardinal;
    szProc: string;
    _BaseAddress : Pointer;
    _AllocationBase : Pointer;
    _AllocationProtect : DWORD;
    _MaxBlockSize : PtrUInt;
    _State : DWORD;
    _Protect : DWORD;
    _Type_9 : DWORD;
    bIsUtf16: boolean;
    // start time of the process, tells it from a later one with the same number
    StartTime: Int64;
  end;

  TOPYesToAll = (yaFalse, yaCurrentProcess, yaAllProcesses);

  TdlgOpenProcess = class(TMTHForm)
    lvProc: TTHListView;
    lvMem: TTHListView;
    Label3: TLabel;
    THHexEditor1: TTHHexEditor;
    StatusBar1: TTHEmptyState;
    Label1: TLabel;
    btnReload: TTHButton;
    btnFind: TTHButton;
    btnHelp: TTHButton;
    btnOpen: TTHButton;
    btnCancel: TTHButton;
    cbUtf16: TCheckBox;
    Label2: TLabel;
    cbLimit: TCheckBox;
    Label4: TLabel;
    pnFooter: TTHFooter;
    edLimit: TCalcEditWithButton;
    procedure btnReloadClick(Sender: TObject);
    procedure lvProcSelectItem(Sender: TObject; Item: TListItem;
      Selected: Boolean);
    procedure lvProcMouseMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
    procedure lvMemSelectItem(Sender: TObject; Item: TListItem;
      Selected: Boolean);
    procedure FormCreate(Sender: TObject);
    procedure FormShow(Sender: TObject);
    procedure btnFindClick(Sender: TObject);
    procedure cbUtf16Click(Sender: TObject);
    procedure lvMemAdvancedCustomDrawItem(Sender: TCustomListView;
      Item: TListItem; State: TCustomDrawState; Stage: TCustomDrawStage;
      var DefaultDraw: Boolean);
    procedure edLimitChange(Sender: TObject);
  protected
    procedure ThemeChanged; override;
  private
    FIcons: TImageList;
    FIconIndex: TStringList;
    FFirst: Boolean;
    FYesToAll: TOPYesToAll;
    procedure LVBeginUpdate(l: TListView);
    procedure LVEndUpdate(l: TListView);
    procedure FindButtonClick(Sender: TObject; var bCanReplace: boolean);
    procedure StatusBarError(Err: DWORD);
    procedure SetDataSize(const cnt: Int64);
    procedure SetStatus(const AText: string; const ADetail: string = '');
    function ProcessIcon(const APath: string): Integer;
    procedure ThemePreview;
  public
    destructor Destroy; override;
    function GetSelected: TMyProcessMemoryInfo;
  end;

var
  dlgOpenProcess: TdlgOpenProcess;

function ReadProcMemory(var Buffer; const pID: Cardinal; const Addr: PtrUInt; const Count: PtrUInt): boolean;
{ the memory of a process for a script. AProcess: its number or the name of its program
  file, which only one process may have. ASize: '' or 0 up to the end of the block that
  the address is in, but not more than the default of the dialog. raises if there is no
  such process or memory }
function ProcessMemoryAt(const AProcess, AAddress, ASize: string;
  AUtf16: Boolean): TMyProcessMemoryInfo;
// creation time of a process, 0 when it does not run or cannot be asked
function ProcessStartTime(const PID: Cardinal): Int64;
// WriteProcMemory can write to pages with this protection
function ProtectionWritable(AProtect: DWORD): Boolean;
function WriteProcMemory(const Buffer; const pID: Cardinal; const Addr: PtrUInt; const Count: PtrUInt):
  boolean;

implementation

uses ShellApi, fDlgFindReplace, uStrings, uHelpIndices, uDataConv, Math,
  THThemeCore, THAnsiText, uCmdEffect, uPermit, THCharsets;

{$R *.lfm}

const
  // the hex digits of an address: user mode addresses of 64 bit windows end
  // below $800000000000
  ADDRESS_DIGITS = 12;

function ProtectionWritable(AProtect: DWORD): Boolean;
begin
  // windows itself lifts the protection of code while it is written
  Result := AProtect and (PAGE_NOACCESS or PAGE_READONLY or PAGE_GUARD) = 0;
end;

function CheckMaxMemSize(const cSize: PtrUInt): PtrUInt;
begin
  if Int64(cSize) > DEF_PROCESS_MEM_MAX then
    Result := DEF_PROCESS_MEM_MAX
  else
    Result := cSize;
end;

const
  SE_DEBUG_NAME = 'SeDebugPrivilege';
  SE_PRIVILEGE_ENABLED = ($00000002);

const
  PROCESS_QUERY_LIMITED_INFORMATION = $1000;

function QueryFullProcessImageNameW(hProcess: THandle; dwFlags: DWORD;
  lpExeName: PWideChar; var lpdwSize: DWORD): BOOL; stdcall;
  external kernel32 name 'QueryFullProcessImageNameW';

{ the full path of a process' program file, '' if windows does not tell it }
function ProcessImagePath(PID: DWORD): string;
var
  h: THandle;
  Buf: array[0..32767] of WideChar;
  Len: DWORD;
  W: UnicodeString;
begin
  Result := '';
  h := OpenProcess(PROCESS_QUERY_LIMITED_INFORMATION, False, PID);
  if h <> 0 then
  try
    Len := Length(Buf);
    // unicode: names with other characters than those of the ansi code page
    if QueryFullProcessImageNameW(h, 0, @Buf[0], Len) then
    begin
      SetString(W, PWideChar(@Buf[0]), Len);
      Result := UTF8Encode(W);
    end;
  finally
    CloseHandle(h);
  end;
end;

{ the index of the small icon of a program in the list's image list; one
  icon per path, a general program icon if there is none }
function TdlgOpenProcess.ProcessIcon(const APath: string): Integer;
var
  Info: TSHFileInfoW;
  Ico: TIcon;
  Key: string;
begin
  if FIcons = nil then
  begin
    FIcons := TImageList.Create(Self);
    FIcons.Width := 16;
    FIcons.Height := 16;
    FIconIndex := TStringList.Create;
    FIconIndex.Sorted := True;
    FIconIndex.CaseSensitive := False;
    lvProc.Icons := FIcons;
  end;
  Key := APath;
  if Key = '' then
    Key := '*';
  Result := FIconIndex.IndexOf(Key);
  if Result >= 0 then
  begin
    Result := Integer(PtrInt(FIconIndex.Objects[Result]));
    Exit;
  end;
  Result := -1;
  FillChar(Info, SizeOf(Info), 0);
  if APath <> '' then
    SHGetFileInfoW(PWideChar(UnicodeString(APath)), 0, Info, SizeOf(Info), SHGFI_ICON or SHGFI_SMALLICON)
  else
    // no path: the icon windows shows for any program
    SHGetFileInfoW('x.exe', FILE_ATTRIBUTE_NORMAL, Info, SizeOf(Info),
      SHGFI_ICON or SHGFI_SMALLICON or SHGFI_USEFILEATTRIBUTES);
  if Info.hIcon <> 0 then
  begin
    Ico := TIcon.Create;
    try
      Ico.Handle := Info.hIcon;   // the icon frees the handle
      Result := FIcons.AddIcon(Ico);
    finally
      Ico.Free;
    end;
  end;
  FIconIndex.AddObject(Key, TObject(PtrInt(Result)));
end;

destructor TdlgOpenProcess.Destroy;
begin
  FIconIndex.Free;
  inherited Destroy;
end;

procedure TdlgOpenProcess.lvProcMouseMove(Sender: TObject; Shift: TShiftState;
  X, Y: Integer);
var
  Item: TListItem;
  S: string;
begin
  // the full path as tooltip, as the task manager shows it in a column
  Item := lvProc.GetItemAt(X, Y);
  S := '';
  if (Item <> nil) and (Item.SubItems.Count > 1) then
    S := Item.SubItems[1];
  if S <> TControl(lvProc).Hint then
  begin
    Application.CancelHint;
    TControl(lvProc).Hint := S;
  end;
end;

procedure TdlgOpenProcess.btnReloadClick(Sender: TObject);
var
  hSnap: THandle;
  Err: DWORD;
  pRec: TProcessEntry32W;
  cr: TCursor;
  Path: string;
begin
  LVBeginUpdate(lvProc);
  cr := Screen_WaitCursor;
  try
    lvProc.Clear;
    lvMem.Clear;
    SetDataSize(0);
    SetStatus('');
    hSnap := CreateToolhelp32Snapshot(TH32CS_SNAPPROCESS, 0);
    // the error before the controls below call windows again
    Err := GetLastError;
    btnFind.Enabled := False;
    btnOpen.Enabled := False;
    cbLimit.Enabled := False;
    if hSnap <> INVALID_HANDLE_VALUE then
    try
      pRec.dwSize := sizeof(pRec);
      if Process32FirstW(hSnap, pRec) then
        repeat
          begin
            with lvProc.Items.Add do
            begin
              Data := Pointer(pRec.th32ProcessID);
              Caption := ExtractFileName(UTF8Encode(UnicodeString(PWideChar(@pRec.szExeFile[0]))));
              SubItems.Add(IntToStr(pRec.th32ProcessID));
              // the path has no column: it shows as tooltip
              Path := ProcessImagePath(pRec.th32ProcessID);
              SubItems.Add(Path);
              ImageIndex := ProcessIcon(Path);
            end;
          end;
        until not Process32NextW(hSnap, pRec);
    finally
      CloseHandle(hSnap);
    end
    else
      StatusBarError(Err);
    lvProc.AlphaSort;
  finally
    Screen.Cursor := cr;
    LVEndUpdate(lvProc);
  end;
end;

procedure TdlgOpenProcess.LVBeginUpdate(l: TListView);
begin
  with l do
  begin
    Items.BeginUpdate;
    ViewStyle := vsList;
  end;
end;

procedure TdlgOpenProcess.LVEndUpdate(l: TListView);
begin
  with l do
  begin
    ViewStyle := vsReport;
    Items.EndUpdate;
  end;
end;

function EnablePrivilege(const Privilege: string; const Enabled: Boolean):
  boolean;
var
  hToken: THandle;
  ptkp, ptkpold: PTokenPrivileges;
  r: DWORD;
  le: DWORD;
const
  ANYSIZE_ARRAY = 1;
begin
  Result := FALSE;
  le := GetLastError;
  try
    if OpenProcessToken(GetCurrentProcess, TOKEN_ADJUST_PRIVILEGES or
      TOKEN_QUERY, hToken) then
    begin
      GetMem(ptkp, SizeOf(TTOKENPRIVILEGES) + (ANYSIZE_ARRAY) *
        SizeOf(TLUIDANDATTRIBUTES));
      LookupPrivilegeValue(nil, PChar(Privilege), ptkp^.Privileges[0].Luid);
      ptkp^.PrivilegeCount := 1;
      if Enabled then
        ptkp^.Privileges[0].Attributes := SE_PRIVILEGE_ENABLED
      else
        ptkp^.Privileges[0].Attributes := 0;
      r := 0;
      ptkpold := nil;
      Result := AdjustTokenPrivileges(hToken, FALSE, ptkp^, 0, ptkpold^, r);
      FreeMem(ptkp);
      CloseHandle(hToken);
    end;
  finally
    if Result then
      SetLastError(le);
  end;
end;

{ the protection, state and type of a memory block in short words, as the
  columns of the list show them; IsFree for blocks that cannot be read }
procedure MakeFlags(const mbi: TMemoryBasicInformation; var IsFree: Boolean;
  out Access, State, Kind: string);

  procedure Add(var S: string; const T: string);
  begin
    if S <> '' then
      S := S + ', ' + T
    else
      S := T;
  end;

begin
  Access := '';
  State := '';
  Kind := '';
  IsFree := False;
  if Bool(mbi.Protect and PAGE_READONLY) then Add(Access, 'Read');
  if Bool(mbi.Protect and PAGE_READWRITE) then Add(Access, 'Read/write');
  if Bool(mbi.Protect and PAGE_WRITECOPY) then Add(Access, 'Copy on write');
  if Bool(mbi.Protect and PAGE_EXECUTE) then Add(Access, 'Execute');
  if Bool(mbi.Protect and PAGE_EXECUTE_READ) then Add(Access, 'Read/execute');
  if Bool(mbi.Protect and PAGE_EXECUTE_READWRITE) then Add(Access, 'Read/write/execute');
  if Bool(mbi.Protect and PAGE_EXECUTE_WRITECOPY) then Add(Access, 'Copy on write/execute');
  if Bool(mbi.Protect and PAGE_GUARD) then Add(Access, 'Guard');
  if Bool(mbi.Protect and PAGE_NOCACHE) then Add(Access, 'No cache');
  if Bool(mbi.Protect and PAGE_NOACCESS) then
  begin
    Add(Access, 'No access');
    IsFree := True;
  end;
  if Bool(mbi.State and MEM_COMMIT) then Add(State, 'Committed');
  if Bool(mbi.State and MEM_RESERVE) then Add(State, 'Reserved');
  if Bool(mbi.State and MEM_FREE) then
  begin
    Add(State, 'Free');
    IsFree := True;
  end;
  if Bool(mbi._Type and MEM_IMAGE) then Add(Kind, 'Image');
  if Bool(mbi._Type and MEM_MAPPED) then Add(Kind, 'Mapped');
  if Bool(mbi._Type and MEM_PRIVATE) then Add(Kind, 'Private');
end;

procedure TdlgOpenProcess.lvProcSelectItem(Sender: TObject; Item: TListItem;
  Selected: Boolean);
var
  hProc: HModule;
  rsi: TSystemInfo;
  p: Pointer;
  mbi: TMemoryBasicInformation;
  c1, c2: PtrUInt;
  bF: Boolean;
  sAccess, sState, sKind: string;
  cr: TCursor;
begin
  btnFind.Enabled := False;
  btnOpen.Enabled := False;
  cbLimit.Enabled := False;
  if not Selected then
    Exit;

  cr := Screen_WaitCursor;
  LVBeginUpdate(lvMem);
  try
    lvMem.Clear;
    SetDataSize(0);
    SetStatus('');
    if not EnablePrivilege(SE_DEBUG_NAME, True) then
      StatusBarError(GetLastError);
    try
      lvMem.Tag := THandle(Item.Data);
      hProc := OpenProcess(PROCESS_QUERY_INFORMATION or PROCESS_VM_OPERATION or
        PROCESS_VM_READ or PROCESS_VM_WRITE, False, THandle(Item.Data));
      if hProc <> 0 then
      try
        GetSystemInfo(rsi);
        p := nil;
        while (VirtualQueryEx(hProc, p, mbi, sizeof(mbi)) > 0) and (PtrUInt(p) <
          PtrUInt(rsi.lpMaximumApplicationAddress)) do
        begin
          p := Pointer(mbi.RegionSize + PtrUInt(mbi.BaseAddress));
          MakeFlags(mbi, bF, sAccess, sState, sKind);
          if not bF then
          begin
            with lvMem.Items.Add do
            begin
              Data := mbi.BaseAddress;
              c1 := PtrUInt(Data);
              c2 := c1 + mbi.RegionSize - 1;
              // start and end in columns of their own; the objects stay where
              // GetSelected and the size check look for them
              Caption := IntToHex(c1, ADDRESS_DIGITS);
              SubItems.AddObject(IntToHex(c2, ADDRESS_DIGITS), Pointer(mbi.RegionSize));
              SubItems.AddObject(IntToHex(mbi.RegionSize, 1), Pointer(mbi.Protect));
              SubItems.AddObject(sAccess, Pointer(mbi.State));
              SubItems.AddObject(sState, Pointer(mbi._Type));
              SubItems.Add(sKind);
            end;
          end;
        end;
      finally
        CloseHandle(hProc);
      end
      else
        StatusBarError(GetLastError);
    finally
      EnablePrivilege(SE_DEBUG_NAME, False);
    end;
  finally
    LVEndUpdate(lvMem);
    Screen.Cursor := cr;
  end;
  btnFind.Enabled := Selected and Bool(lvMem.Items.Count)
end;

procedure TdlgOpenProcess.lvMemSelectItem(Sender: TObject; Item: TListItem;
  Selected: Boolean);
var
  pID: THandle;
  cFrom: PtrUInt;
  cCount: PtrUInt;
  cr: TCursor;
begin
  btnOpen.Enabled := False;
  cbLimit.Enabled := False;
  if not Selected then
    Exit;
  pID := lvMem.Tag;
  cFrom := PtrUInt(Item.Data);
  cCount := CheckMaxMemSize(PtrUInt(Item.SubItems.Objects[0]));
  SetStatus('');
  cr := Screen_WaitCursor;
  try
    SetDataSize(cCount);
    if not ReadProcMemory(THHexEditor1.GetFastPointer(0,cCount)^, pId, cFrom, cCount) then
    begin
      // the error first: SetDataSize may change it
      StatusBarError(GetLastError);
      SetDataSize(0);
    end;
  finally
    Screen.Cursor := cr;
  end;
  // the new block is read into the same buffer: one of the same size would
  // not be repainted
  THHexEditor1.Invalidate;
  btnOpen.Enabled := THHexEditor1.DataSize > 0;
  cbLimit.Enabled := btnOpen.Enabled;
end;

{ the preview has the colours of the design, not those of the settings; a
  block that cannot be read shows the empty state instead (SetStatus). may run
  more than once and before the form is shown (THThemeApply.ThemeForms) }
procedure TdlgOpenProcess.ThemePreview;
begin
  if THHexEditor1 = nil then
    Exit;
  THHexEditor1.UseThemeColors;
  THHexEditor1.Invalidate;
end;

procedure TdlgOpenProcess.ThemeChanged;
begin
  inherited ThemeChanged;
  ThemePreview;
end;

procedure TdlgOpenProcess.FormCreate(Sender: TObject);
begin
  ThemePreview;
  edLimit.Value := DEF_PROCESS_MEM_MAX div (1024*1024);
  FFirst := True;
end;

procedure TdlgOpenProcess.FormShow(Sender: TObject);
begin
  if FFirst then
  begin
    FFirst := False;
    // after the form got its final size
    if not IsElevated then
      AddElevationHint(self, STR_NEED_ADMIN_PROCESS);
    btnReload.Click;
  end;
end;

type
  TdlgFindOpenProcess = class(TdlgFindReplace)
  protected
    function SwapsNibbles: Boolean; override;
  end;

function TdlgFindOpenProcess.SwapsNibbles: Boolean;
begin
  Result := False;
end;

procedure TdlgOpenProcess.btnFindClick(Sender: TObject);
var
  dlg: TdlgFindOpenProcess;
begin
  FYesToAll := yaFalse;
  dlg := TdlgFindOpenProcess.Create(Application);
  with dlg do
  try
    Name := 'dlgFindOpenProcess';
    NoReplace(false);
    NoRegExp;
    NoSearchOrder(False);
    OnFindButtonClick := FindButtonClick;
    ShowModal;
  finally
    Free;
  end;
end;

procedure TdlgOpenProcess.FindButtonClick(Sender: TObject;
  var bCanReplace: boolean);

  function NextFile: boolean;
  var
    i: integer;
  begin
    Result := False;
    if not Assigned(lvMem.ItemFocused) then
      i := 0
    else
      i := lvMem.ItemFocused.Index + 1;

    if i < lvMem.Items.Count then
    begin
      for i := i to Pred(lvMem.Items.Count) do
      begin
        lvMem.ItemFocused := lvMem.Items[i];
        lvMem.Selected := lvMem.ItemFocused;
        if Assigned(lvMem.selected) then
          lvMem.Selected.MakeVisible(False);
        Process_Messages;
        if THHexEditor1.DataSize > 0 then
        begin
          Result := True;
          THHexEditor1.SelStart := 0;
          Break;
        end;
      end
    end;
    // go on with the next process also when no following block of this
    // process is readable
    if not Result then
      while (FYesToAll = yaAllProcesses) and (not Result) do
      begin
        if not Assigned(lvProc.ItemFocused) then
          i := 0
        else
          i := lvProc.ItemFocused.Index + 1;
        if i < lvProc.Items.Count then
        begin
          lvProc.ItemFocused := lvProc.Items[i];
          lvProc.Selected := lvProc.ItemFocused;
          if not Assigned(lvProc.Selected) then
            Break
          else
            lvProc.Selected.MakeVisible(False);
          Process_Messages;
          if lvMem.Items.Count > 0 then
          begin
            for i := 0 to Pred(lvMem.Items.Count) do
            begin
              lvMem.ItemFocused := lvMem.Items[i];
              lvMem.Selected := lvMem.ItemFocused;
              if Assigned(lvMem.selected) then
                lvMem.Selected.MakeVisible(False);
              Process_Messages;
              if THHexEditor1.DataSize > 0 then
              begin
                Result := True;
                THHexEditor1.SelStart := 0;
                Break;
              end;
            end
          end
        end
        else
          Break;
      end;
  end;

var
  FFindRec: TFindReplaceRec;
  LIntPos,
    LIntFound: Int64;
  LStrFind: string;
  LChrWildcard: Char;
  cr: TCursor;

label
  L0;

begin
  cr := Screen_WaitCursor;
  try
    L0:
    bCanReplace := False;
    TdlgFindReplace(Sender).GetFindOptions(FFindRec);
    // check whether the editor contains data at all
    if THHexEditor1.DataSize = 0 then
      NextFile;
    if THHexEditor1.DataSize = 0 then
    begin
      MsgDlg(mdInfo, STR_OP_NODATA, IDH_0100);
      TdlgFindReplace(Sender).ModalResult := mrCancel;
      Exit;
    end;

    // find the next occurrence
    with THHexEditor1, FFindRec do
    begin
      // the wildcard takes the conversion of the data to find
      LChrWildcard := Prepare_FindWildcard(THHexEditor1, StrWildCard,
        BoolIgnoreCase, FindCharset);

      if not BoolFindText then
        // convert hex data to string
        StrHex2Bin_Check(StrTextToFind, StrDataToFind, SwapNibbles, False);
      if StrDataToFind <> '' then
      begin
        LIntPos := Max(0, GetCursorPos);
        // one character searched (a text is utf-8: "ä" has two bytes)
        if (SearchCharCount(StrDataToFind, BoolFindText) = 1) and ((SelCount) = 1) then
          Inc(LIntPos);
        if LIntPos >= DataSize then
          LIntFound := -1
        else
        begin
          LStrFind := Prepare_FindReplaceData(THHexEditor1,
            StrDataToFind, BoolIgnoreCase, BoolFindText, FindCharset);
          if TdlgFindReplace(Sender).Cancelled then
          begin
            TdlgFindReplace(Sender).ModalResult := mrCancel;
            Exit;
          end;
          if not BoolUseWildcard then
            LIntFound := Find(PChar(LStrFind), Length(LStrFind), LIntPos,
              DataSize
              - 1, BoolIgnoreCase)
          else
            LIntFound := FindWithWildcard(PChar(LStrFind), Length(LStrFind),
              LIntPos, DataSize
              - 1, BoolIgnoreCase, LChrWildCard, BoolWildcardIsChar)
        end;
        if LIntFound = -1 then
        begin
          // check whether there are more blocks to search
          // if yaFalse, yaAllProcesses: more memory blocks or more processes
          // yaCurrentProcess: more memory blocks
          if (lvMem.Selected.Index = Pred(lvMem.Items.Count)) and
             ((FYesToAll = yaCurrentProcess) or (lvProc.Selected.Index = Pred(lvProc.Items.Count))) then
          begin
            MsgDlg(mdInfo, STR_NOT_FOUND, IDH_0102);
            TdlgFindReplace(Sender).ModalResult := mrCancel;
            Exit;
          end
          else
          begin
            if FYesToAll = yaFalse then
              case MsgDlg(mdConfirmYNA, STR_OP_NOT_FOUND_NEXT, IDH_0104) of
                mrNo:
                  begin
                    TdlgFindReplace(Sender).ModalResult := mrCancel;
                    Exit;
                  end;
                mrYesToAll:
                  if lvProc.Selected.Index = Pred(lvProc.Items.Count) then
                    FYesToAll := yaCurrentProcess
                  else
                    case MsgDlg(mdConfirmYNC, STR_OP_YESTOALL, IDH_0105) of
                      mrCancel: Abort;
                      mrYes: FYesToAll := yaAllProcesses;
                      mrNo: FYesToAll := yaCurrentProcess;
                    end;
              end;
            if not NextFile then
            begin
              MsgDlg(mdInfo, STR_NOT_FOUND, IDH_0103);
              TdlgFindReplace(Sender).ModalResult := mrCancel;
              Exit;
            end
            else
              goto L0;
          end;
        end
        else
        begin
          SelStart := LIntFound + FoundLen - 1;
          SelEnd := LIntFound;
        end;
      end;
    end;
  finally
    Screen.Cursor := cr;
  end;
end;

procedure TdlgOpenProcess.cbUtf16Click(Sender: TObject);
begin
  with THHexEditor1 do
  begin
    if cbUtf16.Checked then
      Charset := csUtf16LE
    else
    begin
      Charset := csAnsi;
      BytesPerUnit := 1;
    end;
  end;
end;

function TdlgOpenProcess.GetSelected: TMyProcessMemoryInfo;
begin
  Result.cPID := lvMem.Tag;
  Result.szProc := lvProc.Selected.Caption;
  Result._BaseAddress := lvMem.Selected.Data;
  if cbLimit.Checked then
    Result._MaxBlockSize := CheckMaxMemSize(PtrUInt(lvMem.Selected.SubItems.Objects[0]))
  else
    // no larger block than the editor can hold
    Result._MaxBlockSize := Min(PtrUInt(lvMem.Selected.SubItems.Objects[0]), PtrUInt(THMaxDataSize));
  Result._Protect := Cardinal(lvMem.Selected.SubItems.Objects[1]);
  Result._State := Cardinal(lvMem.Selected.SubItems.Objects[2]);
  Result._Type_9 := Cardinal(lvMem.Selected.SubItems.Objects[3]);
  Result.bIsUtf16 := cbUtf16.Checked;
  Result.StartTime := ProcessStartTime(Result.cPID);
end;

{ AProcess: the number or the name of the program file. how many there are; of several
  the first one }
function LookUpProcess(const AProcess: string; out PID: Cardinal; out AName: string): Integer;
var
  Snap: THandle;
  E: TProcessEntry32W;
  ByNumber: Boolean;
  Number: DWORD;
  Name: string;
begin
  Result := 0;
  PID := 0;
  AName := '';
  ByNumber := TryStrToDWord(Trim(AProcess), Number);
  Snap := CreateToolhelp32Snapshot(TH32CS_SNAPPROCESS, 0);
  if Snap = INVALID_HANDLE_VALUE then
    RaiseLastOSError;
  try
    E := Default(TProcessEntry32W);
    E.dwSize := SizeOf(E);
    if Process32FirstW(Snap, E) then
      repeat
        Name := ExtractFileName(UTF8Encode(UnicodeString(PWideChar(@E.szExeFile[0]))));
        if (ByNumber and (E.th32ProcessID = Number)) or
          (not ByNumber and AnsiSameText(Name, Trim(AProcess))) then
        begin
          Inc(Result);
          if Result = 1 then
          begin
            PID := E.th32ProcessID;
            AName := Name;
          end;
        end;
      until not Process32NextW(Snap, E);
  finally
    CloseHandle(Snap);
  end;
end;

{ what a question names. always the same text for a process, so that one answer counts
  for all that a command does with it }
function ProcessTarget(PID: Cardinal): string;
var
  Found: Cardinal;
  Name: string;
begin
  Result := Format('process %d', [PID]);
  if LookUpProcess(IntToStr(PID), Found, Name) > 0 then
    Result := Format('%s (%s)', [Name, Result]);
end;

function ProcessMemoryAt(const AProcess, AAddress, ASize: string;
  AUtf16: Boolean): TMyProcessMemoryInfo;
var
  Proc: THandle;
  Mbi: TMemoryBasicInformation;
  Address: QWord;
  Size: Int64;
  Err: DWORD;
begin
  Result := Default(TMyProcessMemoryInfo);
  Size := 0;
  if (Trim(ASize) <> '') and (not TryStrToInt64(Trim(ASize), Size) or (Size < 0)) then
    raise Exception.CreateFmt(STR_PROC_BAD_SIZE, [ASize]);
  // before the question: nothing to ask about without a process
  case LookUpProcess(AProcess, Result.cPID, Result.szProc) of
    0: raise Exception.CreateFmt(STR_PROC_NOT_RUNNING, [AProcess]);
    1: ;
  else
    raise Exception.CreateFmt(STR_PROC_SEVERAL, [AProcess]);
  end;
  if not TryStrToQWord(Trim(AAddress), Address) then
    raise Exception.CreateFmt(STR_PROC_NO_MEMORY, [Result.szProc, AAddress]);
  PermitCheck(ceProcessRead, ProcessTarget(Result.cPID));
  EnablePrivilege(SE_DEBUG_NAME, True);
  try
    Proc := OpenProcess(PROCESS_QUERY_INFORMATION, False, Result.cPID);
    Err := GetLastError;
  finally
    EnablePrivilege(SE_DEBUG_NAME, False);
  end;
  if (Proc = 0) and (Err = ERROR_ACCESS_DENIED) and not IsElevated then
    raise Exception.Create(STR_PROC_NEED_ADMIN);
  if Proc = 0 then
    RaiseLastOSError(Err);
  try
    if (VirtualQueryEx(Proc, Pointer(PtrUInt(Address)), Mbi, SizeOf(Mbi)) = 0) or
      (Mbi.State <> MEM_COMMIT) then
      raise Exception.CreateFmt(STR_PROC_NO_MEMORY, [Result.szProc,
        IntToHex(Address, ADDRESS_DIGITS)]);
  finally
    CloseHandle(Proc);
  end;
  if Size = 0 then
    Size := CheckMaxMemSize(PtrUInt(Mbi.BaseAddress) + Mbi.RegionSize - Address);
  Result._BaseAddress := Pointer(PtrUInt(Address));
  Result._MaxBlockSize := Size;
  Result._Protect := Mbi.Protect;
  Result._State := Mbi.State;
  Result._Type_9 := Mbi._Type;
  Result.bIsUtf16 := AUtf16;
  Result.StartTime := ProcessStartTime(Result.cPID);
end;

function ProcessStartTime(const PID: Cardinal): Int64;
var
  h: THandle;
  ftCreate, ftExit, ftKernel, ftUser: TFileTime;
begin
  Result := 0;
  h := OpenProcess(PROCESS_QUERY_LIMITED_INFORMATION, False, PID);
  if h <> 0 then
  try
    if GetProcessTimes(h, ftCreate, ftExit, ftKernel, ftUser) then
      Result := Int64(ftCreate);
  finally
    CloseHandle(h);
  end;
end;

function ReadProcMemory(var Buffer; const pID: Cardinal; const Addr: PtrUInt; const Count: PtrUInt): boolean;
var
  hProc: THandle;
  cRead: PtrUInt;
  Err: DWORD;
begin
  PermitCheck(ceProcessRead, ProcessTarget(pID));
  Result := False;
  Err := 0;
  EnablePrivilege(SE_DEBUG_NAME, True);
  try
    hProc := OpenProcess(PROCESS_QUERY_INFORMATION or PROCESS_VM_OPERATION or
      PROCESS_VM_READ or PROCESS_VM_WRITE, False, pId);
    if hProc = 0 then
      Err := GetLastError
    else
    try
      if not ReadProcessMemory(hProc, Pointer(Addr), @Buffer, Count, cRead) then
        Err := GetLastError
      else if cRead = Count then
        Result := True
      else
        Err := ERROR_PARTIAL_COPY;
    finally
      CloseHandle(hProc);
    end;
  finally
    EnablePrivilege(SE_DEBUG_NAME, False);
  end;
  // the error of windows for the caller: CloseHandle and EnablePrivilege
  // after it may have changed it
  if not Result then
    SetLastError(Err);
end;

function WriteProcMemory(const Buffer; const pID: Cardinal; const Addr: PtrUInt; const Count: PtrUInt):
  boolean;
var
  hProc: THandle;
  cWritten: PtrUInt;
  Err: DWORD;
begin
  PermitCheck(ceProcessWrite, ProcessTarget(pID));
  Result := False;
  Err := 0;
  EnablePrivilege(SE_DEBUG_NAME, True);
  try
    hProc := OpenProcess(PROCESS_QUERY_INFORMATION or PROCESS_VM_OPERATION or
      PROCESS_VM_READ or PROCESS_VM_WRITE, False, pId);
    if hProc = 0 then
      Err := GetLastError
    else
    try
      if not WriteProcessMemory(hProc, Pointer(Addr), @Buffer, Count, cWritten) then
        Err := GetLastError
      else if cWritten = Count then
        Result := True
      else
        Err := ERROR_PARTIAL_COPY;
    finally
      CloseHandle(hProc);
    end;
  finally
    EnablePrivilege(SE_DEBUG_NAME, False);
  end;
  // as in ReadProcMemory
  if not Result then
    SetLastError(Err);
end;

{ Err: the error of windows; 0 (a failure windows gave no reason for) shows
  the message without a detail, instead of nothing over an empty preview }
procedure TdlgOpenProcess.StatusBarError(Err: DWORD);
var
  LastError: DWORD;
begin
  LastError := Err;
  if LastError = 0 then
  begin
    SetStatus(STR_PROC_CANNOT_READ);
    Exit;
  end;
  if (LastError = ERROR_ACCESS_DENIED) and not IsElevated then
    SetStatus(STR_PROC_CANNOT_READ, STR_PROC_NEED_ADMIN)
  else
    SetStatus(STR_PROC_CANNOT_READ, Format(SOSError, [LastError,
      SysErrorMessage(LastError)]));
end;

procedure TdlgOpenProcess.SetStatus(const AText: string; const ADetail: string = '');
begin
  // a process that cannot be read shows an empty state in place of the
  // preview, which has nothing to show then
  StatusBar1.Caption := AText;
  StatusBar1.Detail := ADetail;
  StatusBar1.Visible := AText <> '';
  THHexEditor1.Visible := AText = '';
end;

procedure TdlgOpenProcess.SetDataSize(const cnt: Int64);
begin
  with THHexEditor1 do
  try
    ReadOnlyView := False;
    CheckDataSize(cnt);
    DataSize := cnt;
  finally
    ReadOnlyView := True;
    ResetUndo;
  end;
end;

procedure TdlgOpenProcess.lvMemAdvancedCustomDrawItem(
  Sender: TCustomListView; Item: TListItem; State: TCustomDrawState;
  Stage: TCustomDrawStage; var DefaultDraw: Boolean);
begin
  try
    if Assigned(Item) and (Item.SubItems.Count > 0) then
      if Int64(PtrUInt(Item.SubItems.Objects[0])) > DEF_PROCESS_MEM_MAX then
        // over the limit: marked in the warning colour of the design
        Sender.Canvas.Brush.Color := THTheme.WarnBack;
  except
  end;
end;

procedure TdlgOpenProcess.edLimitChange(Sender: TObject);
begin
  if DEF_PROCESS_MEM_MAX <> (edLimit.Value * Int64(1024 * 1024)) then
  begin
    DEF_PROCESS_MEM_MAX := edLimit.Value * Int64(1024 * 1024);
    lvMem.Repaint;
  end;
end;

end.
