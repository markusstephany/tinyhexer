{ Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.

  Tiny Hexer: a dialog larger than the work area of its screen (large scaling
  of windows, small screens) is made smaller when it is shown. Used by
  TTHThemedForm.DoShow for all dialogs. }

unit THDialogFit;

{$MODE DELPHI}

interface

uses
  Windows, Classes, Controls, Forms, ExtCtrls;

type
  TDialogFit = record
    Window: TRect;     // the place of the window, in the work area
    Scroll: Boolean;   // smaller than the least size: the content has to scroll
  end;

  { the content of a dialog above its footer, with scroll bars. the controls
    move to Page, which never gets smaller than MinWidth x MinHeight }
  TTHDialogScroller = class(TScrollBox)
  private
    FPage: TPanel;
    FMinWidth, FMinHeight: Integer;
    procedure Take(AHost: TWinControl);
  protected
    procedure DoOnResize; override;
  public
    { takes all controls beside the footer but those at the bottom edge.
      AMinWidth, AMinHeight: the least client size of the form }
    constructor CreateFor(AForm: TCustomForm; AMinWidth, AMinHeight: Integer);
    property Page: TPanel read FPage;
  end;

{ AWindow in AWork; all are sizes of the whole window. a window that fits keeps
  its size. AMin: the least size its content needs. ABars: the width of a
  vertical and the height of a horizontal scroll bar. if only one bar is
  needed, the window gets room for it where there is any }
function FitDialog(const AWindow, AWork: TRect; const AMin, ABars: TPoint): TDialogFit;

implementation

uses
  Math, THButtons;

function FitDialog(const AWindow, AWork: TRect; const AMin, ABars: TPoint): TDialogFit;
var
  W, H, WorkW, WorkH: Integer;
begin
  WorkW := AWork.Right - AWork.Left;
  WorkH := AWork.Bottom - AWork.Top;
  W := Min(AWindow.Right - AWindow.Left, WorkW);
  H := Min(AWindow.Bottom - AWindow.Top, WorkH);
  Result.Scroll := (W < AMin.X) or (H < AMin.Y);
  if Result.Scroll then
  begin
    if H < AMin.Y then
      W := Min(WorkW, Max(W, AMin.X + ABars.X));
    if W < AMin.X then
      H := Min(WorkH, Max(H, AMin.Y + ABars.Y));
  end;
  // the middle stays, as far as the work area allows
  Result.Window.Left := AWindow.Left + (AWindow.Right - AWindow.Left - W) div 2;
  Result.Window.Top := AWindow.Top + (AWindow.Bottom - AWindow.Top - H) div 2;
  Result.Window.Left := Max(AWork.Left, Min(AWork.Right - W, Result.Window.Left));
  Result.Window.Top := Max(AWork.Top, Min(AWork.Bottom - H, Result.Window.Top));
  Result.Window.Right := Result.Window.Left + W;
  Result.Window.Bottom := Result.Window.Top + H;
end;

{ TTHDialogScroller }

function HasFooter(AParent: TWinControl): Boolean;
var
  i: Integer;
begin
  for i := 0 to AParent.ControlCount - 1 do
    if AParent.Controls[i] is TTHFooter then
      Exit(True);
  Result := False;
end;

{ where the footer is: on the form, or on a panel that fills it (the hint about
  administrator rights moves all controls to one, AddElevationHint) }
function FooterHost(AForm: TCustomForm): TWinControl;
var
  i: Integer;
  C: TControl;
begin
  Result := AForm;
  if HasFooter(AForm) then
    Exit;
  for i := 0 to AForm.ControlCount - 1 do
  begin
    C := AForm.Controls[i];
    if (C is TCustomPanel) and (C.Align = alClient) and HasFooter(TWinControl(C)) then
      Exit(TWinControl(C));
  end;
end;

constructor TTHDialogScroller.CreateFor(AForm: TCustomForm; AMinWidth, AMinHeight: Integer);
var
  Host: TWinControl;
  i: Integer;
begin
  inherited Create(AForm);
  BorderStyle := bsNone;
  TabStop := False;
  Host := FooterHost(AForm);
  FMinWidth := AMinWidth - (AForm.ClientWidth - Host.ClientWidth);
  FMinHeight := AMinHeight - (AForm.ClientHeight - Host.ClientHeight);
  for i := 0 to Host.ControlCount - 1 do
    if Host.Controls[i].Visible and (Host.Controls[i].Align = alBottom) then
      Dec(FMinHeight, Host.Controls[i].Height);
  FPage := TPanel.Create(AForm);
  FPage.BevelOuter := bvNone;
  FPage.TabStop := False;
  Take(Host);
end;

procedure TTHDialogScroller.Take(AHost: TWinControl);
var
  Moved, Bounds: TFPList;
  R: PRect;
  C: TControl;
  i, Bottom: Integer;
  K: TAnchorKind;
  Form: TCustomForm;
  Active: TWinControl;
begin
  Form := GetParentForm(AHost);
  Active := Form.ActiveControl;
  Moved := TFPList.Create;
  Bounds := TFPList.Create;
  AHost.DisableAlign;
  try
    Bottom := AHost.ClientHeight;
    for i := 0 to AHost.ControlCount - 1 do
    begin
      C := AHost.Controls[i];
      if C.Align = alBottom then
      begin
        if C.Visible then
          Bottom := Min(Bottom, C.Top);
      end
      else
      begin
        Moved.Add(C);
        New(R);
        R^ := C.BoundsRect;
        Bounds.Add(R);
      end;
    end;
    // the page is as large as the area was: the anchors keep their distances
    FPage.SetBounds(0, 0, AHost.ClientWidth, Bottom);
    FPage.DisableAlign;
    try
      for i := 0 to Moved.Count - 1 do
      begin
        C := TControl(Moved[i]);
        // the host and the footer are no neighbours any more, the edges of the page are
        for K := Low(TAnchorKind) to High(TAnchorKind) do
          if (C.AnchorSide[K].Control <> nil) and (Moved.IndexOf(C.AnchorSide[K].Control) < 0) then
          begin
            if (K = akBottom) and (C.AnchorSide[K].Control <> AHost) then
              C.AnchorSide[K].Side := asrBottom;
            C.AnchorSide[K].Control := FPage;
          end;
        C.Parent := FPage;
        C.BoundsRect := PRect(Bounds[i])^;
      end;
    finally
      FPage.EnableAlign;
    end;
    Align := alClient;
    FPage.Parent := Self;
    Parent := AHost;
    TabOrder := 0;
  finally
    AHost.EnableAlign;
    for i := 0 to Bounds.Count - 1 do
      Dispose(PRect(Bounds[i]));
    Bounds.Free;
    Moved.Free;
  end;
  if (Active <> nil) and (Form.ActiveControl <> Active) and Active.CanFocus then
    Form.ActiveControl := Active;
end;

procedure TTHDialogScroller.DoOnResize;
var
  W, H: Integer;
  VBar, HBar: Boolean;
begin
  if (FPage <> nil) and (FPage.Parent = Self) then
  begin
    // the room without bars, then what the bars take
    VBar := Height < FMinHeight;
    HBar := Width - Ord(VBar) * GetSystemMetrics(SM_CXVSCROLL) < FMinWidth;
    VBar := Height - Ord(HBar) * GetSystemMetrics(SM_CYHSCROLL) < FMinHeight;
    W := Max(FMinWidth, Width - Ord(VBar) * GetSystemMetrics(SM_CXVSCROLL));
    H := Max(FMinHeight, Height - Ord(HBar) * GetSystemMetrics(SM_CYHSCROLL));
    if (FPage.Width <> W) or (FPage.Height <> H) then
      FPage.SetBounds(FPage.Left, FPage.Top, W, H);
  end;
  inherited DoOnResize;
end;

end.
