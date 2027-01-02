(*
  Tiny Hexer - base class of the scripts: values, functions and files
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

unit uPlugins;

{$MODE DELPHI}

interface
uses
  THFloat80,
  Windows, SysUtils, classes, Generics.Collections, Math, uScriptInt, uExpression, uCmdEffect, uLog, THFileGate;

const
  PLUGIN_ERROR_NONE = 0; // no error
  PLUGIN_ERROR_UNKNOWN = 1; // unknown error
  PLUGIN_ERROR_HANDLER = 2; // unassigned function handler (internal error)
  PLUGIN_ERROR_FILE_CANNOT_WRITE = 3; // cannot write to the specified file
  PLUGIN_ERROR_FILE_CANNOT_READ = 4; // cannot read from the given file
  PLUGIN_ERROR_FILE_NOT_OPEN = 5; // cannot open file / file is not open
  PLUGIN_ERROR_PROPERTY = 6; // unknown property
  PLUGIN_ERROR_TYPE = 7; // invalid type (type mismatch error)
  PLUGIN_ERROR_PARAMS = 8; // invalid (amount of) parameters to command/function
  PLUGIN_ERROR_VAR_READONLY = 9; // readonly variable or function
  PLUGIN_ERROR_FILEMODE = 10; // invalid file mode string
  PLUGIN_ERROR_FLOAT = 11; // floating point error

type
  TPluginVarTag = record
    HasTag: Boolean;
    Pos: int64;
    Len: int64;
  end;

  PPluginVar = ^TPluginVar;

  TPluginVar = record
    Kind: TPluginVarKind;
    _Tag: TPluginVarTag;
    T_Value: string;
    case TPluginVarKind of
      vkChar: (C_Value: Char);
      vkByte: (B_Value: Byte);
      vkWord: (W_Value: Word);
      vkLongWord: (L_Value: LongWord);
      vkSigQWord: (SQ_Value: Int64);
      vkFile: (F_Value: Int64);
      vkVarRef: (R_Value: PPluginVar);
      vkDouble: (FD_Value: Double);
      vkSingle: (FS_Value: Single);
      vkExtended: (FE_Value: TFloat80);
      vkSigByte: (SB_Value: ShortInt);
      vkSigWord: (SW_Value: SmallInt);
      vkSigLongWord: (SL_Value: LongInt);
      vkQWord: (Q_Value: QWord);
  end;

  TPluginVars = array of TPluginVar;

  TPluginHeapVar = record
    _Index: integer;
    _Var: TPluginVar;
  end;
  TPluginHeap = array of TPluginHeapVar;

  TPluginFileMode = (pfmCreate, pfmWrite, pfmRead);
  TPluginFileModes = set of TPluginFileMode;


  POpenPluginFile = ^TOpenPluginFile;
  TOpenPluginFile = record
    __IsSpec: Boolean;
    __Handle: THandle;
    __Stream: TGateBufStream;
    __FName: array[0..MAX_PATH*2] of Char;
  end;

  TOpenPluginFiles = array of TOpenPluginFile;

  TCustomPlugin = class;

  TPluginFunc = procedure(Sender: TCustomPlugin; const Args: TPluginVars;
    var AVar: TPluginVar) of object;
  TPluginSetVar = procedure(Sender: TCustomPlugin; const Arg: TPluginVar) of object;
  TPluginProc = procedure(Sender: TCustomPlugin; const Proc: string;
    const Args: TPluginVars) of object;

  TPluginExtFunc = record
    FuncName: string;
    MinParams,
      MaxParams: integer;
    GetFunc: TPluginFunc;
    SetFunc: TPluginSetVar;
    ResultKind: TPluginVarKind;
    // what it does (uCmdPermit); SetEffects: setting it
    Effects, SetEffects: TCmdEffects;
  end;

  TPluginExtFuncs = array of TPluginExtFunc;

  // upper case name -> its index
  TNameIndex = TDictionary<string, Integer>;


  TPluginSetEvents = procedure(Plugin: TCustomPlugin) of object;

  TPluginProgressEvent = procedure(Sender: TObject; Progress: Byte;
    var DoCancel: boolean) of object;
  TPluginReadFile = procedure(Sender: TCustomPlugin; const Handle: THandle;
    var Buffer; const cSize: Cardinal; var cRead: Cardinal) of object;
  TPluginWriteFile = procedure(Sender: TCustomPlugin; const Handle: THandle;
    const Buffer; const cSize: Cardinal; var cWritten: Cardinal) of object;
  TPluginOpenFile = procedure(Sender: TCustomPlugin; const FName: string; const Disp:
    TPluginFileModes; var Handle: THandle) of object;
  TPluginCloseFile = procedure(Sender: TCustomPlugin; const Handle: THandle) of
    object;
  TPluginSeekFile = procedure(Sender: TCustomPlugin; const Handle: THandle; const
    Offset: Int64; const View: Integer; var Position: Int64) of object;
  TPluginGetFileHandle = procedure(Sender: TCustomPlugin;
    const Handle: THandle; var ResHandle: THandle) of object;
  TPluginGetFileProp = procedure(Sender: TCustomPlugin; const Handle: THandle; const
    PropName: string; var Data: TPluginVar) of object;
  TPluginSetFileProp = procedure(Sender: TCustomPlugin; const Handle: THandle; const
    PropName: string; const Data: TPluginVar) of object;
  { what setting this property does, [] if that is not known, and what is behind
    the handle, for the question }
  TPluginFilePropEffect = procedure(Sender: TCustomPlugin; const Handle: THandle; const
    PropName: string; out Effects: TCmdEffects; out Target: string) of object;
  TPluginSetFileSize = procedure(Sender: TCustomPlugin; const Handle: THandle; const
    NewSize: int64) of object;
  TPluginGetFileBuffer = procedure(Sender: TCustomPlugin; const Handle: THandle;
    var Buffer: Pointer; var Size: Int64) of object;

  TPluginGetFileLineAt = procedure(Sender: TCustomPlugin; const Handle: THandle;
    const Offset: Int64; var sOffs, sHex: string; var sChars: widestring ) of object;
  TPluginGetFileColorsAt = procedure(Sender: TCustomPlugin; const Handle: THandle;
    const Offset, Start: Int64; const CharPane: boolean; var Fore, Back: cardinal)
      of object;

  TCustomPlugin = class(TObject)
  private

    FExternalGetFileLineAt: TPluginGetFileLineAt;
    FExternalGetFileColorsAt: TPluginGetFileColorsAt;

    FExtFuncs: TPluginExtFuncs;
    // the names in FExtFuncs: searched for every name of a script
    FExtIndex: TNameIndex;
    FExternalScriptProc: TPluginProc;
    FProgress: Byte;
    FExternalReadFile: TPluginReadFile;
    FExternalWriteFile: TPluginWriteFile;
    FExternalOpenFile: TPluginOpenFile;
    FExternalGetFileHandle: TPluginGetFileHandle;
    FExternalCloseFile: TPluginCloseFile;
    FExternalSeekFile: TPluginSeekFile;
    FExternalGetFileBuffer: TPluginGetFileBuffer;
    FExternalGetFileProp: TPluginGetFileProp;
    FExternalSetFileProp: TPluginSetFileProp;
    FExternalFilePropEffect: TPluginFilePropEffect;
    FExternalSetFileSize: TPluginSetFileSize;

    FExternalProgress: TPluginProgressEvent;
    FOpenFiles: TOpenPluginFiles;


    function DoOpenSpecialFile(const SName: string;
      const Disp: TPluginFileModes): THandle;
    procedure DoCloseSpecialFile(const Handle: THandle);
  protected
    FNumberBase: Byte;
    FNumberPrefix,
      FNumberSuffix: string;
    FErrorFile: string;
    FErrorLine,
      FLastErrorLine,
      FErrorNumber: integer;
    FErrorMessage: string;
    procedure InvalidateProgress;
    function MaxRead(const F: Cardinal; var Buffer; const size, limit: cardinal): Cardinal;
    procedure CheckRead(const F: Cardinal; var Buffer; const size: cardinal);
    procedure CheckMaxRead(const F: Cardinal; var Buffer; const size, limit: cardinal);
    procedure CheckReadError(const F: Cardinal);
    procedure CheckWrite(const F: Cardinal; const Buffer; const size: cardinal);
    procedure CheckWriteError(const F: Cardinal);

    function DoWriteFileBuffer(const F: Integer; const Buffer; const CSize:
      Cardinal): Cardinal;
    function DoReadFileBuffer(const F: Integer; var Buffer; const CSize:
      Cardinal): Cardinal;
    procedure CloseFiles;

    procedure DoGetFileLineAt(const F: Integer; const Offset: Int64;
      var sOffs, sHex: string; var sChars: widestring);
    procedure DoGetFileColorsAt(const F: integer; const Offset, Start: Int64;
      const Chars: boolean; var Fore, Back: Cardinal);

    procedure DoCloseFile(const Index: integer);
    function DoSeekFile(const F: integer; const Offset: Int64;
      const View: Integer): Int64;
    function DoGetFileHandle(const F: integer): THandle;
    procedure DoGetFileBuffer(const F: integer; var Buffer: Pointer; var Size: Int64);
    function DoWriteFileData(const F: Integer; Buffer: Pointer;
      const Size: Int64): Int64;
    function DoWriteFileToFile(const F, Source: Integer; out Size: Int64): Int64;
    procedure DoSetFileProperty(const F: integer; const PropName: string; const
      Data: TPluginVar);
    // asks the gate first: with the effect of the target if it names one
    procedure PermitFileProperty(const F: integer; const PropName: string);
    procedure DoSetFileSize(const F: integer; const NewSize: Int64);
    procedure DoGetFileProperty(const F: integer; const PropName: string; var
      Res: TPluginVar);
    // valid until the next file is opened
    function DoGetOpenFile(const F: integer): POpenPluginFile;
    function DoOpenFile(const Name: string; const Disp: TPluginFileModes): integer;

    procedure UnassignedHandler(const Handler: string);
    function IndexOfExtFunc(const Name: string): integer;
    function CheckExtFuncParamCount_RetKind(Func, Params: integer): TPluginVarKind;
    procedure DoExternalProc(const Name: string; const Params: TPluginVars);
    function DoExternalFunction(const Func: integer;
      const Params: TPluginVars): TPluginVar; overload;
    function DoExternalFunction(const Func: string;
      const Params: TPluginVars): TPluginVar; overload;
    procedure DoExternalSetVar(const Func: integer; const Param: TPluginVar); overload;
    procedure DoExternalSetVar(const Func: string; const Param: TPluginVar); overload;

    procedure ReadOnlyVarError(const Func: string);
    procedure DoProcessMessages; virtual; abstract;
    function GetFileDisposition(const Access: string): TPluginFileModes;
    function FormatNumber(const Number: int64; const Size: integer): string; overload;
    function FormatNumber(const Number: int64; const Base, Size: integer; const Prefix, Suffix: string): string; overload;
    function GetVarSize(const FVar: TPluginVar): integer;

  public
    // the number of the window that the last command of the program (CMD.) has opened, 0: none
    CommandWindow: Integer;
    constructor Create; dynamic;
    destructor Destroy; override;
    procedure TypeMismatchError;
    procedure FloatError;
    procedure FuncParamCountError(const Func: string; const Line: integer);
    function Var2Text(const VIn: TPluginVar): string;
    // a SINGLE, DOUBLE or EXTENDED
    function FloatVarText(const VIn: TPluginVar; Short: Boolean): string;
    { a parameter of EXTERN ACommand (upper case) as the text the command gets;
      the guard for ai tools (uScript) has to see the same as the command }
    function ExternalArg(const ACommand: string; const V: TPluginVar): string;
    function IsOrdinalVar(const V: TPluginVar): boolean;
    function TextVarValue(const FVar: TPluginVar): string;
    function RefVarValue(const FVar: TPluginVar): PPluginVar;
    function OrdinalVarValue(const FVar: TPluginVar): Int64;
    function CountVarValue(const V: TPluginVar): Integer;
    // for calculations, a QWORD without a sign
    function ScriptIntValue(const FVar: TPluginVar): TScriptInt;
    // always decimal
    function OrdinalToStr(const FVar: TPluginVar): string;
    function FloatVarValue(const FVar: TPluginVar): TFloat80;
    procedure DoShowProgress(const Max, Current: int64);
    // for functions of the program: EAbort if the user cancels
    procedure ShowProgress(const Max, Current: int64);
    procedure HideProgress;
    procedure Error(const ErrMsg, Param: string; const ErrNum: integer);
      overload;
    procedure Error(const ErrMsg: string; const Param, ErrNum: integer);
      overload;
    procedure Error(const ErrMsg: string; const ErrNum: integer); overload;
    property ErrorLine: integer read FErrorLine;
    // '': the script is a text
    property ErrorFile: string read FErrorFile;
    property ErrorNumber: integer read FErrorNumber;
    property ErrorMessage: string read FErrorMessage;
    property OnProgress: TPluginProgressEvent read FExternalProgress write
      FExternalProgress;
    property OnReadFile: TPluginReadFile read FExternalReadFile write
      FExternalReadFile;
    property OnWriteFile: TPluginWriteFile read FExternalWriteFile write
      FExternalWriteFile;
    property OnOpenFile: TPluginOpenFile read FExternalOpenFile write
      FExternalOpenFile;
    property OnCloseFile: TPluginCloseFile read FExternalCloseFile write
      FExternalCloseFile;
    property OnSeekFile: TPluginSeekFile read FExternalSeekFile write
      FExternalSeekFile;
    property OnGetFileProp: TPluginGetFileProp read FExternalGetFileProp write
      FExternalGetFileProp;
    property OnSetFileProp: TPluginSetFileProp read FExternalSetFileProp write
      FExternalSetFileProp;
    property OnFilePropEffect: TPluginFilePropEffect read FExternalFilePropEffect write
      FExternalFilePropEffect;
    property OnSetFileSize: TPluginSetFileSize read FExternalSetFileSize write
      FExternalSetFileSize;
    property OnProc: TPluginProc read FExternalScriptProc
      write FExternalScriptProc;
    property OnGetFileBuffer: TPluginGetFileBuffer read FExternalGetFileBuffer
      write FExternalGetFileBuffer;

    property OnGetFileLineAt: TPluginGetFileLineAt read FExternalGetFileLineAt
      write FExternalGetFileLineAt;
    property OnGetFileColorsAt: TPluginGetFileColorsAt read FExternalGetFileColorsAt
      write FExternalGetFileColorsAt;
    property OnGetFileHandle: TPluginGetFileHandle read FExternalGetFileHandle
      write FExternalGetFileHandle;
    procedure ClearExtFuncs;
    // AEffects is mandatory: what the function does; ASetEffects: what
    // setting it does, [] is the same
    function AddExtFunc(const AFunc: string; MinP, MaxP: integer;
      ResKind: TPluginVarKind; ReadProc: TPluginFunc;
      WriteProc: TPluginSetVar; AEffects: TCmdEffects;
      ASetEffects: TCmdEffects = []): integer;
    function ExtFuncName(Index: integer): string;
  end;

  { a file as scripts open it (FILEOPEN): on disk, '::current', '::clipboard',
    '::browser' ..., to read, for functions of the program that a script calls.
    errors are those of the script (EPlugin) }
  TPluginFile = class(TStream)
  private
    FPlugin: TCustomPlugin;
    FIndex: Integer;       // -1: not open
  public
    // AMode: as for FILEOPEN
    constructor Create(APlugin: TCustomPlugin; const AName, AMode: string);
    destructor Destroy; override;
    function Read(var Buffer; Count: Longint): Longint; override;
    function Seek(const Offset: Int64; Origin: TSeekOrigin): Int64; override;
    // properties as in FILEGETPROP
    function OrdProp(const AName: string): Int64;
    function TextProp(const AName: string): string;
    // '::current' ..., no file on disk
    function IsSpecial: Boolean;
  end;

  EPlugin = class(EKnown)
  public
    ErrorNumber: integer;
    ErrorLine: integer;
    constructor Create(const Msg: string);
    constructor Create_Error(const Msg: string; const Number, Line: integer);
    constructor Create_ErrorFmt(const Fmt: string; const Args: array of const;
      const Number, Line: integer);
  end;

procedure ClearVariable(var AVar: TPluginVar);
// store a data position, size or count: LONGWORD while it fits
// into 32 bits, signed 64 bits above
procedure SetPositionVar(var AVar: TPluginVar; const Value: Int64);
procedure ClearVariables(var AVars: TPluginVars); overload;
procedure ClearVariables(var AVars: TPluginHeap); overload;

implementation
uses
  StrUtils, THHexEditor, THDataTypes, uUtils,
  uPermit, uCmdPermit, THClipGate;

resourcestring

  STR_PLUGIN_ERR_HANDLER =
    'Unassigned handler %s';

  STR_PLUGIN_ERR_CANNOT_WRITEF =
    'Cannot write to file "%s"';

  STR_PLUGIN_ERR_CANNOT_READF =
    'Cannot read from file "%s"';

  STR_PLUGIN_ERR_FILE_NOT_OPENF =
    'File "%s" not open';

  STR_PLUGIN_ERR_CANNOT_WRITEN =
    'Cannot write to file %d';

  STR_PLUGIN_ERR_CANNOT_READN =
    'Cannot read from file %d';

  STR_PLUGIN_ERR_FILE_NOT_OPENN =
    'File %d not open';

  STR_PLUGIN_ERR_CANNOT_READ_BOUND =
    'Error reading from file %d: amount of data to read is too large';

  STR_PLUGIN_ERR_FILE_CANNOT_OPEN =
    'Cannot open file "%s"';

  STR_PLUGIN_ERR_UNKNOWN_PROPERTY =
    'Unknown file property "%s"';

  STR_PLUGIN_ERR_TYPEMISMATCH =
    'Type mismatch';

  STR_PLUGIN_ERR_FUNC_PARAMCOUNT =
    'Invalid number of parameters for function %s';

  STR_PLUGIN_ERR_READONLYVAR =
    'Variable %s is readonly';

  STR_PLUGIN_ERR_INV_FILEMODE =
    'Invalid file mode %s';

  STR_PLUGIN_ERR_FLOAT =
    'Floating point error';

{ TCustomPlugin }

constructor TCustomPlugin.Create;
begin
  inherited;
  FExtFuncs := nil;
  FExtIndex := TNameIndex.Create;
  FOpenFiles := nil;
  FNumberBase := 10;
  FNumberPrefix := '';
  FNumberSuffix := '';
  FErrorLine := -1;
end;

destructor TCustomPlugin.Destroy;
begin
  CloseFiles;
  FOpenFiles := nil;
  FExtIndex.Free;
  inherited;
end;

procedure TCustomPlugin.UnassignedHandler(const Handler: string);
begin
  Error(STR_PLUGIN_ERR_HANDLER, Handler, PLUGIN_ERROR_HANDLER);
end;

function TCustomPlugin.DoWriteFileBuffer(const F: Integer; const Buffer;
  const CSize: Cardinal): Cardinal;
var
  fi: POpenPluginFile;
begin
  if CSize <> 0 then
  begin
    fi := DoGetOpenFile(F);
    if fi.__IsSpec then
    begin
      if not Assigned(FExternalWriteFile) then
        UnAssignedHandler('OnWriteFile')
      else
        FExternalWriteFile(self, Fi.__Handle, Buffer, CSize, Result);
    end
    else
    try
      Result := fi.__Stream.Write(Buffer, CSize);
    except
      Error(STR_PLUGIN_ERR_CANNOT_WRITEF, fi.__FName, PLUGIN_ERROR_FILE_CANNOT_WRITE);
    end;
  end
  else
    Result := 0;
end;

function TCustomPlugin.MaxRead(const F: Cardinal; var Buffer; const size, limit: cardinal): Cardinal;
begin
  Result := 0;
  if size > limit then
    Error(STR_PLUGIN_ERR_CANNOT_READ_BOUND, f, PLUGIN_ERROR_FILE_CANNOT_READ)
  else
    Result := DoReadFileBuffer(f, buffer, size);
end;

function TCustomPlugin.DoReadFileBuffer(const F: Integer; var Buffer;
  const CSize: Cardinal): Cardinal;
var
  Fi: POpenPluginFile;
begin
  if CSize <> 0 then
  begin
    fi := DoGetOpenFile(F);
    if fi.__IsSpec then
    begin
      if not Assigned(FExternalReadFile) then
        UnAssignedHandler('OnReadFile')
      else
        FExternalReadFile(self, fi.__Handle, Buffer, CSize, Result);
    end
    else
    try
      Result := fi.__Stream.Read(Buffer, CSize);
    except
      Error(STR_PLUGIN_ERR_CANNOT_READF, fi.__FName, PLUGIN_ERROR_FILE_CANNOT_READ);
    end;
  end
  else
    Result := 0;
end;

procedure TCustomPlugin.DoGetFileLineAt(const F: Integer; const Offset: Int64;
      var sOffs, sHex: string; var sChars: widestring);
var
  Fi: POpenPluginFile;
begin
  fi := DoGetOpenFile(F);
  if fi.__IsSpec then
  begin
    if not Assigned(FExternalGetFileLineAt) then
      UnAssignedHandler('OnGetFileLineAt')
    else
    begin
      FExternalGetFileLineAt(self, fi.__Handle, Offset, sOffs, sHex, sChars);
    end;
  end
  else
    Error(STR_PLUGIN_ERR_CANNOT_READF, fi.__FName, PLUGIN_ERROR_FILE_CANNOT_READ);
end;

procedure TCustomPlugin.DoGetFileColorsAt(const F: integer; const Offset,
  Start: Int64; const Chars: boolean; var Fore, Back: Cardinal);
var
  Fi: POpenPluginFile;
begin
  fi := DoGetOpenFile(F);
  if fi.__IsSpec then
  begin
    if not Assigned(FExternalGetFileColorsAt) then
      UnAssignedHandler('OnGetFileColorsAt')
    else
      FExternalGetFileColorsAt(self, fi.__Handle, Offset, Start,
        Chars, Fore, Back);
  end
  else
    Error(STR_PLUGIN_ERR_CANNOT_READF, fi.__FName, PLUGIN_ERROR_FILE_CANNOT_READ);
end;


procedure TCustomPlugin.CloseFiles;
var
  i: integer;
  First: TObject;
begin
  First := nil;
  for i := 0 to High(FOpenFiles) do
    if FOpenFiles[i].__Handle <> INVALID_HANDLE_VALUE then
    try
      DoCloseFile(i);
    except
      // the others are closed, too; the first error is the one to tell
      if First = nil then
        First := TObject(AcquireExceptionObject);
    end;
  FOpenFiles := nil;
  if First <> nil then
    raise First;
end;

function TCustomPlugin.DoGetOpenFile(const F: integer): POpenPluginFile;
begin
  if (F < 0) or (Length(FOpenFiles) <= F) then
    Error(STR_PLUGIN_ERR_FILE_NOT_OPENN, F, PLUGIN_ERROR_FILE_NOT_OPEN);
  Result := @FOpenFiles[F];
  if Result.__Handle = INVALID_HANDLE_VALUE then
    Error(STR_PLUGIN_ERR_FILE_NOT_OPENF, Result.__FName, PLUGIN_ERROR_FILE_NOT_OPEN);
end;

procedure TCustomPlugin.Error(const ErrMsg, Param: string;
  const ErrNum: integer);
begin
  raise EPlugin.Create_ErrorFmt(ErrMsg, [Param], ErrNum, FErrorLine);
end;

procedure TCustomPlugin.Error(const ErrMsg: string; const Param,
  ErrNum: integer);
begin
  raise EPlugin.Create_ErrorFmt(ErrMsg, [Param], ErrNum, FErrorLine);
end;

procedure TCustomPlugin.Error(const ErrMsg: string; const ErrNum: integer);
begin
  raise EPlugin.Create_Error(ErrMsg, ErrNum, FErrorLine);
end;

function TCustomPlugin.DoOpenSpecialFile(const SName: string; const Disp:
  TPluginFileModes): THandle;
begin
  if not Assigned(FExternalOpenFile) then
    UnassignedHandler('OnOpenFile')
  else
    FExternalOpenFile(self, SName, Disp, Result);
end;

procedure TCustomPlugin.DoCloseFile(const Index: integer);
begin
  if (Index < 0) or (Index >= Length(FOpenFiles)) then
    Error(STR_PLUGIN_ERR_FILE_NOT_OPENN, Index, PLUGIN_ERROR_FILE_NOT_OPEN)
  else
    if (FOpenFiles[Index].__Handle = INVALID_HANDLE_VALUE) then
      Error(STR_PLUGIN_ERR_FILE_NOT_OPENF, FOpenFiles[Index].__FName,
        PLUGIN_ERROR_FILE_NOT_OPEN)
  else
    with FOpenFiles[Index] do
    begin
      // closed in any case; an error while closing (writing the last data)
      // reaches the script instead of getting lost
      try
        if __IsSpec then
          DoCloseSpecialFile(__Handle)
        else
        try
          __Stream.Flush;
        except
          Error(STR_PLUGIN_ERR_CANNOT_WRITEF, __FName, PLUGIN_ERROR_FILE_CANNOT_WRITE);
        end;
      finally
        FreeAndNil(__Stream);
        __Handle := INVALID_HANDLE_VALUE;
      end;
    end;
end;

procedure TCustomPlugin.DoCloseSpecialFile(const Handle: THandle);
begin
  if not Assigned(FExternalCloseFile) then
    UnassignedHandler('OnCloseFile')
  else
    FExternalCloseFile(self, Handle);
end;

function TCustomPlugin.DoSeekFile(const F: integer; const Offset: Int64;
  const View: Integer): Int64;
var
  FH: POpenPluginFile;
begin
  FH := DoGetOpenFile(F);
  with FH^ do
    if __IsSpec then
    begin
      if not Assigned(FExternalSeekFile) then
      begin
        UnAssignedHandler('OnSeekFile');
        Result := 0;
      end
      else
      begin
        FExternalSeekFile(self, __Handle, Offset, View, Result);
      end;
    end
    else
      Result := __Stream.Seek(Offset, TSeekOrigin(View));
end;

function TCustomPlugin.DoGetFileHandle(const F: integer): THandle;
var
  FH: POpenPluginFile;
begin
  FH := DoGetOpenFile(F);
  with FH^ do
    if __IsSpec then
    begin
      if not Assigned(FExternalGetFileHandle) then
        Result := INVALID_HANDLE_VALUE
      else
      begin
        FExternalGetFileHandle(self, __Handle, Result);
      end;
    end
    else
    begin
      __Stream.Flush;
      Result := __Stream.Handle;
    end;
end;

procedure TCustomPlugin.DoGetFileBuffer(const F: integer; var Buffer: Pointer; var Size: Int64);
var
  FH: POpenPluginFile;
begin
  FH := DoGetOpenFile(F);
  with FH^ do
    if __IsSpec then
    begin
      if not Assigned(FExternalGetFileBuffer) then
        UnAssignedHandler('OnGetFileBuffer')
      else
        FExternalGetFileBuffer(self, __Handle, Buffer, Size);
    end
    else
      TypeMismatchError;
end;


function TCustomPlugin.DoWriteFileData(const F: Integer; Buffer: Pointer;
  const Size: Int64): Int64;
const
  // one call of DoWriteFileBuffer takes 32 bits of size
  CHUNK = $40000000;
var
  n, w: Cardinal;
begin
  Result := 0;
  while Result < Size do
  begin
    if Size - Result > CHUNK then
      n := CHUNK
    else
      n := Cardinal(Size - Result);
    w := DoWriteFileBuffer(F, PByte(Buffer)[Result], n);
    Inc(Result, w);
    if w <> n then
      Break;
  end;
end;

{ the whole contents of Source, from its memory. When F is in memory too, it may
  be the same one: growing it moves or overwrites what is still to be written }
function TCustomPlugin.DoWriteFileToFile(const F, Source: Integer; out Size: Int64): Int64;
var
  Buf, Copied: Pointer;
begin
  Buf := nil;
  Size := 0;
  DoGetFileBuffer(Source, Buf, Size);
  if not DoGetOpenFile(F).__IsSpec then
    Exit(DoWriteFileData(F, Buf, Size));
  GetMem(Copied, Size);
  try
    Move(Buf^, Copied^, Size);
    Result := DoWriteFileData(F, Copied, Size);
  finally
    FreeMem(Copied);
  end;
end;

procedure TCustomPlugin.DoSetFileSize(const F: integer; const NewSize: Int64);
var
  FH: POpenPluginFile;
  OldPos: Int64;
begin
  FH := DoGetOpenFile(F);
  with FH^ do
    if __IsSpec then
    begin
      if not Assigned(FExternalSetFileSize) then
        UnAssignedHandler('OnSetFileSize')
      else
        FExternalSetFileSize(self, __Handle, NewSize);
    end
    else
    begin
      // FileTruncate of the rtl takes -1 for a valid position and cuts the
      // file at the current position, so a negative size never reaches it
      if NewSize < 0 then
        Error(STR_PLUGIN_ERR_CANNOT_WRITEF, __FName, PLUGIN_ERROR_FILE_CANNOT_WRITE);
      OldPos := __Stream.Position;
      try
        __Stream.Size := NewSize;
      except
        // a failed SetEndOfFile leaves the file pointer at NewSize
        try
          __Stream.Position := OldPos;
        except
        end;
        // like DoWriteFileBuffer: a file opened to read only or an impossible
        // size gives the plugin error, not the error of the rtl
        Error(STR_PLUGIN_ERR_CANNOT_WRITEF, __FName, PLUGIN_ERROR_FILE_CANNOT_WRITE);
      end;
    end;
end;

procedure TCustomPlugin.PermitFileProperty(const F: integer; const PropName: string);
var
  Effects: TCmdEffects;
  E: TCmdEffect;
  Target: string;
begin
  // the same as FILESEEK
  if SameText(PropName, 'position') then
    Exit;
  Effects := [];
  Target := 'a file or editor';
  // a handle that is not open stays unknown; setting the property reports it
  if (F >= 0) and (F < Length(FOpenFiles)) and
    (FOpenFiles[F].__Handle <> INVALID_HANDLE_VALUE) then
    if not FOpenFiles[F].__IsSpec then
      Target := 'a file'
    else if Assigned(FExternalFilePropEffect) then
      FExternalFilePropEffect(Self, FOpenFiles[F].__Handle, AnsiUpperCase(PropName),
        Effects, Target);
  if Effects = [] then
    PermitStep('Set the property ' + PropName + ' of ' + Target, nil)
  else
    for E in Effects do
      PermitCheck(E, Target);
end;

procedure TCustomPlugin.DoSetFileProperty(const F: integer;
  const PropName: string; const Data: TPluginVar);
var
  FH: POpenPluginFile;
begin
  FH := DoGetOpenFile(F);
  case AnsiIndexText(PropName, ['position', 'size', 'clipboard']) of
    0: DoSeekFile(F, OrdinalVarValue(Data), FILE_BEGIN);
    1: DoSetFileSize(F, OrdinalVarValue(Data));
    2:
    begin
      if fh.__IsSpec then
      begin
        if not Assigned(FExternalSetFileProp) then
          UnAssignedHandler('OnSetFileProp')
        else
          FExternalSetFileProp(self, fh.__Handle, AnsiUpperCase(PropName), Data);
      end;
    end;
  else
    with FH^ do
      if __IsSpec then
      begin
        if not Assigned(FExternalSetFileProp) then
          UnAssignedHandler('OnSetFileProp')
        else
          FExternalSetFileProp(self, __Handle, AnsiUpperCase(PropName), Data);
      end
      else
        Error(STR_PLUGIN_ERR_UNKNOWN_PROPERTY, AnsiUpperCase(PropName),
          PLUGIN_ERROR_PROPERTY);
  end;
end;

procedure TCustomPlugin.DoGetFileProperty(const F: integer;
  const PropName: string; var Res: TPluginVar);
var
  FH: POpenPluginFile;
  c: Int64;
begin
  FH := DoGetOpenFile(F);
  case AnsiIndexText(PropName, ['position', 'size', 'clipboard']) of
    0:
      begin
        c := DoSeekFile(F, 0, FILE_CURRENT);
        SetPositionVar(Res, c);
        Res._Tag.HasTag := True;
        Res._Tag.Pos := c;
        Res._Tag.Len := 0;
      end;
    1:
      begin
        Res._Tag.HasTag := False;
        c := DoSeekFile(F, 0, FILE_CURRENT);
        try
          SetPositionVar(Res, DoSeekFile(F, 0, FILE_END));
        finally
          DoSeekFile(F, c, FILE_BEGIN);
        end;
      end;
    2:
      begin
        if fh.__IsSpec then
        begin
          if not Assigned(FExternalGetFileProp) then
            UnAssignedHandler('OnGetFileProp')
          else
            FExternalGetFileProp(self, fh.__Handle, AnsiUpperCase(PropName), Res);
        end
        else
        begin
          Res.Kind := vkLongWord;
          Res._Tag.HasTag := False;
          Res.L_Value := 0;
        end;
      end;
  else
    with FH^ do
      if __IsSpec then
      begin
        if not Assigned(FExternalGetFileProp) then
          UnAssignedHandler('OnGetFileProp')
        else
          FExternalGetFileProp(self, __Handle, AnsiUpperCase(PropName), Res);
      end
      else
        Error(STR_PLUGIN_ERR_UNKNOWN_PROPERTY, AnsiUpperCase(PropName),
          PLUGIN_ERROR_PROPERTY);
  end;
end;

function TCustomPlugin.FormatNumber(const Number: int64;
  const Size: integer): string;
begin
  Result := FormatNumber(Number, FNumberBase, Size, FNumberPrefix, FNumberSuffix);
end;

function TCustomPlugin.FormatNumber(const Number: int64; const Base, Size: integer;
  const Prefix, Suffix: string): string;
begin
  case Base of
     2: Result := Prefix + IntToRadixLen64(Number, Base, Size * 8) + Suffix;
     16: Result := Prefix + IntToRadixLen64(Number, Base, Size * 2) + Suffix;
  else
    if (Base = 10) and (Number < 0) and (Prefix = '') and
       (Suffix = '') then
      Result := IntToStr(Number)
    else
      Result := Prefix + IntToRadix64(Number, Base) + Suffix
  end;
end;


function TCustomPlugin.TextVarValue(const FVar: TPluginVar): string;
begin
  case FVar.Kind of
    vkText: Result := FVar.T_Value;
    vkChar: Result := FVar.C_Value;
    vkNone: Result := '';
  else
    TypeMismatchError;
  end;
end;

{ the variable a VARREF points to; a type mismatch for any other type and for
  a VARREF nothing was assigned to yet }
function TCustomPlugin.RefVarValue(const FVar: TPluginVar): PPluginVar;
begin
  Result := nil;
  if FVar.Kind = vkVarRef then
    Result := FVar.R_Value;
  if Result = nil then
    TypeMismatchError;
end;

procedure TCustomPlugin.DoShowProgress(const Max, Current: int64);
var
  b: Byte;
  FCancel: boolean;
  c: Integer;
begin
  if Assigned(FExternalProgress) then
  begin
    if (Max = -1) and (Current = -1) then
    begin
      FCancel := False;
      FExternalProgress(self, 100, FCancel);
      if FCancel then
        Abort;
    end
    else
    begin
      c := Get_Percent(Current, Max);
      if c > 100 then
        b := 101
      else
        b := c;
      if b <> FProgress then
      begin
        FProgress := b;
        FCancel := False;
        FExternalProgress(self, b, FCancel);
        if FCancel then
          Abort;
      end;
    end;
  end;
end;

function TCustomPlugin.ExternalArg(const ACommand: string; const V: TPluginVar): string;
var
  IsCmd: Boolean;
  Ref: PPluginVar;
begin
  IsCmd := Pos('CMD.', Trim(ACommand)) = 1;
  if V.Kind = vkVarRef then
  begin
    // a program command gets the value of a referenced variable
    if not IsCmd then
      Result := IntToStr(PtrUInt(V.R_Value))
    else
    begin
      Ref := RefVarValue(V);
      if (Ref^.Kind <> vkChar) and IsOrdinalVar(Ref^) then
        Result := OrdinalToStr(Ref^)
      else
        Result := Var2Text(Ref^);
    end;
  end
  // whole numbers go to a program command as decimal numbers, as the
  // command parses them, not in the number format of the script (e.g. 0x02)
  else if IsCmd and (V.Kind <> vkChar) and IsOrdinalVar(V) then
    Result := OrdinalToStr(V)
  else
    Result := Var2Text(V);
end;

function TCustomPlugin.ScriptIntValue(const FVar: TPluginVar): TScriptInt;
begin
  if FVar.Kind = vkQWord then
    Result := IntOfQWord(FVar.Q_Value)
  else
    Result := IntOf(OrdinalVarValue(FVar));
end;

function TCustomPlugin.OrdinalToStr(const FVar: TPluginVar): string;
begin
  if FVar.Kind = vkQWord then
    Result := UIntToStr(FVar.Q_Value)
  else
    Result := IntToStr(OrdinalVarValue(FVar));
end;

function TCustomPlugin.FloatVarText(const VIn: TPluginVar; Short: Boolean): string;
begin
  with VIn do
    case Kind of
      vkSingle: Result := FloatToText(FS_Value, SingleFloat, Short);
      vkDouble: Result := FloatToText(FD_Value, DoubleFloat, Short);
    else
      Result := FloatToText(FE_Value, nil, Short);
    end;
end;

function TCustomPlugin.Var2Text(const VIn: TPluginVar): string;
begin
  with VIn do
    case Kind of
      vkText: Result := T_Value;
      vkChar: Result := C_Value;
      vkByte: Result := FormatNumber(B_Value, GetVarSize(VIn));
      vkWord: Result := FormatNumber(W_Value, GetVarSize(VIn));
      vkLongWord: Result := FormatNumber(L_Value, GetVarSize(VIn));
      vkSigQWord: Result := FormatNumber(SQ_Value, GetVarSize(VIn));
      vkSigByte: Result := FormatNumber(SB_Value, GetVarSize(VIn));
      vkSigWord: Result := FormatNumber(SW_Value, GetVarSize(VIn));
      vkSigLongWord: Result := FormatNumber(SL_Value, GetVarSize(VIn));
      vkQWord:
        if (FNumberBase = 10) and (FNumberPrefix = '') and (FNumberSuffix = '') then
          Result := UIntToStr(Q_Value)
        else
          Result := FormatNumber(Int64(Q_Value), GetVarSize(VIn));
      vkSingle, vkDouble, vkExtended: Result := FloatVarText(VIn, ShortFloats);
      vkNone: Result := '';
    else
      TypeMismatchError;
    end;
end;

function TCustomPlugin.IsOrdinalVar(const V: TPluginVar): boolean;
begin
  Result := V.Kind in [vkChar, vkByte, vkWord, vkLongWord, vkSigQWord, vkSigByte, vkSigWord,
    vkSigLongWord, vkQWord];
end;

function TCustomPlugin.GetVarSize(const FVar: TPluginVar): integer;
begin
  case FVar.Kind of
    vkChar: Result := sizeof(Char);
    vkByte: Result := sizeof(Byte);
    vkWord: Result := sizeof(Word);
    vkLongWord: Result := sizeof(LongWord);
    vkSigQWord: Result := sizeof(int64);
    vkSigByte: Result := sizeof(ShortInt);
    vkSigWord: Result := sizeof(SmallInt);
    vkSigLongWord: Result := sizeof(LongInt);
    vkQWord: Result := sizeof(QWord);
    vkText: Result := Length(FVar.T_Value);
    vkSingle: Result := sizeof(single);
    vkDouble: Result := sizeof(double);
    vkExtended: Result := sizeof(TFloat80);
  else
    Result := 0;
  end;
end;

{ a position, length or count for a text or a list: whatever is larger than an
  Integer is behind the end anyway and must not wrap around to a small one }
function TCustomPlugin.CountVarValue(const V: TPluginVar): Integer;
begin
  if (V.Kind = vkQWord) and (V.Q_Value > High(Integer)) then
    Result := High(Integer)
  else
    Result := EnsureRange(OrdinalVarValue(V), -High(Integer), High(Integer));
end;

function TCustomPlugin.OrdinalVarValue(const FVar: TPluginVar): Int64;
begin
  case FVar.Kind of
    vkChar: Result := Ord(FVar.C_Value);
    vkByte: Result := FVar.B_Value;
    vkWord: Result := FVar.W_Value;
    vkLongWord: Result := FVar.L_Value;
    vkSigQWord: Result := FVar.SQ_Value;
    vkSigByte: Result := FVar.SB_Value;
    vkSigWord: Result := FVar.SW_Value;
    vkSigLongWord: Result := FVar.SL_Value;
    vkQWord: Result := Int64(FVar.Q_Value); // the bits
    vkNone: Result := 0;
  else
    TypeMismatchError;
    Result := 0;
  end;
end;

function TCustomPlugin.FloatVarValue(const FVar: TPluginVar): TFloat80;
begin
  if FVar.Kind = vkQWord then
    Result := F80FromQWord(FVar.Q_Value)
  else if IsOrdinalVar(FVar) then
    Result := OrdinalVarValue(FVar)
  else
    case FVar.Kind of
      vkSingle: Result := FVar.FS_Value;
      vkDouble: Result := FVar.FD_Value;
      vkExtended: Result := FVar.FE_Value;
      vkNone: Result := 0;
    else
      TypeMismatchError;
      Result := 0;
    end;
end;

procedure TCustomPlugin.InvalidateProgress;
begin
  FProgress := 255;
end;

procedure TCustomPlugin.TypeMismatchError;
begin
  Error(STR_PLUGIN_ERR_TYPEMISMATCH, PLUGIN_ERROR_TYPE);
end;

procedure TCustomPlugin.FloatError;
begin
  Error(STR_PLUGIN_ERR_FLOAT, PLUGIN_ERROR_FLOAT);
end;

procedure TCustomPlugin.CheckRead(const F: Cardinal; var Buffer; const size: cardinal);
begin
  if DoReadFileBuffer(f, buffer, size) <> size then
    CheckReadError(F);
end;

procedure TCustomPlugin.CheckMaxRead(const F: Cardinal; var Buffer; const size, limit: cardinal);
begin
  if MaxRead(f, buffer, size, limit) <> size then
    CheckReadError(F);
end;

procedure TCustomPlugin.CheckReadError(const F: Cardinal);
begin
  if Int64(Length(FOpenFiles)) <= Int64(F) then
    Error(STR_PLUGIN_ERR_CANNOT_READN, F, PLUGIN_ERROR_FILE_CANNOT_READ)
  else
    Error(STR_PLUGIN_ERR_CANNOT_READF,
      FOpenFiles[F].__FName, PLUGIN_ERROR_FILE_CANNOT_READ);
end;

procedure TCustomPlugin.CheckWrite(const F: Cardinal; const Buffer; const size: cardinal);
begin
  if DoWriteFileBuffer(F, Buffer, size) <> size then
    CheckWriteError(F);
end;

procedure TCustomPlugin.CheckWriteError(const F: Cardinal);
begin
  if Int64(Length(FOpenFiles)) <= Int64(F) then
    Error(STR_PLUGIN_ERR_CANNOT_WRITEN, F, PLUGIN_ERROR_FILE_CANNOT_WRITE)
  else
    Error(STR_PLUGIN_ERR_CANNOT_WRITEF,
      FOpenFiles[F].__FName, PLUGIN_ERROR_FILE_CANNOT_WRITE);
end;

function TCustomPlugin.IndexOfExtFunc(const Name: string): integer;
begin
  if not FExtIndex.TryGetValue(AnsiUpperCase(Name), Result) then
    Result := -1;
end;

function TCustomPlugin.CheckExtFuncParamCount_RetKind(Func, Params: integer): TPluginVarKind;
begin
  with FExtFuncs[Func] do
    if not (Params in [MinParams..MaxParams]) then
    begin
      FuncParamCountError(FuncName, FErrorLine);
      Result := vkNone
    end
    else
      Result := ResultKind;
end;

procedure TCustomPlugin.DoExternalProc(const Name: string;
  const Params: TPluginVars);

  procedure Run;
  begin
    CommandWindow := 0;
    if Assigned(FExternalScriptProc) then
      FExternalScriptProc(self, UpperCase(Name), Params)
    else
      UnassignedHandler('OnProc');
  end;

var
  Args: array of string;
  i, Depth: Integer;
begin
  FlushGateFiles;
  if not PermitLimited then
  begin
    Run;
    Exit;
  end;
  Depth := PermitCallBegin;
  try
    // the texts the command will get
    Args := nil;
    SetLength(Args, Length(Params));
    for i := 0 to High(Args) do
      Args[i] := ExternalArg(UpperCase(Name), Params[i]);
    CmdPermit(Name, Args);
    try
      Run;
    except
      PermitCallCheck;
      raise;
    end;
    PermitCallCheck;
  finally
    PermitCallEnd(Depth);
  end;
end;

procedure TCustomPlugin.FuncParamCountError(const Func: string;
  const Line: integer);
begin
  raise EPlugin.Create_ErrorFmt(STR_PLUGIN_ERR_FUNC_PARAMCOUNT, [Func],
    PLUGIN_ERROR_PARAMS, Line)
end;

function TCustomPlugin.DoExternalFunction(const Func: integer;
  const Params: TPluginVars): TPluginVar;
var
  Depth: Integer;
begin
  Result := Default(TPluginVar);
  FlushGateFiles;
  if not PermitLimited then
  begin
    FExtFuncs[Func].GetFunc(self, Params, Result);
    Exit;
  end;
  Depth := PermitCallBegin;
  try
    with FExtFuncs[Func] do
      FuncPermit('Function ' + FuncName, Effects);
    try
      FExtFuncs[Func].GetFunc(self, Params, Result);
    except
      PermitCallCheck;
      raise;
    end;
    PermitCallCheck;
  finally
    PermitCallEnd(Depth);
  end;
end;

function TCustomPlugin.DoExternalFunction(const Func: string;
  const Params: TPluginVars): TPluginVar;
var
  i: integer;
begin
  i := IndexOfExtFunc(Func);
  if i = -1 then
    UnassignedHandler(Func)
  else
  begin
    CheckExtFuncParamCount_RetKind(i, Length(Params));
    Result := DoExternalFunction(i, Params);
  end;
end;

procedure TCustomPlugin.DoExternalSetVar(const Func: integer;
  const Param: TPluginVar);
var
  Depth: Integer;
begin
  with FExtFuncs[Func] do
    if not Assigned(SetFunc) then
      ReadOnlyVarError(FuncName)
    else if not PermitLimited then
      SetFunc(self, Param)
    else
    begin
      Depth := PermitCallBegin;
      try
        FuncPermit('Set ' + FuncName, SetEffects);
        try
          SetFunc(self, Param);
        except
          PermitCallCheck;
          raise;
        end;
        PermitCallCheck;
      finally
        PermitCallEnd(Depth);
      end;
    end;
end;

procedure TCustomPlugin.DoExternalSetVar(const Func: string;
  const Param: TPluginVar);
var
  i: integer;
begin
  i := IndexOfExtFunc(Func);
  if i = -1 then
    UnassignedHandler(Func)
  else
  begin
    DoExternalSetVar(i, Param);
  end;
end;

procedure TCustomPlugin.ReadOnlyVarError(const Func: string);
begin
  Error(STR_PLUGIN_ERR_READONLYVAR, Func, PLUGIN_ERROR_VAR_READONLY)
end;

function TCustomPlugin.ExtFuncName(Index: integer): string;
begin
  Result := FExtFuncs[Index].FuncName;
end;

function TCustomPlugin.AddExtFunc(const AFunc: string; MinP, MaxP: integer;
  ResKind: TPluginVarKind; ReadProc: TPluginFunc;
  WriteProc: TPluginSetVar; AEffects, ASetEffects: TCmdEffects): integer;
begin
  Result := Length(FExtFuncs);
  SetLength(FExtFuncs, Result +1);
  with FExtFuncs[Pred(Length(FExtFuncs))] do
  begin
    FuncName := AnsiUpperCase(AFunc);
    // of two with the same name the first one counts
    if not FExtIndex.ContainsKey(FuncName) then
      FExtIndex.Add(FuncName, Result);
    MinParams := MinP;
    MaxParams := MaxP;
    ResultKind := ResKind;
    GetFunc := ReadProc;
    SetFunc := WriteProc;
    Effects := AEffects;
    SetEffects := ASetEffects;
    if SetEffects = [] then
      SetEffects := AEffects;
  end;
end;

procedure TCustomPlugin.ClearExtFuncs;
begin
  Finalize(FExtFuncs);
  FExtFuncs := nil;
  FExtIndex.Clear;
end;

procedure ClearVariable(var AVar: TPluginVar);
begin
  Finalize(AVar);
  AVar.Kind := vkNone;
  AVar._Tag.HasTag := False;
end;

procedure SetPositionVar(var AVar: TPluginVar; const Value: Int64);
begin
  if (Value >= 0) and (Value <= High(LongWord)) then
  begin
    AVar.Kind := vkLongWord;
    AVar.L_Value := LongWord(Value);
  end
  else
  begin
    AVar.Kind := vkSigQWord;
    AVar.SQ_Value := Value;
  end;
end;

procedure ClearVariables(var AVars: TPluginVars);
var
  i: Integer;
begin
  if AVars <> nil then
  begin
    for i := 0 to Pred(Length(AVars)) do
      ClearVariable(AVars[i]);
    Finalize(AVars);
    AVars := nil;
  end;
end;

procedure ClearVariables(var AVars: TPluginHeap); overload;
var
  i: Integer;
begin
  if AVars <> nil then
  begin
    for i := 0 to Pred(Length(AVars)) do
      ClearVariable(AVars[i]._Var);
    Finalize(AVars);
    AVars := nil;
  end;
end;

function TCustomPlugin.DoOpenFile(const Name: string;
  const Disp: TPluginFileModes): integer;
var
  Mode: Word;
begin
  Result := Length(FOpenFiles);
  SetLength(FOpenFiles, Succ(Length(FOpenFiles)));
  try
    with FOpenFiles[Pred(Length(FOpenFiles))] do
      if Copy(Name, 1, 1) = ':' then
      begin
        StrPLCopy(__FName, Name, sizeof(__FName)-1);
        __IsSpec := True;
        __Handle := DoOpenSpecialFile(Name, Disp);
      end
      else
      begin
        StrPLCopy(__FName, Name, sizeof(__FName)-1);
        __IsSpec := False;
        __Handle := 1;
        // others may read the file, not write it
        if (pfmRead in Disp) and ((pfmWrite in Disp) or (pfmCreate in Disp)) then
          Mode := fmOpenReadWrite or fmShareDenyWrite
        else if ((pfmWrite in Disp) or (pfmCreate in Disp)) then
          Mode := fmOpenWrite or fmShareDenyWrite
        else
          Mode := fmOpenRead or fmShareDenyNone;

        if pfmCreate in Disp then
          __Stream := TGateBufStream.CreateEmpty(Name, Mode)
        else
          __Stream := TGateBufStream.Create(Name, Mode);

      end;
  except
    SetLength(FOpenFiles, Pred(Length(FOpenFiles)));
    if ExceptObject is EPermitDenied then
      raise;
    if ExceptObject is EClipboardBusy then
      Error(Exception(ExceptObject).Message, PLUGIN_ERROR_FILE_NOT_OPEN);
    Error(STR_PLUGIN_ERR_FILE_CANNOT_OPEN, Name,
      PLUGIN_ERROR_FILE_NOT_OPEN);
  end;
end;

function TCustomPlugin.GetFileDisposition(
  const Access: string): TPluginFileModes;
var
  i: integer;
begin
  Result := [];
  if Access = '' then
    Result := [pfmRead]
  else
  begin
    for i := 1 to Length(Access) do
      case UpCase(Access[i]) of
        'W': Include(Result, pfmWrite);
        'R': Include(Result, pfmRead);
        'C': Include(Result, pfmCreate);
      else
        Error(STR_PLUGIN_ERR_INV_FILEMODE, Access, PLUGIN_ERROR_FILEMODE);
      end;
  end;
end;

procedure TCustomPlugin.ShowProgress(const Max, Current: int64);
begin
  DoShowProgress(Max, Current);
end;

procedure TCustomPlugin.HideProgress;
begin
  try
    DoShowProgress(100, 100);
  except
    // cancelled too late
    on EAbort do;
  end;
end;

{ TPluginFile }

constructor TPluginFile.Create(APlugin: TCustomPlugin; const AName, AMode: string);
begin
  inherited Create;
  FPlugin := APlugin;
  FIndex := -1;
  FIndex := APlugin.DoOpenFile(AName, APlugin.GetFileDisposition(AMode));
end;

destructor TPluginFile.Destroy;
begin
  if FIndex >= 0 then
    FPlugin.DoCloseFile(FIndex);
  inherited;
end;

function TPluginFile.Read(var Buffer; Count: Longint): Longint;
begin
  Result := FPlugin.DoReadFileBuffer(FIndex, Buffer, Count);
end;

function TPluginFile.Seek(const Offset: Int64; Origin: TSeekOrigin): Int64;
begin
  Result := FPlugin.DoSeekFile(FIndex, Offset, Ord(Origin));
end;

function TPluginFile.OrdProp(const AName: string): Int64;
var
  V: TPluginVar;
begin
  V := Default(TPluginVar);
  FPlugin.DoGetFileProperty(FIndex, AName, V);
  Result := FPlugin.OrdinalVarValue(V);
end;

function TPluginFile.TextProp(const AName: string): string;
var
  V: TPluginVar;
begin
  V := Default(TPluginVar);
  FPlugin.DoGetFileProperty(FIndex, AName, V);
  Result := FPlugin.TextVarValue(V);
end;

function TPluginFile.IsSpecial: Boolean;
begin
  Result := FPlugin.FOpenFiles[FIndex].__IsSpec;
end;

{ EPlugin }

constructor EPlugin.Create(const Msg: string);
begin
  inherited;
  ErrorLine := -1;
  ErrorNumber := -1;
end;

constructor EPlugin.Create_Error(const Msg: string; const Number,
  Line: integer);
begin
  inherited Create(Msg);
  ErrorNumber := Number;
  ErrorLine := Line;
end;

constructor EPlugin.Create_ErrorFmt(const Fmt: string;
  const Args: array of const; const Number, Line: integer);
begin
  Create_Error(Format(Fmt, Args), Number, Line);
end;

end.

