# Tiny Hexer - runs a program on a desktop that is not visible
# Copyright (C) 2001-2027 Markus Stephany
#
# This Source Code Form is subject to the terms of the Mozilla Public
# License, v. 2.0. If a copy of the MPL was not distributed with this
# file, You can obtain one at https://mozilla.org/MPL/2.0/.
#
# Some unit tests show windows for a moment. Here they do not disturb:
#   .\tools\run-hidden.ps1 -Exe <full path of thunit.exe> -Arguments '--all --format=plain' -Out result.txt
# Exit code: that of the program, 99 after -Seconds, -1 without a desktop.
# Not for tests\ui, they need the real mouse and keyboard.

param([string]$Exe,[string]$Arguments,[string]$Out,[int]$Seconds = 600)
Add-Type @'
using System; using System.Runtime.InteropServices; using System.Text;
public static class Hid {
 [StructLayout(LayoutKind.Sequential,CharSet=CharSet.Unicode)] struct SI { public int cb; public string r,desk,title; public int x,y,xs,ys,xc,yc,fa,flags; public short sw,cb2; public IntPtr lp,i,o,e; }
 [StructLayout(LayoutKind.Sequential)] struct PI { public IntPtr p,t; public int pid,tid; }
 [DllImport("user32",CharSet=CharSet.Unicode,SetLastError=true)] static extern IntPtr CreateDesktopW(string n,IntPtr a,IntPtr b,int f,uint acc,IntPtr s);
 [DllImport("user32")] static extern bool CloseDesktop(IntPtr d);
 [DllImport("kernel32",CharSet=CharSet.Unicode,SetLastError=true)] static extern bool CreateProcessW(string a,StringBuilder c,IntPtr p,IntPtr t,bool inh,int fl,IntPtr env,string dir,ref SI s,out PI pi);
 [DllImport("kernel32")] static extern uint WaitForSingleObject(IntPtr h,uint ms);
 [DllImport("kernel32")] static extern bool TerminateProcess(IntPtr h,uint c);
 [DllImport("kernel32")] static extern bool GetExitCodeProcess(IntPtr h,out int c);
 public static int Run(string cmd,string dir,uint ms){
  var d=CreateDesktopW("thtests",IntPtr.Zero,IntPtr.Zero,0,0x10000000,IntPtr.Zero); if(d==IntPtr.Zero) return -1;
  var s=new SI(); s.cb=Marshal.SizeOf(typeof(SI)); s.desk="thtests"; PI p; int c=-2;
  if(CreateProcessW(null,new StringBuilder(cmd),IntPtr.Zero,IntPtr.Zero,false,0x08000000,IntPtr.Zero,dir,ref s,out p)){ if(WaitForSingleObject(p.p,ms)!=0) TerminateProcess(p.p,99); WaitForSingleObject(p.p,5000); GetExitCodeProcess(p.p,out c);} CloseDesktop(d); return c; } }
'@
$Exe = (Resolve-Path $Exe).Path
$Out = [IO.Path]::GetFullPath($Out, (Get-Location).Path)
$c = [Hid]::Run("cmd.exe /c `"`"$Exe`" $Arguments > `"$Out`" 2>&1`"",(Split-Path $Exe),$Seconds*1000); "Exit $c"; exit $c
