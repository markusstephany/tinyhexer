// Tiny Hexer - source of the .NET sample, see net.py
// Copyright (C) 2001-2027 Markus Stephany
//
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

using System;
using System.Reflection;
using System.Runtime.InteropServices;
[assembly: AssemblyVersion("1.2.3.4")]
namespace Demo.Größe {
  public interface IShape { double Area { get; } }
  public enum Color { Red, Green = 5 }
  public class Circle : IShape {
    public const int Max = 10;
    double radius;
    public event EventHandler Changed;
    public Circle(double r) { radius = r; if (Changed != null) Changed(this, null); }
    public double Area { get { return Math.PI * radius * radius; } }
    [DllImport("kernel32.dll")] static extern uint GetTickCount();
    public static T Pick<T>(T a, T b) where T : class { return GetTickCount() % 2 == 0 ? a : b; }
    class Inner { int x = 1; public int X { get { return x; } } }
  }
}
