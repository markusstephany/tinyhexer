(*
  Tiny Hexer - base class of the scripts, with the message loop
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

unit uLocalPlugin;

{$MODE DELPHI}

interface
uses
  uPlugins;

type
  TLocalPlugin = class(TCustomPlugin)
  protected
    procedure DoProcessMessages; override;
  end;

implementation
uses
  Controls, Forms, Dialogs, uUtils;

{ TLocalPlugin }

procedure TLocalPlugin.DoProcessMessages;
begin
  inherited;
  Process_Messages;
end;


end.
