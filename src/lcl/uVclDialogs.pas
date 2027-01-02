(*
  Tiny Hexer - message and input dialogs
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.

  the lcl shows MessageDlg as a task dialog and InputQuery in its own layout;
  this unit builds both in the style of the other dialogs (windows 11 look,
  light or dark design, buttons in a footer; ctrl+c copies the text of a
  message). put it into the uses clause after Dialogs to replace the
  lcl versions.
*)

unit uVclDialogs;

{$mode delphi}

interface

uses
  Windows, SysUtils, Classes, Types, Graphics, Controls, Forms, StdCtrls,
  ExtCtrls, Dialogs, LCLIntf, THDrawUtils, THButtons, THFields, THThemedForm,
  THThemeCore, THThemeEngine;

// focus rectangles and accelerators of a new window stay hidden until alt is
// pressed (the lcl shows them if the last input came from the keyboard)
procedure HideUIState(AHandle: HWND);

{ a message, not shown yet. without ADefault in AButtons the first button is the default }
function CreateMessageDialog(const AText: string; AType: TMsgDlgType;
  AButtons: TMsgDlgButtons; ADefault: TMsgDlgBtn = mbOK): TForm;
function MessageDlg(const AText: string; AType: TMsgDlgType; AButtons: TMsgDlgButtons;
  AHelpContext: Integer): TModalResult;
function InputQuery(const ACaption, APrompt: string; var AText: string): Boolean;

{ a message with buttons of its own: ACaptions[i] gives AResults[i]; the
  button DefaultIndex is the default, CancelIndex answers escape and closing }
function CreateChoiceDialog(const ACaption, AText: string; DlgType: TMsgDlgType;
  const ACaptions: array of string; const AResults: array of TModalResult;
  DefaultIndex, CancelIndex: Integer): TForm;

{ what an ai tool is told about a dialog that is open: title, text and buttons
  of a message, only the title of any other }
function DialogText(Form: TCustomForm): string;
{ what the user is told about it: the text of a message, the title of any other }
function DialogMessage(Form: TCustomForm): string;
{ of the modal dialog on top, '' if there is none }
function OpenDialogText: string;

var
  { the help button of a message: set by uHelp }
  DialogHelp: procedure(AContext: Integer) = nil;
  { runs AProc for the user, not for a script or ai tool that runs meanwhile
    (ctrl+c in a message): set by uUtils }
  DialogAsUser: procedure(AProc: TThreadMethod) = nil;

const
  DLG_PADDING = 20;
  DLG_SYMBOL = 32;
  { the status symbol of each kind of message (mtCustom shows none) }
  DLG_STATUS: array[TMsgDlgType] of TTHStatusKind = (skWarning, skError, skInfo,
    skQuestion, skInfo);

type
  { a small dialog in the style of the others: content on the window colour,
    the buttons in a footer; light or dark like the design }
  TTHSimpleDialog = class(TTHThemedForm)
  private
    FFooter: TTHFooter;
    FSymbol: TMsgDlgType;
    FSymbolBox: TPaintBox;
    FAppIcon: Boolean;
    FOnlyForUser: Boolean;
    procedure PaintSymbol(Sender: TObject);
  public
    constructor CreateNew(AOwner: TComponent; Num: Integer = 0); override;
    { a button in the footer; a help button stands on the left }
    function AddButton(const ACaption: string; AResult: TModalResult;
      IsDefault, IsCancel: Boolean; OnTheLeft: Boolean = False): TTHButton;
    { the symbol of a message (none for mtCustom) at the top left }
    procedure ShowSymbol(AType: TMsgDlgType);
    { the program icon instead of the symbol (about box) }
    procedure ShowAppIcon;
    { a word wrapped label over the width of the dialog, measured at once
      (the lcl sizes a wrapping label only when it is shown) }
    function AddPrompt(const AText: string; ATop: Integer): TLabel;
    { the height for the content down to ABottom, plus the footer }
    procedure FitHeight(ABottom: Integer);
    property Footer: TTHFooter read FFooter;
    { a permission or the origin of a script: DialogText says nothing of it }
    property OnlyForUser: Boolean read FOnlyForUser write FOnlyForUser;
  end;

  { a dialog with one field }
  TTHInputDialog = class(TTHSimpleDialog)
  private
    FField: TTHEdit;
    FOkButton: TTHButton;
  public
    { the dialog owns AField }
    constructor CreateInput(const ACaption, APrompt: string; AField: TTHEdit);
    { AText is what the field shows first, and the input if the answer is OK }
    function Ask(var AText: string): Boolean;
    property Field: TTHEdit read FField;
    property OkButton: TTHButton read FOkButton;
  end;

implementation

uses
  TypInfo, Math, LCLType, Buttons, THClipGate;

type
  TMessageForm = class(TTHSimpleDialog)
  private
    FMessage: TStaticText;
    procedure HelpClick(Sender: TObject);
    procedure KeyIsDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure CopyText;
  protected
    procedure ShowFormHelp; override;
  public
    constructor CreateMessage(const ACaption, AText: string; AType: TMsgDlgType);
    function AddAnswer(const AName, ACaption: string; AResult: TModalResult;
      IsDefault, IsCancel: Boolean; OnTheLeft: Boolean = False): TTHButton;
    { the captions of the buttons that answer, without the accelerators }
    function Answers(const ABefore, ABetween, ABehind: string): string;
  end;

procedure HideUIState(AHandle: HWND);
var
  Cues: BOOL;
begin
  if SystemParametersInfo(SPI_GETKEYBOARDCUES, 0, @Cues, 0) and not Cues then
    SendMessage(AHandle, WM_CHANGEUISTATE,
      MakeWParam(UIS_SET, UISF_HIDEFOCUS or UISF_HIDEACCEL), 0);
end;

{ TTHSimpleDialog }

constructor TTHSimpleDialog.CreateNew(AOwner: TComponent; Num: Integer);
begin
  inherited CreateNew(AOwner, Num);
  // before the window exists: with pmNone ShowModal would make it anew
  // (the ui state and the owner would be lost, see TTHThemedForm.ShowModal)
  PopupMode := pmAuto;
  BorderStyle := bsDialog;
  Font.Name := 'Segoe UI';
  Font.Height := -12;
  // system colours, which the theme engine answers: so the dialog (its labels
  // inherit the font) also follows a switch of the design while it is open
  Font.Color := clWindowText;
  Color := clBtnFace;
  FSymbol := mtCustom;
  FFooter := TTHFooter.Create(Self);
  FFooter.Parent := Self;
end;

procedure TTHSimpleDialog.ShowAppIcon;
begin
  if FSymbolBox = nil then
    ShowSymbol(mtInformation);
  FAppIcon := True;
end;

function TTHSimpleDialog.AddPrompt(const AText: string; ATop: Integer): TLabel;
var
  R: TRect;
begin
  HandleNeeded;
  Canvas.Font := Font;
  R := Rect(0, 0, ClientWidth - 2 * DLG_PADDING, 0);
  LCLIntf.DrawText(Canvas.Handle, PChar(AText), Length(AText), R,
    DT_CALCRECT or DT_WORDBREAK or DT_NOPREFIX);
  Result := TLabel.Create(Self);
  Result.Parent := Self;
  Result.AutoSize := False;
  Result.WordWrap := True;
  Result.ShowAccelChar := False;
  Result.Caption := AText;
  Result.SetBounds(DLG_PADDING, ATop, ClientWidth - 2 * DLG_PADDING, R.Bottom);
end;

function TTHSimpleDialog.AddButton(const ACaption: string; AResult: TModalResult;
  IsDefault, IsCancel: Boolean; OnTheLeft: Boolean): TTHButton;
begin
  Result := TTHButton.Create(Self);
  Result.Parent := FFooter;
  Result.Caption := ACaption;
  Result.ModalResult := AResult;
  Result.Default := IsDefault;
  Result.Cancel := IsCancel;
  if IsDefault then
    Result.Kind := bkAccent;
  if OnTheLeft then
    Result.Tag := 1;
  Result.TabOrder := FFooter.ControlCount - 1;
end;

procedure TTHSimpleDialog.ShowSymbol(AType: TMsgDlgType);
begin
  FSymbol := AType;
  if AType = mtCustom then
    Exit;
  FSymbolBox := TPaintBox.Create(Self);
  FSymbolBox.Name := 'Image';
  FSymbolBox.Parent := Self;
  FSymbolBox.SetBounds(DLG_PADDING, DLG_PADDING, DLG_SYMBOL, DLG_SYMBOL);
  FSymbolBox.OnPaint := PaintSymbol;
end;

procedure TTHSimpleDialog.PaintSymbol(Sender: TObject);
var
  C: TCanvas;
begin
  C := FSymbolBox.Canvas;
  if FAppIcon then
  begin
    C.Brush.Color := Color;
    C.FillRect(0, 0, DLG_SYMBOL, DLG_SYMBOL);
    DrawIconEx(C.Handle, 0, 0, Application.Icon.Handle, DLG_SYMBOL, DLG_SYMBOL,
      0, 0, DI_NORMAL);
    Exit;
  end;
  C.Brush.Style := bsClear;
  C.Font.Name := 'Segoe UI';
  C.Font.Height := -18;
  DrawStatusSymbol(C, 0, 0, DLG_SYMBOL, DLG_STATUS[FSymbol], Color);
end;

procedure TTHSimpleDialog.FitHeight(ABottom: Integer);
begin
  ClientHeight := ABottom + DLG_PADDING + TH_FOOTER_HEIGHT;
end;

{ TMessageForm }

constructor TMessageForm.CreateMessage(const ACaption, AText: string; AType: TMsgDlgType);
const
  MIN_WIDTH = 320;
  // a readable length of the lines, as in the dialogs of windows 11
  MAX_TEXT_WIDTH = 440;
var
  LText: TRect;
  LLeft, LHeight: Integer;
begin
  CreateNew(Application);
  HandleNeeded;
  HideUIState(Handle);
  Caption := ACaption;
  Position := poScreenCenter;
  KeyPreview := True;
  OnKeyDown := KeyIsDown;
  ShowSymbol(AType);
  LLeft := DLG_PADDING;
  LHeight := 0;
  if AType <> mtCustom then
  begin
    Inc(LLeft, DLG_SYMBOL + 16);
    LHeight := DLG_SYMBOL;
  end;

  LText := Rect(0, 0, Min(MAX_TEXT_WIDTH, Screen.Width div 2), 0);
  Canvas.Font := Font;
  LCLIntf.DrawText(Canvas.Handle, PChar(AText), Length(AText), LText,
    DT_CALCRECT or DT_WORDBREAK or DT_EXPANDTABS or DT_NOPREFIX);
  LText.Right := LText.Right + 4;
  LHeight := Max(LHeight, LText.Bottom);

  // no label: that one is only painted, and a screen reader would not find the text
  FMessage := TStaticText.Create(Self);
  FMessage.Name := 'Message';
  FMessage.AutoSize := False;
  FMessage.ShowAccelChar := False;
  FMessage.Transparent := True;
  FMessage.Caption := AText;
  FMessage.Parent := Self;
  // a short text stands in the middle beside the symbol
  FMessage.SetBounds(LLeft, DLG_PADDING + (LHeight - LText.Bottom) div 2, LText.Right,
    LText.Bottom);

  ClientWidth := Max(MIN_WIDTH, LLeft + LText.Right + DLG_PADDING);
  FitHeight(DLG_PADDING + LHeight);
end;

function TMessageForm.AddAnswer(const AName, ACaption: string; AResult: TModalResult;
  IsDefault, IsCancel, OnTheLeft: Boolean): TTHButton;
begin
  Result := AddButton(ACaption, AResult, IsDefault, IsCancel, OnTheLeft);
  Result.Name := AName;
  // the name has replaced a caption that was the same as the old name
  Result.Caption := ACaption;
  if IsDefault then
    ActiveControl := Result;
end;

function TMessageForm.Answers(const ABefore, ABetween, ABehind: string): string;
var
  i: Integer;
  LButton: TTHButton;
begin
  Result := '';
  for i := 0 to ComponentCount - 1 do
  begin
    if not (Components[i] is TTHButton) then
      Continue;
    LButton := TTHButton(Components[i]);
    // help
    if LButton.ModalResult = mrNone then
      Continue;
    if Result <> '' then
      Result := Result + ABetween;
    Result := Result + ABefore + StringReplace(LButton.Caption, '&', '', [rfReplaceAll]) + ABehind;
  end;
end;

procedure TMessageForm.HelpClick(Sender: TObject);
begin
  if Assigned(DialogHelp) then
    DialogHelp(HelpContext);
end;

procedure TMessageForm.ShowFormHelp;
begin
  // without a context the message has no help button either
  if HelpContext <> 0 then
    HelpClick(Self);
end;

procedure TMessageForm.KeyIsDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if (Key <> VK_C) or (Shift <> [ssCtrl]) then
    Exit;
  // a message on the screen is read by the user: the copy is his, also while a
  // script or ai tool runs
  if Assigned(DialogAsUser) then
    DialogAsUser(CopyText)
  else
    CopyText;
end;

procedure TMessageForm.CopyText;
begin
  SetClipText(Caption + sLineBreak + sLineBreak + FMessage.Caption + sLineBreak + sLineBreak +
    Answers('[', ' ', ']') + sLineBreak);
end;

{ TTHInputDialog }

constructor TTHInputDialog.CreateInput(const ACaption, APrompt: string; AField: TTHEdit);
var
  LPrompt: TLabel;
begin
  CreateNew(Application);
  InsertComponent(AField);
  FField := AField;
  HandleNeeded;
  HideUIState(Handle);
  Caption := ACaption;
  Position := poScreenCenter;
  ClientWidth := 360;
  LPrompt := AddPrompt(APrompt, DLG_PADDING);
  FField.Parent := Self;
  FField.SetBounds(DLG_PADDING, LPrompt.BoundsRect.Bottom + 8, LPrompt.Width, FField.Height);
  FField.MaxLength := 255;
  FOkButton := AddButton(GetButtonCaption(idButtonOk), mrOk, True, False);
  AddButton(GetButtonCaption(idButtonCancel), mrCancel, False, True);
  FitHeight(FField.BoundsRect.Bottom);
  ActiveControl := FField;
end;

function TTHInputDialog.Ask(var AText: string): Boolean;
begin
  FField.Text := AText;
  FField.SelectAll;
  Result := ShowModal = mrOk;
  if Result then
    AText := FField.Text;
end;

{ dialogs }

function CreateMessageDialog(const AText: string; AType: TMsgDlgType;
  AButtons: TMsgDlgButtons; ADefault: TMsgDlgBtn): TForm;
const
  TITLES: array[mtWarning..mtConfirmation] of Integer = (idDialogWarning, idDialogError,
    idDialogInfo, idDialogConfirm);
  BUTTON_IDS: array[TMsgDlgBtn] of Integer = (idButtonYes, idButtonNo, idButtonOk,
    idButtonCancel, idButtonAbort, idButtonRetry, idButtonIgnore, idButtonAll,
    idButtonNoToAll, idButtonYesToAll, idButtonHelp, idButtonClose);
  // no answer: help
  RESULTS: array[TMsgDlgBtn] of TModalResult = (mrYes, mrNo, mrOk, mrCancel, mrAbort,
    mrRetry, mrIgnore, mrAll, mrNoToAll, mrYesToAll, mrNone, mrClose);
var
  LForm: TMessageForm;
  LTitle: string;
  LKind, LEscape: TMsgDlgBtn;
  LButton: TTHButton;
begin
  LTitle := Application.Title;
  if AType <> mtCustom then
    LTitle := GetDialogCaption(TITLES[AType]);
  LForm := TMessageForm.CreateMessage(LTitle, AText, AType);
  Result := LForm;
  // what answers the escape key
  LEscape := mbOK;
  for LKind in TMsgDlgButtons([mbNo, mbCancel]) do
    if LKind in AButtons then
      LEscape := LKind;
  for LKind in AButtons do
  begin
    if not (ADefault in AButtons) then
      ADefault := LKind;
    // named like the kind, without mb
    LButton := LForm.AddAnswer(Copy(GetEnumName(TypeInfo(TMsgDlgBtn), Ord(LKind)), 3, MaxInt),
      GetButtonCaption(BUTTON_IDS[LKind]), RESULTS[LKind], LKind = ADefault, LKind = LEscape,
      LKind = mbHelp);
    if LKind = mbHelp then
      LButton.OnClick := LForm.HelpClick;
  end;
  // the buttons may need a wider dialog
  LForm.Footer.Realign;
end;

function CreateChoiceDialog(const ACaption, AText: string; DlgType: TMsgDlgType;
  const ACaptions: array of string; const AResults: array of TModalResult;
  DefaultIndex, CancelIndex: Integer): TForm;
var
  LForm: TMessageForm;
  i: Integer;
begin
  LForm := TMessageForm.CreateMessage(ACaption, AText, DlgType);
  Result := LForm;
  for i := 0 to High(ACaptions) do
    LForm.AddAnswer('Choice' + IntToStr(i), ACaptions[i], AResults[i], i = DefaultIndex,
      i = CancelIndex);
  LForm.Footer.Realign;
end;

function DialogText(Form: TCustomForm): string;
begin
  if (Form is TTHSimpleDialog) and TTHSimpleDialog(Form).OnlyForUser then
    Exit('a question is open that only the user can answer');
  if not (Form is TMessageForm) then
    Exit('the dialog "' + Form.Caption + '" is open');
  Result := 'a message is open, title: "' + Form.Caption + '", text: "' +
    TMessageForm(Form).FMessage.Caption + '", buttons: ' + TMessageForm(Form).Answers('', ', ', '');
end;

function DialogMessage(Form: TCustomForm): string;
begin
  if Form is TMessageForm then
    Result := TMessageForm(Form).FMessage.Caption
  else
    Result := Form.Caption;
end;

function OpenDialogText: string;
var
  i: Integer;
begin
  Result := '';
  for i := 0 to Screen.CustomFormZOrderCount - 1 do
    if fsModal in Screen.CustomFormsZOrdered[i].FormState then
      Exit(DialogText(Screen.CustomFormsZOrdered[i]));
end;

function MessageDlg(const AText: string; AType: TMsgDlgType; AButtons: TMsgDlgButtons;
  AHelpContext: Integer): TModalResult;
var
  LDialog: TForm;
begin
  LDialog := CreateMessageDialog(AText, AType, AButtons);
  try
    LDialog.HelpContext := AHelpContext;
    Result := LDialog.ShowModal;
  finally
    LDialog.Free;
  end;
end;

function InputQuery(const ACaption, APrompt: string; var AText: string): Boolean;
var
  LDialog: TTHInputDialog;
begin
  LDialog := TTHInputDialog.CreateInput(ACaption, APrompt, TTHEdit.Create(nil));
  try
    Result := LDialog.Ask(AText);
  finally
    LDialog.Free;
  end;
end;

{ a message box of windows as a dialog of the design (THThemeEngine) }
function ThemedMessageBox(Wnd: HWND; const Text, Caption: UnicodeString;
  Flags: UINT; out Res: Integer): Boolean;
const
  DEFAULT_ORDER: array[0..5] of array[0..2] of TMsgDlgBtn = (
    (mbOK, mbOK, mbOK), (mbOK, mbCancel, mbCancel), (mbAbort, mbRetry, mbIgnore),
    (mbYes, mbNo, mbCancel), (mbYes, mbNo, mbNo), (mbRetry, mbCancel, mbCancel));
var
  Buttons: TMsgDlgButtons;
  DlgType: TMsgDlgType;
  Kind, Def: Integer;
  Form: TForm;
begin
  Result := False;
  if (Application = nil) or (csDestroying in Application.ComponentState) or
    Application.Terminated then
    Exit;
  Kind := Flags and MB_TYPEMASK;
  case Kind of
    MB_OK: Buttons := [mbOK];
    MB_OKCANCEL: Buttons := [mbOK, mbCancel];
    MB_ABORTRETRYIGNORE: Buttons := [mbAbort, mbRetry, mbIgnore];
    MB_YESNOCANCEL: Buttons := [mbYes, mbNo, mbCancel];
    MB_YESNO: Buttons := [mbYes, mbNo];
    MB_RETRYCANCEL: Buttons := [mbRetry, mbCancel];
  else
    Exit;   // cancel/try/continue: windows shows it
  end;
  case Flags and MB_ICONMASK of
    MB_ICONHAND: DlgType := mtError;
    MB_ICONQUESTION: DlgType := mtConfirmation;
    MB_ICONEXCLAMATION: DlgType := mtWarning;
    MB_ICONASTERISK: DlgType := mtInformation;
  else
    DlgType := mtCustom;
  end;
  Def := (Flags and MB_DEFMASK) shr 8;
  if Def > 2 then
    Def := 0;
  Form := CreateMessageDialog(UTF8Encode(Text), DlgType, Buttons, DEFAULT_ORDER[Kind][Def]);
  try
    if Caption <> '' then
      Form.Caption := UTF8Encode(Caption);
    // its owner: the window given, if it is one of this program, else the
    // rule of DialogOwner (ShowModal); so it cannot go behind the main window
    TTHThemedForm(Form).OwnerHint := Wnd;
    Res := Form.ShowModal;
    if Res = 0 then
      Res := IDCANCEL;
    Result := True;
  finally
    Form.Free;
  end;
end;

initialization
  ThemeEngineMessageBox := ThemedMessageBox;

end.
