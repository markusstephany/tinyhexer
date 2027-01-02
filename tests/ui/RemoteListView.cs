// Tiny Hexer - user interface tests
// Copyright (C) 2001-2027 Markus Stephany
//
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

using System.Runtime.InteropServices;
using System.Text;

/// <summary>
/// Reads and selects items of a windows list view in the (64 bit) Tiny Hexer
/// process. The lcl list views show no items to ui automation, so the test
/// uses the list view messages; their LVITEM lives in the memory of the
/// program, in the 64 bit layout.
/// </summary>
sealed class RemoteListView : IDisposable
{
    const int LVM_GETITEMCOUNT = 0x1004, LVM_ENSUREVISIBLE = 0x1013, LVM_SETITEMSTATE = 0x102B,
        LVM_GETITEMTEXTW = 0x1073, LVIF_TEXT = 1, LVIS_FOCUSED = 1, LVIS_SELECTED = 2;
    const int ITEM_SIZE = 88, TEXT_CHARS = 260;

    readonly IntPtr _hwnd, _proc, _mem;

    public RemoteListView(IntPtr hwnd)
    {
        _hwnd = hwnd;
        GetWindowThreadProcessId(hwnd, out var pid);
        _proc = OpenProcess(0x0008 | 0x0010 | 0x0020, false, pid); // VM_OPERATION, VM_READ, VM_WRITE
        if (_proc == IntPtr.Zero)
            throw new InvalidOperationException("Prozess der Liste nicht zu öffnen");
        _mem = VirtualAllocEx(_proc, IntPtr.Zero, ITEM_SIZE + TEXT_CHARS * 2, 0x3000, 0x04);
        if (_mem == IntPtr.Zero)
            throw new InvalidOperationException("kein Speicher im Prozess der Liste");
    }

    public void Dispose()
    {
        VirtualFreeEx(_proc, _mem, 0, 0x8000);
        CloseHandle(_proc);
    }

    public int Count => SendMessage(_hwnd, LVM_GETITEMCOUNT, IntPtr.Zero, IntPtr.Zero).ToInt32();

    // LVITEMW of a 64 bit program
    byte[] Item(int mask, int sub, int state, int stateMask)
    {
        var b = new byte[ITEM_SIZE];
        BitConverter.GetBytes(mask).CopyTo(b, 0);
        BitConverter.GetBytes(sub).CopyTo(b, 8);
        BitConverter.GetBytes(state).CopyTo(b, 12);
        BitConverter.GetBytes(stateMask).CopyTo(b, 16);
        BitConverter.GetBytes(_mem.ToInt64() + ITEM_SIZE).CopyTo(b, 24); // pszText
        BitConverter.GetBytes(TEXT_CHARS).CopyTo(b, 32);
        return b;
    }

    void Write(byte[] b)
    {
        if (!WriteProcessMemory(_proc, _mem, b, b.Length, out _))
            throw new InvalidOperationException("LVITEM nicht zu schreiben");
    }

    public string Text(int item, int sub = 0)
    {
        Write(Item(LVIF_TEXT, sub, 0, 0));
        int n = SendMessage(_hwnd, LVM_GETITEMTEXTW, new IntPtr(item), _mem).ToInt32();
        var buf = new byte[TEXT_CHARS * 2];
        ReadProcessMemory(_proc, _mem + ITEM_SIZE, buf, buf.Length, out _);
        return Encoding.Unicode.GetString(buf, 0, Math.Max(0, n) * 2);
    }

    /// <summary>selects and focuses one item, the program gets its usual notification</summary>
    public void Select(int item)
    {
        Write(Item(0, 0, LVIS_SELECTED | LVIS_FOCUSED, LVIS_SELECTED | LVIS_FOCUSED));
        SendMessage(_hwnd, LVM_SETITEMSTATE, new IntPtr(item), _mem);
        SendMessage(_hwnd, LVM_ENSUREVISIBLE, new IntPtr(item), IntPtr.Zero);
    }

    /// <summary>the list views of a window, from left to right</summary>
    public static IntPtr[] Find(IntPtr parent)
    {
        var all = new List<(IntPtr h, int left)>();
        EnumChildWindows(parent, (h, _) =>
        {
            var c = new StringBuilder(64);
            GetClassName(h, c, 64);
            if (c.ToString() == "SysListView32" && GetWindowRect(h, out var r))
                all.Add((h, r.Left));
            return true;
        }, IntPtr.Zero);
        return all.OrderBy(x => x.left).Select(x => x.h).ToArray();
    }

    /// <summary>a child window by its exact window text (fast, without ui automation)</summary>
    public static IntPtr FindChild(IntPtr parent, string text, bool startsWith = false)
    {
        var found = IntPtr.Zero;
        EnumChildWindows(parent, (h, _) =>
        {
            var t = new StringBuilder(512);
            GetWindowText(h, t, 512);
            var s = t.ToString();
            if (startsWith ? s.StartsWith(text) : s == text) { found = h; return false; }
            return true;
        }, IntPtr.Zero);
        return found;
    }

    public static bool Enabled(IntPtr h) => IsWindowEnabled(h);

    /// <summary>center of a window on the screen</summary>
    public static (int x, int y) Center(IntPtr h)
    {
        GetWindowRect(h, out var r);
        return ((r.Left + r.Right) / 2, (r.Top + r.Bottom) / 2);
    }

    /// <summary>reads memory of another process (to compare with what the program shows)</summary>
    public static byte[] ReadMemory(int pid, long address, int count)
    {
        var h = OpenProcess(0x0010 | 0x0400, false, (uint)pid); // VM_READ, QUERY_INFORMATION
        if (h == IntPtr.Zero)
            throw new InvalidOperationException($"Prozess {pid} nicht zu öffnen");
        try
        {
            var b = new byte[count];
            if (!ReadProcessMemory(h, new IntPtr(address), b, count, out var read) || read.ToInt64() != count)
                throw new InvalidOperationException($"Speicher bei {address:X8} nicht lesbar");
            return b;
        }
        finally { CloseHandle(h); }
    }

    [StructLayout(LayoutKind.Sequential)] struct RECT { public int Left, Top, Right, Bottom; }
    delegate bool EnumProc(IntPtr h, IntPtr l);
    [DllImport("user32.dll")] static extern bool EnumChildWindows(IntPtr p, EnumProc cb, IntPtr l);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetClassName(IntPtr h, StringBuilder s, int n);
    [DllImport("user32.dll")] static extern bool GetWindowRect(IntPtr h, out RECT r);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
    [DllImport("user32.dll")] static extern bool IsWindowEnabled(IntPtr h);
    [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
    [DllImport("user32.dll")] static extern IntPtr SendMessage(IntPtr h, int m, IntPtr w, IntPtr l);
    [DllImport("kernel32.dll")] static extern IntPtr OpenProcess(uint access, bool inherit, uint pid);
    [DllImport("kernel32.dll")] static extern bool CloseHandle(IntPtr h);
    [DllImport("kernel32.dll")] static extern IntPtr VirtualAllocEx(IntPtr p, IntPtr a, int size, uint type, uint prot);
    [DllImport("kernel32.dll")] static extern bool VirtualFreeEx(IntPtr p, IntPtr a, int size, uint type);
    [DllImport("kernel32.dll")] static extern bool WriteProcessMemory(IntPtr p, IntPtr a, byte[] b, int n, out IntPtr w);
    [DllImport("kernel32.dll")] static extern bool ReadProcessMemory(IntPtr p, IntPtr a, byte[] b, int n, out IntPtr r);
}
