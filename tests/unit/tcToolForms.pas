(*
  Tiny Hexer - unit tests
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

{ the tool windows (TMTHForm): showing and a real hiding are reported as
  lnFormShown, the state is saved once on hiding, also for a form that is
  visible but not showing; the modal calculator does not make the calculator
  tool window, the docked one keeps its floating placement. in AI scripts and
  /BATCH a modal form waiting for the user is answered with Cancel and not
  shown, one closing by itself is shown. the forms lie off the screen }
unit tcToolForms;

{$mode delphi}

interface

uses
  SysUtils, Classes, Forms, Controls, LCLIntf, LMessages, fpcunit,
  testregistry, uUtils, uSettings, uPersistence, uMTHForm, fdlgCalc;

type
  TTestToolForms = class(TTestCase)
  private
    FShown: Integer;
    FForm: TObject;
    function Link(const Kind: TLinkNotify; const Value): Integer;
  published
    procedure HideReported;
    procedure HiddenUnshownNotReported;
    procedure HiddenNotShowingReported;
    procedure ShownThenHiddenAwaySaved;
    procedure SaveStateMessage;
    procedure ModalCalcNoSingleton;
    procedure CalcFreedClearsSingleton;
    procedure DockedCalcKeepsPlacement;
    procedure ModalCancelledInScript;
    procedure ModalCancelNamesClass;
    procedure SelfClosingModalOpens;
  end;

implementation

type
  { counts LoadState and SaveState, reads and writes no settings }
  TCountForm = class(TMTHForm)
  public
    Loads, Saves: Integer;
  protected
    procedure LoadState; override;
    procedure SaveState; override;
  end;

procedure TCountForm.LoadState;
begin
  Inc(Loads);
end;

procedure TCountForm.SaveState;
begin
  Inc(Saves);
end;

type
  { closes by itself as soon as it is shown, like the print preview with
    AutoPrint }
  TSelfClosingForm = class(TMTHForm)
  protected
    function WaitsForUser: Boolean; override;
    procedure DoShow; override;
  end;

function TSelfClosingForm.WaitsForUser: Boolean;
begin
  Result := False;
end;

procedure TSelfClosingForm.DoShow;
begin
  inherited;
  ModalResult := mrOK;
  // wakes up the modal loop that waits for a message
  PostMessage(Handle, LM_NULL, 0, 0);
end;

function NewCountForm: TCountForm;
begin
  Result := TCountForm.CreateNew(nil);
  Result.Position := poDesigned;
  Result.BorderStyle := bsNone;
  Result.SetBounds(-3000, -3000, 200, 100);
  Result.ShowInTaskBar := stNever;
end;

// a host that is never shown: a form in it is visible but not showing
function NewHiddenHost: TForm;
begin
  Result := TForm.CreateNew(nil);
  Result.Position := poDesigned;
  Result.BorderStyle := bsNone;
  Result.SetBounds(-3000, -3000, 200, 200);
  Result.ShowInTaskBar := stNever;
end;

function TTestToolForms.Link(const Kind: TLinkNotify; const Value): Integer;
begin
  Result := 1;
  if (Kind = lnFormShown) and (TObject(Value) = FForm) then
    Inc(FShown);
end;

{ shown: one report and LoadState; hidden for real: one more report and one
  SaveState }
procedure TTestToolForms.HideReported;
var
  F: TCountForm;
  Old: function(const Kind: TLinkNotify; const Value): Integer of object;
begin
  Old := NotifyLink;
  F := NewCountForm;
  try
    FShown := 0;
    FForm := F;
    NotifyLink := Link;
    F.Visible := True;
    AssertEquals('shown reported', 1, FShown);
    AssertEquals('loaded', 1, F.Loads);
    AssertEquals('not saved on show', 0, F.Saves);
    F.Visible := False;
    AssertEquals('hide reported', 2, FShown);
    AssertEquals('saved once on hide', 1, F.Saves);
    F.Visible := True;
    AssertEquals('shown again', 3, FShown);
    AssertEquals('loaded again', 2, F.Loads);
  finally
    NotifyLink := Old;
    F.Free;
  end;
end;

{ never shown: nothing to report }
procedure TTestToolForms.HiddenUnshownNotReported;
var
  F: TCountForm;
  Old: function(const Kind: TLinkNotify; const Value): Integer of object;
begin
  Old := NotifyLink;
  F := NewCountForm;
  try
    FShown := 0;
    FForm := F;
    NotifyLink := Link;
    F.HandleNeeded;
    F.Visible := False;
    AssertEquals('reported', 0, FShown);
    AssertEquals('saved', 0, F.Saves);
  finally
    NotifyLink := Old;
    F.Free;
  end;
end;

{ visible in a hidden host, never showing: the hiding is reported, but there
  is nothing to save (no OnShow ran) }
procedure TTestToolForms.HiddenNotShowingReported;
var
  Host: TForm;
  F: TCountForm;
  Old: function(const Kind: TLinkNotify; const Value): Integer of object;
begin
  Old := NotifyLink;
  Host := NewHiddenHost;
  F := NewCountForm;
  try
    FShown := 0;
    FForm := F;
    NotifyLink := Link;
    F.Parent := Host;
    F.Visible := True;
    AssertFalse('showing', F.Showing);
    AssertEquals('not reported as shown', 0, FShown);
    AssertEquals('not loaded', 0, F.Loads);
    F.Visible := False;
    AssertEquals('hide reported', 1, FShown);
    AssertEquals('not saved', 0, F.Saves);
  finally
    NotifyLink := Old;
    F.Free;
    Host.Free;
  end;
end;

{ shown, then moved into a hidden host (still open), then hidden: reported and
  saved once, and shown anew the next time (the not-showing path itself is in
  HiddenNotShowingReported) }
procedure TTestToolForms.ShownThenHiddenAwaySaved;
var
  Host: TForm;
  F: TCountForm;
  Old: function(const Kind: TLinkNotify; const Value): Integer of object;
begin
  Old := NotifyLink;
  Host := NewHiddenHost;
  F := NewCountForm;
  try
    FShown := 0;
    FForm := F;
    NotifyLink := Link;
    F.Visible := True;
    AssertEquals('shown reported', 1, FShown);
    AssertEquals('loaded', 1, F.Loads);
    // the lcl may keep Showing after the move; either way the hide below
    // must be reported and saved exactly once
    F.Parent := Host;
    AssertEquals('still open', 1, FShown);
    AssertEquals('not saved while open', 0, F.Saves);
    F.Visible := False;
    AssertEquals('hide reported', 2, FShown);
    AssertEquals('saved once', 1, F.Saves);
    F.Parent := nil;
    F.Visible := True;
    AssertEquals('shown again', 3, FShown);
    AssertEquals('loaded again', 2, F.Loads);
  finally
    NotifyLink := Old;
    F.Free;
    Host.Free;
  end;
end;

{ BroadcastSaveState sends UM_SAVESTATE; the form saves on it }
procedure TTestToolForms.SaveStateMessage;
var
  F: TCountForm;
begin
  F := NewCountForm;
  try
    F.Perform(UM_SAVESTATE, 0, 0);
    AssertEquals('saved', 1, F.Saves);
  finally
    F.Free;
  end;
end;

{ a calculator of its own (the modal one of the number fields) that gets
  activated does not make the calculator tool window }
procedure TTestToolForms.ModalCalcNoSingleton;
var
  C: TdlgCalc;
  Old: function(const Kind: TLinkNotify; const Value): Integer of object;
  OldNoSettings: Boolean;
begin
  AssertFalse('no tool window before', TdlgCalc.IsMade);
  Old := NotifyLink;
  OldNoSettings := DEF_FORCENOSETTINGS;
  DEF_FORCENOSETTINGS := True;
  C := TdlgCalc.Create(nil);
  try
    FShown := 0;
    FForm := C;
    NotifyLink := Link;
    C.FormActivate(C);
    AssertFalse('tool window made', TdlgCalc.IsMade);
    AssertEquals('reported', 0, FShown);
  finally
    NotifyLink := Old;
    C.Free;
    DEF_FORCENOSETTINGS := OldNoSettings;
  end;
end;

{ the freed calculator tool window is not taken for an existing one }
procedure TTestToolForms.CalcFreedClearsSingleton;
var
  C: TdlgCalc;
  OldNoSettings: Boolean;
begin
  OldNoSettings := DEF_FORCENOSETTINGS;
  DEF_FORCENOSETTINGS := True;
  try
    C := fmCalc;
    AssertTrue('made', Assigned(C) and TdlgCalc.IsMade);
    C.Free;
    AssertFalse('still there after Free', TdlgCalc.IsMade);
  finally
    DEF_FORCENOSETTINGS := OldNoSettings;
  end;
end;

{ docked (a child window) the calculator neither saves nor loads a window
  placement, its radix and size are still saved; floating it saves it }
procedure TTestToolForms.DockedCalcKeepsPlacement;
var
  C: TdlgCalc;
  Host: TForm;
  OldSettings: TSettingsFile;
  OldNoSettings: Boolean;
  sFile: string;
begin
  sFile := GetTempDir(False) + 'thunit_calc_' + IntToStr(GetProcessID) + '.json';
  DeleteFile(sFile);
  OldSettings := SettingsFile;
  OldNoSettings := DEF_FORCENOSETTINGS;
  C := nil;
  Host := nil;
  SettingsFile := TSettingsFile.Create(sFile);
  try
    DEF_FORCENOSETTINGS := False;
    Host := NewHiddenHost;
    C := TdlgCalc.Create(nil);

    C.Parent := Host;
    C.HandleNeeded;
    C.Perform(UM_SAVESTATE, 0, 0);
    AssertTrue('placement saved while docked',
      SettingsFile.GetValue('dlgCalc', 'Placement') = nil);
    AssertTrue('radix saved', LoadConfigInt(C, 'Radix', -1) <> -1);
    AssertTrue('type saved', LoadConfigString(nil, 'Type', '', 'dlgCalc') <> '');

    C.Parent := nil;
    C.SetBounds(-3000, -3000, C.Width, C.Height);
    C.HandleNeeded;
    C.Perform(UM_SAVESTATE, 0, 0);
    AssertTrue('placement saved while floating',
      SettingsFile.GetValue('dlgCalc', 'Placement') <> nil);

    C.Parent := Host;
    C.HandleNeeded;
    C.SetBounds(5, 5, C.Width, C.Height);
    C.Perform(UM_LOADSTATE, 0, 0);
    AssertEquals('moved in the pane, left', 5, C.Left);
    AssertEquals('moved in the pane, top', 5, C.Top);
  finally
    C.Free;
    Host.Free;
    SettingsFile.Free;
    SettingsFile := OldSettings;
    DEF_FORCENOSETTINGS := OldNoSettings;
    DeleteFile(sFile);
  end;
end;

{ the modal form with the given caption under SCRIPT_LOG and DEF_BATCHLOG:
  cancelled without being shown, one DIALOG line with Expected }
procedure CheckModalCancelled(T: TTestCase; const ACaption, Expected: string);
var
  F: TMTHForm;
  Log, OldLog, OldBatch: string;
  OldExit, i: Integer;
  SL: TStringList;
begin
  Log := GetTempDir(False) + 'thunit_modal_' + IntToStr(GetProcessID) + '.log';
  DeleteFile(Log);
  OldLog := SCRIPT_LOG;
  OldBatch := DEF_BATCHLOG;
  OldExit := ExitCode;
  F := nil;
  SL := TStringList.Create;
  try
    ExitCode := 0;
    F := TMTHForm.CreateNew(nil);
    F.Position := poDesigned;
    F.SetBounds(-3000, -3000, 200, 100);
    F.ShowInTaskBar := stNever;
    F.Caption := ACaption;
    for i := 0 to 1 do
    begin
      DeleteFile(Log);
      if i = 0 then
      begin
        SCRIPT_LOG := Log;
        DEF_BATCHLOG := '';
      end
      else
      begin
        SCRIPT_LOG := '';
        DEF_BATCHLOG := Log;
      end;
      F.ModalResult := mrNone;
      T.AssertEquals('result', mrCancel, F.ShowModal);
      T.AssertFalse('shown', F.Visible);
      T.AssertEquals('modal result', mrCancel, F.ModalResult);
      SL.LoadFromFile(Log);
      T.AssertEquals('one line', 1, SL.Count);
      T.AssertEquals('text', Expected, Copy(SL[0], 1, Length(Expected)));
      T.AssertEquals('no error', 0, ExitCode);
    end;
  finally
    SL.Free;
    F.Free;
    SCRIPT_LOG := OldLog;
    DEF_BATCHLOG := OldBatch;
    ExitCode := OldExit;
    DeleteFile(Log);
  end;
end;

procedure TTestToolForms.ModalCancelledInScript;
begin
  CheckModalCancelled(Self, 'W14b dialog',
    'DIALOG: W14b dialog: answered with Cancel');
end;

{ without a caption the line names the class }
procedure TTestToolForms.ModalCancelNamesClass;
begin
  CheckModalCancelled(Self, '', 'DIALOG: TMTHForm: answered with Cancel');
end;

{ a form that does not wait for the user is shown in AI scripts too }
procedure TTestToolForms.SelfClosingModalOpens;
var
  F: TSelfClosingForm;
  Log, OldLog: string;
begin
  Log := GetTempDir(False) + 'thunit_selfclose_' + IntToStr(GetProcessID) + '.log';
  DeleteFile(Log);
  OldLog := SCRIPT_LOG;
  F := nil;
  try
    SCRIPT_LOG := Log;
    F := TSelfClosingForm.CreateNew(nil);
    F.Position := poDesigned;
    F.BorderStyle := bsNone;
    F.SetBounds(-3000, -3000, 200, 100);
    F.ShowInTaskBar := stNever;
    F.Caption := 'W14b self closing';
    AssertEquals('result', mrOK, F.ShowModal);
    AssertFalse('DIALOG line written', FileExists(Log));
  finally
    F.Free;
    SCRIPT_LOG := OldLog;
    DeleteFile(Log);
  end;
end;

initialization
  RegisterTest(TTestToolForms);
end.
