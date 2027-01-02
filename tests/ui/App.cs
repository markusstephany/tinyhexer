// Tiny Hexer - user interface tests
// Copyright (C) 2001-2027 Markus Stephany
//
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

using System.Diagnostics;
using System.Windows;
using System.Windows.Automation;
using System.Windows.Forms;

namespace TinyHexer.UiTest;

/// <summary>
/// One running Tiny Hexer under test. It is started with /NEWINST and either
/// /NOSETTINGS or /U3 with a settings folder of its own, so that the user's
/// settings are never read or written. Windows, menus, tabs and the status bar
/// are found with UI Automation; input is real mouse and keyboard input.
/// </summary>
sealed class App : IDisposable
{
    public static string Exe = "";
    /// <summary>more arguments for the next started instance (e.g. /s script)</summary>
    public static string ExtraArgs = "";
    readonly Process _proc;
    public IntPtr MainHwnd { get; }
    public AutomationElement Main { get; }

    public App(string? settingsDir, params string[] files)
    {
        // an installed program gets a settings folder of its own
        if (settingsDir == null && Exe.Contains("Program Files", StringComparison.OrdinalIgnoreCase))
        {
            settingsDir = Path.Combine(Path.GetTempPath(), "tinyhexer-uitest", "_u3_" + Guid.NewGuid().ToString("N"));
            Directory.CreateDirectory(settingsDir);
        }
        var args = "/NEWINST " + (settingsDir == null ? "/NOSETTINGS" : "/U3") +
            string.Concat(files.Select(f => $" \"{f}\"")) + (ExtraArgs == "" ? "" : " " + ExtraArgs);
        ExtraArgs = "";
        var psi = new ProcessStartInfo(Exe, args) { UseShellExecute = false };
        if (settingsDir != null)
            psi.Environment["U3_APP_DATA_PATH"] = settingsDir;
        _proc = Process.Start(psi)!;
        Input.ProcessId = _proc.Id;
        Main = Wait(() => AutomationElement.RootElement.FindFirst(TreeScope.Children, new AndCondition(
            new PropertyCondition(AutomationElement.ProcessIdProperty, _proc.Id),
            new PropertyCondition(AutomationElement.ControlTypeProperty, ControlType.Window))), "Hauptfenster", 15000)!;
        MainHwnd = new IntPtr(Main.Current.NativeWindowHandle);
        // let the program finish its start (settings, files)
        Thread.Sleep(1500);
        Input.Activate(MainHwnd);
    }

    public bool Running => !_proc.HasExited;
    public int ProcessId => _proc.Id;

    /// <summary>makes this instance the one the input goes to (several instances in one test)</summary>
    public void Focus()
    {
        Input.ProcessId = _proc.Id;
        Input.Activate(MainHwnd);
    }

    public void Dispose()
    {
        if (!_proc.HasExited)
        {
            _proc.Kill();
            _proc.WaitForExit(5000);
        }
    }

    /// <summary>waits for a value; throws with the description if it does not come</summary>
    public static T Wait<T>(Func<T?> get, string what, int ms = 5000) where T : class
    {
        var sw = Stopwatch.StartNew();
        while (true)
        {
            try { var v = get(); if (v != null) return v; } catch (ElementNotAvailableException) { }
            if (sw.ElapsedMilliseconds > ms) throw new TimeoutException($"nicht gefunden: {what}");
            Thread.Sleep(100);
        }
    }

    /// <summary>waits until a condition holds; false after the time is over</summary>
    public static bool WaitFor(Func<bool> cond, int ms = 3000)
    {
        var sw = Stopwatch.StartNew();
        while (sw.ElapsedMilliseconds < ms)
        {
            try { if (cond()) return true; } catch (ElementNotAvailableException) { }
            Thread.Sleep(100);
        }
        try { return cond(); } catch (ElementNotAvailableException) { return false; }
    }

    public void WaitIdle(int ms = 300)
    {
        try { _proc.WaitForInputIdle(3000); } catch (InvalidOperationException) { }
        Thread.Sleep(ms);
    }

    // ---- status bar ----

    /// <summary>texts of the status bar panels</summary>
    public string[] Status()
    {
        var sb = Main.FindFirst(TreeScope.Descendants,
            new PropertyCondition(AutomationElement.ControlTypeProperty, ControlType.StatusBar));
        if (sb == null) return [];
        var kids = sb.FindAll(TreeScope.Children, Condition.TrueCondition);
        return kids.Cast<AutomationElement>().Select(e => e.Current.Name ?? "").ToArray();
    }

    public string StatusStartingWith(string prefix) =>
        Status().FirstOrDefault(s => s.TrimStart().StartsWith(prefix, StringComparison.Ordinal))?.Trim() ?? "";

    // ---- windows ----

    /// <summary>windows of the program besides the main window and the editor windows:
    /// dialogs and message boxes, which ui automation shows as top level windows or
    /// as children of their owner, the main window</summary>
    public List<AutomationElement> Dialogs()
    {
        var typeWindow = new PropertyCondition(AutomationElement.ControlTypeProperty, ControlType.Window);
        var l = AutomationElement.RootElement.FindAll(TreeScope.Children,
                new AndCondition(new PropertyCondition(AutomationElement.ProcessIdProperty, _proc.Id), typeWindow))
            .Cast<AutomationElement>().Where(w => w.Current.NativeWindowHandle != MainHwnd.ToInt32()).ToList();
        l.AddRange(Main.FindAll(TreeScope.Children, typeWindow).Cast<AutomationElement>());
        return l.Where(w => !w.Current.IsOffscreen).ToList();
    }

    public AutomationElement? TopWindow(string title) => Dialogs().FirstOrDefault(w => w.Current.Name == title);

    /// <summary>the first open dialog</summary>
    public AutomationElement WaitDialog(int ms = 5000)
    {
        try { return Wait(() => Dialogs().FirstOrDefault(), "Dialog", ms); }
        catch (TimeoutException) { throw new TimeoutException($"kein Dialog; Fenster: {Describe()}"); }
    }

    public bool HasDialog() => Dialogs().Count > 0;

    public bool WaitExit(int ms = 5000) => _proc.WaitForExit(ms);

    /// <summary>names of the items of a submenu: SubMenu("File", "Reopen")</summary>
    public string[] SubMenu(string top, string sub)
    {
        var items = OpenMenu(top);
        var item = items.FirstOrDefault(e => Same(e.Current.Name ?? "", sub))
            ?? throw new InvalidOperationException($"kein Menüpunkt \"{sub}\"");
        ClickElement(item);
        var names = Names(OpenMenuItems(sub));
        CloseMenu();
        return names;
    }

    public AutomationElement WaitTopWindow(string title, int ms = 5000)
    {
        try { return Wait(() => TopWindow(title), $"Fenster \"{title}\"", ms); }
        catch (TimeoutException) { throw new TimeoutException($"Fenster \"{title}\" nicht da; Fenster: {Describe()}"); }
    }

    /// <summary>the mdi children, i.e. the editor windows</summary>
    public AutomationElement[] Children()
    {
        var client = Main.FindFirst(TreeScope.Children, new PropertyCondition(AutomationElement.ClassNameProperty, "MDIClient"));
        if (client == null) return [];
        return client.FindAll(TreeScope.Children,
            new PropertyCondition(AutomationElement.ControlTypeProperty, ControlType.Window))
            .Cast<AutomationElement>().ToArray();
    }

    /// <summary>title of the active editor window ("" if none)</summary>
    public string ActiveChildTitle()
    {
        var h = Native.SendMessage(Native.FindWindowEx(MainHwnd, IntPtr.Zero, "MDIClient", null), Native.WM_MDIGETACTIVE, IntPtr.Zero, IntPtr.Zero);
        return h == IntPtr.Zero ? "" : Native.GetText(h);
    }

    /// <summary>texts of the window tabs</summary>
    public string[] Tabs() => Main.FindAll(TreeScope.Descendants,
            new PropertyCondition(AutomationElement.ControlTypeProperty, ControlType.TabItem))
        .Cast<AutomationElement>().Select(e => (e.Current.Name ?? "").Trim()).ToArray();

    public Rect TabRect(int i) => Main.FindAll(TreeScope.Descendants,
            new PropertyCondition(AutomationElement.ControlTypeProperty, ControlType.TabItem))
        .Cast<AutomationElement>().ElementAt(i).Current.BoundingRectangle;

    // ---- menus ----

    static string Plain(string s)
    {
        s = s.Replace("&", "");
        int t = s.IndexOf('\t');
        if (t >= 0) s = s[..t];
        return s.Trim().TrimEnd('.').Trim();
    }

    static bool Same(string a, string b) => string.Equals(Plain(a), Plain(b), StringComparison.OrdinalIgnoreCase);

    static void ClickElement(AutomationElement e)
    {
        var r = e.Current.BoundingRectangle;
        Input.Click((int)(r.Left + Math.Min(20, r.Width / 2)), (int)(r.Top + r.Height / 2));
    }

    /// <summary>opens a menu of the menu bar by clicking it and returns the items of the open menu</summary>
    public AutomationElement[] OpenMenu(string top)
    {
        var bar = Main.FindFirst(TreeScope.Children, new PropertyCondition(AutomationElement.ControlTypeProperty, ControlType.MenuBar))
            ?? throw new InvalidOperationException("keine Menüleiste");
        var item = bar.FindAll(TreeScope.Children, Condition.TrueCondition).Cast<AutomationElement>()
            .FirstOrDefault(e => Same(e.Current.Name, top)) ?? throw new InvalidOperationException($"kein Menü \"{top}\"");
        ClickElement(item);
        return OpenMenuItems(top);
    }

    /// <summary>open popup menus of the program: top level windows of class #32768 (or
    /// menus below the main window, depending on how ui automation shows them)</summary>
    List<AutomationElement> PopupMenus()
    {
        var l = AutomationElement.RootElement.FindAll(TreeScope.Children,
                new PropertyCondition(AutomationElement.ProcessIdProperty, _proc.Id))
            .Cast<AutomationElement>()
            .Where(w => w.Current.ClassName == "#32768" || w.Current.ControlType == ControlType.Menu).ToList();
        l.AddRange(Main.FindAll(TreeScope.Descendants, new PropertyCondition(AutomationElement.ControlTypeProperty, ControlType.Menu))
            .Cast<AutomationElement>());
        return l;
    }

    public string Describe() => string.Join("; ", AutomationElement.RootElement.FindAll(TreeScope.Children,
            new PropertyCondition(AutomationElement.ProcessIdProperty, _proc.Id))
        .Cast<AutomationElement>().Select(w => $"{w.Current.ControlType.ProgrammaticName}/{w.Current.ClassName}/\"{w.Current.Name}\""));

    /// <summary>items of the open (popup) menu with that name, else of the newest open menu</summary>
    AutomationElement[] OpenMenuItems(string name)
    {
        AutomationElement? menu = null;
        if (!WaitFor(() =>
            {
                var l = PopupMenus().Where(m => m.FindFirst(TreeScope.Children,
                    new PropertyCondition(AutomationElement.ControlTypeProperty, ControlType.MenuItem)) != null).ToList();
                menu = l.LastOrDefault(m => Same(m.Current.Name ?? "", name)) ?? l.LastOrDefault();
                return menu != null;
            }, 4000))
            throw new TimeoutException($"Menü \"{name}\" nicht offen; Fenster: {Describe()}");
        return menu!.FindAll(TreeScope.Children, new PropertyCondition(AutomationElement.ControlTypeProperty, ControlType.MenuItem))
            .Cast<AutomationElement>().ToArray();
    }

    /// <summary>names of the items of an open menu</summary>
    public static string[] Names(AutomationElement[] items) => items.Select(e => Plain(e.Current.Name ?? "")).ToArray();

    /// <summary>clicks a menu entry: Menu("File", "Save as...")</summary>
    public void Menu(params string[] path)
    {
        var items = OpenMenu(path[0]);
        for (int i = 1; i < path.Length; i++)
        {
            // exact name, or the end of the name (recent files are "1 c:\\...\\a.bin")
            var item = items.FirstOrDefault(e => Same(e.Current.Name ?? "", path[i]))
                ?? items.FirstOrDefault(e => Plain(e.Current.Name ?? "").EndsWith(Plain(path[i]), StringComparison.OrdinalIgnoreCase))
                ?? throw new InvalidOperationException($"kein Menüpunkt \"{path[i]}\" in [{string.Join(", ", Names(items))}]");
            if (!item.Current.IsEnabled)
                throw new InvalidOperationException($"Menüpunkt \"{path[i]}\" ist gesperrt");
            ClickElement(item);
            if (i < path.Length - 1)
                items = OpenMenuItems(path[i]);
        }
        WaitIdle();
    }

    /// <summary>closes an open menu</summary>
    public void CloseMenu()
    {
        Input.Press(Keys.Escape);
        Input.Press(Keys.Escape);
        WaitIdle(150);
    }

    // ---- dialogs ----

    public static AutomationElement? Find(AutomationElement root, ControlType type, string? name = null)
    {
        Condition c = new PropertyCondition(AutomationElement.ControlTypeProperty, type);
        if (name != null)
            c = new AndCondition(c, new PropertyCondition(AutomationElement.NameProperty, name));
        return root.FindFirst(TreeScope.Descendants, c);
    }

    public static void ClickButton(AutomationElement dlg, string caption)
    {
        var b = dlg.FindAll(TreeScope.Descendants, new PropertyCondition(AutomationElement.ControlTypeProperty, ControlType.Button))
            .Cast<AutomationElement>().FirstOrDefault(e => Same(e.Current.Name ?? "", caption))
            ?? throw new InvalidOperationException($"kein Knopf \"{caption}\" in [" + string.Join("|",
                dlg.FindAll(TreeScope.Descendants, Condition.TrueCondition).Cast<AutomationElement>()
                    .Select(e => $"{e.Current.ControlType.ProgrammaticName.Replace("ControlType.", "")}:{e.Current.Name}")) + "]");
        if (!b.Current.IsEnabled)
            throw new InvalidOperationException($"Knopf \"{caption}\" ist gesperrt");
        ClickElement(b);
    }

    /// <summary>clicks into the first edit field of a dialog (or of a combo box) and types text</summary>
    public static void TypeInto(AutomationElement field, string text)
    {
        var r = field.Current.BoundingRectangle;
        Input.Click((int)(r.Left + 8), (int)(r.Top + r.Height / 2));
        Input.Press(Keys.A, Keys.Control);
        Input.Type(text);
    }

    /// <summary>closes a window like its close box (no button of the dialog is pressed)</summary>
    public static void CloseWindow(AutomationElement w)
    {
        if (w.TryGetCurrentPattern(WindowPattern.Pattern, out var p))
            ((WindowPattern)p).Close();
        else
            throw new InvalidOperationException($"Fenster \"{w.Current.Name}\" lässt sich nicht schließen");
    }

    /// <summary>buttons of a dialog without a name (screen readers would read nothing)</summary>
    public static string[] UnnamedButtons(AutomationElement dlg) =>
        dlg.FindAll(TreeScope.Descendants, new PropertyCondition(AutomationElement.ControlTypeProperty, ControlType.Button))
            .Cast<AutomationElement>().Where(b => string.IsNullOrWhiteSpace(b.Current.Name) && !b.Current.IsOffscreen)
            .Select(b => $"{b.Current.ClassName}@{b.Current.BoundingRectangle.Left:0},{b.Current.BoundingRectangle.Top:0}").ToArray();

    /// <summary>the file name field of a windows file dialog</summary>
    public static AutomationElement FileNameField(AutomationElement dlg) =>
        Wait(() => dlg.FindAll(TreeScope.Descendants, new AndCondition(
                new PropertyCondition(AutomationElement.ControlTypeProperty, ControlType.Edit),
                new PropertyCondition(AutomationElement.AutomationIdProperty, "1001")))
            .Cast<AutomationElement>().FirstOrDefault(), "Dateinamenfeld")!;

    /// <summary>rectangles of the editor windows</summary>
    public Rect[] ChildRects() => Children().Select(c => c.Current.BoundingRectangle).ToArray();

    // ---- editor ----

    /// <summary>rectangle of the hex editor of the active editor window (on the screen)</summary>
    public Rect EditorRect()
    {
        var title = ActiveChildTitle();
        var child = Children().FirstOrDefault(c => c.Current.Name == title)
            ?? throw new InvalidOperationException("kein aktives Editorfenster");
        var panes = child.FindAll(TreeScope.Descendants, Condition.TrueCondition).Cast<AutomationElement>()
            .Where(e => e.Current.ControlType != ControlType.TitleBar && e.Current.ControlType != ControlType.Button)
            .Select(e => e.Current.BoundingRectangle).Where(r => !r.IsEmpty).ToList();
        if (panes.Count == 0) throw new InvalidOperationException("kein Editor gefunden");
        return panes.OrderByDescending(r => r.Width * r.Height).First();
    }

    /// <summary>gives the hex editor of the active window the focus (click into its empty lower part)</summary>
    public void FocusEditor()
    {
        var r = EditorRect();
        Input.Click((int)(r.Left + r.Width * 0.75), (int)(r.Bottom - 20));
        Input.Press(Keys.Home, Keys.Control);
    }
}

static class Native
{
    public const int WM_MDIGETACTIVE = 0x0229, WM_GETTEXT = 0x000D, WM_GETTEXTLENGTH = 0x000E;
    [System.Runtime.InteropServices.DllImport("user32.dll", CharSet = System.Runtime.InteropServices.CharSet.Unicode)]
    public static extern IntPtr FindWindowEx(IntPtr parent, IntPtr after, string? cls, string? title);
    [System.Runtime.InteropServices.DllImport("user32.dll", CharSet = System.Runtime.InteropServices.CharSet.Unicode)]
    public static extern IntPtr SendMessage(IntPtr h, int msg, IntPtr w, IntPtr l);
    [System.Runtime.InteropServices.DllImport("user32.dll", CharSet = System.Runtime.InteropServices.CharSet.Unicode)]
    static extern int GetWindowText(IntPtr h, System.Text.StringBuilder s, int n);
    public static string GetText(IntPtr h)
    {
        var sb = new System.Text.StringBuilder(1024);
        GetWindowText(h, sb, sb.Capacity);
        return sb.ToString();
    }
}
