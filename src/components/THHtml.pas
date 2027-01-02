(*
  Tiny Hexer - html escaping
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.

  the minimal escape for html and xml text (& < > " only), UTF-8 stays as it
  is. this is not EscapeHTML of the scripts, which
  writes named entities and &nbsp; (QuoteHTML in uUtils)
*)
unit THHtml;

{$mode delphi}

interface

function HtmlEscape(const S: string): string;

implementation

uses
  SysUtils;

function HtmlEscape(const S: string): string;
begin
  // & first, the others add one
  Result := StringReplace(S, '&', '&amp;', [rfReplaceAll]);
  Result := StringReplace(Result, '<', '&lt;', [rfReplaceAll]);
  Result := StringReplace(Result, '>', '&gt;', [rfReplaceAll]);
  Result := StringReplace(Result, '"', '&quot;', [rfReplaceAll]);
end;

end.
