(*
  Tiny Hexer - unit tests
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

{ the html view of the structure viewer and the print preview
  (cmpExWebBrowserLcl): the document built from utf-8 pieces and the
  saved files. the form is never shown }
unit tcBrowser;

{$mode delphi}

interface

uses
  SysUtils, Classes, Forms, fpcunit, testregistry, cmpExWebBrowserLcl, uReportPage, uUtils;

type
  TTestBrowser = class(TTestCase)
  private
    FCompleted: Integer;
    procedure DocumentComplete(Sender: TObject);
    function ReadBytes(const AName: string): string;
  published
    procedure AppendKeepsUtf8;
    procedure AppendReplacesRawBytes;
    procedure StyleOfReports;
    procedure CompleteAndSave;
    procedure NewDocumentKeepsPage;
  end;

implementation

procedure TTestBrowser.DocumentComplete(Sender: TObject);
begin
  Inc(FCompleted);
end;

function TTestBrowser.ReadBytes(const AName: string): string;
var
  S: TFileStream;
begin
  S := TFileStream.Create(AName, fmOpenRead);
  try
    SetLength(Result, S.Size);
    if Result <> '' then
      S.ReadBuffer(Result[1], Length(Result));
  finally
    S.Free;
  end;
end;

procedure TTestBrowser.AppendKeepsUtf8;
var
  F: TForm;
  B: TExWebBrowser;
begin
  F := TForm.CreateNew(nil);
  try
    B := TExWebBrowser.Create(F);
    B.Parent := F;
    B.BeginDoc;
    B.Append(#$C3#$A4' ');
    B.Append(#$E2#$82#$AC#13#10);
    AssertTrue('bytes', B.Document = #$C3#$A4' '#$E2#$82#$AC#13#10);
  finally
    F.Free;
  end;
end;

procedure TTestBrowser.AppendReplacesRawBytes;
var
  F: TForm;
  B: TExWebBrowser;
begin
  F := TForm.CreateNew(nil);
  try
    B := TExWebBrowser.Create(F);
    B.Parent := F;
    B.BeginDoc;
    B.Append('a'#$FF'b');
    AssertTrue('U+FFFD', B.Document = 'a'#$EF#$BF#$BD'b');
  finally
    F.Free;
  end;
end;

// the style of the saved output comes from the script of the reports
procedure TTestBrowser.StyleOfReports;
begin
  AssertEquals('<style>'#13#10':root{}'#13#10'</style>',
    ReportStyle('= from <style> to </style>'#13#10'<style>'#13#10':root{}'#13#10'</style>'#13#10'x</style>'));
  AssertEquals('', ReportStyle('<style>'#13#10':root{}'));
  AssertEquals('', ReportStyle(''));
  AssertTrue('title', Pos('<title>a&lt;b</title>', ReportPage('a<b', '<p>x</p>')) > 0);
  AssertTrue('body', Pos('<p>x</p>'#13#10'</main>', ReportPage('a<b', '<p>x</p>')) > 0);
end;

procedure TTestBrowser.CompleteAndSave;
var
  F: TForm;
  B: TExWebBrowser;
  Name: string;
begin
  F := TForm.CreateNew(nil);
  try
    B := TExWebBrowser.Create(F);
    B.Parent := F;
    B.OnDocumentComplete := DocumentComplete;
    FCompleted := 0;
    B.BeginDoc;
    B.Append('<html><body><pre>'#$C3#$A4'&amp;'#10'x</pre></body></html>');
    B.EndDoc;
    AssertEquals('completed once', 1, FCompleted);
    Name := GetTempName;
    try
      B.SaveToFile(Name + '.htm');
      AssertTrue('html', ReadBytes(Name + '.htm') = B.Document);
      B.SaveAs(Name + '.htm', 'other');
      AssertEquals('other', ReadBytes(Name + '.htm'));
      B.SaveToFile(Name + '.txt');
      AssertTrue('text', ReadBytes(Name + '.txt') = #$C3#$A4'&'#13#10'x');
    finally
      SysUtils.DeleteFile(Name);
      SysUtils.DeleteFile(Name + '.htm');
      SysUtils.DeleteFile(Name + '.txt');
    end;
  finally
    F.Free;
  end;
end;

// the page before stays until the new one is there
procedure TTestBrowser.NewDocumentKeepsPage;
var
  F: TForm;
  B: TExWebBrowser;
  Page: TObject;
begin
  F := TForm.CreateNew(nil);
  try
    B := TExWebBrowser.Create(F);
    B.Parent := F;
    B.LoadFromString('<html><body>one</body></html>');
    Page := B.MasterFrame;
    B.OpenDocument;
    AssertEquals('document', '', B.Document);
    AssertTrue('page stays', B.MasterFrame = Page);
    B.WriteDocument('<html><body>two</body></html>');
    AssertTrue('page still stays', B.MasterFrame = Page);
    B.Flush;
    AssertEquals('<html><body>two</body></html>', B.Document);
    // without any output the old page goes too
    B.OpenDocument;
    B.Flush;
    AssertEquals('empty', '', B.Document);
  finally
    F.Free;
  end;
end;

initialization
  RegisterTest(TTestBrowser);
end.
