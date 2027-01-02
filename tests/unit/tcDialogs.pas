(*
  Tiny Hexer - unit tests
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

{ the message and input dialogs of uVclDialogs: sizes and colours.
  no dialog is shown (at most hidden window handles), no switch of the design:
  the colours are those of the design at the start }
unit tcDialogs;

{$mode delphi}

interface

uses
  Windows, SysUtils, Classes, Graphics, Controls, Forms, StdCtrls, Dialogs,
  Math, fpcunit, testregistry,
  ExtCtrls, THThemeCore, THThemedForm, THDialogFit, THDrawUtils, THButtons, THFields, CalcEditWithButton, uVclDialogs, uDialogNotice, uElevation,
  fdlgTextBox, fdlgSettings;

type
  TTestDialogs = class(TTestCase)
  private
    procedure CheckMessage(const AText: string; AType: TMsgDlgType);
    procedure Grow(Sender: TObject);
    procedure CheckGrown(APosition: TPosition; Aligned: Boolean);
    procedure CheckInput(ACalc: Boolean);
  published
    procedure FormHandlersExist;
    procedure MessageColours;
    procedure MessageHeightShort;
    procedure MessageHeightWrapped;
    procedure MessageWithoutSymbol;
    procedure MessageButtons;
    procedure MessageDefaultButton;
    procedure MessageDefaultRule;
    procedure ChoiceButtons;
    procedure TextForTools;
    procedure NoticeWhen;
    procedure NoticeOneLine;
    procedure InputHeight;
    procedure CalcInputHeight;
    procedure GrownStaysOnScreen;
    procedure GrownKeepsOwnPlace;
    procedure CentredWhileMinimized;
  end;

  { dialogs larger than the work area }
  TTestDialogFit = class(TTestCase)
  private
    procedure CheckFit(const AWhat: string; const AWork: TRect);
    function NewDialog(ASizeable: Boolean): TTHThemedForm;
  protected
    procedure TearDown; override;
  published
    procedure Scalings;
    procedure OtherMonitors;
    procedure LargeScreenUnchanged;
    procedure RoomForOneBar;
    procedure FooterInWorkArea;
    procedure FooterWithHint;
    procedure AnchorsKeepDistance;
    procedure ShownAgainLarger;
    procedure FocusScrolls;
    procedure ToolWindowStays;
  end;

implementation

procedure TTestDialogs.CheckMessage(const AText: string; AType: TMsgDlgType);
var
  F: TForm;
  M: TControl;
  H, TextH: Integer;
begin
  F := CreateMessageDialog(AText, AType, [mbOK]);
  try
    M := TControl(F.FindComponent('Message'));
    AssertNotNull('text', M);
    TextH := M.Height;
    if (AType <> mtCustom) and (TextH < DLG_SYMBOL) then
      TextH := DLG_SYMBOL;
    H := DLG_PADDING + TextH + DLG_PADDING + TH_FOOTER_HEIGHT;
    AssertEquals('height', H, F.ClientHeight);
    // what the themed base class does when the dialog is shown
    FitDialogHeight(F);
    AssertEquals('height when shown', H, F.ClientHeight);
    AssertTrue('width', F.ClientWidth >= 320);
  finally
    F.Free;
  end;
end;

procedure TTestDialogs.MessageColours;
var
  F: TForm;
  M: TStaticText;
begin
  F := CreateMessageDialog('x', mtWarning, [mbYes, mbNo]);
  try
    AssertTrue('a themed form', F is TTHThemedForm);
    // system colours, so that a switch of the design reaches the open dialog
    AssertEquals('system ground', Integer(clBtnFace), Integer(F.Color));
    AssertEquals('system text', Integer(clWindowText), Integer(F.Font.Color));
    AssertEquals('ground', ColorToRGB(THTheme.Window), ColorToRGB(F.Color));
    AssertEquals('form text', ColorToRGB(THTheme.Text), ColorToRGB(F.Font.Color));
    M := TStaticText(F.FindComponent('Message'));
    AssertEquals('message text', ColorToRGB(THTheme.Text), ColorToRGB(M.Font.Color));
    AssertTrue('font of the form', M.ParentFont);
  finally
    F.Free;
  end;
end;

procedure TTestDialogs.MessageHeightShort;
begin
  CheckMessage('x', mtWarning);
end;

procedure TTestDialogs.MessageHeightWrapped;
var
  S: string;
  i: Integer;
begin
  S := '';
  for i := 1 to 60 do
    S := S + 'wrapped text ';
  CheckMessage(S, mtError);
end;

procedure TTestDialogs.MessageWithoutSymbol;
begin
  CheckMessage('x', mtCustom);
end;

procedure TTestDialogs.MessageButtons;
var
  F: TForm;
  Yes, No: TTHButton;
begin
  F := CreateMessageDialog('x', mtConfirmation, [mbYes, mbNo]);
  try
    Yes := TTHButton(F.FindComponent('Yes'));
    No := TTHButton(F.FindComponent('No'));
    AssertTrue('default is accent', Yes.Kind = bkAccent);
    AssertTrue('other is not', No.Kind <> bkAccent);
    AssertTrue('cancel', No.Cancel);
    AssertTrue('order', Yes.TabOrder < No.TabOrder);
  finally
    F.Free;
  end;
end;

{ a default button of the caller (MsgDlg with DefaultBtn) has the accent and
  the focus }
procedure TTestDialogs.MessageDefaultButton;
var
  F: TForm;
  Yes, No: TTHButton;
begin
  F := CreateMessageDialog('x', mtConfirmation, [mbYes, mbNo], mbNo);
  try
    AssertEquals('class', 'TMessageForm', F.ClassName);
    AssertNotNull('text', F.FindComponent('Message'));
    Yes := TTHButton(F.FindComponent('Yes'));
    No := TTHButton(F.FindComponent('No'));
    AssertTrue('default', No.Default and (No.Kind = bkAccent));
    AssertTrue('other', (not Yes.Default) and (Yes.Kind <> bkAccent));
    AssertTrue('focus', F.ActiveControl = No);
  finally
    F.Free;
  end;
end;

{ without one: ok, else yes }
procedure TTestDialogs.MessageDefaultRule;
var
  F: TForm;
begin
  F := CreateMessageDialog('x', mtInformation, [mbOK, mbCancel]);
  try
    AssertTrue('ok', F.ActiveControl = F.FindComponent('OK'));
  finally
    F.Free;
  end;
  F := CreateMessageDialog('x', mtConfirmation, [mbYes, mbNo, mbCancel]);
  try
    AssertTrue('yes', F.ActiveControl = F.FindComponent('Yes'));
  finally
    F.Free;
  end;
end;

{ the question of the guard for ai scripts (uMcpTools): deny is the default
  and answers escape. (the footer widens the dialog for the long button only
  when it is shown: the lcl aligns no hidden form) }
procedure TTestDialogs.ChoiceButtons;
var
  F: TForm;
  B: array[0..2] of TTHButton;
  i: Integer;
  M: TStaticText;
begin
  F := CreateChoiceDialog('Tiny Hexer - AI tool', 'Title' + LineEnding + LineEnding + 'Text',
    mtWarning, ['&Allow', 'Don''t ask a&gain for this script', '&Deny'], [mrYes, mrAll, mrNo], 2, 2);
  try
    AssertEquals('caption', 'Tiny Hexer - AI tool', F.Caption);
    M := TStaticText(F.FindComponent('Message'));
    AssertEquals('text', 'Title' + LineEnding + LineEnding + 'Text', M.Caption);
    AssertNotNull('symbol', F.FindComponent('Image'));
    for i := 0 to 2 do
    begin
      B[i] := TTHButton(F.FindComponent('Choice' + IntToStr(i)));
      AssertNotNull('button ' + IntToStr(i), B[i]);
    end;
    AssertEquals('allow', '&Allow', B[0].Caption);
    AssertEquals('allow all', 'Don''t ask a&gain for this script', B[1].Caption);
    AssertEquals('deny', '&Deny', B[2].Caption);
    AssertEquals('allow result', mrYes, B[0].ModalResult);
    AssertEquals('allow all result', mrAll, B[1].ModalResult);
    AssertEquals('deny result', mrNo, B[2].ModalResult);
    AssertFalse('allow not default', B[0].Default or B[0].Cancel);
    AssertFalse('allow all not default', B[1].Default or B[1].Cancel);
    AssertTrue('deny default', B[2].Default);
    AssertTrue('deny cancel', B[2].Cancel);
    AssertTrue('deny active', F.ActiveControl = B[2]);
    AssertTrue('order', (B[0].TabOrder < B[1].TabOrder) and (B[1].TabOrder < B[2].TabOrder));
    AssertTrue('pmAuto', F.PopupMode = pmAuto);
  finally
    F.Free;
  end;
end;

{ the height set before showing stays when the themed base class fits it at show }
procedure TTestDialogs.CheckInput(ACalc: Boolean);
var
  F: TTHInputDialog;
  E: TTHEdit;
  H: Integer;
begin
  if ACalc then
    E := TCalcEditWithButton.Create(nil)
  else
    E := TTHEdit.Create(nil);
  F := TTHInputDialog.CreateInput('Input', 'Value:', E);
  try
    AssertTrue('field', (F.Field = E) and (F.ActiveControl = E));
    AssertTrue('ok', F.OkButton.Default and (F.OkButton.ModalResult = mrOk));
    H := F.ClientHeight;
    E.HandleNeeded;
    FitDialogHeight(F);
    AssertEquals('height when shown', H, F.ClientHeight);
    AssertEquals('below the edit', E.Top + E.Height + DLG_PADDING + TH_FOOTER_HEIGHT,
      F.ClientHeight);
  finally
    F.Free;
  end;
end;

procedure TTestDialogs.TextForTools;
var
  F: TForm;
begin
  F := CreateMessageDialog('Save "a.bin"?', mtConfirmation, [mbYes, mbNo, mbCancel, mbHelp]);
  try
    AssertEquals('message', 'a message is open, title: "Confirmation", text: "Save "a.bin"?", ' +
      'buttons: Yes, No, Cancel', DialogText(F));
    TTHSimpleDialog(F).OnlyForUser := True;
    AssertEquals('for the user', 'Save "a.bin"?', DialogMessage(F));
    AssertEquals('permission', 'a question is open that only the user can answer', DialogText(F));
  finally
    F.Free;
  end;
  F := TTHSimpleDialog.CreateNew(nil);
  try
    F.Caption := 'Options';
    AssertEquals('dialog', 'the dialog "Options" is open', DialogText(F));
    AssertEquals('for the user', 'Options', DialogMessage(F));
  finally
    F.Free;
  end;
  AssertEquals('nothing open', '', OpenDialogText);
end;

procedure TTestDialogs.NoticeWhen;
var
  W: TNoticeWatch;

  procedure Check(const What: string; Expected: TNoticeStep; Now: QWord; Dialog: HWND;
    Front: Boolean; Working: Boolean = False);
  begin
    AssertEquals(What, Ord(Expected), Ord(W.Step(Now, Dialog, Front, Working)));
  end;

begin
  W := TNoticeWatch.Create;
  try
    Check('nothing open', nsNone, 0, 0, False);
    Check('opens behind', nsNone, 1000, 1, False);
    Check('not at once', nsNone, 1999, 1, False);
    Check('after a second', nsShow, 2000, 1, False);
    Check('only once', nsNone, 9000, 1, False);
    Check('looked at', nsHide, 10000, 1, True);
    Check('left again', nsNone, 20000, 1, False);
    Check('not even with a script', nsNone, 30000, 1, False, True);
    Check('answered', nsNone, 40000, 0, True);
    Check('opens in front', nsNone, 41000, 2, True);
    Check('left by the user', nsNone, 42000, 2, False);
    Check('no notice', nsNone, 50000, 2, False);
    Check('a script waits', nsNone, 51000, 2, False, True);
    Check('told', nsShow, 52000, 2, False, True);
    Check('another one on top', nsHide, 53000, 3, False);
    Check('told too', nsShow, 54000, 3, False);
    Check('closed', nsHide, 55000, 0, False);
    Check('opens behind', nsNone, 56000, 4, False);
    Check('looked at in time', nsNone, 56500, 4, True);
    Check('no notice', nsNone, 60000, 4, False);
  finally
    W.Free;
  end;
end;

procedure TTestDialogs.NoticeOneLine;
begin
  AssertTrue(NoticeText('Save changes?') = 'Save changes?');
  AssertTrue('lines', NoticeText('a'#13#10#13#10'b'#9'c ') = 'a b c');
  AssertTrue('fits', NoticeText('abcde', 5) = 'abcde');
  AssertTrue('cut', NoticeText('abcdef', 5) = 'abcd' + WideChar($2026));
  AssertTrue('surrogate pair', NoticeText('abc' + WideChar($D83D) + WideChar($DE00) + 'xx', 5) =
    'abc' + WideChar($2026));
end;

procedure TTestDialogs.InputHeight;
begin
  CheckInput(False);
end;

procedure TTestDialogs.CalcInputHeight;
begin
  CheckInput(True);
end;

// every handler a form resource names is there in the class (a missing one
// raises when the form loads); read from the resource, no form is created
procedure TTestDialogs.FormHandlersExist;

  procedure Check(AClass: TClass);
  var
    R: TResourceStream;
    Bin: TStringStream;
    L: TStringList;
    i, p: Integer;
    Line, Name: string;
  begin
    R := TResourceStream.Create(HInstance, UpperCase(AClass.ClassName), RT_RCDATA);
    Bin := TStringStream.Create('');
    L := TStringList.Create;
    try
      ObjectBinaryToText(R, Bin);
      L.Text := Bin.DataString;
      AssertTrue(AClass.ClassName + ' read', L.Count > 1);
      for i := 0 to L.Count - 1 do
      begin
        Line := Trim(L[i]);
        p := Pos(' = ', Line);
        if (p > 0) and (Copy(Line, 1, 2) = 'On') then
        begin
          Name := Copy(Line, p + 3, MaxInt);
          AssertTrue(AClass.ClassName + '.' + Name, AClass.MethodAddress(Name) <> nil);
        end;
      end;
    finally
      L.Free;
      Bin.Free;
      R.Free;
    end;
  end;

begin
  Check(TdlgTextBox);
  Check(TdlgSettings);
end;

{ --- a dialog that grows in OnShow ---------------------------------------- }

const
  GROWN = 120;

procedure TTestDialogs.Grow(Sender: TObject);
begin
  TForm(Sender).Height := TForm(Sender).Height + GROWN;
end;

// so high that it reaches below the screen if it only grows downwards
procedure TTestDialogs.CheckGrown(APosition: TPosition; Aligned: Boolean);
var
  F: TTHThemedForm;
  Work, R: TRect;
  H: Integer;
begin
  Work := Screen.PrimaryMonitor.WorkareaRect;
  F := TTHThemedForm.CreateNew(nil);
  try
    F.ShowInTaskBar := stNever;
    F.AlphaBlend := True;       // not to be seen
    F.AlphaBlendValue := 0;
    F.Position := APosition;
    F.OnShow := Grow;
    H := Work.Height - 220;
    F.SetBounds(Work.Left + 50, Work.Top + 90, 300, H);
    F.Show;
    GetWindowRect(F.Handle, R);
    AssertTrue('grown', F.Height = H + GROWN);
    if Aligned then
    begin
      AssertTrue('bottom on the screen', R.Bottom <= Work.Bottom);
      AssertTrue('top on the screen', R.Top >= Work.Top);
    end
    else
      AssertEquals('not moved', Work.Top + 90, F.Top);
  finally
    F.Free;
  end;
end;

procedure TTestDialogs.GrownStaysOnScreen;
begin
  CheckGrown(poScreenCenter, True);
end;

procedure TTestDialogs.GrownKeepsOwnPlace;
begin
  CheckGrown(poDesigned, False);
end;

{ TTestDialogFit }

type
  TDialogSize = record
    Name: string;
    W, H, MinW, MinH: Integer; // client sizes, as in the form files
  end;

const
  FRAME_W = 16; // a window with a sizing frame, 96 dpi
  FRAME_H = 39;
  BAR = 17;
  TASKBAR = 48;
  DIALOGS: array[0..4] of TDialogSize = (
    (Name: 'printing'; W: 900; H: 660; MinW: 700; MinH: 480),
    (Name: 'settings'; W: 860; H: 640; MinW: 640; MinH: 400),
    (Name: 'statistics'; W: 1076; H: 640; MinW: 960; MinH: 560),
    (Name: 'process'; W: 840; H: 617; MinW: 700; MinH: 520),
    (Name: 'file properties'; W: 440; H: 542; MinW: 440; MinH: 542));

// the work area the program sees: windows scales it, so the screen is smaller for it
function ScaledWork(W, H, Percent: Integer): TRect;
begin
  Result := Rect(0, 0, W * 100 div Percent, H * 100 div Percent - TASKBAR);
end;

{ the dialog of a minimized window was in the upper left corner }
procedure TTestDialogs.CentredWhileMinimized;
var
  Main: TForm;
  F: TTHThemedForm;
  R, Work: TRect;
begin
  Main := TForm.CreateNew(nil);
  F := nil;
  try
    Main.Position := poDesigned;
    Main.SetBounds(100, 100, 400, 300);
    Main.HandleNeeded;
    ShowWindow(Main.Handle, SW_SHOWMINNOACTIVE);
    AssertTrue('minimized', IsIconic(Main.Handle));
    F := TTHThemedForm.CreateNew(Main);
    F.BorderStyle := bsDialog;
    F.SetBounds(0, 0, 300, 200);
    F.Position := poOwnerFormCenter;
    F.AlphaBlend := True;       // not to be seen
    F.AlphaBlendValue := 0;
    // the lcl gives the place to windows only when it is shown
    F.Show;
    AssertTrue(GetWindowRect(F.Handle, R));
    Work := Screen.MonitorFromPoint(Point(200, 200)).WorkareaRect;
    AssertTrue(Format('x: %d to %d', [R.Left, R.Right]),
      Abs(R.Left - Work.Left - (Work.Right - R.Right)) <= 2);
    AssertTrue(Format('y: %d to %d', [R.Top, R.Bottom]),
      Abs(R.Top - Work.Top - (Work.Bottom - R.Bottom)) <= 2);
  finally
    F.Free;
    Main.Free;
  end;
end;

procedure TTestDialogFit.TearDown;
begin
  TestWorkArea := Rect(0, 0, 0, 0);
end;

procedure TTestDialogFit.CheckFit(const AWhat: string; const AWork: TRect);
var
  D: TDialogSize;
  R: TRect;
  F: TDialogFit;
  S: string;
  W, H: Integer;
begin
  for D in DIALOGS do
  begin
    S := AWhat + ', ' + D.Name;
    W := D.W + FRAME_W;
    H := D.H + FRAME_H;
    // centred, as the lcl does it: not above or left of the work area
    R := Bounds(AWork.Left + Max(0, (AWork.Width - W) div 2),
      AWork.Top + Max(0, (AWork.Height - H) div 2), W, H);
    F := FitDialog(R, AWork, Point(D.MinW + FRAME_W, D.MinH + FRAME_H), Point(BAR, BAR));
    AssertTrue(S + ': left', F.Window.Left >= AWork.Left);
    AssertTrue(S + ': top', F.Window.Top >= AWork.Top);
    AssertTrue(S + ': right', F.Window.Right <= AWork.Right);
    AssertTrue(S + ': bottom', F.Window.Bottom <= AWork.Bottom);
    AssertEquals(S + ': scrolls', (D.MinW + FRAME_W > AWork.Width) or
      (D.MinH + FRAME_H > AWork.Height), F.Scroll);
    if (W <= AWork.Width) and (H <= AWork.Height) then
      AssertTrue(S + ': unchanged', EqualRect(R, F.Window))
    else
      AssertEquals(S + ': all of the height', Min(H, AWork.Height), F.Window.Height);
  end;
end;

procedure TTestDialogFit.Scalings;
begin
  CheckFit('1366x768 100 %', ScaledWork(1366, 768, 100));
  CheckFit('1366x768 125 %', ScaledWork(1366, 768, 125));
  CheckFit('1366x768 150 %', ScaledWork(1366, 768, 150));
  CheckFit('1920x1080 100 %', ScaledWork(1920, 1080, 100));
  CheckFit('1920x1080 150 %', ScaledWork(1920, 1080, 150));
  CheckFit('1920x1080 175 %', ScaledWork(1920, 1080, 175));
end;

// left of and above the primary one: negative places
procedure TTestDialogFit.OtherMonitors;
var
  R: TRect;
begin
  R := ScaledWork(1920, 1080, 175);
  OffsetRect(R, -R.Width, 0);
  CheckFit('left', R);
  R := ScaledWork(1920, 1080, 175);
  OffsetRect(R, 200, -617);
  CheckFit('above', R);
  R := ScaledWork(1366, 768, 150);
  OffsetRect(R, 1920, 300);
  CheckFit('right', R);
end;

procedure TTestDialogFit.LargeScreenUnchanged;
var
  R: TRect;
  F: TDialogFit;
begin
  R := Bounds(100, 50, 900, 700);
  F := FitDialog(R, Rect(0, 0, 1920, 1032), Point(900, 700), Point(BAR, BAR));
  AssertTrue('same', EqualRect(R, F.Window));
  AssertFalse('no bars', F.Scroll);
  // partly outside: moved, not smaller
  F := FitDialog(Bounds(1500, 600, 900, 700), Rect(0, 0, 1920, 1032), Point(900, 700), Point(BAR, BAR));
  AssertTrue('moved', EqualRect(Bounds(1020, 332, 900, 700), F.Window));
end;

// the vertical bar takes no width from the content
procedure TTestDialogFit.RoomForOneBar;
var
  F: TDialogFit;
begin
  F := FitDialog(Bounds(100, 0, 456, 573), Rect(0, 0, 1097, 500), Point(456, 573), Point(BAR, BAR));
  AssertTrue('scrolls', F.Scroll);
  AssertEquals('wider', 456 + BAR, F.Window.Width);
  AssertEquals('height', 500, F.Window.Height);
end;

const
  TEST_W = 500;
  TEST_H = 400;

// a footer, a button in the middle of the content, one at its lower right edge
function TTestDialogFit.NewDialog(ASizeable: Boolean): TTHThemedForm;
var
  Dlg: TTHThemedForm;

  function Button(const AName: string; X, Y: Integer): TTHButton;
  begin
    Result := TTHButton.Create(Dlg);
    Result.Name := AName;
    Result.SetBounds(X, Y, 92, 32);
    Result.Parent := Dlg;
  end;

var
  Footer: TTHFooter;
begin
  Result := TTHThemedForm.CreateNew(nil);
  Dlg := Result;
  Result.ShowInTaskBar := stNever;
  Result.AlphaBlend := True;       // not to be seen
  Result.AlphaBlendValue := 0;
  Result.Position := poDesigned;
  if not ASizeable then
    Result.BorderStyle := bsDialog;
  Result.ClientWidth := TEST_W;
  Result.ClientHeight := TEST_H;
  Footer := TTHFooter.Create(Result);
  Footer.Name := 'pnFooter';
  Footer.Parent := Result;
  Button('btnTop', 20, 20);
  Button('btnLast', 388, TEST_H - TH_FOOTER_HEIGHT - 20 - 32).Anchors := [akRight, akBottom];
end;

procedure TTestDialogFit.FooterInWorkArea;
var
  F: TTHThemedForm;
  R: TRect;
  Footer, Last: TControl;
begin
  F := NewDialog(False);
  try
    TestWorkArea := Bounds(60, 40, 700, 300);
    F.Show;
    GetWindowRect(F.Handle, R);
    AssertEquals('top', 40, R.Top);
    AssertEquals('bottom', 340, R.Bottom);
    Footer := TControl(F.FindComponent('pnFooter'));
    Last := TControl(F.FindComponent('btnLast'));
    AssertTrue('footer of the form', Footer.Parent = F);
    AssertEquals('footer at the bottom', F.ClientHeight, Footer.Top + Footer.Height);
    AssertTrue('content scrolls', Last.Parent.Parent is TTHDialogScroller);
    AssertEquals('above the footer', Footer.Top, Last.Parent.Parent.Height);
    AssertEquals('whole content', TEST_H - TH_FOOTER_HEIGHT, Last.Parent.Height);
    AssertEquals('whole width', TEST_W, Last.Parent.Width);
  finally
    F.Free;
  end;
end;

// the hint about administrator rights puts all controls on a panel
procedure TTestDialogFit.FooterWithHint;
var
  F: TTHThemedForm;
  Hint, Footer, Last: TControl;
  Box: TWinControl;
  H: Integer;
begin
  F := NewDialog(False);
  try
    AddElevationHint(F, 'Needs more rights');
    Hint := TControl(F.FindComponent('pnElevationHint'));
    Footer := TControl(F.FindComponent('pnFooter'));
    Last := TControl(F.FindComponent('btnLast'));
    H := Hint.Height;
    TestWorkArea := Bounds(60, 40, 700, 300);
    F.Show;
    Box := Last.Parent.Parent;
    AssertTrue('content scrolls', Box is TTHDialogScroller);
    AssertTrue('footer does not', Footer.Parent = Box.Parent);
    AssertTrue('hint does not', Hint.Parent = F);
    AssertEquals('footer at the bottom', F.ClientHeight,
      Footer.Parent.Top + Footer.Top + Footer.Height);
    AssertEquals('hint', H, Hint.Height);
    AssertEquals('whole content', TEST_H - TH_FOOTER_HEIGHT, Last.Parent.Height);
  finally
    F.Free;
  end;
end;

procedure TTestDialogFit.AnchorsKeepDistance;
var
  F: TTHThemedForm;
  Last: TControl;
begin
  F := NewDialog(False);
  try
    Last := TControl(F.FindComponent('btnLast'));
    // as in the dialog for process memory: a neighbour of the footer
    Last.AnchorSide[akBottom].Control := TControl(F.FindComponent('pnFooter'));
    Last.AnchorSide[akBottom].Side := asrTop;
    Last.BorderSpacing.Bottom := 20;
    TestWorkArea := Bounds(60, 40, 700, 300);
    F.Show;
    AssertTrue('neighbour', Last.AnchorSide[akBottom].Control = Last.Parent);
    AssertEquals('bottom', Last.Parent.Height - 20, Last.Top + Last.Height);
    AssertEquals('right', Last.Parent.Width - 20, Last.Left + Last.Width);
  finally
    F.Free;
  end;
end;

// the smaller size is only for that screen
procedure TTestDialogFit.ShownAgainLarger;
var
  F: TTHThemedForm;
  Last: TControl;
begin
  F := NewDialog(False);
  try
    TestWorkArea := Bounds(0, 0, 700, 300);
    F.Show;
    AssertTrue('smaller', F.ClientHeight < 300);
    F.Hide;
    TestWorkArea := Bounds(0, 0, 1200, 800);
    F.Show;
    AssertEquals('height', TEST_H, F.ClientHeight);
    AssertEquals('width', TEST_W, F.ClientWidth);
    Last := TControl(F.FindComponent('btnLast'));
    AssertEquals('content', TEST_H - TH_FOOTER_HEIGHT, Last.Parent.Height);
    AssertFalse('no bar', TTHDialogScroller(Last.Parent.Parent).VertScrollBar.IsScrollBarVisible);
  finally
    F.Free;
  end;
end;

procedure TTestDialogFit.FocusScrolls;
var
  F: TTHThemedForm;
  Top, Last: TWinControl;
  Box: TTHDialogScroller;
begin
  F := NewDialog(False);
  try
    Top := TWinControl(F.FindComponent('btnTop'));
    Last := TWinControl(F.FindComponent('btnLast'));
    F.ActiveControl := Top;
    TestWorkArea := Bounds(0, 0, 700, 300);
    F.Show;
    AssertTrue('focus kept', F.ActiveControl = Top);
    Box := TTHDialogScroller(Last.Parent.Parent);
    AssertEquals('at the top', 0, Box.VertScrollBar.Position);
    F.ActiveControl := Last;
    F.SetFocusedControl(Last);
    AssertTrue('scrolled', Last.Top + Last.Height - Box.VertScrollBar.Position <= Box.ClientHeight);
  finally
    F.Free;
  end;
end;

// it saves its size: what the user chose stays
procedure TTestDialogFit.ToolWindowStays;
var
  F: TTHThemedForm;
begin
  F := NewDialog(True);
  try
    TestWorkArea := Bounds(0, 0, 700, 300);
    F.Show;
    AssertEquals('height', TEST_H, F.ClientHeight);
  finally
    F.Free;
  end;
end;

initialization
  RegisterTest(TTestDialogs);
  RegisterTest(TTestDialogFit);
end.
