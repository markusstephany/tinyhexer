(*
  Tiny Hexer - what a command does, and who runs it
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.

  the types shared by the command catalog (uCmdCatalog) and the permission
  gate (uPermit). a command tells its effects, not only "safe" or "risky".
*)
unit uCmdEffect;

{$mode objfpc}{$H+}

interface

type
  TCmdEffect = (
    ceCompute,        // only computes; says that there is no other effect
    ceEditorRead,
    ceEditorWrite,    // changes that can be undone
    ceEditorDiscard,  // loses changes or the undo data (close, reload, exit)
    ceFileRead,       // also ini files
    ceFileWrite,
    ceFileDelete,
    ceNetRead,        // reads a network path or a device path
    ceDriveRead,
    ceDriveWrite,
    ceProcessRead,
    ceProcessWrite,
    ceRegRead,
    ceRegWrite,
    ceScriptSettingsWrite, // the values that a script keeps (HKEY_SETTINGS)
    ceSharedSettingsRead,  // the values that scripts share (HKEY_SHARED_SETTINGS)
    ceSharedSettingsWrite,
    ceClipRead,
    ceClipWrite,
    ceRunProgram,
    ceLoadDll,
    ceSettings,       // changes the settings of tiny hexer
    cePrint,          // also into a file
    ceUiControl       // windows, views, dialogs
  );
  TCmdEffects = set of TCmdEffect;

  // in the order of strictness, so the stricter one is the greater one
  TPermitAnswer = (paAllow, paAsk, paDeny);

  // who acts. akUnknown: another thread than the main thread
  TActorKind = (akUnknown, akUser, akOwnScript, akForeignScript, akAi, akModule);

  TRunFlag = (
    rfNoUser,            // nobody can answer (/BATCH): ask becomes deny
    rfEvent              // a module is told about something: nobody expects a question
  );
  TRunFlags = set of TRunFlag;

const
  // for questions and the log
  CMD_EFFECT_NAMES: array[TCmdEffect] of string = (
    'compute', 'read editor data', 'change editor data', 'discard editor data',
    'read a file', 'write a file', 'delete a file',
    'read a network path or device', 'read a drive', 'write to a drive',
    'read the memory of a process', 'write to the memory of a process',
    'read the registry', 'write to the registry',
    'change or delete values that scripts keep for themselves (asked once in this run)',
    'read values that scripts share (asked once in this run)',
    'change or delete values that scripts share (asked once in this run)',
    'read the clipboard', 'write to the clipboard',
    'start a program', 'load a dll', 'change the settings', 'print',
    'control the user interface');
  ACTOR_NAMES: array[TActorKind] of string = (
    'unknown', 'user', 'own script', 'foreign script', 'ai', 'module');

implementation

end.
