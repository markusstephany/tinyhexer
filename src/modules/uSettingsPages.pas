(*
  Tiny Hexer - pages of the settings dialogs
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.

  each page is a frame that registers itself (RegisterSettingsPage) and tells
  its group, its place there, its title and its help. the group tells the
  dialog. the dialogs have no list
*)
unit uSettingsPages;

{$mode delphi}

interface

uses
  Classes, Controls, Forms, THPanels;

type
  TSettingsGroup = (sgProgram, sgEditor, sgCustomize, sgAutomation,
    sgView, sgSearch);
  TSettingsGroups = set of TSettingsGroup;

const
  // the dialogs
  PROGRAM_SETTINGS = [sgProgram..sgAutomation];
  EDITOR_SETTINGS = [sgView, sgSearch];

type

  TSettingsPage = class(TFrame)
  public
    constructor Create(AOwner: TComponent); override;
    // short, for scripts and to remember the page shown last
    class function PageName: string; virtual; abstract;
    class function Title: string; virtual; abstract;
    class function Group: TSettingsGroup; virtual; abstract;
    // over the pages of the group
    class function Heading: string; virtual;
    // the order in the group
    class function Place: Integer; virtual; abstract;
    // the topic, '' that of the dialog
    class function Help: string; virtual;
    // False: not in the dialog this time
    class function Available: Boolean; virtual;
    // before it is shown for the first time
    procedure Fill; virtual;
    // it is shown, also when it comes back; another one is shown, or OK
    procedure Enter; virtual;
    procedure Leave; virtual;
    // the colors of the design are on the controls
    procedure ThemeChanged; virtual;
    // OK, before any page is applied; Why: what is wrong, the dialog stays open
    function Check(out Why: string): Boolean; virtual;
    // the values of the controls become the settings
    procedure Apply; virtual;
    // after Apply of all pages: what makes menus or commands anew
    procedure Applied; virtual;
  end;

  TSettingsPageClass = class of TSettingsPage;
  TSettingsPageClasses = array of TSettingsPageClass;

  TPageEvent = procedure(Page: TSettingsPage) of object;

  { the pages of one dialog. a page is made when it is shown for the first
    time, only those take part in Check and Apply }
  TSettingsPages = class(TComponent)
  private
    FNav: TTHNavList;
    FParent: TWinControl;
    FClasses: array of TSettingsPageClass;
    FPages: array of TSettingsPage;
    FShown: TSettingsPage;
    FOnCreatePage: TPageEvent;
    function CurrentClass: TSettingsPageClass;
  public
    constructor Create(AOwner: TComponent; Nav: TTHNavList; Parent: TWinControl;
      Groups: TSettingsGroups = PROGRAM_SETTINGS); reintroduce;
    // the page of the navigation
    procedure ShowPage;
    // False: there is none with this name
    function SelectPage(const Name: string): Boolean;
    // shows the first page with a mistake
    function Check(out Why: string): Boolean;
    procedure Apply;
    procedure ThemeChanged;
    // the page shown
    function Current: TSettingsPage;
    function PageName: string;
    function Title: string;
    function HelpTopic: string;
    // a page was made, its controls have to be themed
    property OnCreatePage: TPageEvent read FOnCreatePage write FOnCreatePage;
  end;

procedure RegisterSettingsPage(AClass: TSettingsPageClass);
// all of them, sorted
function SettingsPageClasses: TSettingsPageClasses;
// the names of the pages there are now, with commas
function SettingsPageNames(Groups: TSettingsGroups = PROGRAM_SETTINGS): string;

implementation

uses
  SysUtils;

resourcestring
  STR_GROUP_PROGRAM = 'Program';
  STR_GROUP_EDITOR = 'Editor';
  STR_GROUP_CUSTOMIZE = 'Customize';
  STR_GROUP_AUTOMATION = 'Automation';
  STR_GROUP_VIEW = 'View';
  STR_GROUP_SEARCH = 'Search';

const
  GROUP_NAMES: array[TSettingsGroup] of PResStringRec = (@STR_GROUP_PROGRAM,
    @STR_GROUP_EDITOR, @STR_GROUP_CUSTOMIZE, @STR_GROUP_AUTOMATION,
    @STR_GROUP_VIEW, @STR_GROUP_SEARCH);

var
  PageClasses: TSettingsPageClasses; // sorted

function Before(A, B: TSettingsPageClass): Boolean;
begin
  if A.Group <> B.Group then
    Result := A.Group < B.Group
  else
    Result := A.Place < B.Place;
end;

procedure RegisterSettingsPage(AClass: TSettingsPageClass);
var
  i: Integer;
begin
  for i := 0 to High(PageClasses) do
    if SameText(PageClasses[i].PageName, AClass.PageName) or
      ((PageClasses[i].Group = AClass.Group) and (PageClasses[i].Place = AClass.Place)) then
      raise Exception.CreateFmt('two settings pages: %s, %s',
        [PageClasses[i].ClassName, AClass.ClassName]);
  SetLength(PageClasses, Length(PageClasses) + 1);
  i := High(PageClasses);
  while (i > 0) and Before(AClass, PageClasses[i - 1]) do
  begin
    PageClasses[i] := PageClasses[i - 1];
    Dec(i);
  end;
  PageClasses[i] := AClass;
end;

function SettingsPageClasses: TSettingsPageClasses;
begin
  Result := PageClasses;
end;

function SettingsPageNames(Groups: TSettingsGroups): string;
var
  C: TSettingsPageClass;
begin
  Result := '';
  for C in PageClasses do
    if (C.Group in Groups) and C.Available then
    begin
      if Result <> '' then
        Result := Result + ', ';
      Result := Result + C.PageName;
    end;
end;

{ TSettingsPage }

constructor TSettingsPage.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  AutoScroll := True;
end;

class function TSettingsPage.Help: string;
begin
  Result := '';
end;

class function TSettingsPage.Available: Boolean;
begin
  Result := True;
end;

class function TSettingsPage.Heading: string;
begin
  Result := LoadResString(GROUP_NAMES[Group]);
end;

procedure TSettingsPage.Fill;
begin
end;

procedure TSettingsPage.Enter;
begin
end;

procedure TSettingsPage.Leave;
begin
end;

procedure TSettingsPage.ThemeChanged;
begin
end;

function TSettingsPage.Check(out Why: string): Boolean;
begin
  Why := '';
  Result := True;
end;

procedure TSettingsPage.Apply;
begin
end;

procedure TSettingsPage.Applied;
begin
end;

{ TSettingsPages }

constructor TSettingsPages.Create(AOwner: TComponent; Nav: TTHNavList; Parent: TWinControl;
  Groups: TSettingsGroups);
var
  C: TSettingsPageClass;
  n: Integer;
begin
  inherited Create(AOwner);
  FNav := Nav;
  FParent := Parent;
  FNav.Items.Clear;
  for C in PageClasses do
    if (C.Group in Groups) and C.Available then
    begin
      n := Length(FClasses);
      SetLength(FClasses, n + 1);
      FClasses[n] := C;
      FNav.Items.Add(C.Title);
      if (n = 0) or (FClasses[n - 1].Group <> C.Group) then
        FNav.Headings[n] := C.Heading;
    end;
  SetLength(FPages, Length(FClasses));
end;

function TSettingsPages.CurrentClass: TSettingsPageClass;
begin
  if (FNav.ItemIndex >= 0) and (FNav.ItemIndex < Length(FClasses)) then
    Result := FClasses[FNav.ItemIndex]
  else
    Result := nil;
end;

procedure TSettingsPages.ShowPage;
var
  i, n: Integer;
  P: TSettingsPage;
begin
  if CurrentClass = nil then
    Exit;
  n := FNav.ItemIndex;
  if FPages[n] = nil then
  begin
    P := FClasses[n].Create(Self);
    try
      P.Visible := False;
      P.Align := alClient;
      P.Parent := FParent;
      P.Fill;
    except
      P.Free; // no half filled page that OK would apply
      raise;
    end;
    FPages[n] := P;
    if Assigned(FOnCreatePage) then
      FOnCreatePage(P);
    P.ThemeChanged;
  end;
  if FShown = FPages[n] then
    Exit;
  if FShown <> nil then
    FShown.Leave;
  FShown := FPages[n];
  FShown.Enter;
  for i := 0 to High(FPages) do
    if (FPages[i] <> nil) and (i <> n) then
      FPages[i].Visible := False;
  FPages[n].Visible := True;
end;

function TSettingsPages.SelectPage(const Name: string): Boolean;
var
  i: Integer;
begin
  Result := False;
  for i := 0 to High(FClasses) do
    if SameText(FClasses[i].PageName, Name) then
    begin
      FNav.ItemIndex := i;
      Exit(True);
    end;
end;

function TSettingsPages.Check(out Why: string): Boolean;
var
  i: Integer;
begin
  for i := 0 to High(FPages) do
    if (FPages[i] <> nil) and not FPages[i].Check(Why) then
    begin
      FNav.ItemIndex := i;
      Exit(False);
    end;
  Why := '';
  Result := True;
end;

procedure TSettingsPages.Apply;
var
  P: TSettingsPage;
begin
  if FShown <> nil then
    FShown.Leave;
  for P in FPages do
    if P <> nil then
      P.Apply;
  for P in FPages do
    if P <> nil then
      P.Applied;
end;

procedure TSettingsPages.ThemeChanged;
var
  P: TSettingsPage;
begin
  for P in FPages do
    if P <> nil then
      P.ThemeChanged;
end;

function TSettingsPages.Current: TSettingsPage;
begin
  Result := nil;
  if CurrentClass <> nil then
    Result := FPages[FNav.ItemIndex];
end;

function TSettingsPages.PageName: string;
begin
  Result := '';
  if CurrentClass <> nil then
    Result := CurrentClass.PageName;
end;

function TSettingsPages.Title: string;
begin
  Result := '';
  if CurrentClass <> nil then
    Result := CurrentClass.Title;
end;

function TSettingsPages.HelpTopic: string;
begin
  Result := '';
  if CurrentClass <> nil then
    Result := CurrentClass.Help;
end;

end.
