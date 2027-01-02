// Tiny Hexer - user interface tests
// Copyright (C) 2001-2027 Markus Stephany
//
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

using System.Diagnostics;
using System.Runtime.InteropServices;
using System.Windows.Forms;

namespace TinyHexer.UiTest;

/// <summary>
/// Real mouse and keyboard input. Every input first checks that a window of the
/// program under test is in front; if not (the user clicked somewhere else), the
/// run stops at once, so that nothing is typed into another program.
/// </summary>
static class Input
{
    public static int ProcessId;

    public class ForegroundLost(string what) : Exception(what);

    [StructLayout(LayoutKind.Sequential)]
    struct INPUT { public uint type; public InputUnion u; }

    [StructLayout(LayoutKind.Explicit)]
    struct InputUnion
    {
        [FieldOffset(0)] public MOUSEINPUT mi;
        [FieldOffset(0)] public KEYBDINPUT ki;
    }

    [StructLayout(LayoutKind.Sequential)]
    struct MOUSEINPUT { public int dx, dy; public uint mouseData, dwFlags, time; public IntPtr dwExtraInfo; }

    [StructLayout(LayoutKind.Sequential)]
    struct KEYBDINPUT { public ushort wVk, wScan; public uint dwFlags, time; public IntPtr dwExtraInfo; }

    const uint INPUT_MOUSE = 0, INPUT_KEYBOARD = 1;
    const uint KEYEVENTF_KEYUP = 2, KEYEVENTF_UNICODE = 4, KEYEVENTF_EXTENDEDKEY = 1;
    const uint MOUSEEVENTF_MOVE = 1, MOUSEEVENTF_LEFTDOWN = 2, MOUSEEVENTF_LEFTUP = 4,
        MOUSEEVENTF_RIGHTDOWN = 8, MOUSEEVENTF_RIGHTUP = 0x10, MOUSEEVENTF_MIDDLEDOWN = 0x20,
        MOUSEEVENTF_MIDDLEUP = 0x40, MOUSEEVENTF_ABSOLUTE = 0x8000, MOUSEEVENTF_VIRTUALDESK = 0x4000;

    [DllImport("user32.dll", SetLastError = true)] static extern uint SendInput(uint n, INPUT[] inputs, int size);
    [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr hWnd, out uint pid);
    [DllImport("user32.dll")] static extern bool SetForegroundWindow(IntPtr hWnd);
    [DllImport("user32.dll")] static extern bool IsIconic(IntPtr hWnd);
    [DllImport("user32.dll")] static extern bool ShowWindow(IntPtr hWnd, int cmd);

    /// <summary>true if a window of the program under test is in front</summary>
    [System.Runtime.InteropServices.DllImport("user32.dll")]
    static extern IntPtr WindowFromPoint(System.Drawing.Point p);

    public static bool OursInFront()
    {
        GetWindowThreadProcessId(GetForegroundWindow(), out uint pid);
        return pid == ProcessId;
    }

    static void Guard(string what)
    {
        // while the activation changes windows names no window at all for a
        // moment; nothing is sent then either
        for (int i = 0; i < 50 && GetForegroundWindow() == IntPtr.Zero; i++)
            Thread.Sleep(10);
        if (OursInFront())
            return;
        GetWindowThreadProcessId(GetForegroundWindow(), out uint pid);
        string who = "kein Fenster";
        if (pid != 0)
            try { who = System.Diagnostics.Process.GetProcessById((int)pid).ProcessName; }
            catch (ArgumentException) { who = $"PID {pid}"; }
        throw new ForegroundLost($"Tiny Hexer ist nicht mehr vorn, sondern {who} (vor: {what}), Lauf abgebrochen");
    }

    /// <summary>brings a window to the front; the short alt press lets windows allow it</summary>
    public static void Activate(IntPtr hWnd)
    {
        if (IsIconic(hWnd)) ShowWindow(hWnd, 9);
        for (int i = 0; i < 10 && !OursInFront(); i++)
        {
            Send(Key(Keys.Menu, false), Key(Keys.Menu, true));
            SetForegroundWindow(hWnd);
            Thread.Sleep(100);
        }
        if (!OursInFront())
            throw new ForegroundLost("Tiny Hexer lässt sich nicht nach vorn holen");
    }

    // Keys.Control/Shift/Alt are modifier flags in .net, the keys themselves are ControlKey/ShiftKey/Menu
    static Keys Real(Keys k) => k switch { Keys.Control => Keys.ControlKey, Keys.Shift => Keys.ShiftKey, Keys.Alt => Keys.Menu, _ => k };

    static INPUT Key(Keys k, bool up) => KeyOf(Real(k), up);

    static INPUT KeyOf(Keys k, bool up) => new()
    {
        type = INPUT_KEYBOARD,
        u = new InputUnion { ki = new KEYBDINPUT { wVk = (ushort)k, dwFlags = (up ? KEYEVENTF_KEYUP : 0) | (IsExtended(k) ? KEYEVENTF_EXTENDEDKEY : 0) } }
    };

    static bool IsExtended(Keys k) => k is Keys.Insert or Keys.Delete or Keys.Home or Keys.End or Keys.PageUp
        or Keys.PageDown or Keys.Left or Keys.Right or Keys.Up or Keys.Down;

    static void Send(params INPUT[] inputs)
    {
        if (SendInput((uint)inputs.Length, inputs, Marshal.SizeOf<INPUT>()) != inputs.Length)
            throw new InvalidOperationException("SendInput fehlgeschlagen");
    }

    /// <summary>presses a key with modifiers, e.g. Press(Keys.S, Keys.Control)</summary>
    public static void Press(Keys key, params Keys[] mods)
    {
        Guard(key.ToString());
        var l = new List<INPUT>();
        foreach (var m in mods) l.Add(Key(m, false));
        l.Add(Key(key, false));
        l.Add(Key(key, true));
        foreach (var m in mods.Reverse()) l.Add(Key(m, true));
        Send(l.ToArray());
        Thread.Sleep(80);
    }

    /// <summary>types text (as unicode characters, independent of the keyboard layout)</summary>
    public static void Type(string text)
    {
        foreach (char c in text)
        {
            Guard($"'{c}'");
            Send(new INPUT { type = INPUT_KEYBOARD, u = new InputUnion { ki = new KEYBDINPUT { wScan = c, dwFlags = KEYEVENTF_UNICODE } } },
                 new INPUT { type = INPUT_KEYBOARD, u = new InputUnion { ki = new KEYBDINPUT { wScan = c, dwFlags = KEYEVENTF_UNICODE | KEYEVENTF_KEYUP } } });
            Thread.Sleep(30);
        }
        Thread.Sleep(80);
    }

    static INPUT Mouse(uint flags, int x = 0, int y = 0)
    {
        var vs = SystemInformation.VirtualScreen;
        return new INPUT
        {
            type = INPUT_MOUSE,
            u = new InputUnion
            {
                mi = new MOUSEINPUT
                {
                    dx = (int)Math.Round((x - vs.Left) * 65535.0 / (vs.Width - 1)),
                    dy = (int)Math.Round((y - vs.Top) * 65535.0 / (vs.Height - 1)),
                    dwFlags = flags | MOUSEEVENTF_ABSOLUTE | MOUSEEVENTF_VIRTUALDESK
                }
            }
        };
    }

    public static void MoveTo(int x, int y)
    {
        Send(Mouse(MOUSEEVENTF_MOVE, x, y));
        Thread.Sleep(60);
        // another window on top there (one that stays on top): the click would go to it
        GetWindowThreadProcessId(WindowFromPoint(new System.Drawing.Point(x, y)), out uint pid);
        if (pid != ProcessId)
            throw new ForegroundLost($"Bei {x},{y} liegt ein fremdes Fenster über Tiny Hexer, Lauf abgebrochen");
    }

    public static void Click(int x, int y, MouseButtons button = MouseButtons.Left, params Keys[] mods)
    {
        Guard($"Klick {x},{y}");
        MoveTo(x, y);
        Guard($"Klick {x},{y}");
        var (down, up) = button switch
        {
            MouseButtons.Right => (MOUSEEVENTF_RIGHTDOWN, MOUSEEVENTF_RIGHTUP),
            MouseButtons.Middle => (MOUSEEVENTF_MIDDLEDOWN, MOUSEEVENTF_MIDDLEUP),
            _ => (MOUSEEVENTF_LEFTDOWN, MOUSEEVENTF_LEFTUP)
        };
        var l = new List<INPUT>();
        foreach (var m in mods) l.Add(Key(m, false));
        l.Add(Mouse(down | MOUSEEVENTF_MOVE, x, y));
        l.Add(Mouse(up | MOUSEEVENTF_MOVE, x, y));
        foreach (var m in mods.Reverse()) l.Add(Key(m, true));
        Send(l.ToArray());
        Thread.Sleep(150);
    }

    public static void Drag(int x1, int y1, int x2, int y2)
    {
        Guard("Ziehen");
        MoveTo(x1, y1);
        Send(Mouse(MOUSEEVENTF_LEFTDOWN | MOUSEEVENTF_MOVE, x1, y1));
        for (int i = 1; i <= 10; i++)
        {
            Thread.Sleep(30);
            Send(Mouse(MOUSEEVENTF_MOVE, x1 + (x2 - x1) * i / 10, y1 + (y2 - y1) * i / 10));
        }
        Send(Mouse(MOUSEEVENTF_LEFTUP | MOUSEEVENTF_MOVE, x2, y2));
        Thread.Sleep(150);
    }
}
