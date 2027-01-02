(*
  Tiny Hexer - script engine: commands and functions
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

type

  TCompilerCommandKind = (
    // script commands
    cck_ScriptFileName,
    cck_Comment,
    cckCALL,
    cckCONCAT,
    cckCOPYTAGS,
    cckDEBUG,
    cckDEF,
    cckELSE,
    cckEND,
    cckENDIF,
    cckENDLOCAL,
    cckENDWHILE,
    cckERROR,
    cckERRORHANDLER,
    cckEXPRESSION,
    cckEXTERN,
    cckFILECLOSE,
    cckFILEDELETE,
    cckFILEREADLE,
    cckFILEREADBE,
    cckFILEREADTEXTLINE,
    cckFILESEEK,
    cckFILESETPROP,
    cckFILEWRITELE,
    cckFILEWRITEBE,
    cckGOTO,
    cckIF,
    cckIFGOTO,
    cckINC,
    cckLABEL,
    cckLET,
    cckLOCAL,
    cckLOOP,
    cckMSGBOX,
    cckOPTION,
    cckPOP,
    cckPUSH,
    cckREGWRITE,
    cckREPEAT,
    cckRETURN,
    cckSHELL,
    cckSHOWPROGRESS,
    cckTAGVAR,
    cckTEXTBOX,
    cckUNTIL,
    cckVAR,
    cckWHILE,
    cckDLLFUNC,
    cckSTRUCTURE,
    cckLOGWRITE
    );

const
  CompilerCommandNames: array[TCompilerCommandKind] of string = (
    '+SFN',
    '=',
    'CALL',
    'CONCAT',
    'COPYTAGS',
    'DEBUG',
    'DEF',
    'ELSE',
    'END',
    'ENDIF',
    'ENDLOCAL',
    'ENDWHILE',
    'ERROR',
    'ERRORHANDLER',
    'EXPRESSION',
    'EXTERN',
    'FILECLOSE',
    'FILEDELETE',
    'FILEREAD',
    'FILEREADBE',
    'FILEREADTEXTLINE',
    'FILESEEK',
    'FILESETPROP',
    'FILEWRITE',
    'FILEWRITEBE',
    'GOTO',
    'IF',
    'IFGOTO',
    'INC',
    'LABEL',
    'LET',
    'LOCAL',
    'LOOP',
    'MSGBOX',
    'OPTION',
    'POP',
    'PUSH',
    'REGWRITE',
    'REPEAT',
    'RETURN',
    'SHELL',
    'SHOWPROGRESS',
    'TAGVAR',
    'TEXTBOX',
    'UNTIL',
    'VAR',
    'WHILE',
    'DLLFUNC',
    'STRUCTURE',
    'LOGWRITE'
  );



type
  TRunTimeCommandKind = (
    // correspond to compiler commands, nothing is put on the stack
    rck_END,
    rck_ERROR,
    rck_IF,
    rck_UNTIL,
    rck_LOOP,
    rck_GOTO,
    rck_EXTERN,
    rck_CALL,
    rck_TAGVAR,
    rck_COPYTAGS,
    rck_MSGBOX,
    rck_CONCAT,
    rck_FILEDELETE,
    rck_FILEWRITELE,
    rck_FILECLOSE,
    rck_FILEREADTEXTLINE,
    rck_FILESEEK,
    rck_FILESETPROP,
    rck_SHELL,
    rck_TEXTBOX,
    rck_ERRORHANDLER,
    rck_IFGOTO,
    rck_REGWRITE,
    rck_FILEWRITEBE,
    rck_DROPFUNCRESULT,
    rck_SHOWPROGRESS,
    rck_DEBUG,
    rck_DLLFUNC,
    rck_LOGWRITE,

    // push literal
    rckPushOrdinalLiteral,
    rckPushTextLiteral,
    rckPushFloatLiteral,
    rckPushNullLiteral,

    // push some function
    rckPushIntFunct,

    rckPushExtFunct,
    rckPushDllFunct,


    // push a variable
    rckPushVarSelf,
    rckPushVarStruct,
    rckPushVarRef,

    // push a special variable
    rckPushVarARGC,
    rckPushVarLOOP,
    rckPushVarScriptPos,
    rckPushVarScriptLine,
    rckPushVarScriptFileName,
    rckPushVarNumber_Radix,
    rckPushVarNumber_Prefix,
    rckPushVarNumber_Suffix,
    rckPushVarParam_Count,
    rckPushVarErrorMessage,
    rckPushVarErrorLine,
    rckPushVarErrorNumber,
    rckPushVarTypeOfStack,
    rckPushVarQRandom,


    // push a subroutine
    rckPushTextCall,
    rckPushTextCallGlobal,
    rckPushPosCall,
    rckPushPosCallGlobal,

    // literal operators
    rckPushOPNil,
    rckPushOPPos,
    rckPushOPNeg,
    rckPushOPAdd,
    rckPushOPSub,
    rckPushOPMul,
    rckPushOPIntDiv,
    rckPushOPFloatDiv,
    rckPushOPSep,
    rckPushOPLp,
    rckPushOPRp,
    rckPushOPLogNot,
    rckPushOPAnd,
    rckPushOPOr,
    rckPushOPXor,
    rckPushOPMod,
    rckPushOPRol,
    rckPushOPRor,
    rckPushOPEq,
    rckPushOPNeq,
    rckPushOPLt,
    rckPushOPGt,
    rckPushOPLEq,
    rckPushOPGEq,
    rckPushOPPower,

    // forks of commands depending on GLOBALVARS and parameter count
    rck_LOOP_Global,                     // LOOP
    rck_CALL_Global,                     // CALL

    rck_FILEREAD_1B,                    // FILEREAD
    rck_FILEREAD_2B,
    rck_FILEREAD_4B,
    rck_FILEREAD_8B,
    rck_FILEREAD_Text,
    rck_FILEREAD_10B,

    rck_FILEREAD_1B_Len,
    rck_FILEREAD_2B_Len,
    rck_FILEREAD_4B_Len,
    rck_FILEREAD_8B_Len,
    rck_FILEREAD_Text_Len,

    rck_FILEREAD_1B_Tag,
    rck_FILEREAD_2B_Tag,
    rck_FILEREAD_4B_Tag,
    rck_FILEREAD_8B_Tag,
    rck_FILEREAD_Text_Tag,
    rck_FILEREAD_10B_Tag,

    rck_FILEREAD_1B_Len_Tag,
    rck_FILEREAD_2B_Len_Tag,
    rck_FILEREAD_4B_Len_Tag,
    rck_FILEREAD_8B_Len_Tag,
    rck_FILEREAD_Text_Len_Tag,

    rck_FILEREADTEXTLINE_Tag,            // FILEREADTEXTLINE
    rck_FILEREADTEXTLINE_Whitespace,
    rck_FILEREADTEXTLINE_Tag_Whitespace,

    rck_FILEREADBE_2B,                  // FILEREADBE
    rck_FILEREADBE_4B,
    rck_FILEREADBE_8B,
    rck_FILEREADBE_10B,

    rck_FILEREADBE_2B_Tag,
    rck_FILEREADBE_4B_Tag,
    rck_FILEREADBE_8B_Tag,
    rck_FILEREADBE_10B_Tag,

    rck_FILESEEK_View,                   // FILESEEK


    rck_ERRORHANDLER_None,                   // ERRORHANDLER

    rck_REGWRITE_DeleteKey,                     // REGWRITE
    rck_REGWRITE_DeleteValue,

    rck_INC_Char_Param,                   // INC
    rck_INC_Byte_Param,
    rck_INC_Word_Param,
    rck_INC_DWord_Param,
    rck_INC_QWord_Param,
    rck_INC_SigByte_Param,
    rck_INC_SigWord_Param,
    rck_INC_SigDWord_Param,
    rck_INC_SigQWord_Param,

    rck_INC_Char,
    rck_INC_Byte,
    rck_INC_Word,
    rck_INC_DWord,
    rck_INC_QWord,
    rck_INC_SigByte,
    rck_INC_SigWord,
    rck_INC_SigDWord,
    rck_INC_SigQWord,

    rck_POP_Var,                            // POP/LET
    rck_POP_Spec,
    rck_POP_Struct,

    // internal commands of the runtime
    rck_RTL_StartUp,
    rck_RTL_VarCount,
    rck_RTL_InitVar,
    rck_RTL_DoOnCommand,
    rck_RTL_InitLocalVars,
    rck_RTL_Return,
    rck_RTL_ReturnFromLocal,
    rck_RTL_ReturnExpression,
    rck_RTL_ReturnExpressionFromLocal,
    rck_RTL_Finito,
    rck_RTL_Invalid
    );




// function types

const

  fk_Start = -25;

  fk_Text2 = -25;
  fk_Hex3 = -24;
  fk_Oct2 = -23;
  fk_Hex2 = -22;
  fk_Bin2 = -21;
  fk_TextChop2 = -20;
  fk_TextChop1 = -19;
  fk_Text2DataBE1 = -18;
  fk_Text2DataBE2 = -17;
  fk_Text2DataBE3 = -16;
  fk_Text2Data1 = -15;
  fk_Text2Data2 = -14;
  fk_Text2Data3 = -13;

  fk_FileRead2LE = -12;
  fk_FileRead3LE = -11;
  fk_FileRead2_TaggedLE = -10;
  fk_FileRead3_TaggedLE = -9;
  fk_FilePos_Tagged = -8;
  fk_FileRead_TaggedBE = -7;

  fk_TextCopy2 = -6;
  fk_TextCopy3 = -5;
  fk_TextCut2 = -4;
  fk_TextCut3 = -3;
  fk_Hex2Bin2 = -2;
  fk_Bin2Hex2 = -1;

  fk_First = 0;

  fkSCRIPTPOS = 0;
  fkLINE = 1;
  fkFILEEXISTS = 2;
  fkTEXTLEN = 3;
  fkTEXTPOS = 4;
  fkTEXTCOPY_N = 5;
  fkISHEX = 6;
  fkHEX2NUM = 7;
  fkEXTRACTNAME = 8;
  fkEXTRACTPATH = 9;
  fkMSGBOX = 10;
  fkNONE = 11;
  fkTEXT = 12;
  fkCHAR = 13;
  fkBYTE = 14;
  fkWORD = 15;
  fkDWORD = 16;
  fkQWORD = 17;
  fkLOOP = 18;
  fkDATA2TEXT = 19;
  fkSCRIPTFILENAME = 20;
  fkNUMBERS_RADIX = 21;
  fkNUMBERS_PREFIX = 22;
  fkNUMBERS_SUFFIX = 23;
  fkPARAM_COUNT = 24;
  fkPARAMS = 25;
  fkFILEOPEN = 26;
  fkFilePos = 27;
  fkFileSize = 28;
  fkFileReadLE = 29;
  fkFileWriteLE = 30;
  fkRandom = 31;
  fkDeRef = 32;
  fkText2Data = 33;
  fkFileGetProp = 34;
  fkTag_Pos = 35;
  fkTag_Len = 36;
  fkEnvParse = 37;
  fkIsNumber = 38;
  fkTypeOf = 39;
  fkShell = 40;
  fkTextUpper = 41;
  fkTextLower = 42;
  fkTextChop = 43;
  fkErrorMessage = 44;
  fkErrorLine = 45;
  fkErrorNumber = 46;
  fkRegRead = 47;
  fkCallLabel = 48;
  fkArgC = 49;
  fkTypeOfStack = 50;
  fkTextConvert = 51;
  fkTextCut = 52;
  fkFileReadBE = 53;
  fkFileWriteBE = 54;
  fkHex2Bin = 55;
  fkBin2Hex = 56;
  fkText2DataBE = 57;
  fkData2TextBE = 58;
  fkQRandom = 59;
  fkSingle = 60;
  fkDouble = 61;
  fkExtended = 62;
  fkIsFloat = 63;

  fkDec = 64;
  fkBin = 65;
  fkHex = 66;
  fkOct = 67;
  fkSigQWord = 68;
  fkSigByte = 69;
  fkSigWord = 70;
  fkSigLongWord = 71;
  fkLONGWORD = 72;
  fkByteString = 73;
  fkTextC = 74;
  fkFileGetHandle = 75;
  fkTextUnpack = 76;
  fkEXTERN = 77;

  fk_Last = 77;







