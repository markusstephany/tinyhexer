(*
  Tiny Hexer - forms that drop down (color picker, command palette)
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)
unit THPopup;

{$mode objfpc}{$H+}

interface

uses
  Windows, Messages, Forms;

const
  // to the form: a click beside it
  UM_CLICKBESIDE = WM_USER + $4D50;

// ShowModal of a form without a frame
function ShowPopup(AForm: TCustomForm): Integer;

implementation

uses
  THCallbacks;

type
  TMSLLHookStruct = record
    pt: Windows.TPoint;
    mouseData, flags, time: DWORD;
    dwExtraInfo: ULONG_PTR;
  end;
  PMSLLHookStruct = ^TMSLLHookStruct;

const
  WH_MOUSE_LL = 14;

var
  PopupForm: TCustomForm = nil;   // the handle may change when it is shown
  PopupHook: HHOOK = 0;

function PopupMouseHook(nCode: Integer; wP: WPARAM; lP: LPARAM): LRESULT; stdcall;
var
  R: Windows.TRect;
begin
  try
    if (nCode = HC_ACTION) and (PopupForm <> nil) and PopupForm.HandleAllocated then
      case wP of
        WM_LBUTTONDOWN, WM_RBUTTONDOWN, WM_MBUTTONDOWN,
        WM_NCLBUTTONDOWN, WM_NCRBUTTONDOWN:
          begin
            Windows.GetWindowRect(PopupForm.Handle, R);
            if not Windows.PtInRect(R, PMSLLHookStruct(lP)^.pt) then
              PostMessage(PopupForm.Handle, UM_CLICKBESIDE, 0, 0);
          end;
      end;
    Result := CallNextHookEx(PopupHook, nCode, wP, lP);
  except
    CallbackFailed;
    Result := 0;
  end;
end;

function ShowPopup(AForm: TCustomForm): Integer;
begin
  PopupForm := AForm;
  PopupHook := SetWindowsHookEx(WH_MOUSE_LL, @PopupMouseHook, HInstance, 0);
  try
    Result := AForm.ShowModal;
  finally
    if PopupHook <> 0 then
      UnhookWindowsHookEx(PopupHook);
    PopupHook := 0;
    PopupForm := nil;
  end;
end;

end.
