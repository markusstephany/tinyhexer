# Samples for the structure scripts

`<script>.bin` and `<script>.<variant>.bin` are input for the scripts in
`runtime/scripts/Structure Viewer`, the `.expected` file next to each holds the output of the script.
`tests/orig/testorig.lpr` compares them.

All samples are made by the Python scripts in `make`. They hold only what these scripts write:
invented names, short texts and number patterns. No sample is a copy of a file from elsewhere.

- `python -I make/make.py` makes all samples but one in memory and compares them byte by byte with the files here,
  `--write` writes them. Checked with Python 3.13; another version may compress some parts
  differently (`zlib`, `lzma`) or lay out the database differently (`sqlite3`). The coin in `stl.bin` and
  the picture in `png.bin` are made from the icon of the program and need Pillow.
- `python -I make/net.py` does the same for `exe.net.bin`. This is `make/demo.cs`, compiled with the C# compiler
  of Windows (.NET Framework 4). Each run of the compiler writes another time and another module GUID, the comparison
  leaves them out.

Some samples are cut or damaged on purpose, for example `*.short.bin`, `*.huge.bin` and `ply.items.bin`.
Most are only as complete as the script needs: they are no valid programs, volumes or documents.

The data files of the script probes in `tests/script` are made by `gen_data.py`, `gen_err.py`, `gen14.py` and
`gen15.py` there.
