(*
  Tiny Hexer - connects the gates of the components with the permissions
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.

  the components know nothing of who acts (THFileGate, THClipGate,
  THPrintGate). the gates in units of the program call PermitCheck themselves.
*)
unit uPermitGates;

{$mode objfpc}{$H+}

interface

implementation

uses
  THFileGate, THClipGate, THPrintGate, uCmdEffect, uPermit;

procedure PermitFile(AUse: TFileUse; const AFileName: string);
const
  EFFECTS: array[TFileUse] of TCmdEffect =
    (ceNetRead, ceFileRead, ceFileWrite, ceFileDelete);
begin
  // to look whether a file is there needs a permission only on another computer
  if (AUse <> fuProbe) or not IsLocalPath(AFileName) then
    PermitCheck(EFFECTS[AUse], AFileName);
end;

procedure PermitSave(const AFileName, ABackup: string);
begin
  PermitCheck(ceFileWrite, AFileName, ABackup);
end;

procedure PermitClip(AUse: TClipUse);
const
  EFFECTS: array[TClipUse] of TCmdEffect = (ceClipRead, ceClipWrite);
begin
  PermitCheck(EFFECTS[AUse], '');
end;

procedure PermitPrint(const ATitle: string);
begin
  PermitCheck(cePrint, ATitle);
end;

initialization
  OnFileGate := @PermitFile;
  OnBackupGate := @PermitSave;
  OnClipGate := @PermitClip;
  OnPrintGate := @PermitPrint;

end.
