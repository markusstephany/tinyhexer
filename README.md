# Tiny Hexer

Tiny Hexer is a hex editor for Windows with a scripting language and a
structure viewer. It edits files, disks and the memory of other processes in MDI windows with a tab bar.

Tiny Hexer was written by Markus Stephany from 2001 to 2007 in Delphi; the last
public release of that program was version 1.8.1.6. Version 1.9 was its port to
Free Pascal and Lazarus, published as source code under the Mozilla Public
License 2.0. Version 2.0 builds on it. The 32-bit version 1.9 has a repository of its
own, [tinyhexer-v1](https://github.com/markusstephany/tinyhexer-v1).

![Tiny Hexer with a bitmap file, its entropy as file map, and docked tool windows](help/data/mainwindow.png)

## Features

- Search and replace of text or hex bytes, with wildcard bytes and regular
  expressions
- ANSI, ASCII (DOS), EBCDIC, Macintosh and custom character tables;
  UTF-8 and UTF-16 (little and big endian) display, search and replace
- Insert, overwrite and read-only modes; insert and delete half bytes
- Bookmarks, multiple undo, OLE drag and drop
- Value editor for bytes, words, IEEE and IBM floating point numbers, bits
- Structure viewer with scripts for programs (Windows, Linux, macOS), archives, pictures,
  sound, documents and file systems
- Disk editing, NTFS alternate data streams, memory of other processes
- File statistics with a chart, file map, search for strings, checksums,
  comparison of files
- Tiny Hexer Script: a scripting language with macro recording, calls of
  `stdcall` functions in DLLs, import and export scripts (hex text,
  Intel hex, Motorola S-record, C and Pascal source, HTML ...)
- Scripts are text files (`.ths`), started from the menu, a key or the command line
- MCP server: AI tools can read and edit the open files. It is off by default;
  the settings say what the tools may do
- Configurable keyboard, toolbar and editor appearance
- Tab bar with close buttons and pinned tabs; tool windows that dock at the edges
  of the main window; workspaces; a command palette; light and dark design

The help (`help/index.html`, also opened with F1) describes all of it.

## Building

Tiny Hexer is a 64-bit Windows program (target `x86_64-win64`).

Requirements:

- [Lazarus](https://www.lazarus-ide.org/) 4.8 (64 bit) with Free Pascal 3.2.2;
  the `i386-win32` cross compiler is only needed for `tests\float80\run.ps1`
- Windows PowerShell 5.1 or PowerShell 7
- Python 3 (only to build the help index; `-NoHelp` skips it)

Get the source code and build everything:

```powershell
git clone https://github.com/markusstephany/tinyhexer.git
cd tinyhexer
.\tools\build.ps1
```

This builds `tinyhexer.exe` and `thmcp.exe` (the bridge for AI tools that start
their servers as a program) into `bin\`, copies the scripts and the highlighter from
`runtime\` next to them, builds the script checker `bin\dev\thcheck.exe`, checks the
scripts with it and builds the help index. Options:

| Option        | Meaning                                                    |
| ------------- | ---------------------------------------------------------- |
| `-Clean`      | rebuild everything                                         |
| `-DebugBuild` | build `bin\dbg\tinyhexer.exe` with debug information            |
| `-Test`       | run the tests afterwards (`tests\unit`, `tests\orig`, `tests\script`); they open program windows |
| `-BothThemes` | with `-Test`: run the tests of the program in the light design, too |
| `-UiTest`     | run the user interface tests (`tests\ui`, needs the .NET SDK 10); they use the real mouse and keyboard for a few minutes, do not use the computer meanwhile |
| `-NoHelp`     | skip the help index                                        |
| `-Lazbuild`   | path of `lazbuild.exe` (else `LAZBUILD`, `C:\lazarus`, PATH) |

To work in the Lazarus IDE, open `src\tinyhexer.lpi`.

### Release files

```powershell
dotnet tool restore
.\tools\package.ps1
```

This rebuilds everything and writes to `dist\`:

- `TinyHexer-<version>.msi` – installs for the current user only (no
  administrator rights) into `%LOCALAPPDATA%\Programs\Tiny Hexer` with a start
  menu entry, an entry in the context menu of files and the file type `.ths`;
  uninstall it in the Windows settings ("Apps")
- `TinyHexer-<version>-portable.zip` – unpack anywhere and start `tinyhexer.exe`

The MSI needs the [WiX Toolset](https://wixtoolset.org/) 5, installed as local
dotnet tool by `dotnet tool restore` (.NET SDK 8 or later); `package.ps1` adds its UI and Util extensions. `-NoBuild`
packages the current `bin\` and `help\` without building first.

## Running

Start `bin\tinyhexer.exe`. The help is found in `help\` next to `bin\`.

Settings are kept in `%APPDATA%\Tiny Hexer\settings.json`. Useful command
line switches (see the help, "Command line parameters"):

- `/nosettings` – read and write no settings
- `/u3` – keep `settings.json` in the folder named by `%U3_APP_DATA_PATH%`
  (or next to the program)
- `/newinst` – start another instance
- `/s script.ths` – run a script
- `/batch logfile` – with `/s`: run the script without a window, write messages to
  the log file

## Folders

| Folder     | Content                                                   |
| ---------- | --------------------------------------------------------- |
| `src`      | program (`forms`, `core`, `script`, `components`, `lcl`, `modules`, `res`); `thmcp`: bridge for AI tools; `thcheck`: script checker |
| `runtime`  | scripts and a highlighter that are copied next to the program |
| `help`     | the help as HTML pages                                    |
| `tests`    | `unit`: unit tests; `orig`: test program for the main program; `script`: script probes with expected output; `struct`: samples for the structure scripts with expected output; `float80`: 80 bit floating point numbers compared with the 32 bit compiler; `ui`: user interface tests with real mouse and keyboard |
| `tools`    | build and package scripts, installer source, help index builder |
| `bin`      | build output (not in the repository)                      |
| `dist`     | release files of `tools\package.ps1` (not in the repository) |

## License

Tiny Hexer is free software under the terms of the Mozilla Public License,
version 2.0. See [LICENSE](LICENSE).

Copyright (C) 2001-2027 Markus Stephany

## Contact

tinyhexer@stephanys.de
