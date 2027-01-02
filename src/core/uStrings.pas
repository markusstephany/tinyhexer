(*
  Tiny Hexer - texts of the program
  Copyright (C) 2001-2027 Markus Stephany

  This Source Code Form is subject to the terms of the Mozilla Public
  License, v. 2.0. If a copy of the MPL was not distributed with this
  file, You can obtain one at https://mozilla.org/MPL/2.0/.
*)

unit uStrings;

{$MODE DELPHI}

interface

resourcestring
  STR_SETTINGS_BROKEN = 'The settings file %s could not be read and was kept as %s. Tiny Hexer started with default settings.';
  STR_SETTINGS_BROKEN_KEPT = 'The settings file %s could not be read. Tiny Hexer started with default settings and will not save over it; repair or remove the file.';
  STR_SETTINGS_SAVE_FAILED = 'The settings could not be saved to %s:'#13#10'%s';
  STR_ERR_FILE_WRITE_CANCELLED = 'Writing was cancelled after %d of %d bytes. The bytes written so far are in the file, the rest of it still holds the old data.';
  STR_ERR_DISK_WRITE_CANCELLED = 'Writing was cancelled after %d of %d bytes. The sectors written so far hold the new data, the rest still the old data.';
  STR_DISK_PART = '%s (partition %d)';
  STR_START_AS_ADMIN = 'Start as administrator';
  // appended to the title, like visual studio does
  STR_TITLE_ADMIN = ' (Administrator)';
  STR_NEED_ADMIN_DISK =
    'Windows lets only programs with administrator rights open drives and partitions. '+
    'Tiny Hexer runs without them, so no drive can be listed.';
  STR_DISK_NONE_LISTED = 'No drives can be listed.';
  STR_DISK_NEED_ADMIN = 'Windows denies access. Start Tiny Hexer as administrator to open drives.';
  STR_DISK_NONE_FOUND = 'No drives found.';
  STR_PROC_GONE = 'The process %s has ended. Its number now belongs to another process or none, so nothing was written.';
  STR_SHORTCUT_TAKEN = 'The shortcut %s of "%s" belongs to another command.';
  STR_PROC_GONE_READ = 'The process %s has ended, its memory cannot be read any more.';
  STR_PROC_CANNOT_READ = 'Tiny Hexer cannot read this process.';
  STR_PROC_NOT_RUNNING = 'There is no process "%s"';
  STR_PROC_SEVERAL = 'There are several processes "%s". Give the number of one of them.';
  STR_PROC_NO_MEMORY = 'The process %s has no memory at the address %s';
  STR_PROC_BAD_SIZE = 'This is no size of a memory block: %s';
  STR_PROC_NEED_ADMIN = 'Windows denies access. Start Tiny Hexer as administrator to read it.';
  STR_NEED_ADMIN_PROCESS =
    'Without administrator rights Windows lets Tiny Hexer read the memory of a few processes only.';
  STR_DISK_PARTDRIVE = '\\.\%s: (%s, partition %d)';
  STR_CDROM_DRIVE = '\\.\%s: (%s)';

  STR_UNDO_CONVERT = 'Convert';

  STR_FILE_READONLY = ' (readonly)';

  _STR_INS = 'Insert';
  _STR_OVW = 'Overwrite';
  _STR_NOED = 'No editing';

  // custom translation

  // options
  STR_OPT_KEYMAP = '%s maps to %s';

  // print progress
  STR_PP_PRINTING = 'Printing page %d of %d';
  STR_PP_PRINTTITLE = 'Tiny Hexer print job';

  // print
  STR_PR_NUMPG = 'Page %d of %d';
  STR_PR_INVMARGINS = 'Invalid page margins.';

  // main window
  STR_SAVECHANGES = 'Save changes to %s?';
  STR_MSG_CONFIRM_RELOAD =
    'Do you really want to lose all changes and reload %s?';
  STR_MSG_CLEAR_UNDO =
    'Do you really want to clear the undo buffer for the current file?';

  STR_WARNDISKWRITE =
    'Write the changes to %s of %s?'#13#10#13#10 +
    'This overwrites the data on the drive directly and cannot be undone. A wrong change can make the drive or its files unusable.';
  STR_DISK_SECTOR = 'sector %d';
  STR_DISK_SECTORS = 'sectors %d-%d';
  // a volume without a drive letter
  STR_VOLUME_NO_LETTER = 'a volume without a letter';
  STR_VOLUME_ASK =
    'These sectors belong to:'#13#10'%s'#13#10#13#10 +
    'Windows does not allow writing to them while the volume is mounted. Unmount it for the time of writing?'#13#10#13#10 +
    'That works only if no program has files open there. Windows mounts the volume again afterwards.';
  STR_VOLUME_MOUNTED =
    'Nothing was written. Windows does not allow writing to these sectors while this volume is mounted:'#13#10'%s';
  STR_VOLUME_LOCKED =
    'Nothing was written. This volume cannot be unmounted, probably because programs have files open there:'#13#10'%s'#13#10#13#10'%s';
  STR_ERR_DISK_WRITE_DENIED = 'Windows denied writing to the drive after %d of %d bytes.';
  STR_WARNDISKWRITE_YNC =
    'Write the changes to %s of %s before leaving them?'#13#10#13#10 +
    'This overwrites the data on the drive directly and cannot be undone. A wrong change can make the drive or its files unusable. With "No" the changes are lost.';
  STR_CAPTION = 'Tiny Hexer';
  STR_NOT_FOUND = 'Data not found.';
  STR_SEARCH_NO_SELECTION = 'Nothing is selected. Select the range to search, or search without "Only in selection".';
  STR_SEARCH_FROM_START = 'The search went on from the start.';
  STR_SEARCH_FROM_END = 'The search went on from the end.';
  STR_NUM_REPLACED = '%d replacement(s).';
  // the command palette
  STR_PALETTE_TAB = 'Window tab';
  STR_PALETTE_SETTINGS = 'Settings: ';
  STR_PALETTE_EDITOR = 'Editor settings: ';
  STR_UNTITLED = 'Untitled%d';
  STR_TAB_PIN = 'Pin tab';
  STR_TAB_UNPIN = 'Unpin tab';
  STR_TAB_CLOSE_MULTIPLE = 'Close multiple';
  STR_CHOOSECOMPAREEDIT = 'Select the editor window to compare to:';
  STR_CHOOSESYNCVIEW = 'Select the editor window to synchronize to:';
  STR_WARNSWAPODD = 'The amount of data to be converted is odd. Continue anyway?'#13#10#13#10'If you choose "Yes", some byte(s) will remain unconverted.';


  // status bar
  STR_SB_POS = 'Pos: %s';
  STR_SB_POS_VIR = 'Pos: %s (%s)';
  STR_SB_POS_ABS = 'Pos: %s [%s]';
  STR_SB_SEL = 'Sel: %s-%s (%s bytes)';

  STR_SB_SEL_EOF = 'EOF Sel: %s-%s (%s bytes)';
  STR_SB_POS_EOF = 'EOF Pos: %s';
  STR_SB_POS_ABS_EOF = 'EOF Pos: %s [%s]';
  STR_SB_SEL_ABS_EOF = 'EOF Sel: %s-%s [%s-%s] (%s bytes)';
  STR_FILECHANGED = '%s'#13#10'has been changed on disk.';
  STR_FILECHANGED_RELOAD = '%s'#13#10'has been changed on disk.'#13#10#13#10 +
    'Reload it? Yes: the data on disk are shown, the changes made here are lost.'#13#10 +
    'No: the data shown here stay; saving them overwrites the changed file.';
  STR_FILEDELETED = '%s'#13#10'is no longer on disk. Saving creates it again.';

  STR_SB_SEL_ABS = 'Sel: %s-%s [%s-%s] (%s bytes)';
  STR_SB_SEL_VIR = 'Sel: %s-%s (%s-%s) (%s bytes)';

  STR_SB_SIZE = 'Size: %s';
  STR_SB_SIZE_ABS = 'Size: %s (%s)';

  // menu
  STR_MENU_EDIT_UNDO = 'Undo: %s';


  // queries
  STR_QT_GOTO = 'Goto';
  STR_Q_GOTO = 'Enter new position (prefix by +/-/> for relative offset, prefix by ! for virtual address):';

  STR_QT_SYNC = 'Synchronize';
  STR_Q_SYNC = 'Enter synchronization offset:';

  STR_QT_GOTOSECTORPOS = 'Goto disk sector/position';
  STR_Q_GOTOSECTORPOS = 'Enter new sector/position (prefix by +/-/> for relative offset,'
    +
    ' prefix by ! for absolute byte position):';

  STR_QT_FAV = 'Add bookmark';
  STR_Q_FAV = 'Enter a name for the bookmark';

  STR_UNDO_REPLACE_ALL = 'Replace all';

  // the size does not match Bytes per unit
  STR_ERR_BPU_REPLACETEXT = 'Size of replacement data must be a multiple ' +
    'of bytes per unit';
  STR_ERR_REPLACE_PARAMS = 'EditReplaceBytes needs a position and the bytes as hex digits';
  STR_ERR_REPLACE_READONLY = 'The data cannot be changed, "No editing" is switched on';
  STR_ERR_REPLACE_RANGE = 'There are no %d bytes to replace at position %d';
  STR_ERR_SCRIPT_PARAM = 'Unknown command "%s"';
  STR_ERR_SCRIPT_CHARSET = 'Unknown character set "%s"';
  STR_ERR_UNKNOWN = 'Unknown error';
  STR_ERR_SCRIPT_ENABLED = 'Command "%s" is not available';
  STR_ERR_SCRIPT_CMD_WINDOW = 'Command "%s" is not available, its window is not open';
  STR_ERR_SCRIPT_TOOLWINDOW = 'There is no tool window "%s"';
  STR_ERR_SCRIPT_COLORS = 'This is no text with editor colors';
  STR_ERR_SCRIPT_LAYOUT = 'This is no arrangement of tool windows: "%s"';
  STR_CMD_NAME_TAKEN = 'the script name "%s" is already used';
  STR_ERR_ANSWER = 'Unknown answer "%s". Possible: %s';
  STR_ERR_SCRIPT_WINDOW = 'No child window named "%s" available';
  // a script started with /s that is not an own one (ConfirmExternalScript)
  STR_SCRIPT_WHY_INTERNET = 'it comes from the internet (the file carries the mark of the web)';
  STR_SCRIPT_WHY_OUTSIDE = 'it is not in the scripts folder %s';
  STR_SCRIPT_CONFIRM_RUN = 'Run the script "%s"?'#13#10#13#10'Tiny Hexer asks because %s. ' +
    'A script can change, overwrite and delete files like a program. Run it only if you trust its source.';
  STR_SCRIPT_NOT_RUN = 'The script "%s" was not run: %s. Without a user (/BATCH, AI tool) ' +
    'Tiny Hexer cannot ask; put the script into the scripts folder and remove the mark of the web.';
  STR_ERR_FILEPOSITION = 'The position %s is not in the file (%d bytes).';
  STR_ERR_FILEPART = 'The part from %s to %s is not in the file (%d bytes).';
  STR_ERR_FILENOTFOUND = 'Cannot open file "%s"';
  STR_ERR_DIRNOTFOUND = 'Directory "%s" not found';
  STR_ERR_OPENFILES =
    'The following files couldn''t be opened:'#13#10#13#10'%s';

  STR_MACRO_DISCARD = 'The recorded macro is not saved. Discard it? With "No", the recording goes on.';
  STR_ERR_REGEX_NO_CHAR = 'Regular expression: the character set "%1:s" does not have the character "%0:s"';
  STR_ERR_REGEX_SET_CHAR = 'Regular expression: the character "%s" cannot be in [...] in UTF-16';
  STR_ERR_REGEX_X_ESCAPE = 'Invalid regular expression \x escape value: %s';

  STR_ABOUT = 'Tiny Hexer %s'#13#10#13#10'%s'#13#10#13#10 +
    'Contact: tinyhexer@stephanys.de';
  STR_ABOUT_PACKAGE = 'Tiny Hexer %sp'#13#10#13#10'%s'#13#10#13#10 +
    'Contact: tinyhexer@stephanys.de';

  STR_UNDO_INSERTFILE = 'Insert file';

  STR_UT_UNKNOWN_PROP = 'Unknown editor property "%s"';
  STR_UT_BAD_PROP_VALUE = 'This is no value for the property "%s"';

  // structure viewer
  STR_SV_NOSVSCRIPT = '%s'#13#10'is not a structure viewer script.';
  STR_SV_NO_TYPE = 'No matching type';
  STR_SV_OTHER = 'Other';
  STR_SV_FROM_CURSOR = 'The structure was read from the cursor (0x%x).'#10'"Start at offset 0" reads from the beginning.';
  STR_SV_CHAIN = 'The structure viewer script'#13#10'%s'#13#10'has started itself, directly or by another one.';
  STR_SV_NOSVSCRIPT_MSG = '%s'#13#10'is not a structure viewer script.'#13#10'(%s)';

  // child
  STR_CH_CAP_DISK_1SECT = '>Drive %s, sector %d/%d';
  STR_CH_CAP_DISK_SECTS = '>Drive %s, sectors %d-%d/%d';
  STR_CH_CAP_MEM = '>Process %s (PID %d), base 0x%p';
  STR_CH_CAP_DISKIMG_1SECT = '>Image %s, sector %d/%d';
  STR_CH_CAP_DISKIMG_SECTS = '>Image %s, sectors %d-%d/%d';

  // file dialogs
  STR_OPENSAVE_ANY_FILTER = 'All files (*.*)|*.*';
  STR_SAVE_ANY_TITLE = 'Save as';
  STR_OPEN_ANY_TITLE = 'Open file';

  STR_SAVE_OUTPUT_FILTER =
    'Text files (*.txt)|*.txt|HTML files (*.html)|*.html|All files (*.*)|*.*';
  STR_SAVE_OUTPUT_TITLE = 'Save structure view';
  STR_SAVE_POSLIST_FILTER =
    'Position lists (*.thpl)|*.thpl|Text files (*.txt)|*.txt|HTML files (*.html)|*.html|All files (*.*)|*.*';
  STR_SAVE_POSLIST_TITLE = 'Save position list';
  STR_LOAD_POSLIST_FILTER =
    'Position lists (*.thpl)|*.thpl|All files (*.*)|*.*';
  STR_LOAD_POSLIST_TITLE = 'Load position list';

  STR_SAVE_COPY_TITLE = 'Save copy as';
  STR_COPY_NAME = '%s - copy%s';
  STR_SAVE_SELECTION_TITLE = 'Save selection';

  STR_OPEN_IMAGE_TITLE = 'Choose disk image/large file to be edited';

  STR_OPEN_INSERT_TITLE = 'Insert file';

  STR_OPEN_INSERTPARTIAL_TITLE = 'Insert partial file';
  STR_SAVE_PASTEOVERFILE_TITLE = 'Paste over file';

  STR_OPEN_COMPARE_TITLE = 'Compare to...';

  STR_OPEN_SCRIPT_FILTER = 'Scripts (*.ths)|*.ths|All files (*.*)|*.*';
  STR_OPEN_SCRIPT_TITLE = 'Open script';
  STR_SCRIPT_OWN_WINDOW = 'The script "%s" shows a window of its own and was not run. Switch it on in the settings, page "Scripts".';
  STR_SCRIPT_WINDOW_CLOSED = 'The script "%s" shows a window of its own and was not run. The user opens the window in the menu Tools.';
  STR_OPEN_SCRIPT_TITLE_STRUCT = 'Open structure script';
  STR_SAVE_SCRIPT_FILTER = 'Scripts (*.ths)|*.ths';
  STR_SAVE_SCRIPT_TITLE = 'Save script';
  STR_REC_REC = 'REC';
  STR_REC_PAUSE = 'PAUSE';

  STR_EXPR_POSITION = '%s (position %d of the expression)';
  STR_EXPR_UNEXPECTED = '%s expected, but %s found';
  STR_EXPR_END = 'the end';
  STR_EXPR_WANT_VALUE = 'Value';
  STR_EXPR_WANT_OPERATOR = 'Operator';
  STR_EXPR_WANT_NAME = 'Name';
  STR_EXPR_WANT_BINARY = 'Binary digit';
  STR_EXPR_NUMBER = '"%s" is not a valid number';
  STR_EXPR_NAME = '"%s" is not a valid name';
  STR_EXPR_UNCLOSED_TEXT = 'The text has no closing quote';
  STR_EXPR_UNCLOSED_PARENTHESIS = 'The parenthesis is not closed';
  STR_SAVE_TEXTBOX_TITLE = 'Save text';
  STR_OPENSAVE_TEXT_FILTER = 'Text files (*.txt)|*.txt|All files (*.*)|*.*';


  // value editor
  STR_VE_ERR_NAN = 'NAN';
  STR_VE_HINT_BITS = 'Byte %d, bit %d (%d)';

  STR_MSG_NO_DIFF = 'No differences found.';
  STR_MSG_NO_DIFF_BIGGER =
    'No differences found, but the file'#13#10'%s is larger than the data to compare.';
  STR_MSG_NO_DIFF_SMALLER =
    'No differences found, but the file'#13#10'%s is smaller than the data to compare.';
  STR_MSG_COMPARE_SMALLER = 'The file %s is smaller than the data to compare.';
  STR_MSG_COMPARE_BIGGER = 'The file %s is larger than the data to compare.';
  STR_MSG_NO_NEXT_DIFF = 'No more blocks of differences';
  STR_MSG_NO_PREV_DIFF = 'No previous block of differences';
  STR_MSG_ALREADY_OPEN =
    'File "%s" is already open. Open it again as unnamed file?';
  STR_MSG_NOTFOUNDNEXTSECTOR =
    'The data has not been found in the currently edited sector(s).'#13#10'Search the following sector(s)?';
  STR_MSG_NOTFOUNDPREVSECTOR =
    'The data has not been found in the currently edited sector(s).'#13#10'Search the preceding sector(s)?';
  STR_MSG_WHOLEDISK =
    'Search whole disk/partition?';

  STR_ERR_EDIT_NOEDITOR = 'No current editor';
  STR_ERR_EDIT_READONLY = 'The editor window is read-only';
  STR_ERR_SECTOR_SIZE = 'The number of sectors and the bytes per sector must be at least 1';
  STR_ERR_NO_SECTOR = 'There is no sector %d (the last one is %d)';
  STR_ERR_DISK_READONLY = 'The drive is in read-only view';
  STR_ERR_PROC_READONLY = 'The process memory is in read-only view';
  STR_ERR_BROWSERFILE = '::Browser files are writeonly and non-seekable';
  STR_ERR_READONLY = 'File is readonly';
  STR_ERR_FILE_SIZE = 'Invalid file size: %d';
  STR_ERR_INVALIDPROP = 'Unknown property "%s"';

  STR_UNDO_SCRIPT = 'Script execution';
  STR_FINDSLASHREPLACE = 'Find/Replace';
  STR_FINDCCBOX_USECURRENT = '(Current mode)';
  STR_ERR_INVALID_HEX = 'Invalid hexadecimal data (%s).';

  STR_INPUT = 'Input';
  STR_INPUT_NUMBER = 'Enter a number';

  // open process memory
  STR_OP_NODATA = 'No data could be read from the process.';
  STR_OP_NOT_FOUND_NEXT =
    'The data could not be found in the current memory block.'#13#10' Do you want to search the next block?';
  STR_OP_YESTOALL = 'Search in all following processes'#13#10'in the list? (if you choose "No",'#13#10+
                    'only all following memory blocks'#13#10'of the current process are searched)';

  // other strings
  STR_APPTITLE = 'tiny hexer';
  STR_FINDDLG_STORE = 'Find all and store in position list';

  // position list
  STR_POL_TITLE = 'Tiny Hexer position list';
  STR_POL_COUNT_M = '%d items';
  STR_POL_COUNT_S = '1 item';
  STR_POL_CONFIRMLOAD = 'Overwrite the existing list? (If you answer "No", the '
    +
    'positions in the file will be merged with the current positions.)';

  STR_POL_FINDSTOREOVERWRITE = 'Overwrite the existing list? (If you answer "No", the '
    +
    'positions found will be merged with the current positions.)';

  STR_POLT_SHIFT = 'Shift positions';
  STR_POL_NOFILE = 'No file is open.';
  STR_POL_OUTSIDE = 'Position not reachable.';
  STR_POL_SHIFT = 'Enter shift value (prefix by "-" for negative shift):';



  STR_EXPL_CONTEXT_MENU = 'Open with Tiny Hexer';
  STR_EXPL_SCRIPT_TYPE = 'Tiny Hexer Script';

  // utf-16 menu items

  STR_MNU_UTF16_LE_DIS = 'UTF-16 LE (not possible due to odd file size)';
  STR_MNU_UTF16_BE_DIS = 'UTF-16 BE (not possible due to odd file size)';

  STR_ODI_SIZE = '%s byte(s), %s sector(s)';
  STR_ODI_BYTE = '%s byte';
  STR_ODI_BYTES = '%s bytes';


const
  STR_GUID_MAINWND = 'TINY HEXER 428DA4B5-6779-4BD0-AE2E-A59A8599530B';
  STR_SB_MOD: array[Boolean] of Char = (' ', '*');
  STR_SB_RO: array[Boolean] of Char = (' ', 'R');
  STR_SB_FI: array[Boolean] of Char = (' ', 'F');

const
  STR_DEF_TB = 'acFileNew'#13#10 +
    'acFileOpen'#13#10 +
    'acFileSave'#13#10 +
    'acFilePrint'#13#10 +
    #13#10 +
    'acEditUndo'#13#10 +
    'acEditRedo'#13#10 +
    'acEditCut'#13#10 +
    'acEditCopy'#13#10 +
    'acEditPaste'#13#10 +
    'acEditFindReplace'#13#10 +
    'acEditFindNext'#13#10 +
    #13#10 +
    'acToolsEditorSettings'#13#10 +
    'acToolsStructureViewer'#13#10 +
    'acToolsValueEditor'#13#10 +
    'acToolsPosList';

  // ini
  STR_INI_BOOKMARKS = 'Bookmarks';
  STR_INI_EDITOR = 'Editor';
  STR_INI_VALEDIT = 'Value editor';
  STR_INI_STRUCTVW = 'Structure viewer';
  STR_INI_CALCULATOR = 'Calculator';
  STR_INI_POSLIST = 'Position list';
  STR_INI_SAVE = 'Save';
  STR_INI_LOAD = 'Load';
  STR_INI_DIR = 'Dir';
  STR_INI_KEYMAP = 'Keyboard mapping';
  STR_INI_TB = 'Tool bar';
  STR_INI_COUNT = 'Count';
  STR_INI_SHORTCUTS = 'Hotkeys';

  STR_CAT_STRUCT = 'Structure';

  STR_MUTEX_NAME = 'markus stephany tiny hexer 1.9'; // own instance, not the one of 1.8
  STR_IMGLISTRES = 'MAIN_IMAGE';

  STR_INSTANCE_MUTEX = STR_MUTEX_NAME+'_INSTANCE';
  STR_UM_CHECKINSTANCE = STR_MUTEX_NAME+'_CHECKINSTANCE';
  STR_UM_SETTINGSCHANGED = STR_MUTEX_NAME+'_SETTINGSCHANGED';

  // find/replace editor
  STR_INI_RF_REPLACE = 'Replace';
  STR_INI_RF_FIND = 'Find';

  // poslist
  STR_INI_POL_LASTFILE = 'Open file';

  // BASE64DECODE() of the scripts
  STR_VIEWROW_PART = 'VIEWROW: there is no part "%s"';
  STR_TEXTREPLACE_EMPTY = 'TEXTREPLACE(): the text to replace is empty';
  STR_BASE64_WRONG = 'Character %d is not valid Base64';


implementation

end.
