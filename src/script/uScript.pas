(*
  Tiny Hexer - script engine
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

unit uScript;

{$MODE DELPHI}

interface
uses
  THFloat80,
  Windows, Classes, SysUtils, StrUtils, uPlugins, uLocalPlugin, uScriptInt, uExpression, Math, uPermit, uLog,
  uToolSpec, uFormatSettings, uDetect;


{$I cmdkind.inc}


type
  TProcTable = array[TRuntimeCommandKind] of procedure of object;
  TFuncTable = array[fk_Start..fk_Last] of procedure of object;


var
  SCRIPT_INCLUDE_PATH: string;

type

  // the bytes of a TPluginVar
  TRawVar = array[0..SizeOf(TPluginVar) div 8 - 1] of QWord;
  TFixedScriptVars = array[0..4095] of TPluginVar;

  TScriptCallStackItem = record
    cStartPos,
      cReturnPos,
      cReturnARGC: integer;
    // LOOP counts with 64 bit (positions in large files)
    cLoopCount,
      cLoopIndex,
      cReturnLoopIndex: Int64;
    cLocal,
      cFunc: Boolean;
  end;

  TScriptCallStack = array of TScriptCallStackItem;

  // where a script of the scripts folder has a menu entry of its own (OPTION MENU)
  TScriptMenu = (smTools, smContext);
  TScriptMenus = set of TScriptMenu;
  // when a script runs automatically on events (OPTION EVENT)
  TScriptEvent = (seStart, seEnd, seOpen, seSelection, seChange, seTheme, seActivate, seSwitch, seWindow);
  TScriptEvents = set of TScriptEvent;

  TScriptOptions = record
    GlobalVars: boolean;
    ReadTags: boolean;
    Target: Integer;
    Undo: boolean;
    Title: string;

    Opt1, Opt2, Opt3, Opt4, Opt5 : string;
    Menus: TScriptMenus;
    ShortCut: TShortCut; // of the menu entry, 0: none
    Tool: TToolSpec;
    Events: TScriptEvents;
    Window: string;      // the title of its tool window (OPTION WINDOW), '': none
    Group: string;       // its heading in the list of the structure viewer or of the formats (OPTION GROUP)
    Settings: TFormatSettingList; // of an export script (OPTION SETTING)
    Detect: TDetectRules; // how a structure script knows its format (OPTION DETECT)

  end;

  TLoadedCallDLL = record
    HDLL: HModule;
    DllName: string;
  end;

  TLoadedCallDlls = array of TLoadedCallDLL;

  TCallDllParamType = record
    ParamType: TPluginVarKind;
    ParamLen: Word;
    ByVal: boolean;
  end;

  TCallDllParamTypes = array of TCallDllParamType;

  TCallDllParam = record
    DLLIndex: integer;
    FuncIndex: integer;
    FuncName, DllFuncName: string;
    ProcAddr: Pointer;
    ParamTypes: TCallDllParamTypes;
    ReturnType: TPluginVarKind;
    ReturnLen: Byte;
  end;

  TCallDllParams = array of TCallDllParam;

  TStructureParam = record
    Name: string;
    Kind: TPluginVarKind;
    IsStructure: boolean;
    case Boolean of
      False: (Len: integer);
      True: (Index: integer);
  end;

  TStructureParams = array of TStructureParam;

  TStructure = record
    Ident: string;
    Len: integer;
    Params: TStructureParams;
  end;

  TStructures = array of TStructure;


  // Func: the function whose first parameter it is, 'EXTERN' for a menu command
  TScriptConstantName = procedure(const FileName: string; Line: Integer; const Func, Name: string) of object;

  TScript = class(TLocalPlugin)
  private
    FErrorLogged: Boolean; // see LogKnows
    cp_ct, cp_i, cp_j, cp_k: integer;
    cp_i64: int64;
    Fcp_Params_proc: TPluginVars;
    cp_s: string;
    cp_v_proc, cp_v1_proc: TPluginVar;
    FCommandIndex: integer;
    FStackPointer: Integer;
    FScriptText: string;
    FErrorHandler: integer;
    FStack: TFixedScriptVars;
    FParams,
      FIncludes,
      FVarNames: TStrings;
    FScriptFileName: string;
    FLogName: string;  // the category of LOGWRITE after 'Script.'
    FLoopIndex: Int64;
    FCallStack: TScriptCallStack;
    FProcTable: TProcTable;
    FFunctable: TFuncTable;
    FLoadedCallDlls: TLoadedCallDlls;
    FCallDLLParams: TCallDllParams;
    // > 0 while Execute runs: the compiled data must not change under it
    FNumber: Cardinal;
    FExecuting: Integer;
    FCalls: Integer; // labels that run for an event
    FJumpsBack: LongWord; // counts the rounds of loops, see RTProc_GOTO
    FActors: TActors;    // who ran it, also for what it leaves behind (InjectCall)


    procedure RTLFuncFunc_Text2DataLE(const sDef: string; const len: integer);
    procedure RTLFuncFunc_Text2DataBE(const sDef: string; const len: integer);


    procedure RTProc_END;
    procedure RTProc_ERROR;
    procedure RTProc_IF;
    procedure RTProc_UNTIL;
    procedure RTProc_LOOP;
    procedure RTProc_GOTO;
    procedure RTProc_EXTERN;
    procedure RTProc_CALL;
    procedure RTProc_TAGVAR;
    procedure RTProc_COPYTAGS;
    procedure RTProc_MSGBOX;
    procedure RTProc_LOGWRITE;
    procedure RTProc_CONCAT;
    procedure RTProc_FILEDELETE;
    procedure RTProc_FILEWRITELE;
    procedure RTProc_FILECLOSE;
    procedure RTProc_FILEREADTEXTLINE;
    procedure RTProc_FILESEEK;
    procedure RTProc_FILESETPROP;
    procedure RTProc_SHELL;
    procedure RTProc_TEXTBOX;
    procedure RTProc_ERRORHANDLER;
    procedure RTProc_IFGOTO;
    procedure RTProc_FILEWRITEBE;
    procedure RTProc_DROPFUNCRESULT;
    procedure RTProc_SHOWPROGRESS;

    procedure RTLProc_InitLocalVars;
    procedure RTLProc_StartUp;
    procedure RTLProc_VarCount;
    procedure RTLProc_InitVar;

    procedure RTFuncLiteral_PushOrdinal;
    procedure RTFuncLiteral_PushText;
    procedure RTFuncLiteral_PushFloat;
    procedure RTFuncLiteral_PushNull;

    procedure RTFuncFunc_Internal;
    procedure RTFuncFunc_Shell_VP;
    procedure RTFuncFunc_MsgBox_VP;
    procedure RTFuncFunc_Extern_VP;
    function ShowMsgBox(const AText, ACaption: string; AFlags: Integer): Integer;
    procedure RTFuncFunc_FileOpen_VP;
    procedure RTFuncFunc_TextCopy_P2;
    procedure RTFuncFunc_TextC;
    procedure RTFuncFunc_FileGetHandle;
    procedure RTFuncFunc_TextCopy_P3;
    procedure RTFuncFunc_FileReadLE_P2;
    procedure RTFuncFunc_FileReadLE_P3;
    procedure RTFuncFunc_FileReadLE_P2_Tag;
    procedure RTFuncFunc_FileReadLE_P3_Tag;
    procedure RTFuncFunc_TextChop_P1;
    procedure RTFuncFunc_TextChop_P2;
    function PopDataType: Integer;
    procedure RTFuncFunc_Text2DataLE_P1;
    procedure RTFuncFunc_Text2DataLE_P2;
    procedure RTFuncFunc_Text2DataLE_P3;
    procedure RTFuncFunc_Hex2Bin_P1;
    procedure RTFuncFunc_Hex2Bin_P2;
    procedure RTFuncFunc_Bin2Hex_P1;
    procedure RTFuncFunc_Bin2Hex_P2;
    procedure RTFuncFunc_Text2DataBE_P1;
    procedure RTFuncFunc_Text2DataBE_P2;
    procedure RTFuncFunc_Text2DataBE_P3;
    procedure RTFuncFunc_TextCut_P2;
    procedure RTFuncFunc_TextCut_P3;
    procedure RTFuncFunc_FileReadBE;
    procedure RTFuncFunc_FileReadBE_Tag;
    procedure SetRefText(const Ref: PPluginVar; const S: string);
    procedure RTFuncFunc_RegRead;
    procedure RTFuncFunc_TextConvert;
    procedure RTFuncFunc_TextUnpack;
    procedure RTFuncFunc_TextPos;
    procedure RTFuncFunc_FileWriteLE;
    procedure RTFuncFunc_FileGetProp;
    procedure RTFuncFunc_FileWriteBE;
    procedure RTFuncFunc_FileExists;
    procedure RTFuncFunc_TextLen;
    procedure RTFuncFunc_IsHex;
    procedure RTFuncFunc_Hex2Num;
    procedure RTFuncFunc_ExtractName;
    procedure RTFuncFunc_ExtractPath;
    procedure RTFuncFunc_None;
    procedure RTFuncFunc_Text;
    procedure RTFuncFunc_Text2;
    procedure RTFuncFunc_Char;
    procedure RTFuncFunc_Byte;
    procedure RTFuncFunc_Word;
    procedure RTFuncFunc_LongWord;
    procedure RTFuncFunc_SigQWord;
    procedure RTFuncFunc_QWord;
    procedure RTFuncFunc_SigByte;
    procedure RTFuncFunc_SigWord;
    procedure RTFuncFunc_SigLongWord;
    procedure RTFuncFunc_ByteString;

    procedure RTFuncFunc_Data2Text;
    procedure RTFuncFunc_Params;
    procedure RTFuncFunc_FilePos;
    procedure RTFuncFunc_FilePos_Tag;
    procedure RTFuncFunc_FileSize;
    procedure RTFuncFunc_Random;
    procedure RTFuncFunc_Deref;
    procedure RTFuncFunc_Tag_Pos;
    procedure RTFuncFunc_Tag_Len;
    procedure RTFuncFunc_EnvParse;
    function PopIsKind(const AKind: TPluginVarKind): Boolean;
    procedure RTFuncFunc_IsNumber;
    procedure RTFuncFunc_TypeOf;
    procedure RTFuncFunc_TextUpper;
    procedure RTFuncFunc_TextLower;
    procedure RTFuncFunc_Data2TextBE;
    procedure RTFuncFunc_Single;
    procedure RTFuncFunc_Double;
    procedure RTFuncFunc_Extended;
    procedure RTFuncFunc_IsFloat;
    procedure RTFuncFunc_Dec;
    procedure RTFuncFunc_Bin;
    procedure RTFuncFunc_Hex;
    procedure RTFuncFunc_Oct;
    procedure RTFuncFunc_Bin2;
    procedure RTFuncFunc_Hex2;
    procedure RTFuncFunc_Hex3;
    procedure RTFuncFunc_Oct2;

    procedure RTFuncFunc_External;
    procedure RTFuncFunc_CallDll;

    procedure RTFunc_PushVarSelf;
    procedure RTFunc_PushVarRef;
    procedure RTFunc_PushVarStruct;

    procedure RTFunc_PushVarLOOP;
    procedure RTFunc_PushVarARGC;
    procedure RTFunc_PushVarScriptPos;
    procedure RTFunc_PushVarScriptLine;
    procedure RTFunc_PushVarScriptFileName;
    procedure RTFunc_PushVarNumber_Radix;
    procedure RTFunc_PushVarNumber_Prefix;
    procedure RTFunc_PushVarNumber_Suffix;
    procedure RTFunc_PushVarParam_Count;
    procedure RTFunc_PushVarErrorMessage;
    procedure RTFunc_PushVarErrorLine;
    procedure RTFunc_PushVarErrorNumber;
    procedure RTFunc_PushVarTypeOfStack;
    procedure RTFunc_PushVarQRandom;

    procedure RTFunc_PushTextCall;
    procedure RTFunc_PushTextCallGlobal;
    procedure RTFunc_PushPosCall;
    procedure RTFunc_PushPosCallGlobal;

    procedure RTFunc_PushOPNeg;
    procedure AnyOPAdd;
    procedure RTFunc_PushOPAdd;
    procedure AnyOPSub;
    procedure RTFunc_PushOPSub;
    procedure AnyOPMul;
    procedure RTFunc_PushOPMul;
    procedure RTFunc_PushOPIntDiv;
    procedure RTFunc_PushOPFloatDiv;
    procedure RTFunc_PushOPLogNot;
    procedure RTFunc_PushOPAnd;
    procedure RTFunc_PushOPOr;
    procedure RTFunc_PushOPXor;
    procedure RTFunc_PushOPMod;
    procedure RTFunc_PushOPRol;
    procedure RTFunc_PushOPRor;
    procedure AnyOPEq;
    procedure RTFunc_PushOPEq;
    procedure AnyOPNeq;
    procedure RTFunc_PushOPNeq;
    procedure AnyOPLt;
    procedure RTFunc_PushOPLt;
    procedure AnyOPGt;
    procedure RTFunc_PushOPGt;
    procedure AnyOPLEq;
    procedure RTFunc_PushOPLEq;
    procedure AnyOPGEq;
    procedure RTFunc_PushOPGEq;
    procedure RTFunc_PushOPPower;

    procedure RTProc_LOOP_Global;
    procedure RTProc_CALL_Global;

    procedure RTProc_FILEREAD_1B;
    procedure RTProc_FILEREAD_2B;
    procedure RTProc_FILEREAD_4B;
    procedure RTProc_FILEREAD_8B;
    procedure RTProc_FILEREAD_Text;
    procedure RTProc_FILEREAD_10B;

    procedure RTProc_FILEREAD_1B_Len;
    procedure RTProc_FILEREAD_2B_Len;
    procedure RTProc_FILEREAD_4B_Len;
    procedure RTProc_FILEREAD_8B_Len;
    procedure RTProc_FILEREAD_Text_Len;

    procedure RTProc_FILEREAD_1B_Tag;
    procedure RTProc_FILEREAD_2B_Tag;
    procedure RTProc_FILEREAD_4B_Tag;
    procedure RTProc_FILEREAD_8B_Tag;
    procedure RTProc_FILEREAD_Text_Tag;
    procedure RTProc_FILEREAD_10B_Tag;

    procedure RTProc_FILEREAD_1B_Len_Tag;
    procedure RTProc_FILEREAD_2B_Len_Tag;
    procedure RTProc_FILEREAD_4B_Len_Tag;
    procedure RTProc_FILEREAD_8B_Len_Tag;
    procedure RTProc_FILEREAD_Text_Len_Tag;

    procedure RTProc_FILEREADTEXTLINE_Tag;
    procedure RTProc_FILEREADTEXTLINE_Whitespace;
    procedure RTProc_FILEREADTEXTLINE_Tag_Whitespace;

    procedure RTProc_FILEREADBE_2B;
    procedure RTProc_FILEREADBE_4B;
    procedure RTProc_FILEREADBE_8B;
    procedure RTProc_FILEREADBE_10B;

    procedure RTProc_FILEREADBE_2B_Tag;
    procedure RTProc_FILEREADBE_4B_Tag;
    procedure RTProc_FILEREADBE_8B_Tag;
    procedure RTProc_FILEREADBE_10B_Tag;

    procedure RTProc_FILESEEK_View;


    procedure RTProc_ERRORHANDLER_None;

    procedure RTProc_REGWRITE_DeleteKey;
    procedure RTProc_REGWRITE_DeleteValue;
    procedure RTProc_REGWRITE;

    procedure RTProc_INC_Char_Param;
    procedure RTProc_INC_Byte_Param;
    procedure RTProc_INC_Word_Param;
    procedure RTProc_INC_DWord_Param;
    procedure RTProc_INC_QWord_Param;
    procedure RTProc_INC_SigQWord_Param;
    procedure RTProc_INC_SigByte_Param;
    procedure RTProc_INC_SigWord_Param;
    procedure RTProc_INC_SigDWord_Param;

    procedure RTProc_INC_Char;
    procedure RTProc_INC_Byte;
    procedure RTProc_INC_Word;
    procedure RTProc_INC_DWord;
    procedure RTProc_INC_QWord;
    procedure RTProc_INC_SigQWord;
    procedure RTProc_INC_SigByte;
    procedure RTProc_INC_SigWord;
    procedure RTProc_INC_SigDWord;

    procedure RTProc_POP_Var;
    procedure RTProc_POP_Spec;
    procedure RTProc_POP_Struct;

    procedure BECheckWrite(const F: Cardinal; const Buffer; Count: Integer);
    function BEWrite(const F: Cardinal; const Buffer; Count: Integer): cardinal;
    procedure BECheckRead(const F: Cardinal; var Buffer; Count: Integer);
    function BERead(const F: Cardinal; var Buffer; Count: Integer): cardinal;

    function FindVarNameAndUse(const sVar, Scope: string;
      ScopeOnly: boolean = False): integer;
    function FindVarName(const sVar, Scope: string;
      ScopeOnly: boolean = False): integer;
    function GetVarKindAndMarkAsUsed(const Index: integer): TPluginVarKind;
    function GetVarKind(const Index: integer): TPluginVarKind;
    function GetVarStructIndex(const Index: integer): integer;
    procedure AddVarName(const sVar, Scope: string; const vk: TPluginVarKind;
      const StructIndex: integer);

    procedure PushToStack(const V:TPluginVar);
    procedure PokeToStack(const V:TPluginVar);
    procedure PopVars(var FVars: TPluginVars; const Count: integer);
    function PopVar: PPluginVar;
    function PeekVar: PPluginVar;

    function ReadFileBufferText(const F: Integer; var SBuffer: string; const
      ISize: Integer): Cardinal;
    function ReadFileBufferTextLine(const F: Integer; var SBuffer: string;
      const WhiteSpacesBreak: boolean): Cardinal;

    procedure DoSetVar(const Kind: Integer; const Value: TPluginVar);

    procedure ExternalProcedure(const ParamCount: integer);

    function TypeCast(const VIn: TPluginVar; const NewKind: TPluginVarKind):
      TPluginVar;

    function PopFile: Int64;
    function PopOrdinal: Int64;
    function PopCount: Integer;
    function PopFloat: TFloat80;
    function PeekOrdinal: Int64;
    function PopText: string;
    function IsKnownFunction(const s: string; const Params, Line: integer; var
      Kind: Integer; const Tagged: boolean; var ResKind: TPluginVarKind; var StoreParamCount: boolean;
      var IsCallDll: boolean): Boolean;
    function IsKnownFunctionName(const s: string): Boolean;
    procedure ParsePreprocess(slIn, slOut: TStrings; FName: string);
    procedure CompileScript(pIn: TStrings; pOut: TStream);
    procedure RaiseEPlugin(E: EPlugin);
    procedure RaiseCompileTimeError(E: Exception);
    procedure RaiseRunTimeError(E: Exception);
    procedure SetTitle(const Value: string);
    procedure Compile;
    procedure ResetOptions;
    // the area of HKEY_SETTINGS
    function SettingsArea: string;
    procedure CheckAssign(var VTo: TPluginVar; const VFrom: TPluginVar);
    function ReadInt: integer;
    function ReadInt64: int64;
    function ReadExtended: TFloat80;
    function _BackFromLoop: boolean;
    procedure _LoopLocal(const lpos: integer; const cnt: Int64; const argc: integer; Func: boolean);
    procedure _Loop(const lpos: integer; const cnt: Int64; const argc: integer; Func: boolean);
    procedure ResetCallDlls;
    function IndexOfCallDll(const VarName: string): integer;
    function AddCallDll(const AFuncName, ADllName, ADllFuncName: string;
      const ADllIndex: integer): integer;
  protected
    FOnConstantName: TScriptConstantName;
    FWriteVar, FLastAssignment, FReturnExpression: TPluginVar;
    FLabelNames: TStrings;
    FARGC: Int64;
    FScriptOptions: TScriptOptions;
    FScriptData: TMemoryStream;
    // the compiled script in FScriptData and the place of the next command
    FCode: PByte;
    FCodeSize, FPos: Integer;
    FVariables: TPluginVars;
    FHeap: TPluginHeap;
    procedure MakeVarsLocal;
    procedure RollbackMakeVarsLocal;
    procedure DoOnCommand; virtual;
    function NextCode(Count: Integer): Pointer;
    procedure ReadCode(var Buffer; Count: Integer);
    function PushNumber(AKind: TPluginVarKind): PPluginVar;
    function PopInts(out a, b: Int64): Boolean;
    procedure Execute;
    procedure PushChar(c: Char);
    procedure PushText(const s: string);
    procedure PokeText(const s: string);
    procedure PushOrdinal(const n: int64);
    procedure PushTaggedOrdinal(const n: int64; const p, l: int64);
    procedure PushQWord(const n: QWord);
    procedure PushInt(const n: TScriptInt);
    function IsQWordOp(const V1, V2: TPluginVar): Boolean;
    procedure PushFloat(const f: TFloat80);
    procedure RaiseEScript(const Msg: string; const ErrNum: integer);
    procedure UnknownLabel(const ALabel: string);
    procedure ExpressionSyntaxError;
    // for where no error may come out
    procedure CloseFilesAndLog;
    procedure DoExecute;

  public
    constructor Create; override;
    destructor Destroy; override;

    { the number of the script in this run of the program: a later one at the
      same address has another }
    property Number: Cardinal read FNumber;
    property Script: string read FScriptText;
    property WriteVar: TPluginVar read FWriteVar;
    property LastAssignment: TPluginVar read FLastAssignment;

    procedure Run(const Params: string = '');

    procedure RaiseScriptError;

    procedure LoadFromFile(AName: string);
    procedure LoadFromString(const SScript, SName: string);

    property ScriptType: Integer read FScriptOptions.Target;
    property CanBeUndone: boolean read FScriptOptions.Undo;
    property Title: string read FScriptOptions.Title write SetTitle;
    property Options: TScriptOptions read FScriptOptions;
    // without line and file
    property ErrorMessage: string read FErrorMessage;
    // called while compiling, for each command (!CMD.Name) and each function with a
    // constant text first
    property OnConstantName: TScriptConstantName read FOnConstantName write FOnConstantName;

    procedure InjectCall(LabelName: string);
    procedure DoInjectCall(const LabelName: string);
    // who ran it last
    property Actors: TActors read FActors;
    // also one of its labels for an event of a form
    function IsRunning: Boolean;

  end;

var
  _SetScriptEvents: TPluginSetEvents = nil;

// the text of OPT1...OPT5 without quotation marks
// without the quotes around it; those inside stay
function Unquoted(const S: string): string;
function OptionText(const S: string): string;

// the area of a script in the settings file: its name for a script of the scripts
// folder, else the whole file name
function ScriptSettingsArea(const FileName: string): string;

procedure SetScriptEvents(Script: TScript);

type
  TIsFunctionName = function(const s: string): Boolean of object;

{ the command and its arguments. commas separate them, and blanks between two
  values; not in quotes or parentheses, and not next to an operator: 'a' + b is
  one argument, 'a' b are two. name (x) is a function call; if there is no such
  function a comma is missing }
procedure SplitCmdLine(strIn: string; pOut: TStrings; const Line: integer; IsFunction: TIsFunctionName);


var
  // the temporary file with the script text of an ai tool, while it runs
  ToolScriptFile: string = '';

// the text of a script; it ends at the first #0
function ReadScriptFile(const AName: string): string;
function ScriptGetOptions(const SName: string; var ErrorMsg: string): TScriptOptions;

function RegisterScriptType(const OName: string): integer;
function UnregisterScriptType(const ScriptType: integer): boolean;

const
  SCRIPT_TYPE_UNKNOWN = -1;
  // in OPTION EVENT, and the first parameter of the script
  SCRIPT_EVENT_NAMES: array[TScriptEvent] of string = ('start', 'end', 'open', 'selection', 'change', 'theme',
    'activate', 'switch', 'window');

// true while the script object exists; event handlers of gui forms that
// outlive their script must not call into a freed script
function IsLiveScript(P: TObject): Boolean;

const
  // the start of the temp name of a script text from run_script (MCP)
  MCP_SCRIPT_PREFIX = 'mcp~';

implementation
uses
  Forms, Controls, LCLProc, THHexEditor, uUtils, uStrings,
  Contnrs, SysConst, uDataConv, uPersistence, TypInfo, THBytes, THScriptFiles, THThemedForm, uRun, uDllGate,
  THFileGate, uPermitGates, uSafeFolders;

const
  VAR_DATA_USED = $100;
  VAR_DATA_VKMASK = $FF;
  VAR_DATA_STRUCTMASK = $FFFF0000;
  VAR_DATA_STRUCTSHIFT = 16;


type
  EScript = class(EPlugin);

var
  ScriptTypes: array of string = nil;

{ the arithmetic of signed numbers, for expressions of literals and for the run alike }

// the processor reports an overflow for the smallest number mod -1
function OrdinalMod(const A, B: Int64): Int64;
begin
  if B = -1 then
    Result := 0
  else
    Result := A mod B;
end;

function OrdinalPower(const Base, Exponent: Int64): Int64;
var
  F: TFloat80;
begin
  if Exponent = 0 then
    Result := 1
  else if (Base = 1) or (Base = -1) then
  begin
    Result := 1;
    if Odd(Exponent) then
      Result := Base;
  end
  else if Base = 0 then
  begin
    if Exponent < 0 then
      raise EDivByZero.Create(SDivByZero);
    Result := 0;
  end
  else if Exponent < 0 then
    Result := 0
  else
  begin
    // exact below 2^63, 64 bits of mantissa
    if Exponent < 64 then
      F := F80IntPower(F80FromInt64(Base), Exponent);
    if (Exponent >= 64) or (F >= -F80FromInt64(Low(Int64))) or (F < F80FromInt64(Low(Int64))) then
      raise EIntOverflow.Create(SIntOverflow);
    Result := F80Trunc(F);
  end;
end;

// "tools", "context" or both with a comma
function TextToScriptMenus(const S: string; out Menus: TScriptMenus): Boolean;
var
  Part: string;
begin
  Menus := [];
  for Part in OptionText(S).Split([',']) do
    case AnsiIndexText(Trim(Part), ['tools', 'context']) of
      0: Include(Menus, smTools);
      1: Include(Menus, smContext);
    else
      Exit(False);
    end;
  Result := Menus <> [];
end;

// names of SCRIPT_EVENT_NAMES with a comma between them; seWindow comes with
// OPTION WINDOW
function TextToScriptEvents(const S: string; out Events: TScriptEvents): Boolean;
var
  Part: string;
  i: Integer;
begin
  Events := [];
  for Part in OptionText(S).Split([',']) do
  begin
    i := AnsiIndexText(Trim(Part), SCRIPT_EVENT_NAMES);
    if (i < 0) or (i = Ord(seWindow)) then
      Exit(False);
    Include(Events, TScriptEvent(i));
  end;
  Result := Events <> [];
end;

// a key that types something needs ctrl or alt
function TextToScriptKey(const S: string; out Key: TShortCut): Boolean;
begin
  Key := TextToShortCutRaw(OptionText(S));
  Result := (Key and $FF in [$70..$87 { F1..F24 }]) or
    ((Key and $FF <> 0) and (Key and (scCtrl or scAlt) <> 0));
end;

function RegisterScriptType(const OName: string): integer;
begin
  if OName = '' then
    Result := SCRIPT_TYPE_UNKNOWN
  else
  begin
    if AnsiIndexText(OName, ScriptTypes) = -1 then
    begin
      Result := Length(ScriptTypes);
      SetLength(ScriptTypes, Succ(Length(ScriptTypes)));
      ScriptTypes[Result] := OName;
    end
    else
      Result := SCRIPT_TYPE_UNKNOWN;
  end;
end;

function UnregisterScriptType(const ScriptType: integer): boolean;
begin
  Result := (ScriptType > -1) and (Length(ScriptTypes) > ScriptType);
  if Result then
    ScriptTypes[ScriptType] := '';
end;

resourcestring

  STR_SCRIPT_ERR_CMD =
    'Unknown command %s';
  STR_SCRIPT_ERR_PARAMCOUNT_FIXED =
    'Command %s needs exactly %d argument(s)';
  STR_SCRIPT_ERR_PARAMCOUNT_RANGE =
    'Command %s needs %d..%d arguments';
  STR_SCRIPT_ERR_PARAMCOUNT_ATLEAST =
    'Command %s needs at least %d arguments';
  STR_SCRIPT_ERR_IDENTIFIERNAME =
    'Invalid identifier name "%s"';
  STR_SCRIPT_ERR_OPERATOR =
    'Invalid operator';
  STR_SCRIPT_ERR_VARTYPE =
    'Unknown/unsupported variable type "%s"';
  STR_SCRIPT_ERR_UNSUPPORTED =
    'Command %s not supported';
  STR_SCRIPT_ERR_LABEL =
    'Label %s not found';
  STR_SCRIPT_ERR_RAISE =
    'Line %d, error %d: %s';
  STR_SCRIPT_ERR_RAISE_FN =
    'Script %s'#13#10'line %d, error %d: %s';
  STR_SCRIPT_AT =
    'Script %s line %d: ';
  STR_SCRIPT_ERR_UNDEF_VAR =
    'Undefined variable %s';
  STR_SCRIPT_ERR_STACK_EMPTY =
    'Stack is empty';
  STR_SCRIPT_ERR_STACK_FULL =
    'Stack is full';
  STR_SCRIPT_ERR_USER =
    'Error: %s';
  STR_SCRIPT_ERR_CASTEMPTYTEXT =
    'Cannot cast empty text to char';
  STR_ERR_INVALID_STREAMDATA =
    'Invalid stream data';
  STR_SCRIPT_ERR_NOSPECVARHERE =
    'Special variable %s cannot be used here';
  STR_SCRIPT_ERR_NOSTRUCTHERE =
    'Structures cannot be used here';

  STR_SCRIPT_ERR_RESERVED_WORD =
    '%s is a reserved identifier';

  STR_SCRIPT_ERR_VAR_REDEFINED =
    'Variable %s is already declared';

  STR_SCRIPT_ERR_STRUCT_REDEFINED =
    'Structure %s is already declared';

  STR_SCRIPT_ERR_CONST_REDEFINED =
    'Definition %s is already declared';

  STR_SCRIPT_ERR_UNCLOSED_STRING =
    'Unterminated string';

  STR_SCRIPT_ERR_UNCLOSED_PARENTHESIS =
    'Unterminated parenthesis';

  STR_SCRIPT_ERR_COMMA =
    'A comma is missing after "%s"';

  STR_SCRIPT_ERR_OPTION_NAME =
    'Unknown option "%s"';

  STR_SCRIPT_ERR_OPTION_VALUE =
    'Invalid option value "%s"';

  STR_SCRIPT_ERR_CANNOT_DELETE =
    'Cannot delete file %s';

  STR_SCRIPT_ERR_LOG_LEVEL =
    'Unknown log level %s (TRACE, DEBUG, INFO, WARN, ERROR, FATAL or 0..5)';

  STR_SCRIPT_ERR_MISSING_IF =
    'Missing IF command';

  STR_SCRIPT_ERR_MISSING_ENDIF =
    'Missing ENDIF command';

  STR_SCRIPT_ERR_MISSING_REPEAT =
    'Missing REPEAT command';

  STR_SCRIPT_ERR_MISSING_UNTIL =
    'Missing UNTIL command';

  STR_SCRIPT_ERR_MISSING_WHILE =
    'Missing WHILE command';

  STR_SCRIPT_ERR_MISSING_ENDWHILE =
    'Missing ENDWHILE command';

  STR_SCRIPT_ERR_MISSING_ENDLOCAL =
    'Missing ENDLOCAL command';

  STR_SCRIPT_ERR_UNDEF_FUNC =
    'Unknown function %s';

  STR_SCRIPT_ERR_INCLUDE =
    'Cannot include file %s';

  STR_SCRIPT_ERR_SHELL =
    'Error while executing %s: %s';

  STR_SCRIPT_ERR_HEREDOC =
    'Missing HERE doc delimiter ">>"';

  STR_SCRIPT_ERR_LINECONCAT =
    'First line cannot get concatenated using "~"';

  STR_SCRIPT_ERR_EXPRSYNTAX =
    'Syntax error in expression';
  STR_SCRIPT_ERR_TEXT_LENGTH =
    'Text is too long';
  STR_SCRIPT_ERR_FLOAT_FORMAT =
    'TEXT(): "%s" is neither "exact" nor "short"';
  STR_SCRIPT_ERR_HALF_BYTE =
    'HEX2BIN(): odd number of hexadecimal digits';

  STR_SCRIPT_ERR_INLOCAL =
    'Nested LOCALs are not supported';

  STR_SCRIPT_ERR_NOLOCAL =
    'Missing LOCAL command';

  STR_SCRIPT_ERR_BRANCHINLOCAL =
    'LOCAL not allowed in conditional block (IF, REPEAT, WHILE)';

  STR_SCRIPT_ERR_SYNTAX =
    'Syntax error: %s';

  STR_SCRIPT_ERR_DLLFUNC =
    'Unsupported DLL call: %s (%s/%s)';

const
  SCRIPT_ERROR_STACK = 35; // stack over-/underflow
  SCRIPT_ERROR_USER = 36; // error generated by user (ERROR cmd)
  SCRIPT_ERROR_TEXTEMPTY = 37;
  // empty text value cannot be casted to another type
  SCRIPT_ERROR_SPECIAL_VAR = 38; // cannot use special variable here
  SCRIPT_ERROR_FILE_CANNOT_DELETE = 39; // cannot delete file
  SCRIPT_ERROR_SHELL = 41; // error on external program execution
  SCRIPT_ERROR_ABORT = 42; // aborted by user (cancel button etc)
  SCRIPT_ERR_DLLFUNC  = 44;
  SCRIPT_ERROR_STRUCTURE = 45;
  SCRIPT_ERROR_LOG_LEVEL = 46; // LOGWRITE: unknown level

const
  // compile time error messages
  SCRIPT_ERR_C_UNSUPPORTED = 256;
  SCRIPT_ERR_C_CMD = 257;
  SCRIPT_ERR_C_PARAMCOUNT = 258;
  SCRIPT_ERR_C_IDENTIFIERNAME = 259;
  SCRIPT_ERR_C_OPERATOR = 260;
  SCRIPT_ERR_C_VARTYPE = 261;
  SCRIPT_ERR_C_LABEL = 262;
  SCRIPT_ERR_C_EXPR = 263;
  SCRIPT_ERR_C_UNCLOSED_STRING = 265;
  SCRIPT_ERR_C_UNCLOSED_PARENTHESIS = 266;
  SCRIPT_ERR_C_OPTION_NAME = 267;
  SCRIPT_ERR_C_OPTION_VALUE = 268;
  SCRIPT_ERR_C_UNDEF_VAR = 269;
  SCRIPT_ERR_C_VAR_REDEFINED = 270;
  SCRIPT_ERR_C_MISSING_ENDIF = 271;
  SCRIPT_ERR_C_MISSING_IF = 272;
  SCRIPT_ERR_C_MISSING_UNTIL = 273;
  SCRIPT_ERR_C_MISSING_REPEAT = 274;
  SCRIPT_ERR_C_MISSING_ENDWHILE = 275;
  SCRIPT_ERR_C_MISSING_WHILE = 276;
  SCRIPT_ERR_C_UNDEF_FUNC = 277;
  SCRIPT_ERR_C_RESERVED_WORD = 278;
  SCRIPT_ERR_C_CONST_REDEFINED = 279;
  SCRIPT_ERR_C_INCLUDE = 280;
  SCRIPT_ERR_C_HEREDOC = 281;
  SCRIPT_ERR_C_SYNTAX = 282;
  SCRIPT_ERR_C_INLOCAL =  283;
  SCRIPT_ERR_C_NOLOCAL =  284;
  SCRIPT_ERR_C_MISSING_ENDLOCAL = 285;
  SCRIPT_ERR_C_BRANCHINLOCAL = 286;
  SCRIPT_ERR_C_LINECONCAT = 287;
  SCRIPT_ERR_C_STRUCT_REDEFINED = 288;
  SCRIPT_ERR_C_COMMA = 289;

procedure SplitCmdLine(strIn: string; pOut: TStrings; const Line: integer; IsFunction: TIsFunctionName);
var
  LPos, LEnd: Integer;

  // the first character from APos on that is not blank
  function AfterBlanks(APos: Integer): Integer;
  begin
    Result := APos;
    while (Result <= LEnd) and (strIn[Result] <= ' ') do
      Inc(Result);
  end;

  // the blanks at LPos are inside of an expression that began at AStart
  function GoesOn(AStart: Integer): Boolean;
  var
    LNext, LName: Integer;
    LText, LFunction: string;
  begin
    LNext := AfterBlanks(LPos);
    if (LNext > LEnd) or (strIn[LNext] = ',') then
      Exit(False);
    // the command itself, also as "! name"
    if (pOut.Count = 0) or ((pOut.Count = 1) and (pOut[0] = '!')) then
      Exit(False);
    LText := Copy(strIn, AStart, LPos - AStart);
    if AtOperator(strIn, LNext) or EndsWithOperator(LText) then
      Exit(True);
    Result := False;
    if strIn[LNext] <> '(' then
      Exit;
    // "name (": a call, or a comma is missing
    LName := Length(LText);
    while (LName > 0) and (LText[LName] in ['A'..'Z', 'a'..'z', '0'..'9', '_', '~']) do
      Dec(LName);
    LFunction := Copy(LText, LName + 1, MaxInt);
    if (LFunction = '') or (LFunction[1] in ['0'..'9']) then
      Exit;
    // #name calls a subroutine
    Result := ((LName > 0) and (LText[LName] = '#')) or IsFunction(LFunction);
    if not Result then
      raise EScript.Create_ErrorFmt(STR_SCRIPT_ERR_COMMA, [LText], SCRIPT_ERR_C_COMMA, Line);
  end;

  // the outer quotes stay, doubled ones inside become one; without a closing
  // quote the part goes to the end of the line and the quote is added.
  // False: the text is only the begin of an expression, LPos stays
  function ReadQuoted(out APart: string): Boolean;
  var
    LStart: Integer;
    LQuote: Char;
    LClosed: Boolean;
  begin
    LStart := LPos;
    LQuote := strIn[LPos];
    APart := LQuote;
    LClosed := False;
    Inc(LPos);
    while (LPos <= LEnd) and not LClosed do
    begin
      if strIn[LPos] = LQuote then
        if (LPos < LEnd) and (strIn[LPos + 1] = LQuote) then
          Inc(LPos)
        else
          LClosed := True;
      APart := APart + strIn[LPos];
      Inc(LPos);
    end;
    if not LClosed then
      APart := APart + LQuote;
    Result := (LPos > LEnd) or (strIn[LPos] = ',') or
      ((strIn[LPos] <= ' ') and not GoesOn(LStart));
    if not Result then
      LPos := LStart;
  end;

  // up to a comma outside of parentheses and quotes, or a blank that ends the expression
  function ReadPlain: string;
  var
    LStart, LDepth: Integer;
    LQuote, c: Char;
  begin
    LStart := LPos;
    LDepth := 0;
    LQuote := #0;
    while LPos <= LEnd do
    begin
      c := strIn[LPos];
      if LQuote <> #0 then
      begin
        if c = LQuote then
          LQuote := #0;
      end
      else if c in ['''', '"'] then
        LQuote := c
      else if c = '(' then
        Inc(LDepth)
      else if c = ')' then
        Dec(LDepth)
      else if LDepth <= 0 then
      begin
        if c = ',' then
          Break;
        if c <= ' ' then
        begin
          if not GoesOn(LStart) then
            Break;
          LPos := AfterBlanks(LPos);
          Continue;
        end;
      end;
      Inc(LPos);
    end;
    if LQuote <> #0 then
      raise EScript.Create_Error(STR_SCRIPT_ERR_UNCLOSED_STRING, SCRIPT_ERR_C_UNCLOSED_STRING, Line);
    if LDepth <> 0 then
      raise EScript.Create_Error(STR_SCRIPT_ERR_UNCLOSED_PARENTHESIS,
        SCRIPT_ERR_C_UNCLOSED_PARENTHESIS, Line);
    Result := Copy(strIn, LStart, LPos - LStart);
  end;

  // pOut ends with the name of "!name" or "! name"
  function AfterExternName: Boolean;
  begin
    case pOut.Count of
      1: Result := (Length(pOut[0]) > 1) and (pOut[0][1] = '!');
      2: Result := pOut[0] = '!';
    else
      Result := False;
    end;
  end;

var
  LPart: string;
begin
  pOut.BeginUpdate;
  try
    pOut.Clear;
    LEnd := Length(strIn);
    LPos := AfterBlanks(1);
    while LPos <= LEnd do
    begin
      if strIn[LPos] = ',' then
        LPart := '' // nothing before the comma
      else if not (strIn[LPos] in ['''', '"']) or not ReadQuoted(LPart) then
        LPart := ReadPlain;
      pOut.Add(LPart);
      LPos := AfterBlanks(LPos);
      if (LPos <= LEnd) and (strIn[LPos] = ',') then
      begin
        // the comma there separates the first argument, which is empty, from the next one
        if AfterExternName then
          pOut.Add('');
        LPos := AfterBlanks(LPos + 1);
        // a comma at the end is followed by an empty argument, like ,,
        if LPos > LEnd then
          pOut.Add('');
      end;
    end;
  finally
    pOut.EndUpdate;
  end;
end;

procedure CommandSplit(strIn: string; pOut: TStrings);
var
  i: integer;
  cQuote: char;
  bQuote: boolean;
  bRem: boolean;
  s: string;
begin
  pOut.BeginUpdate;
  try
    pOut.Clear;
    i := 1;
    bQuote := False;
    bRem := False;
    cQuote := #0;
    s := '';
    while (i <= Length(strIn)) and (not bRem) do
    begin
      case strIn[i] of
        '''', '"':
          begin
            if bQuote and (cQuote = strIn[i]) then
              bQuote := False
            else if not bQuote then
            begin
              bQuote := True;
              cQuote := strIn[i];
            end;
            s := s + strIn[i];
          end;
        ':':
          begin
            if not bQuote then
            begin
              s := Trim(s);
              if s <> '' then
                pOut.Add(s);
              s := '';
            end
            else
              s := s + strIn[i];
          end;
        '=':
          begin
            if Trim(s) = '' then
              bRem := True
            else
              s := s + '=';
          end;
      else
        s := s + strIn[i];
      end;
      Inc(i);
    end;
    s := Trim(s);
    if s <> '' then
      pOut.Add(s);
  finally
    pOut.EndUpdate;
  end;
end;

type
  TVarType = (vt_Var, vt_Spec, vt_Struct);


const
  { commands of the operators }
  _OPERATOR_COMMANDS: array[xaNegate..xaGreaterEqual] of TRuntimeCommandKind = (
    rckPushOPNeg, rckPushOPLogNot,
    rckPushOPPower, rckPushOPMul, rckPushOPIntDiv, rckPushOPFloatDiv, rckPushOPMod,
    rckPushOPRol, rckPushOPRor, rckPushOPAnd,
    rckPushOPAdd, rckPushOPSub, rckPushOPOr, rckPushOPXor,
    rckPushOPEq, rckPushOPNeq, rckPushOPLt, rckPushOPLEq, rckPushOPGt, rckPushOPGEq);


  VARKIND_NAMES: array[vkNone..vkQWord] of string = (
    'NONE',
    'TEXT',
    'CHAR',
    'BYTE',
    'WORD',
    'LONGWORD',
    'SIGQWORD',
    'FILE',
    'VARREF',
    'DOUBLE',
    'SINGLE',
    'EXTENDED',
    'SIGBYTE',
    'SIGWORD',
    'SIGLONGWORD',
    'QWORD'
    );

  MY_SIG = $528B0124;


  _KNOWN_FUNCTIONS: array[fk_First..fk_Last] of string = (
    'SCRIPTPOS',
    'SCRIPTLINE',
    'FILEEXISTS',
    'TEXTLEN',
    'TEXTPOS',
    'TEXTCOPY',
    'ISHEX',
    'HEX2NUM',
    'EXTRACTNAME',
    'EXTRACTPATH',
    'MSGBOX',
    'NONE',
    'TEXT',
    'CHAR',
    'BYTE',
    'WORD',
    'DWORD',
    'QWORD',
    'LOOP',
    'DATA2TEXT',
    'SCRIPTFILENAME',
    'NUMBER_RADIX',
    'NUMBER_PREFIX',
    'NUMBER_SUFFIX',
    'PARAM_COUNT',
    'PARAMS',
    'FILEOPEN',
    'FILEPOS',
    'FILESIZE',
    'FILEREAD',
    'FILEWRITE',
    'RANDOM',
    'DEREF',
    'TEXT2DATA',
    'FILEGETPROP',
    'TAG_POS',
    'TAG_LEN',
    'ENVPARSE',
    'ISNUMBER',
    'TYPEOF',
    'SHELL',
    'TEXTUPPER',
    'TEXTLOWER',
    'TEXTCHOP',
    'ERRORMESSAGE',
    'ERRORLINE',
    'ERRORNUMBER',
    'REGREAD',
    'CALL',
    'ARGC',
    'TYPEOFSTACK',
    'TEXTCONVERT',
    'TEXTCUT',
    'FILEREADBE',
    'FILEWRITEBE',
    'HEX2BIN',
    'BIN2HEX',
    'TEXT2DATABE',
    'DATA2TEXTBE',
    'QRANDOM',
    'SINGLE',
    'DOUBLE',
    'EXTENDED',
    'ISFLOAT',

    'DEC',
    'BIN',
    'HEX',
    'OCT',
    'SIGQWORD',
    'SIGBYTE',
    'SIGWORD',
    'SIGLONGWORD',
    'LONGWORD',
    'BYTESTRING',
    'TEXTC',
    'FILEGETHANDLE',
    'TEXTUNPACK',
    'EXTERN'
    );

var
  // of CompilerCommandNames and _KNOWN_FUNCTIONS: searched for every line and
  // every name of a script
  CommandIndex, FunctionIndex: TNameIndex;

function NewNameIndex(const Names: array of string): TNameIndex;
var
  i: Integer;
begin
  Result := TNameIndex.Create;
  for i := 0 to High(Names) do
    Result.Add(Names[i], i);
end;

// -1: no such name
function IndexOfName(Index: TNameIndex; const UpperName: string): Integer;
begin
  if not Index.TryGetValue(UpperName, Result) then
    Result := -1;
end;

{ size of a value; -1: the type has no fixed size }
function SizeOfVarKind(vk: TPluginVarKind): integer;
begin
  case vk of
    vkNone: Result := 0;
    vkChar: Result := sizeof(Char);
    vkByte: Result := sizeof(Byte);
    vkWord: Result := sizeof(Word);
    vkLongWord: Result := sizeof(LongWord);
    vkSigQWord: Result := sizeof(int64);
    vkQWord: Result := sizeof(QWord);
    vkSigByte: Result := sizeof(ShortInt);
    vkSigWord: Result := sizeof(SmallInt);
    vkSigLongWord: Result := sizeof(LongInt);
    vkSingle: Result := sizeof(single);
    vkDouble: Result := sizeof(double);
    vkExtended: Result := sizeof(TFloat80);
  else
    Result := -1;
  end;
end;

// finds a data type name; False if s names no simple type
function FindVarKind(const s: string; out vk: TPluginVarKind): boolean;
var
  i: integer;
begin
  if AnsiSameText(s, 'DWORD') then // the same as LONGWORD
    i := Ord(vkLongWord)
  else
    i := AnsiIndexText(s, VARKIND_NAMES);
  Result := i <> -1;
  if Result then
    vk := TPluginVarKind(i)
  else
    vk := vkNone;
end;

function StrDup(const s: string; Times: integer): string;
var
  i: Integer;
begin
  Result := '';
  if (Times <= 0) or (s = '') then
    Exit;
  if Int64(Length(s)) * Times > High(Integer) then
    raise ERangeError.Create(STR_SCRIPT_ERR_TEXT_LENGTH);
  SetLength(Result, Length(s) * Times);
  for i := 0 to Times - 1 do
    Move(s[1], Result[i * Length(s) + 1], Length(s));
end;

(* the text of a script ends at the first #0: a binary file fails at its first
  line instead of being read and preprocessed as a whole. The file is read in blocks up to the first 0 byte;
  the encoding is decided on the kept part only (see FileTextToUtf8) *)
function ReadScriptFile(const AName: string): string;

  { the program loads it to run it, nobody gets to see the text: the script
    that an ai tool has sent and the scripts in the scripts folder }
  function IsOwn: Boolean;
  begin
    Result := ((ToolScriptFile <> '') and SameText(AName, ToolScriptFile)) or
      (IsScriptFileName(AName) and IsLocalPath(ExpandFileName(AName)) and
      IsReallyInFolder(AName, ScriptsFolder));
  end;

const
  BLOCK_SIZE = 65536;
var
  F: TFileStream;
  Len, Got, p, Want: integer;
  Size: Int64;
begin
  Result := '';
  Len := 0;
  if IsOwn then
    F := TOwnFileStream.Create(AName, fmOpenRead or fmShareDenyWrite)
  else
    F := TGateFileStream.Create(AName, fmOpenRead or fmShareDenyWrite);
  try
    // one allocation for the whole file (reading stops at the first 0 byte)
    Size := F.Size;
    if Size > High(integer) - 1 then
      Size := High(integer) - 1;
    SetLength(Result, Size);
    while Len < Size do
    begin
      Want := Size - Len;
      if Want > BLOCK_SIZE then
        Want := BLOCK_SIZE;
      Got := F.Read(Result[Len + 1], Want);
      if Got <= 0 then
        Break;
      p := IndexByte(Result[Len + 1], Got, 0);
      if p >= 0 then
      begin
        Inc(Len, p);
        Break;
      end;
      Inc(Len, Got);
    end;
    SetLength(Result, Len);
  finally
    F.Free;
  end;
  Result := FileTextToUtf8(Result);
end;

// the same rule for a script that is given as text
function CutAtNul(const S: string): string;
var
  p: integer;
begin
  p := Pos(#0, S);
  if p > 0 then
    Result := Copy(S, 1, p - 1)
  else
    Result := S;
end;

procedure TScript.ParsePreprocess(slIn, slOut: TStrings; FName: string);

  // a line of a here document as part of one text literal (many joined ones
  // would take long for a big one). a backslash works as in any literal; one
  // before such a character is dropped
  procedure AddLine(Text: TStringBuilder; const s: string);
  var
    i: integer;
    bBackslash: boolean;
  begin
    bBackslash := False;
    for i := 1 to Length(s) do
      if s[i] in [#0..#31, '"', '!'] then
      begin
        if bBackslash then
          Text.Length := Text.Length - 1;
        bBackslash := False;
        Text.Append('\0x' + IntToHex(Ord(s[i]), 2));
      end
      else
      begin
        bBackslash := (s[i] = '\') and not bBackslash;
        Text.Append(s[i]);
      end;
  end;

  procedure DoHereDocuments(var sIn: TStrings);
  var
    sOut: TStrings;
    i, j, k: integer;
    s: string;
    Text: TStringBuilder;
  begin
    sOut := TStringList.Create;
    try
      i := 0;
      while i < sIn.Count do
      begin
        s := sIn[i];
        if Trim(s) = '_END_' then
          Break;
        FErrorLine := i + 1;
        Inc(i);
        if Length(s) < 3 then
          sOut.Add(s)
        else
        begin
          if Copy(s, Length(s) - 1, 2) = '<<' then
          begin
            // start of a here document; without a closing line the error
            // comes at once instead of after collecting the rest of the file
            k := i;
            while (k < sIn.Count) and (sIn[k] <> '>>') do
              Inc(k);
            if k >= sIn.Count then
              Error(STR_SCRIPT_ERR_HEREDOC, SCRIPT_ERR_C_HEREDOC);
            Text := TStringBuilder.Create;
            try
              Text.Append(Copy(s, 1, Length(s) - 2) + '("');
              for j := i to k - 1 do
                if j < k - 1 then
                  AddLine(Text, sIn[j] + #13#10)
                else
                  AddLine(Text, sIn[j]);
              Text.Append('")');
              sOut.Add(Text.ToString);
            finally
              Text.Free;
            end;
            // the numbers of the lines after it stay the same
            for j := i to k do
              sOut.Add('');
            i := k + 1;
          end
          else
            sOut.Add(s);
        end;
      end;
      sIn.Assign(sOut);
    finally
      sOut.Free;
    end;
  end;

  procedure DoLineConnections(var sIn: TStrings);
  var
    sOut: TStrings;
    i: integer;
    s, s1: string;
  begin
    sOut := TStringList.Create;
    try
      i := 0;
      while i < sIn.Count do
      begin
        s := sIn[i];
        if Trim(s) = '_END_' then
          Break;
        FErrorLine := i + 1;
        Inc(i);
        if (Copy(TrimLeft(s), 1,1) = '~') then
        begin
          s := TrimLeft(s);
          Delete(s,1,1);
          s := TrimLeft(s);
          if sOut.Count > 0 then
          begin
            s1 := TrimRight(sOut[sOut.Count-1]);
            if s1 = '' then
              s1 := ' ';
            sOut[sOut.Count-1] := '';
            if s1[Length(s1)] <> ' ' then
              sOut.Add(s1+' '+s)
            else
              sOut.Add(s1+s);
          end
          else
            Error(STR_SCRIPT_ERR_LINECONCAT, SCRIPT_ERR_C_LINECONCAT);
        end
        else
          sOut.Add(s);
      end;
      sIn.Assign(sOut);
    finally
      sOut.Free;
    end;
  end;

  procedure Recurse(slIn, slOut: TStrings; FName: string);
  var
    i, j, idx: integer;
    s: string;
    sl: TStrings;
    bRequire: boolean;

    // an include without path is searched next to the script, then in
    // scripts\inc
    function ResolveInclude(const AName: string): string;
    begin
      Result := AName;
      if ExtractFilePath(AName) = '' then
      begin
        if GateFileExists(ExtractFilePath(FScriptFileName) + AName) then
          Result := ExtractFilePath(FScriptFileName) + AName
        else if GateFileExists(IncludeTrailingPathDelimiter(SCRIPT_INCLUDE_PATH) + AName) then
          Result := IncludeTrailingPathDelimiter(SCRIPT_INCLUDE_PATH) + AName;
      end;
    end;

  begin
    bRequire := False;
    FErrorFile := FName;
    DoHereDocuments(slIn);
    DoLineConnections(slIn);
    if Bool(slIn.Count) then
    begin
      j := 1;
      idx := FIncludes.IndexOf(FName);
      if idx = -1 then
        idx := FIncludes.Add(FName);
      slOut.AddObject(CompilerCommandNames[cck_ScriptFileName] + ' ' + IntToStr(idx), Pointer(j));
      for i := 0 to Pred(slIn.Count) do
      begin
        s := UpperCase(slIn[i]);
        if (Pos('INCLUDE ''', s) <> 1) and (Pos('REQUIRE ''', s) <> 1) then
          slOut.AddObject(slIn[i], Pointer(j))
        else
        begin
          bRequire := Pos('REQUIRE ''', s) = 1;
          s := Copy(s, 10, MaxInt);
          if Copy(s,1,1) = '*' then
          begin
            Delete(s,1,1);
            s := ChangeFileExt(ExtractFileName(FName), '')+s;
          end;
          if Copy(s, Length(s), 1) = '''' then
            Delete(s, Length(s), 1);
          s := ResolveInclude(s);
          FErrorLine := j;
          if not GateFileExists(s) then
            Error(STR_SCRIPT_ERR_INCLUDE, s, SCRIPT_ERR_C_INCLUDE);
          if (not bRequire) or (FIncludes.IndexOf(s) = -1) then
          begin
            sl := TStringList.Create;
            try
              sl.Text := ReadScriptFile(s);
              Recurse(sl, slOut, s);
              FErrorFile := FName;
              slOut.AddObject(CompilerCommandNames[cck_ScriptFileName] + ' ' + IntToStr(idx), Pointer(j));
            finally
              sl.Free;
            end;
          end;
        end;
        Inc(j);
      end;
    end;
  end;
begin
  FIncludes.Clear;
  Recurse(slIn, slOut, FName);
end;

// a text literal without escapes
function ConstantText(const S: string; out Text: string): Boolean;
begin
  Text := Copy(S, 2, Length(S) - 2);
  Result := (Length(S) > 2) and (S[1] in ['''', '"']) and (S[Length(S)] = S[1]) and
    (Pos(S[1], Text) = 0) and (Pos('\', Text) = 0);
end;

procedure TScript.CompileScript(pIn: TStrings; pOut: TStream);
var
  ICurrentLine, ICurrentScript: integer;
  slConsts,
    slLabelsJump: TStrings;
  // upper case name -> index in slConsts; every word of the script is looked up
  ConstIndex: TNameIndex;
  FLocalPos, FLocalPosInit: integer;
  FLOcalScope: string;
  FLOCALLine,
    FIFLine,
    FREPEATLine,
    FWHILELine: integer;
  il_If, il_repeat, il_while1, il_whileNew: array of integer;
  sStructs: TStructures;

  function FindVarStructMember(const sVar, Scope: string;
    out vk: TPluginVarKind; out _Pos, _Len: integer; Scopeonly: boolean = False): integer;
  var
    i, structindex: integer;
    sVarName, sVar2: string;
    bFound: boolean;
  begin
    if Pos('~', sVar) = 0 then
      Result := -1
    else
    begin
      sVarName := Copy(sVar, 1, Pos('~', sVar)-1);
      Result := FVarNames.IndexOf(Scope+sVarName);
      if (Result = -1) and (not ScopeOnly) and (Scope <> '') then
        Result := FVarNames.IndexOf(sVarName);
      if Result > -1 then
      begin
        structindex := GetVarStructIndex(Result);
        if structindex = -1 then
          Result := -1
        else
        begin
          // find the member
          _Pos := 0;
          _Len := 0;
          sVar2 := Copy(sVar, Pos('~', sVar)+1, MaxInt);
          repeat
            bFound := False;
            i := Pos('~', sVar2);
            if i > 0 then
            begin
              sVarName := Copy(sVar2, 1, i-1);
              sVar2 := Copy(sVar2, i+1, MaxInt)
            end
            else
            begin
              sVarName := sVar2;
              sVar2 := '';
            end;
            with sStructs[structindex] do
            begin
              if Params = nil then
              begin
                Result := -1;
                Exit;
              end
              else
                for i := 0 to Length(Params)-1 do
                  if UpperCase(Params[i].Name) = UpperCase(sVarName) then
                  begin
                    // found
                    if (sVar2 <> '') then
                    begin
                      if not Params[i].IsStructure then
                      begin
                        Result := -1;
                        Exit;
                      end
                      else
                      begin
                        structindex := Params[i].Index;
                        bFound := True;
                        Break;
                      end;
                    end
                    else
                    begin
                       if Params[i].IsStructure then
                       begin
                         _Len := sStructs[Params[i].Index].Len;
                         vk := vkText;
                       end
                       else
                       begin
                         _Len := Params[i].Len;
                         vk := Params[i].Kind;
                       end;
                       Exit;
                    end;
                  end
                  else
                  begin
                    if Params[i].IsStructure then
                      Inc(_Pos , sStructs[Params[i].Index].Len)
                    else
                      Inc(_Pos , Params[i].Len);
                  end;
                if not bFound then
                begin
                  Result := -1;
                  Exit;
                end;
            end;
          until sVar2 = '';
        end;
      end;
    end;
  end;

  function FindVarStructMemberAndUse(const sVar, Scope: string;
    out vk: TPluginVarKind; out _Pos, _Len: integer; Scopeonly: boolean = False): integer;
  var
    i: integer;
  begin
    Result := FindVarStructMember(sVar, Scope, vk, _Pos, _Len, ScopeOnly);
    if Result > -1 then
    begin
      i := PtrInt(FVarNames.Objects[Result]);
      i := i or VAR_DATA_USED;
      FVarNames.Objects[Result] := Pointer(i);
    end;
  end;

procedure WriteCommand(const Command: TRuntimeCommandKind);
  var
    cmd: TRuntimeCommandKind;
  begin
    if Command = rck_RTL_Invalid then
      Error(STR_SCRIPT_ERR_UNSUPPORTED, '', SCRIPT_ERR_C_UNSUPPORTED);
    inc(FCommandIndex);
    if FCommandIndex > 15 then
    begin
      FCommandIndex := 0;
      pOut.WriteBuffer(ICurrentLine, sizeof(ICurrentLine));
      pOut.WriteBuffer(ICurrentScript, sizeof(ICurrentScript));
      cmd := rck_RTL_DoOnCommand;
      pOut.WriteBuffer(cmd, sizeof(Command));
    end;
    pOut.WriteBuffer(ICurrentLine, sizeof(ICurrentLine));
    pOut.WriteBuffer(ICurrentScript, sizeof(ICurrentScript));
    pOut.WriteBuffer(Command, sizeof(Command));
  end;

  procedure CompileCommand(sIn: string);
  var
    aParams: TStrings;
    cck: TCompilerCommandKind;

    function CheckParamCount(MinParams: integer; MaxParams: integer = MaxInt):
        integer;
    var
      s: string;
    begin
      Result := Pred(aParams.Count);
      if (Result < MinParams) or (Result > MaxParams) then
      begin
        if MinParams = MaxParams then
          s := Format(STR_SCRIPT_ERR_PARAMCOUNT_FIXED, [CompilerCommandNames[cck],
            MinParams])
        else if MaxParams = MaxInt then
          s := Format(STR_SCRIPT_ERR_PARAMCOUNT_ATLEAST, [CompilerCommandNames[cck],
            MinParams])
        else
          s := Format(STR_SCRIPT_ERR_PARAMCOUNT_RANGE, [CompilerCommandNames[cck],
            MinParams, MaxParams]);
        raise EScript.Create_Error(s, SCRIPT_ERR_C_PARAMCOUNT, ICurrentLine);
      end;
    end;

    procedure CheckLetParam(const i: integer);
    begin
      if Trim(aParams[i]) <> '=' then
        raise EScript.Create_ErrorFmt(STR_SCRIPT_ERR_OPERATOR, [aParams[i]],
          SCRIPT_ERR_C_OPERATOR, ICurrentLine)
    end;

    function CheckIdentName(const sIn: string): string;
    var
      i: Integer;
    begin
      Result := Trim(sIn);
      if Length(Result) > 0 then
        for i := 1 to Length(Result) do
          case Result[i] of
            '_', 'a'..'z', 'A'..'Z': ;
            '0'..'9':
              if i = 1 then
              begin
                Result := '';
                Break;
              end;
          else
            Result := '';
            Break;
          end;
      if Result = '' then
        raise EScript.Create_ErrorFmt(STR_SCRIPT_ERR_IDENTIFIERNAME, [sIn],
          SCRIPT_ERR_C_IDENTIFIERNAME, ICurrentLine);
    end;


    procedure NotApplicableToSpecialVars(const s: string);
    begin
      Error(STR_SCRIPT_ERR_NOSPECVARHERE, s, SCRIPT_ERROR_SPECIAL_VAR);
    end;

    procedure NotApplicableToStructures(const s: string);
    begin
      Error(STR_SCRIPT_ERR_NOSTRUCTHERE, s, SCRIPT_ERROR_STRUCTURE);
    end;

  type
    TVarParam = record
      Index,
      Position, Len: integer;
      vt: TVarType;
      vk: TPluginVarKind;
    end;

    TDllVarParam = record
      _vk: TPluginVarKind;
      _ByRef: Boolean;
      _Len: Word;
      _Struct: integer;
    end;

    function IndexOfStructure(SName: string): integer;
    var
      i: integer;
    begin
      sName := Trim(UpperCase(sName));
      Result := -1;
      if Length(sStructs) > 0 then
        for i  := 0 to Length(sStructs) - 1 do
          if sStructs[i].Ident = SName then
          begin
            Result := i;
            Break;
          end;
    end;

    function CrackDllParamType(const sPar: string): TDllVarParam;
    var
      s,a: string;
      n: integer;
    begin
      s := sPar;
      with Result do
      begin
        _Struct := -1;
        if Copy(s,1,1) = '@' then
        begin
          _ByRef := True;
          Delete(s,1,1);
        end
        else
          _ByRef := False;
        n := Pos('[', s);
        if n = 0 then
          _Len := 0
        else
        begin
          a := Copy(s, n+1, MaxInt);
          Delete(s,n,MaxInt);
          s := Trim(s);
          if Copy(a,Length(a),1) <> ']' then
            raise EScript.Create_ErrorFmt(STR_SCRIPT_ERR_SYNTAX, [sPar],
              SCRIPT_ERR_C_SYNTAX, ICurrentLine); // only one return value possible
          Delete(a,Length(a),1);
          _Len := CheckRadixToInt(Trim(a));
          if _Len <> CheckRadixToInt(Trim(a)) then
            // overflow
            raise EScript.Create_ErrorFmt(STR_SCRIPT_ERR_SYNTAX, ['['+Trim(a)+']'],
              SCRIPT_ERR_C_SYNTAX, ICurrentLine); // only one return value possible
        end;
        s := Trim(s);
        if (not FindVarKind(s, _vk)) or ((_Len <> 0) and (_Vk <> vkText)) then
        begin
          n := IndexOfStructure(s);
          if (n > -1) and (_Len = 0) then
          begin
            _Struct := n;
            _Len := sStructs[n].Len;
            _Vk := vkText;
          end
          else
            raise EScript.Create_ErrorFmt(STR_SCRIPT_ERR_VARTYPE, [s],
              SCRIPT_ERR_C_VARTYPE, ICurrentLine);
        end;
      end;
    end;

    function CrackVarParam(const i: integer; const AllowSpec, AllowStruct: boolean;
      const AllowedKinds: TPluginVarKinds): TVarParam;
    var
      s: string;
      bP, bIsDll: boolean;
    begin
      with Result do
      begin
        s := AnsiUpperCase(Trim(aParams[i]));
        Index := FindVarNameAndUse(s, FLocalScope);
        if Index > -1 then
        begin
          vt := vt_Var;
          vk := GetVarKindAndMarkAsUsed(index);
          if not (vk in AllowedKinds) then
            TypeMismatchError;
        end
        else
        begin
          if IsKnownFunction(s, 0, ICurrentLine, Index,
            FScriptOptions.ReadTags, vk, bP, bIsDll) then
          begin
            vt := vt_Spec;
            vk := vkText;
            if not AllowSpec then
              NotApplicableToSpecialVars(AnsiUpperCase(s));
            if (vk <> vk_Unknown) then
              if not (vk in AllowedKinds) then
                TypeMismatchError;
          end
          else
          begin
            Index := FindVarStructMemberAndUse(s, FLocalScope, vk, Position, Len);
            if Index = -1 then
              raise EScript.Create_ErrorFmt(STR_SCRIPT_ERR_UNDEF_VAR, [s],
                SCRIPT_ERR_C_UNDEF_VAR, ICurrentLine)
            else
            begin
              if not AllowStruct then
                NotApplicableToStructures(AnsiUpperCase(s));

              vt := vt_Struct;
              if not (vk in AllowedKinds) then
                TypeMismatchError;
            end;
          end;
        end;
      end;
    end;

    function SubstituteConsts(const S: string): string;
    var
      Quote: Char;
      InQuote: Boolean;
      i,
        j: integer;
      S1: string;
    begin
      Result := '';
      Quote := #0;
      InQuote := False;
      i := 1;
      S1 := '';
      while i <= Length(S) do
      begin
        if InQuote then
        begin
          Result := Result + S[i];
          if S[i] = Quote then
            InQuote := False;
          Inc(i);
        end
        else
        begin
          case S[i] of
            '"', '''':
              begin
                Quote := s[i];
                InQuote := True;
                Result := Result + S[i];
                Inc(I);
              end;
            '_', 'A'..'Z', 'a'..'z':
              begin
                S1 := S[i];
                repeat
                  Inc(i);
                  if (i <= Length(s)) and (s[i] in ['_', 'a'..'z', 'A'..'Z',
                    '0'..'9']) then
                    S1 := S1 + s[i]
                  else
                    Break;
                until False;
                if not ConstIndex.TryGetValue(UpperCase(S1), j) then
                  Result := Result + S1
                else
                  Result := Result + SubstituteConsts(slConsts.ValueFromIndex[j])
              end;
          else
            Result := Result + S[i];
            Inc(I);
          end;
        end;
      end;
    end;

    { the value of a literal is replaced by a number }
    procedure SetIntLiteral(var ALiteral: TExprStep; AValue: Int64);
    begin
      ALiteral.Action := xaInt;
      ALiteral.Int := AValue;
    end;

    procedure SetFloatLiteral(var ALiteral: TExprStep; AValue: TFloat80);
    begin
      ALiteral.Action := xaFloat;
      ALiteral.Float := AValue;
    end;

    { a text with one character counts as number }
    function CharLiteralValue(const ALiteral: TExprStep): Integer;
    begin
      if Length(ALiteral.Text) <> 1 then
        TypeMismatchError;
      Result := Ord(ALiteral.Text[1]);
    end;

    procedure FoldUnary(AOperator: TExprAction; var A: TExprStep);
    begin
      case AOperator of
        xaNegate:
          case A.Action of
            xaInt: A.Int := -A.Int;
            xaFloat: A.Float := -A.Float;
            xaText: A.Text := Chr((256 - CharLiteralValue(A)) and $FF);
          end;
        xaNot:
          case A.Action of
            xaInt: A.Int := Ord(A.Int = 0);
            xaFloat: SetIntLiteral(A, Ord(A.Float = 0));
            xaText: SetIntLiteral(A, Ord(CharLiteralValue(A) = 0));
          end;
      end;
    end;

    { the result of a comparison goes to A; False: the operator is none }
    function FoldComparison(AOperator: TExprAction; var A: TExprStep;
      ALess, AEqual, AGreater: Boolean): Boolean;
    var
      LHolds: Boolean;
    begin
      Result := True;
      case AOperator of
        xaEqual: LHolds := AEqual;
        xaNotEqual: LHolds := not AEqual;
        xaLess: LHolds := ALess;
        xaGreater: LHolds := AGreater;
        xaLessEqual: LHolds := ALess or AEqual;
        xaGreaterEqual: LHolds := AGreater or AEqual;
      else
        Exit(False);
      end;
      SetIntLiteral(A, Ord(LHolds));
    end;

    function FoldInts(AOperator: TExprAction; var A: TExprStep; B: Int64): Boolean;
    begin
      Result := True;
      case AOperator of
        xaAdd: A.Int := A.Int + B;
        xaSubtract: A.Int := A.Int - B;
        xaMultiply: A.Int := A.Int * B;
        xaIntDivide: A.Int := A.Int div B;
        xaFloatDivide: SetFloatLiteral(A, F80FromInt64(A.Int) / F80FromInt64(B));
        xaPower: A.Int := OrdinalPower(A.Int, B);
        xaModulo: A.Int := OrdinalMod(A.Int, B);
        xaShiftLeft: A.Int := A.Int shl B;
        xaShiftRight: A.Int := A.Int shr B;
        xaAnd: A.Int := A.Int and B;
        xaOr: A.Int := A.Int or B;
        xaXor: A.Int := A.Int xor B;
      else
        Result := FoldComparison(AOperator, A, A.Int < B, A.Int = B, A.Int > B);
      end;
    end;

    { at least one of the numbers is no integer }
    function FoldFloats(AOperator: TExprAction; var A: TExprStep; X, Y: TFloat80): Boolean;
    begin
      Result := True;
      case AOperator of
        xaAdd: SetFloatLiteral(A, X + Y);
        xaSubtract: SetFloatLiteral(A, X - Y);
        xaMultiply: SetFloatLiteral(A, X * Y);
        xaFloatDivide: SetFloatLiteral(A, X / Y);
        xaPower: SetFloatLiteral(A, F80Power(X, Y));
      else
        Result := FoldComparison(AOperator, A, X < Y, X = Y, X > Y);
      end;
    end;

    { at least one of the literals is a text }
    function FoldTexts(AOperator: TExprAction; var A: TExprStep; const B: TExprStep): Boolean;
    begin
      Result := True;
      if (A.Action = xaText) and (B.Action = xaText) then
      begin
        if AOperator = xaAdd then
          A.Text := A.Text + B.Text
        else
          Result := FoldComparison(AOperator, A, A.Text < B.Text, A.Text = B.Text,
            A.Text > B.Text);
      end
      else if (AOperator = xaAdd) and (B.Action = xaInt) then
        SetIntLiteral(A, CharLiteralValue(A) + B.Int)
      else if (AOperator = xaAdd) and (A.Action = xaInt) then
        A.Int := A.Int + CharLiteralValue(B)
      else if (AOperator = xaMultiply) and (B.Action = xaInt) then
        A.Text := StrDup(A.Text, EnsureRange(B.Int, 0, High(Integer)))
      else
        Result := False;
    end;

    { applies an operator to two literals, the result goes to A;
      False: that is only possible at run time }
    function FoldBinary(AOperator: TExprAction; var A: TExprStep; const B: TExprStep): Boolean;

      function AsFloat(const ALiteral: TExprStep): TFloat80;
      begin
        if ALiteral.Action = xaInt then
          Result := F80FromInt64(ALiteral.Int)
        else
          Result := ALiteral.Float;
      end;

    begin
      if (A.Action = xaText) or (B.Action = xaText) then
        Result := FoldTexts(AOperator, A, B)
      else if (A.Action = xaInt) and (B.Action = xaInt) then
        Result := FoldInts(AOperator, A, B.Int)
      else
        Result := FoldFloats(AOperator, A, AsFloat(A), AsFloat(B));
    end;

  type
    { a literal that can still be calculated with, or a command and the bytes after it }
    TExprCode = record
      IsLiteral: Boolean;
      Literal: TExprStep;
      Command: TRuntimeCommandKind;
      Data: string;
      JumpLabel: string; // the position of this label follows
    end;

    procedure SetCommand(out ACode: TExprCode; ACommand: TRuntimeCommandKind);
    begin
      ACode := Default(TExprCode);
      ACode.Command := ACommand;
    end;

    procedure AddData(var ACode: TExprCode; const AValue; ASize: Integer);
    var
      LBytes: string;
    begin
      SetString(LBytes, PAnsiChar(@AValue), ASize);
      ACode.Data := ACode.Data + LBytes;
    end;

    procedure AddInteger(var ACode: TExprCode; AValue: Integer);
    begin
      AddData(ACode, AValue, sizeof(AValue));
    end;

    procedure UndefinedVariable(const AName: string);
    begin
      raise EScript.Create_ErrorFmt(STR_SCRIPT_ERR_UNDEF_VAR, [AName],
        SCRIPT_ERR_C_UNDEF_VAR, ICurrentLine);
    end;

    { AName: #label }
    procedure EncodeLabelCall(const AName: string; AParamCount: Integer; out ACode: TExprCode);
    var
      LLabel: string;
    begin
      LLabel := AnsiUpperCase(Copy(AName, 2, MaxInt));
      if FLabelNames.IndexOf(LLabel) = -1 then
        UnknownLabel(LLabel);
      if FScriptOptions.GlobalVars then
        SetCommand(ACode, rckPushPosCallGlobal)
      else
        SetCommand(ACode, rckPushPosCall);
      AddInteger(ACode, AParamCount);
      ACode.JumpLabel := LLabel;
    end;

    { False: there is no function with this name }
    function EncodeFunction(const AName: string; AParamCount: Integer;
      out ACode: TExprCode): Boolean;
    var
      LFunction: Integer;
      LKind: TPluginVarKind;
      LStoreCount, LIsDll: Boolean;
    begin
      Result := IsKnownFunction(AnsiUpperCase(AName), AParamCount, ICurrentLine, LFunction,
        FScriptOptions.ReadTags, LKind, LStoreCount, LIsDll);
      if not Result then
        Exit;
      if LIsDll then
      begin
        SetCommand(ACode, rckPushDllFunct);
        AddInteger(ACode, LFunction);
      end
      else if LFunction = fkLoop then
        SetCommand(ACode, rckPushVarLOOP)
      else if LFunction = fkArgC then
        SetCommand(ACode, rckPushVarARGC)
      else if LFunction = fkCallLabel then
      begin
        if AParamCount < 1 then
          raise EScript.Create_Error(Format(STR_SCRIPT_ERR_PARAMCOUNT_ATLEAST,
            [CompilerCommandNames[cckCall], 1]), SCRIPT_ERR_C_PARAMCOUNT, ICurrentLine);
        if FScriptOptions.GlobalVars then
          SetCommand(ACode, rckPushTextCallGlobal)
        else
          SetCommand(ACode, rckPushTextCall);
        AddInteger(ACode, AParamCount);
      end
      else if (LFunction >= fk_Start) and (LFunction <= fk_Last) then
      begin
        SetCommand(ACode, rckPushIntFunct);
        AddInteger(ACode, LFunction);
        if LStoreCount then
          AddInteger(ACode, AParamCount);
      end
      else
      begin
        SetCommand(ACode, rckPushExtFunct);
        AddInteger(ACode, AParamCount);
        AddInteger(ACode, LFunction);
      end;
    end;

    { size of a variable, structure, part of a structure or data type; -1: unknown }
    function SizeOfName(const AName: string): Integer;
    var
      LIndex, LPos, LLen: Integer;
      LKind: TPluginVarKind;
    begin
      Result := -1;
      LIndex := FindVarName(AName, FLocalScope);
      if LIndex > -1 then
      begin
        LKind := GetVarKind(LIndex);
        if LKind <> vkText then
          Exit(SizeOfVarKind(LKind));
        LIndex := GetVarStructIndex(LIndex);
        if LIndex > -1 then
          Result := sStructs[LIndex].Len;
        Exit;
      end;
      LIndex := IndexOfStructure(AName);
      if LIndex > -1 then
        Result := sStructs[LIndex].Len
      else if FindVarStructMember(AName, FLocalScope, LKind, LPos, LLen) > -1 then
        Result := LLen
      else if FindVarKind(AName, LKind) then
        Result := SizeOfVarKind(LKind);
    end;

    { translates a step that is no operator }
    procedure EncodeValue(const AStep: TExprStep; out ACode: TExprCode);
    var
      LIndex, LPos, LLen: Integer;
      LKind: TPluginVarKind;
      LName: string;
    begin
      ACode := Default(TExprCode);
      case AStep.Action of
        xaText, xaInt, xaFloat:
          begin
            ACode.IsLiteral := True;
            ACode.Literal := AStep;
          end;
        xaSize:
          begin
            LName := AnsiUpperCase(Copy(AStep.Text, 2, MaxInt));
            LLen := SizeOfName(LName);
            if LLen = -1 then
              raise EScript.Create_ErrorFmt(STR_SCRIPT_ERR_VARTYPE, [LName],
                SCRIPT_ERR_C_VARTYPE, ICurrentLine);
            ACode.IsLiteral := True;
            SetIntLiteral(ACode.Literal, LLen);
          end;
        xaCall:
          if AStep.Text[1] = '#' then
            EncodeLabelCall(AStep.Text, AStep.ParamCount, ACode)
          else if not EncodeFunction(AStep.Text, AStep.ParamCount, ACode) then
            raise EScript.Create_ErrorFmt(STR_SCRIPT_ERR_UNDEF_FUNC, [AStep.Text],
              SCRIPT_ERR_C_UNDEF_FUNC, ICurrentLine);
        xaName:
          begin
            LIndex := FindVarNameAndUse(AStep.Text, FLocalScope);
            if LIndex > -1 then
            begin
              SetCommand(ACode, rckPushVarSelf);
              AddInteger(ACode, LIndex);
            end
            else if AStep.Text[1] = '#' then
              EncodeLabelCall(AStep.Text, 0, ACode)
            else if AnsiUpperCase(AStep.Text) = 'PI' then
            begin
              ACode.IsLiteral := True;
              SetFloatLiteral(ACode.Literal, F80Pi);
            end
            else if not EncodeFunction(AStep.Text, 0, ACode) then
              UndefinedVariable(AStep.Text);
          end;
        xaRef:
          begin
            LIndex := FindVarNameAndUse(AStep.Text, FLocalScope);
            if LIndex = -1 then
              UndefinedVariable(AStep.Text);
            SetCommand(ACode, rckPushVarRef);
            AddInteger(ACode, LIndex);
          end;
        xaMember:
          begin
            LIndex := FindVarStructMemberAndUse(AStep.Text, FLocalScope, LKind, LPos, LLen);
            if LIndex = -1 then
              UndefinedVariable(AStep.Text);
            SetCommand(ACode, rckPushVarStruct);
            AddInteger(ACode, LIndex);
            AddData(ACode, LKind, sizeof(LKind));
            AddInteger(ACode, LLen);
            AddInteger(ACode, LPos);
          end;
      end;
    end;

    procedure WriteExprCode(const ACode: TExprCode);
    var
      LLen: Integer;
      LJump: string;
    begin
      if ACode.IsLiteral then
        case ACode.Literal.Action of
          xaText:
            begin
              WriteCommand(rckPushTextLiteral);
              LLen := Length(ACode.Literal.Text);
              pOut.WriteBuffer(LLen, sizeof(LLen));
              if LLen > 0 then
                pOut.WriteBuffer(ACode.Literal.Text[1], LLen);
            end;
          xaInt:
            begin
              WriteCommand(rckPushOrdinalLiteral);
              pOut.WriteBuffer(ACode.Literal.Int, sizeof(ACode.Literal.Int));
            end;
          xaFloat:
            begin
              WriteCommand(rckPushFloatLiteral);
              pOut.WriteBuffer(ACode.Literal.Float, sizeof(ACode.Literal.Float));
            end;
        end
      else
      begin
        WriteCommand(ACode.Command);
        if ACode.Data <> '' then
          pOut.WriteBuffer(ACode.Data[1], Length(ACode.Data));
        if ACode.JumpLabel <> '' then
        begin
          // UpdateLabels writes the position when all labels are known
          LJump := IntToHex(pOut.Position, 16) + ACode.JumpLabel;
          if Trim(FLocalScope) <> '' then
            LJump := LJump + '|' + FLocalScope;
          slLabelsJump.AddObject(LJump, Pointer(ICurrentLine));
          LLen := 0;
          pOut.WriteBuffer(LLen, sizeof(LLen));
        end;
      end;
    end;

    { the first parameter of a function as a constant: checked before the script runs.
      it has the codes from AFirst to ALast }
    procedure CheckConstantName(const ACodes: array of TExprCode; AFirst, ALast: Integer;
      const AFunction: string);
    begin
      if Assigned(FOnConstantName) and (AFirst = ALast) and ACodes[AFirst].IsLiteral and
        (ACodes[AFirst].Literal.Action = xaText) then
        FOnConstantName(FErrorFile, ICurrentLine, AnsiUpperCase(AFunction),
          ACodes[AFirst].Literal.Text);
    end;

    { compiles a parameter; operators between literals are calculated here }
    procedure CrackExpression(const i: integer);
    var
      LSteps: TExprSteps;
      LCodes: array of TExprCode;
      LFirst: array of Integer; // the first code of each value on the stack
      LCount, LDepth, LParams, LLast, j: Integer;
    begin
      try
        LSteps := ParseExpression(SubstituteConsts(aParams[i]));
        LCodes := nil;
        SetLength(LCodes, Length(LSteps));
        LFirst := nil;
        SetLength(LFirst, Length(LSteps));
        LCount := 0;
        LDepth := 0; // values on the stack at run time
        for j := 0 to High(LSteps) do
          case LSteps[j].Action of
            xaPlus..xaNot:
              begin
                if LDepth < 1 then
                  ExpressionSyntaxError;
                if LCodes[LCount - 1].IsLiteral then
                  FoldUnary(LSteps[j].Action, LCodes[LCount - 1].Literal)
                else if LSteps[j].Action <> xaPlus then
                begin
                  SetCommand(LCodes[LCount], _OPERATOR_COMMANDS[LSteps[j].Action]);
                  Inc(LCount);
                end;
              end;
            xaPower..xaGreaterEqual:
              begin
                if LDepth < 2 then
                  ExpressionSyntaxError;
                Dec(LDepth);
                if LCodes[LCount - 1].IsLiteral and LCodes[LCount - 2].IsLiteral and
                  FoldBinary(LSteps[j].Action, LCodes[LCount - 2].Literal,
                    LCodes[LCount - 1].Literal) then
                  Dec(LCount)
                else
                begin
                  SetCommand(LCodes[LCount], _OPERATOR_COMMANDS[LSteps[j].Action]);
                  Inc(LCount);
                end;
              end;
          else
            EncodeValue(LSteps[j], LCodes[LCount]);
            LParams := LSteps[j].ParamCount;
            Dec(LDepth, LParams);
            if LParams = 0 then
              LFirst[LDepth] := LCount
            else if (LSteps[j].Text[1] <> '#') and (LCodes[LCount].Command <> rckPushDllFunct) then
            begin
              if LParams = 1 then
                LLast := LCount - 1
              else
                LLast := LFirst[LDepth + 1] - 1;
              CheckConstantName(LCodes, LFirst[LDepth], LLast, LSteps[j].Text);
            end;
            Inc(LCount);
            Inc(LDepth);
          end;

        for j := 0 to LCount - 1 do
          WriteExprCode(LCodes[j]);
        if LCount = 0 then // empty parameter
          WriteCommand(rckPushNullLiteral);
      except
        on E: Exception do
          raise EScript.Create_Error(E.Message,
            SCRIPT_ERR_C_EXPR, ICurrentLine);
      end;
    end;

    procedure ConcatParams(i: integer);
    var
      s: string;
    begin
      while aParams.Count > i do
      begin
        s := aParams[i];
        aParams[i - 1] := aParams[i - 1] + ' ' + s;
        aParams.Delete(i);
      end;
    end;

    procedure CheckReservedWord(const VarName: string);
    var
      vkName: TPluginVarKind;
    begin
      if CommandIndex.ContainsKey(UpperCase(VarName)) or
        FunctionIndex.ContainsKey(UpperCase(VarName)) or FindVarKind(VarName, vkName) or
        (IndexOfExtFunc(Varname) > -1) or (IndexOfCallDll(Varname) > -1) then

        Error(STR_SCRIPT_ERR_RESERVED_WORD, VarName,
          SCRIPT_ERR_C_RESERVED_WORD);
    end;

    function IsLetVarName: Boolean;
    var
      i: integer;
      s: string;
    begin
      Result := Pos('=', sIn) > 0;
      if Result then
      begin
        s := Trim(aParams[0]);
        if s <> '' then
        begin
          if s[1] = '@' then
            Delete(s, 1, 1);
          i := 1;
          while i <= Length(s) do
          begin
            case s[i] of
              'A'..'Z', 'a'..'z', '_': Inc(i);
              '=', ' ':
                begin
                  if i = 1 then
                    Result := False;
                  Break;
                end;
              '0'..'9':
                if i = 1 then
                begin
                  Result := False;
                  Break;
                end
                else
                  Inc(i);
              '~':
                if (i = 1) or (i = Length(s)) or (i = (Pos('=', s)-1)) then
                begin
                  Result := False;
                  Break;
                end
                else
                  Inc(i);
            else
              Result := False;
              Break;
            end;
          end;
        end
        else
          Result := False;
      end;
    end;

    procedure WriteKindCommand(const vk: TPluginVarKind; const Index: integer;
      cvkNone, cvkText, cvkChar, cvkByte, cvkWord, cvkLongWord, cvkSigQWord, cvkFile,
      cvkVarRef, cvkDouble, cvkSingle, cvkExtended, cvkSigByte, cvkSigWord,
      cvkSigLongWord, cvkQWord: TRuntimeCommandKind);
    begin
      case vk of
        vkNone: WriteCommand(cvkNone);
        vkText: WriteCommand(cvkText);
        vkChar: WriteCommand(cvkChar);
        vkByte: WriteCommand(cvkByte);
        vkWord: WriteCommand(cvkWord);
        vkLongWord: WriteCommand(cvkLongWord);
        vkSigQWord: WriteCommand(cvkSigQWord);

        vkFile: WriteCommand(cvkFile);
        vkVarRef: WriteCommand(cvkVarRef);
        vkDouble: WriteCommand(cvkDouble);
        vkSingle: WriteCommand(cvkSingle);
        vkExtended: WriteCommand(cvkExtended);
        vkSigByte: WriteCommand(cvkSigByte);
        vkSigWord: WriteCommand(cvkSigWord);
        vkSigLongWord: WriteCommand(cvkSigLongWord);
        vkQWord: WriteCommand(cvkQWord);
      end;
      if Index > -1 then
        pOut.WriteBuffer(Index, sizeof(Index));
    end;

  var
    i,
      j, k, in1, cur1: integer;
    vk: TPluginVarKind;

    sP, SP2, sP3: string;

    lPos: int64;
  begin
    aParams := TStringList.Create;
    try
      SplitCmdLine(sIn, aParams, ICurrentLine, IsKnownFunctionName);
      if aParams.Count > 0 then
      begin
        aParams[0] := Trim(aParams[0]);
        if aParams[0] <> '' then
        begin

          // ![ ]abc -> EXTERN abc
          if aParams[0][1] = '!' then
          begin
            if aParams[0] = '!' then
              aParams[0] := CompilerCommandNames[cckExtern]
            else
            begin
              aParams[0] := Trim(Copy(aParams[0], 2, MaxInt));
              aParams.Insert(0, CompilerCommandNames[cckExtern]);
            end;
            if aParams.Count > 1 then
            begin
              if (aParams[1] = '') or not (aParams[1][1] in ['"', '''']) then
              begin
                aParams[1] := '''' + aParams[1] + '''';
              end;
            end;
          end;

          // LABEL abbr @@<label>
          if (Copy(aParams[0], 1, 2) = '@@') and (aParams.Count = 1) then
          begin
            aParams.Add(Copy(aParams[0], 3, MaxInt));
            aParams[0] := CompilerCommandNames[cckLabel];
          end;

          // find command
          i := IndexOfName(CommandIndex, UpperCase(aParams[0]));
          if i = -1 then
          begin
            // check if function(
            sP := aParams[0];
            i := Pos('(', sP);
            if i = 0 then
              i := -1
            else
            begin
              if IsKnownFunctionName(TrimRight(Copy(sP, 1, i - 1))) then
              begin
                i := Integer(cckExpression);
                if Copy(sP,Length(sP)-1,2) = '()' then
                  aParams[0] := Copy(sP, 1, Length(sP)-2);
                aParams.Insert(0, CompilerCommandNames[cckExpression]);
              end
              else
              begin
                if Copy(sP,1,1) = '#' then
                begin
                  j := FLabelNames.IndexOf(Copy(Copy(sP,1,i-1), 2, MaxInt));
                  if j > -1 then
                  begin
                    i := Integer(cckExpression);
                    if Copy(sP,Length(sP)-1,2) = '()' then
                      aParams[0] := Copy(sP, 1, Length(sP)-2);
                    aParams.Insert(0, CompilerCommandNames[cckExpression]);
                  end;
                end
                else
                  i := -1;
              end;
            end;
          end;
          if i = -1 then
          begin
            // unknown command, check if it might be a let statement
            if IsLetVarName then
            begin
              i := Integer(cckLet);
              aParams.Insert(0, CompilerCommandNames[cckLet]);
            end
            else
              raise EScript.Create_ErrorFmt(STR_SCRIPT_ERR_CMD, [aParams[0]],
                SCRIPT_ERR_C_CMD, ICurrentLine);
          end;

          cck := TCompilerCommandKind(i);
          if cck in [cckIf, cckUntil, cckWhile] then
          begin
            sP := Trim(sIn);
            Delete(sP, 1, Length(CompilerCommandNames[cck]));
            aParams.Clear;
            aParams.Add(CompilerCommandNames[cck]);
            aParams.Add('(' + Trim(sP) + ')');
          end;

          if cck <> cck_Comment then // skip comments
          begin
            lPos := pOut.Position; // store position for LABEL command
            case cck of
              cck_ScriptFileName:
                begin
                  CheckParamCount(1, 1);
                  ICurrentScript := StrToInt(aParams[1]);
                  FErrorFile := FIncludes[ICurrentScript];
                end;
              cckDebug:
                begin
                  CheckParamCount(1,1);
                end;
              cckDef:
                begin
                  ConcatParams(3);
                  CheckParamCount(2, 2);
                  sP := Trim(aParams[1]);
                  sP2 := Trim(aParams[2]);
                  if not ConstIndex.ContainsKey(UpperCase(sP)) then
                  begin
                    CheckReservedWord(sP);
                    ConstIndex.Add(UpperCase(sP), slConsts.Add(sP + '=' + sP2));
                  end
                  else
                    raise
                      EScript.Create_ErrorFmt(STR_SCRIPT_ERR_CONST_REDEFINED,
                      [sP],
                      SCRIPT_ERR_C_CONST_REDEFINED, ICurrentLine);
                end;
              cckVar:
                begin
                  i := CheckParamCount(2);
                  if (i mod 2) <> 0 then
                    CheckParamCount(2, 2);
                  j := 1;
                  while j < i do
                  begin
                    sP := Trim(UpperCase(aParams[j]));
                    if not FindVarKind(aParams[j + 1], vk) then
                      begin
                        k := IndexOfStructure(aParams[j+1]);
                        if k = -1 then
                          raise EScript.Create_ErrorFmt(STR_SCRIPT_ERR_VARTYPE,
                            [Trim(aParams[j + 1])],
                            SCRIPT_ERR_C_VARTYPE, ICurrentLine)
                        else
                          vk := vkText;
                      end
                      else
                        k := -1;
                    if FindVarNameAndUse(sP, FLocalScope, True) = -1 then
                    begin
                      CheckReservedWord(sP);
                      AddVarName(sP, FLocalScope, vk, k);
                    end
                    else
                      raise
                        EScript.Create_ErrorFmt(STR_SCRIPT_ERR_VAR_REDEFINED,
                        [sP],
                        SCRIPT_ERR_C_VAR_REDEFINED, ICurrentLine);
                    inc(j, 2);
                  end;
                end;
              cckConcat:
                begin
                  ConcatParams(3);
                  CheckParamCount(2, 2);
                  CrackExpression(2);
                  WriteCommand(rck_CONCAT);
                  with CrackVarParam(1, False, False, [vkText]) do
                    pOut.WriteBuffer(Index, sizeof(Index));
                end;
              cckOption:
                begin
                  CheckParamCount(2, 2);
                  j := AnsiIndexText(aParams[1], ['GLOBALVARS', 'READTAGS',
                    'TARGET', 'UNDO', 'TITLE'

                    , 'OPT1', 'OPT2', 'OPT3', 'OPT4', 'OPT5', 'MENU', 'SHORTCUT',
                    'TOOL', 'TOOLTEXT', 'TOOLPARAM', 'EVENT', 'WINDOW', 'DETECT', 'GROUP', 'SETTING'

                    ]);
                  case j of

                    5:
                      FScriptOptions.OPT1 := Trim(aParams[2]);
                    6:
                      FScriptOptions.OPT2 := Trim(aParams[2]);
                    7:
                      FScriptOptions.OPT3 := Trim(aParams[2]);
                    8:
                      FScriptOptions.OPT4 := Trim(aParams[2]);
                    9:
                      FScriptOptions.OPT5 := Trim(aParams[2]);
                    10:
                      if not TextToScriptMenus(aParams[2], FScriptOptions.Menus) then
                        raise EScript.Create_ErrorFmt(STR_SCRIPT_ERR_OPTION_VALUE,
                          [aParams[2]], SCRIPT_ERR_C_OPTION_VALUE, ICurrentLine);
                    11:
                      if not TextToScriptKey(aParams[2], FScriptOptions.ShortCut) then
                        raise EScript.Create_ErrorFmt(STR_SCRIPT_ERR_OPTION_VALUE,
                          [aParams[2]], SCRIPT_ERR_C_OPTION_VALUE, ICurrentLine);
                    12:
                      begin
                        sP := OptionText(aParams[2]);
                        if not TakeToolName(sP) then
                          raise EScript.Create_ErrorFmt(STR_SCRIPT_ERR_OPTION_VALUE,
                            [aParams[2]], SCRIPT_ERR_C_OPTION_VALUE, ICurrentLine);
                        FScriptOptions.Tool.Name := sP;
                      end;
                    13:
                      FScriptOptions.Tool.Text := OptionText(aParams[2]);
                    14:
                      if not AddToolParam(FScriptOptions.Tool, OptionText(aParams[2])) then
                        raise EScript.Create_ErrorFmt(STR_SCRIPT_ERR_OPTION_VALUE,
                          [aParams[2]], SCRIPT_ERR_C_OPTION_VALUE, ICurrentLine);
                    15:
                      begin
                        if not TextToScriptEvents(aParams[2], FScriptOptions.Events) then
                          raise EScript.Create_ErrorFmt(STR_SCRIPT_ERR_OPTION_VALUE,
                            [aParams[2]], SCRIPT_ERR_C_OPTION_VALUE, ICurrentLine);
                        if FScriptOptions.Window <> '' then
                          Include(FScriptOptions.Events, seWindow);
                      end;
                    16:
                      begin
                        FScriptOptions.Window := OptionText(aParams[2]);
                        if FScriptOptions.Window = '' then
                          raise EScript.Create_ErrorFmt(STR_SCRIPT_ERR_OPTION_VALUE,
                            [aParams[2]], SCRIPT_ERR_C_OPTION_VALUE, ICurrentLine);
                        Include(FScriptOptions.Events, seWindow);
                      end;
                    18:
                      FScriptOptions.Group := Unquoted(aParams[2]);
                    19:
                      if not AddFormatSetting(FScriptOptions.Settings, Unquoted(aParams[2])) then
                        raise EScript.Create_ErrorFmt(STR_SCRIPT_ERR_OPTION_VALUE,
                          [aParams[2]], SCRIPT_ERR_C_OPTION_VALUE, ICurrentLine);
                    17:
                      begin
                        SetLength(FScriptOptions.Detect, Length(FScriptOptions.Detect) + 1);
                        if not TextToDetect(Unquoted(aParams[2]), FScriptOptions.Detect[High(FScriptOptions.Detect)]) then
                          raise EScript.Create_ErrorFmt(STR_SCRIPT_ERR_OPTION_VALUE,
                            [aParams[2]], SCRIPT_ERR_C_OPTION_VALUE, ICurrentLine);
                      end;

                    0, 1, 3:
                      begin
                        i := StrToIntDef(aParams[2], -1);
                        if not (i in [0, 1]) then
                          raise
                            EScript.Create_ErrorFmt(STR_SCRIPT_ERR_OPTION_VALUE,
                            [aParams[2]],
                            SCRIPT_ERR_C_OPTION_VALUE, ICurrentLine);
                        case j of
                          0: FScriptOptions.GlobalVars := i <> 0;
                          3: FScriptOptions.Undo := i <> 0;

                          1: FScriptOptions.ReadTags := i <> 0;
                        end;
                      end;
                    4: Title := Trim(aParams[2]);
                    2:
                      begin
                        if (Trim(aParams[2]) = '') or
                          (AnsiIndexText(Trim(aParams[2]), ScriptTypes) = -1) then
                          raise EScript.Create_ErrorFmt(STR_SCRIPT_ERR_OPTION_VALUE,
                            [aParams[2]], SCRIPT_ERR_C_OPTION_VALUE,
                            ICurrentLine)
                        else
                          FScriptOptions.Target :=
                            AnsiIndexText(Trim(aParams[2]),
                            ScriptTypes);
                      end;
                  else
                    raise EScript.Create_ErrorFmt(STR_SCRIPT_ERR_OPTION_NAME,
                      [aParams[1]],
                      SCRIPT_ERR_C_OPTION_NAME, ICurrentLine);
                  end;
                end;
              cckEND:
                begin
                  // no parameters
                  CheckParamCount(0, 0);
                  WriteCommand(rck_END);
                end;
              cckRETURN:
                begin
                  i := CheckParamCount(0, 1);
                  if i = 0 then
                  begin
                    if FLocalPos > -1 then
                      WriteCommand(rck_RTL_ReturnFromLocal)
                    else
                      WriteCommand(rck_RTL_RETURN)
                  end
                  else
                  begin
                    CrackExpression(1);
                    if FLocalPos > -1 then
                      WriteCommand(rck_RTL_ReturnExpressionFromLocal)
                    else
                      WriteCommand(rck_RTL_ReturnExpression);
                  end;
                end;
              cckERROR,
                cckPUSH,
                cckEXTERN: // Param [Param...]
                begin
                  // at least one parameter
                  i := CheckParamCount(1);
                  if (cck = cckEXTERN) and Assigned(FOnConstantName) and ConstantText(aParams[1], sP) then
                    FOnConstantName(FErrorFile, ICurrentLine, 'EXTERN', sP);
                  // write all parameters
                  for j := 1 to i do
                  begin
                    // an omitted argument of a command (,,) has no value
                    if (cck = cckEXTERN) and (j > 1) and (Trim(aParams[j]) = '') then
                      aParams[j] := 'NONE(0)';
                    CrackExpression(j);
                  end;
                  if cck <> cckPUSH then
                  begin
                    if cck = cckError then
                      WriteCommand(rck_ERROR)
                    else
                      WriteCommand(rck_EXTERN);
                    pOut.WriteBuffer(i, sizeof(i));
                  end;
                end;
              cckLOGWRITE:
                begin
                  // LOGWRITE level, text
                  CheckParamCount(2, 2);
                  CrackExpression(1);
                  CrackExpression(2);
                  WriteCommand(rck_LOGWRITE);
                end;
              cckMSGBOX:
                begin
                  CheckParamCount(1, 3);
                  if aParams.Count = 2 then
                    aParams.Add('0');
                  if aParams.Count = 3 then
                    aParams.Add('""');
                  CrackExpression(1);
                  CrackExpression(2);
                  CrackExpression(3);
                  WriteCommand(rck_MSGBOX);
                end;
              cckIfGoto:
                begin
                  i := CheckParamCount(3);
                  CrackExpression(1);
                  Dec(i); // first parameter is numerical expression
                  // now there must be 2,4,6,8... parameters
                  if (i mod 2) <> 0 then
                    CheckParamCount(3, 3);
                  aParams.Delete(1);
                  // params: cmd expr label [expr label...]
                  i := i div 2;
                  j := 1;
                  while j <= (i * 2) do
                  begin
                    CrackExpression(j);
                    Inc(j, 2);
                  end;
                  WriteCommand(rck_IFGOTO);
                  pOut.WriteBuffer(i, sizeof(i));
                  j := 1;
                  while j <= (i * 2) do
                  begin
                    sP := CheckIdentName(aParams[j + 1]);

                    // store current line, position and label and write dummy value
                    slLabelsJump.AddObject(IntToHex(pOut.Position, 16) + FLocalScope+sP,
                      Pointer(ICurrentLine));
                    k := 0;
                    pOut.WriteBuffer(k, sizeof(k));
                    Inc(j, 2);
                  end;
                end;
              cckWhile:
                begin
                  CheckParamCount(1, 1);
                  k := pOut.Position;
                  CrackExpression(1);
                  WriteCommand(rck_IF);
                  SetLength(il_whileNew, Succ(Length(il_whileNew)));
                  SetLength(il_while1, Succ(Length(il_while1)));
                  il_whileNew[Pred(Length(il_whileNew))] := pOut.Position;
                  FWHILELine := ICurrentLine;
                  il_while1[Pred(Length(il_while1))] := k;
                  // store endif and else dummy
                  i := -1;
                  pOut.WriteBuffer(i, sizeof(i)); // else
                  pOut.WriteBuffer(i, sizeof(i)); // endif
                end;
              cckEndWhile:
                begin
                  CheckParamCount(0, 0);
                  if Length(il_while1) = 0 then
                    raise EScript.Create_Error(STR_SCRIPT_ERR_MISSING_WHILE,
                      SCRIPT_ERR_C_MISSING_WHILE, -1);
                  WriteCommand(rck_GOTO);
                  i := il_while1[Pred(Length(il_while1))];
                  pOut.WriteBuffer(i, sizeof(i));
                  j := pOut.Position;
                  try
                    pOut.Position := il_whileNew[Pred(Length(il_whileNew))];
                    pOut.ReadBuffer(k, sizeof(k));
                    if k <> -1 then
                      raise EScript.Create_Error(STR_SCRIPT_ERR_MISSING_WHILE,
                        SCRIPT_ERR_C_MISSING_WHILE, -1);
                    pOut.Position := il_whileNew[Pred(Length(il_whileNew))];
                    pOut.WriteBuffer(j, sizeof(j));
                  finally
                    pOut.Position := j;
                  end;
                  SetLength(il_while1, Length(il_while1) - 1);
                  SetLength(il_whileNew, Length(il_whileNew) - 1);
                end;
              cckRepeat:
                begin
                  CheckParamCount(0, 0);
                  SetLength(il_repeat, Length(il_repeat) + 1);
                  il_repeat[Pred(Length(il_repeat))] := pOut.Position;
                  FREPEATLine := ICurrentLine;
                end;
              cckUntil:
                begin
                  CheckParamCount(1, 1);
                  if Length(il_repeat) = 0 then
                    raise EScript.Create_Error(STR_SCRIPT_ERR_MISSING_REPEAT,
                      SCRIPT_ERR_C_MISSING_REPEAT, -1);
                  CrackExpression(1);
                  WriteCommand(rck_UNTIL);
                  i := il_repeat[Pred(Length(il_repeat))];
                  pOut.WriteBuffer(i, sizeof(i));
                  SetLength(il_repeat, Pred(Length(il_repeat)));
                end;
              cckIF: // Bool_Expr
                begin
                  CheckParamCount(1, 1);
                  CrackExpression(1);
                  WriteCommand(rck_IF);
                  SetLength(il_If, Succ(Length(il_If)));
                  il_If[Pred(Length(il_If))] := pOut.Position;
                  FIFLine := ICurrentLine;
                  // store endif and else dummy
                  i := -1;
                  pOut.WriteBuffer(i, sizeof(i)); // else
                  pOut.WriteBuffer(i, sizeof(i)); // endif

                end;
              cckElse:
                begin
                  CheckParamCount(0, 0);
                  if Length(il_if) = 0 then
                    raise EScript.Create_Error(STR_SCRIPT_ERR_MISSING_IF,
                      SCRIPT_ERR_C_MISSING_IF, -1);
                  WriteCommand(rck_GOTO);
                  i := -1;
                  pOut.WriteBuffer(i, sizeof(i)); // else
                  j := pOut.Position;
                  try
                    pOut.Position := il_if[Pred(Length(il_if))];
                    pOut.ReadBuffer(i, sizeof(i));
                    if i <> -1 then
                      raise EScript.Create_Error(STR_SCRIPT_ERR_MISSING_IF,
                        SCRIPT_ERR_C_MISSING_IF, -1);
                    pOut.Position := il_if[Pred(Length(il_if))];
                    pOut.WriteBuffer(j, sizeof(j));
                  finally
                    pOut.Position := j;
                  end;
                end;
              cckEndIf:
                begin
                  CheckParamCount(0, 0);
                  if Length(il_if) = 0 then
                    raise EScript.Create_Error(STR_SCRIPT_ERR_MISSING_IF,
                      SCRIPT_ERR_C_MISSING_IF, -1);
                  j := pOut.Position;
                  try
                    pOut.Position := il_if[Pred(Length(il_if))];
                    pOut.ReadBuffer(i, sizeof(i));
                    pOut.ReadBuffer(k, sizeof(k));
                    if k <> -1 then
                      raise EScript.Create_Error(STR_SCRIPT_ERR_MISSING_IF,
                        SCRIPT_ERR_C_MISSING_IF, -1);
                    pOut.Position := il_if[Pred(Length(il_if))] + sizeof(i);
                    pOut.WriteBuffer(j, sizeof(j));
                    if i <> -1 then
                    begin
                      // goto else - sizeof(i) and write j
                      pOut.Position := i - sizeof(i);
                      pOut.WriteBuffer(j, sizeof(j));
                    end;
                    SetLength(il_if, Length(il_if) - 1);
                  finally
                    pOut.Position := j;
                  end;
                end;
              cckINC: // Var (Expr)
                begin
                  i := CheckParamCount(1, 2);
                  with CrackVarParam(1, False, False, [vkChar, vkByte, vkWord, vkLongWord,
                    vkSigQWord, vkSigByte, vkSigWord, vkSigLongWord, vkQWord ]) do
                  begin
                    if i = 2 then
                    begin
                      CrackExpression(2);
                      WriteKindCommand(vk, Index,
                         rck_RTL_Invalid,
                         rck_RTL_Invalid,
                         rck_INC_Char_Param,
                         rck_INC_Byte_Param,
                         rck_INC_Word_Param,
                         rck_INC_DWord_Param,
                         rck_INC_SigQWord_Param,
                         rck_RTL_Invalid,
                         rck_RTL_Invalid,
                         rck_RTL_Invalid,
                         rck_RTL_Invalid,
                         rck_RTL_Invalid,
                         rck_INC_SigByte_Param,
                         rck_INC_SigWord_Param,
                         rck_INC_SigDWord_Param,
                         rck_INC_QWord_Param
                        );
                    end
                    else
                      WriteKindCommand(vk, Index,
                         rck_RTL_Invalid,
                         rck_RTL_Invalid,
                         rck_INC_Char,
                         rck_INC_Byte,
                         rck_INC_Word,
                         rck_INC_DWord,
                         rck_INC_SigQWord,
                         rck_RTL_Invalid,
                         rck_RTL_Invalid,
                         rck_RTL_Invalid,
                         rck_RTL_Invalid,
                         rck_RTL_Invalid,
                         rck_INC_SigByte,
                         rck_INC_SigWord,
                         rck_INC_SigDWord,
                         rck_INC_QWord // fpc refuses the trailing comma
                        );
                  end;
                end;
              cckRegWrite: // Key [, name, value]
                begin
                  i := CheckParamCount(1, 3);
                  for j := 1 to i do
                    CrackExpression(j);
                  case i of
                    1: WriteCommand(rck_REGWRITE_DeleteKey);
                    2: WriteCommand(rck_REGWRITE_DeleteValue);
                    3: WriteCommand(rck_REGWRITE);
                  end;
                end;
              cckTextBox: // text [, title]
                begin
                  i := CheckParamCount(1, 2);
                  if i = 1 then
                    aParams.Add('""');
                  for i := 1 to 2 do
                    CrackExpression(i);
                  WriteCommand(rck_TEXTBOX);
                end;
              cckSHOWPROGRESS: // Expr Expr
                begin
                  if aParams.Count = 2 then
                    aParams.Insert(1, '100')
                  else if aParams.Count = 1 then
                  begin
                    aParams.Add('-1');
                    aParams.Add('-1');
                  end;
                  CheckParamCount(2, 2);
                  CrackExpression(2);
                  CrackExpression(1);
                  WriteCommand(rck_SHOWPROGRESS);
                end;
              cckFileDelete: // filename [,flags]
                begin
                  if aParams.Count = 2 then
                    aParams.Add('0');
                  CheckParamCount(2, 2);
                  CrackExpression(1);
                  CrackExpression(2);
                  WriteCommand(rck_FILEDELETE);
                end;
              cckFileWriteLE,
                cckFileWriteBE: // file number params
                begin
                  i := CheckParamCount(2);
                  // write all parameters
                  for j := i downto 2 do
                    CrackExpression(j);
                  CrackExpression(1);
                  if cck = cckFileWriteLE then
                    WriteCommand(rck_FILEWRITELE)
                  else
                    WriteCommand(rck_FILEWRITEBE);
                  pOut.WriteBuffer(i, sizeof(i));
                end;
              cckFileClose: // file
                begin
                  CheckParamCount(1, 1);
                  CrackExpression(1);
                  WriteCommand(rck_FILECLOSE);
                end;
              cckFileReadLE: // file var (len)
                begin
                  i := CheckParamCount(2, 3);
                  CrackExpression(1);
                  with CrackVarParam(2, False, False, [vkByte, vkChar, vkWord,
                    vkLongWord, vkSigQWord, vkText,
                    vkDouble, vkSingle, vkExtended, vkSigByte, vkSigWord, vkSigLongWord, vkQWord]) do
                  begin
                    if i = 3 then
                    begin
                      CrackVarParam(2, False, False, [vkText, vkChar, vkByte, vkWord, vkLongWord, vkSigQWord,
                        vkSigByte, vkSigWord, vkSigLongWord, vkQWord]);
                      CrackExpression(3);
                      if FScriptOptions.ReadTags then
                        WriteKindCommand(vk, Index,
                          rck_RTL_Invalid,
                          rck_FILEREAD_Text_Len_Tag,
                          rck_FILEREAD_1B_Len_Tag,
                          rck_FILEREAD_1B_Len_Tag,
                          rck_FILEREAD_2B_Len_Tag,
                          rck_FILEREAD_4B_Len_Tag,
                          rck_FILEREAD_8B_Len_Tag,
                          rck_RTL_Invalid,
                          rck_RTL_Invalid,
                          rck_RTL_Invalid,
                          rck_RTL_Invalid,
                          rck_RTL_Invalid,
                          rck_FILEREAD_1B_Len_Tag,
                          rck_FILEREAD_2B_Len_Tag,
                          rck_FILEREAD_4B_Len_Tag,
                          rck_FILEREAD_8B_Len_Tag)
                      else
                        WriteKindCommand(vk, Index,
                          rck_RTL_Invalid,
                          rck_FILEREAD_Text_Len,
                          rck_FILEREAD_1B_Len,
                          rck_FILEREAD_1B_Len,
                          rck_FILEREAD_2B_Len,
                          rck_FILEREAD_4B_Len,
                          rck_FILEREAD_8B_Len,
                          rck_RTL_Invalid,
                          rck_RTL_Invalid,
                          rck_RTL_Invalid,
                          rck_RTL_Invalid,
                          rck_RTL_Invalid,
                          rck_FILEREAD_1B_Len,
                          rck_FILEREAD_2B_Len,
                          rck_FILEREAD_4B_Len,
                          rck_FILEREAD_8B_Len)
                    end
                    else if FScriptOptions.ReadTags then
                      WriteKindCommand(vk, Index,
                          rck_RTL_Invalid,
                          rck_FILEREAD_Text_Tag,
                          rck_FILEREAD_1B_Tag,
                          rck_FILEREAD_1B_Tag,
                          rck_FILEREAD_2B_Tag,
                          rck_FILEREAD_4B_Tag,
                          rck_FILEREAD_8B_Tag,
                          rck_RTL_Invalid,
                          rck_RTL_Invalid,
                          rck_FILEREAD_8B_Tag,
                          rck_FILEREAD_4B_Tag,
                          rck_FILEREAD_10B_Tag,
                          rck_FILEREAD_1B_Tag,
                          rck_FILEREAD_2B_Tag,
                          rck_FILEREAD_4B_Tag,
                          rck_FILEREAD_8B_Tag)
                    else
                      WriteKindCommand(vk, Index,
                          rck_RTL_Invalid,
                          rck_FILEREAD_Text,
                          rck_FILEREAD_1B,
                          rck_FILEREAD_1B,
                          rck_FILEREAD_2B,
                          rck_FILEREAD_4B,
                          rck_FILEREAD_8B,
                          rck_RTL_Invalid,
                          rck_RTL_Invalid,
                          rck_FILEREAD_8B,
                          rck_FILEREAD_4B,
                          rck_FILEREAD_10B,
                          rck_FILEREAD_1B,
                          rck_FILEREAD_2B,
                          rck_FILEREAD_4B,
                          rck_FILEREAD_8B)
                  end;
                end;
              cckFileReadBE: // file var
                begin
                  i := CheckParamCount(2, 2);
                  CrackExpression(1);
                  with CrackVarParam(2, False, False, [vkByte, vkChar, vkWord,
                    vkLongWord, vkSigQWord, vkText, vkDouble, vkSingle, vkExtended,
                    vkSigByte, vkSigWord, vkSigLongWord, vkQWord]) do
                  begin
                    if FScriptOptions.ReadTags then
                      WriteKindCommand(vk, Index,
                          rck_RTL_Invalid,
                          rck_FILEREAD_Text_Tag,
                          rck_FILEREAD_1B_Tag,
                          rck_FILEREAD_1B_Tag,
                          rck_FILEREADBE_2B_Tag,
                          rck_FILEREADBE_4B_Tag,
                          rck_FILEREADBE_8B_Tag,
                          rck_RTL_Invalid,
                          rck_RTL_Invalid,
                          rck_FILEREADBE_8B_Tag,
                          rck_FILEREADBE_4B_Tag,
                          rck_FILEREADBE_10B_Tag,
                          rck_FILEREAD_1B_Tag,
                          rck_FILEREADBE_2B_Tag,
                          rck_FILEREADBE_4B_Tag,
                          rck_FILEREADBE_8B_Tag)
                    else
                      WriteKindCommand(vk, Index,
                          rck_RTL_Invalid,
                          rck_FILEREAD_Text,
                          rck_FILEREAD_1B,
                          rck_FILEREAD_1B,
                          rck_FILEREADBE_2B,
                          rck_FILEREADBE_4B,
                          rck_FILEREADBE_8B,
                          rck_RTL_Invalid,
                          rck_RTL_Invalid,
                          rck_FILEREADBE_8B,
                          rck_FILEREADBE_4B,
                          rck_FILEREADBE_10B,
                          rck_FILEREAD_1B,
                          rck_FILEREADBE_2B,
                          rck_FILEREADBE_4B,
                          rck_FILEREADBE_8B)
                  end;
                end;
              cckFileReadTextLine: // file var (whitespace)
                begin
                  i := CheckParamCount(2, 3);
                  CrackExpression(1);
                  if i = 2 then
                  begin
                    if FScriptOptions.ReadTags then
                      WriteCommand(rck_FILEREADTEXTLINE_Tag)
                    else
                      WriteCommand(rck_FILEREADTEXTLINE);
                  end
                  else
                  begin
                    CrackExpression(3);
                    if FScriptOptions.ReadTags then
                      WriteCommand(rck_FILEREADTEXTLINE_Tag_Whitespace)
                    else
                      WriteCommand(rck_FILEREADTEXTLINE_Whitespace);
                  end;
                  with CrackVarParam(2, False, False, [vkText]) do
                    pOut.WriteBuffer(Index, sizeof(Index));
                end;
              cckFileSeek: // file position (view)
                begin
                  i := CheckParamCount(2, 3);
                  CrackExpression(1);
                  CrackExpression(2);
                  if i = 3 then
                  begin
                    CrackExpression(3);
                    WriteCommand(rck_FILESEEK_View);
                  end
                  else
                    WriteCommand(rck_FILESEEK);
                end;
              cckFileSetProp:
                begin
                  ConcatParams(4);
                  CheckParamCount(3, 3);
                  CrackExpression(1);
                  CrackExpression(2);
                  CrackExpression(3);
                  WriteCommand(rck_FILESETPROP);
                end;
              cckLOOP: // Label Expr
                begin
                  CheckParamCount(2, 2);
                  CrackExpression(2);
                  if FScriptOptions.GlobalVars then
                    WriteCommand(rck_LOOP_Global)
                  else
                    WriteCommand(rck_LOOP);
                  sP := CheckIdentName(aParams[1]);

                  // store current line, position and label and write dummy value
                  if Trim(FLocalScope) = '' then
                    slLabelsJump.AddObject(IntToHex(pOut.Position, 16) + sP,
                      Pointer(ICurrentLine))
                  else
                    slLabelsJump.AddObject(IntToHex(pOut.Position, 16) + sP+'|'+FLocalScope,
                      Pointer(ICurrentLine));
                  i := 0;
                  pOut.WriteBuffer(i, sizeof(i));
                end;
              cckGOTO: // Label
                begin
                  WriteCommand(rck_GOTO);
                  CheckParamCount(1, 1);
                  sP := CheckIdentName(aParams[1]);

                  // store current line, position and label and write dummy value
                  slLabelsJump.AddObject(IntToHex(pOut.Position, 16) + FLocalScope+sP,
                    Pointer(ICurrentLine));
                  i := 0;
                  pOut.WriteBuffer(i, sizeof(i));
                end;
              cckERRORHANDLER: // Label | none
                begin
                  CheckParamCount(1, 1);
                  sP := CheckIdentName(aParams[1]);
                  if UpperCase(sp) = 'NONE' then
                    WriteCommand(rck_ERRORHANDLER_None)
                  else
                  begin
                    WriteCommand(rck_ERRORHANDLER);

                    // store current line, position and label and write dummy value
                  if Trim(FLocalScope) = '' then
                    slLabelsJump.AddObject(IntToHex(pOut.Position, 16) + sP,
                      Pointer(ICurrentLine))
                  else
                    slLabelsJump.AddObject(IntToHex(pOut.Position, 16) + sP+'|'+FLocalScope,
                      Pointer(ICurrentLine));
                    i := 0;
                    pOut.WriteBuffer(i, sizeof(i));
                  end;
                end;
              cckLABEL: // Label
                begin
                  CheckParamCount(1, 1);
                  sP := CheckIdentName(aParams[1]);

                  // store current line, position and label and write dummy value
                  FLabelNames.AddObject(FLocalScope+sP, Pointer(PtrInt(lPos)));
                end;
              cckLocal:
                begin
                  CheckParamCount(1,1);
                  sP := CheckIdentName(aParams[1]);
                  if FLocalPos <> -1 then
                    raise EScript.Create_ErrorFmt(STR_SCRIPT_ERR_INLOCAL, [sP],
                      SCRIPT_ERR_C_INLOCAL, ICurrentLine);
                  if Length(il_If)+Length(il_repeat)+Length(il_while1)+Length(il_whileNew) <> 0 then
                    raise EScript.Create_Error(STR_SCRIPT_ERR_BRANCHINLOCAL,
                      SCRIPT_ERR_C_BRANCHINLOCAL, ICurrentLine);

                  WriteCommand(rck_GOTO);
                  FLocalPos := pOut.Position;
                  FLocalLine := ICurrentLine;
                  FLocalScope := sP+'.';
                  i := -1;
                  pOut.WriteBuffer(i, sizeof(i));
                  FLabelNames.AddObject(sP, Pointer(PtrInt(pOut.Position)));
                  WriteCommand(rck_RTL_InitLocalVars);
                  FLocalPosInit := pOut.Position;
                  i := -1;
                  pOut.WriteBuffer(i, sizeof(i));
                  FLabelNames.AddObject(FLocalScope+sP, Pointer(PtrInt(pOut.Position)));
                end;
              cckEndLocal:
                begin
                  CheckParamCount(0,0);
                  if FLocalPos = -1 then
                    raise EScript.Create_Error(STR_SCRIPT_ERR_NOLOCAL, SCRIPT_ERR_C_NOLOCAL, ICurrentLine);
                  WriteCommand(rck_RTL_ReturnFromLocal);
                  j := pOut.Position;
                  try
                    pOut.Position := FLocalPosInit;
                    pOut.WriteBuffer(j, sizeof(j));
                  finally
                    pOut.Position := j;
                  end;
                  j := 0;
                  for i := 0 to Pred(FVarNames.Count) do
                    if Pos(FLocalScope, FVarNames[i]) = 1 then
                      Inc(j);
                  pOut.WriteBuffer(j, sizeof(j));
                  if j > 0 then
                  begin
                    for i := 0 to Pred(FVarNames.Count) do
                      if Pos(FLocalScope, FVarNames[i]) = 1 then
                        pOut.WriteBuffer(i, sizeof(i));
                  end;
                  j := pOut.Position;
                  try
                    pOut.Position := FLocalPos;
                    pOut.WriteBuffer(j, sizeof(j));
                  finally
                    pOut.Position := j;
                  end;
                  FLocalPos := -1;
                  FLocalPosInit := -1;
                  FLocalScope := '';
                end;
              cckCALL: // Label [Expr [Expr...]]
                begin
                  i := CheckParamCount(1);
                  sP := CheckIdentName(aParams[1]);
                  if i > 1 then
                    for j := 2 to i do
                      CrackExpression(j);

                  if FScriptOptions.GlobalVars then
                    WriteCommand(rck_CALL_Global)
                  else
                    WriteCommand(rck_CALL);
                  // write number of arguments passed
                  j := i - 1;
                  pOut.WriteBuffer(j, sizeof(j));
                  // store current line, position and label and write dummy value
                  if Trim(FLocalScope) = '' then
                    slLabelsJump.AddObject(IntToHex(pOut.Position, 16) + sP,
                      Pointer(ICurrentLine))
                  else
                    slLabelsJump.AddObject(IntToHex(pOut.Position, 16) + sP+'|'+FLocalScope,
                      Pointer(ICurrentLine));
                  j := 0;
                  pOut.WriteBuffer(j, sizeof(j));
                end;
              cckPOP: // Var
                begin
                  CheckParamCount(1);
                  with CrackVarParam(1, True, True, [vkText, vkChar, vkByte, vkWord, vkLongWord, vkSigQWord,
                         vkFile, vkVarRef, vkDouble, vkSingle, vkExtended,
                         vkSigByte, vkSigWord, vkSigLongWord, vkQWord]) do
                  begin
                    if vt = vt_Spec then
                      WriteCommand(rck_POP_Spec)
                    else
                      if vt = vt_Struct then
                        WriteCommand(rck_POP_Struct)
                      else
                        WriteCommand(rck_POP_Var);
                    pOut.WriteBuffer(Index, sizeof(Index));
                    if vt = vt_Struct then
                    begin
                      pOut.WriteBuffer(Position, sizeof(Position));
                      pOut.WriteBuffer(Len, sizeof(Len));
                      pOut.WriteBuffer(vk, sizeof(vk));
                    end;
                  end;
                end;
              cckShell: // program [, parameters [, show [, directory [, wait]]]]
                begin
                  i := CheckParamCount(1, 5);
                  case i of
                    1:
                      begin
                        aParams.Add('""');
                        aParams.Add('5');
                        aParams.Add('""');
                        aParams.Add('0');
                      end;
                    2:
                      begin
                        aParams.Add('5');
                        aParams.Add('""');
                        aParams.Add('0');
                      end;
                    3:
                      begin
                        aParams.Add('""');
                        aParams.Add('0');
                      end;
                    4:
                      begin
                        aParams.Add('0');
                      end;
                  end;
                  for i := 1 to 5 do
                    CrackExpression(i);
                  WriteCommand(rck_SHELL);
                end;
              cckLET: // Var = Expression
                begin
                  // ensure let #var=expr/let #var =expr -> let #var = expr
                  if (aParams.Count > 1) and (Pos('=', aParams[1]) > 0) then
                  begin
                    i := Pos('=', aParams[1]);
                    aParams.Insert(1, Trim(Copy(aParams[1], 1, i - 1)));
                    aParams.Insert(2, '=');
                    aParams[3] := Trim(Copy(aParams[3], i + 1, MaxInt));
                  end
                  else if (aParams.Count > 2) and (Pos('=', Trim(aParams[2])) =
                    1) then
                  begin
                    if Trim(aParams[2]) <> '=' then
                    begin
                      aParams.Insert(2, '=');
                      aParams[3] := Copy(Trim(aParams[3]), 2, MaxInt);
                    end;
                  end;
                  // add all expressions to one
                  ConcatParams(4);
                  i := CheckParamCount(2, 3);
                  if (i = 3) then
                  begin
                    CheckLetParam(2);
                    aParams.Delete(2);
                  end;
                  CrackExpression(2);

                  with CrackVarParam(1, True, True, [vkText, vkChar, vkByte, vkWord, vkLongWord, vkSigQWord,
                         vkFile, vkVarRef, vkDouble, vkSingle, vkExtended,
                         vkSigByte, vkSigWord, vkSigLongWord, vkQWord]) do
                  begin
                    if vt = vt_Spec then
                      WriteCommand(rck_POP_Spec)
                    else
                      if vt = vt_Struct then
                        WriteCommand(rck_POP_Struct)
                      else
                        WriteCommand(rck_POP_Var);
                    pOut.WriteBuffer(Index, sizeof(Index));
                    if vt = vt_Struct then
                    begin
                      pOut.WriteBuffer(Position, sizeof(Position));
                      pOut.WriteBuffer(Len, sizeof(Len));
                      pOut.WriteBuffer(vk, sizeof(vk));
                    end;
                  end;
                end;
              cckTAGVAR: // Var Epr Expr
                begin
                  // three parameters
                  CheckParamCount(3, 3);
                  for i := 2 to 3 do
                    CrackExpression(i);
                  WriteCommand(rck_TAGVAR);
                  with CrackVarParam(1, False, False, [vkText, vkChar, vkByte, vkWord, vkLongWord, vkSigQWord,
                         vkFile, vkVarRef, vkDouble, vkSingle, vkExtended,
                         vkSigByte, vkSigWord, vkSigLongWord, vkQWord]) do
                    pOut.WriteBuffer(Index, sizeof(Index));
                end;
              cckCOPYTAGS: // Var Var
                begin
                  // two parameters
                  CheckParamCount(2, 2);
                  WriteCommand(rck_COPYTAGS);
                  with CrackVarParam(1, False, False, [vkNone, vkText, vkChar, vkByte, vkWord, vkLongWord, vkSigQWord,
                         vkFile, vkVarRef, vkDouble, vkSingle, vkExtended,
                         vkSigByte, vkSigWord, vkSigLongWord, vkQWord]) do
                    pOut.WriteBuffer(Index, sizeof(Index));
                  with CrackVarParam(2, False, False, [vkNone, vkText, vkChar, vkByte, vkWord, vkLongWord, vkSigQWord,
                         vkFile, vkVarRef, vkDouble, vkSingle, vkExtended,
                         vkSigByte, vkSigWord, vkSigLongWord, vkQWord]) do
                    pOut.WriteBuffer(Index, sizeof(Index));
                end;
              cckExpression: // any parameters
                begin
                  ConcatParams(2);
                  CrackExpression(1);
                  WriteCommand(rck_DROPFUNCRESULT);
                end;
              cckStructure: // STRUCTURE NAME SUB TYPE [SUV TYPE ..]
                begin
                  CheckParamCount(3);
                  sP := Trim(aParams[1]);
                  CheckReservedWord(sP);
                  sp := CheckIdentName(sP);
                  if IndexOfStructure(sP) > -1 then
                    raise
                      EScript.Create_ErrorFmt(STR_SCRIPT_ERR_STRUCT_REDEFINED,
                      [sP],
                      SCRIPT_ERR_C_STRUCT_REDEFINED, ICurrentLine);
                  SetLength(sStructs, Length(sStructs)+1);
                  with sStructs[Pred(Length(sStructs))] do
                  begin
                    Ident := Trim(UpperCase(sP));
                    Len := 0;
                    Params := nil;
                    j := 2;
                    while j < aParams.Count do
                    begin
                      sp := Trim(UpperCase(aParams[j]));
                      if sp <> '!' then
                        sp := CheckIdentName(sp);
                      Inc(j);
                      if j >= aParams.Count then
                        raise EScript.Create_ErrorFmt(STR_SCRIPT_ERR_SYNTAX, [sP],
                          SCRIPT_ERR_C_SYNTAX, ICurrentLine); // the type is missing
                      sp2 := Trim(UpperCase(aParams[j]));
                      Inc(j);
                      with CrackDLLParamType(sP2) do
                      begin
                        if _Struct = -1 then
                        begin
                          if _Len = 0 then
                            case _vk of
                              vkChar: _Len := sizeof(Char);
                              vkByte: _Len := sizeof(Byte);
                              vkWord: _Len := sizeof(Word);
                              vkLongWord: _Len := sizeof(LongWord);
                              vkSigQWord: _Len := sizeof(Int64);
                              vkQWord: _Len := sizeof(QWord);
                              vkDouble: _Len := sizeof(Double);
                              vkSingle: _Len := sizeof(Single);
                              vkExtended: _Len := sizeof(TFloat80);
                              vkSigByte: _Len := sizeof(ShortInt);
                              vkSigWord: _Len := sizeof(SmallInt);
                              vkSigLongWord: _Len := sizeof(LongInt);
                            else
                              raise EScript.Create_ErrorFmt(STR_SCRIPT_ERR_SYNTAX, [sP],
                                SCRIPT_ERR_C_SYNTAX, ICurrentLine);
                            end;
                          Len := Len + _Len;
                          SetLength(Params, Length(Params)+1);
                          with Params[Pred(Length(Params))] do
                          begin
                            if sP <> '!'  then
                              Name := sP
                            else
                              Name := '';
                            Kind := _vk;
                            IsStructure := False;
                            Len := _Len;
                          end;
                        end
                        else
                        begin
                          Len := Len + _Len;
                          SetLength(Params, Length(Params)+1);
                          with Params[Pred(Length(Params))] do
                          begin
                            Name := sP;
                            Kind := vkText;
                            IsStructure := True;
                            Index := _Struct;
                          end;
                        end;
                      end;
                    end;
                  end;
                end;
              cckDllFunc: // special
                begin
                  // dllfunc funcname dll [name name|index index] [out vartype] [in vartype [,vartype...]]
                  CheckParamCount(2);
                  // check if first name isn't already assigned
                  sP := Trim(aParams[1]); // function name in scripting
                  CheckReservedWord(sP);
                  sp := CheckIdentName(sP);
                  sP2 := Trim(aParams[2]); // dll name
                  if (Copy(sP2, 1, 1) = '''') or (Copy(sP2, 1, 1) = '"') then
                  begin
                    Delete(sP2, 1,1);
                    if (Length(sP2) >0) and (sP2[Length(sP2)] in ['''', '"']) then
                      Delete(SP2, Length(SP2),1);
                    sP2 := Trim(sP2);
                  end;

                  in1 := -1;  // func index in dll or
                  sp3 := sp; // func name in dll

                  j := 3;
                  if aParams.Count > 3 then
                  begin
                    case AnsiIndexText(aParams[3], ['NAME', 'INDEX']) of
                      0:
                      begin
                        CheckParamCount(4);
                        sp3 := Trim(aParams[4]);
                        j := 5;
                      end;
                      1:
                      begin
                        CheckParamCount(4);
                        in1 := CheckRadixToInt(Trim(aParams[4]));
                        if (in1 < 1) or (in1 > High(Word)) then
                          raise EScript.Create_ErrorFmt(STR_SCRIPT_ERR_SYNTAX, [aParams[4]],
                            SCRIPT_ERR_C_SYNTAX, ICurrentLine);
                        // for questions and messages
                        sp3 := '#' + IntToStr(in1);
                        j := 5;
                      end;
                    end;
                  end;

                  cur1 := 0;

                  // the primary data is already set, first create the function
                  // fpc takes the array address before AddCallDll enlarges it
                  in1 := AddCallDll(sP, sP2, sp3, in1);
                  with FCallDLLParams[in1] do
                  begin
                    while j < aParams.Count do
                    begin
                      sP := Trim(aParams[j]);
                      case AnsiIndexText(sP, ['IN', 'OUT']) of
                        0:
                        begin
                          cur1 := 1;
                          Inc(j);
                        end;
                        1:
                        begin
                          cur1 := 2;
                          Inc(j);
                        end;
                      else
                        Inc(j);
                        if cur1 = 0 then
                          raise EScript.Create_ErrorFmt(STR_SCRIPT_ERR_SYNTAX, [sP],
                            SCRIPT_ERR_C_SYNTAX, ICurrentLine);
                        if cur1 = 2 then
                        begin // out param
                          if ReturnType <> vkNone then
                            raise EScript.Create_ErrorFmt(STR_SCRIPT_ERR_SYNTAX, [sP],
                              SCRIPT_ERR_C_SYNTAX, ICurrentLine); // only one return value possible
                          with CrackDllParamType(sP) do
                          begin
                            ReturnType := _vk;
                            ReturnLen := _Len;
                            if (not (_vk in [vkNone, vkText, vkChar, vkByte, vkWord, vkLongWord,
                                             vkSigByte, vkSigWord, vkSigLongWord])) or _ByRef then
                              raise EScript.Create_ErrorFmt(STR_SCRIPT_ERR_VARTYPE, [sP],
                                SCRIPT_ERR_C_VARTYPE, ICurrentLine); // no byref as out param
                          end;
                        end
                        else
                        begin // in param
                          with CrackDllParamType(sP) do
                          begin
                            if (not (_vk in [vkText, vkChar, vkByte, vkWord, vkLongWord, vkSigQWord,
                                            vkDouble, vkSingle, vkExtended, vkSigByte,
                                            vkSigWord, vkSigLongWord, vkQWord])) then
                              raise EScript.Create_ErrorFmt(STR_SCRIPT_ERR_VARTYPE, [sP],
                                SCRIPT_ERR_C_VARTYPE, ICurrentLine);
                            if (not (_vk in [vkText, vkWord, vkLongWord,
                                            vkSingle, vkSigWord, vkSigLongWord])) and (not _byRef) then
                              raise EScript.Create_ErrorFmt(STR_SCRIPT_ERR_VARTYPE, [sP],
                                SCRIPT_ERR_C_VARTYPE, ICurrentLine);

                            // supported parameter types:
                            // byval: vktext (virtual, as a hint that it is not changed)
                            //        vkWord, vkLongWord, vkSingle, vkSigByte, vkSigWord, vkSigLongWord
                            // byref: vktext (made unique before)
                            //        vkChar, vkByte, vkWord, vkLongWord, vkSigQWord, vkDouble, vkSingle, vkExtended,
                            //        vkSigByte, vkSigWord, vkSigLongWord, vkQWord
                            SetLength(ParamTypes, Length(ParamTypes)+1);
                            with ParamTypes[Pred(Length(ParamTypes))] do
                            begin
                              ParamType := _vk;
                              ParamLen := _Len;
                              ByVal := not _ByRef;
                            end;
                          end;
                        end;
                      end;
                    end;
                  end;
                end;
            else
              raise EScript.Create_ErrorFmt(STR_SCRIPT_ERR_UNSUPPORTED,
                [aParams[0]],
                SCRIPT_ERR_C_UNSUPPORTED, ICurrentLine);
            end;
          end;
        end;
      end;
    finally
      aParams.Free;
    end;
  end;

  procedure UpdateLabels;
  var
    i,
      j,
      k: Integer;
    Line: integer;
    sLabel: string;
    iPos: int64;
  begin
    if slLabelsJump.Count > 0 then
      for i := 0 to Pred(slLabelsJump.Count) do
      begin
        sLabel := slLabelsJump[i];
        Line := integer(slLabelsJump.Objects[i]);
        iPos := StrToInt('0x' + Copy(sLabel, 1, 16));
        Delete(sLabel, 1, 16);
        j := FLabelNames.IndexOf(sLabel);
        if j = -1 then
        begin
          k := Pos('|', sLabel);
          if k > 0 then
          begin
            // prefer local labels to global labels
            j := FLabelNames.IndexOf(Copy(sLabel, k+1, MaxInt)+Copy(sLabel, 1, k-1));
            if j = -1 then
              j := FLabelNames.IndexOf(Copy(sLabel,1 , k-1));
            if j = -1 then
              sLabel := Copy(sLabel, 1, k-1);
          end;
          if j = -1 then
            raise EScript.Create_ErrorFmt(STR_SCRIPT_ERR_LABEL, [sLabel],
              SCRIPT_ERR_C_LABEL, Line);
        end;
        pOut.Position := iPos;
        k := PtrInt(FLabelnames.Objects[j]);
        pOut.WriteBuffer(k, sizeof(k));
      end;
  end;

var
  iLine: Integer;
  sLines: TStrings;
  iCurrent,
    iVarNumbers,
    iStartUp,
    iVarCount, iVarSize: integer;
  vk: TPluginVarKind;
begin
  ResetOptions;
  ICurrentScript := 0;
  FCommandIndex := 0;
  il_if := nil;
  il_repeat := nil;
  il_whileNew := nil;
  il_while1 := nil;
  sStructs := nil;
  FLocalPos := -1;
  FLocalPosInit := -1;
  FLocalScope := '';

  pOut.Size := 0;
  sLines := TStringList.Create;
  try
    slLabelsJump := TStringList.Create;
    try
      slConsts := TStringList.Create;
      ConstIndex := TNameIndex.Create;
      try
        ICurrentLine := 0;
        iLine := MY_SIG;
        pOut.WriteBuffer(iLine, sizeof(iLine));
        WriteCommand(rck_RTL_Startup);
        iVarNumbers := pOut.Position;
        iCurrent := -1;
        pOut.WriteBuffer(iCurrent, sizeof(iCurrent));
        iCurrent := 0;
        if pIn.Count > 0 then
          for iLine := 0 to Pred(pIn.Count) do
          begin
            ICurrentLine := PtrInt(pIn.Objects[iLine]);
            FErrorLine := ICurrentLine;
            CommandSplit(pIn[iLine], sLines);
            if sLines.Count > 0 then
            begin
              // write line
              for iCurrent := 0 to Pred(sLines.Count) do
                CompileCommand(sLines[iCurrent]);
            end;
          end;
        if Length(il_if) <> 0 then
          raise EScript.Create_Error(STR_SCRIPT_ERR_MISSING_ENDIF,
            SCRIPT_ERR_C_MISSING_ENDIF, FIFLine);
        if Length(il_repeat) <> 0 then
          raise EScript.Create_Error(STR_SCRIPT_ERR_MISSING_UNTIL,
            SCRIPT_ERR_C_MISSING_UNTIL, FREPEATLine);
        if Length(il_while1) <> 0 then
          raise EScript.Create_Error(STR_SCRIPT_ERR_MISSING_ENDWHILE,
            SCRIPT_ERR_C_MISSING_ENDWHILE, FWHILELine);
        if FLocalPos <> -1 then
          raise EScript.Create_Error(STR_SCRIPT_ERR_MISSING_ENDLOCAL,
            SCRIPT_ERR_C_MISSING_ENDLOCAL, FLOCALLine);
        WriteCommand(rck_END);
        if FVarNames.Count > 0 then
        begin
          iStartUp := pOut.Position;
          // write var count
          WriteCommand(rck_RTL_VarCount);
          iVarCount := FVarNames.Count;
          pOut.WriteBuffer(iVarCount, sizeof(iVarCount));
          for iVarCount := 0 to Pred(iVarCount) do
          begin
            WriteCommand(rck_RTL_InitVar);
            pOut.WriteBuffer(iVarCount, sizeof(iVarCount));
            vk := GetVarKind(iVarCount);
            pOut.WriteBuffer(vk, sizeof(vk));
            iVarSize := GetVarStructIndex(iVarCount);
            if iVarSize > -1 then
              iVarSize := sStructs[iVarSize].Len;
            pOut.WriteBuffer(iVarSize, sizeof(iVarSize));
          end;
          WriteCommand(rck_RTL_Return);

          iCurrent := pOut.Position;
          try
            pOut.Position := iVarNumbers;
            pOut.WriteBuffer(iStartUp, sizeof(iStartUp));
          finally
            pOut.Position := iCurrent;
          end;
        end;
        WriteCommand(rck_RTL_Finito);
        UpdateLabels;
      finally
        ConstIndex.Free;
        slConsts.Free;
      end;
    finally
      slLabelsJump.Free;
    end;
  finally
    sLines.Free;
    il_if := nil;
    il_repeat := nil;
    il_while1 := nil;
    il_whileNew := nil;
    Finalize(sStructs);
    sStructs := nil;
  end;
end;

{ TScript }

var
  _LiveScripts: TList = nil;
  _LastNumber: Cardinal = 0;

function IsLiveScript(P: TObject): Boolean;
begin
  Result := (P <> nil) and (_LiveScripts <> nil) and (_LiveScripts.IndexOf(P) > -1);
end;

constructor TScript.Create;
begin
  inherited;
  if _LiveScripts = nil then
    _LiveScripts := TList.Create;
  _LiveScripts.Add(Self);
  Inc(_LastNumber);
  FNumber := _LastNumber;
  Initialize(FScriptOptions);
  Fcp_Params_proc := nil;
  ResetOptions;

  FLastAssignment.Kind := vkText;
  FReturnExpression.Kind := vkText;
  FARGC := 0;
  FNumberBase := 16;
  FNumberPrefix := '0x';
  FNumberSuffix := '';
  Randomize;
  FScriptText := '';
  FScriptData := TMemoryStream.Create;
  FVariables := nil;
  FHeap := nil;
  FCallStack := nil;
  FCallDLLParams := nil;
  Initialize(FCallDLLParams);
  FLoadedCallDlls := nil;
  Initialize(FLoadedCallDlls);
  FillChar(FStack, sizeof(FStack), 0);
  FStackPointer := 0;
  FScriptFileName := '';
  FParams := TStringList.Create;
  FLabelNames := TStringList.Create;
  FIncludes := TStringList.Create;
  FVarNames := TStringList.Create;
  // fill the proc table
  FillChar(FProcTable, sizeof(FProctable), 0);
  FProcTable[rck_END] := RTProc_END;
  FProcTable[rck_ERROR] := RTProc_ERROR;
  FProcTable[rck_IF] := RTProc_IF;
  FProcTable[rck_UNTIL] := RTProc_UNTIL;
  FProcTable[rck_LOOP] := RTProc_LOOP;
  FProcTable[rck_GOTO] := RTProc_GOTO;
  FProcTable[rck_EXTERN] := RTProc_EXTERN;
  FProcTable[rck_CALL] := RTProc_CALL;
  FProcTable[rck_TAGVAR] := RTProc_TAGVAR;
  FProcTable[rck_COPYTAGS] := RTProc_COPYTAGS;
  FProcTable[rck_MSGBOX] := RTProc_MSGBOX;
  FProcTable[rck_LOGWRITE] := RTProc_LOGWRITE;
  FProcTable[rck_CONCAT] := RTProc_CONCAT;
  FProcTable[rck_FILEDELETE] := RTProc_FILEDELETE;
  FProcTable[rck_FILEWRITELE] := RTProc_FILEWRITELE;
  FProcTable[rck_FILECLOSE] := RTProc_FILECLOSE;
  FProcTable[rck_FILEREADTEXTLINE] := RTProc_FILEREADTEXTLINE;
  FProcTable[rck_FILESEEK] := RTProc_FILESEEK;
  FProcTable[rck_FILESETPROP] := RTProc_FILESETPROP;
  FProcTable[rck_SHELL] := RTProc_SHELL;
  FProcTable[rck_TEXTBOX] := RTProc_TEXTBOX;
  FProcTable[rck_ERRORHANDLER] := RTProc_ERRORHANDLER;
  FProcTable[rck_IFGOTO] := RTProc_IFGOTO;
  FProcTable[rck_FILEWRITEBE] := RTProc_FILEWRITEBE;
  FProcTable[rck_DROPFUNCRESULT] := RTProc_DROPFUNCRESULT;
  FProcTable[rck_SHOWPROGRESS] := RTProc_SHOWPROGRESS;

  FProcTable[rck_RTL_InitLocalVars] := RTLProc_InitLocalVars;
  FProcTable[rck_RTL_StartUp] := RTLProc_StartUp;
  FProcTable[rck_RTL_VarCount] := RTLProc_VarCount;
  FProcTable[rck_RTL_InitVar] := RTLProc_InitVar;
  FProcTable[rck_RTL_DoOnCommand] := DoOnCommand;
  FProcTable[rck_RTL_Invalid] := nil;

  FProcTable[rckPushOrdinalLiteral] := RTFuncLiteral_PushOrdinal;
  FProcTable[rckPushTextLiteral] := RTFuncLiteral_PushText;
  FProcTable[rckPushFloatLiteral] := RTFuncLiteral_PushFloat;
  FProcTable[rckPushNullLiteral] := RTFuncLiteral_PushNull;

  FProcTable[rckPushIntFunct] := RTFuncFunc_Internal;

  FProcTable[rckPushExtFunct] := RTFuncFunc_External;
  FProcTable[rckPushDllFunct] := RTFuncFunc_CallDll;

  FProcTable[rckPushVarSelf] := RTFunc_PushVarSelf;
  FProcTable[rckPushVarRef] := RTFunc_PushVarRef;
  FProcTable[rckPushVarStruct] := RTFunc_PushVarStruct;

  FProcTable[rckPushVarLOOP] := RTFunc_PushVarLOOP;
  FProcTable[rckPushVarARGC] := RTFunc_PushVarARGC;
  FProcTable[rckPushVarScriptPos] := RTFunc_PushVarScriptPos;
  FProcTable[rckPushVarScriptLine] := RTFunc_PushVarScriptLine;
  FProcTable[rckPushVarScriptFileName] := RTFunc_PushVarScriptFileName;
  FProcTable[rckPushVarNumber_Radix] := RTFunc_PushVarNumber_Radix;
  FProcTable[rckPushVarNumber_Prefix] := RTFunc_PushVarNumber_Prefix;
  FProcTable[rckPushVarNumber_Suffix] := RTFunc_PushVarNumber_Suffix;
  FProcTable[rckPushVarParam_Count] := RTFunc_PushVarParam_Count;
  FProcTable[rckPushVarErrorMessage] := RTFunc_PushVarErrorMessage;
  FProcTable[rckPushVarErrorLine] := RTFunc_PushVarErrorLine;
  FProcTable[rckPushVarErrorNumber] := RTFunc_PushVarErrorNumber;
  FProcTable[rckPushVarTypeOfStack] := RTFunc_PushVarTypeOfStack;
  FProcTable[rckPushVarQRandom] := RTFunc_PushVarQRandom;

  FProcTable[rckPushTextCall] := RTFunc_PushTextCall;
  FProcTable[rckPushTextCallGlobal] := RTFunc_PushTextCallGlobal;
  FProcTable[rckPushPosCall] := RTFunc_PushPosCall;
  FProcTable[rckPushPosCallGlobal] := RTFunc_PushPosCallGlobal;

  FProcTable[rckPushOPNil] := DoOnCommand;
  FProcTable[rckPushOPPos] := DoOnCommand;
  FProcTable[rckPushOPNeg] := RTFunc_PushOPNeg;
  FProcTable[rckPushOPAdd] := RTFunc_PushOPAdd;
  FProcTable[rckPushOPSub] := RTFunc_PushOPSub;
  FProcTable[rckPushOPMul] := RTFunc_PushOPMul;
  FProcTable[rckPushOPIntDiv] := RTFunc_PushOPIntDiv;
  FProcTable[rckPushOPFloatDiv] := RTFunc_PushOPFloatDiv;
  FProcTable[rckPushOPSep] := DoOnCommand;
  FProcTable[rckPushOPLp] := DoOnCommand;
  FProcTable[rckPushOPRp] := DoOnCommand;
  FProcTable[rckPushOPLogNot] := RTFunc_PushOPLogNot;
  FProcTable[rckPushOPAnd] := RTFunc_PushOPAnd;
  FProcTable[rckPushOPOr] := RTFunc_PushOPOr;
  FProcTable[rckPushOPXor] := RTFunc_PushOPXor;
  FProcTable[rckPushOPMod] := RTFunc_PushOPMod;
  FProcTable[rckPushOPRol] := RTFunc_PushOPRol;
  FProcTable[rckPushOPRor] := RTFunc_PushOPRor;
  FProcTable[rckPushOPEq] := RTFunc_PushOPEq;
  FProcTable[rckPushOPNeq] := RTFunc_PushOPNeq;
  FProcTable[rckPushOPLt] := RTFunc_PushOPLt;
  FProcTable[rckPushOPGt] := RTFunc_PushOPGt;
  FProcTable[rckPushOPLEq] := RTFunc_PushOPLEq;
  FProcTable[rckPushOPGEq] := RTFunc_PushOPGEq;
  FProcTable[rckPushOPPower] := RTFunc_PushOPPower;


  FProcTable[rck_LOOP_Global] := RTProc_LOOP_Global;
  FProcTable[rck_CALL_Global] := RTProc_CALL_Global;

  FProcTable[rck_FILEREAD_1B] := RTProc_FILEREAD_1B;
  FProcTable[rck_FILEREAD_2B] := RTProc_FILEREAD_2B;
  FProcTable[rck_FILEREAD_4B] := RTProc_FILEREAD_4B;
  FProcTable[rck_FILEREAD_8B] := RTProc_FILEREAD_8B;
  FProcTable[rck_FILEREAD_Text] := RTProc_FILEREAD_Text;
  FProcTable[rck_FILEREAD_10B] := RTProc_FILEREAD_10B;

  FProcTable[rck_FILEREAD_1B_Len] := RTProc_FILEREAD_1B_Len;
  FProcTable[rck_FILEREAD_2B_Len] := RTProc_FILEREAD_2B_Len;
  FProcTable[rck_FILEREAD_4B_Len] := RTProc_FILEREAD_4B_Len;
  FProcTable[rck_FILEREAD_8B_Len] := RTProc_FILEREAD_8B_Len;
  FProcTable[rck_FILEREAD_Text_Len] := RTProc_FILEREAD_Text_Len;

  FProcTable[rck_FILEREAD_1B_Tag] := RTProc_FILEREAD_1B_Tag;
  FProcTable[rck_FILEREAD_2B_Tag] := RTProc_FILEREAD_2B_Tag;
  FProcTable[rck_FILEREAD_4B_Tag] := RTProc_FILEREAD_4B_Tag;
  FProcTable[rck_FILEREAD_8B_Tag] := RTProc_FILEREAD_8B_Tag;
  FProcTable[rck_FILEREAD_10B_Tag] := RTProc_FILEREAD_10B_Tag;
  FProcTable[rck_FILEREAD_Text_Tag] := RTProc_FILEREAD_Text_Tag;

  FProcTable[rck_FILEREAD_1B_Len_Tag] := RTProc_FILEREAD_1B_Len_Tag;
  FProcTable[rck_FILEREAD_2B_Len_Tag] := RTProc_FILEREAD_2B_Len_Tag;
  FProcTable[rck_FILEREAD_4B_Len_Tag] := RTProc_FILEREAD_4B_Len_Tag;
  FProcTable[rck_FILEREAD_8B_Len_Tag] := RTProc_FILEREAD_8B_Len_Tag;
  FProcTable[rck_FILEREAD_Text_Len_Tag] := RTProc_FILEREAD_Text_Len_Tag;

  FProcTable[rck_FILEREADTEXTLINE_Tag] := RTProc_FILEREADTEXTLINE_Tag;
  FProcTable[rck_FILEREADTEXTLINE_Whitespace] := RTProc_FILEREADTEXTLINE_Whitespace;
  FProcTable[rck_FILEREADTEXTLINE_Tag_Whitespace] := RTProc_FILEREADTEXTLINE_Tag_Whitespace;

  FProcTable[rck_FILEREADBE_2B] := RTProc_FILEREADBE_2B;
  FProcTable[rck_FILEREADBE_4B] := RTProc_FILEREADBE_4B;
  FProcTable[rck_FILEREADBE_8B] := RTProc_FILEREADBE_8B;
  FProcTable[rck_FILEREADBE_10B] := RTProc_FILEREADBE_10B;

  FProcTable[rck_FILEREADBE_2B_Tag] := RTProc_FILEREADBE_2B_Tag;
  FProcTable[rck_FILEREADBE_4B_Tag] := RTProc_FILEREADBE_4B_Tag;
  FProcTable[rck_FILEREADBE_8B_Tag] := RTProc_FILEREADBE_8B_Tag;
  FProcTable[rck_FILEREADBE_10B_Tag] := RTProc_FILEREADBE_10B_Tag;

  FProcTable[rck_FILESEEK_View] := RTProc_FILESEEK_View;


  FProcTable[rck_ERRORHANDLER_None] := RTProc_ERRORHANDLER_None;

  FProcTable[rck_REGWRITE_DeleteKey] := RTProc_REGWRITE_DeleteKey;
  FProcTable[rck_REGWRITE_DeleteValue] := RTProc_REGWRITE_DeleteValue;
  FProcTable[rck_REGWRITE] := RTProc_REGWRITE;

  FProcTable[rck_INC_Char_Param] := RTProc_INC_Char_Param;
  FProcTable[rck_INC_Byte_Param] := RTProc_INC_Byte_Param;
  FProcTable[rck_INC_Word_Param] := RTProc_INC_Word_Param;
  FProcTable[rck_INC_DWord_Param] := RTProc_INC_DWord_Param;
  FProcTable[rck_INC_QWord_Param] := RTProc_INC_QWord_Param;
  FProcTable[rck_INC_SigQWord_Param] := RTProc_INC_SigQWord_Param;
  FProcTable[rck_INC_SigByte_Param] := RTProc_INC_SigByte_Param;
  FProcTable[rck_INC_SigWord_Param] := RTProc_INC_SigWord_Param;
  FProcTable[rck_INC_SigDWord_Param] := RTProc_INC_SigDWord_Param;

  FProcTable[rck_INC_Char] := RTProc_INC_Char;
  FProcTable[rck_INC_Byte] := RTProc_INC_Byte;
  FProcTable[rck_INC_Word] := RTProc_INC_Word;
  FProcTable[rck_INC_DWord] := RTProc_INC_DWord;
  FProcTable[rck_INC_QWord] := RTProc_INC_QWord;
  FProcTable[rck_INC_SigQWord] := RTProc_INC_SigQWord;
  FProcTable[rck_INC_SigByte] := RTProc_INC_SigByte;
  FProcTable[rck_INC_SigWord] := RTProc_INC_SigWord;
  FProcTable[rck_INC_SigDWord] := RTProc_INC_SigDWord;

  FProcTable[rck_POP_Var] := RTProc_POP_Var;
  FProcTable[rck_POP_Spec] := RTProc_POP_Spec;
  FProcTable[rck_POP_Struct] := RTProc_POP_Struct;

  FillChar(FFuncTable, sizeof(FFunctable), 0);
  FFuncTable[fk_FileRead2LE] := RTFuncFunc_FileReadLE_P2;
  FFuncTable[fk_FileRead3LE] := RTFuncFunc_FileReadLE_P3;
  FFuncTable[fk_FileRead2_TaggedLE] := RTFuncFunc_FileReadLE_P2_Tag;
  FFuncTable[fk_FileRead3_TaggedLE] := RTFuncFunc_FileReadLE_P3_Tag;
  FFuncTable[fk_FilePos_Tagged] := RTFuncFunc_FilePos_Tag;
  FFuncTable[fk_FileRead_TaggedBE] := RTFuncFunc_FileReadBE_Tag;

  FFuncTable[fk_TextCopy2] := RTFuncFunc_TextCopy_P2;
  FFuncTable[fk_TextCopy3] := RTFuncFunc_TextCopy_P3;
  FFuncTable[fk_TextCut2] := RTFuncFunc_TextCut_P2;
  FFuncTable[fk_TextCut3] := RTFuncFunc_TextCut_P3;
  FFuncTable[fk_Hex2Bin2] := RTFuncFunc_Hex2Bin_P2;
  FFuncTable[fk_Bin2Hex2] := RTFuncFunc_Bin2Hex_P2;

  FFuncTable[fkSCRIPTPOS] := RTFunc_PushVarScriptPos;
  FFuncTable[fkLINE] := RTFunc_PushVarScriptLine;
  FFuncTable[fkFILEEXISTS] := RTFuncFunc_FileExists;
  FFuncTable[fkTEXTLEN] := RTFuncFunc_TextLen;
  FFuncTable[fkTEXTPOS] := RTFuncFunc_TextPos;
  FFuncTable[fkISHEX] := RTFuncFunc_IsHex;
  FFuncTable[fkHEX2NUM] := RTFuncFunc_Hex2Num;
  FFuncTable[fkEXTRACTNAME] := RTFuncFunc_ExtractName;
  FFuncTable[fkEXTRACTPATH] := RTFuncFunc_ExtractPath;
  FFuncTable[fkMSGBOX] := RTFuncFunc_MsgBox_VP;
  FFuncTable[fkNONE] := RTFuncFunc_None;
  FFuncTable[fkTEXT] := RTFuncFunc_Text;
  FFuncTable[fk_Text2] := RTFuncFunc_Text2;
  FFuncTable[fkCHAR] := RTFuncFunc_Char;
  FFuncTable[fkBYTE] := RTFuncFunc_Byte;
  FFuncTable[fkWORD] := RTFuncFunc_Word;
  FFuncTable[fkDWORD] := RTFuncFunc_LongWord;
  FFuncTable[fkQWORD] := RTFuncFunc_QWord;
  FFuncTable[fkSigQWORD] := RTFuncFunc_SigQWord;
  FFuncTable[fkSigByte] := RTFuncFunc_SigByte;
  FFuncTable[fkSigWORD] := RTFuncFunc_SigWord;
  FFuncTable[fkSigLongWord] := RTFuncFunc_SigLongWord;
  FFuncTable[fkLongWORD] := RTFuncFunc_LongWord;
  FFuncTable[fkBYTESTRING] := RTFuncFunc_ByteString;
  FFuncTable[fkTextC] := RTFuncFunc_TextC;
  FFuncTable[fkFileGetHandle] := RTFuncFunc_FileGetHandle;


  FFuncTable[fkDATA2TEXT] := RTFuncFunc_DATA2TEXT;
  FFuncTable[fkSCRIPTFILENAME] := RTFunc_PushVarScriptFileName;
  FFuncTable[fkNUMBERS_RADIX] := RTFunc_PushVarNumber_Radix;
  FFuncTable[fkNUMBERS_PREFIX] := RTFunc_PushVarNumber_Prefix;
  FFuncTable[fkNUMBERS_SUFFIX] := RTFunc_PushVarNumber_Suffix;
  FFuncTable[fkPARAM_COUNT] := RTFunc_PushVarParam_Count;
  FFuncTable[fkPARAMS] := RTFuncFunc_PARAMS;
  FFuncTable[fkFILEOPEN] := RTFuncFunc_FileOpen_VP;
  FFuncTable[fkFilePos] := RTFuncFunc_FilePos;
  FFuncTable[fkFileSize] := RTFuncFunc_FileSize;
  FFuncTable[fkFileWriteLE] := RTFuncFunc_FileWriteLE;
  FFuncTable[fkRandom] := RTFuncFunc_Random;
  FFuncTable[fkDeRef] := RTFuncFunc_DeRef;
  FFuncTable[fk_Text2Data1] := RTFuncFunc_Text2DataLE_P1;
  FFuncTable[fk_Text2Data2] := RTFuncFunc_Text2DataLE_P2;
  FFuncTable[fk_Text2Data3] := RTFuncFunc_Text2DataLE_P3;
  FFuncTable[fkFileGetProp] := RTFuncFunc_FileGetProp;
  FFuncTable[fkTag_Pos] := RTFuncFunc_Tag_Pos;
  FFuncTable[fkTag_Len] := RTFuncFunc_Tag_Len;
  FFuncTable[fkEnvParse] := RTFuncFunc_EnvParse;
  FFuncTable[fkIsNumber] := RTFuncFunc_IsNumber;
  FFuncTable[fkTypeOf] := RTFuncFunc_TypeOf;
  FFuncTable[fkShell] := RTFuncFunc_Shell_VP;
  FFuncTable[fkTextUpper] := RTFuncFunc_TextUpper;
  FFuncTable[fkTextLower] := RTFuncFunc_TextLower;
  FFuncTable[fk_TextChop1] := RTFuncFunc_TextChop_P1;
  FFuncTable[fk_TextChop2] := RTFuncFunc_TextChop_P2;
  FFuncTable[fkErrorMessage] := RTFunc_PushVarErrorMessage;
  FFuncTable[fkErrorLine] := RTFunc_PushVarErrorLine;
  FFuncTable[fkErrorNumber] := RTFunc_PushVarErrorNumber;
  FFuncTable[fkRegRead] := RTFuncFunc_RegRead;
  FFuncTable[fkTypeOfStack] := RTFunc_PushVarTypeOfStack;
  FFuncTable[fkTextConvert] := RTFuncFunc_TextConvert;
  FFuncTable[fkTextUnpack] := RTFuncFunc_TextUnpack;
  FFuncTable[fkEXTERN] := RTFuncFunc_Extern_VP;
  FFuncTable[fkFileReadBE] := RTFuncFunc_FileReadBE;
  FFuncTable[fk_FileRead_TaggedBE] := RTFuncFunc_FileReadBE_Tag;
  FFuncTable[fkFileWriteBE] := RTFuncFunc_FileWriteBE;
  FFuncTable[fkHex2Bin] := RTFuncFunc_Hex2Bin_P1;
  FFuncTable[fkBin2Hex] := RTFuncFunc_Bin2Hex_P1;
  FFuncTable[fk_Text2DataBE1] := RTFuncFunc_Text2DataBE_P1;
  FFuncTable[fk_Text2DataBE2] := RTFuncFunc_Text2DataBE_P2;
  FFuncTable[fk_Text2DataBE3] := RTFuncFunc_Text2DataBE_P3;
  FFuncTable[fkData2TextBE] := RTFuncFunc_Data2TextBE;
  FFuncTable[fkQRandom] := RTFunc_PushVarQRandom;
  FFuncTable[fkSingle] := RTFuncFunc_Single;
  FFuncTable[fkDouble] := RTFuncFunc_Double;
  FFuncTable[fkExtended] := RTFuncFunc_Extended;
  FFuncTable[fkIsFloat] := RTFuncFunc_IsFloat;

  FFuncTable[fkDec] := RTFuncFunc_Dec;
  FFuncTable[fkBin] := RTFuncFunc_Bin;
  FFuncTable[fkHex] := RTFuncFunc_Hex;
  FFuncTable[fkOct] := RTFuncFunc_Oct;
  FFuncTable[fk_Bin2] := RTFuncFunc_Bin2;
  FFuncTable[fk_Hex2] := RTFuncFunc_Hex2;
  FFuncTable[fk_Hex3] := RTFuncFunc_Hex3;
  FFuncTable[fk_Oct2] := RTFuncFunc_Oct2;
end;

function TScript.IsRunning: Boolean;
begin
  Result := (FExecuting > 0) or (FCalls > 0);
end;

destructor TScript.Destroy;
begin
  if _LiveScripts <> nil then
    _LiveScripts.Remove(Self);
  FScriptData.Free;
  FParams.Free;
  FLabelNames.Free;
  FIncludes.Free;
  FVarNames.Free;
  ClearVariables(FVariables);
  ClearVariables(Fcp_Params_proc);
  ClearVariables(FHeap);
  Finalize(FStack);
  ResetCallDlls;
  FCallStack := nil;
  ResetOptions;
  inherited;
end;

procedure TScript.Compile;
var
  slIn: TStrings;
  slOut: TStrings;
begin
  // e.g. a structure viewer script that calls CMD.ToolsExecuteScript for the same window
  if FExecuting > 0 then
    raise Exception.Create('The script cannot be loaded again while it runs');
  ClearVariables(FVariables);
  ClearVariables(FHeap);
  ResetCallDlls;
  FLabelNames.Clear;
  FIncludes.Clear;
  FVarNames.Clear;
  FCallStack := nil;

  FErrorNumber := PLUGIN_ERROR_NONE;
  FErrorLogged := False;
  ResetOptions;
  FCodeSize := 0;
  FScriptData.Size := 0;
  slIn := TStringList.Create;
  try
    // a script given as text ends at the first #0 as well (see ReadScriptFile)
    slIn.Text := CutAtNul(FScriptText);
    slOut := TStringList.Create;
    try
      try
        slOut.Clear;
        ParsePreprocess(slIn, slOut, FScriptFileName);
        CompileScript(slOut, FScriptData);
        FCode := FScriptData.Memory;
        FCodeSize := FScriptData.Size;
      except
        on E: EPlugin do
          RaiseEPlugin(E);
        on E: Exception do
          RaiseCompileTimeError(E);
      else
        raise;
      end;
    finally
      slOut.Free;
    end;
  finally
    slIn.Free;
  end;
end;

function TScript.IsKnownFunction(const s: string; const Params, Line: integer; var
      Kind: Integer; const Tagged: boolean; var ResKind: TPluginVarKind; var StoreParamCount: boolean;
      var IsCallDll: boolean): Boolean;

type
  _FSig = record
    R: TPluginVarKind;
    i, a: integer;
  end;

const
  _ResKinds: array[fk_First..fk_Last] of _FSig = (
    (r: vk_Ordinal; i: 0; a: 0), //fkSCRIPTPOS:
    (r: vk_Ordinal; i: 0; a: 0), //fkLINE:
    (r: vkByte; i: 1; a: 1), //fkFILEEXISTS:
    (r: vk_Ordinal; i: 1; a: 1), //fkTEXTLEN:
    (r: vk_Ordinal; i: 2; a: 2), //fkTEXTPOS:
    (r: vkText; i: 2; a: 3), // fkTEXTCOPY_N
    (r: vkByte; i: 1; a: 1), //fkISHEX:
    (r: vk_Ordinal; i: 1; a: 1), //fkHEX2NUM:
    (r: vkText; i: 1; a: 1), //fkEXTRACTNAME:
    (r: vkText; i: 1; a: 1), //fkEXTRACTPATH:
    (r: vk_Ordinal; i: 1; a: 3), // fkMSGBOX
    (r: vkNone; i: 1; a: 1), //fkNONE:
    (r: vkText; i: 1; a: 2), // fkTEXT
    (r: vkChar; i: 1; a: 1), //fkCHAR:
    (r: vkByte; i: 1; a: 1), //fkBYTE:
    (r: vkWord; i: 1; a: 1), //fkWORD:
    (r: vkLongWord; i: 1; a: 1), //fkDWORD:
    (r: vkQWord; i: 1; a: 1), //fkQWORD:
    (r: vk_Ordinal; i: 0; a: 0), //fkLOOP:
    (r: vkText; i: 1; a: 1), //fkDATA2TEXT:
    (r: vkText; i: 0; a: 0), //fkSCRIPTFILENAME:
    (r: vk_Ordinal; i: 0; a: 0), //fkNUMBERS_RADIX:
    (r: vkText; i: 0; a: 0), //fkNUMBERS_PREFIX:
    (r: vkText; i: 0; a: 0), //fkNUMBERS_SUFFIX:
    (r: vk_Ordinal; i: 0; a: 0), //fkPARAM_COUNT:
    (r: vkText; i: 1; a: 1), //fkPARAMS:
    (r: vkFile; i: 1; a: 2), // fkFILEOPEN
    (r: vk_Ordinal; i: 1; a: 1), //fkFilePos:
    (r: vk_Ordinal; i: 1; a: 1), //fkFileSize:
    (r: vk_Ordinal; i: 2; a: 3), // fkFileReadLE
    (r: vk_Ordinal; i: 2; a: 2), //fkFileWriteLE:
    (r: vk_Ordinal; i: 1; a: 1), //fkRandom:
    (r: vk_Unknown; i: 1; a: 1), //fkDeRef:
    (r: vk_Ordinal; i: 1; a: 3), // fkText2Data
    (r: vk_Unknown; i: 2; a: 2), //fkFileGetProp:
    (r: vk_Ordinal; i: 1; a: 1), //fkTag_Pos:
    (r: vk_Ordinal; i: 1; a: 1), //fkTag_Len:
    (r: vkText; i: 1; a: 1), //fkEnvParse:
    (r: vkByte; i: 1; a: 1), //fkIsNumber:
    (r: vkByte; i: 1; a: 1), //fkTypeOf:
    (r: vk_Ordinal; i: 1; a: 5), // fkShell
    (r: vkText; i: 1; a: 1), //fkTextUpper:
    (r: vkText; i: 1; a: 1), //fkTextLower:
    (r: vkText; i: 1; a: 2), // fkTextChop
    (r: vkText; i: 0; a: 0), //fkErrorMessage:
    (r: vk_Ordinal; i: 0; a: 0), //fkErrorLine:
    (r: vk_Ordinal; i: 0; a: 0), //fkErrorNumber:
    (r: vkByte; i: 3; a: 3), //fkRegRead:
    (r: vk_Unknown; i: 1; a: -1), // fkCallLabel
    (r: vk_Ordinal; i: 0; a: 0), //fkArgC:
    (r: vkByte; i: 0; a: 0), //fkTypeOfStack:
    (r: vkText; i: 3; a: 3), //fkTextConvert:
    (r: vkText; i: 2; a: 3), // fkTextCut
    (r: vk_Ordinal; i: 2; a: 2), //fkFileReadBE:
    (r: vk_Ordinal; i: 2; a: 2), //fkFileWriteBE:
    (r: vkText; i: 1; a: 2), // fkHex2Bin
    (r: vkText; i: 1; a: 2), // fkBin2Hex
    (r: vk_Ordinal; i: 1; a: 3), // fkText2DataBE
    (r: vkText; i: 1; a: 1), //fkDATA2TEXTBE:
    (r: vk_Ordinal; i: 0; a: 0), //fkQRandom:
    (r: vkSingle; i: 1; a: 1), //fkSingle
    (r: vkDouble; i: 1; a: 1), //fkDouble
    (r: vkExtended; i: 1; a: 1), //fkExtended
    (r: vkByte; i: 1; a: 1), //fkIsFLOAT
    (r: vkText; i: 1; a: 1),  // fkDec
    (r: vkText; i: 1; a: 2),  // fkBin
    (r: vkText; i: 1; a: 3),  // fkHex
    (r: vkText; i: 1; a: 2),  // fkOct
    (r: vkSigQWord; i:1; a:1), // fkSigQWord
    (r: vkSigByte; i:1; a:1), // fkSigByte
    (r: vkSigWord; i:1; a:1), // fkSigWord
    (r: vkSigLongWord; i:1; a:1), // fkSigLongWord
    (r: vkLongWord; i:1; a:1), // fkLONGWORD
    (r: vkSigLongWord; i:1; a:1), // fkBYTESTRING
    (r: vkText; i:1; a:1), // fkTEXTC
    (r: vkLongWord; i:1; a:1), // fkFILEGETHANDLE
    (r: vkText; i: 3; a: 3), //fkTextUnpack:
    (r: vk_Ordinal; i: 1; a: -1) //fkEXTERN:
    );

var
  b: boolean;
  i: integer;
  j: integer;
begin
  StoreParamCount := False;
  IsCallDll := False;
  Kind := IndexOfName(FunctionIndex, s);
  Result := Kind in [fk_First..fk_Last];
  if Result then
  begin
    StoreParamCount := Kind in [fkMsgBox, fkFileOpen, fkShell, fkEXTERN];
    with _ResKinds[Kind] do
    begin
      ResKind := R;
      b := (Params >= i) and ((a = -1) or (Params <= a));
    end;
    if b then
      case Kind of
        fkText: if Params = 2 then
          Kind := fk_Text2;
        fkBin: if Params= 2 then
          Kind := fk_Bin2;
        fkHex: if Params= 2 then
                 Kind := fk_Hex2
               else
                 if Params = 3 then
                   Kind := fk_Hex3;
        fkOct: if Params= 2 then
          Kind := fk_Oct2;
        fkFilePos: if Tagged then
            Kind := fk_FilePos_Tagged;
        fkHex2Bin: if Params = 2 then
            Kind := fk_Hex2Bin2;
        fkBin2Hex: if Params = 2 then
            Kind := fk_Bin2Hex2;
        fkTextCopy_N: if Params = 2 then
            Kind := fk_TextCopy2
          else
            Kind := fk_TextCopy3;
        fkTextCut: if Params = 2 then
            Kind := fk_TextCut2
          else
            Kind := fk_TextCut3;
        fkText2Data:
          case Params of
            1: Kind := fk_Text2Data1;
            2: Kind := fk_Text2Data2;
            3: Kind := fk_Text2Data3;
          end;
        fkText2DataBE:
          case Params of
            1: Kind := fk_Text2DataBE1;
            2: Kind := fk_Text2DataBE2;
            3: Kind := fk_Text2DataBE3;
          end;
        fkTextChop:
          case Params of
            1: Kind := fk_TextChop1;
            2: Kind := fk_TextChop2;
          end;
        fkFileReadLE:
          begin
            if not Tagged then
            begin
              if Params = 2 then
                Kind := fk_FileRead2LE
              else
                Kind := fk_FileRead3LE
            end
            else
            begin
              if Params = 2 then
                Kind := fk_FileRead2_TaggedLE
              else
                Kind := fk_FileRead3_TaggedLE
            end;
          end;
        fkFileReadBE: if Tagged then
            Kind := fk_FileRead_TaggedBE;
      end
    else
      FuncParamCountError(s, Line);
  end
  else
  begin
    i := IndexOfExtFunc(s);
    if i > -1 then
    begin
      StoreParamCount := True;
      j := FErrorLine;
      FErrorLine := Line;
      Result := True;
      try
        ResKind := CheckExtFuncParamCount_RetKind(i, Params);
      finally
        FErrorLine := j;
      end;
      Kind := fk_Last + 1 + i;
    end
    else
    begin
      i := IndexOfCallDll(s);
      if i > -1 then
      begin
        if Params <> Length(FCallDLLParams[i].ParamTypes)
        then
          FuncParamCountError(s, Line);
        Result := True;
        IsCallDll := True;
        Kind := i;
      end;
    end;
  end;
end;

function TScript.IsKnownFunctionName(const s: string): Boolean;
var
  i: integer;
begin
  i := IndexOfName(FunctionIndex, UpperCase(s));
  Result := i in [fk_First..fk_Last];
  if not Result then
  begin
    i := IndexOfExtFunc(s);
    Result := i > -1;
    if not Result then
    begin
      i := IndexOfCallDll(s);
      Result := i > -1;
    end;
  end;
end;

procedure TScript.RaiseScriptError;
var
  E: EScript;
begin
  if ErrorNumber = SCRIPT_ERROR_USER then
    E := EScript.Create_Error(FErrorMessage, FErrorNumber, FErrorLine)
  else if ErrorNumber <> PLUGIN_ERROR_NONE then
  begin
    if FErrorFile = '' then
      E := EScript.Create_ErrorFmt(STR_SCRIPT_ERR_RAISE,
        [FErrorLine, FErrorNumber, FErrorMessage], FErrorNumber, FErrorLine)
    else
      E := EScript.Create_ErrorFmt(STR_SCRIPT_ERR_RAISE_FN,
        [FErrorFile, FErrorLine, FErrorNumber, FErrorMessage], FErrorNumber,
        FErrorLine);
  end
  else
    Exit;
  E.Logged := FErrorLogged;
  raise E;
end;

procedure TScript.MakeVarsLocal;
var
  i, j: integer;
begin
  j := Length(FHeap);
  SetLength(FHeap, j+1+Length(FVariables));
  FHeap[j]._Index := -1;
  Inc(j);
  for i := 0 to Pred(Length(FVariables)) do
  begin
    FHeap[j+i]._Index := i;
    FHeap[j+i]._Var := FVariables[i];
  end;
end;

procedure TScript.RollbackMakeVarsLocal;
var
  j: integer;
begin
  j := Length(FHeap);
  if j > 0 then
  repeat
    Dec(j);
    if FHeap[j]._Index = -1 then
    begin
      SetLength(FHeap,j);
      Break;
    end
    else
      with FHeap[j] do
        FVariables[_Index] := _Var;
  until j = 0;
end;

procedure TScript.Run(const Params: string = '');
var
  i: integer;
  Depth: Integer;
begin
  FActors := CurrentActors;
  ClearVariables(FVariables);
  Finalize(FHeap);
  Finalize(FStack);
  FCallStack := nil;
  FStackPointer := 0;
  FNumberBase := 16;
  FNumberPrefix := '0x';
  FNumberSuffix := '';
  // those of the events since the last run
  CloseFilesAndLog;
  FParams.CommaText := Trim(Params);
  InvalidateProgress;
  FErrorHandler := -1;
  FScriptData.Position := 0;
  if FScriptData.Size > sizeof(i) then
  begin
    FScriptData.ReadBuffer(i, sizeof(i));
    if i <> MY_SIG then
      raise Exception.Create(STR_ERR_INVALID_STREAMDATA);
    Depth := PermitCallBegin(False);
    try
      try
        Execute;
      finally
        PermitCallEnd(Depth);
      end;
    except
      // the error of the script is the one to tell
      CloseFilesAndLog;
      raise;
    end;
    CloseFiles;
  end;
end;

procedure TScript.CloseFilesAndLog;
begin
  try
    CloseFiles;
  except
    on E: Exception do
      Log(llError, 'Script', E.Message);
  end;
end;

procedure TScript.Execute;
begin
  FErrorNumber := PLUGIN_ERROR_NONE;
  FErrorLogged := False;
  FPos := sizeof(integer);
  Inc(FExecuting);
  try
    try
      FLoopIndex := 0;
      DoExecute;
    except
      on E: EPlugin do
        RaiseEPlugin(E);
      on E: EAbort do
        // 'END' command, or the user cancelled it
        if RunInterrupted and (RunInterruptedAt = '') then
          RunInterruptedAt := Format(STR_SCRIPT_AT, [FErrorFile, FErrorLine]);
      on E: Exception do
        RaiseRunTimeError(E);
    else
      raise;
    end;
  finally
    Dec(FExecuting);
  end;
end;

{$if sizeof(word) <> 2}
  {$error sizeof(word) is not 2}
{$ifend}
{$if sizeof(longword) <> 4}
  {$error sizeof(longword) is not 4}
{$ifend}
{$if sizeof(int64) <> 8}
  {$error sizeof(int64) is not 8}
{$ifend}
{$if sizeof(byte) <> 1}
  {$error sizeof(byte) is not 1}
{$ifend}
{$if sizeof(char) <> 1}
  {$error sizeof(char) is not 1}
{$ifend}
{$if sizeof(shortint) <> 1}
  {$error sizeof(shortint) is not 1}
{$ifend}
{$if sizeof(smallint) <> 2}
  {$error sizeof(smallint) is not 2}
{$ifend}
{$if sizeof(longint) <> 4}
  {$error sizeof(longint) is not 4}
{$ifend}
{$if sizeof(single) <> 4}
  {$error sizeof(single) is not 4}
{$ifend}
{$if sizeof(double) <> 8}
  {$error sizeof(double) is not 8}
{$ifend}
{$if sizeof(TFloat80) <> 10}
  {$error sizeof(TFloat80) is not 10}
{$ifend}


{$if SizeOf(TRawVar) <> SizeOf(TPluginVar)}
  {$error TRawVar does not cover a TPluginVar}
{$ifend}

// D := S; without a text (nearly always) only the bytes, much faster
procedure CopyVar(var D: TPluginVar; const S: TPluginVar); inline;
begin
  if (Pointer(D.T_Value) = nil) and (Pointer(S.T_Value) = nil) then
    TRawVar(D) := TRawVar(S)
  else
    D := S;
end;

procedure TScript.CheckAssign(var VTo: TPluginVar; const VFrom: TPluginVar);
begin
  // numbers to numbers
  // text to text
  CopyVar(FLastAssignment, VFrom);
  if VTo.Kind = VFrom.Kind then
    CopyVar(VTo, VFrom)
  else
  begin
    VTo._Tag := VFrom._Tag;
    case VTo.Kind of
      vkChar:
        case VFrom.Kind of
          vkText: if (VFrom.T_Value = '') then
              Error(STR_SCRIPT_ERR_CASTEMPTYTEXT, SCRIPT_ERROR_TEXTEMPTY)
            else
              VTo.C_Value := VFrom.T_Value[1];
          vkByte, vkWord, vkLongWORD, vkSigByte, vkSigWord, vkSigLongWORD, vkSigQWORD, vkQWord:
            VTo.C_Value := Char(OrdinalVarValue(VFrom));
        else
          TypeMismatchError;
        end;
      vkText: VTo.T_Value := TextVarValue(VFrom);
      vkByte: vTo.B_Value := OrdinalVarValue(VFrom);
      vkWord: vTo.W_Value := OrdinalVarValue(VFrom);
      vkLongWORD: vTo.L_Value := OrdinalVarValue(VFrom);
      vkSigQWORD: vTo.SQ_Value := OrdinalVarValue(VFrom);
      vkQWord: vTo.Q_Value := QWord(OrdinalVarValue(VFrom));
      vkSigByte: vTo.SB_Value := OrdinalVarValue(VFrom);
      vkSigWord: vTo.SW_Value := OrdinalVarValue(VFrom);
      vkSigLongWORD: vTo.SL_Value := OrdinalVarValue(VFrom);

      vkDouble: VTo.FD_Value := F80ToDouble(FloatVarValue(VFrom));
      vkSingle: VTo.FS_Value := F80ToSingle(FloatVarValue(VFrom));
      vkExtended: VTo.FE_Value := FloatVarValue(VFrom);
    else
      TypeMismatchError;
    end;
  end;
end;

// the next Count bytes of the compiled script
function TScript.NextCode(Count: Integer): Pointer;
begin
  if (FPos < 0) or (Count > FCodeSize - FPos) then
    raise Exception.Create(STR_ERR_INVALID_STREAMDATA);
  Result := FCode + FPos;
  Inc(FPos, Count);
end;

procedure TScript.ReadCode(var Buffer; Count: Integer);
begin
  Move(NextCode(Count)^, Buffer, Count);
end;

function TScript.ReadInt: integer;
begin
  Result := PInteger(NextCode(sizeof(Result)))^;
end;

function TScript.ReadInt64: int64;
begin
  Result := PInt64(NextCode(sizeof(Result)))^;
end;

function TScript.ReadExtended: TFloat80;
begin
  ReadCode(Result, sizeof(Result));
end;

type
  PCmdRec = ^TCmdRec;
  TCmdRec = packed record
    _E,
      _S: integer;
    rck: TRuntimeCommandKind;
  end;


procedure TScript._Loop(const lpos: integer; const cnt: Int64; const argc: integer; Func: boolean);
begin
  SetLength(FCallStack, Length(FCallStack)+1);
  with FCallStack[Length(FCallStack)-1] do
  begin
    cStartPos := lPos;
    cLoopCount := cnt;
    cReturnPos := FPos;
    cLoopIndex := 0;
    cReturnLoopIndex := FLoopIndex;
    cReturnARGC := FARGC;
    cLocal := False;
    cFunc := Func;
  end;
  FLoopIndex := 0;
  FArgC := argc;
  FPos := lPos;
  DoOnCommand;
end;

procedure TScript._LoopLocal(const lpos: integer; const cnt: Int64; const argc: integer; Func: boolean);
begin
  MakeVarsLocal;
  SetLength(FCallStack, Length(FCallStack)+1);
  with FCallStack[Length(FCallStack)-1] do
  begin
    cStartPos := lPos;
    cLoopCount := cnt;
    cReturnPos := FPos;
    cLoopIndex := 0;
    cReturnLoopIndex := FLoopIndex;
    cReturnARGC := FARGC;
    cLocal := True;
    cFunc := Func;
  end;
  FLoopIndex := 0;
  FArgC := argc;
  FPos := lPos;
  DoOnCommand;
end;

function TScript._BackFromLoop: boolean;
begin
  Result := Length(FCallStack) > 0;
  if Result then
    with FCallStack[Length(FCallStack)-1] do
    begin
      if cReturnPos <> -1 then
      begin
        inc(cLoopIndex);
        if cLoopIndex < cLoopCount then
        begin
          FLoopIndex := cLoopIndex;
          FPos := cStartPos;
          DoOnCommand;
          Exit;
        end
        else
        begin
          if cLocal then
            RollBackMakeVarsLocal;
          if cFunc then
          begin
            PushToStack(FReturnExpression);
            FReturnExpression.Kind := vkNone;
          end;
          FArgC := cReturnARGC;
          FLoopIndex := cReturnLoopIndex;
          FPos := cReturnPos;
        end
      end
      else
        Result := False;
      SetLength(FCallStack, Length(FCallStack)-1);
    end;
end;

// the ERRORNUMBER of any exception
function NumberOfError(E: Exception): Integer;
begin
  Result := PLUGIN_ERROR_UNKNOWN;
  if E is EPlugin then
  begin
    // -1: without a number
    if (EPlugin(E).ErrorNumber <> -1) and (EPlugin(E).ErrorNumber <> PLUGIN_ERROR_NONE) then
      Result := EPlugin(E).ErrorNumber;
  end
  else if E is EAbort then
    Result := SCRIPT_ERROR_ABORT;
end;

procedure TScript.DoExecute;
var
  iCurScript: integer;
  cmdRec: TCmdRec;
begin
  SetLength(FCallStack, Length(FCallStack)+1);
  with FCallStack[Pred(Length(FCallStack))] do
    cReturnPos := -1;
  iCurScript := -1;
  while True do
  try
    cmdRec := PCmdRec(NextCode(sizeof(cmdRec)))^;
    with cmdrec do
    begin
      if (iCurScript <> _S) then
      begin
        iCurScript := _S;
        if FIncludes.Count > iCurScript then
          FErrorFile := FIncludes[iCurScript];
      end;
      FErrorLine := _E;
        case rck of
          rck_RTL_Finito: Break;
          rck_RTL_RETURN: if not _BackFromLoop then Break;
          rck_RTL_RETURNFromLocal: begin RollbackMakeVarsLocal;  if not _BackFromLoop then Break; end;
          rck_RTL_ReturnExpression: begin FReturnExpression := PopVar^; if not _BackFromLoop then Break; end;
          rck_RTL_ReturnExpressionFromLocal: begin RollbackMakeVarsLocal; FReturnExpression := PopVar^; if not _BackFromLoop then Break; end;
         else
           FProcTable[rck];
         end;
   end;
  except
    on E: Exception do
    begin
      // a step the user denied ends the script; ERRORHANDLER cannot catch it
      if (FErrorHandler = -1) or (E is EPermitDenied) or PermitCallDenied then
        raise
      else
      begin
        FErrorNumber := NumberOfError(E);
        FErrorMessage := E.Message;
        FLastErrorLine := FErrorLine;
        FPos := FErrorHandler;
        FErrorHandler := -1;
      end;
    end;
  end;
end;

// big endian: the Count (2, 4, 8 or 10) bytes of Buffer in reverse order
procedure TScript.BECheckWrite(const F: Cardinal; const Buffer; Count: Integer);
begin
  if BEWrite(F, Buffer, Count) <> Cardinal(Count) then
    CheckWriteError(F);
end;

procedure TScript.BECheckRead(const F: Cardinal; var Buffer; Count: Integer);
begin
  if BERead(F, Buffer, Count) <> Cardinal(Count) then
    CheckReadError(F);
end;

function TScript.BEWrite(const F: Cardinal; const Buffer; Count: Integer): cardinal;
var
  b1: packed array[0..9] of char;
begin
  ReverseBytes(Buffer, b1, Count);
  Result := DoWriteFileBuffer(F, b1, Count);
end;

// a short read leaves the missing low bytes 0
function TScript.BERead(const F: Cardinal; var Buffer; Count: Integer): cardinal;
var
  b1: packed array[0..9] of char;
begin
  FillChar(b1, sizeof(b1), 0);
  Result := DoReadFileBuffer(F, b1, Count);
  ReverseBytes(b1, Buffer, Count);
end;


procedure TScript.ExternalProcedure(const ParamCount: integer);
var
  FParams: TPluginVars;
  FFunc: TPluginVar;
begin
  Initialize(FFunc);
  Initialize(FParams);
  PopVars(FParams, ParamCount - 1);
  try
    FFunc := PopVar^;
    try
      DoExternalProc(TextVarValue(FFunc), FParams);
    finally
      ClearVariable(FFunc);
    end;
  finally
    ClearVariables(FParams);
  end;
end;


procedure TScript.LoadFromFile(AName: string);
var
  sl: TStrings;
  Depth: Integer;
begin
  // one question for the options and the run of a script
  Depth := -1;
  if not PermitInCall then
    Depth := PermitCallBegin;
  sl := TStringList.Create;
  try
    sl.Text := ReadScriptFile(AName);
    FScriptFileName := AName;
    Title := ChangeFileExt(ExtractFileName(AName), '');
    // a script text of an AI tool (run_script) has a temp name
    if SameText(Copy(Title, 1, Length(MCP_SCRIPT_PREFIX)), MCP_SCRIPT_PREFIX) then
      FLogName := 'mcp'
    else
      FLogName := Title;
    FScriptText := sl.Text;
    try
      Compile;
    except
      RaiseScriptError;
    end;
  finally
    if Depth >= 0 then
      PermitCallEnd(Depth);
    sl.Free;
  end;
end;

procedure TScript.LoadFromString(const SScript, SName: string);
begin
  FScriptFileName := '';
  Title := SName;
  FLogName := ChangeFileExt(ExtractFileName(SName), '');
  FScriptText := SScript;
  try
    Compile;
  except
    RaiseScriptError;
  end;
end;

procedure TScript.InjectCall(LabelName: string);

  procedure Call;
  var
    Depth: Integer;
  begin
    // nothing is granted to it, whoever is waiting for the script
    Depth := PermitCallBegin(False);
    Inc(FCalls);
    try
      DoInjectCall(LabelName);
    finally
      Dec(FCalls);
      PermitCallEnd(Depth);
    end;
  end;

var
  Depth: Integer;
begin
  if FExecuting > 0 then
    Call
  else
  begin
    // the script has ended, a form of it is still there
    Depth := RunAgainBegin(FActors);
    try
      Call;
    finally
      RunEnd(Depth);
    end;
  end;
end;

procedure TScript.DoInjectCall(const LabelName: string);
var
  i, k: integer;
  i64, iOldErr: int64;
begin
  iOldErr := FErrorHandler;
  FErrorLogged := False;
  FErrorHandler := -1;
  try
    i := FLabelNames.IndexOf(LabelName);
    if i = -1 then
    begin
      FErrorNumber := SCRIPT_ERR_C_LABEL;
      FErrorMessage := Format(STR_SCRIPT_ERR_LABEL, [LabelName]);
      RaiseScriptError;
    end;
    k := FARGC;
    try
      FARGC := 0;
      // call it
      if FScriptOptions.GlobalVars then
      begin
        i64 := FPos;
        try
          FPos := PtrInt(FLabelNames.Objects[i]);
          try
            DoExecute;
          except
            on E: EAbort do
              ;
          else
            raise;
          end;
        finally
          FPos := i64;
        end;
      end
      else
      begin
        i64 := FPos;
        MakeVarsLocal;;
        try
          FPos := PtrInt(FLabelNames.Objects[i]);
          DoExecute;
        finally
          FPos := i64;
          RollbackMakeVarsLocal;
        end;
      end;
    finally
      FReturnExpression.Kind := vkNone;
      FARGC := k;
    end;
  finally
    FErrorHandler := iOldErr;
  end;
end;


procedure TScript.PopVars(var FVars: TPluginVars; const Count: integer);
var
  i: integer;
begin
  ClearVariables(FVars);
  SetLength(FVars, Count);
  if Count > 0 then
    for i := Pred(Count) downto 0 do
      FVars[i] := PopVar^;
end;

function TScript.PopVar: PPluginVar;
begin
  if FStackPointer = 0 then
  begin
    Error(STR_SCRIPT_ERR_STACK_EMPTY, SCRIPT_ERROR_STACK);
    Result := nil;
  end
  else
  begin
    Dec(FStackPointer);
    Result := @FStack[FStackPointer];
  end;
end;

function TScript.PeekVar: PPluginVar;
begin
  if FStackPointer = 0 then
  begin
    Error(STR_SCRIPT_ERR_STACK_EMPTY, SCRIPT_ERROR_STACK);
    Result := nil;
  end
  else
  begin
    Result := @FStack[FStackPointer-1];
  end;
end;

procedure TScript.PushChar(c: Char);
var
  v: TPluginVar;
begin
  ClearVariable(v);
  v.Kind := vkChar;
  v.C_Value := c;
  PushToStack(v);
end;

// a text stays one with a single character too: as CHAR it would count as its code, DEC(5) as 53
procedure TScript.PushText(const s: string);
var
  v: TPluginVar;
begin
  ClearVariable(v);
  with v do
  begin
    _Tag.HasTag := False;
    Kind := vkText;
    T_Value := s;
  end;
  PushToStack(v);
end;

procedure TScript.PokeText(const s: string);
begin
  with PeekVar^ do
  begin
    Kind := vkText;
    T_Value := s;
  end;
end;

procedure TScript.PushOrdinal(const n: int64);
begin
  if Byte(n) = n then
    PushNumber(vkByte)^.B_Value := n
  else if ShortInt(n) = n then
    PushNumber(vkSigByte)^.SB_Value := n
  else if Word(n) = n then
    PushNumber(vkWord)^.W_Value := n
  else if SmallInt(n) = n then
    PushNumber(vkSigWord)^.SW_Value := n
  else if LongWord(n) = n then
    PushNumber(vkLongWord)^.L_Value := n
  else if LongInt(n) = n then
    PushNumber(vkSigLongWord)^.SL_Value := n
  else
    PushNumber(vkSigQWord)^.SQ_Value := n;
end;

procedure TScript.PushQWord(const n: QWord);
begin
  PushNumber(vkQWord)^.Q_Value := n;
end;

// the result of a calculation with a QWORD: a QWORD, or a signed type below 0
procedure TScript.PushInt(const n: TScriptInt);
begin
  if n.Neg then
    PushOrdinal(Int64(IntBits(n)))
  else
    PushQWord(n.Mag);
end;

function TScript.IsQWordOp(const V1, V2: TPluginVar): Boolean;
begin
  Result := IsOrdinalVar(V1) and IsOrdinalVar(V2) and
    ((V1.Kind = vkQWord) or (V2.Kind = vkQWord));
end;

procedure TScript.PushTaggedOrdinal(const n: int64; const p, l: int64);
begin
  PushOrdinal(n);
  with FStack[FStackPointer - 1]._Tag do
  begin
    HasTag := True;
    Pos := p;
    Len := l;
  end;
end;


procedure TScript.PushFloat(const f: TFloat80);
begin
  // f may be the one that was there: PushNumber leaves the value
  PushNumber(vkExtended)^.FE_Value := f;
end;


procedure TScript.DoSetVar(const Kind: Integer;
  const Value: TPluginVar);
begin
  FLastAssignment := Value;
  if Kind > fk_Last then
    DoExternalSetVar(Kind - 1 - fk_Last, Value)
  else
    case Kind of
      fkNumbers_Radix: FNumberBase := OrdinalVarValue(Value);
      fkNumbers_Prefix: FNumberPrefix := TextVarValue(Value);
      fkNumbers_Suffix: FNumberSuffix := TextVarValue(Value);
    else
      ReadOnlyVarError(_KNOWN_FUNCTIONS[Kind]);
    end;
end;

function TScript.TypeCast(const VIn: TPluginVar; const NewKind: TPluginVarKind):
  TPluginVar;

  function IsRadixText(const S: string): Boolean;
  begin
    Result := not (S[Length(S)] in ['0'..'9']) or (Copy(UpperCase(S), 1, 2) = '0X');
  end;

  function FloatAsOrdinal(const F: TFloat80): Int64;
  begin
    if NewKind = vkQWord then
      Result := Int64(F80TruncToQWord(F))
    else
      Result := F80Trunc(F);
  end;

  function VarAsOrdinal: int64;
  begin
    with VIn do
      case Kind of
        vkText:
          try
            // above the largest Int64
            if (NewKind = vkQWord) and (T_Value <> '') and (T_Value[1] in ['0'..'9']) and
              not IsRadixText(T_Value) then
              Result := Int64(StrToQWord(T_Value))
            else
              Result := CheckRadixToInt64(T_Value)
          except
            Result := 0;
            TypeMismatchError;
          end;
        vkChar: Result := Ord(C_Value);
        vkByte: Result := B_Value;
        vkWord: Result := W_Value;
        vkLongWord: Result := L_Value;
        vkSigQWord: Result := SQ_Value;
        vkQWord: Result := Int64(Q_Value);
        vkSigByte: Result := SB_Value;
        vkSigWord: Result := SW_Value;
        vkSigLongWord: Result := SL_Value;
        vkSingle:
          try
            Result := FloatAsOrdinal(FS_Value);
          except
            Result := 0;
            TypeMismatchError;
          end;
        vkDouble:
          try
            Result := FloatAsOrdinal(FD_Value);
          except
            Result := 0;
            TypeMismatchError;
          end;
        vkExtended:
          try
            Result := FloatAsOrdinal(FE_Value);
          except
            Result := 0;
            TypeMismatchError;
          end;
      else
        TypeMismatchError;
        Result := 0;
      end;
  end;

  function VarAsFloat: TFloat80;
  begin
    with VIn do
      case Kind of
        vkText:
          try
            Result := ExprStrToFloat(T_Value)
          except
            Result := 0;
            TypeMismatchError;
          end;
        vkChar: Result := Ord(C_Value);
        vkByte: Result := B_Value;
        vkWord: Result := W_Value;
        vkLongWord: Result := L_Value;
        vkSigQWord: Result := SQ_Value;
        vkQWord: Result := F80FromQWord(Q_Value);
        vkSigByte: Result := SB_Value;
        vkSigWord: Result := SW_Value;
        vkSigLongWord: Result := SL_Value;
        vkSingle: Result := FS_Value;
        vkDouble: Result := FD_Value;
        vkExtended: Result := FE_Value;
      else
        TypeMismatchError;
        Result := 0;
      end;
  end;

var
  i64: int64;
  e: TFloat80;
begin
  Initialize(Result);
  if VIn.Kind <> NewKind then
  begin
    Result._Tag := VIn._Tag;
    case NewKind of
      vkText: Result.T_Value := Var2Text(VIn);
      vkChar:
        case VIn.Kind of
          vkNone: Result.C_Value := #0;
          vkText:
            begin
              if (VIn.T_Value = '') then
                Error(STR_SCRIPT_ERR_CASTEMPTYTEXT, SCRIPT_ERROR_TEXTEMPTY)
              else
                Result.C_Value := VIn.T_Value[1];
            end;
        else
          i64 := VarAsOrdinal;
          Result.C_Value := Char(i64);
        end;
      vkSingle,
        vkDouble,
        vkExtended:
        begin
          e := VarAsFloat;
          case NewKind of
            vkSingle: Result.FS_Value := F80ToSingle(e);
            vkDouble: Result.FD_Value := F80ToDouble(e);
            vkExtended: Result.FE_Value := e;
          end;
        end;
    else
      i64 := VarAsOrdinal;
      case NewKind of
        vkByte: Result.B_Value := i64;
        vkWord: Result.W_Value := i64;
        vkLongWord: Result.L_Value := i64;
        vkSigQWord: Result.SQ_Value := i64;
        vkQWord: Result.Q_Value := i64;
        vkSigByte: Result.SB_Value := i64;
        vkSigWord: Result.SW_Value := i64;
        vkSigLongWord: Result.SL_Value := i64;
      end;
    end;
    Result.Kind := NewKind;
  end
  else
    Result := VIn;
end;

function TScript.ReadFileBufferText(const F: Integer; var SBuffer: string;
  const ISize: Integer): Cardinal;
const
  READ_BLOCK = 1 shl 20;
var
  Block: Integer;
  Done: Cardinal;
  c: char;
  Fi: POpenPluginFile;
begin
  if ISize <> -1 then
  begin
    if ISize < 0 then
    begin
      CheckReadError(F);
      Exit(0);
    end;
    { in blocks: the script may ask for far more than the file has }
    SBuffer := '';
    Result := 0;
    repeat
      Block := Min(ISize - Integer(Result), READ_BLOCK);
      SetLength(SBuffer, Integer(Result) + Block);
      if Block > 0 then
        Done := DoReadFileBuffer(F, SBuffer[Result + 1], Block)
      else
        Done := 0;
      Inc(Result, Done);
    until (Done < Block) or (Block = 0);
    SetLength(SBuffer, Result);
  end
  else
  begin
    Fi := DoGetOpenFile(F);
    SBuffer := '';
    if fi.__IsSpec then
    begin
      if not Assigned(OnReadFile) then
        UnAssignedHandler('OnReadFile')
      else
        while True do
        begin
          OnReadFile(self, fi.__Handle, c, sizeof(c), Result);
          if (Result <> sizeof(c)) or (c = #0) then
            Break;
          SBuffer := SBuffer + c;
        end;
      Result := Length(SBuffer);
    end
    else
    begin
      // a read error is a script error, not the end of the text
      repeat
        Result := fi.__Stream.Read(c, sizeof(c));
        if (Result = sizeof(c)) and (c <> #0) then
          SBuffer := SBuffer + c
        else
          Break;
      until False;
      Result := Length(SBuffer);
    end;
  end;
end;

function TScript.PopFile: Int64;
begin
  with PopVar^ do
    case Kind of
      vkFile: Result := F_Value;
    else
      TypeMismatchError;
      Result := 0;
    end;
end;

function TScript.PopCount: Integer;
begin
  Result := CountVarValue(PopVar^);
end;

function TScript.PopOrdinal: Int64;
begin
  with PopVar^ do
    case Kind of
      vkChar: Result := Ord(C_Value);
      vkByte: Result := B_Value;
      vkWord: Result := W_Value;
      vkLongWord: Result := L_Value;
      vkSigQWord: Result := SQ_Value;
      vkQWord: Result := Int64(Q_Value);
      vkNone: Result := 0;
      vkSigByte: Result := SB_Value;
      vkSigWord: Result := SW_Value;
      vkSigLongWord: Result := SL_Value;
    else
      TypeMismatchError;
      Result := 0;
    end;
end;

function TScript.PopFloat: TFloat80;
begin
  with PopVar^ do
    case Kind of
      vkChar: Result := Ord(C_Value);
      vkByte: Result := B_Value;
      vkWord: Result := W_Value;
      vkLongWord: Result := L_Value;
      vkSigQWord: Result := SQ_Value;
      vkQWord: Result := F80FromQWord(Q_Value);
      vkNone: Result := 0;
      vkSigByte: Result := SB_Value;
      vkSigWord: Result := SW_Value;
      vkSigLongWord: Result := SL_Value;
      vkSingle: Result := FS_Value;
      vkDouble: Result := FD_Value;
      vkExtended: Result := FE_Value;
    else
      TypeMismatchError;
      Result := 0;
    end;
end;

function TScript.PeekOrdinal: Int64;
begin
  with PeekVar^ do
    case Kind of
      vkChar: Result := Ord(C_Value);
      vkByte: Result := B_Value;
      vkWord: Result := W_Value;
      vkLongWord: Result := L_Value;
      vkSigQWord: Result := SQ_Value;
      vkQWord: Result := Int64(Q_Value);
      vkNone: Result := 0;
      vkSigByte: Result := SB_Value;
      vkSigWord: Result := SW_Value;
      vkSigLongWord: Result := SL_Value;
    else
      TypeMismatchError;
      Result := 0;
    end;
end;


function TScript.PopText: string;
begin
  with PopVar^ do
    case Kind of
      vkText: Result := T_Value;
      vkChar: Result := C_Value;
      vkNone: Result := '';
    else
      TypeMismatchError;
      Result := '';
    end;
end;


function TScript.ReadFileBufferTextLine(const F: Integer;
  var SBuffer: string; const WhiteSpacesBreak: boolean): Cardinal;
var
  c, c1: char;
  FH: POpenPluginFile;
  cPos: Int64;
  lb: TSysCharSet;
begin
  FH := DoGetOpenFile(F);
  SBuffer := '';
  if WhiteSpacesBreak then
    lb := [#0..#31]
  else
    lb := [#0, #10, #13];
  with FH^ do
    if __IsSpec then
    begin
      if not Assigned(OnReadFile) then
        UnAssignedHandler('OnReadFile')
      else
        while True do
        begin
          OnReadFile(self, __Handle, c, sizeof(c), Result);
          if (Result <> sizeof(c)) or (c in lb) then
          begin
            if (Result = sizeof(c)) and (c in [#10, #13]) then
            begin
              cPos := DoSeekFile(F, 0, FILE_CURRENT);
              OnReadFile(self, __Handle, c1, sizeof(c1), Result);
              if not ((Result = sizeof(c1)) and (c1 in [#10, #13]) and (c1 <> c))
                then
                DoSeekFile(F, cPos, FILE_BEGIN);
            end;
            Break;
          end;
          SBuffer := SBuffer + c;
        end;
      Result := Length(SBuffer);
    end
    else
    begin
      repeat
        Result := __Stream.Read(c, sizeof(c));
        if (Result = sizeof(c)) and (not (c in lb)) then
          sBuffer := sBuffer + c
        else
          Break;
      until False;
      if (c in [#10, #13]) and (Result = sizeof(c)) then
      begin
        // check if the next char is the other crlf char
        cPos := DoSeekFile(F, 0, FILE_CURRENT);
        Result := __Stream.Read(c1, sizeof(c1));
        if not ((Result = sizeof(c1)) and (c1 in [#10, #13])
          and (c1 <> c)) then
          DoSeekFile(F, cPos, FILE_BEGIN);
      end;
      Result := Length(SBuffer);
    end;
end;

procedure TScript.DoOnCommand;
begin
  if IsEscOrMenuPressed then
    Abort;
end;

procedure TScript.PushToStack(const v: TPluginVar);
begin
  if FStackPointer > High(FStack) then
    Error(STR_SCRIPT_ERR_STACK_FULL, SCRIPT_ERROR_STACK);
  CopyVar(FStack[FStackPointer], v);
  Inc(FStackPointer)
end;

// a new place on top of the stack for a number: no text, no tag
function TScript.PushNumber(AKind: TPluginVarKind): PPluginVar;
begin
  if FStackPointer > High(FStack) then
    Error(STR_SCRIPT_ERR_STACK_FULL, SCRIPT_ERROR_STACK);
  Result := @FStack[FStackPointer];
  if Pointer(Result^.T_Value) <> nil then
    Result^.T_Value := '';
  Result^._Tag.HasTag := False;
  Result^.Kind := AKind;
  Inc(FStackPointer);
end;

procedure TScript.PokeToStack(const v: TPluginVar);
var
  t: TPluginVarTag;
begin
  with PeekVar^ do
  begin
    t := _Tag;
    PeekVar^ := v;
    _Tag := t;
  end;
end;

procedure TScript.RaiseEPlugin(E: EPlugin);
begin
  FErrorNumber := NumberOfError(E);
  FErrorLogged := LogKnows(E);
  if E.ErrorLine <> -1 then
    FErrorLine := E.ErrorLine;
  FErrorMessage := E.Message;
  RaiseScriptError;
end;

procedure TScript.RaiseCompileTimeError(E: Exception);
begin
  FErrorLogged := LogKnows(E);
  FErrorNumber := PLUGIN_ERROR_UNKNOWN;
  FErrorMessage := E.Message;
  RaiseScriptError;
end;

procedure TScript.RaiseRunTimeError(E: Exception);
begin
  FErrorLogged := LogKnows(E);
  FErrorNumber := PLUGIN_ERROR_UNKNOWN;
  FErrorMessage := E.Message;
  RaiseScriptError;
end;

procedure TScript.RaiseEScript(const Msg: string; const ErrNum: integer);
begin
  raise EScript.Create_Error(Msg, ErrNum, FErrorLine);
end;

procedure TScript.UnknownLabel(const ALabel: string);
begin
  RaiseEScript(Format(STR_SCRIPT_ERR_LABEL, [ALabel]),
    SCRIPT_ERR_C_LABEL);
end;

procedure TScript.ExpressionSyntaxError;
begin
  RaiseEScript(STR_SCRIPT_ERR_EXPRSYNTAX, SCRIPT_ERR_C_SYNTAX);
end;

procedure TScript.SetTitle(const Value: string);
var
  s: string;
begin
  s := Value;
  while (Copy(s, 1, 1) = '"') or (Copy(s, 1, 1) = '''') do
    Delete(s, 1, 1);
  while (Copy(s, Length(s), 1) = '"') or
    (Copy(s, Length(s), 1) = '''') do
    Delete(s, Length(s), 1);
  FScriptOptions.Title := s;
end;

const
  // instead of the path delimiter, cannot be in a file name
  AREA_DELIM = '|';
  // for all script texts of AI tools (run_script), they have no name
  AREA_AI = AREA_DELIM + 'run_script';

function ScriptSettingsArea(const FileName: string): string;
begin
  Result := FullScriptPath(FileName);
  if SameText(Copy(ExtractFileName(Result), 1, Length(MCP_SCRIPT_PREFIX)), MCP_SCRIPT_PREFIX) then
    Exit(AREA_AI);
  if IsFileInFolder(Result, ScriptsFolder) then
    Result := Copy(Result, Length(FullScriptPath(ScriptsFolder)) + 1, MaxInt);
  // the delimiter would make a section below the area of another script
  Result := StringReplace(ChangeFileExt(Result, ''), PathDelim, AREA_DELIM, [rfReplaceAll]);
end;

function TScript.SettingsArea: string;
begin
  if FScriptFileName <> '' then
    Result := ScriptSettingsArea(FScriptFileName)
  else
    Result := AREA_DELIM + Title;
end;

function Unquoted(const S: string): string;
begin
  Result := Trim(S);
  if (Length(Result) > 1) and (Result[1] in ['"', '''']) and (Result[1] = Result[Length(Result)]) then
    Result := Copy(Result, 2, Length(Result) - 2);
end;

function OptionText(const S: string): string;
begin
  Result := Trim(S);
  while (Result <> '') and (Result[1] in ['"', '''']) do
    Delete(Result, 1, 1);
  while (Result <> '') and (Result[Length(Result)] in ['"', '''']) do
    Delete(Result, Length(Result), 1);
  Result := Trim(Result);
end;

procedure SetScriptEvents(Script: TScript);
begin
  if Assigned(_SetScriptEvents) then
    _SetScriptEvents(Script);
end;




var
  _Last_Options: TScriptOptions;
  _Last_OptionsName: string = '';
  _Last_OptionsTime: QWord = 0;

function ScriptGetOptions(const SName: string; var ErrorMsg: string): TScriptOptions;
var
  scr: TScript;
begin
  ErrorMsg := '';
  if (not SameFileName(SName, _Last_OptionsName)) or
    ((GetTickCount64 - _Last_OptionsTime) > 1000) then
  begin
    try
      scr := TScript.Create;
      try
        SetScriptEvents(scr);
        scr.LoadFromFile(SName);
        _Last_Options := scr.FScriptOptions;
      finally
        scr.Free;
      end;
    except
      on E: Exception do
      begin
        ErrorMsg := E.Message;
        _Last_Options := Default(TScriptOptions);
        _Last_Options.Undo := True;
        _Last_Options.Title := ChangeFileExt(ExtractFileName(SName), '');
        _Last_Options.Target := SCRIPT_TYPE_UNKNOWN;
      end;
    end;
  end;
  _Last_OptionsTime := GetTickCount64;
  _Last_OptionsName := SName;
  Result := _Last_Options;
end;

procedure TScript.AddVarName(const sVar, Scope: string; const vk: TPluginVarKind;
  const StructIndex: integer);
var
  i: integer;
  w: word;
begin
{$IF sizeof(vk) > 1}
  {$error sizeof(vk) is greater than 1}
{$IFEND}
  i := (Byte(vk) and VAR_DATA_VKMASK);
  w := (StructIndex+1);
  i := i or ((w shl VAR_DATA_STRUCTSHIFT) and VAR_DATA_STRUCTMASK);
  FVarNames.AddObject(Scope+sVar, Pointer(i));
end;

function TScript.FindVarName(const sVar, Scope: string; ScopeOnly: boolean = False): integer;
begin
  if Pos('~', sVar) > 0 then
    Result := -1
  else
  begin
    Result := FVarNames.IndexOf(Scope+sVar);
    if (Result = -1) and (not ScopeOnly) and (Scope <> '') then
      Result := FVarNames.IndexOf(sVar);
  end;
end;

function TScript.FindVarNameAndUse(const sVar, Scope: string; ScopeOnly: boolean = False): integer;
var
  i: integer;
begin
  Result := FindVarName(sVar, Scope, ScopeOnly);
  if Result > -1 then
  begin
    i := PtrInt(FVarNames.Objects[Result]);
    i := i or VAR_DATA_USED;
    FVarNames.Objects[Result] := Pointer(i);
  end;
end;

function TScript.GetVarKind(const Index: integer): TPluginVarKind;
begin
  Result := TPluginVarKind((PtrInt(FVarNames.Objects[Index])) and VAR_DATA_VKMASK);
end;

function TScript.GetVarStructIndex(const Index: integer): integer;
begin
  Result := ((PtrInt(FVarNames.Objects[Index])) and VAR_DATA_STRUCTMASK) shr VAR_DATA_STRUCTSHIFT;
  Result := Result-1;
end;

function TScript.GetVarKindAndMarkAsUsed(
  const Index: integer): TPluginVarKind;
var
  i: integer;
begin
  i := PtrInt(FVarNames.Objects[Index]);
  i := i or VAR_DATA_USED;
  FVarNames.Objects[index] := Pointer(i);
  Result := TPluginVarKind(i and VAR_DATA_VKMASK);
end;

procedure TScript.ResetOptions;
begin
  Finalize(FScriptOptions);
  FillChar(FScriptOptions, sizeof(FScriptOptions), 0);
  FScriptOptions.Target := SCRIPT_TYPE_UNKNOWN;
  FScriptOptions.Undo := True;
end;


// func procs
procedure TScript.RTFuncFunc_FileReadLE_P2;
begin
  with RefVarValue(PopVar^)^ do
    case Kind of
      vkChar: PushOrdinal(DoReadFileBuffer(PopFile, C_Value, sizeof(C_Value)));
      vkByte: PushOrdinal(DoReadFileBuffer(PopFile, B_Value, sizeof(B_Value)));
      vkWord: PushOrdinal(DoReadFileBuffer(PopFile, W_Value, sizeof(W_Value)));
      vkLongWord: PushOrdinal(DoReadFileBuffer(PopFile, L_Value, sizeof(L_Value)));
      vkSigQWord: PushOrdinal(DoReadFileBuffer(PopFile, SQ_Value, sizeof(SQ_Value)));
      vkQWord: PushOrdinal(DoReadFileBuffer(PopFile, Q_Value, sizeof(Q_Value)));
      vkSigByte: PushOrdinal(DoReadFileBuffer(PopFile, SB_Value, sizeof(SB_Value)));
      vkSigWord: PushOrdinal(DoReadFileBuffer(PopFile, SW_Value, sizeof(SW_Value)));
      vkSigLongWord: PushOrdinal(DoReadFileBuffer(PopFile, SL_Value, sizeof(SL_Value)));
      vkText: PushOrdinal(ReadFileBufferText(PopFile, T_Value, -1));
      vkNone: begin PopVar; PushOrdinal(0); end;
      vkSingle: PushOrdinal(DoReadFileBuffer(PopFile, FS_Value, sizeof(FS_Value)));
      vkDouble: PushOrdinal(DoReadFileBuffer(PopFile, FD_Value, sizeof(FD_Value)));
      vkExtended: PushOrdinal(DoReadFileBuffer(PopFile, FE_Value, sizeof(FE_Value)));
    else
      TypeMismatchError
    end;
end;

procedure TScript.RTFuncFunc_FileReadLE_P3;
var
  fp_ct: integer;
begin
  fp_ct := PopCount;
  with RefVarValue(PopVar^)^ do
    case Kind of
      vkChar: PushOrdinal(MaxRead(PopFile, C_Value, fp_ct, sizeof(C_Value)));
      vkByte: PushOrdinal(MaxRead(PopFile, B_Value, fp_ct, sizeof(B_Value)));
      vkWord: PushOrdinal(MaxRead(PopFile, W_Value, fp_ct, sizeof(W_Value)));
      vkLongWord: PushOrdinal(MaxRead(PopFile, L_Value, fp_ct, sizeof(L_Value)));
      vkSigQWord: PushOrdinal(MaxRead(PopFile, SQ_Value, fp_ct, sizeof(SQ_Value)));
      vkQWord: PushOrdinal(MaxRead(PopFile, Q_Value, fp_ct, sizeof(Q_Value)));
      vkSigByte: PushOrdinal(MaxRead(PopFile, SB_Value, fp_ct, sizeof(SB_Value)));
      vkSigWord: PushOrdinal(MaxRead(PopFile, SW_Value, fp_ct, sizeof(SW_Value)));
      vkSigLongWord: PushOrdinal(MaxRead(PopFile, SL_Value, fp_ct, sizeof(SL_Value)));
      vkText: PushOrdinal(ReadFileBufferText(PopFile, T_Value, fp_ct));
      vkSingle: PushOrdinal(MaxRead(PopFile, FS_Value, fp_ct, sizeof(FS_Value)));
      vkDouble: PushOrdinal(MaxRead(PopFile, FD_Value, fp_ct, sizeof(FD_Value)));
      vkExtended: PushOrdinal(MaxRead(PopFile, FE_Value, fp_ct, sizeof(FE_Value)));
    else
      TypeMismatchError
    end;
end;

procedure TScript.RTFuncFunc_FileReadLE_P2_Tag;
var
  fp_i64: int64;
begin
  with RefVarValue(PopVar^)^ do
  begin
    fp_i64 := PopFile;
    _Tag.HasTag := True;
    _Tag.Pos := DoSeekFile(fp_i64, 0, FILE_CURRENT);
    case Kind of
      vkChar: _Tag.Len := DoReadFileBuffer(fp_i64, C_Value, sizeof(C_Value));
      vkByte: _Tag.Len := DoReadFileBuffer(fp_i64, B_Value, sizeof(B_Value));
      vkWord: _Tag.Len := DoReadFileBuffer(fp_i64, W_Value, sizeof(W_Value));
      vkLongWord: _Tag.Len := DoReadFileBuffer(fp_i64, L_Value, sizeof(L_Value));
      vkSigQWord: _Tag.Len := DoReadFileBuffer(fp_i64, SQ_Value, sizeof(SQ_Value));
      vkQWord: _Tag.Len := DoReadFileBuffer(fp_i64, Q_Value, sizeof(Q_Value));
      vkSigByte: _Tag.Len := DoReadFileBuffer(fp_i64, SB_Value, sizeof(SB_Value));
      vkSigWord: _Tag.Len := DoReadFileBuffer(fp_i64, SW_Value, sizeof(SW_Value));
      vkSigLongWord: _Tag.Len := DoReadFileBuffer(fp_i64, SL_Value, sizeof(SL_Value));
      vkSingle: _Tag.Len := DoReadFileBuffer(fp_i64, FS_Value, sizeof(FS_Value));
      vkDouble: _Tag.Len := DoReadFileBuffer(fp_i64, FD_Value, sizeof(FD_Value));
      vkExtended: _Tag.Len := DoReadFileBuffer(fp_i64, FE_Value, sizeof(FE_Value));
      vkText: _Tag.Len := (ReadFileBufferText(fp_i64, T_Value, -1));
      vkNone: _Tag.Len := 0;
    else
      TypeMismatchError;
    end;
    PushTaggedOrdinal(_Tag.Len, _Tag.Pos, _Tag.Len);
  end;
end;

procedure TScript.RTFuncFunc_FileReadBE_Tag;
var
  fp_i64: int64;
begin
  with RefVarValue(PopVar^)^ do
  begin
    fp_i64 := PopFile;
    _Tag.HasTag := True;
    _Tag.Pos := DoSeekFile(fp_i64, 0, FILE_CURRENT);
    case Kind of
      vkChar: _Tag.Len := (DoReadFileBuffer(fp_i64, C_Value, sizeof(C_Value)));
      vkByte: _Tag.Len := (DoReadFileBuffer(fp_i64, B_Value, sizeof(B_Value)));
      vkWord: _Tag.Len := (BERead(fp_i64, W_Value, 2));
      vkLongWord: _Tag.Len := (BERead(fp_i64, L_Value, 4));
      vkSigQWord: _Tag.Len := (BERead(fp_i64, SQ_Value, 8));
      vkQWord: _Tag.Len := (BERead(fp_i64, Q_Value, 8));
      vkSigByte: _Tag.Len := (DoReadFileBuffer(fp_i64, SB_Value, sizeof(SB_Value)));
      vkSigWord: _Tag.Len := (BERead(fp_i64, SW_Value, 2));
      vkSigLongWord: _Tag.Len := (BERead(fp_i64, SL_Value, 4));
      vkSingle: _Tag.Len := (BERead(fp_i64, FS_Value, 4));
      vkDouble: _Tag.Len := (BERead(fp_i64, FD_Value, 8));
      vkExtended: _Tag.Len := (BERead(fp_i64, FE_Value, 10));
      vkText: _Tag.Len := (ReadFileBufferText(fp_i64, T_Value, -1));
      vkNone: _Tag.Len := (0);
    else
      TypeMismatchError
    end;
    PushTaggedOrdinal(_Tag.Len, _Tag.Pos, _Tag.Len);
  end;
end;


procedure TScript.RTFuncFunc_FileReadLE_P3_Tag;
var
  fp_i64: int64;
  fp_ct: integer;
begin
  fp_ct := PopCount;
  with RefVarValue(PopVar^)^ do
  begin
    _Tag.HasTag := True;
    fp_i64 := PopFile;
    _Tag.Pos := DoSeekFile(fp_i64, 0, FILE_CURRENT);
    case Kind of
      vkChar: _Tag.Len := (MaxRead(fp_i64, C_Value, fp_ct, sizeof(C_Value)));
      vkByte: _Tag.Len := (MaxRead(fp_i64, B_Value, fp_ct, sizeof(B_Value)));
      vkWord: _Tag.Len := (MaxRead(fp_i64, W_Value, fp_ct, sizeof(W_Value)));
      vkLongWord: _Tag.Len := (MaxRead(fp_i64, L_Value, fp_ct, sizeof(L_Value)));
      vkSigQWord: _Tag.Len := (MaxRead(fp_i64, SQ_Value, fp_ct, sizeof(SQ_Value)));
      vkQWord: _Tag.Len := (MaxRead(fp_i64, Q_Value, fp_ct, sizeof(Q_Value)));
      vkSigByte: _Tag.Len := (MaxRead(fp_i64, SB_Value, fp_ct, sizeof(SB_Value)));
      vkSigWord: _Tag.Len := (MaxRead(fp_i64, SW_Value, fp_ct, sizeof(SW_Value)));
      vkSigLongWord: _Tag.Len := (MaxRead(fp_i64, SL_Value, fp_ct, sizeof(SL_Value)));
      vkText: _Tag.Len := (ReadFileBufferText(fp_i64, T_Value, fp_ct));
      vkSingle: _Tag.Len := (MaxRead(fp_i64, FS_Value, fp_ct, sizeof(FS_Value)));
      vkDouble: _Tag.Len := (MaxRead(fp_i64, FD_Value, fp_ct, sizeof(FD_Value)));
      vkExtended: _Tag.Len := (MaxRead(fp_i64, FE_Value, fp_ct, sizeof(FE_Value)));
      vkNone: _Tag.Len := 0;
    else
      TypeMismatchError;
    end;
    PushTaggedOrdinal(_Tag.Len, _Tag.Pos, _Tag.Len);
  end;
end;
procedure TScript.RTFuncFunc_FilePos_Tag;
var
  fp_i64: int64;
begin
  fp_i64 := DoSeekFile(PopFile, 0, FILE_CURRENT);
  PushTaggedOrdinal(fp_i64, fp_i64, 0);
end;

procedure TScript.RTFuncFunc_TextCopy_P2;
var
  fp_i: integer;
begin
  fp_i := PopCount;
  PushText(Copy(PopText, fp_i, MaxInt));
end;

procedure TScript.RTFuncFunc_TextC;
var
  fp_i: integer;
begin
  with PeekVar^ do
    case Kind of
      vkText:
      if Length(T_Value) > 0 then
        for fp_i := 1 to Length(T_Value) do
          if T_Value[fp_i] = #0 then
          begin
            SetLength(T_Value, fp_i-1);
            Break;
          end;
      vkChar:
      begin
        if C_Value = #0 then
          T_Value := ''
        else
          T_Value := C_Value;
        Kind := vkText;
      end
    else
      TypeMismatchError;
    end;
end;

procedure TScript.RTFuncFunc_FileGetHandle;
begin
  with PeekVar^ do
    case Kind of
      vkFile:
      begin
        L_Value := DoGetFileHandle(F_Value);
        Kind := vkLongWord;
      end;
    else
      TypeMismatchError;
    end;
end;

procedure TScript.RTFuncFunc_TextCopy_P3;
var
  fp_i, fp_ct: integer;
begin
  fp_i := PopCount;
  fp_ct := PopCount;
  PushText(Copy(PopText,fp_ct, fp_i));
end;

procedure TScript.RTFuncFunc_TextCut_P2;
var
  fp_i: integer;
  p: PPluginVar;
begin
  fp_i := PopCount;
  p := RefVarValue(PopVar^);
  if p^.Kind <> vkText then
    TypeMismatchError;
  PushText(Copy(p^.T_Value, fp_i, MaxInt));
  Delete(p^.T_Value, fp_i, MaxInt);
end;

procedure TScript.RTFuncFunc_TextCut_P3;
var
  fp_i, fp_ct: integer;
  p: PPluginVar;
begin
  fp_ct := PopCount;
  fp_i := PopCount;
  p := RefVarValue(PopVar^);
  if p^.Kind <> vkText then
    TypeMismatchError;
  PushText(Copy(p^.T_Value, fp_i, fp_ct));
  Delete(p^.T_Value, fp_i, fp_ct);
end;

// a half byte at the end is an error, not dropped
function HexToBytes(const Hex: string; SwapNibbles: Boolean): string;
begin
  if HasHalfByte(Hex) then
    raise EConvertError.Create(STR_SCRIPT_ERR_HALF_BYTE);
  Result := '';
  StrHex2Bin(Hex, Result, SwapNibbles);
end;

procedure TScript.RTFuncFunc_Hex2Bin_P2;
var
  fp_i64: int64;
  fp_v: TPluginVar;
begin
  with fp_v do
  begin
    _Tag.HasTag := False;
    Kind := vkText;
    fp_i64 := PopOrdinal;
    T_Value := HexToBytes(PopText, fp_i64 <> 0);
  end;
  PushToStack(fp_V);
end;

procedure TScript.RTFuncFunc_Bin2Hex_P2;
var
  fp_i64: int64;
begin
  fp_i64 := PopOrdinal;
  PushText(StrBin2Hex(PopText, fp_i64 <> 0))
end;


procedure TScript.RTFunc_PushVarScriptPos;
begin
  PushTaggedOrdinal(FPos, FPos, 0);
end;

procedure TScript.RTFunc_PushVarScriptLine;
begin
  PushOrdinal(FErrorLine);
end;

procedure TScript.RTFuncFunc_FILEEXISTS;
begin
  if GateFileExists(PopText) then
    PushOrdinal(1)
  else
    PushOrdinal(0);
end;

procedure TScript.RTFuncFunc_TEXTLEN;
begin
  PushOrdinal(Length(PopText));
end;

procedure TScript.RTFuncFunc_TextPos;
var
  fp_s: string;
begin
  fp_s := PopText;
  PushOrdinal(Pos(PopText, fp_s));
end;


// without $ or 0x
function HexDigits(const S: string): string;
begin
  Result := UpperCase(S);
  if Copy(Result, 1, 1) = '$' then
    Delete(Result, 1, 1)
  else if Copy(Result, 1, 2) = '0X' then
    Delete(Result, 1, 2);
end;

// whether HEX2NUM can convert it
procedure TScript.RTFuncFunc_ISHEX;
var
  fp_s: string;
  c: Char;
  n: Int64;
begin
  fp_s := HexDigits(PopText);
  for c in fp_s do
    if not (c in ['A'..'F', '0'..'9']) then
    begin
      PushOrdinal(0);
      Exit;
    end;
  // more than 64 bit are none
  PushOrdinal(Ord((fp_s <> '') and TryStrToInt64('$' + fp_s, n)));
end;

procedure TScript.RTFuncFunc_HEX2NUM;
begin
  PushOrdinal(StrToInt64('$' + HexDigits(PopText)));
end;

procedure TScript.RTFuncFunc_EXTRACTNAME;
begin
  PushText(ExtractFileName(PopText));
end;

procedure TScript.RTFuncFunc_EXTRACTPATH;
begin
  PushText(ExtractFilePath(PopText));
end;

// the box of MSGBOX in both forms; batch mode and AI scripts only log it
function TScript.ShowMsgBox(const AText, ACaption: string; AFlags: Integer): Integer;
begin
  if (DEF_BATCHLOG <> '') or (SCRIPT_LOG <> '') then
    Result := BatchMessageBox(AText, AFlags)
  else
    // the owner by the rule of the dialogs, never a window of another program
    Result := MessageBoxW(DialogOwner, PWideChar(UnicodeString(AText)),
      PWideChar(UnicodeString(ACaption)), AFlags);
  DoProcessMessages;
end;

// the number of the window that the command has opened or switched to, 0: none
procedure TScript.RTFuncFunc_Extern_VP;
var
  Params: TPluginVars;
begin
  PopVars(Params, ReadInt);
  DoExternalProc(TextVarValue(Params[0]), Copy(Params, 1, MaxInt));
  PushOrdinal(CommandWindow);
end;

procedure TScript.RTFuncFunc_MsgBox_VP;
var
  Params: TPluginVars;
  sDef: string;
  i: integer;
begin
  PopVars(Params, ReadInt);
  begin
    if Length(Params) = 3 then
      SDef := TextVarValue(Params[2])
    else
      SDef := STR_CAPTION;
    if Length(Params) > 1 then
      i := OrdinalVarValue(Params[1])
    else
      i := 0;
    PushOrdinal(ShowMsgBox(TextVarValue(Params[0]), SDef, i));
  end;
end;

procedure TScript.RTFuncFunc_NONE;
begin
  PokeToStack(TypeCast(PeekVar^, vkNone));
end;

procedure TScript.RTFuncFunc_TEXT;
begin
  PokeToStack(TypeCast(PeekVar^, vkTEXT));
end;

procedure TScript.RTFuncFunc_CHAR;
begin
  PokeToStack(TypeCast(PeekVar^, vkChar));
end;

procedure TScript.RTFuncFunc_BYTE;
begin
  PokeToStack(TypeCast(PeekVar^, vkByte));
end;

procedure TScript.RTFuncFunc_WORD;
begin
  PokeToStack(TypeCast(PeekVar^, vkWord));
end;

procedure TScript.RTFuncFunc_LongWORD;
begin
  PokeToStack(TypeCast(PeekVar^, vkLongWord));
end;

procedure TScript.RTFuncFunc_SigQWORD;
begin
  PokeToStack(TypeCast(PeekVar^, vkSigQWord));
end;

procedure TScript.RTFuncFunc_QWord;
begin
  PokeToStack(TypeCast(PeekVar^, vkQWord));
end;

procedure TScript.RTFuncFunc_SigByte;
begin
  PokeToStack(TypeCast(PeekVar^, vkSigByte));
end;

procedure TScript.RTFuncFunc_SigWord;
begin
  PokeToStack(TypeCast(PeekVar^, vkSigWord));
end;

procedure TScript.RTFuncFunc_SigLongWord;
begin
  PokeToStack(TypeCast(PeekVar^, vkSigLongWord));
end;

procedure TScript.RTFuncFunc_ByteString;
var
  s: string;
begin
  s := PopText;
  PushOrdinal(ParseByteString(s));
end;


procedure TScript.RTFuncFunc_DATA2TEXT;
var
  fp_s : string;
begin
  with PopVar^ do
    case Kind of
      vkNone: fp_s := '';
      vkText: fp_s := T_Value;
      vkChar: fp_s := C_Value;
      vkByte: fp_s := Char(B_Value);
      vkWord:
        begin
          SetLength(fp_s, sizeof(Word));
          Move(W_Value, fp_s[1], sizeof(Word));
        end;
      vkLongWord:
        begin
          SetLength(fp_s, sizeof(LongWord));
          Move(L_Value, fp_s[1], sizeof(LongWord));
        end;
      vkSigQWord:
        begin
          SetLength(fp_s, sizeof(Int64));
          Move(SQ_Value, fp_s[1], sizeof(Int64));
        end;
      vkQWord:
        begin
          SetLength(fp_s, sizeof(QWord));
          Move(Q_Value, fp_s[1], sizeof(QWord));
        end;
      vkSigByte: fp_s := Char(SB_Value);
      vkSigWord:
        begin
          SetLength(fp_s, sizeof(SmallInt));
          Move(SW_Value, fp_s[1], sizeof(SmallInt));
        end;
      vkSigLongWord:
        begin
          SetLength(fp_s, sizeof(LongInt));
          Move(SL_Value, fp_s[1], sizeof(LongInt));
        end;
      vkSingle:
        begin
          SetLength(fp_s, sizeof(Single));
          Move(FS_Value, fp_s[1], sizeof(Single));
        end;
      vkDouble:
        begin
          SetLength(fp_s, sizeof(Double));
          Move(FD_Value, fp_s[1], sizeof(Double));
        end;
      vkExtended:
        begin
          SetLength(fp_s, sizeof(TFloat80));
          Move(FE_Value, fp_s[1], sizeof(TFloat80));
        end;
      else
        TypeMismatchError;
    end;
  PushText(fp_s);
end;

procedure TScript.RTFunc_PushVarScriptFileName;
begin
  PushText(FScriptFileName);
end;

procedure TScript.RTFunc_PushVarNumber_Radix;
begin
  PushOrdinal(FNumberBase);
end;

procedure TScript.RTFunc_PushVarNumber_Prefix;
begin
  PushText(FNumberPrefix);
end;

procedure TScript.RTFunc_PushVarNumber_Suffix;
begin
  PushText(FNumberSuffix);
end;

procedure TScript.RTFunc_PushVarParam_Count;
begin
  PushOrdinal(FParams.Count);
end;

procedure TScript.RTFuncFunc_PARAMS;
var
  fp_i: integer;
  v: TPluginVar;
begin
  fp_i := PopCount;
  if (fp_i < 0) or (fp_i >= FParams.Count) then
    PushText('')
  else
  begin
    ClearVariable(v);
    with v do
    begin
      _Tag.HasTag := False;
      Kind := vkText;
      T_Value := FParams[fp_i];
    end;
    PushToStack(v);
  end;
end;

procedure TScript.RTFuncFunc_FileOpen_VP;
var
  fp_s, fp_n: string;
  fp_m: TPluginFileModes;
  fp_v: TPluginVar;
begin
  if ReadInt = 2 then
    fp_s := PopText
  else
    fp_s := '';
  fp_n := PopText;
  fp_m := GetFileDisposition(fp_s);
  with fp_v do
  begin
    F_Value:= DoOpenFile(fp_n, fp_m);
    _Tag.HasTag := False;
    Kind := vkFile;
  end;
  PushToStack(fp_v);
end;

procedure TScript.RTFuncFunc_FilePos;
begin
  PushOrdinal(DoSeekFile(PopFile, 0, FILE_CURRENT));
end;

procedure TScript.RTFuncFunc_FileSize;
var
  c: Int64;
  i64: int64;
begin
  i64 := PopFile;
  c := DoSeekFile(i64, 0, FILE_CURRENT);
  try
    PushOrdinal(DoSeekFile(i64, 0, FILE_END));
  finally
    DoSeekFile(i64, c, FILE_BEGIN);
  end;
end;


procedure TScript.RTFuncFunc_FileWriteLE;
var
  cp_size: Int64;
begin
  FWriteVar := PopVar^;
  with FWriteVar do
    case Kind of
      vkChar: PushOrdinal(DoWriteFileBuffer(PopFile, C_Value, sizeof(C_Value)));
      vkByte: PushOrdinal(DoWriteFileBuffer(PopFile, B_Value, sizeof(B_Value)));
      vkWord: PushOrdinal(DoWriteFileBuffer(PopFile, W_Value, sizeof(W_Value)));
      vkLongWord: PushOrdinal(DoWriteFileBuffer(PopFile, L_Value, sizeof(L_Value)));
      vkSigQWord: PushOrdinal(DoWriteFileBuffer(PopFile, SQ_Value, sizeof(SQ_Value)));
      vkQWord: PushOrdinal(DoWriteFileBuffer(PopFile, Q_Value, sizeof(Q_Value)));
      vkSigByte: PushOrdinal(DoWriteFileBuffer(PopFile, SB_Value, sizeof(SB_Value)));
      vkSigWord: PushOrdinal(DoWriteFileBuffer(PopFile, SW_Value, sizeof(SW_Value)));
      vkSigLongWord: PushOrdinal(DoWriteFileBuffer(PopFile, SL_Value, sizeof(SL_Value)));
      vkText: PushOrdinal(DoWriteFileBuffer(PopFile, T_Value[1], Length(T_Value)));
      vkNone: begin PopVar; PushOrdinal(0); end;
      vkSingle: PushOrdinal(DoWriteFileBuffer(PopFile, FS_Value, sizeof(FS_Value)));
      vkDouble: PushOrdinal(DoWriteFileBuffer(PopFile, FD_Value, sizeof(FD_Value)));
      vkExtended: PushOrdinal(DoWriteFileBuffer(PopFile, FE_Value, sizeof(FE_Value)));
      vkFile:
        begin
          // only files using memory buffers
          PushOrdinal(DoWriteFileToFile(PopFile, F_Value, cp_size));
        end;
    else
      TypeMismatchError;
    end;
end;

procedure TScript.RTFuncFunc_Random;
var
  Max: Int64;
begin
  Max := PopOrdinal;
  if Max < 0 then
    Max := Cardinal(Max);
  PushOrdinal(Random(Max));
end;

procedure TScript.RTFuncFunc_DeRef;
begin
  PushToStack(RefVarValue(PopVar^)^);
end;

function CheckNegatedDataTypeToDataSize(const i: integer): integer;
begin
  case i of
    -CHAR_DATA_TYPE: Result := sizeof(Char);
    -BYTE_DATA_TYPE: Result := sizeof(Byte);
    -WORD_DATA_TYPE: Result := sizeof(Word);
    -LONGWORD_DATA_TYPE: Result := sizeof(LongWord);
    -SIGNED_BYTE_DATA_TYPE: Result := sizeof(ShortInt);
    -SIGNED_WORD_DATA_TYPE: Result := sizeof(SmallInt);
    -SIGNED_LONGWORD_DATA_TYPE: Result := sizeof(LongInt);
    -SIGNED_QWORD_DATA_TYPE: Result := sizeof(Int64);
    -QWORD_DATA_TYPE: Result := sizeof(QWord);
    -SINGLE_DATA_TYPE: Result := sizeof(Single);
    -DOUBLE_DATA_TYPE: Result := sizeof(Double);
    -EXTENDED_DATA_TYPE: Result := sizeof(TFloat80);
  else
    Result := i;
  end;
end;

function CheckNegatedDataTypeToDataSizeFillBE(const i: integer): integer;
begin
  case i of
    -CHAR_DATA_TYPE: Result := sizeof(Char);
    -BYTE_DATA_TYPE: Result := sizeof(Byte);
    -WORD_DATA_TYPE: Result := sizeof(Word);
    -LONGWORD_DATA_TYPE: Result := sizeof(LongWord);
    -SIGNED_BYTE_DATA_TYPE: Result := sizeof(ShortInt);
    -SIGNED_WORD_DATA_TYPE: Result := sizeof(SmallInt);
    -SIGNED_LONGWORD_DATA_TYPE: Result := sizeof(LongInt);
    -SIGNED_QWORD_DATA_TYPE: Result := sizeof(Int64);
    -QWORD_DATA_TYPE: Result := sizeof(QWord);
    -SINGLE_DATA_TYPE: Result := sizeof(Single);
    -DOUBLE_DATA_TYPE: Result := sizeof(Double);
    -EXTENDED_DATA_TYPE: Result := sizeof(TFloat80);
    3: Result := sizeof(DWORD);
    5,6,7: Result := sizeof(int64);
  else
    Result := i;
  end;
end;


// a negated data type, e.g. -LONGWORD_DATA
function TScript.PopDataType: Integer;
begin
  Result := PopOrdinal;
  if Result >= 0 then
    TypeMismatchError;
end;

procedure TScript.RTFuncFunc_Text2DataLE_P1;
var
  s: string;
begin
  s := PopText;
  RTLFuncFunc_Text2DataLE(s, Length(s));
end;

procedure TScript.RTFuncFunc_Text2DataLE_P2;
var
  i: integer;
begin
  i := PopDataType;
  RTLFuncFunc_Text2DataLE(Copy(PopText, 1, CheckNegatedDataTypeToDataSize(i)),i);
end;

procedure TScript.RTFuncFunc_Text2DataLE_P3;
var
  i,j: integer;
begin
  i := PopDataType;
  j := PopCount;
  RTLFuncFunc_Text2DataLE(Copy(PopText, (Int64(j) * CheckNegatedDataTypeToDataSize(i)) + 1,
    CheckNegatedDataTypeToDataSize(i)),i);
end;

procedure TScript.RTLFuncFunc_Text2DataLE(const sDef: string; const len: integer);
var
  Result : TPluginVar;
begin
  ClearVariable(Result);
  FillChar(Result.FE_Value, sizeof(Result.FE_Value) , #0);

  // the first byte is the lowest one
  case len of
    1, -BYTE_DATA_TYPE:
      begin
        Result.Kind := vkByte;
        Move(sDef[1], Result.B_Value, Min(Length(sDef), 1));
      end;
    2, -WORD_DATA_TYPE:
      begin
        Result.Kind := vkWord;
        Move(sDef[1], Result.W_Value, Min(Length(sDef), 2));
      end;
    3, 4, -LONGWORD_DATA_TYPE:
      begin
        Result.Kind := vkLongWord;
        Move(sDef[1], Result.L_Value, Min(Length(sDef), 4));
      end;
    5..8, -SIGNED_QWORD_DATA_TYPE:
      begin
        Result.Kind := vkSigQWORD;
        Move(sDef[1], Result.SQ_Value, Min(Length(sDef), 8));
      end;
    -QWORD_DATA_TYPE:
      begin
        Result.Kind := vkQWord;
        Move(sDef[1], Result.Q_Value, Min(Length(sDef), 8));
      end;
    -CHAR_DATA_TYPE:
      begin
        Result.Kind := vkChar;
        Result.C_Value := (sDef+#0)[1];
      end;
    -SINGLE_DATA_TYPE:
      begin
        Result.Kind := vkSingle;
        Move(sDef[1], Result.FS_Value, Min(Length(sDef), sizeof(single)));
      end;
    -DOUBLE_DATA_TYPE:
      begin
        Result.Kind := vkDouble;
        Move(sDef[1], Result.FD_Value, Min(Length(sDef), sizeof(double)));
      end;
    -EXTENDED_DATA_TYPE:
      begin
        Result.Kind := vkExtended;
        Move(sDef[1], Result.FE_Value, Min(Length(sDef), sizeof(TFloat80)));
      end;
    -SIGNED_BYTE_DATA_TYPE:
      begin
        Result.Kind := vkSigByte;
        Move(sDef[1], Result.SB_Value, Min(Length(sDef), 1));
      end;
    -SIGNED_WORD_DATA_TYPE:
      begin
        Result.Kind := vkSigWord;
        Move(sDef[1], Result.SW_Value, Min(Length(sDef), 2));
      end;
    -SIGNED_LONGWORD_DATA_TYPE:
      begin
        Result.Kind := vkSigLongWord;
        Move(sDef[1], Result.SL_Value, Min(Length(sDef), 4));
      end;

  else
    TypeMismatchError;
  end;
  PushToStack(Result);
end;

procedure TScript.RTFuncFunc_Text2DataBE_P1;
var
  s: string;
begin
  s := PopText;
  RTLFuncFunc_Text2DataBE(s, Length(s));
end;

procedure TScript.RTFuncFunc_Text2DataBE_P2;
var
  i: integer;
begin
  i := PopDataType;
  RTLFuncFunc_Text2DataBE(Copy(PopText, 1, CheckNegatedDataTypeToDataSize(i)),i);
end;

procedure TScript.RTFuncFunc_Text2DataBE_P3;
var
  i,j: integer;
begin
  i := PopDataType;
  j := PopCount;
  RTLFuncFunc_Text2DataBE(Copy(PopText, (Int64(j) * CheckNegatedDataTypeToDataSize(i)) + 1,
    CheckNegatedDataTypeToDataSize(i)),i);
end;

procedure TScript.RTLFuncFunc_Text2DataBE(const sDef: string; const len: integer);
var
  Result : TPluginVar;
  var
    s: string;
begin
  ClearVariable(Result);
  FillChar(Result.FE_Value, sizeof(Result.FE_Value) , #0);
  try
    s := Copy(sDef, 1, CheckNegatedDataTypeToDataSize(len));
  except
    TypeMismatchError;
  end;
  while Length(s) < CheckNegatedDataTypeToDataSizeFillBE(len) do
    s := #0+s;
  case len of
    1, -BYTE_DATA_TYPE:
      begin
        Result.Kind := vkByte;
        Move(s[1], Result.B_Value, 1);
      end;
    2, -WORD_DATA_TYPE:
      begin
        Result.Kind := vkWord;
        Swap2(s[1], Result.W_Value);
      end;
    3, 4, -LONGWORD_DATA_TYPE:
      begin
        Result.Kind := vkLongWORD;
        Swap4(s[1], Result.L_Value);
      end;
    5, 6, 7, 8, -SIGNED_QWORD_DATA_TYPE:
      begin
        Result.Kind := vkSigQWORD;
        Swap8(s[1], Result.SQ_Value);
      end;
    -QWORD_DATA_TYPE:
      begin
        Result.Kind := vkQWord;
        Swap8(s[1], Result.Q_Value);
      end;
    -CHAR_DATA_TYPE:
      begin
        Result.Kind := vkChar;
        Result.C_Value := s[1];
      end;
    -SINGLE_DATA_TYPE:
      begin
        Result.Kind := vkSingle;
        Swap4(s[1], Result.FS_Value);
      end;
    -DOUBLE_DATA_TYPE:
      begin
        Result.Kind := vkDouble;
        Swap8(s[1], Result.FD_Value);
      end;
    -EXTENDED_DATA_TYPE:
      begin
        Result.Kind := vkExtended;
        Swap10(s[1], Result.FE_Value);
      end;
    -SIGNED_BYTE_DATA_TYPE:
      begin
        Result.Kind := vkSigByte;
        Move(s[1], Result.SB_Value, 1);
      end;
    -SIGNED_WORD_DATA_TYPE:
      begin
        Result.Kind := vkSigWord;
        Swap2(s[1], Result.SW_Value);
      end;
    -SIGNED_LONGWORD_DATA_TYPE:
      begin
        Result.Kind := vkSigLongWord;
        Swap4(s[1], Result.SL_Value);
      end;
  else
    TypeMismatchError;
  end;
  PushToStack(Result);
end;


procedure TScript.RTFuncFunc_FileGetProp;
var
  fp_s: string;
  fp_v: TPluginVar;
begin
  fp_s := PopText;
  DoGetFileProperty(PopFile, fp_s, fp_v);
  PushToStack(fp_v);
end;

procedure TScript.RTFuncFunc_Tag_Pos;
begin
  with RefVarValue(PopVar^)^ do
    if not _Tag.HasTag then
      PushOrdinal(-1)
    else
      PushOrdinal(_Tag.Pos);
end;

procedure TScript.RTFuncFunc_Tag_Len;
begin
  with RefVarValue(PopVar^)^ do
    if not _Tag.HasTag then
      PushOrdinal(-1)
    else
      PushOrdinal(_Tag.Len);
end;

procedure TScript.RTFuncFunc_EnvParse;
begin
  PushText(SubstituteEnvVars(PopText));
end;

// True if the value on the stack can be converted. a character counts as a text: its code
// is always a number
function TScript.PopIsKind(const AKind: TPluginVarKind): Boolean;
var
  V: TPluginVar;
begin
  V := PopVar^;
  if V.Kind = vkChar then
  begin
    V.T_Value := V.C_Value;
    V.Kind := vkText;
  end;
  try
    TypeCast(V, AKind);
    Result := True;
  except
    Result := False;
  end;
end;

procedure TScript.RTFuncFunc_IsNumber;
begin
  PushOrdinal(Ord(PopIsKind(vkQWord))); // the widest
end;

procedure TScript.RTFuncFunc_TypeOf;
begin
  case PopVar^.Kind of
    vkText: PushOrdinal(TEXT_DATA_TYPE);
    vkChar: PushOrdinal(CHAR_DATA_TYPE);
    vkByte: PushOrdinal(BYTE_DATA_TYPE);
    vkWord: PushOrdinal(WORD_DATA_TYPE);
    vkLongWord: PushOrdinal(LONGWORD_DATA_TYPE);
    vkSigByte: PushOrdinal(SIGNED_BYTE_DATA_TYPE);
    vkSigWord: PushOrdinal(SIGNED_WORD_DATA_TYPE);
    vkSigLongWord: PushOrdinal(SIGNED_LONGWORD_DATA_TYPE);
    vkSigQWord: PushOrdinal(SIGNED_QWORD_DATA_TYPE);
    vkQWord: PushOrdinal(QWORD_DATA_TYPE);
    vkFile: PushOrdinal(FILE_DATA_TYPE);
    vkVarRef: PushOrdinal(VARREF_DATA_TYPE);
    vkSingle: PushOrdinal(SINGLE_DATA_TYPE);
    vkDouble: PushOrdinal(DOUBLE_DATA_TYPE);
    vkExtended: PushOrdinal(EXTENDED_DATA_TYPE);
  else
    PushOrdinal(0);
  end;
end;

procedure TScript.RTFuncFunc_Shell_VP;
var
  sDef, sCap, sRes: string;
  Params: TPluginVars;
  i: integer;
  cr: TCursor;
begin
  PopVars(Params, ReadInt);
  if Length(Params) > 1 then
    sDef := TextVarValue(Params[1])
  else
    sDef := '';
  if Length(Params) > 2 then
    i := OrdinalVarValue(Params[2])
  else
    i := SW_SHOW;
  if Length(Params) > 3 then
    sCap := TextVarValue(Params[3])
  else
    sCap := '';
  if (Length(Params) > 4) and (RefVarValue(Params[4])^.Kind <> vkText) then
    TypeMismatchError;
  cr := Screen_WaitCursor;
  try
    PushOrdinal(AppExec(TextVarValue(Params[0]), sDef, sCap, i, sRes));
  finally
    Screen.Cursor := cr;
  end;
  if Length(Params) > 4 then
  begin
    Params[4].R_Value^._Tag.HasTag := False;
    Params[4].R_Value^.T_Value := sRes;
  end;
end;

// upper and lower case of an utf-8 text like windows does it (a sharp s
// stays one character)
function TextCase(const S: string; const Upper: Boolean): string;
var
  W: UnicodeString;
begin
  W := UTF8Decode(S);
  if W <> '' then
    if Upper then
      CharUpperBuffW(PWideChar(W), Length(W))
    else
      CharLowerBuffW(PWideChar(W), Length(W));
  Result := UTF8Encode(W);
end;

procedure TScript.RTFuncFunc_TextUpper;
begin
  PushText(TextCase(PopText, True));
end;

procedure TScript.RTFuncFunc_TextLower;
begin
  PushText(TextCase(PopText, False));
end;

{ a text that was read into the variable Ref, converted to its type }
procedure TScript.SetRefText(const Ref: PPluginVar; const S: string);
var
  V: TPluginVar;
begin
  Initialize(V);
  FillChar(V, SizeOf(V), 0);
  V.Kind := vkText;
  V.T_Value := S;
  case Ref^.Kind of
    vkText: ;
    // an empty text: #0
    vkChar: V.T_Value := (S + #0)[1];
    vkFile, vkVarRef, vkNone: TypeMismatchError;
  end;
  Ref^ := TypeCast(V, Ref^.Kind);
end;

procedure TScript.RTFuncFunc_TextChop_P2;
var
  fp_s: string;
begin
  fp_s := UpperCase(PopText);
  if fp_s = '' then
    fp_s := 'PT';

  if (Pos('P', fp_s) > 0) and (Pos('T', fp_s) > 0) then
    PushText(Trim(PopText))
  else if Pos('P', fp_s) > 0 then
    PushText(TrimLeft(PopText))
  else if Pos('T', fp_s) > 0 then
    PushText(TrimRight(PopText))
  else
    PushText(PopText);
end;

procedure TScript.RTFuncFunc_TextChop_P1;
begin
  PushText(Trim(PopText))
end;

procedure TScript.RTFunc_PushVarErrorMessage;
begin
  PushText(FErrorMessage);
end;

procedure TScript.RTFunc_PushVarErrorLine;
begin
  PushOrdinal(FLastErrorLine);
end;

procedure TScript.RTFunc_PushVarErrorNumber;
begin
  PushOrdinal(FErrorNumber);
end;

procedure TScript.RTFuncFunc_RegRead;
var
  Params: TPluginVars;
  Ref: PPluginVar;
  S: string;
  Found: Boolean;
begin
  PopVars(Params, 3);
  Ref := RefVarValue(Params[2]);
  S := '';
  Found := Reg_GetValue(SettingsArea, TextVarValue(Params[0]), TextVarValue(Params[1]), S);
  if Found then
    SetRefText(Ref, S);
  PushOrdinal(Ord(Found));
end;

procedure TScript.RTFunc_PushVarTypeOfStack;
begin
  if FStackPointer = 0 then
    PushOrdinal(0)
  else
    case FStack[FStackPointer - 1].Kind of
      vkText: PushOrdinal(TEXT_DATA_TYPE);
      vkChar: PushOrdinal(CHAR_DATA_TYPE);
      vkByte: PushOrdinal(BYTE_DATA_TYPE);
      vkWord: PushOrdinal(WORD_DATA_TYPE);
      vkLongWord: PushOrdinal(LONGWORD_DATA_TYPE);
      vkSigQWord: PushOrdinal(SIGNED_QWORD_DATA_TYPE);
      vkQWord: PushOrdinal(QWORD_DATA_TYPE);
      vkSigByte: PushOrdinal(SIGNED_BYTE_DATA_TYPE);
      vkSigWord: PushOrdinal(SIGNED_WORD_DATA_TYPE);
      vkSigLongWord: PushOrdinal(SIGNED_LONGWORD_DATA_TYPE);
      vkFile: PushOrdinal(FILE_DATA_TYPE);
      vkVarRef: PushOrdinal(VARREF_DATA_TYPE);
      vkSingle: PushOrdinal(SINGLE_DATA_TYPE);
      vkDouble: PushOrdinal(DOUBLE_DATA_TYPE);
      vkExtended: PushOrdinal(EXTENDED_DATA_TYPE);
    else
      PushOrdinal(0);
    end;
end;

procedure TScript.RTFuncFunc_TextUnpack;
var
  Limit: Int64;
  Kind: Integer;
begin
  Limit := PopOrdinal;
  Kind := PopOrdinal;
  PushText(UnpackText(PopText, Kind, Limit));
end;

procedure TScript.RTFuncFunc_TextConvert;
var
  fp_i,fp_ct: integer;
begin
  fp_i := PopOrdinal;
  fp_ct := PopOrdinal;
  // conversion-from conversion-to text
  PushText(TextConvertI(PopText,
    fp_ct, fp_i));
end;


procedure TScript.RTFuncFunc_FileReadBE;
begin
  with RefVarValue(PopVar^)^ do
    case Kind of
      vkChar: PushOrdinal(DoReadFileBuffer(PopFile, C_Value, sizeof(C_Value)));
      vkByte: PushOrdinal(DoReadFileBuffer(PopFile, B_Value, sizeof(B_Value)));
      vkWord: PushOrdinal(BERead(PopFile, W_Value, 2));
      vkLongWord: PushOrdinal(BERead(PopFile, L_Value, 4));
      vkSigQWord: PushOrdinal(BERead(PopFile, SQ_Value, 8));
      vkQWord: PushOrdinal(BERead(PopFile, Q_Value, 8));
      vkSigByte: PushOrdinal(DoReadFileBuffer(PopFile, SB_Value, sizeof(SB_Value)));
      vkSigWord: PushOrdinal(BERead(PopFile, SW_Value, 2));
      vkSigLongWord: PushOrdinal(BERead(PopFile, SL_Value, 4));
      vkSingle: PushOrdinal(BERead(PopFile, FS_Value, 4));
      vkDouble: PushOrdinal(BERead(PopFile, FD_Value, 8));
      vkExtended: PushOrdinal(BERead(PopFile, FE_Value, 10));
      vkText: PushOrdinal(ReadFileBufferText(PopFile, T_Value, -1));
      vkNone: begin PopVar; PushOrdinal(0); end;
    else
      TypeMismatchError
    end;
end;

procedure TScript.RTFuncFunc_FileWriteBE;
begin
  FWriteVar := PopVar^;
  with FWriteVar do
  begin
    case Kind of
      vkChar: PushOrdinal(DoWriteFileBuffer(PopFile, C_Value, sizeof(C_Value)));
      vkByte: PushOrdinal(DoWriteFileBuffer(PopFile, B_Value, sizeof(B_Value)));
      vkWord: PushOrdinal(BEWrite(PopFile, W_Value, 2));
      vkLongWord: PushOrdinal(BEWrite(PopFile, L_Value, 4));
      vkSigQWord: PushOrdinal(BEWrite(PopFile, SQ_Value, 8));
      vkQWord: PushOrdinal(BEWrite(PopFile, Q_Value, 8));
      vkSigByte: PushOrdinal(DoWriteFileBuffer(PopFile, SB_Value, sizeof(SB_Value)));
      vkSigWord: PushOrdinal(BEWrite(PopFile, SW_Value, 2));
      vkSigLongWord: PushOrdinal(BEWrite(PopFile, SL_Value, 4));
      vkText: PushOrdinal(DoWriteFileBuffer(PopFile, T_Value[1], Length(T_Value)));
      vkNone: begin PopVar; PushOrdinal(0); end;
      vkSingle: PushOrdinal(BEWrite(PopFile, FS_Value, 4));
      vkDouble: PushOrdinal(BEWrite(PopFile, FD_Value, 8));
      vkExtended: PushOrdinal(BEWrite(PopFile, FE_Value, 10));
    else
      TypeMismatchError;
    end;
  end;
end;

procedure TScript.RTFuncFunc_Hex2Bin_P1;
var
  fp_v: TPluginVar;
begin
  with fp_v do
  begin
    _Tag.HasTag := False;
    Kind := vkText;
    T_Value := HexToBytes(PopText, False);
  end;
  PushToStack(fp_V);
end;

procedure TScript.RTFuncFunc_Bin2Hex_P1;
begin
  PushText(StrBin2Hex(PopText, False))
end;


procedure TScript.RTFuncFunc_Data2TextBE;
var
  fp_s: string;
begin
  with PopVar^ do
    case Kind of
      vkNone: fp_s := '';
      vkText: fp_s := T_Value;
      vkChar: fp_s := C_Value;
      vkByte: fp_s := Char(B_Value);
      vkWord:
        begin
          SetLength(fp_s, sizeof(Word));
          Swap2(W_Value, fp_s[1]);
        end;
      vkLongWord:
        begin
          SetLength(fp_s, sizeof(LongWord));
          Swap4(L_Value, fp_s[1]);
        end;
      vkSigQWord:
        begin
          SetLength(fp_s, sizeof(Int64));
          Swap8(SQ_Value, fp_s[1]);
        end;
      vkQWord:
        begin
          SetLength(fp_s, sizeof(QWord));
          Swap8(Q_Value, fp_s[1]);
        end;
      vkSigByte: fp_s := Char(SB_Value);
      vkSigWord:
        begin
          SetLength(fp_s, sizeof(SmallInt));
          Swap2(SW_Value, fp_s[1]);
        end;
      vkSigLongWord:
        begin
          SetLength(fp_s, sizeof(LongInt));
          Swap4(SL_Value, fp_s[1]);
        end;
      vkSingle:
        begin
          SetLength(fp_s, sizeof(Single));
          Swap4(FS_Value, fp_s[1]);
        end;
      vkDouble:
        begin
          SetLength(fp_s, sizeof(Double));
          Swap8(FD_Value, fp_s[1]);
        end;
      vkExtended:
        begin
          SetLength(fp_s, sizeof(TFloat80));
          Swap10(FE_Value, fp_s[1]);
        end;
    else
      TypeMismatchError;
    end;
  PushText(fp_s);
end;

procedure TScript.RTFunc_PushVarQRandom;
begin
  PushOrdinal(Random64);
end;

procedure TScript.RTFuncFunc_Single;
begin
  PokeToStack(TypeCast(PeekVar^, vkSingle));
end;

procedure TScript.RTFuncFunc_Double;
begin
  PokeToStack(TypeCast(PeekVar^, vkDouble));
end;

procedure TScript.RTFuncFunc_Extended;
begin
  PokeToStack(TypeCast(PeekVar^, vkExtended));
end;


procedure TScript.RTFuncFunc_IsFloat;
begin
  PushOrdinal(Ord(PopIsKind(vkExtended)));
end;


// TEXT(expr, "exact" or "short")
procedure TScript.RTFuncFunc_Text2;
var
  S: string;
begin
  S := PopText;
  if not SameText(S, 'exact') and not SameText(S, 'short') then
    raise EConvertError.CreateFmt(STR_SCRIPT_ERR_FLOAT_FORMAT, [S]);
  if PeekVar^.Kind in [vkSingle, vkDouble, vkExtended] then
    PokeText(FloatVarText(PeekVar^, SameText(S, 'short')))
  else
    RTFuncFunc_Text;
end;

procedure TScript.RTFuncFunc_Dec;
begin
  PokeText(OrdinalToStr(PeekVar^));
end;

procedure TScript.RTFuncFunc_Bin;
var
  fp_v: TPluginVar;
begin
  fp_V := PeekVar^;
  PokeText(FormatNumber(OrdinalVarValue(fp_v), 2, GetVarSize(fp_v), '',''));
end;

procedure TScript.RTFuncFunc_Bin2;
var
  fp_v: TPluginVar;
  s: string;
  l: integer;
  i: int64;
begin
  if PopOrdinal = 0 then
    RTFuncFunc_Bin
  else
  begin
    fp_V := PeekVar^;
    l := GetVarSize(fp_v);
    i := OrdinalVarValue(fp_v);
    s := FormatNumber(i, 2, l, '','');
    if i < 0 then
      s := Copy(s, Length(s) - (l*8)+1, MaxInt);
    PokeText(s);
  end;
end;

procedure TScript.RTFuncFunc_Hex;
var
  fp_v: TPluginVar;
begin
  fp_V := PeekVar^;
  PokeText(FormatNumber(OrdinalVarValue(fp_v), 16, GetVarSize(fp_v), '',''));
end;

procedure TScript.RTFuncFunc_Hex2;
var
  fp_v: TPluginVar;
  s: string;
  l: integer;
  i: int64;
begin
  if PopOrdinal = 0 then
    RTFuncFunc_Hex
  else
  begin
    fp_V := PeekVar^;
    l := GetVarSize(fp_v);
    i := OrdinalVarValue(fp_v);
    s := FormatNumber(i, 16, l, '','');
    if i < 0 then
      s := Copy(s, Length(s) - (l*2)+1, MaxInt);
    PokeText(s);
  end;
end;

procedure TScript.RTFuncFunc_Hex3;
var
  fp_v: TPluginVar;
  s: string;
  minl: integer;
  i: int64;
  UseType: Boolean;
begin
  minl := Min(PopCount, High(Byte));
  if minl <= 0 then
    RTFuncFunc_Hex2
  else
  begin
    UseType := PopOrdinal <> 0;
    fp_V := PeekVar^;
    i := OrdinalVarValue(fp_v);
    if UseType and (i < 0) then
    begin
      s := FormatNumber(i, 16, 8, '', '');
      s := AddChar('0', Copy(s, Length(s) - GetVarSize(fp_v) * 2 + 1, MaxInt), minl);
    end
    else
      // a negative value has 64 bit
      s := IntToRadixLen64(i, 16, minl);
    PokeText(s);
  end;
end;

procedure TScript.RTFuncFunc_Oct;
var
  fp_v: TPluginVar;
begin
  fp_V := PeekVar^;
  PokeText(FormatNumber(OrdinalVarValue(fp_v), 8, GetVarSize(fp_v), '',''));
end;

procedure TScript.RTFuncFunc_Oct2;
var
  fp_v: TPluginVar;
  i: int64;
begin
  if PopOrdinal = 0 then
    RTFuncFunc_Oct
  else
  begin
    fp_V := PeekVar^;
    i := OrdinalVarValue(fp_V);
    if i < 0 then
    begin
      case fp_V.Kind of
        vkSigByte: i := $100 + fp_V.SB_Value;
        vkSigWord: i := $10000 + fp_V.SW_Value;
        vkSigLongWord: i := $100000000 + fp_V.SL_Value;
      end;
    end;
    PokeText(FormatNumber(i, 8, GetVarSize(fp_v), '',''));
  end;
end;

// cmd procs
procedure TScript.RTProc_END;
begin
  FErrorHandler := -1;
  Abort;
end;

procedure TScript.RTProc_ERROR;
var
  cp_ct: integer;
begin
  cp_ct := ReadInt;
  PopVars(Fcp_Params_proc, cp_ct);
  cp_s := '';
  if cp_ct > 0 then
    for cp_ct := 0 to Pred(cp_ct) do
      cp_s := cp_s + TextVarValue(Fcp_Params_proc[cp_ct]);
  Error(STR_SCRIPT_ERR_USER, cp_s, SCRIPT_ERROR_USER);
end;

procedure TScript.RTProc_IF;
begin
  cp_ct := ReadInt;
  cp_i := ReadInt;
  if PopOrdinal = 0 then
  begin
    if cp_ct <> -1 then
      FPos := cp_ct
    else
      FPos := cp_i;
  end;
end;


procedure TScript.RTProc_UNTIL;
begin
  cp_i := ReadInt;
  if PopOrdinal = 0 then
    FPos := cp_i;
end;

procedure TScript.RTProc_LOOP;
var
  n: Int64;
begin
  n := PopOrdinal;
  cp_ct := ReadInt;
  if n > 0 then
    _LoopLocal(cp_ct, n, FARGC, False);
end;

procedure TScript.RTProc_GOTO;
var
  Target: Integer;
begin
  Target := ReadInt;
  // back: a loop. a short one has no DoOnCommand of its own
  if Target < FPos then
  begin
    Inc(FJumpsBack);
    if FJumpsBack and 15 = 0 then
      DoOnCommand;
  end;
  FPos := Target;
end;

procedure TScript.RTProc_EXTERN;
begin
  ExternalProcedure(ReadInt);
end;

procedure TScript.RTProc_CALL;
begin
  cp_ct := ReadInt;
  _LoopLocal(ReadInt, 1, cp_ct, False);
end;

procedure TScript.RTProc_TAGVAR;
begin
  PopVars(Fcp_Params_proc, 2);
  with FVariables[Readint] do
  begin
    if (Fcp_Params_proc[0].Kind = vkNone) and (Fcp_Params_proc[1].Kind =
      vkNone) then
      _Tag.HasTag := False
    else
    begin
      if Fcp_Params_proc[0].Kind <> vkNone then
      begin
        _Tag.HasTag := True;
        _Tag.Pos := OrdinalVarValue(Fcp_Params_proc[0]);
      end;
      if Fcp_Params_proc[1].Kind <> vkNone then
      begin
        _Tag.HasTag := True;
        _Tag.Len := OrdinalVarValue(Fcp_Params_proc[1]);
      end;
    end;
  end;
end;

procedure TScript.RTProc_COPYTAGS;
begin
  cp_i := ReadInt;
  FVariables[cp_i]._Tag := FVariables[ReadInt]._Tag
end;

procedure TScript.RTProc_MSGBOX;
begin
  PopVars(Fcp_Params_proc, 3);
  cp_S := TextVarValue(Fcp_Params_proc[2]);
  if cp_S = '' then
    cp_S := STR_CAPTION;
  ShowMsgBox(TextVarValue(Fcp_Params_proc[0]), cp_S, OrdinalVarValue(Fcp_Params_proc[1]));
end;
{ LOGWRITE level, text: an entry in the central log, category
  'Script.<script name>'; the level by name or as 0 (trace) .. 5 (fatal) }
procedure TScript.RTProc_LOGWRITE;
var
  L: TLogLevel;
  Found: Boolean;
begin
  PopVars(Fcp_Params_proc, 2);
  if Fcp_Params_proc[0].Kind = vkText then
    cp_S := UpperCase(Trim(TextVarValue(Fcp_Params_proc[0])))
  else
    cp_S := OrdinalToStr(Fcp_Params_proc[0]);
  Found := LogLevelFromName(cp_S, L) and (L < llOff);
  if not Found then
    Error(STR_SCRIPT_ERR_LOG_LEVEL, cp_S, SCRIPT_ERROR_LOG_LEVEL);
  Log(L, 'Script.' + FLogName, TextVarValue(Fcp_Params_proc[1]));
end;

procedure TScript.RTProc_CONCAT;
begin
  with FVariables[Readint] do
    T_Value := T_Value + PopText;
end;

procedure TScript.RTProc_FILEDELETE;
var
  Depth: Integer;
begin
  cp_i := PopOrdinal;
  cp_s := PopText;
  Depth := PermitCallBegin;
  try
    // one question for all of it
    FileGate(fuDelete, cp_s);
    if not FileOrADSExists(cp_s) then
    begin
      if (cp_i and 1) = 0 then
        Error(STR_SCRIPT_ERR_CANNOT_DELETE, cp_s,
          SCRIPT_ERROR_FILE_CANNOT_DELETE);
    end
    else
    begin
      GateDelete(cp_s);
      if  ((cp_i and 2) = 0) and FileOrADSExists(cp_s) then
        Error(STR_SCRIPT_ERR_CANNOT_DELETE, cp_s,
          SCRIPT_ERROR_FILE_CANNOT_DELETE);
    end;
  finally
    PermitCallEnd(Depth);
  end;
end;

procedure TScript.RTProc_FILEWRITELE;
var
  cp_ct: integer;
  cp_size: Int64;
begin
  cp_i64 := PopFile;
  for cp_ct := 1 to (ReadInt - 1) do
  begin
    FWriteVar := PopVar^;
    with FWriteVar do
      case Kind of
        vkChar: CheckWrite(cp_i64, C_Value, sizeof(C_Value));
        vkByte: CheckWrite(cp_i64, B_Value, sizeof(B_Value));
        vkWord: CheckWrite(cp_i64, W_Value, sizeof(W_Value));
        vkLongWord: CheckWrite(cp_i64, L_Value, sizeof(L_Value));
        vkSigQWord: CheckWrite(cp_i64, SQ_Value, sizeof(SQ_Value));
        vkQWord: CheckWrite(cp_i64, Q_Value, sizeof(Q_Value));
        vkSigByte: CheckWrite(cp_i64, SB_Value, sizeof(SB_Value));
        vkSigWord: CheckWrite(cp_i64, SW_Value, sizeof(SW_Value));
        vkSigLongWord: CheckWrite(cp_i64, SL_Value, sizeof(SL_Value));
        vkText: CheckWrite(cp_i64, T_Value[1], Length(T_Value));
        vkNone: ;
        vkSingle: CheckWrite(cp_i64, FS_Value, sizeof(FS_Value));
        vkExtended: CheckWrite(cp_i64, FE_Value, sizeof(FE_Value));
        vkDouble: CheckWrite(cp_i64, FD_Value, sizeof(FD_Value));
        vkFile:
        begin
          // only files using memory buffers
          if DoWriteFileToFile(cp_i64, F_Value, cp_size) <> cp_size then
            CheckWriteError(cp_i64);
        end
      else
        TypeMismatchError;
      end;
  end;
end;


procedure TScript.RTProc_FILECLOSE;
begin
  DoCloseFile(PopFile);
end;

procedure TScript.RTProc_FILEREADTEXTLINE;
begin
  ReadFileBufferTextLine( PopFile, FVariables[Readint].T_Value, False);
end;

procedure TScript.RTProc_FILESEEK;
var
  Distance: Int64;
begin
  Distance := PopOrdinal;
  DoSeekFile(PopFile, Distance, FILE_BEGIN);
end;

procedure TScript.RTProc_FILESETPROP;
var
  F: Integer;
  Prop: string;
  Value: TPluginVar;
begin
  Value := PopVar^;
  Prop := PopText;
  F := PopFile;
  // no gate sees this, and "Modified" can lose data
  PermitFileProperty(F, Prop);
  DoSetFileProperty(F, Prop, Value);
end;

procedure TScript.RTProc_SHELL;
begin
  PopVars(Fcp_Params_proc, 5);
  if AppExec(TextVarValue(Fcp_Params_proc[0]), TextVarValue(Fcp_Params_proc[1]),
    TextVarValue(Fcp_Params_proc[3]), OrdinalVarValue(Fcp_Params_proc[2]),
    OrdinalVarValue(Fcp_Params_proc[4]) <> 0) = APPEXEC_ERR then

    Error(Format(STR_SCRIPT_ERR_SHELL,
      [TextVarValue(Fcp_Params_proc[0]),
      SysErrorMessage(GetLastError)]),
        SCRIPT_ERROR_SHELL);
end;

// batch mode and AI scripts only log the text, like MSGBOX (ShowMsgBox)
procedure TScript.RTProc_TEXTBOX;
begin
  PopVars(Fcp_Params_proc, 2);
  if (DEF_BATCHLOG <> '') or (SCRIPT_LOG <> '') then
    BatchLog('TEXTBOX', TextVarValue(Fcp_Params_proc[0]), False)
  else
    ShowTextBox(TextVarValue(Fcp_Params_proc[0]),
      TextVarValue(Fcp_Params_proc[1]));
end;

procedure TScript.RTProc_ERRORHANDLER;
begin
  FErrorHandler := ReadInt;
end;

procedure TScript.RTProc_IFGOTO;
var
  cp_ct: integer;
begin
  cp_ct := ReadInt;
  PopVars(Fcp_Params_proc, cp_ct + 1); // 0: expr, 1... cmp
  cp_v_proc := Fcp_Params_proc[0];
  cp_j := -1;
  for cp_ct := 1 to cp_ct do
  begin
    cp_k := ReadInt;
    // the first one that is equal
    if cp_j > -1 then
      Continue;
    cp_v1_proc := Fcp_Params_proc[cp_ct];
    if ((cp_v_proc.Kind = vkText) or (cp_v1_proc.Kind = vkText)) then
    begin
      if TextVarValue(cp_v_proc) = TextVarValue(cp_v1_proc) then
        cp_j := cp_k;
    end
    else
    if IsOrdinalVar(cp_v_proc) and IsOrdinalVar(cp_v1_proc) then
    begin
      // as ==: a big QWORD is no negative number
      if IntCompare(ScriptIntValue(cp_v_proc), ScriptIntValue(cp_v1_proc)) = 0 then
        cp_j := cp_k;
    end
    else
    begin
      if FloatVarValue(cp_v_proc) = FloatVarValue(cp_v1_proc) then
        cp_j := cp_k;
    end;
  end;
  if cp_j > -1 then
    FPos := cp_j;
end;

procedure TScript.RTProc_FILEWRITEBE;
var
  cp_ct: integer;
begin
  cp_i64 := PopFile;
  for cp_ct := 1 to (ReadInt - 1) do
  begin
    FWriteVar := PopVar^;
    with FWriteVar do
      case Kind of
        vkText: CheckWrite(cp_i64, T_Value[1], Length(T_Value));
        vkChar: CheckWrite(cp_i64, C_Value, sizeof(C_Value));
        vkByte: CheckWrite(cp_i64, B_Value, sizeof(B_Value));
        vkWord: BECheckWrite(cp_i64, W_Value, 2);
        vkLongWord: BECheckWrite(cp_i64, L_Value, 4);
        vkSigQWord: BECheckWrite(cp_i64, SQ_Value, 8);
        vkQWord: BECheckWrite(cp_i64, Q_Value, 8);
        vkSigByte: CheckWrite(cp_i64, SB_Value, sizeof(SB_Value));
        vkSigWord: BECheckWrite(cp_i64, SW_Value, 2);
        vkSigLongWord: BECheckWrite(cp_i64, SL_Value, 4);
        vkSingle: BECheckWrite(cp_i64, FS_Value, 4);
        vkExtended: BECheckWrite(cp_i64, FE_Value, 10);
        vkDouble: BECheckWrite(cp_i64, FD_Value, 8);
        vkNone: ;
      else
        TypeMismatchError;
      end;
  end;
end;

procedure TScript.RTProc_DROPFUNCRESULT;
begin
  PopVar;
end;

procedure TScript.RTProc_SHOWPROGRESS;
var
  Max, Current: Int64;
begin
  // one by one: pascal does not define the order of the parameters of a call
  Max := PopOrdinal;
  Current := PopOrdinal;
  DoShowProgress(Max, Current);
end;

procedure TScript.RTFuncLiteral_PushOrdinal;
begin
  PushOrdinal(ReadInt64);
end;

procedure TScript.RTFuncLiteral_PushText;
begin
  SetLength(cp_s, ReadInt);
  if Length(cp_s) > 0 then
    ReadCode(cp_s[1], Length(cp_s));
  // a literal of one character is a CHAR
  if Length(cp_s) = 1 then
    PushChar(cp_s[1])
  else
    PushText(cp_s);
end;

procedure TScript.RTFuncLiteral_PushFloat;
begin
  PushFloat(ReadExtended);
end;

procedure TScript.RTLProc_InitLocalVars;
var
  cp_i: integer;
begin
  cp_i:= ReadInt;
  cp_i64 := FPos;
  try
    FPos := cp_i;
    cp_i := ReadInt;
    cp_ct := Length(FHeap);
    SetLength(FHeap, cp_ct+1+cp_i);
    FHeap[cp_ct]._Index := -1;
    Inc(cp_ct);
    if cp_i > 0 then
      for cp_i := 0 to cp_i-1 do
      begin
        cp_j := ReadInt;
        FHeap[cp_ct+cp_i]._Index := cp_j;
        FHeap[cp_ct+cp_i]._Var := FVariables[cp_j];
        Finalize(FVariables[cp_j]);
        FillChar(FVariables[cp_j], sizeof(TPluginVar), #0);
        FVariables[cp_j].Kind := FHeap[cp_ct+cp_i]._Var.Kind;
      end;
  finally
    FPos := cp_i64;
  end;
end;

procedure TScript.RTFunc_PushOPNeg;
begin
  with PopVar^ do
    case Kind of
      vkChar: PushChar(Char(256 - Ord(C_Value)));
      vkByte: PushOrdinal(-Integer(B_Value));
      vkWord: PushOrdinal(-Integer(W_Value));
      vkLongWord: PushOrdinal(-Int64(L_Value));
      vkSigQWord: PushOrdinal(-SQ_Value);
      vkQWord: PushInt(IntNeg(IntOfQWord(Q_Value)));
      vkSigByte: PushOrdinal(-SB_Value);
      vkSigWord: PushOrdinal(-SW_Value);
      vkSigLongWord: PushOrdinal(-SL_Value);
      vkSingle: PushFloat(-FS_Value);
      vkExtended: PushFloat(-FE_Value);
      vkDouble: PushFloat(-FD_Value);
    else
      TypeMismatchError;
    end;
end;

{ the short way of the operators below: takes the two values from the stack if
  both are integers with a place in an Int64, otherwise they stay there and
  AnyOP... does it, with texts, floats, QWORDs and the errors }
function TScript.PopInts(out a, b: Int64): Boolean;

  function Get(const V: TPluginVar; out n: Int64): Boolean; inline;
  begin
    Result := True;
    case V.Kind of
      vkByte: n := V.B_Value;
      vkWord: n := V.W_Value;
      vkLongWord: n := V.L_Value;
      vkSigQWord: n := V.SQ_Value;
      vkSigByte: n := V.SB_Value;
      vkSigWord: n := V.SW_Value;
      vkSigLongWord: n := V.SL_Value;
    else
      Result := False;
    end;
  end;

begin
  Result := (FStackPointer >= 2) and Get(FStack[FStackPointer - 2], a) and
    Get(FStack[FStackPointer - 1], b);
  if Result then
    Dec(FStackPointer, 2);
end;

procedure TScript.AnyOPAdd;
var
  cp_V1, cp_v: TPluginVar;
begin
  Initialize(cp_V);
  Initialize(cp_V1);
  cp_v1 := PopVar^;
  cp_v := PopVar^;
  if ((cp_v.Kind = vkText) or (cp_v1.Kind = vkText)) or
    ((cp_v.Kind = vkChar) and (cp_v1.Kind = vkChar)) then
    PushText(TextVarValue(cp_v) + TextVarValue(cp_v1))
  else
    if IsQWordOp(cp_v, cp_v1) then
      PushInt(IntAdd(ScriptIntValue(cp_v), ScriptIntValue(cp_v1)))
    else if IsOrdinalVar(cp_v) and IsOrdinalVar(cp_v1) then
      PushOrdinal(OrdinalVarValue(cp_v) + OrdinalVarValue(cp_v1))
    else
      PushFloat(FloatVarValue(cp_v) + FloatVarValue(cp_v1))
end;

procedure TScript.RTFunc_PushOPAdd;
var
  a, b: Int64;
begin
  if PopInts(a, b) then
    PushOrdinal(a + b)
  else
    AnyOPAdd;
end;

procedure TScript.AnyOPSub;
var
  cp_V1, cp_v: TPluginVar;
begin
  Initialize(cp_V);
  Initialize(cp_V1);
  cp_v1 := PopVar^;
  cp_v := PopVar^;
  if IsQWordOp(cp_v, cp_v1) then
    PushInt(IntSub(ScriptIntValue(cp_v), ScriptIntValue(cp_v1)))
  else if IsOrdinalVar(cp_v) and IsOrdinalVar(cp_v1) then
    PushOrdinal(OrdinalVarValue(cp_v) - OrdinalVarValue(cp_v1))
  else
    PushFloat(FloatVarValue(cp_v) - FloatVarValue(cp_v1))
end;

procedure TScript.RTFunc_PushOPSub;
var
  a, b: Int64;
begin
  if PopInts(a, b) then
    PushOrdinal(a - b)
  else
    AnyOPSub;
end;

procedure TScript.AnyOPMul;
var
  cp_V1, cp_v: TPluginVar;
begin
  Initialize(cp_V);
  Initialize(cp_V1);
  cp_v1 := PopVar^;
  cp_v := PopVar^;
  if (cp_v.Kind = vkText) then
    PushText(StrDup(TextVarValue(cp_v), CountVarValue(cp_v1)))
  else
    if IsQWordOp(cp_v, cp_v1) then
      PushInt(IntMul(ScriptIntValue(cp_v), ScriptIntValue(cp_v1)))
    else if IsOrdinalVar(cp_v) and IsOrdinalVar(cp_v1) then
      PushOrdinal(OrdinalVarValue(cp_v) * OrdinalVarValue(cp_v1))
    else
      PushFloat(FloatVarValue(cp_v) * FloatVarValue(cp_v1))
end;

procedure TScript.RTFunc_PushOPMul;
var
  a, b: Int64;
begin
  if PopInts(a, b) then
    PushOrdinal(a * b)
  else
    AnyOPMul;
end;

procedure TScript.RTFunc_PushOPIntDiv;
var
  cp_V1, cp_v: TPluginVar;
begin
  Initialize(cp_V);
  Initialize(cp_V1);
  cp_v1 := PopVar^;
  cp_v := PopVar^;
  if IsQWordOp(cp_v, cp_v1) then
    PushInt(IntDiv(ScriptIntValue(cp_v), ScriptIntValue(cp_v1)))
  else
    PushOrdinal(OrdinalVarValue(cp_v) div OrdinalVarValue(cp_v1));
end;

procedure TScript.RTFunc_PushOPFloatDiv;
var
  cp_v: TPluginVar;
begin
  Initialize(cp_V);
  cp_v := PopVar^;
  PushFloat(PopFloat / FloatVarValue(cp_v));
end;

procedure TScript.RTFunc_PushOPLogNot;
var
  cp_v: TPluginVar;
begin
  Initialize(cp_V);
  cp_v := PopVar^;
  if IsOrdinalVar(cp_v) then
  begin
    if OrdinalVarValue(cp_v) <> 0 then
      PushOrdinal(0)
    else
      PushOrdinal(1)
  end
  else
  begin
    if FloatVarValue(cp_v) <> 0 then
      PushOrdinal(0)
    else
      PushOrdinal(1)
  end;
end;

procedure TScript.RTFunc_PushOPAnd;
var
  cp_V1, cp_v: TPluginVar;
begin
  Initialize(cp_V);
  Initialize(cp_V1);
  cp_v1 := PopVar^;
  cp_v := PopVar^;
  if IsQWordOp(cp_v, cp_v1) then
    PushQWord(QWord(OrdinalVarValue(cp_v)) and QWord(OrdinalVarValue(cp_v1)))
  else
    PushOrdinal(OrdinalVarValue(cp_v) and OrdinalVarValue(cp_v1));
end;

procedure TScript.RTFunc_PushOPOr;
var
  cp_V1, cp_v: TPluginVar;
begin
  Initialize(cp_V);
  Initialize(cp_V1);
  cp_v1 := PopVar^;
  cp_v := PopVar^;
  if IsQWordOp(cp_v, cp_v1) then
    PushQWord(QWord(OrdinalVarValue(cp_v)) or QWord(OrdinalVarValue(cp_v1)))
  else
    PushOrdinal(OrdinalVarValue(cp_v) or OrdinalVarValue(cp_v1));
end;

procedure TScript.RTFunc_PushOPXor;
var
  cp_V1, cp_v: TPluginVar;
begin
  Initialize(cp_V);
  Initialize(cp_V1);
  cp_v1 := PopVar^;
  cp_v := PopVar^;
  if IsQWordOp(cp_v, cp_v1) then
    PushQWord(QWord(OrdinalVarValue(cp_v)) xor QWord(OrdinalVarValue(cp_v1)))
  else
    PushOrdinal(OrdinalVarValue(cp_v) xor OrdinalVarValue(cp_v1));
end;

procedure TScript.RTFunc_PushOPMod;
var
  cp_V1, cp_v: TPluginVar;
begin
  Initialize(cp_V);
  Initialize(cp_V1);
  cp_v1 := PopVar^;
  cp_v := PopVar^;
  if IsQWordOp(cp_v, cp_v1) then
    PushInt(IntMod(ScriptIntValue(cp_v), ScriptIntValue(cp_v1)))
  else
    PushOrdinal(OrdinalMod(OrdinalVarValue(cp_v), OrdinalVarValue(cp_v1)));
end;

procedure TScript.RTFunc_PushOPRol;
var
  cp_V1, cp_v: TPluginVar;
begin
  Initialize(cp_V);
  Initialize(cp_V1);
  cp_v1 := PopVar^;
  cp_v := PopVar^;
  if cp_v.Kind = vkQWord then
    PushQWord(cp_v.Q_Value shl OrdinalVarValue(cp_v1))
  else
    PushOrdinal(OrdinalVarValue(cp_v) shl OrdinalVarValue(cp_v1));
end;

procedure TScript.RTFunc_PushOPRor;
var
  cp_V1, cp_v: TPluginVar;
begin
  Initialize(cp_V);
  Initialize(cp_V1);
  cp_v1 := PopVar^;
  cp_v := PopVar^;
  if cp_v.Kind = vkQWord then
    PushQWord(cp_v.Q_Value shr OrdinalVarValue(cp_v1))
  else
    PushOrdinal(OrdinalVarValue(cp_v) shr OrdinalVarValue(cp_v1));
end;

procedure TScript.AnyOPEq;
var
  cp_V1, cp_v: TPluginVar;
begin
  Initialize(cp_V);
  Initialize(cp_V1);
  cp_v1 := PopVar^;
  cp_v := PopVar^;
  if ((cp_v.Kind = vkText) or (cp_v1.Kind = vkText)) then
  begin
    if TextVarValue(cp_v) = TextVarValue(cp_v1) then
      PushOrdinal(1)
    else
      PushOrdinal(0);
  end
  else
  if IsOrdinalVar(cp_v) and IsOrdinalVar(cp_v1) then
  begin
    if IntCompare(ScriptIntValue(cp_v), ScriptIntValue(cp_v1)) = 0 then
      PushOrdinal(1)
    else
      PushOrdinal(0);
  end
  else
  begin
    if FloatVarValue(cp_v) = FloatVarValue(cp_v1) then
      PushOrdinal(1)
    else
      PushOrdinal(0);
  end;
end;

procedure TScript.RTFunc_PushOPEq;
var
  a, b: Int64;
begin
  if PopInts(a, b) then
    PushOrdinal(Ord(a = b))
  else
    AnyOPEq;
end;

procedure TScript.AnyOPNeq;
var
  cp_V1, cp_v: TPluginVar;
begin
  Initialize(cp_V);
  Initialize(cp_V1);
  cp_v1 := PopVar^;
  cp_v := PopVar^;
  if ((cp_v.Kind = vkText) or (cp_v1.Kind = vkText)) then
  begin
    if TextVarValue(cp_v) <> TextVarValue(cp_v1) then
      PushOrdinal(1)
    else
      PushOrdinal(0);
  end
  else
  if IsOrdinalVar(cp_v) and IsOrdinalVar(cp_v1) then
  begin
    if IntCompare(ScriptIntValue(cp_v), ScriptIntValue(cp_v1)) <> 0 then
      PushOrdinal(1)
    else
      PushOrdinal(0);
  end
  else
  begin
    if FloatVarValue(cp_v) <> FloatVarValue(cp_v1) then
      PushOrdinal(1)
    else
      PushOrdinal(0);
  end;
end;

procedure TScript.RTFunc_PushOPNeq;
var
  a, b: Int64;
begin
  if PopInts(a, b) then
    PushOrdinal(Ord(a <> b))
  else
    AnyOPNeq;
end;

procedure TScript.AnyOPLt;
var
  cp_V1, cp_v: TPluginVar;
begin
  Initialize(cp_V);
  Initialize(cp_V1);
  cp_v1 := PopVar^;
  cp_v := PopVar^;
  if ((cp_v.Kind = vkText) or (cp_v1.Kind = vkText)) then
  begin
    if TextVarValue(cp_v) < TextVarValue(cp_v1) then
      PushOrdinal(1)
    else
      PushOrdinal(0);
  end
  else
  if IsOrdinalVar(cp_v) and IsOrdinalVar(cp_v1) then
  begin
    if IntCompare(ScriptIntValue(cp_v), ScriptIntValue(cp_v1)) < 0 then
      PushOrdinal(1)
    else
      PushOrdinal(0);
  end
  else
  begin
    if FloatVarValue(cp_v) < FloatVarValue(cp_v1) then
      PushOrdinal(1)
    else
      PushOrdinal(0);
  end;
end;

procedure TScript.RTFunc_PushOPLt;
var
  a, b: Int64;
begin
  if PopInts(a, b) then
    PushOrdinal(Ord(a < b))
  else
    AnyOPLt;
end;

procedure TScript.AnyOPGt;
var
  cp_V1, cp_v: TPluginVar;
begin
  Initialize(cp_V);
  Initialize(cp_V1);
  cp_v1 := PopVar^;
  cp_v := PopVar^;
  if ((cp_v.Kind = vkText) or (cp_v1.Kind = vkText)) then
  begin
    if TextVarValue(cp_v) > TextVarValue(cp_v1) then
      PushOrdinal(1)
    else
      PushOrdinal(0);
  end
  else
  if IsOrdinalVar(cp_v) and IsOrdinalVar(cp_v1) then
  begin
    if IntCompare(ScriptIntValue(cp_v), ScriptIntValue(cp_v1)) > 0 then
      PushOrdinal(1)
    else
      PushOrdinal(0);
  end
  else
  begin
    if FloatVarValue(cp_v) > FloatVarValue(cp_v1) then
      PushOrdinal(1)
    else
      PushOrdinal(0);
  end;
end;

procedure TScript.RTFunc_PushOPGt;
var
  a, b: Int64;
begin
  if PopInts(a, b) then
    PushOrdinal(Ord(a > b))
  else
    AnyOPGt;
end;

procedure TScript.AnyOPLEq;
var
  cp_V1, cp_v: TPluginVar;
begin
  Initialize(cp_V);
  Initialize(cp_V1);
  cp_v1 := PopVar^;
  cp_v := PopVar^;
  if ((cp_v.Kind = vkText) or (cp_v1.Kind = vkText)) then
  begin
    if TextVarValue(cp_v) <= TextVarValue(cp_v1) then
      PushOrdinal(1)
    else
      PushOrdinal(0);
  end
  else
  if IsOrdinalVar(cp_v) and IsOrdinalVar(cp_v1) then
  begin
    if IntCompare(ScriptIntValue(cp_v), ScriptIntValue(cp_v1)) <= 0 then
      PushOrdinal(1)
    else
      PushOrdinal(0);
  end
  else
  begin
    if FloatVarValue(cp_v) <= FloatVarValue(cp_v1) then
      PushOrdinal(1)
    else
      PushOrdinal(0);
  end;
end;

procedure TScript.RTFunc_PushOPLEq;
var
  a, b: Int64;
begin
  if PopInts(a, b) then
    PushOrdinal(Ord(a <= b))
  else
    AnyOPLEq;
end;

procedure TScript.AnyOPGEq;
var
  cp_V1, cp_v: TPluginVar;
begin
  Initialize(cp_V);
  Initialize(cp_V1);
  cp_v1 := PopVar^;
  cp_v := PopVar^;
  if ((cp_v.Kind = vkText) or (cp_v1.Kind = vkText)) then
  begin
    if TextVarValue(cp_v) >= TextVarValue(cp_v1) then
      PushOrdinal(1)
    else
      PushOrdinal(0);
  end
  else
  if IsOrdinalVar(cp_v) and IsOrdinalVar(cp_v1) then
  begin
    if IntCompare(ScriptIntValue(cp_v), ScriptIntValue(cp_v1)) >= 0 then
      PushOrdinal(1)
    else
      PushOrdinal(0);
  end
  else
  begin
    if FloatVarValue(cp_v) >= FloatVarValue(cp_v1) then
      PushOrdinal(1)
    else
      PushOrdinal(0);
  end;
end;

procedure TScript.RTFunc_PushOPGEq;
var
  a, b: Int64;
begin
  if PopInts(a, b) then
    PushOrdinal(Ord(a >= b))
  else
    AnyOPGEq;
end;

procedure TScript.RTFunc_PushOPPower;
var
  cp_V1, cp_v: TPluginVar;
begin
  Initialize(cp_V);
  Initialize(cp_V1);
  cp_v1 := PopVar^;
  cp_v := PopVar^;
  if IsQWordOp(cp_v, cp_v1) and not ScriptIntValue(cp_v1).Neg then
    PushInt(IntPow(ScriptIntValue(cp_v), ScriptIntValue(cp_v1).Mag))
  else if IsOrdinalVar(cp_v) and IsOrdinalVar(cp_v1) then
    PushOrdinal(OrdinalPower(OrdinalVarValue(cp_v), OrdinalVarValue(cp_v1)))
  else
    PushFloat(F80Power(FloatVarValue(cp_v), FloatVarValue(cp_v1)));
end;

procedure TScript.RTFunc_PushVarSelf;
begin
  PushToStack(FVariables[ReadInt]);
end;

procedure TScript.RTFunc_PushVarRef;
var
  cp_v: TPluginVar;
begin
  Initialize(cp_V);
  with cp_v do
  begin
    Kind := vkVarRef;
    R_Value := @FVariables[ReadInt];
    _Tag.HasTag := False;
    T_Value := '';
  end;
  PushToStack(cp_v);
end;

procedure TScript.RTFunc_PushVarStruct;
var
  cp_V: TPluginVar;
  cp_vk: TPluginVarKind;
  cp_Len, cp_pos: Integer;
begin
  with FVariables[ReadInt] do
  begin
    if Kind <> vkText then
      TypeMismatchError;
    ReadCode(cp_vk, sizeof(cp_vk));
    cp_Len := ReadInt;
    cp_Pos := ReadInt;
    Initialize(cp_V);
    FillChar(cp_V, sizeof(cp_V),0);
    if (cp_pos + cp_len) > Length(T_Value) then
      TypeMismatchError;
    cp_V.Kind := cp_vk;
    if cp_vk = vkText then
    begin
      SetLength(cp_V.T_Value, cp_len);
      Move(T_Value[cp_pos+1], cp_V.T_Value[1], cp_len);
    end
    else
      Move(T_Value[cp_pos+1], cp_V.C_Value, cp_len);
  end;
  PushToStack(cp_V);
end;


procedure TScript.RTLProc_StartUp;
begin
  ClearVariables(FHeap);
  cp_i := ReadInt;
  if cp_i <> -1 then
    _Loop(cp_i, 1, FArgC, False);
end;

procedure TScript.RTFuncFunc_External;
var
  fcp_Params: TPluginVars;
  fcp_i: integer;
begin
  Fcp_Params := nil;
  try
    PopVars(Fcp_Params, ReadInt);
    fcp_i := ReadInt - 1 - fk_Last;
    PushToStack(DoExternalFunction(fcp_i, Fcp_Params));
  finally
    ClearVariables(fcp_Params);
  end;
end;

{ calls a function of a dll (the windows x64 convention) with the given parameters, all of
  them integers or pointers; returns what the function returns in rax }
{$IFNDEF CPUX86_64}
  {$FATAL Tiny Hexer is built for Win64 only}
{$ENDIF}
{$ASMMODE INTEL}
function CallDllProc(Proc: Pointer; const Args: array of PtrUInt; Count: PtrInt): PtrUInt; assembler; nostackframe;
asm
  // rcx = Proc, rdx = @Args[0], r8 = High(Args) (open array), r9 = Count
  push rbp
  mov rbp, rsp
  push rsi
  push rdi
  mov r10, rcx
  mov rsi, rdx
  mov rdi, r9
  // stack for the parameters, at least the 4 of the register home area,
  // rsp stays 16 byte aligned
  mov rax, rdi
  cmp rax, 4
  jge @@room
  mov rax, 4
@@room:
  shl rax, 3
  add rax, 15
  and rax, -16
  sub rsp, rax
  xor rcx, rcx
@@copy:
  cmp rcx, rdi
  jge @@regs
  mov rax, [rsi + rcx * 8]
  mov [rsp + rcx * 8], rax
  inc rcx
  jmp @@copy
@@regs:
  // the first four in registers; also in xmm0..3, a float would be there
  mov rcx, [rsp]
  mov rdx, [rsp + 8]
  mov r8, [rsp + 16]
  mov r9, [rsp + 24]
  movq xmm0, rcx
  movq xmm1, rdx
  movq xmm2, r8
  movq xmm3, r9
  call r10
  lea rsp, [rbp - 16]
  pop rdi
  pop rsi
  pop rbp
end;

procedure TScript.RTFuncFunc_CallDll;
var
  i: integer;
  APtr: Pointer;
  A2: WORD;
  A4: DWORD;
  A4Float: Single;
  PC: PChar;
  cp_v: TPluginVar;
  fcp_Params: TPluginVars;
  adr:pointer;
  Args: array of PtrUInt; // the parameters, the first one first
begin
  // the number of parameters is fixed
  // function
  Initialize(cp_V);
  ClearVariable(cp_V);
  fcp_Params := nil;
  try
    with FCallDllParams[ReadInt] do
    begin
      PopVars(Fcp_Params, Length(ParamTypes));
      // load the dll
      with FLoadedCallDlls[DllIndex] do
      begin
        DllForScript(DllName, DllFuncName, HDLL);
        if HDLL = 0 then
          RaiseLastOSError;
      end;
      if ProcAddr = nil then
      begin
        if FuncIndex > 0 then
          // by its number in the dll
          ProcAddr := GetProcAddress(FLoadedCallDlls[DllIndex].HDLL, PChar(PtrUInt(FuncIndex)))
        else
          ProcAddr := GetProcAddress(FLoadedCallDlls[DllIndex].HDLL, PChar(DllFuncName));
      end;
      if ProcAddr = nil then
        raise EPlugin.Create_ErrorFmt(STR_SCRIPT_ERR_DLLFUNC, [FuncName, DllFuncName, FLoadedCallDlls[DllIndex].DllName], SCRIPT_ERR_DLLFUNC, FErrorLine);
      SetLength(Args, Length(ParamTypes));
      if Bool(Length(ParamTypes)) then
        for i := Pred(Length(ParamTypes)) downto 0
        do
          with ParamTypes[i], Fcp_Params[i] do
            if ByVal then
            begin
              case ParamType of
                vkText:
                begin
                  case Kind of
                    vkText:
                    begin
                      if (ParamLen <> 0) and (Length(T_Value) <> ParamLen) then
                        TypeMismatchError;
                      // an own copy: a function that writes into its argument must not
                      // change other variables sharing the text, or a constant
                      UniqueString(T_Value);
                      APtr := PChar(T_Value);
                      Args[i] := PtrUInt(APtr);
                    end;
                    // a text of one character
                    vkChar:
                    begin
                      if not (ParamLen in [0..1]) then
                        TypeMismatchError;
                      T_Value := C_Value;
                      UniqueString(T_Value);
                      APtr := PChar(T_Value);
                      Args[i] := PtrUInt(APtr);
                    end;
                    vkNone:
                    begin
                      APtr := nil;
                      Args[i] := PtrUInt(APtr);
                    end;
                  else
                    TypeMisMatchError;
                  end;
                end;
                vkWord, vkSigWord:
                begin
                  A2 := WORD(OrdinalVarValue(Fcp_Params[i]));
                  Args[i] := PtrUInt(A2);
                end;
                vkLongWord, vkSigLongWord:
                begin
                  A4 := DWORD(OrdinalVarValue(Fcp_Params[i]));
                  Args[i] := PtrUInt(A4);
                end;
                vkSingle:
                begin
                  A4Float := F80ToSingle(FloatVarValue(Fcp_Params[i]));
                  Args[i] := PDWORD(@A4Float)^;
                end;
              else
                TypeMismatchError;
              end;
            end
            else
            begin
              if (Kind <> vkVarRef) or (R_Value = nil) or (R_Value^.Kind <> ParamType) then
                TypeMismatchError;
              with R_Value^ do
                case ParamType of
                  vktext:
                  begin
                    // the function gets what the script has in it
                    if ParamLen <> 0 then
                    begin
                      if Length(T_Value) > ParamLen then
                        TypeMismatchError;
                      T_Value := T_Value + StringOfChar(#0, ParamLen - Length(T_Value));
                    end;
                    UniqueString(T_Value);
                    APtr := PChar(T_Value);
                  end;
                  vkChar: APtr := @C_Value;
                  vkByte: APtr := @B_Value;
                  vkWord: APtr := @W_Value;
                  vkLongWord: APtr := @L_Value;
                  vkSigQWord: APtr := @SQ_Value;
                  vkQWord: APtr := @Q_Value;
                  vkDouble: APtr := @FD_Value;
                  vkSingle: APtr := @FS_Value;
                  vkExtended: APtr := @FE_Value;
                  vkSigByte: APtr := @SB_Value;
                  vkSigWord: APtr := @SW_Value;
                  vkSigLongWord: APtr := @SL_Value;
                else
                  TypeMismatchError;
                end;
              Args[i] := PtrUInt(APtr);
            end;
      cp_V.Kind := ReturnType;
      adr := Pointer(CallDllProc(ProcAddr, Args, Length(Args)));
      case ReturnType of
        vkText:
        begin
          PC := adr;
          if PC = nil then
            cp_V.T_Value := ''
          else if ReturnLen > 0 then
            SetString(cp_V.T_Value, PC, ReturnLen)
          else
            SetString(cp_V.T_Value, PC, StrLen(PC));
        end;
        vkChar: cp_V.C_Value := Char(PtrUInt(adr));
        vkByte: cp_V.B_Value := Byte(PtrUInt(adr));
        vkWord: cp_V.W_Value := Word(PtrUInt(adr));
        vkLongWord: cp_V.L_Value := LongWord(adr);
        vkSigByte: cp_V.SB_Value := ShortInt(PtrUInt(adr));
        vkSigWord: cp_V.SW_Value := SmallInt(PtrUInt(adr));
        vkSigLongWord: cp_V.SL_Value := LongInt(adr);
      end;
      PushToStack(cp_v);
    end;
  finally
    ClearVariables(fcp_Params);
  end;
end;

procedure TScript.RTFuncFunc_Internal;
var
  i: integer;
begin
  i := ReadInt;
  FFuncTable[i];
end;

procedure TScript.RTFuncLiteral_PushNull;
var
  cp_V: TPluginVar;
begin
  Initialize(cp_V);
  ClearVariable(cp_v);
  PushToStack(cp_v);
end;

procedure TScript.RTFunc_PushVarLOOP;
begin
  PushOrdinal(FLoopIndex);
end;

procedure TScript.RTProc_LOOP_Global;
var
  n: Int64;
begin
  n := PopOrdinal;
  cp_ct := ReadInt;
  if n > 0 then
    _Loop(cp_ct, n, FARGC, False);
end;

procedure TScript.RTProc_CALL_Global;
begin
  cp_ct := ReadInt;
  _Loop(ReadInt, 1, cp_ct, False);
end;

procedure TScript.RTLProc_VarCount;
begin
  SetLength(FVariables, ReadInt);
end;

procedure TScript.RTLProc_InitVar;
var
  cp_vk: TPluginVarKind;
  cp_Len: integer;
begin
  cp_ct := ReadInt;
  ReadCode(cp_vk, sizeof(cp_vk));
  FVariables[cp_ct].Kind := cp_vk;
  if cp_vk = vkFile then
    FVariables[cp_ct].F_Value := -1;
  cp_Len := ReadInt;
  if (cp_vk = vkText) and (cp_Len > 0) then
    SetLength(FVariables[cp_ct].T_Value, cp_len);
end;

procedure TScript.RTProc_FILEREAD_1B;
begin
  with FVariables[Readint] do
    CheckRead(PopFile, C_Value, sizeof(C_Value));
end;

procedure TScript.RTProc_FILEREAD_2B;
begin
  with FVariables[Readint] do
    CheckRead(PopFile, W_Value, sizeof(W_Value));
end;

procedure TScript.RTProc_FILEREAD_4B;
begin
  with FVariables[Readint] do
    CheckRead(PopFile, L_Value, sizeof(L_Value));
end;

procedure TScript.RTProc_FILEREAD_8B;
begin
  with FVariables[Readint] do
    CheckRead(PopFile, SQ_Value, sizeof(SQ_Value));
end;

procedure TScript.RTProc_FILEREAD_Text;
begin
  ReadFileBufferText(PopFile, FVariables[Readint].T_Value, -1);
end;

procedure TScript.RTProc_FILEREAD_10B;
begin
  with FVariables[Readint] do
    CheckRead(PopFile, FE_Value, sizeof(FE_Value));
end;

procedure TScript.RTProc_FILEREAD_1B_Len;
begin
  cp_i := PopCount;
  CheckMaxRead(PopFile, FVariables[Readint].C_Value, cp_i, sizeof(Char))
end;

procedure TScript.RTProc_FILEREAD_2B_Len;
begin
  cp_i := PopCount;
  CheckMaxRead(PopFile, FVariables[Readint].W_Value, cp_i, sizeof(Word))
end;

procedure TScript.RTProc_FILEREAD_4B_Len;
begin
  cp_i := PopCount;
  CheckMaxRead(PopFile, FVariables[Readint].L_Value, cp_i, sizeof(DWORD))
end;

procedure TScript.RTProc_FILEREAD_8B_Len;
begin
  cp_i := PopCount;
  CheckMaxRead(PopFile, FVariables[Readint].SQ_Value, cp_i, sizeof(Int64))
end;

procedure TScript.RTProc_FILEREAD_Text_Len;
begin
  cp_i := PopCount;
  cp_i64 := PopFile;
  if ReadFileBufferText(cp_i64, FVariables[Readint].T_Value, cp_i) <> cp_i
  then
    CheckReadError(cp_i64);
end;

procedure TScript.RTProc_FILEREAD_1B_Tag;
begin
  cp_i64 := PopFile;
  with FVariables[Readint] do
  begin
    _Tag.HasTag := True;
    _Tag.Pos := DoSeekFile(cp_i64, 0, FILE_CURRENT);
    CheckRead(cp_i64, C_Value, sizeof(C_Value));
    _Tag.Len := sizeof(C_Value);
  end;
end;

procedure TScript.RTProc_FILEREAD_2B_Tag;
begin
  cp_i64 := PopFile;
  with FVariables[Readint] do
  begin
    _Tag.HasTag := True;
    _Tag.Pos := DoSeekFile(cp_i64, 0, FILE_CURRENT);
    CheckRead(cp_i64, W_Value, sizeof(W_Value));
    _Tag.Len := sizeof(W_Value);
  end;
end;

procedure TScript.RTProc_FILEREAD_4B_Tag;
begin
  cp_i64 := PopFile;
  with FVariables[Readint] do
  begin
    _Tag.HasTag := True;
    _Tag.Pos := DoSeekFile(cp_i64, 0, FILE_CURRENT);
    CheckRead(cp_i64, L_Value, sizeof(L_Value));
    _Tag.Len := sizeof(L_Value);
  end;
end;

procedure TScript.RTProc_FILEREAD_8B_Tag;
begin
  cp_i64 := PopFile;
  with FVariables[Readint] do
  begin
    _Tag.HasTag := True;
    _Tag.Pos := DoSeekFile(cp_i64, 0, FILE_CURRENT);
    CheckRead(cp_i64, SQ_Value, sizeof(SQ_Value));
    _Tag.Len := sizeof(SQ_Value);
  end;
end;

procedure TScript.RTProc_FILEREAD_Text_Tag;
begin
  cp_i64 := PopFile;
  with FVariables[Readint] do
  begin
    _Tag.HasTag := True;
    _Tag.Pos := DoSeekFile(cp_i64, 0, FILE_CURRENT);
    ReadFileBufferText(cp_i64, T_Value, -1);
    _Tag.Len := Length(T_Value);
  end;
end;

procedure TScript.RTProc_FILEREAD_10B_Tag;
begin
  cp_i64 := PopFile;
  with FVariables[Readint] do
  begin
    _Tag.HasTag := True;
    _Tag.Pos := DoSeekFile(cp_i64, 0, FILE_CURRENT);
    CheckRead(cp_i64, FE_Value, sizeof(FE_Value));
    _Tag.Len := sizeof(FE_Value);
  end;
end;

procedure TScript.RTProc_FILEREAD_1B_Len_Tag;
begin
  cp_i := PopCount;
  cp_i64 := PopFile;
  with FVariables[Readint] do
  begin
    _Tag.HasTag := True;
    _Tag.Pos := DoSeekFile(cp_i64, 0, FILE_CURRENT);
    _Tag.Len := cp_i;
    CheckMaxRead(cp_i64, C_Value, cp_i, sizeof(C_Value));
  end;
end;

procedure TScript.RTProc_FILEREAD_2B_Len_Tag;
begin
  cp_i := PopCount;
  cp_i64 := PopFile;
  with FVariables[Readint] do
  begin
    _Tag.HasTag := True;
    _Tag.Pos := DoSeekFile(cp_i64, 0, FILE_CURRENT);
    _Tag.Len := cp_i;
    CheckMaxRead(cp_i64, W_Value, cp_i, sizeof(W_Value));
  end;
end;

procedure TScript.RTProc_FILEREAD_4B_Len_Tag;
begin
  cp_i := PopCount;
  cp_i64 := PopFile;
  with FVariables[Readint] do
  begin
    _Tag.HasTag := True;
    _Tag.Pos := DoSeekFile(cp_i64, 0, FILE_CURRENT);
    _Tag.Len := cp_i;
    CheckMaxRead(cp_i64, L_Value, cp_i, sizeof(L_Value));
  end;
end;

procedure TScript.RTProc_FILEREAD_8B_Len_Tag;
begin
  cp_i := PopCount;
  cp_i64 := PopFile;
  with FVariables[Readint] do
  begin
    _Tag.HasTag := True;
    _Tag.Pos := DoSeekFile(cp_i64, 0, FILE_CURRENT);
    _Tag.Len := cp_i;
    CheckMaxRead(cp_i64, SQ_Value, cp_i, sizeof(SQ_Value));
  end;
end;

procedure TScript.RTProc_FILEREAD_Text_Len_Tag;
begin
  cp_i := PopCount;
  cp_i64 := PopFile;
  with FVariables[Readint] do
  begin
    _Tag.HasTag := True;
    _Tag.Pos := DoSeekFile(cp_i64, 0, FILE_CURRENT);
    _Tag.Len := cp_i;
    if ReadFileBufferText(cp_i64, T_Value, cp_i) <> cp_i then
      CheckReadError(cp_i64);
  end;
end;

procedure TScript.RTProc_FILEREADBE_2B;
begin
  BECheckRead(PopFile, FVariables[Readint].W_Value, 2);
end;

procedure TScript.RTProc_FILEREADBE_4B;
begin
  BECheckRead(PopFile, FVariables[Readint].L_Value, 4);
end;

procedure TScript.RTProc_FILEREADBE_8B;
begin
  BECheckRead(PopFile, FVariables[Readint].SQ_Value, 8);
end;

procedure TScript.RTProc_FILEREADBE_10B;
begin
  BECheckRead(PopFile, FVariables[Readint].FE_Value, 10);
end;

procedure TScript.RTProc_FILEREADBE_2B_Tag;
begin
  cp_i64 := PopFile;
  with FVariables[Readint] do
  begin
    _Tag.HasTag := True;
    _Tag.Pos := DoSeekFile(cp_i64, 0, FILE_CURRENT);
    _Tag.Len := sizeof(W_Value);
    BECheckRead(cp_i64, W_Value, 2);
  end;
end;

procedure TScript.RTProc_FILEREADBE_4B_Tag;
begin
  cp_i64 := PopFile;
  with FVariables[Readint] do
  begin
    _Tag.HasTag := True;
    _Tag.Pos := DoSeekFile(cp_i64, 0, FILE_CURRENT);
    _Tag.Len := sizeof(L_Value);
    BECheckRead(cp_i64, L_Value, 4);
  end;
end;

procedure TScript.RTProc_FILEREADBE_8B_Tag;
begin
  cp_i64 := PopFile;
  with FVariables[Readint] do
  begin
    _Tag.HasTag := True;
    _Tag.Pos := DoSeekFile(cp_i64, 0, FILE_CURRENT);
    _Tag.Len := sizeof(SQ_Value);
    BECheckRead(cp_i64, SQ_Value, 8);
  end;
end;

procedure TScript.RTProc_FILEREADBE_10B_Tag;
begin
  cp_i64 := PopFile;
  with FVariables[Readint] do
  begin
    _Tag.HasTag := True;
    _Tag.Pos := DoSeekFile(cp_i64, 0, FILE_CURRENT);
    _Tag.Len := sizeof(FE_Value);
    BECheckRead(cp_i64, FE_Value, 10);
  end;
end;

procedure TScript.RTProc_FILEREADTEXTLINE_Tag;
begin
  cp_i64 := PopFile;
  with FVariables[Readint] do
  begin
    _Tag.HasTag := True;
    _Tag.Pos := DoSeekFile(cp_i64, 0, FILE_CURRENT);
    ReadFileBufferTextLine(cp_i64, T_Value, False);
    _Tag.Len := Length(T_Value);
  end;
end;

procedure TScript.RTProc_FILESEEK_View;
var
  Origin, Distance: Int64;
begin
  Origin := PopOrdinal;
  Distance := PopOrdinal;
  DoSeekFile(PopFile, Distance, Origin);
end;

procedure TScript.RTProc_ERRORHANDLER_None;
begin
  FErrorHandler := -1;
end;

procedure TScript.RTProc_REGWRITE_DeleteKey;
var
  Key: string;
begin
  Key := PopText;
  Reg_DeleteKey(SettingsArea, Key);
end;

procedure TScript.RTProc_REGWRITE_DeleteValue;
begin
  PopVars(Fcp_Params_proc, 2);
  Reg_DeleteValue(SettingsArea, TextVarValue(Fcp_Params_proc[0]),
    TextVarValue(Fcp_Params_proc[1]));
end;

procedure TScript.RTProc_REGWRITE;
var
  Value: string;
begin
  PopVars(Fcp_Params_proc, 3);
  case Fcp_Params_proc[2].Kind of
    vkByte, vkWord, vkLongWord:
      Reg_SetCardinal(SettingsArea, TextVarValue(Fcp_Params_proc[0]),
        TextVarValue(Fcp_Params_proc[1]),
        OrdinalVarValue(Fcp_Params_proc[2]));
  else
    // what does not fit into 32 bits: as text, REGREAD converts it back
    case Fcp_Params_proc[2].Kind of
      vkSigByte, vkSigWord, vkSigLongWord, vkSigQWord, vkQWord:
        Value := OrdinalToStr(Fcp_Params_proc[2]);
      vkSingle, vkDouble, vkExtended:
        Value := Var2Text(Fcp_Params_proc[2]);
    else
      Value := TextVarValue(Fcp_Params_proc[2]);
    end;
    Reg_SetString(SettingsArea, TextVarValue(Fcp_Params_proc[0]),
      TextVarValue(Fcp_Params_proc[1]), Value);
  end;
end;

procedure TScript.RTFunc_PushVarARGC;
begin
  PushOrdinal(FArgC);
end;

procedure TScript.RTFunc_PushTextCall;
var
  cp_j: integer;
begin
  cp_i := ReadInt;
  if FStackPointer < cp_i then
    Error(STR_SCRIPT_ERR_STACK_EMPTY, SCRIPT_ERROR_STACK);
  cp_s := TextVarValue(FStack[FStackPointer-cp_i]);
  cp_ct := FLabelNames.IndexOf(cp_s);
  if cp_ct = -1 then
    UnknownLabel(cp_s)
  else
    cp_ct := PtrInt(FLabelNames.Objects[cp_ct]);
  if cp_i > 1 then
    for cp_j := cp_i-1 downto 1 do
      FStack[FStackPointer-cp_j-1] := FStack[FStackPointer-cp_j];
  Dec(FStackPointer);
  _LoopLocal(cp_ct, 1, cp_i-1, True);
end;

procedure TScript.RTFunc_PushTextCallGlobal;
var
  cp_j: integer;
begin
  cp_i := ReadInt;
  if FStackPointer < cp_i then
    Error(STR_SCRIPT_ERR_STACK_EMPTY, SCRIPT_ERROR_STACK);
  cp_s := TextVarValue(FStack[FStackPointer-cp_i]);
  cp_ct := FLabelNames.IndexOf(cp_s);
  if cp_ct = -1 then
    UnknownLabel(cp_s)
  else
    cp_ct := PtrInt(FLabelNames.Objects[cp_ct]);
  if cp_i > 1 then
    for cp_j := cp_i-1 downto 1 do
      FStack[FStackPointer-cp_j-1] := FStack[FStackPointer-cp_j];
  Dec(FStackPointer);
  _Loop(cp_ct, 1, cp_i-1, True);
end;

procedure TScript.RTFunc_PushPosCall;
begin
  cp_ct := ReadInt;
  _LoopLocal(ReadInt, 1, cp_ct, True);
end;

procedure TScript.RTFunc_PushPosCallGlobal;
begin
  cp_ct := ReadInt;
  _Loop(ReadInt, 1, cp_ct, True);
end;

procedure TScript.RTProc_INC_Char_Param;
begin
  Inc(FVariables[ReadInt].C_Value, PopOrdinal);
end;

procedure TScript.RTProc_INC_Byte_Param;
begin
  Inc(FVariables[ReadInt].B_Value, PopOrdinal);
end;

procedure TScript.RTProc_INC_Word_Param;
begin
  Inc(FVariables[ReadInt].W_Value, PopOrdinal);
end;

procedure TScript.RTProc_INC_DWord_Param;
begin
  Inc(FVariables[ReadInt].L_Value, PopOrdinal);
end;

procedure TScript.RTProc_INC_SigByte_Param;
begin
  Inc(FVariables[ReadInt].SB_Value, PopOrdinal);
end;

procedure TScript.RTProc_INC_SigWord_Param;
begin
  Inc(FVariables[ReadInt].SW_Value, PopOrdinal);
end;

procedure TScript.RTProc_INC_SigDWord_Param;
begin
  Inc(FVariables[ReadInt].SL_Value, PopOrdinal);
end;


procedure TScript.RTProc_INC_SigQWord_Param;
begin
  Inc(FVariables[ReadInt].SQ_Value, PopOrdinal);
end;

procedure TScript.RTProc_INC_QWord_Param;
begin
  Inc(FVariables[ReadInt].Q_Value, PopOrdinal);
end;

procedure TScript.RTProc_INC_Char;
begin
  Inc(FVariables[ReadInt].C_Value, 1);
end;

procedure TScript.RTProc_INC_Byte;
begin
  Inc(FVariables[ReadInt].B_Value, 1);
end;

procedure TScript.RTProc_INC_Word;
begin
  Inc(FVariables[ReadInt].W_Value, 1);
end;

procedure TScript.RTProc_INC_DWord;
begin
  Inc(FVariables[ReadInt].L_Value, 1);
end;

procedure TScript.RTProc_INC_SigByte;
begin
  Inc(FVariables[ReadInt].SB_Value, 1);
end;

procedure TScript.RTProc_INC_SigWord;
begin
  Inc(FVariables[ReadInt].SW_Value, 1);
end;

procedure TScript.RTProc_INC_SigDWord;
begin
  Inc(FVariables[ReadInt].SL_Value, 1);
end;

procedure TScript.RTProc_INC_SigQWord;
begin
  Inc(FVariables[ReadInt].SQ_Value, 1);
end;

procedure TScript.RTProc_INC_QWord;
begin
  Inc(FVariables[ReadInt].Q_Value, 1);
end;

procedure TScript.RTProc_POP_Var;
begin
  CheckAssign(FVariables[Readint], PopVar^);
end;

procedure TScript.RTProc_POP_Spec;
begin
  DoSetVar(ReadInt, PopVar^);
end;

procedure TScript.RTProc_POP_Struct;
var
  cp_ix, cp_pos, cp_len: integer;
  cp_vk: TPluginVarKind;
  cp_v1: TPluginVar;
begin
  cp_ix := ReadInt;
  cp_Pos := ReadInt;
  cp_Len := ReadInt;
  ReadCode(cp_vk, sizeof(cp_vk));
  Initialize(cp_v1);
  FillChar(cp_v1, sizeof(cp_v1),0);
  cp_v1.Kind := cp_vk;
  CheckAssign(cp_v1, PopVar^);
  with FVariables[cp_ix] do
  begin
    if (Kind <> vkText) or ((cp_pos+cp_len) > Length(T_Value)) or (cp_len < 1) then
      TypeMismatchError;
    UniqueString(T_Value);
    if cp_v1.Kind = vkText then
    begin
      FillChar(T_Value[cp_pos+1], cp_len, 0);
      Move(cp_v1.T_value[1], T_Value[cp_pos+1], Min(Length(cp_v1.T_Value), cp_len));
    end
    else
      Move(cp_v1.C_value, T_Value[cp_pos+1], cp_len);
  end;
end;

procedure TScript.RTProc_FILEREADTEXTLINE_Whitespace;
var
  ToWhitespace: Boolean;
begin
  ToWhitespace := PopOrdinal <> 0;
  cp_i64 := PopFile;
  ReadFileBufferTextLine(cp_i64, FVariables[Readint].T_Value, ToWhitespace);
end;

procedure TScript.RTProc_FILEREADTEXTLINE_Tag_Whitespace;
var
  ToWhitespace: Boolean;
begin
  ToWhitespace := PopOrdinal <> 0;
  cp_i64 := PopFile;
  with FVariables[Readint] do
  begin
    _Tag.HasTag := True;
    _Tag.Pos := DoSeekFile(cp_i64, 0, FILE_CURRENT);
    ReadFileBufferTextLine(cp_i64, T_Value, ToWhitespace);
    _Tag.Len := Length(T_Value);
  end;
end;

procedure TScript.ResetCallDlls;
var
  i: integer;
begin
  Finalize(FCallDLLParams);
  FCallDLLParams := nil;
  if Bool(Length(FLoadedCallDlls)) then
    for i := 0 to Pred(Length(FLoadedCallDlls)) do
      with FLoadedCallDlls[i] do
        if HDLL <> 0 then
          FreeLibrary(HDLL);
  Finalize(FLoadedCallDlls);
  FLoadedCallDlls := nil;
end;

function TScript.IndexOfCallDll(const VarName: string): integer;
var
  i: integer;
begin
  Result := -1;
  if Bool(Length(FCallDLLParams)) then
    for i := 0 to Pred(Length(FCallDllParams)) do
      if UpperCase(VarName) = FCallDllParams[i].FuncName then
      begin
        Result := i;
        Break;
      end;
end;

function TScript.AddCallDll(const AFuncName, ADllName, ADllFuncName: string;
  const ADllIndex: integer): integer;
var
  DllI, i: integer;
begin
  DllI := -1;
  if Bool(Length(FLoadedCallDlls)) then
    for i := 0 to Pred(Length(FLoadedCallDlls)) do
      if AnsiCompareFileName(FLoadedCallDlls[i].DllName, ADllName) = 0 then
      begin
        DllI := i;
        Break;
      end;
  if Dlli = -1 then
  begin
    DllI := Length(FLoadedCallDlls);
    SetLength(FLoadedCallDlls, DllI+1);
    Initialize(FLoadedCallDlls[DllI]);
    FLoadedCallDlls[DllI].HDLL := 0;
    FLoadedCallDlls[DllI].DllName := ADllName;
  end;
  Result := Length(FCallDLLParams);
  SetLength(FCallDLLParams, Result+1);
  Initialize(FCallDLLParams[Result]);
  with FCallDLLParams[Result] do
  begin
    DLLIndex := Dlli;
    FuncIndex := ADllIndex;
    FuncName := UpperCase(AFuncName);
    DllFuncName := ADllFuncName;
    ProcAddr :=nil;
    ParamTypes := nil;
    ReturnType := vkNone;
    ReturnLen := 0;
  end;
end;


initialization
  SCRIPT_INCLUDE_PATH := ScriptsSubFolder(SCRIPTS_INC);
  Initialize(_Last_Options);
  _Last_Options.Undo := True;
  _Last_Options.Target := SCRIPT_TYPE_UNKNOWN;
  CommandIndex := NewNameIndex(CompilerCommandNames);
  FunctionIndex := NewNameIndex(_KNOWN_FUNCTIONS);

finalization
  CommandIndex.Free;
  FunctionIndex.Free;

end.

