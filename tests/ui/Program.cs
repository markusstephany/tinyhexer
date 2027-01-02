// Tiny Hexer - user interface tests
// Copyright (C) 2001-2027 Markus Stephany
//
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

// Tests Tiny Hexer the way a user works with it: real mouse and keyboard input
// into the running program, results read from the saved files, the window
// titles, the tabs, the menus and the status bar.
//
// While the tests run they use the mouse and the keyboard: do not use the
// computer meanwhile. If another window comes to the front, the run stops.
//
//   dotnet run --project tests\ui -- [path of tinyhexer.exe] [test name ...]

using System.Runtime.InteropServices;
using System.Windows.Forms;

namespace TinyHexer.UiTest;

static class Program
{
    [STAThread]
    static int Main(string[] args)
    {
        var root = FindRoot();
        App.Exe = args.FirstOrDefault(a => a.EndsWith(".exe", StringComparison.OrdinalIgnoreCase))
            ?? Path.Combine(root, "bin", "tinyhexer.exe");
        var only = args.Where(a => !a.EndsWith(".exe", StringComparison.OrdinalIgnoreCase)).ToHashSet(StringComparer.OrdinalIgnoreCase);
        if (!File.Exists(App.Exe)) { Console.WriteLine($"nicht gefunden: {App.Exe}"); return 2; }

        // the tests use the clipboard; its text is put back at the end
        string? clip = Clipboard.ContainsText() ? Clipboard.GetText() : null;
        int ok = 0, failed = 0;
        try
        {
            foreach (var t in Tests.All.Where(t => only.Count == 0 || only.Contains(t.Name)))
            {
                var dir = Path.Combine(Path.GetTempPath(), "tinyhexer-uitest", t.Name);
                if (Directory.Exists(dir)) Directory.Delete(dir, true);
                Directory.CreateDirectory(dir);
                try
                {
                    t.Run(dir);
                    Console.WriteLine($"OK      {t.Name}");
                    ok++;
                }
                catch (Input.ForegroundLost e) when (Shot(t.Name))
                {
                    Console.WriteLine($"ABBRUCH {t.Name}: {e.Message}");
                    failed++;
                    break;
                }
                catch (Exception e) when (Shot(t.Name))
                {
                    Console.WriteLine($"FEHLER  {t.Name}: {e.Message}");
                    failed++;
                }
            }
        }
        finally
        {
            try
            {
                if (!string.IsNullOrEmpty(clip)) Clipboard.SetText(clip); else Clipboard.Clear();
            }
            catch (ExternalException) { Console.WriteLine("Zwischenablage konnte nicht zurückgesetzt werden"); }
        }
        Console.WriteLine($"UI: {ok} OK, Fehler: {failed}");
        return failed == 0 ? 0 : 1;
    }

    static string FindRoot()
    {
        var d = new DirectoryInfo(AppContext.BaseDirectory);
        while (d != null && !File.Exists(Path.Combine(d.FullName, "src", "tinyhexer.lpi")))
            d = d.Parent;
        return d?.FullName ?? Directory.GetCurrentDirectory();
    }

    // the screen at the moment of the failure: called as a filter, so the
    // programs of the test are still open
    static bool Shot(string name)
    {
        try
        {
            var v = System.Windows.Forms.SystemInformation.VirtualScreen;
            using var bmp = new System.Drawing.Bitmap(v.Width, v.Height);
            using (var g = System.Drawing.Graphics.FromImage(bmp))
                g.CopyFromScreen(v.Left, v.Top, 0, 0, bmp.Size);
            var file = Path.Combine(Path.GetTempPath(), $"tinyhexer-uitest-{name}.png");
            bmp.Save(file);
            Console.WriteLine($"        Bild: {file}");
        }
        catch (Exception e) { Console.WriteLine($"        kein Bild: {e.Message}"); }
        return true;
    }
}
