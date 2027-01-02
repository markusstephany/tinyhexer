{ Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.

  Tiny Hexer: the base of all forms. Settings and help are in TMTHForm
  (uMTHForm). }

unit THThemedForm;

{$MODE DELPHI}

interface

uses
  LCLType, Windows, Classes, Controls, Forms, LMessages, Menus, ActnList, THDialogFit; // LCLType: TCreateParams

type
  { the windows a dialog could belong to, for ChooseDialogOwner }
  TOwnerCandidates = record
    Hint: HWND;          // the window the caller named
    Active: HWND;        // the active window of the thread
    Main: HWND;          // the main window of the program (0 in a dll)
    ScreenActive: HWND;  // the active form of this Screen
  end;

  { what ChooseDialogOwner asks about a window: the api in DialogOwner,
    fakes in the unit tests }
  TOwnerProbes = record
    Root: function(W: HWND): HWND;       // the top level window (GA_ROOT)
    Usable: function(W: HWND): Boolean;  // a visible window of this process
    Enabled: function(W: HWND): Boolean;
    LastPopup: function(W: HWND): HWND;  // GetLastActivePopup
  end;

  TTHThemedForm = class(TForm)
  private
    FOwnerHint: HWND;
    FModalOwner: HWND;           // the owner while modal, see CreateParams
    FDisabledOwner: HWND;        // an owner not of this Screen, disabled while modal
    FWindowWidth: Integer;
    FWindowHeight: Integer;
    FThemed: Boolean;            // the theme was put on the form once
    FListClosedByKey: TObject;
    FUserSizing: Boolean;        // the user drags the frame
    FLastW, FLastH: Integer;
    FScroller: TTHDialogScroller; // the content of a dialog larger than the screen
    FFitted: Boolean;             // made smaller for the screen, see FitToScreen
    FFitSize, FFullSize, FFullMin: TPoint; // client sizes: made smaller, before, its least
    procedure WMEnterSizeMove(var Message: TLMessage); message WM_ENTERSIZEMOVE;
    procedure WMExitSizeMove(var Message: TLMessage); message WM_EXITSIZEMOVE;
    procedure WindowConstraints;
    procedure CheckButtons;
    procedure HelpButtonClick(Sender: TObject);
    procedure HookCombos(AParent: TWinControl);
    procedure NameGlyphButtons(AParent: TWinControl);
    procedure ComboKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure ComboKeyUp(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure ComboCloseUp(Sender: TObject);
    procedure EnableOwner;
    procedure CMShowingChanged(var Message: TLMessage); message CM_SHOWINGCHANGED;
    procedure WMCloseQuery(var Message: TLMessage); message LM_CLOSEQUERY;
    function HelpKeyTaken(AFocused: HWND): Boolean;
    procedure WMHelp(var Message: TLMHelp); message LM_HELP;
    function BelongsToMainWindow: Boolean;
    procedure FitToScreen;
    procedure UndoFit;
  protected
    { the owner window when shown modally: DialogOwner(OwnerHint); 0 leaves
      it to the lcl }
    function ModalOwner: HWND; virtual;
    procedure CreateParams(var Params: TCreateParams); override;
    { the help button and F1: the help page of the form }
    procedure ShowFormHelp; virtual;
    procedure DoShow; override;
    procedure Resize; override;
    { after a switch between light and dark, once the theme's colours are on
      the controls: for the colours the form keeps elsewhere }
    procedure ThemeChanged; virtual;
    { controls that are put on the form after it was loaded }
    procedure ControlsAdded(AParent: TWinControl);
  public
    { in the middle of the screen while the window to centre on is minimized }
    procedure MoveToDefaultPosition; override;
    procedure Loaded; override;
    // is it the shortcut of a command of this form, even if switched off for the moment
    function OwnsShortCut(Key: TShortCut): Boolean; virtual;
    function SetFocusedControl(Control: TWinControl): Boolean; override;
    function ShowModal: Integer; override;
    { was a choice (OK and Cancel, Yes and No) answered with the button for the escape key.
      closing a window that only shows something is none }
    function Declined(AResult: TModalResult): Boolean;
    { the window the caller wants as owner of the modal form, see DialogOwner }
    property OwnerHint: HWND read FOwnerHint write FOwnerHint;
  published
    { Width/Height of a vcl form are window sizes, in the lcl client sizes;
      so the lfm files have them under these names }
    property WindowWidth: Integer read FWindowWidth write FWindowWidth default 0;
    property WindowHeight: Integer read FWindowHeight write FWindowHeight default 0;
  end;

{ the owner of a dialog: the window the user deals with right now, always a
  top level window of this process. in this order: Hint, the
  active window (also a form of a script), the main window (in
  the background, e.g. for a question over mcp), the active form of Screen
  (in a dll). a disabled window stands for the dialog that blocks it (its
  last active popup). 0: none, the lcl decides. }
function DialogOwner(Hint: HWND = 0): HWND;
// the choice of DialogOwner, with the questions about the windows in P
function ChooseDialogOwner(const C: TOwnerCandidates; const P: TOwnerProbes): HWND;

var
  // a modal window has ended
  DialogEnded: procedure(ADeclined: Boolean) = nil;
  // for the tests: the work area the dialogs have to fit in, instead of that of the screen
  TestWorkArea: TRect = (Left: 0; Top: 0; Right: 0; Bottom: 0);

implementation

uses
  SysUtils, Math, StdCtrls, Buttons, THThemeCore, THButtons, THThemeApply, THAccessible, THShortcutEdit;


resourcestring
  STR_FONT_BUTTON = 'Font...';

type
  TWTAOptions = record
    dwFlags, dwMask: DWORD;
  end;

function SetWindowThemeAttribute(Wnd: HWND; Attr: Integer; pvAttribute: Pointer;
  cbAttribute: DWORD): HRESULT; stdcall; external 'uxtheme.dll';

{ windows would show the icon of the window class instead; the theme can
  leave out the icon (and the menu behind it) and keeps the close button }
procedure HideCaptionIcon(Wnd: HWND);
const
  WTA_NONCLIENT = 1;
  WTNCA_NODRAWICON = 2;
  WTNCA_NOSYSMENU = 4;
var
  O: TWTAOptions;
begin
  O.dwFlags := WTNCA_NODRAWICON or WTNCA_NOSYSMENU;
  O.dwMask := WTNCA_NODRAWICON or WTNCA_NOSYSMENU;
  SetWindowThemeAttribute(Wnd, WTA_NONCLIENT, @O, SizeOf(O));
end;

{ owner of dialogs }

function ChooseDialogOwner(const C: TOwnerCandidates; const P: TOwnerProbes): HWND;

  function Take(W: HWND): HWND;
  var
    Popup: HWND;
  begin
    Result := 0;
    if W = 0 then
      Exit;
    // a docked tool window: the main window
    W := P.Root(W);
    if (W = 0) or not P.Usable(W) then
      Exit;
    if not P.Enabled(W) then
    begin
      Popup := P.LastPopup(W);
      if (Popup <> 0) and (Popup <> W) and P.Usable(Popup) then
        W := Popup;
    end;
    Result := W;
  end;

begin
  Result := Take(C.Hint);
  if Result = 0 then
    Result := Take(C.Active);
  if Result = 0 then
    Result := Take(C.Main);
  if Result = 0 then
    Result := Take(C.ScreenActive);
end;

function ProbeRoot(W: HWND): HWND;
begin
  Result := GetAncestor(W, GA_ROOT);
end;

function ProbeUsable(W: HWND): Boolean;
var
  Pid: DWORD;
begin
  Result := IsWindow(W) and IsWindowVisible(W);
  if Result then
  begin
    Pid := 0;
    GetWindowThreadProcessId(W, Pid);
    Result := Pid = GetCurrentProcessId;
  end;
end;

function ProbeEnabled(W: HWND): Boolean;
begin
  Result := IsWindowEnabled(W);
end;

function ProbeLastPopup(W: HWND): HWND;
begin
  Result := GetLastActivePopup(W);
end;

function DialogOwner(Hint: HWND): HWND;
var
  C: TOwnerCandidates;
  P: TOwnerProbes;
begin
  C.Hint := Hint;
  C.Active := GetActiveWindow;
  C.Main := 0;
  if Assigned(Application.MainForm) and Application.MainForm.HandleAllocated then
    C.Main := Application.MainForm.Handle;
  C.ScreenActive := 0;
  if Assigned(Screen.ActiveForm) and Screen.ActiveForm.HandleAllocated then
    C.ScreenActive := Screen.ActiveForm.Handle;
  P.Root := ProbeRoot;
  P.Usable := ProbeUsable;
  P.Enabled := ProbeEnabled;
  P.LastPopup := ProbeLastPopup;
  Result := ChooseDialogOwner(C, P);
end;

// a form of this Screen (the lcl disables those for a modal form itself)
function IsScreenForm(W: HWND): Boolean;
var
  i: Integer;
begin
  for i := 0 to Screen.CustomFormCount - 1 do
    if Screen.CustomForms[i].HandleAllocated and (Screen.CustomForms[i].Handle = W) then
      Exit(True);
  Result := False;
end;

{ TTHThemedForm }

procedure TTHThemedForm.ShowFormHelp;
begin
end;

function TTHThemedForm.OwnsShortCut(Key: TShortCut): Boolean;
var
  i, j: Integer;
  L: TActionList;
begin
  if (Menu <> nil) and (Menu.FindItem(Key, fkShortCut) <> nil) then
    Exit(True);
  for i := 0 to ComponentCount - 1 do
    if Components[i] is TActionList then
    begin
      L := TActionList(Components[i]);
      for j := 0 to L.ActionCount - 1 do
        if (L.Actions[j] is TCustomAction) and (TCustomAction(L.Actions[j]).ShortCut = Key) then
          Exit(True);
    end;
  Result := False;
end;

{ F1 is for something else: for the field of a shortcut, or, in the main window
  and all that is in it, for a command. the shortcuts of the main window do not
  work in the other windows }
function TTHThemedForm.HelpKeyTaken(AFocused: HWND): Boolean;
var
  Main: TCustomForm;
begin
  if FindControl(AFocused) is TTHShortcutEdit then
    Exit(True);
  Main := Application.MainForm;
  Result := (Main is TTHThemedForm) and Main.HandleAllocated and HandleAllocated and
    (GetAncestor(Handle, GA_ROOT) = Main.Handle) and
    TTHThemedForm(Main).OwnsShortCut(ShortCut(VK_F1, GetKeyShiftState));
end;

{ F1. the lcl asks the focused control, but that finds no help: there is no
  help system of the lcl, a control with an action has the name of the action
  as keyword, and the empty workspace is no control. windows asks for help after
  every F1, also if a shortcut has taken the key already }
procedure TTHThemedForm.WMHelp(var Message: TLMHelp);
begin
  if not (csDesigning in ComponentState) and (Message.HelpInfo <> nil) and
    (Message.HelpInfo^.iContextType = HELPINFO_WINDOW) then
  begin
    if not HelpKeyTaken(HWND(Message.HelpInfo^.hItemHandle)) then
      ShowFormHelp;
    Message.Result := 1;
  end
  else
    inherited;
end;

procedure TTHThemedForm.ThemeChanged;
begin
end;

{ the forms follow a switch of the design: pass 2 of the listener of
  THThemeApply (ThemeForms), after the controls of all forms got the theme's
  colours; the listener paints the form anew afterwards }
function ThemedFormHook(AForm: TCustomForm): Boolean;
begin
  Result := AForm is TTHThemedForm;
  if Result then
    TTHThemedForm(AForm).ThemeChanged;
end;

procedure TTHThemedForm.HelpButtonClick(Sender: TObject);
begin
  ShowFormHelp;
end;

{ the buttons of the footer show text only; an empty
  caption gets the usual one }
procedure TTHThemedForm.CheckButtons;

  procedure Check(const AName, ACaption: string; AHandler: TNotifyEvent = nil);
  var
    C: TComponent;
  begin
    C := FindComponent(AName);
    if not (C is TTHButton) then
      Exit;
    if TTHButton(C).Caption = '' then
      TTHButton(C).Caption := ACaption;
    if Assigned(AHandler) then
      TTHButton(C).OnClick := AHandler;
  end;

begin
  Check('btnFont', STR_FONT_BUTTON);
  Check('btnOK', 'OK');
  Check('btnCancel', 'Cancel');
  Check('btnHelp', '&Help', HelpButtonClick);
  Check('btnHelp_NoH', '&Help');
  Check('btnClose', '&Close');
end;

{ Constraints and Width/Height apply to the whole window in the vcl
  (GetWindowRect), in the lcl to the client area. the frame comes from windows
  for the border style of the form. }
procedure TTHThemedForm.WindowConstraints;
var
  R: TRect;
  Style, ExStyle: DWORD;
  DX, DY: Integer;
begin
  Style := WS_CAPTION;
  ExStyle := 0;
  case BorderStyle of
    bsNone: Exit;
    bsSizeable: Style := Style or WS_THICKFRAME;
    bsDialog: ExStyle := WS_EX_DLGMODALFRAME;
    bsToolWindow: ExStyle := WS_EX_TOOLWINDOW;
    bsSizeToolWin:
      begin
        Style := Style or WS_THICKFRAME;
        ExStyle := WS_EX_TOOLWINDOW;
      end;
  end;
  R := Rect(0, 0, 0, 0);
  AdjustWindowRectEx(R, Style, False, ExStyle);
  DX := R.Right - R.Left;
  DY := R.Bottom - R.Top;
  if FWindowWidth > 0 then
    ClientWidth := Max(0, FWindowWidth - DX);
  if FWindowHeight > 0 then
    ClientHeight := Max(0, FWindowHeight - DY);
  with Constraints do
  begin
    if MinWidth > 0 then MinWidth := Max(0, MinWidth - DX);
    if MinHeight > 0 then MinHeight := Max(0, MinHeight - DY);
    if MaxWidth > 0 then MaxWidth := Max(1, MaxWidth - DX);
    if MaxHeight > 0 then MaxHeight := Max(1, MaxHeight - DY);
  end;
end;

// if return or escape only closes the dropped down list of a combo box,
// the lcl still fires ok or cancel of the dialog on key up (the vcl does not).
// order when closing by key: KeyDown, CloseUp, KeyUp
procedure TTHThemedForm.ComboKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  FListClosedByKey := nil;
end;

procedure TTHThemedForm.ComboCloseUp(Sender: TObject);
begin
  FListClosedByKey := Sender;
end;

procedure TTHThemedForm.ComboKeyUp(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if (FListClosedByKey = Sender) and ((Key = VK_RETURN) or (Key = VK_ESCAPE)) then
    Key := 0;
  FListClosedByKey := nil;
end;

procedure TTHThemedForm.HookCombos(AParent: TWinControl);
var
  i: Integer;
  C: TControl;
begin
  for i := 0 to AParent.ControlCount - 1 do
  begin
    C := AParent.Controls[i];
    if (C is TComboBox) and not Assigned(TComboBox(C).OnKeyDown) and
      not Assigned(TComboBox(C).OnKeyUp) and not Assigned(TComboBox(C).OnCloseUp) then
    begin
      TComboBox(C).OnKeyDown := ComboKeyDown;
      TComboBox(C).OnKeyUp := ComboKeyUp;
      TComboBox(C).OnCloseUp := ComboCloseUp;
    end;
    if C is TWinControl then
      HookCombos(TWinControl(C));
  end;
end;

procedure TTHThemedForm.NameGlyphButtons(AParent: TWinControl);
var
  i: Integer;
  C: TControl;
  s: string;
begin
  // a button with only a glyph gets its hint as window text, so that screen
  // readers (and the ui tests) know it by a name
  for i := 0 to AParent.ControlCount - 1 do
  begin
    C := AParent.Controls[i];
    if (C is TCustomBitBtn) and TCustomBitBtn(C).HandleAllocated then
    begin
      s := C.Caption;
      if s = '' then
        s := GetShortHint(C.Hint);
      SetWindowTextW(TCustomBitBtn(C).Handle, PWideChar(UTF8Decode(s)));
    end;
    if C is TWinControl then
      NameGlyphButtons(TWinControl(C));
  end;
end;

procedure TTHThemedForm.Loaded;
begin
  WindowConstraints; // before TControl.Loaded, which already limits the size
  inherited;
  HelpKeyword := LowerCase(ClassName);
  HelpType := htKeyword;
  CheckButtons;
  HookCombos(Self);
end;

procedure TTHThemedForm.ControlsAdded(AParent: TWinControl);
begin
  HookCombos(AParent);
  if not FThemed then
    Exit; // DoShow does the rest
  ApplyTheme(Self);
  NameGlyphButtons(AParent);
  ApplyWindowTheme(Self);
end;

procedure TTHThemedForm.DoShow;
var
  OldW, OldH: Integer;
begin
  OldW := Width;
  OldH := Height;
  UndoFit;
  if not FThemed then
  begin
    ApplyTheme(Self);
    FThemed := True;
  end;
  inherited;
  NameGlyphButtons(Self);
  // docked in the main window (THDocking): no window of its own
  if Parent <> nil then
    Exit;
  FitDialogHeight(Self);
  // the vcl aligns the window only after OnShow (CMShowingChanged), the lcl
  // before. if the size changed since (the hint about administrator rights,
  // the format selection of the import), align again: otherwise the buttons
  // can end up behind the taskbar
  if (Position in [poScreenCenter, poDesktopCenter, poMainFormCenter, poOwnerFormCenter]) and
    ((Width <> OldW) or (Height <> OldH)) then
    MoveToDefaultPosition;
  FitToScreen;
  // like the dialogs of windows 11 a modal dialog has no icon
  if (fsModal in FormState) and HandleAllocated then
    HideCaptionIcon(Handle);
  ApplyWindowTheme(Self);
  // a tool window created before the main window had its handle (restored
  // at the start) got the hidden application window as owner
  if HandleAllocated and BelongsToMainWindow
    and (GetWindow(Handle, GW_OWNER) <> Application.MainFormHandle) then
    SetWindowLongPtr(Handle, GWLP_HWNDPARENT, LONG_PTR(Application.MainFormHandle));
end;

{ a minimized window has no place of its own on the screen (-32000), the lcl
  puts the dialog into the upper left corner then. windows tells the screen on
  which the window was before, for an editor window that of the main window }
procedure TTHThemedForm.MoveToDefaultPosition;
var
  Buddy: TCustomForm;
  Wnd: HWND;
  M: TMonitor;
  R, Work: TRect;
begin
  Buddy := nil;
  if (Position = poOwnerFormCenter) and (Owner is TCustomForm) then
    Buddy := TCustomForm(Owner)
  else if Position in [poOwnerFormCenter, poMainFormCenter] then
    Buddy := Application.MainForm;
  if (Parent = nil) and (ParentWindow = 0) and (Buddy <> nil) and (Buddy <> Self) and
    Buddy.HandleAllocated then
  begin
    Wnd := GetAncestor(Buddy.Handle, GA_ROOT);
    M := nil;
    if IsIconic(Wnd) then
      M := Screen.MonitorFromWindow(Wnd);
    if M <> nil then
    begin
      Work := M.WorkareaRect;
      if not HandleAllocated or not GetWindowRect(Handle, R) then
        R := BoundsRect;
      SetBounds(Max(Work.Left, (Work.Left + Work.Right - R.Width) div 2),
        Max(Work.Top, (Work.Top + Work.Bottom - R.Height) div 2),
        Width, Height);
      Exit;
    end;
  end;
  inherited MoveToDefaultPosition;
end;

{ a dialog larger than the work area of its screen gets smaller, so that its
  footer can be reached; below its least size the content scrolls. only
  dialogs, which never save their size (TMTHForm.KeepsState): the tool windows
  stay as the user left them }
procedure TTHThemedForm.FitToScreen;
var
  R, Work: TRect;
  M: TMonitor;
  Min, Bars, Frame: TPoint;
  Fit: TDialogFit;
begin
  if not ((fsModal in FormState) or (BorderStyle = bsDialog)) or (Parent <> nil) or
    (FormStyle = fsMDIChild) or (WindowState <> wsNormal) or not HandleAllocated or
    not GetWindowRect(Handle, R) then
    Exit;
  Work := TestWorkArea;
  if IsRectEmpty(Work) then
  begin
    // the screen of its middle: the one it was centred on
    M := Screen.MonitorFromPoint(Point((R.Left + R.Right) div 2, (R.Top + R.Bottom) div 2));
    if M = nil then
      Exit;
    Work := M.WorkareaRect;
  end;
  Frame := Point(R.Right - R.Left - Width, R.Bottom - R.Top - Height);
  Min := Point(Width, Height);
  if BorderStyle in [bsSizeable, bsSizeToolWin] then
  begin
    if Constraints.MinWidth > 0 then
      Min.X := Constraints.MinWidth;
    if Constraints.MinHeight > 0 then
      Min.Y := Constraints.MinHeight;
  end;
  Bars := Point(GetSystemMetrics(SM_CXVSCROLL), GetSystemMetrics(SM_CYHSCROLL));
  Fit := FitDialog(R, Work, Point(Min.X + Frame.X, Min.Y + Frame.Y), Bars);
  if EqualRect(Fit.Window, R) then
    Exit;
  FFullSize := Point(Width, Height);
  FFullMin := Point(Constraints.MinWidth, Constraints.MinHeight);
  if Fit.Scroll and (FScroller = nil) then
  begin
    FScroller := TTHDialogScroller.CreateFor(Self, Min.X, Min.Y);
    NameGlyphButtons(Self); // the controls got new windows
  end;
  FFitSize := Point(Fit.Window.Right - Fit.Window.Left - Frame.X,
    Fit.Window.Bottom - Fit.Window.Top - Frame.Y);
  Constraints.MinWidth := Math.Min(FFullMin.X, FFitSize.X);
  Constraints.MinHeight := Math.Min(FFullMin.Y, FFitSize.Y);
  SetBounds(Fit.Window.Left, Fit.Window.Top, FFitSize.X, FFitSize.Y);
  FFitted := (FFitSize.X <> FFullSize.X) or (FFitSize.Y <> FFullSize.Y);
  if (FScroller <> nil) and (ActiveControl <> nil) then
    FScroller.ScrollInView(ActiveControl);
end;

{ a dialog shown again, maybe on a larger screen }
procedure TTHThemedForm.UndoFit;
begin
  if not FFitted then
    Exit;
  FFitted := False;
  if (Width = FFitSize.X) and (Height = FFitSize.Y) then
    SetBounds(Left, Top, FFullSize.X, FFullSize.Y);
  Constraints.MinWidth := FFullMin.X;
  Constraints.MinHeight := FFullMin.Y;
end;

// the lcl does not scroll to the control that gets the focus
function TTHThemedForm.SetFocusedControl(Control: TWinControl): Boolean;
begin
  Result := inherited SetFocusedControl(Control);
  if Result and (FScroller <> nil) and FScroller.ContainsControl(Control) then
    FScroller.ScrollInView(Control);
end;

{ a window that is not modal has the main window as owner: windows keeps it in
  front of the main window, but not in front of other programs (as fsStayOnTop
  does, the lcl does not take it back in every case) }
function TTHThemedForm.BelongsToMainWindow: Boolean;
begin
  Result := not (fsModal in FormState) and (FormStyle <> fsMDIChild)
    and (Parent = nil) and (ParentWindow = 0)
    and Assigned(Application.MainForm) and (Application.MainForm <> Self)
    and Application.MainForm.HandleAllocated;
end;

function TTHThemedForm.ModalOwner: HWND;
begin
  Result := DialogOwner(FOwnerHint);
end;

procedure TTHThemedForm.CreateParams(var Params: TCreateParams);
begin
  inherited CreateParams(Params);
  // the window made anew while modal (e.g. a change of the border style)
  // keeps the owner ShowModal chose
  if (FModalOwner <> 0) and (Parent = nil) and (ParentWindow = 0) then
    Params.WndParent := FModalOwner
  // also if the window is made anew, e.g. when it leaves a dock
  else if BelongsToMainWindow then
    Params.WndParent := Application.MainFormHandle;
end;

{ the owner of a modal form comes from ModalOwner. pmAuto: with pmNone the
  lcl makes the window anew at the start and the end of ShowModal, and the
  owner set here would be lost. a window of another Screen (a form of a
  script) is not disabled by the lcl: the owner is disabled here,
  as a message box of windows does. }
function TTHThemedForm.Declined(AResult: TModalResult): Boolean;
var
  i: Integer;
  B, No: TTHButton;
  Choice: Boolean;
begin
  No := nil;
  Choice := False;
  for i := 0 to ComponentCount - 1 do
    if Components[i] is TTHButton then
    begin
      B := TTHButton(Components[i]);
      if B.Cancel then
        No := B
      else if B.Default or not (B.ModalResult in [mrNone, mrCancel, mrNo]) then
        Choice := True;
    end;
  Result := Choice and (No <> nil) and ((AResult = mrCancel) or (AResult = No.ModalResult));
end;

function TTHThemedForm.ShowModal: Integer;
var
  Owner: HWND;
begin
  Owner := ModalOwner;
  if HandleAllocated and (Owner = Handle) then
    Owner := 0;
  if Owner <> 0 then
  begin
    FModalOwner := Owner; // first: setting PopupMode makes an existing window anew
    if PopupMode = pmNone then
      PopupMode := pmAuto;
    if HandleAllocated and (GetWindow(Handle, GW_OWNER) <> Owner) then
      SetWindowLongPtr(Handle, GWLP_HWNDPARENT, LONG_PTR(Owner));
    if IsWindowEnabled(Owner) and not IsScreenForm(Owner) then
    begin
      EnableWindow(Owner, False);
      FDisabledOwner := Owner;
    end;
  end;
  try
    Result := inherited ShowModal;
    if Assigned(DialogEnded) then
      DialogEnded(Declined(Result));
  finally
    FModalOwner := 0;
    EnableOwner;
  end;
end;

procedure TTHThemedForm.EnableOwner;
begin
  if FDisabledOwner <> 0 then
  begin
    if IsWindow(FDisabledOwner) then
      EnableWindow(FDisabledOwner, True);
    FDisabledOwner := 0;
  end;
end;

// closed from outside (task bar) while a script runs: it needs the window
procedure TTHThemedForm.WMCloseQuery(var Message: TLMessage);
begin
  if (Parent = nil) and Assigned(InputLocked) and InputLocked(Handle) then
  begin
    CloseLater(Handle);
    Message.Result := 0;
  end
  else
    inherited;
end;

procedure TTHThemedForm.CMShowingChanged(var Message: TLMessage);
begin
  // before the window goes: windows then activates the owner, which it
  // cannot while it is disabled
  if not Showing then
    EnableOwner;
  inherited;
end;

procedure TTHThemedForm.WMEnterSizeMove(var Message: TLMessage);
begin
  FUserSizing := True;
  inherited;
end;

procedure TTHThemedForm.WMExitSizeMove(var Message: TLMessage);
begin
  FUserSizing := False;
  inherited;
end;

procedure TTHThemedForm.Resize;
begin
  inherited Resize;
  // a form made larger by the program (a part shown, e.g. replace in the
  // find dialog): windows shows the new area black until the form paints in
  // its turn, it paints at once
  if not FUserSizing and HandleAllocated and IsWindowVisible(Handle) and
    ((Width > FLastW) or (Height > FLastH)) and (FLastW > 0) then
    RedrawWindow(Handle, nil, 0, RDW_INVALIDATE or RDW_ERASE or RDW_ALLCHILDREN or
      RDW_UPDATENOW);
  FLastW := Width;
  FLastH := Height;
end;


initialization
  FormThemeHook := ThemedFormHook;
  // exceptions caught in windows callbacks (THCallbacks) are shown this way
  if not Assigned(ApplicationHandleException) then
    ApplicationHandleException := Application.HandleException;

end.
