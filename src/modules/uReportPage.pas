(*
  Tiny Hexer - html pages in the look of the reports
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.

  the style is the one in inc\report.ths, so that it is changed in one place
*)
unit uReportPage;

{$mode delphi}

interface

// Text: a report.ths; '' if there is no style in it
function ReportStyle(const Text: string): string;
// Body is html; without the script there is a page without a style
function ReportPage(const Title, Body: string): string;

implementation

uses
  SysUtils, Classes, StrUtils, THHtml, THScriptFiles;

const
  REPORT_SCRIPT = 'report.ths';
  STYLE_START = '<style>'#13#10':root';
  STYLE_START_LF = '<style>'#10':root';
  STYLE_END = '</style>';

function ReportStyle(const Text: string): string;
var
  First, Last: Integer;
begin
  Result := '';
  First := Pos(STYLE_START, Text);
  // a copy of the script with lf only
  if First = 0 then
    First := Pos(STYLE_START_LF, Text);
  if First = 0 then
    Exit;
  Last := PosEx(STYLE_END, Text, First);
  if Last > 0 then
    Result := Copy(Text, First, Last + Length(STYLE_END) - First);
end;

function ReportPage(const Title, Body: string): string;
var
  L: TStringStream;
  Name, Style: string;
begin
  Style := '';
  Name := ScriptsSubFolder(SCRIPTS_INC) + REPORT_SCRIPT;
  if FileExists(Name) then
  begin
    L := TStringStream.Create('');
    try
      L.LoadFromFile(Name);
      Style := ReportStyle(L.DataString);
    finally
      L.Free;
    end;
  end;
  Result := '<!DOCTYPE html>'#13#10'<html lang="en"><head><meta charset="utf-8">'#13#10 +
    '<title>' + HtmlEscape(Title) + '</title>'#13#10 + Style + #13#10'</head><body><main>'#13#10 +
    '<h1>' + HtmlEscape(Title) + '</h1>'#13#10 + Body + #13#10'</main></body></html>'#13#10;
end;

end.
