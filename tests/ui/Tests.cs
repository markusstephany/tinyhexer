// Tiny Hexer - user interface tests
// Copyright (C) 2001-2027 Markus Stephany
//
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

using System.Windows.Automation;
using System.Windows.Forms;

namespace TinyHexer.UiTest;

record Test(string Name, Action<string> Run);

static class Tests
{
    public static readonly Test[] All =
    [
        new("HexUeberschreiben", HexOverwrite),
        new("TextbereichTippen", TypeTextField),
        new("HexEinfuegen", HexInsert),
        new("RueckgaengigWiederholen", UndoRedo),
        new("MarkierenKopierenEinfuegen", SelectCopyPaste),
        new("MausMarkieren", MouseSelect),
        new("MausVerschieben", MouseMoveSelection),
        new("Suchen", Find),
        new("GeheZu", Goto),
        new("SchliessenMitRueckfrage", CloseAsks),
        new("ReiterSchliessen", TabsClose),
        new("ReiterAnheften", TabsPin),
        new("Fenstermenue", WindowMenu),
        new("EinstellungenBleiben", SettingsKept),
        new("SpeichernUnter", SaveAs),
        new("NeueDatei", NewFile),
        new("ErsetzenAlle", ReplaceAll),
        new("Ausschneiden", Cut),
        new("MarkierungLoeschen", DeleteSelection),
        new("AllesMarkieren", SelectAll),
        new("Lesezeichen", Bookmarks),
        new("NurAnsehen", ViewOnly),
        new("Werteditor", ValueEditor),
        new("AenderungVonAussen", ChangedOnDisk),
        new("FensterNebeneinander", TileVertically),
        new("DialogeOeffnen", OpenDialogs),
        new("ProzessspeicherKopieren", ProcessMemoryCopy),
        new("PaletteKlickDaneben", PaletteClickBeside),
    ];

    // ---- helpers ----

    static string Data(string dir, string name, int size = 64, Func<int, byte>? fill = null)
    {
        var p = Path.Combine(dir, name);
        File.WriteAllBytes(p, Enumerable.Range(0, size).Select(i => fill?.Invoke(i) ?? (byte)i).ToArray());
        return p;
    }

    static void Check(bool cond, string what)
    {
        if (!cond) throw new Exception(what);
    }

    static void Equal<T>(T expected, T actual, string what)
    {
        if (!EqualityComparer<T>.Default.Equals(expected, actual))
            throw new Exception($"{what}: erwartet {expected}, ist {actual}");
    }

    static string Hex(byte[] b, int n) => string.Join(" ", b.Take(n).Select(x => x.ToString("X2")));

    static void Mode(App app, string mode)
    {
        if (!app.Status().Any(s => s.Trim() == mode))
            Input.Press(Keys.Insert);
        Check(App.WaitFor(() => app.Status().Any(s => s.Trim() == mode)), $"Modus {mode} nicht erreicht: [{string.Join("|", app.Status())}]");
    }

    static void Save(App app)
    {
        Input.Press(Keys.S, Keys.Control);
        app.WaitIdle(500);
        Check(!app.HasDialog(), "nach Strg+S steht ein Dialog offen");
    }

    static bool Modified(App app) => app.Status().Any(s => s.Trim() == "*");

    // ---- tests ----

    static void HexOverwrite(string dir)
    {
        var f = Data(dir, "a.bin");
        using var app = new App(null, f);
        app.FocusEditor();
        Mode(app, "Overwrite");
        Input.Type("AB");
        Equal("Pos: 0x01", app.StatusStartingWith("Pos:"), "Position nach zwei Ziffern");
        Check(Modified(app), "Änderungsmarke fehlt");
        Save(app);
        var b = File.ReadAllBytes(f);
        Equal(64, b.Length, "Dateigröße");
        Equal("AB 01 02", Hex(b, 3), "Dateianfang");
    }

    static void TypeTextField(string dir)
    {
        var f = Data(dir, "a.bin");
        using var app = new App(null, f);
        app.FocusEditor();
        Mode(app, "Overwrite");
        Input.Press(Keys.Tab);
        Input.Type("xyz");
        Save(app);
        Equal("78 79 7A 03", Hex(File.ReadAllBytes(f), 4), "Dateianfang");
    }

    static void HexInsert(string dir)
    {
        var f = Data(dir, "a.bin");
        using var app = new App(null, f);
        app.FocusEditor();
        Mode(app, "Insert");
        Input.Type("11");
        Equal("Size: 0x41", app.StatusStartingWith("Size:"), "Größe in der Statusleiste");
        Save(app);
        var b = File.ReadAllBytes(f);
        Equal(65, b.Length, "Dateigröße");
        Equal("11 00 01", Hex(b, 3), "Dateianfang");
    }

    // the editor keeps undo steps for each typed digit, but only one redo step
    // (the last undone one)
    static void UndoRedo(string dir)
    {
        var a = Data(dir, "a.bin");
        using (var app = new App(null, a))
        {
            app.FocusEditor();
            Mode(app, "Overwrite");
            Input.Type("AABBCC");
            // one undo takes back the last digit
            Input.Press(Keys.Z, Keys.Control);
            Save(app);
            Equal("AA BB C2 03", Hex(File.ReadAllBytes(a), 4), "nach einem Rückgängig");
        }
        var b = Data(dir, "b.bin");
        using (var app = new App(null, b))
        {
            app.FocusEditor();
            Mode(app, "Overwrite");
            Input.Type("AABBCC");
            for (int i = 0; i < 12; i++)
                Input.Press(Keys.Z, Keys.Control);
            Check(!Modified(app), "nach allem Rückgängig noch geändert");
            // redo brings back the last undone step: the first digit
            Input.Press(Keys.Z, Keys.Control, Keys.Shift);
            Save(app);
            Equal("A0 01 02 03", Hex(File.ReadAllBytes(b), 4), "nach Wiederholen");
        }
    }

    static void SelectCopyPaste(string dir)
    {
        var a = Data(dir, "a.bin");
        var b = Data(dir, "b.bin", 64, _ => 0xFF);
        using var app = new App(null, a, b);
        Check(App.WaitFor(() => app.Tabs().Length == 2), "zwei Reiter erwartet");
        // first file: select four bytes with shift+right and copy them
        var r = app.TabRect(0);
        Input.Click((int)(r.Left + 20), (int)(r.Top + r.Height / 2));
        Check(App.WaitFor(() => app.ActiveChildTitle().EndsWith("a.bin")), "a.bin nicht aktiv");
        app.FocusEditor();
        for (int i = 0; i < 4; i++)
            Input.Press(Keys.Right, Keys.Shift);
        Check(app.StatusStartingWith("Sel:").Contains("4 bytes"), $"Auswahl: {app.StatusStartingWith("Sel:")}");
        Input.Press(Keys.C, Keys.Control);
        // second file: paste at the start
        r = app.TabRect(1);
        Input.Click((int)(r.Left + 20), (int)(r.Top + r.Height / 2));
        Check(App.WaitFor(() => app.ActiveChildTitle().EndsWith("b.bin")), "b.bin nicht aktiv");
        app.FocusEditor();
        Input.Press(Keys.V, Keys.Control);
        Save(app);
        Equal("00 01 02 03 FF", Hex(File.ReadAllBytes(b), 5), "Anfang von b.bin");
    }

    static void MouseSelect(string dir)
    {
        var f = Data(dir, "a.bin");
        using var app = new App(null, f);
        app.FocusEditor();
        var r = app.EditorRect();
        // hex area of the first data row: right of the offset column, below the header
        int y = (int)r.Top + 31;
        Input.Drag((int)r.Left + 74, y, (int)r.Left + 250, y);
        var sel = app.StatusStartingWith("Sel:");
        Check(sel.StartsWith("Sel: 0x00-"), $"Auswahl mit der Maus: \"{sel}\"");
    }

    /// <summary>the last bytes, no whole unit, dragged to the start: none is lost</summary>
    static void MouseMoveSelection(string dir)
    {
        var f = Data(dir, "a.bin", 10);
        var settings = Path.Combine(dir, "settings");
        Directory.CreateDirectory(settings);
        // property 58 of an editor: bytes per unit
        File.WriteAllText(Path.Combine(settings, "settings.json"), System.Text.Json.JsonSerializer.Serialize(
            new Dictionary<string, object> { [@"fmTinyHexer1Main\Editor"] = new Dictionary<string, object> { [f] = new { value = "#58=4\r\n" } } }));
        using var app = new App(settings, f);
        app.FocusEditor();
        var r = app.EditorRect();
        int y = (int)r.Top + 31, x = (int)r.Left + 74;
        Input.Press(Keys.Right, Keys.None);
        Input.Press(Keys.End, Keys.Control);
        for (int i = 0; i < 8 && !app.StatusStartingWith("Sel:").Contains("(0x06"); i++)
            Input.Press(Keys.Left, Keys.Shift);
        Check(app.StatusStartingWith("Sel:").StartsWith("Sel: 0x04-0x09"), $"Auswahl: {app.StatusStartingWith("Sel:")}");
        Input.Drag(x + 130, y, x, y);
        app.WaitIdle(500);
        Save(app);
        Equal("04 05 06 07 08 09 00 01 02 03", Hex(File.ReadAllBytes(f), 10), "verschoben");
    }

    static void Find(string dir)
    {
        var f = Data(dir, "a.bin");
        using var app = new App(null, f);
        app.FocusEditor();
        Input.Press(Keys.F, Keys.Control);
        var dlg = app.WaitTopWindow("Find");
        // the find field is the combo box with an edit field (the others are lists)
        var field = dlg.FindAll(System.Windows.Automation.TreeScope.Descendants,
                new System.Windows.Automation.PropertyCondition(System.Windows.Automation.AutomationElement.ControlTypeProperty, System.Windows.Automation.ControlType.ComboBox))
            .Cast<System.Windows.Automation.AutomationElement>()
            .Select(c => App.Find(c, System.Windows.Automation.ControlType.Edit)).FirstOrDefault(e => e != null)
            ?? throw new Exception("kein Suchfeld");
        App.TypeInto(field, "2021");
        App.ClickButton(dlg, "Find");
        Check(App.WaitFor(() => app.StatusStartingWith("Sel:").StartsWith("Sel: 0x20-0x21")
            || app.StatusStartingWith("Pos:") == "Pos: 0x20"), $"Fundstelle: {app.StatusStartingWith("Sel:")} {app.StatusStartingWith("Pos:")}");
    }

    static void Goto(string dir)
    {
        var f = Data(dir, "a.bin");
        using var app = new App(null, f);
        app.FocusEditor();
        Input.Press(Keys.G, Keys.Control);
        var dlg = app.WaitTopWindow("Goto");
        var edit = App.Find(dlg, System.Windows.Automation.ControlType.Edit) ?? throw new Exception("kein Eingabefeld");
        App.TypeInto(edit, "0x2A");
        Input.Press(Keys.Return);
        Check(App.WaitFor(() => app.StatusStartingWith("Pos:") == "Pos: 0x2A"), $"Position: {app.StatusStartingWith("Pos:")}");
    }

    // a drop-down form closes with a click beside it, not with one in it
    static void PaletteClickBeside(string dir)
    {
        var f = Data(dir, "a.bin");
        using var app = new App(null, f);
        app.FocusEditor();
        var beside = app.EditorRect();
        Input.Press(Keys.P, Keys.Control, Keys.Shift);
        // it has no frame: no window for ui automation
        bool Open() => Input.OursInFront() && Input.GetForegroundWindow() != app.MainHwnd;
        Check(App.WaitFor(Open), "Palette nicht offen");
        var r = AutomationElement.FromHandle(Input.GetForegroundWindow()).Current.BoundingRectangle;
        var (x, y) = ((int)beside.Left + 100, (int)beside.Bottom - 20);
        Check(!r.Contains(x, y), $"der Platz daneben liegt in der Palette {r}");
        // the search field at the top
        Input.Click((int)(r.Left + r.Width / 2), (int)r.Top + 20);
        app.WaitIdle(300);
        Check(Open(), "Klick in die Palette schließt sie");
        Input.Click(x, y);
        Check(App.WaitFor(() => !Open()), "Klick daneben schließt die Palette nicht");
        Check(!Modified(app), "Datei geändert");
        // the keys go to the editor again
        Input.Press(Keys.Home, Keys.Control);
        Input.Press(Keys.Down);
        Check(App.WaitFor(() => app.StatusStartingWith("Pos:") == "Pos: 0x10"), "der Editor bekommt keine Tasten");
    }

    static void CloseAsks(string dir)
    {
        var f = Data(dir, "a.bin");
        using var app = new App(null, f);
        app.FocusEditor();
        Mode(app, "Overwrite");
        Input.Type("FF");
        Input.Press(Keys.F4, Keys.Control);
        var dlg = app.WaitDialog();
        App.ClickButton(dlg, "No");
        Check(App.WaitFor(() => app.Children().Length == 0), "Fenster nicht geschlossen");
        Equal("00 01", Hex(File.ReadAllBytes(f), 2), "Datei darf sich nicht ändern");
    }

    static void TabsClose(string dir)
    {
        var a = Data(dir, "a.bin"); var b = Data(dir, "b.bin"); var c = Data(dir, "c.bin");
        using var app = new App(null, a, b, c);
        Check(App.WaitFor(() => app.Tabs().Length == 3), $"drei Reiter erwartet: {app.Tabs().Length}");
        // middle click closes a tab
        var r = app.TabRect(0);
        Input.Click((int)(r.Left + 20), (int)(r.Top + r.Height / 2), MouseButtons.Middle);
        Check(App.WaitFor(() => app.Tabs().Length == 2), "mittlere Maustaste schließt den Reiter nicht");
        // the x on the active tab closes it
        var active = app.ActiveChildTitle();
        var tabs = app.Tabs();
        int i = Array.FindIndex(tabs, t => active.EndsWith(t));
        Check(i >= 0, $"aktiver Reiter nicht gefunden: {active} in [{string.Join("|", tabs)}]");
        r = app.TabRect(i);
        Input.Click((int)(r.Right - 11), (int)(r.Top + r.Height / 2));
        Check(App.WaitFor(() => app.Tabs().Length == 1), "X schließt den Reiter nicht");
    }

    static void TabsPin(string dir)
    {
        var a = Data(dir, "a.bin"); var b = Data(dir, "b.bin");
        using var app = new App(null, a, b);
        Check(App.WaitFor(() => app.Tabs().Length == 2), "zwei Reiter erwartet");
        var r = app.TabRect(1);
        Input.Click((int)(r.Left + 20), (int)(r.Top + r.Height / 2));
        Check(App.WaitFor(() => app.ActiveChildTitle().EndsWith("b.bin")), "b.bin nicht aktiv");
        app.Menu("Window", "Pin tab");
        Check(App.WaitFor(() => app.Tabs()[0] == "b.bin"), $"angehefteter Reiter nicht vorn: [{string.Join("|", app.Tabs())}]");
        app.Menu("Window", "Close multiple", "Close all but pinned");
        Check(App.WaitFor(() => app.Tabs().Length == 1 && app.Tabs()[0] == "b.bin"), $"übrig: [{string.Join("|", app.Tabs())}]");
    }

    static void WindowMenu(string dir)
    {
        var a = Data(dir, "a.bin"); var b = Data(dir, "b.bin");
        using var app = new App(null, a, b);
        Check(App.WaitFor(() => app.Tabs().Length == 2), "zwei Reiter erwartet");
        var active = app.ActiveChildTitle();
        var items = app.OpenMenu("Window");
        var list = items.Where(e => (e.Current.Name ?? "").EndsWith(".bin")).ToArray();
        Equal(2, list.Length, "Einträge der Fensterliste");
        var other = list.First(e => !e.Current.Name.EndsWith(Path.GetFileName(active)));
        var rr = other.Current.BoundingRectangle;
        Input.Click((int)(rr.Left + 30), (int)(rr.Top + rr.Height / 2));
        Check(App.WaitFor(() => app.ActiveChildTitle() != active), "anderes Fenster nicht aktiviert");
    }

    static void SettingsKept(string dir)
    {
        var f = Data(dir, "a.bin");
        var settings = Path.Combine(dir, "settings");
        Directory.CreateDirectory(settings);
        using (var app = new App(settings, f))
        {
            app.Menu("File", "Exit");
            Check(app.WaitExit(8000), "Programm endet nicht");
        }
        Check(Directory.GetFiles(settings).Length > 0, "keine Einstellungsdatei geschrieben");
        using (var app = new App(settings))
        {
            var recent = app.SubMenu("File", "Reopen");
            Check(recent.Any(n => n.EndsWith("a.bin")), $"a.bin fehlt unter Reopen: [{string.Join("|", recent)}]");
        }
    }

    // ---- second round ----

    static void SaveAs(string dir)
    {
        var f = Data(dir, "a.bin");
        var target = Path.Combine(dir, "kopie.bin");
        using var app = new App(null, f);
        app.FocusEditor();
        Mode(app, "Overwrite");
        Input.Type("CD");
        app.Menu("File", "Save as");
        var dlg = app.WaitTopWindow("Save as");
        App.TypeInto(App.FileNameField(dlg), target);
        Input.Press(Keys.Return);
        Check(App.WaitFor(() => File.Exists(target), 5000), "kopie.bin nicht geschrieben");
        Equal("CD 01", Hex(File.ReadAllBytes(target), 2), "Anfang von kopie.bin");
        Equal("00 01", Hex(File.ReadAllBytes(f), 2), "a.bin darf sich nicht ändern");
        Check(App.WaitFor(() => app.ActiveChildTitle().EndsWith("kopie.bin")), $"Fenstertitel: {app.ActiveChildTitle()}");
    }

    static void NewFile(string dir)
    {
        var target = Path.Combine(dir, "neu.bin");
        using var app = new App(null);
        // without a file the program starts with an empty window "Untitled1"
        int before = app.Children().Length;
        Input.Press(Keys.N, Keys.Control);
        Check(App.WaitFor(() => app.Children().Length == before + 1), $"kein neues Fenster ({app.Children().Length})");
        app.FocusEditor();
        Mode(app, "Insert");
        Input.Type("0102FF");
        Equal("Size: 0x03", app.StatusStartingWith("Size:"), "Größe");
        // "Save" is disabled for a new file: only "Save as" works
        app.Menu("File", "Save as");
        var dlg = app.WaitTopWindow("Save as");
        App.TypeInto(App.FileNameField(dlg), target);
        Input.Press(Keys.Return);
        Check(App.WaitFor(() => File.Exists(target), 5000), "neu.bin nicht geschrieben");
        Equal("01 02 FF", Hex(File.ReadAllBytes(target), 3), "Inhalt von neu.bin");
    }

    static System.Windows.Automation.AutomationElement FindField(System.Windows.Automation.AutomationElement dlg, int n)
    {
        // the n-th combo box with an edit field (find, replace)
        return dlg.FindAll(System.Windows.Automation.TreeScope.Descendants,
                new System.Windows.Automation.PropertyCondition(System.Windows.Automation.AutomationElement.ControlTypeProperty, System.Windows.Automation.ControlType.ComboBox))
            .Cast<System.Windows.Automation.AutomationElement>()
            .Select(c => App.Find(c, System.Windows.Automation.ControlType.Edit)).Where(e => e != null)
            .OrderBy(e => e!.Current.BoundingRectangle.Top).ElementAt(n)!;
    }

    static void ReplaceAll(string dir)
    {
        var f = Data(dir, "a.bin");
        using var app = new App(null, f);
        app.FocusEditor();
        Input.Press(Keys.F, Keys.Control);
        var dlg = app.WaitTopWindow("Find");
        // replace... is enabled after the first match
        App.TypeInto(FindField(dlg, 0), "0102");
        App.ClickButton(dlg, "Find");
        app.WaitIdle(300);
        App.ClickButton(dlg, "Replace...");
        app.WaitIdle(300);
        App.TypeInto(FindField(dlg, 1), "AAAA");
        App.ClickButton(dlg, "Replace all");
        app.WaitIdle(500);
        // a message about the replacements may follow
        foreach (var d in app.Dialogs().Where(d => d.Current.Name != "Find" && d.Current.Name != "Replace"))
            App.ClickButton(d, "OK");
        foreach (var d in app.Dialogs())
            App.CloseWindow(d);
        App.WaitFor(() => !app.HasDialog());
        Input.Activate(app.MainHwnd);
        Save(app);
        Equal("00 AA AA 03", Hex(File.ReadAllBytes(f), 4), "nach Ersetzen");
    }

    static void SelectBytes(App app, int n)
    {
        for (int i = 0; i < n; i++)
            Input.Press(Keys.Right, Keys.Shift);
    }

    static void Cut(string dir)
    {
        var f = Data(dir, "a.bin");
        using var app = new App(null, f);
        app.FocusEditor();
        Mode(app, "Insert");
        SelectBytes(app, 4);
        Input.Press(Keys.X, Keys.Control);
        Equal("Size: 0x3C", app.StatusStartingWith("Size:"), "Größe nach Ausschneiden");
        Check(Clipboard.ContainsData("Text") || Clipboard.GetDataObject() != null, "Zwischenablage leer");
        Save(app);
        var b = File.ReadAllBytes(f);
        Equal(60, b.Length, "Dateigröße");
        Equal("04 05", Hex(b, 2), "Dateianfang");
    }

    static void DeleteSelection(string dir)
    {
        var f = Data(dir, "a.bin");
        using var app = new App(null, f);
        app.FocusEditor();
        Mode(app, "Insert");
        SelectBytes(app, 2);
        Input.Press(Keys.Delete);
        Equal("Size: 0x3E", app.StatusStartingWith("Size:"), "Größe nach Entf");
        Save(app);
        Equal("02 03", Hex(File.ReadAllBytes(f), 2), "Dateianfang");
    }

    static void SelectAll(string dir)
    {
        var f = Data(dir, "a.bin");
        using var app = new App(null, f);
        app.FocusEditor();
        Input.Press(Keys.A, Keys.Control);
        var sel = app.StatusStartingWith("Sel:");
        Equal("Sel: 0x00-0x3F (0x40 bytes)", sel, "Auswahl");
    }

    static void GotoPos(App app, string pos)
    {
        Input.Press(Keys.G, Keys.Control);
        var dlg = app.WaitTopWindow("Goto");
        App.TypeInto(App.Find(dlg, System.Windows.Automation.ControlType.Edit) ?? throw new Exception("kein Eingabefeld"), pos);
        Input.Press(Keys.Return);
        Check(App.WaitFor(() => !app.HasDialog()), "Gehe-zu-Dialog bleibt offen");
    }

    static void Bookmarks(string dir)
    {
        var f = Data(dir, "a.bin");
        using var app = new App(null, f);
        app.FocusEditor();
        GotoPos(app, "0x10");
        Equal("Pos: 0x10", app.StatusStartingWith("Pos:"), "Position vor dem Lesezeichen");
        // ctrl+shift+3 sets bookmark 3, ctrl+3 goes there
        Input.Press(Keys.D3, Keys.Control, Keys.Shift);
        Input.Press(Keys.Home, Keys.Control);
        Equal("Pos: 0x00", app.StatusStartingWith("Pos:"), "Position nach Strg+Pos1");
        Input.Press(Keys.D3, Keys.Control);
        Check(App.WaitFor(() => app.StatusStartingWith("Pos:") == "Pos: 0x10"), $"Lesezeichen 3: {app.StatusStartingWith("Pos:")}");
    }

    static void ViewOnly(string dir)
    {
        var f = Data(dir, "a.bin");
        using var app = new App(null, f);
        app.FocusEditor();
        app.Menu("View", "No editing");
        app.FocusEditor();
        Input.Type("FFFF");
        Check(!Modified(app), "im Modus „No editing“ geändert");
        Input.Press(Keys.S, Keys.Control);
        app.WaitIdle(500);
        Equal("00 01", Hex(File.ReadAllBytes(f), 2), "Datei darf sich nicht ändern");
    }

    static void ValueEditor(string dir)
    {
        var f = Data(dir, "a.bin");
        using var app = new App(null, f);
        app.FocusEditor();
        app.Menu("Tools", "Value editor");
        var dlg = app.WaitTopWindow("Value editor");
        var unnamed = App.UnnamedButtons(dlg);
        Check(unnamed.Length == 0, $"Knöpfe ohne Namen im Werteditor: {string.Join(", ", unnamed)}");
        var edit = dlg.FindAll(System.Windows.Automation.TreeScope.Descendants,
                new System.Windows.Automation.PropertyCondition(System.Windows.Automation.AutomationElement.ControlTypeProperty, System.Windows.Automation.ControlType.Edit))
            .Cast<System.Windows.Automation.AutomationElement>()
            .Where(e => e.Current.IsEnabled && e.Current.IsKeyboardFocusable)
            .OrderBy(e => e.Current.BoundingRectangle.Top).First();
        App.TypeInto(edit, "7F");
        App.ClickButton(dlg, "Apply");
        app.WaitIdle(300);
        App.CloseWindow(dlg);
        Input.Activate(app.MainHwnd);
        Save(app);
        Equal("7F 01", Hex(File.ReadAllBytes(f), 2), "Dateianfang nach dem Werteditor");
    }

    static void ChangedOnDisk(string dir)
    {
        var f = Data(dir, "a.bin");
        using var app = new App(null, f);
        Check(!Modified(app), "gleich nach dem Öffnen geändert");
        // watching is off by default: switch it on in the settings
        app.Menu("Tools", "Settings");
        var opt = app.WaitTopWindow("Settings");
        // the option is on the page "Files", the second entry of the navigation on the left
        Input.Press(Keys.Down);
        Thread.Sleep(300);
        var cb = App.Find(opt, System.Windows.Automation.ControlType.CheckBox, "Watch external file changes")
            ?? throw new Exception("Option „Watch external file changes“ fehlt");
        var cr = cb.Current.BoundingRectangle;
        Input.Click((int)cr.Left + 7, (int)(cr.Top + cr.Height / 2));
        App.ClickButton(opt, "OK");
        Check(App.WaitFor(() => !app.HasDialog()), "Einstellungen schließen nicht");
        // the watch looks at the files that are opened after the change
        Input.Activate(app.MainHwnd);
        Input.Press(Keys.F4, Keys.Control);
        Check(App.WaitFor(() => app.Children().Length == 0), "Fenster nicht geschlossen");
        app.Menu("File", "Reopen", f);
        Thread.Sleep(1200);
        File.WriteAllBytes(f, Enumerable.Repeat((byte)0x55, 128).ToArray());
        var dlg = app.WaitDialog(8000);
        var texts = dlg.FindAll(System.Windows.Automation.TreeScope.Subtree, System.Windows.Automation.Condition.TrueCondition)
            .Cast<System.Windows.Automation.AutomationElement>().Select(e => e.Current.Name ?? "").Where(t => t != "").ToArray();
        Check(texts.Any(t => t.Contains("has been changed on disk")),
            $"Meldung über die Änderung fehlt: [{string.Join(" | ", texts).Replace("\r", "").Replace("\n", "⏎")}]");
        // no: the shown data stay, they differ from the file now
        App.ClickButton(dlg, "No");
        Check(App.WaitFor(() => Modified(app)), "Datei nach der Änderung nicht als geändert markiert");
    }

    static void TileVertically(string dir)
    {
        var a = Data(dir, "a.bin"); var b = Data(dir, "b.bin");
        using var app = new App(null, a, b);
        Check(App.WaitFor(() => app.Children().Length == 2), "zwei Fenster erwartet");
        app.Menu("Window", "Tile vertically");
        Check(App.WaitFor(() =>
        {
            var r = app.ChildRects().OrderBy(x => x.Left).ToArray();
            return r.Length == 2 && Math.Abs(r[0].Top - r[1].Top) < 3 && r[0].Right <= r[1].Left + 3;
        }), $"nicht nebeneinander: {string.Join(" / ", app.ChildRects())}");
    }

    static void OpenDialogs(string dir)
    {
        var f = Data(dir, "a.bin");
        using var app = new App(null, f);
        var done = new List<string>();
        void One(string what, Action open)
        {
            open();
            var dlg = app.WaitDialog(8000);
            var name = dlg.Current.Name;
            var unnamed = App.UnnamedButtons(dlg);
            App.CloseWindow(dlg);
            Check(App.WaitFor(() => !app.HasDialog(), 4000), $"{what}: Dialog \"{name}\" schließt nicht");
            Check(unnamed.Length == 0, $"{what}: Knöpfe ohne Namen: {string.Join(", ", unnamed)}");
            Input.Activate(app.MainHwnd);
            done.Add(name);
        }
        One("Settings", () => app.Menu("Tools", "Settings"));
        One("Editor settings", () => app.Menu("Tools", "Editor settings"));
        One("Statistics", () => app.Menu("File", "Statistics"));
        One("Properties", () => app.Menu("File", "Properties"));
        One("Print", () => app.Menu("File", "Print"));
        One("Goto", () => { app.FocusEditor(); Input.Press(Keys.G, Keys.Control); });
        One("Find", () => { app.FocusEditor(); Input.Press(Keys.F, Keys.Control); });
    }

    // ---- process memory ----

    static void ProcessMemoryCopy(string dir)
    {
        // instance a has a file, instance b reads the memory of a, copies 16
        // bytes of it and a pastes them into its file
        var sw = System.Diagnostics.Stopwatch.StartNew();
        void Step(string w) => Console.WriteLine($"        {sw.ElapsedMilliseconds,6} ms  {w}");
        var target = Data(dir, "ziel.bin", 64, _ => 0xEE);
        using var a = new App(null, target);
        using var b = new App(null);
        int windowsBefore = b.Children().Length; // without a file b starts with "Untitled1"
        b.Focus();
        b.Menu("File", "Process", "Read process memory");
        var dlg = b.WaitTopWindow("Read process memory");
        Step("Dialog offen");
        var hDlg = new IntPtr(dlg.Current.NativeWindowHandle);
        bool elevated = new System.Security.Principal.WindowsPrincipal(System.Security.Principal.WindowsIdentity.GetCurrent())
            .IsInRole(System.Security.Principal.WindowsBuiltInRole.Administrator);
        if (!elevated)
        {
            Check(RemoteListView.FindChild(hDlg, "Without administrator rights", true) != IntPtr.Zero, "Hinweis auf fehlende Adminrechte fehlt");
            Check(RemoteListView.FindChild(hDlg, "Start as administrator") != IntPtr.Zero, "Knopf „Start as administrator“ fehlt");
        }
        Step("Hinweis geprüft");
        var lists = RemoteListView.Find(hDlg);
        Equal(2, lists.Length, "Listen im Prozessdialog");
        using var procs = new RemoteListView(lists[0]);
        Check(App.WaitFor(() => procs.Count > 0, 5000), "Prozessliste leer");
        int row = Enumerable.Range(0, procs.Count).FirstOrDefault(i => procs.Text(i, 1) == a.ProcessId.ToString(), -1);
        Check(row >= 0, $"Instanz a (PID {a.ProcessId}) nicht in der Prozessliste");
        Equal("tinyhexer.exe", procs.Text(row).ToLowerInvariant(), "Prozessname");
        procs.Select(row);
        Step("Prozess gewählt");
        using var mem = new RemoteListView(lists[1]);
        Check(App.WaitFor(() => mem.Count > 0, 8000), "keine Speicherblöcke von Instanz a");
        // the first committed block that can be read from outside as well
        long addr = -1;
        byte[] expected = [];
        for (int i = 0; i < mem.Count && addr < 0; i++)
        {
            if (!mem.Text(i, 4).Contains("Committed"))
                continue;
            long start = Convert.ToInt64(mem.Text(i).Split(' ')[0], 16);
            try { expected = RemoteListView.ReadMemory(a.ProcessId, start, 32); }
            catch (InvalidOperationException) { continue; }
            mem.Select(i);
            addr = start;
        }
        Step("Block gewählt");
        Check(addr >= 0, "kein lesbarer Speicherblock gefunden");
        var open = RemoteListView.FindChild(hDlg, "Open");
        Check(open != IntPtr.Zero, "Knopf „Open“ fehlt");
        Check(App.WaitFor(() => RemoteListView.Enabled(open), 8000), "„Open“ bleibt gesperrt");
        var (ox, oy) = RemoteListView.Center(open);
        Input.Click(ox, oy);
        Step("Open geklickt");
        Check(App.WaitFor(() => !b.HasDialog(), 5000), "Prozessdialog schließt nicht");
        Check(App.WaitFor(() => b.Children().Length == windowsBefore + 1, 5000), "Speicherblock nicht geöffnet");
        Check(b.ActiveChildTitle().Contains("tinyhexer.exe", StringComparison.OrdinalIgnoreCase), $"aktives Fenster: {b.ActiveChildTitle()}");
        Step("Block geöffnet");
        b.Focus();
        b.FocusEditor();
        for (int i = 0; i < 16; i++)
            Input.Press(Keys.Right, Keys.Shift);
        var sel = b.StatusStartingWith("Sel:");
        Check(sel.StartsWith("Sel: 0x00-"), $"Auswahl im Speicherblock: {sel}");
        Console.WriteLine($"        Auswahl im Speicherblock nach 16 x Umschalt+Rechts: {sel}");
        Input.Press(Keys.C, Keys.Control);
        a.Focus();
        a.FocusEditor();
        Mode(a, "Insert");
        Input.Press(Keys.V, Keys.Control);
        Save(a);
        Step("eingefügt");
        var got = File.ReadAllBytes(target);
        int n = got.Length - 64;
        Check(n >= 16 && n <= 32, $"eingefügt: {n} Bytes");
        Equal(Hex(expected, n), Hex(got, n), $"eingefügte Bytes (Speicher von a bei {addr:X8})");
        Equal("EE EE", Hex(got.Skip(n).ToArray(), 2), "Rest von ziel.bin");
    }
}
