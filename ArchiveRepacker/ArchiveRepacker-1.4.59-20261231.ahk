#Requires AutoHotkey v2.0 64-bit
#SingleInstance Off
#NoTrayIcon   ; no tray icon: the script only works through its main window
;@Ahk2Exe-Base ..\v2\AutoHotkey64.exe   ; v2 Unicode 64-bit base, relative to Ahk2Exe's folder
;@Ahk2Exe-SetMainIcon ArchiveRepacker.ico
;  Embeds 7z.dll + 7z.exe (one pair, same folder): from the script folder, else from the installed 7-Zip
;  (64-bit Program Files); when neither has them, the AddResource lines become Nop.
;@Ahk2Exe-Obey U_7zSys, = StrReplace("%A_ProgramFiles%"`, " (x86)") "\7-Zip"
;@Ahk2Exe-Obey U_7zDir, = FileExist("%A_ScriptDir%\7z.dll") && FileExist("%A_ScriptDir%\7z.exe") ? "%A_ScriptDir%" : FileExist("%U_7zSys%\7z.dll") && FileExist("%U_7zSys%\7z.exe") ? "%U_7zSys%" : ""
;@Ahk2Exe-Obey U_7zAdd, = "%U_7zDir%" != "" ? "AddResource" : "Nop"
;@Ahk2Exe-%U_7zAdd% %U_7zDir%\7z.dll, SEVENZIP_DLL
;@Ahk2Exe-%U_7zAdd% %U_7zDir%\7z.exe, SEVENZIP_EXE
; =============================================================================
;  ArchiveRepacker — scans a folder tree for ZIP, RAR and 7z archives, finds
;  the ones protected by a password (and the password, from a list or from the
;  file name), shows how each one is compressed, and can:
;    A. set each archive's modified date to the newest item inside it;
;    B. recompress archives to 7z Ultra, or to 7z Fastest or Store, ZIP
;       Maximum, Fastest or Store (converting the other formats, removing the
;       password or applying a new one, optionally with encrypted names),
;       with an internal ___checksums file and an external checksum sidecar.
;  Based on the logic of locate_archives_with_password v25.
;  Since 1.3.0 it also sets the modified date of signed files and documents (modes 2 to 4 below).
;
;  Version 1.4.59 — 2026-12-31
;    1.4.59: the list shows only whole lines with groups too. The group titles
;           have the height of a line, and the list moves by itself, a moment
;           after the scrolling stops, the few pixels that put a whole line at
;           the top and at the bottom.
;    1.4.58: * Group titles tell how many files the group has and their size
;             (the sum of the "Size" column).
;           * The icon of the file type is shown beside each file name.
;           * The height of the list is always a whole number of lines, whatever
;             the size of the window, also with the horizontal scroll bar. With
;             groups, whose titles are taller, a line may still be cut.
;           * A click on a column title while the list was being grouped left
;             rows in the wrong group (only the grouping was wrong). Titles do
;             not answer during it now.
;           * After "Update hash…", "Add to list…" and "Remove from list…" the
;             list is arranged as part of the operation: the progress is shown
;             and the buttons wait for the end.
;    1.4.57: "Size", "Unpacked", "Ratio" and the difference columns are always
;           sorted by their exact values. While an operation was running
;           (scan, hash check...), a click on their titles sorted them by the
;           text shown, so 2 GiB came before 3 KiB.
;    1.4.56: * "Remove missing…" is now "Remove from list…" (Any file): it takes
;             every checked row out of its checksum files, missing or not, as
;             a link that is not followed. Only the lists change; no file is
;             touched. A new "Missing" button checks the missing ones.
;           * "Ignore file symlinks": symlinks to files are left out of the
;             list, also when a checksum file names them, so they do not get
;             into new checksum lists either.
;           * New column "Symlink", beside "Type": tells the file symlinks,
;             whatever "Follow file symlinks" says. Hidden when no row is one
;             and with "Ignore file symlinks" on.
;           * Modes 2 to 4: "Metadata date" (or "Document date") and its
;             difference are now after "Signature date" and "Δ signature".
;             These dates, and "Date source", are hidden when no row has them.
;           * "↔" button, right under the grid: fits all the columns again and
;             puts them back in their order.
;           * Hashes already checked are now kept by drive and file number
;             (NTFS File ID), not by path, whatever the folders scanned.
;             The hard links of a file are read once, also within a scan or
;             a "Verify hashes". As before, another size, modified date or
;             change time drops the hash, and nothing is saved.
;           * Some buttons under the grid have shorter texts, to fit in the
;             smallest window.
;           * The rows are painted again after the columns are placed: they
;             could stay out of line with the titles.
;    1.4.55: tells when there is a newer version. At start it reads one small
;           file of its public GitHub repository (__latest-version.txt, with
;           something like 1.4.55-20261230), without holding the window. When
;           that version is newer, the number in the status bar turns red.
;           The tooltip of the number gets a second line with the latest
;           version and its date. No connection, no answer or an answer that is
;           not a version: nothing changes and nothing is said. Only the
;           address of the file is asked for; nothing about the user or the
;           computer is added. Nothing is downloaded or installed.
;    1.4.54: one difference column per date, each right after its date, so that
;           the list can be sorted and grouped by any of them:
;           * "Δ newest" (Archives), "Δ metadata" (modes 2 and 3) or
;             "Δ document" (mode 4), and "Δ signature": that date minus the date
;             of the file, plus the time offset. They replace "Difference", which
;             spoke of one date only.
;           * A difference column with nothing to show is hidden, and comes
;             back when there is something. "Group by" follows.
;           * Archives: "Signature date" no longer has the difference in
;             brackets.
;           "Archive date" and "File date" are now "Date modified".
;    1.4.53: while the program is open, a scan does not read again a file whose
;           hash was already checked and that did not change: same place, size,
;           modified date and "change time" (kept by Windows; it also shows a
;           change made by a program that puts the old date back). The status bar
;           tells how many files were not read. A hash that does not match is
;           always read again. Nothing is saved: a program just opened reads
;           everything. "Verify hashes" always reads the checked files whole.
;    1.4.52: splitting a large checksum list by file size no longer seems to
;           hang: the text of a part was copied whole for every line put in it,
;           which took many minutes with tens of thousands of lines. The status
;           bar shows each step (it kept the last number of the reading of the
;           sizes), Join too, and Cancel works while the parts are written: none
;           of that list is left behind.
;           Fixed: a window that opened maximized could have its controls in
;           wrong places until it was restored and maximized again.
;    1.4.51: a second window opens a little below and to the right of the first
;           one, instead of covering it (not when maximized), as in TimestampSync.
;    1.4.50: the .exe has its properties filled in (Details tab): description
;           with the languages and the date and time of the version, product,
;           version, internal and original names, language. Its modified date is
;           the one of the .ahk it was compiled from. Nothing else changes.
;    1.4.49: scale of the interface, in the bottom strip (left of the path limit):
;           * System: the scale that Windows uses, as up to now.
;           * 100% (the default), 125%, 150% and Custom… (75 to 300%, asked in a
;             small window each time it is chosen; the list shows it with an
;             asterisk): the scale of Windows is ignored and the script scales
;             its texts, controls and windows itself. Message boxes, menus and
;             tooltips are drawn by Windows, at the scale of Windows.
;           * It changes at once, without closing the window, which grows or
;             shrinks with it. The smallest size of the window follows it too.
;           * A scale that does not fit on the screen: the largest one that does
;             is offered. When a saved scale does not fit at the start (another
;             screen), the largest one that does is used that time.
;    1.4.48: the lines of a text file named by a + follow the same syntax as the
;           filter box: *.zip, a\b.zip and docs\ count at any level below the
;           folder of the list (or below the scanned folder, when the list is
;           outside it), and a \ at the start ties them to that folder. Before,
;           *.zip was only that very folder. Lines with ..\ or a whole path, and
;           the names in checksum files, are still one place.
;    1.4.47: new filter syntax, in both boxes (saved filters are not converted;
;             "Inside archives" takes no lists and has its own "?" button):
;           * An item counts at any level unless it starts with \: docs\*.zip is
;             now the same as **\docs\*.zip (it was \docs\*.zip). The same goes
;             for folders such as a\b\.
;           * Character classes: [a-z0-9_], [^0-9] or [!0-9]. A real [ in a name
;             is written [[] (the right-click menus do it).
;           * # is one digit, the same as [0-9]. A real # is written [#]. So # no
;             longer starts a comment: only ; does.
;           * ^ at the start of an item is the same as !, and ^^ as !!.
;           * Counts right after a class, as in regular expressions: {4}, {1,3},
;             {2,}, {,3}; {0} = no character of the class at that point.
;           * + names a list (checksum file or text file): the files it lists are
;             included; !+ (or +!) excludes them. The lines of a text file are
;             patterns too, counted from its folder; the names in a checksum file
;             are always real names. The "+" button beside the box
;             picks the list. When a list does not exist, the scan asks: comment
;             the item out, ignore it this time or stop.
;           * What the program writes in the box has a space after the sign.
;           * "Confirm filters": after an edit, the next scan shows what each class
;             and # matches and asks whether that was meant; if not, it is turned
;             into the literal text, also inside the text files named by a + (the
;             file itself only when confirmed, and its old text stays beside it,
;             with its date after the extension). Only available while there is a [
;             or a #.
;           * The "?" button opens a window that can be resized and scrolled, in
;             Consolas with the titles in bold.
;    1.4.46: no more long stops with big checksum lists (seen by Rafael with a list
;           of 59,331 lines and 171 filter lines):
;           * Filters without wildcards are looked up in an index instead of being
;             tested one by one against every file. What they match is the same.
;           * After "Update hash…" and the like, each folder is listed once, not
;             once per file.
;           * The columns of a long grid are fitted without measuring every row
;             again and again.
;           * Lines are written in the grid in about half of the time: only the cells
;             with text or that changed, and a long grid is painted a few times a
;             second during the scan, not after every line.
;           * The status bar shows the progress while a list is read and compared
;             with the files, and in the steps after the reading (before, it kept
;             the last folder listed or the last file).
;           * The detailed log has a line for each step, with its time.
;    1.4.45: window rearranged:
;           * "Inside archives" is now in the Recompress block, at its right end:
;             it only counts when recompressing, and goes away with the block.
;           * "Detailed log" is in the bottom strip, left of the path limit.
;           * "Include online-only files (cloud)" replaces "Skip online-only
;             files", with the opposite meaning: checked reads (downloads) them.
;             The INI keeps the same value (SkipOnlineOnly), so what was chosen
;             before still counts.
;           * "Date offset" is called "Time offset", as in TimestampSync.
;           * The window can be as narrow as a screen of 1366x768.
;    1.4.44: several folders at once, as the destinations of TimestampSync:
;           * One folder per line. Enter (or "+") adds a line; the field and the
;             window grow with the lines, up to 10. Dropping several folders on
;             the window fills the field too.
;           * The folders are listed together and then read one at a time, in
;             the order typed. The progress of the taskbar button goes from 0 to
;             100 % in each folder, also when hashing, verifying and
;             recompressing; "[2/3]" in the status bar tells which one it is.
;           * With two or more folders the grid has the column "Scanned folder"
;             (also in "Group by"), and messages show whole paths.
;           * Filters with a path (\2024\) count from each of the folders.
;           * A folder inside another one of the list is scanned with it, once
;             (not when "Include subfolders" is off). A folder that does not
;             exist is reported at the end; the others are scanned.
;           * "One for all" checksum lists: one per scanned folder, or per drive.
;           * One set of folders is one entry of the path history ("▼" button).
;           Filter boxes in Consolas 8, so that the ! is easy to see.
;    1.4.43: Filters (both boxes): | separates items in one line, each with its
;           own ! or !!, and # or ; makes a comment of the rest of the line. The
;           text comes back as it was typed. The hyphen filters saved by older
;           versions are not converted (1.4.42 did it): they are plain names.
;    1.4.42: Filters (both boxes): only ! excludes and only !! means "checksum
;           file not read". A line that starts with a hyphen is an ordinary
;           name now. The filters saved by older versions are converted once,
;           when the INI is read (-x becomes !x, --x becomes !!x). "Do not read
;           checksum file" (right-click) and the default filters use ! too.
;    1.4.41: "Any file" mode, "Date checksum file…" opens a menu:
;           * Date of the checked file: what the button did.
;           * Newest date among the files of each list…: modified = the newest
;             modified date of the files the list names; created = the date they
;             share, else the one of the folder (as in a new list). A window
;             shows the dates and, before anything is changed, the files left
;             out of the count and why (missing, link options, filters).
;    1.4.40: shorter names for the lists split by file size, with the order and a
;           tilde between the limits: list.1_~1M.sha256 (up to 1M),
;           list.2_1M~16M.sha256, list.5_1G~.sha256 (over 1G) and
;           list.6_~unknown.sha256 (size not known).
;           The limits follow the size units of the footer, and the names keep only
;           the letter: uppercase in binary units (1M = 1,048,576 bytes), lowercase
;           in SI (1m = 1,000,000). The parts made by 1.4.39 can still be joined.
;    1.4.39: "Any file" mode, "Split / join list…" (it was "Split list") opens a
;           menu:
;           * Sidecar for each checked file: what "Split list" did.
;           * Split by file size…: breaks a checksum list into several, one per
;             range of file size, with the limits typed there (1m 16m 128m 1g).
;             The range goes before the extension: list.size1-up-to-1MiB.sha256.
;             Files whose size cannot be known (missing) go to size-unknown.
;             Nothing is hashed; the lines and the dates of the list stay.
;           * Join lists split by size…: one list again. The full list, when it
;             still exists, joins too (it stays beside it as a backup when it
;             changes). Equal lines enter once; different hashes for one file
;             stop the join and are listed.
;           In both, the previous files are kept or go to the Recycle Bin, only
;           after the new ones were written and read back.
;           Filters: a line starting with !! or -- names checksum files that are
;           not read: what they list is ignored, but they are still checked when
;           another list names them. With one ! or -, neither. The context menu
;           of a row adds that line, with the whole path from the scanned
;           folder, for one of its checksum files ("Do not read checksum file").
;           "Filters: include / exclude" write that whole path too.
;           A name that starts with a hyphen is now excluded with
;           -**\-name (as those menus already wrote it).
;    1.4.38: new field "Date offset", above the list, in the modes that set dates
;           (1 to 4). The offset is added to the date that the script gives to
;           the files ("Set date…", "Set signature date", and "Newest item" of
;           the recompression), and the comparison counts it too: "Difference",
;           the OK status and "Hide already OK" expect date + offset.
;           * Hours, h:m or h:m:s, after an optional number of days: "3",
;             "-3:30", "3:30:15", "2d", "2d 3:30:15". The d is optional when
;             something follows it ("1 -3"). An empty place is 0 ("3::15",
;             ":20"). A sign holds until the next one, also before a zero:
;             "+1d -3:+20:15", "-0:20". The "?" button explains it.
;           * The date columns keep showing the real dates, without the offset;
;             so does the ___checksums file inside a recompressed archive.
;           * The tooltip of the field says the offset in full. Text that is not
;             an offset turns red, and the buttons that set dates wait for it to
;             be fixed. The offset is not kept when the script closes.
;    1.4.37: the MD5 that Google Drive has for each file is now shown and used:
;           * New column "Cloud MD5", in every mode, while "Use cloud MD5" is on.
;             Nothing is downloaded. Empty for files that Drive has no MD5 for
;             (Google Docs, changes not uploaded yet) and outside Drive. "Copy
;             cloud MD5" in the menu of the row.
;           * New column "Content" beside it: files of the cloud whose content is
;             already on this PC (nothing to download to read them) and files
;             that are only in the cloud. "Group by" takes it too.
;           * "Checksum sidecar…" asks where the hashes come from when checked
;             files have an MD5 in the cloud: that MD5, or the content of the
;             files (it tells how much would be downloaded), or both: the
;             files on this PC are read, the others use that MD5. With another
;             algorithm chosen it offers the MD5 instead. "Update hash…" and "Add
;             to list…" ask the same for MD5 lines.
;           * Files without an MD5 in the cloud are left out of what is made
;             from it, and listed at the end; they are never read instead.
;    1.4.36: scan options in columns: "Skip online-only files" with "Use cloud
;           MD5" under it, then the three link options, moved up and a little to
;           the right. On wide windows the two "List..." options of the "Any
;           file" mode are a column at their left. The kind of the drive
;           and the button that measures it again are side by side, in the
;           colour of the reading under them. No more arrows beside the "up
;           to" size of the parallel jobs, of the scan and of the recompression.
;    1.4.35: Google Drive for desktop (streamed files):
;           * "Skip online-only files (cloud)" now recognizes its files. Drive
;             sets none of the attributes that OneDrive and Dropbox use; it
;             answers in a hidden stream of each file, user.drive.available_offline
;             ("1" = the content is on this PC, "0" = only in the cloud). Its
;             archives are therefore no longer read while the option is on;
;             untick it to inspect them as before.
;           * New option beside it, in every mode, off by default: "Use cloud
;             MD5 (Google Drive)". When checksum files are checked, the MD5 of an
;             online-only file is compared with the one that Drive already has:
;             nothing is downloaded, also with the "Skip..." option on. The status
;             and the checksum column say "cloud": it proves the copy in the
;             cloud. Files already on this PC are read as usual, and so are
;             other algorithms (a download, so only with "Skip..." off). Files with
;             changes not yet uploaded are never checked this way. Online-only
;             checksum files of Drive (up to 4 MiB) are read with this option on.
;           * The drive speed test no longer runs on Google Drive: it would
;             download parts of the files. The drive kind says "Cloud".
;    1.4.34: new scan option in every mode, "Ignore links outside the base path",
;           under the two "Follow..." options, off by default: symlinks and
;           junctions that lead out of the scanned folder are left alone, also
;           with the "Follow..." options on; the status bar counts them. Links
;           to places inside the scanned folder work as before. A broken link
;           is judged by the place written in it.
;           "Any file" mode: a file named in a checksum file that is such a
;           link, or that is behind a linked folder of that kind, keeps its row
;           with the status "Ignored: link outside the base path": not hashed,
;           not an error, and not "missing" when it does not exist.
;    1.4.33: the scan reads the content of several files at a time:
;           * "Jobs" list under the size range, in every mode: files hashed
;             ("Check external checksum files") and archives tested ("Test
;             integrity", with 7z.exe) at the same time. "Verify hashes" uses
;             it too. "Auto" = several on an SSD, 1 on anything else.
;           * "up to" (100 MB by default; empty = no limit): larger files are
;             read one at a time, after the smaller ones end.
;           * Beside it, what the drive of the folder looks like: SSD, HD,
;             network, or not detected ("SSD or HD?"). Under it, its access time
;             and speed: choosing a folder of another drive starts a read test
;             (8 s at most; as administrator on the volume itself, else on
;             existing files). When Windows does not tell the kind, the access
;             time does: "SSD?", "HD?". Only a suggestion. The reading is
;             kept in the INI per drive (volume, serial number, size) and the
;             drive is not tested again: green = measured now, brownish red =
;             remembered (the tooltip has the date). The button beside it, in
;             the same colour, measures again: check mark = just measured,
;             loop arrow = remembered.
;           * "Order" list: content is read from the smallest file up (default),
;             from the largest down, or in natural order (folder by folder,
;             name by name). The list goes back to its usual order at the end.
;           * Progress on the taskbar button, by the bytes to read and not by
;             the number of files; also when recompressing and hashing. The
;             status bar shows the speed, and the end of the scan the time.
;           * Long lists: the grid is no longer measured again every 25 rows
;             nor searched from the top to update a row.
;    1.4.32: fixed: with "Follow file symlinks" on, the "Any file" scan stopped
;           with "Invalid index" when a listed link was broken and there was
;           any other scan error (e.g. a second broken link). Bug of 1.4.31.
;    1.4.31: fixed, "Any file" mode: file symlinks named in a checksum file got
;           "unreadable file or unknown algorithm" and "0 B" when their target
;           no longer exists, and were hashed even with "Follow file symlinks"
;           off. Now the status says what they are: "Broken link: target
;           missing" (in red) or, with the option off, "Link not followed",
;           which also tells when the target is missing. "Verify hashes" and
;           "Update hash…" follow the same option. "Remove missing…" leaves
;           the links alone: they still exist.
;    1.4.30: the 7z.dll / 7z.exe line left the scan options. The bottom-left
;           corner now shows "7-Zip bins:", the version in use and the folder
;           where both were found (each one apart when they differ).
;    1.4.29: fixed: run from the .ahk, the main window showed AutoHotkey's
;           green "H" instead of the icon of the script. Fixed: the 7z.dll and
;           7z.exe line was cut at a space of the path. A folder that both
;           share is now shown once, and a path too long for the line loses
;           its middle ("…\7z.exe"), never the file name.
;    1.4.28: the buttons under the grid are now as wide as their text in the
;           current language (fLayoutGridButtons), in every mode; "Add to
;           list…" and "Remove missing…" joined them. The mode buttons share
;           their row by the same rule ("Compactados *" was cut in two lines).
;           Fixed: the date in the version tooltip (still 2026-12-24).
;    1.4.27: fixed: in windows wider than the minimum, "Add to list…" covered
;           "Follow file symlinks". It and "Remove missing…" now move with the
;           size range above them.
;    1.4.26: "Any file" mode: new "Update hash…" button. It hashes the checked
;           files again, shows the old and the new hash of the lines that
;           differ and, once confirmed, writes the new ones in their checksum
;           files (lists and sidecars). The other lines are not touched. The
;           old checksum file stays beside it with the date and time of its last
;           change after the extension (list.sha256.20261225-143012), so no
;           scan reads it as a checksum file.
;           * "Add to list…": hashes the checked files without checksum and
;             adds them to an existing list of their folder or of a folder
;             above it (inside the scanned folder); with several, one is
;             picked. The new lines copy the style of the list.
;           * "Remove missing…": takes the lines of the checked files that no
;             longer exist out of the checksum files. Same backup in both.
;           * "List checksums without related file" (on by default): shows the
;             missing files; replaces "Hide invalid" in this mode.
;           Fixed: a line rewritten in a list with uppercase hashes got its
;           hash in lowercase.
;    1.4.25: "Skip online-only files" and the two "Follow..." options are now one
;           column, further left, apart from the size range.
;    1.4.24: two new scan options in every mode, under "Skip online-only files",
;           both off by default (same names as in TimestampSync):
;           * "Follow folder symlinks/junctions": enters the linked folders.
;             Linked folders are entered last, and each real folder only once,
;             so loops end and nothing is listed twice; the status bar counts
;             the links left out for that reason. Rows show the path through
;             the link, and the filters work on that path. The files are the
;             real ones: dates, recompression, Recycle Bin and hard links act
;             on them, on the drive where they really are.
;           * "Follow file symlinks": lists them with the size and content of
;             the target. As in TimestampSync, dates are read and changed on
;             the link itself. Recompressing one puts the new archive in the
;             place of the link; the target file is never touched.
;             When the link and its target are both checked, only the target
;             is recompressed (the link keeps pointing to the old name).
;           A link whose target cannot be reached is reported after the scan.
;           An online-only target counts as online-only.
;    1.4.23: "Group by" always offers the columns the grid shows.
;           * Its list comes from the same place as the grid's columns
;             (faVisibleColumns), in the same order, in every mode; only the
;             path is left out (each file would be a group). New there: sizes,
;             ratio, all dates, "Difference", inner files and folders, and the
;             signature columns while the list has self-extracting files.
;           * Values that hardly repeat are grouped by range, in order: dates
;             by day, sizes (powers of 10 from 1 MiB/MB up to 10 GiB/GB), ratio by tens,
;             difference (1m, 1h, 1d, 30d, 365d; + or -).
;           * The chosen column is kept when the columns change, and the
;             groups are updated after dates are set, passwords retested,
;             hashes verified and archives recompressed.
;           "Difference" is empty when the dates are equal (it showed "0s").
;           Sorted by it, those rows come after the real differences, and the
;           ones without a date to compare with come last.
;    1.4.22: signature date of self-extracting archives (Archives mode).
;           * New columns "Signature date" and "Date source", right of
;             "Difference", shown only when the list has self-extracting files.
;             Same reading and same rules as in modes 2 to 4 (oldest timestamp,
;             else the signer's signing time); "Signed, no date" when the
;             signature carries no date, empty when there is no signature.
;           * New button "Set signature date", beside "Set date to newest item"
;             (which stays as it was): the checked files that have a signature
;             date get it, the others are skipped.
;           * "Hide already OK" also hides the ones that already have it.
;           Modes 2 to 4: "Difference" now compares the file's date with the
;           signature date; without one, with the metadata or document date;
;           empty without either. It moved to the right of "Signature date",
;           which no longer repeats the difference in brackets. In the Archives
;           mode it still refers to the newest item.
;    1.4.21: self-extracting archives (SFX) in the Archives mode.
;           * Every .exe that passes the filters is checked by content (its
;             headers and a small part of what follows them): only those that
;             carry a 7z, RAR or ZIP archive are listed, as "7Z SFX", "RAR5
;             SFX"… Other programs, installers of other kinds (NSIS, Inno…),
;             Java and Python launchers are left out. An .exe that exists only
;             in the cloud is not listed while "Skip online-only files" is on.
;             Volume sets that start with an .exe (name.part1.exe + .part2.rar…,
;             name.exe + .r00…) are one row, as the other sets.
;           * Main use: "Set date to newest item". It only changes the file's
;             date; the content (and a digital signature) stays as it was.
;           * They are never "Candidates". Recompressing one asks first: the
;             result is a plain 7z or ZIP, without the self-extracting program
;             and its settings (title, folder, command to run afterwards). The
;             checksum files keep the reference to the original .exe, as for
;             any other archive.
;           Output list: new "7z Fastest" and "ZIP Fastest" (-mx=1). With them
;           chosen, only archives of another format or without compression are
;           candidates. The choice is now kept as OutputFormat in the INI (an
;           older OutputProfile is converted).
;           New column "Difference", right of "Newest item" (metadata or
;           document date in modes 2 to 4), instead of the text in brackets
;           after that date; it sorts by the real difference, rows without one
;           always last.
;           The help of the Archives mode lists the extensions, like the others.
;    1.4.20: new last mode "Any file", with the functions of ChecksumSidecars:
;           lists every file named by a checksum file under the folder,
;           whatever its extension, and checks its hashes.
;           * Rows come from the checksum files (sidecars and lists; lists may
;             name files of other folders). "Checksum file" shows where each
;             hash is; "Check external checksum files" hashes during the scan,
;             "Verify hashes" only the checked rows, at any time.
;           * A named file that does not exist is listed in red ("Hide invalid"
;             hides it), except the original of a recompressed archive, which
;             is normally gone (only if the comment at the top of the checksum
;             file names it).
;           * "Date checksum file": the one checked file gives its creation and
;             modified dates to the checksum files that name it, e.g. to choose
;             the reference of a list (right-click: one checksum file only).
;             Sidecars of one file are still dated by the scan.
;           * "Split list": writes a sidecar beside each checked file with the
;             hash its list already has, without hashing again. The list and
;             the existing sidecars are not changed.
;           * "List files without checksum" (off by default) adds the other
;             files, e.g. to make their sidecars.
;           * Filters match the file or its checksum file.
;           * Making a sidecar for a file whose listed hash (same algorithm)
;             does not match is refused.
;           Passwords, options for the inside of archives, recompression and
;           "Set date" are off in this mode.
;           Every mode: "Skip online-only files (cloud)", on by default: files
;           that exist only in the cloud (OneDrive, Dropbox, Google Drive) are
;           listed but not read; unchecked, they are read, which downloads
;           them. Cloud folders and files that Windows reports as reparse
;           points are now scanned too (links are still not followed).
;           Every mode: right-click a row, "Filters: include / exclude", to add its
;           name, extension or folder to the filters box; rows the filters no
;           longer allow leave the list at once.
;           Folder field: now a list with the last folders scanned, newest
;           first. Shift+Delete (or Ctrl+Delete) with the list open removes
;           the highlighted path. "Last N paths" in the bottom strip sets how
;           many are kept (0 to 100, default 10). Typing still suggests the
;           folders of the disk.
;           Fixed: the single sidecar of a volume set (name.7z.000.sha256,
;           name.rar.sha256) lost the "\" before its name since 1.4.11 and
;           went to the parent folder, as "<folder>name.7z.000.sha256".
;           Window title without the description.
;    1.4.19: "Output" list in the recompress block (kept in the INI,
;           OutputProfile): 7z Ultra (default, as always), 7z Store (no
;           compression), ZIP Maximum (Deflate, readable by any program) and
;           ZIP Store. "Candidate" follows the chosen output: archives that
;           are not already like that. A ZIP password uses AES-256; "Encrypt
;           names" is off for ZIP (the format cannot do it).
;           Recompressing also keeps a reference to the original archive (as it
;           was downloaded) in the checksum files it writes:
;           * first line, a comment, in the internal ___checksums file and in
;             the external sidecar: original name, size in bytes, password
;             (when it had one, in plain text), MD5, SHA-1 and the hash of the
;             chosen algorithm. One single line starting
;             with "; " because 7-Zip opens a checksum file with that comment
;             only on the first line;
;           * in the external sidecar the original is also a normal entry
;             (hash + original name), after the new archive's, so any checksum
;             program recognizes it when it is downloaded again to the same
;             folder. Not written when the original had the new archive's own
;             name (7z -> 7z): the comment has it.
;           A volume set gets one reference per part. References the archive
;           already had (internal file, or its own sidecar when its hash
;           matches) are copied to the new files, after the newest one.
;           Scan (Archives mode): an archive with the size and SHA-1 of a
;           recorded original gets the status "Already recompressed: <archive>"
;           and is not a candidate; nothing is deleted. References are read from
;           the checksum files of the folders searched and, with "Check internal
;           ___checksums file", from inside the archives. The original's entry
;           never counts as an external checksum of a file, and is never
;           rewritten by a rename or another recompression.
;    1.4.18: the window repaints itself (frame and every control) a moment
;           after each resize, maximize or restore, and once after it first
;           shows: buttons and labels no longer keep leftover fragments of
;           what was there before (seen mostly over Remote Desktop). Only
;           this window is repainted, never the whole screen.
;    1.4.17: fix: names with emoji (or any character outside the basic plane,
;           stored as a surrogate pair) were counted as "invalid Unicode".
;           The second half of a valid pair is no longer flagged.
;    1.4.16: three additions.
;           * "Inside archives" box (left of the filters box, Archives mode):
;             rules for the files and folders INSIDE each archive, applied
;             when recompressing. Same syntax as the filters box (plain line
;             = keep only what matches, - or ! = leave out, exclusions win,
;             trailing \ = folder, \ at the start = from the archive's root,
;             * ? **); paths are relative to the archive's root. Right after
;             extraction the files that do not pass are deleted (and folders
;             a folder rule leaves out, or that end up empty); the ___checksums
;             file is generated again, the new archive's "newest item" date
;             only counts what was kept, and the listing check no longer
;             expects the left-out items. The original (Recycle Bin or
;             \ArchiveRepackerTrash) gets a companion text file
;             "<original name>.left-out.txt" listing what was left out (not
;             written with "Delete permanently"). An archive the rules would
;             empty is not recompressed. Kept in the INI (InnerRules).
;           * Folder picker ("…"): starts with the folder of the field selected
;             and scrolled into view, NOT expanded; when that folder no longer
;             exists, its nearest existing parent; "This PC" expanded only
;             when the field is empty (or not even the drive exists). Cause of
;             "opens at the Desktop" (seen with Downloads): the picker did
;             select the folder, but since Windows 7 it does not scroll the
;             selection into view, so the tree showed its top (Desktop). Not
;             related to Downloads being a special folder.
;           * "Checksum sidecar…" with two or more rows checked asks, after the
;             algorithm, how to group them (remembered, SidecarGrouping):
;             one per file (as before); one for all, paths relative to the
;             scanned folder, saved there; one for all, paths relative to the
;             deepest folder common to the files, saved there; one per folder,
;             saved inside each folder with bare names. Grouped files are
;             named after the folder they are saved in (<folder>.<ext>; a
;             drive root takes the volume label or the letter), paths with
;             "/" as in ___checksums. Dates of a grouped file: modified = the
;             newest modified date of its files; created = the creation date
;             all its files share (to the second), else the folder's own
;             creation date. An existing file of that name is kept as it is.
;  Version 1.4.15 — 2026-12-09
;    1.4.15: fixes the script closing silently during the scan on some
;           .tar.bz2 (and .tar.xz) files, e.g. a 207 MB VirtualBox source
;           tarball: 7z.dll decodes bzip2/xz in worker threads even with
;           "mt" = 1, and those threads called the script's stream callbacks
;           (fatal for AutoHotkey). Archives that open as bzip2 or xz are now
;           inspected through 7z.exe; the tar inside is listed by piping
;           "7z x -so" into "7z l -ttar -si" (nothing written to disk).
;  Version 1.4.14 — 2026-12-09
;    1.4.14: fixes "Parameter #2 of InStr is invalid" on every archive during
;           the scan (1.4.12/1.4.13: the folder count searched for an empty
;           separator instead of "\").
;  Version 1.4.13 — 2026-12-09
;    1.4.13: the window opens as it was last closed: maximized or not, and
;           its last normal size and position (INI: WindowMaximized,
;           WindowRect). A saved place no longer visible (monitor removed,
;           resolution changed) falls back to the default size, centered.
;  Version 1.4.12 — 2026-12-09
;    1.4.12: recompress no longer stops an archive whose internal
;           ___checksums file does not match its content (files missing,
;           extra or with another hash, e.g. after editing the archive by
;           hand: a renamed folder, a deleted README). It warns instead: once
;           before the run for the archives the scan already found wrong
;           (Yes = go on, No = skip them, Cancel), and in the row status, the
;           log and a list at the end for the ones found while extracting.
;           The ___checksums file of the new archive is then generated again
;           from its real content (with the old file's algorithm when
;           "Internal ___checksums file" is off).
;           New grid columns "Files" and "Folders" (Archives mode, right
;           after "Unpacked"): what each archive holds inside. Folders count
;           the stored folder entries and the folders implied by the paths;
;           files include a root ___checksums file.
;  Version 1.4.11 — 2026-12-08
;    1.4.11: a password found in a file name is no longer added to the
;           password box when the built-in presumed list already holds it
;           (it is tried anyway; the source column says "File name").
;           Rename: F2 or "Rename…" in the grid's context menu renames the one
;           selected file (hidden with several rows selected). A volume set is
;           renamed as a whole: the name typed for the first volume keeps its
;           ending (.7z.001, .part1.rar…), every part, its sidecars, the set
;           sidecar and the joined name.7z sidecar follow (parts go back if one
;           fails; hard links of parts are not renamed). Its single-file sidecars are renamed along and every
;           checksum file of the folder that names it is rewritten with the new
;           name (hash and dates kept). When the file has other hard links
;           (same name or not), it asks whether they get the new name too.
;           Tar: .tar, .tar.gz/.tgz, .tar.bz2/.tbz2/.tbz and .tar.xz/.txz are read
;           in Archives mode (also as an extra extension, e.g. .vbox-extpack)
;           only to set the date from the newest item: the entries of a
;           compressed tar are read while decompressing (nothing written to
;           disk). Never recompressed, like ISO/IMG/CAB.
;           "Checksum sidecar…" on a volume set makes ONE sidecar listing every
;           part: name.7z.001… -> name.7z.000.<ext>, name.part1.rar… ->
;           name.rar.<ext> (old .rar/.r00 and .zip/.z01 sets: name.rar.<ext>,
;           name.zip.<ext>); dated like the first part. For a split 7z the
;           first line is the hash of the whole name.7z (the parts joined, as
;           if never split), then one line per part, so the same file serves
;           the split and the joined archive.
;           External checksums of volume sets: only explicit sidecars count
;           (each part's own, name.7z.000/name.rar, or the joined name.7z; no
;           other list of the folder) and, with "verify" on, every part found
;           is checked; the column shows how many parts are covered
;           ("SHA-256 (list) 3/3 parts ✓", worst result of the parts). When
;           every part has its own sidecar of an algorithm and all check OK,
;           the scan joins them into the set sidecar and takes the single ones
;           away as "Original:" says.
;    1.4.10: the "Checksum sidecar…" button also gives the other hard links of
;           each file a sidecar (same hash, naming the link's own file name,
;           same creation and modified dates); a link that already has one of
;           that algorithm keeps it, its dates aligned.
;    1.4.9: hard links in the scan: when a file with a single-file sidecar has
;           other hard links, the sidecars next to those links also get the
;           file's creation and modified dates, and a link without a sidecar
;           of that algorithm gets one (a copy naming the link's own file
;           name, same dates). A sidecar that failed the external check is
;           not copied. The status bar counts the created sidecars.
;    1.4.8: always compiled on the AutoHotkey v2 Unicode 64-bit base:
;           ;@Ahk2Exe-Base ..\v2\AutoHotkey64.exe (path relative to Ahk2Exe's
;           own folder, i.e. <AutoHotkey>\Compiler\). The compiler's saved
;           default base can stay on a v1 base for v1 scripts; no need to
;           change it in the Ahk2Exe window before compiling this one.
;    1.4.7: the scan gives every single-file checksum sidecar it finds
;           (<file>.<algorithm>) the creation and modified dates of its file,
;           without asking; the status bar counts them. Recompressing with
;           "all links follow" asks first, when the other hard links have old
;           sidecars of their own, whether to remove them (the same way as the
;           original); they would no longer match the new archive.
;    1.4.6: when the other hard links of a recompressed archive follow the
;           new one ("all links follow"), each of them also gets a copy of the
;           new external sidecar, naming that link's own file name, with the
;           same creation and modified dates. An existing file is never
;           overwritten (a note in the log says so).
;    1.4.5: recompressing keeps the original archive's creation date on the
;           new archive and gives the same creation date to its external
;           sidecar (both already shared the modified date). The "Checksum
;           sidecar…" button also copies each file's creation date to its
;           sidecar.
;    1.4.4: size units (binary KiB/MiB or SI kB/MB) and number format
;           (1.234,56 or 1,234.56) can be chosen in two lists in the bottom
;           strip, left of the language list, as in TimestampSync and
;           ChecksumSidecars; both are remembered (SizeUnits, NumberFormat).
;           "Restart as administrator" sits before them when shown.
;           Sizes typed in the size fields follow the chosen units.
;    1.4.3: the 1.4.2 folder walk limit understands "**": in
;           "/_2026*/**/*filecr*" the folders before "**" still have to agree
;           with the rule and everything below them is entered (1.4.2 walked the
;           whole tree for any rule with "**"). Same rule meaning as
;           TimestampSync and ChecksumSidecars: "*" never crosses a "\", so
;           "/_2026*/*filecr*" only takes files directly inside the _2026*
;           folders; "**" reaches their subfolders. The filters help says so.
;    1.4.2: include rules anchored at the searched folder (starting with \ or /,
;           e.g. "/_2026*/") now also limit the folder walk: a folder is entered
;           only when it can still lead to a match (its path agrees with the
;           start of every anchored include), so other top-level folders are
;           no longer searched for "_2026*" deeper inside. Only when every
;           include is anchored and has no "**"; otherwise every folder is
;           walked as before (a name rule can match at any level).
;    1.4.1: the virtual disk's host folder (\ArchiveRepacker-vhd at the root of
;           the archive's drive) was left behind, empty, after recompressing:
;           only the one in %TEMP% was removed. Removing a virtual disk now
;           also removes its host folder when it is empty, and retries deleting
;           the .vhdx for a few seconds (Windows may still hold it just after
;           the detach).
;    1.4.0: * Archives mode also lists IMG disc images (Office ISOs come as .img;
;             opened as UDF, ISO 9660 or FAT) and CAB files. Like ISO they only
;             get dates: anything opened as a disc image or a CAB is never
;             recompressed (Recompress asks to skip or uncheck them).
;           * "Checksum sidecar…" under the grid, in every mode: makes a
;             sidecar (file.ext.sha256 etc., algorithm picked in a menu, the
;             last one remembered) for each checked file, without recompressing;
;             sidecars that already exist are kept. "Check external checksum
;             files" was already available in every mode.
;           * Extra extensions (Archives and Microsoft modes only): the small
;             "+" next to "?" opens a box for more extensions, saved in the INI.
;             They are read only as formats the mode already handles, chosen by
;             content: in Archives through the 7z/ZIP/RAR/disc image/CAB
;             handlers (anything else is "not an archive"), in the Microsoft
;             mode as PE, Windows Installer, CAB, MSIX/AppX, catalog or a
;             script signature block. A mode with extras shows "*" on its
;             button; hovering it shows them, and "?" lists them.
;    1.3.9: large PDFs: the document date is also read through the trailer.
;           Only the first 4 MB and last 20 MB are scanned, and in big
;           documents (Microsoft Learn exports: 20 000+ pages) the cross-
;           reference table alone fills the last 20 MB, so the Info dictionary
;           (CreationDate / ModDate) sat in the middle, unread. Now the script
;           follows startxref -> trailer /Info N G R -> the xref entry of
;           object N -> the object itself, and reads its dates. Works with
;           classic xref tables (PDF 1.4 and most others); PDFs whose xref is a
;           compressed stream (PDF 1.5+) still rely on the scanned parts.
;    1.3.8: the time zone window gives a plain-language hint and starts on the
;           matching button: metadata seemingly written in UTC (As UTC), in
;           this computer's zone (As stored) or in another zone (Probable
;           zone), when the corrected date is within 2 minutes of the signature;
;           otherwise it says there is no clear zone (As stored preselected).
;    1.3.7: the time zone question of "Set metadata date" is asked item by item,
;           in a small window that shows the signature date (timestamp or
;           signing time) next to the metadata date read as stored and as UTC.
;           When the package is signed it also works out the probable zone of
;           the machine that built it (metadata minus signature, in 15-minute
;           steps, at most ±14 h) and offers that corrected date, with its gap
;           to the signature in seconds. Buttons: as stored, as UTC, probable
;           zone, skip, stop; "same choice for the remaining items" applies it
;           to the rest (probable zone asks again for items it cannot work out).
;    1.3.6: the metadata date of packages (MSIX/AppX, CAB/MSU, APK/AAB) comes
;           from the ZIP/CAB item dates, which keep only the clock of the
;           machine that built the package, with no time zone (a Microsoft
;           package built in Redmond is 8 hours off UTC, one built on a UTC
;           server 3 hours off Brasília). "Set metadata date" now asks once per
;           use, showing the first such item both ways: apply as stored (the
;           clock read as this computer's local time) or as UTC (converted to
;           local). The source column says "no time zone". Signature dates are
;           always UTC by the standard and need no question.
;    1.3.5: ISO images in the Archives mode. They are listed and tested like the
;           other archives (opened with 7-Zip's UDF handler, then ISO 9660), so
;           "Set date" can give them the date of the newest item inside, with
;           or without folders. They are never recompressed and are not
;           candidates. Recompress with ISO images checked asks first: skip
;           them and recompress the rest, uncheck them, or cancel.
;    1.3.4: grid toolbars regrouped by purpose.
;           * Above the grid (how the list is shown): Group by, Hide invalid,
;             Hide already OK, Export list.
;           * Under the grid (what gets checked, then the actions): Check
;             Candidates / Protected / All / None / Toggle selected / Duplicates
;             (was "Check duplicates") / Delete checked duplicates, then Retest,
;             Set date, Recompress (or Signature date).
;           * The "Hard links…" button is gone: it only listed the links of the
;             selected archive, which the grid's right-click menu already does
;             for rows with hard links.
;           * The strip under the recompress block keeps only Restart as
;             administrator and the language.
;    1.3.3: outside the Archives mode the recompress block is hidden instead of
;           greyed, and the grid grows into its room; back in Archives it shows
;           again and the grid shrinks.
;    1.3.2: layout follows the work flow, top to bottom: preparation and search
;           filters (passwords, scan options, include/exclude, size), then the
;           grid with its buttons, and the recompress block (the action on the
;           results) at the bottom, just above the footer strip. Outside the
;           Archives mode the block stays there, greyed, and no longer takes
;           room at the top; the grid starts right under the filters.
;    1.3.1: layout. The filters box and the scan size filter moved to a column
;           on the right, under Scan / Cancel (they overlapped); the scan
;           options, detailed log and hard links moved left into the room they
;           left; the recompress block moved down so the password box no
;           longer covers its title; the grid starts lower (minimum window
;           height 690). Rows stay striped (zebra) as before.
;    1.3.0: modes and a size filter.
;           * Mode selector at the top-left (small push buttons) and a "?" next
;             to it that lists what the chosen mode looks for and its
;             extensions (the lists are at the top of the script, aModeTypes):
;               1. Archives: everything as before (only mode with passwords and
;                  recompression);
;               2. Microsoft execs and packs: PE binaries (EXE, DLL, SYS, EFI…),
;                  PowerShell files, MSI/MSP/MSM, MSU/CAB, CAT, MSIX/AppX and
;                  their bundles;
;               3. Android packages: APK, AAB;
;               4. Documents: PDF, Office Open XML, legacy Office (DOC/XLS/PPT…),
;                  OpenDocument.
;             Outside mode 1 the password list, the archive scan options and the
;             whole recompress block are disabled; signed packages are never
;             recompressed.
;           * Signature date (modes 2-4): read from the file's own signature,
;             never validated. Order: explicit timestamp (RFC 3161 token or
;             Authenticode countersignature) -> signer's signing time -> none;
;             with several signatures (SHA-1 + SHA-256) the OLDEST is used.
;             Sources: PE certificate table, PowerShell "SIG # Begin signature
;             block", CAB/MSU reserve area, MSI \x05DigitalSignature stream,
;             AppxSignature.p7x, APK META-INF\*.RSA/DSA/EC, PDF signature
;             dictionaries (/Contents, /M), Office _xmlsignatures, ODF
;             documentsignatures.xml; Windows' CryptQueryObject as a fallback for
;             MSI/CAB/AppX/PowerShell.
;           * Second date (modes 2-4, "Metadata date" / "Document date" column):
;             packages: newest date of their description files (AppxManifest.xml,
;             AppxBlockMap.xml, AndroidManifest.xml, META-INF\MANIFEST.MF…, MSI
;             summary information), never the newest file inside; documents:
;             last modified date written in the document (PDF /ModDate or XMP
;             ModifyDate, docProps\core.xml, meta.xml, OLE summary information),
;             the creation date only when there is no modified date.
;             Clearly invalid dates are ignored (before 1982, Android's fixed
;             1981-01-01 and 2008-01-01 build dates, later than tomorrow).
;           * Buttons (modes 2-4): "Set signature date" (enabled only when a
;             checked row has one) and "Set metadata date" / "Set document date"
;             (the button of mode 1, "Set date to newest item"). Only the
;             MODIFIED date is changed; the creation date is never touched.
;             "Check" buttons: Signed / Unsigned.
;           * Size filter for the scan (all modes), under the filters box: same
;             fields and ▲▼⇄ buttons as the sidecar range; an archive set counts
;             with the sum of its volumes. Kept in the INI.
;    1.2.3: the version in the status bar showed only "1.": the size grip
;           covered the end of its part. The version now has its own part and
;           the grip sits over an empty third part.
;    1.2.2: the initial password lines go to the top of the box exactly as
;           Rafael wrote them (nirsoft… on one line, sordum… on one line);
;           those passwords are taken out of the other lines, which follow.
;    1.2.1: Rafael's initial password list (taiwebs.com; nirsoft123! |
;           nirsoft9876$ | SoftNirPre987@; sordum | sordum.org; strelec;
;           bytecode77; cresstone), merged once into an existing list. The box
;           keeps its lines as typed (several passwords per line with " | ",
;           spaces around the bars ignored) and the INI stores those lines.
;    1.2.0: grid and passwords.
;           * "Hard links" column: number of names of the file (empty when one);
;             right-click shows their paths.
;           * Windows duplicates: "name (1).zip", "name (2).zip"... next to an
;             identical "name.zip" in the same folder (same file, or same size
;             and same XXH3-128 hash) are flagged in the "Duplicate of" column;
;             "Check duplicates" and "Delete checked duplicates" (bottom-left;
;             the "Original:" choice decides: Recycle Bin with its checks, move
;             to \ArchiveRepackerTrash, or permanent delete).
;           * Right-click menu: "Toggle selected". Space with several rows
;             selected cycles: focused row only -> all selected checked -> all
;             selected unchecked.
;           * Striped rows darker, and right after sorting or grouping (each
;             group stripes on its own); grid lines kept.
;           * Passwords: several per line separated by "|" ("\|" = a literal
;             "|"). After the name password and the list, a built-in presumed
;             list is tried (number sequences, letters with case variants,
;             letters + digits, years from the current one down to 2000).
;             Passwords of the box that are in the presumed list are removed
;             from it; the box is no longer filled with defaults except
;             taiwebs.com, nirsoft123! and nirsoft9876$ when empty.
;    1.1.1: the folder for moved originals is now \ArchiveRepackerTrash (the
;           same in every UI language), was \Arquivos recompactados.
;    1.1.0: hard links and a safe Recycle Bin.
;           * Scan: each archive's hard links (other names of the same file) are
;             read; the status bar counts the archives that have them, and the
;             "Hard links…" button (also in the context menu) lists every path
;             of the selected archive in a message box (no extra column).
;           * "Hard links:" option, used by "Set date" and "Recompress" (same
;             three choices as TimestampSync): all links follow (dates: every
;             name gets the date; recompress: a hard link of the new archive is
;             put where each other name was, and those old names are removed),
;             skip archives with several links, or only this name (dates: the
;             name becomes an independent identical copy first; recompress: the
;             other names keep the old archive). With "all links follow", rows
;             that are names of the same file are recompressed once.
;           * Recycle Bin: Windows deletes permanently, without asking, on
;             drives that have no bin (removable drives such as a VeraCrypt
;             volume mounted as removable, network shares, bin turned off,
;             file larger than the bin) and silently drops older items when
;             the bin overflows. The script now checks the drive first (type,
;             bin turned off, its maximum size against the original's size
;             and the bin's current use) and, when the bin would not keep the
;             original, or would lose older items, moves it instead; the
;             reason shows in the row status and in the log.
;           * "Original:" has a third choice: move to the
;             "ArchiveRepackerTrash" folder at the root of the archive's drive,
;             keeping its relative path, with the password in the name
;             (_PASS_<password>, Rafael's pattern; a password with characters
;             not allowed in names goes to <name>.password.txt instead).
;    1.0.10: "Restart as administrator" (red text) and the language selector
;           (no "Language / Idioma" label) moved together to the bottom-right
;           corner, above the status bar; the folder field uses the room
;           they left at the top.
;    1.0.9: script version (number only) right-aligned in the status bar; over
;           it, a tooltip with name, version and date; a click on it copies
;           that text (only over the text, never over the size grip at the
;           bottom-right corner). "Restart as administrator" moved under the
;           language selector, in red.
;    1.0.8: 7-Zip carried by the .exe. When compiling, Ahk2Exe embeds the
;           7z.dll + 7z.exe pair of the script folder or, when it has none, of
;           the installed 7-Zip (conditional directives; nothing is embedded
;           when neither has them). The .exe extracts them to
;           %TEMP%\ArchiveRepacker-7z-<pid>, uses them first and deletes them at
;           exit (leftovers of crashed runs are removed at the next start).
;           Run as a script, the copies in the script folder are used first,
;           then the installed 7-Zip. 7z.dll and 7z.exe are always taken as a
;           pair from one folder (7z.exe loads the 7z.dll next to it).
;    1.0.7: own icon, ArchiveRepacker.ico (an archive box with a zipper and a
;           green recompress arrow): used by the window when the .ico is next
;           to the script, and embedded by Ahk2Exe when compiling.
;    1.0.6: the status bar splits the recompression progress into extraction
;           and compression, each with files done/total and size done/total
;           (summed over the jobs in that step; 7z.exe now writes its progress
;           to a separate file, -bsp2, read at each tick).
;    1.0.5: NTFS alternate streams are no longer kept (no "-sns" in any 7z.exe
;           step: it caused "Not implemented"); the compress retry now only
;           drops the time switches. Cancel is written to the detailed log.
;    1.0.4: recompression failed on every archive with "System ERROR: Not
;           implemented" (7z.exe refused one of the switches for these files).
;           When 7z.exe answers "Not implemented", the job retries without
;           "-sns" (NTFS alternate streams), then also without the time
;           switches (-mtc/-mta/-mtm); the variant that works is kept for the
;           rest of the run and written to the detailed log. 7-Zip versions are
;           written to the log at each scan and repack; log times now have real
;           milliseconds; the Status column no longer grows with long errors.
;    1.0.3: load error "Unexpected Else" in the detailed-log code fixed.
;    1.0.2: "Detailed log" option (ArchiveRepacker-debug.log next to the script,
;           written line by line so it survives a crash): every archive, open
;           attempt, password try, test, 7z.exe call and 7z.dll callback, with
;           thread ids. 7z.dll is now set to single-thread decoding in ONE
;           SetProperties call (each call resets the previous one, so "mt"=1
;           was lost and decoder threads could call the script: crash/freeze).
;           Waiting for 7z.exe keeps the window responsive and Cancel stops it.
;    1.0.1: fixed "Too many parameters passed to fOnSizeFieldFocus" when a size
;           field lost the focus (e.g. on Scan); wider window and more room
;           around "Include subfolders" so the top row no longer overlaps.
;    1.0.0: first version.
;
;  Icon: ArchiveRepacker.ico next to the script (window icon); Ahk2Exe embeds
;  it in the .exe (;@Ahk2Exe-SetMainIcon). Drawn by archive/make_icon.py.
;
;  Requirements:
;    * AutoHotkey v2 64-bit (the embedded hash code is x64).
;    * 7-Zip: 7z.dll (64-bit) reads the archives and tests passwords; 7z.exe
;      recompresses (7z.exe needs 7z.dll in its folder, so both are always
;      taken from the same folder). Order:
;        - compiled: the copies embedded in the .exe (extracted to %TEMP% and
;          deleted at exit), then the .exe folder, then the installed 7-Zip;
;        - script: the script folder, then the installed 7-Zip (registry
;          HKLM/HKCU\SOFTWARE\7-Zip, then Program Files\7-Zip).
;      Compiling: the 7z.dll + 7z.exe pair of the script folder, else of the
;      installed 7-Zip, is embedded as RCDATA resources (SEVENZIP_DLL,
;      SEVENZIP_EXE); ;@Ahk2Exe-Obey turns AddResource into Nop when neither
;      folder has them. Without them the .exe uses its own folder or the
;      installed 7-Zip. When one is missing the window says
;      which one. "Engine=exe" in ArchiveRepacker.ini makes the scan use 7z.exe
;      instead of 7z.dll (slower; fallback if the DLL ever misbehaves).
;
;  Modes: Archives; Microsoft execs and packs; Android packages; Documents;
;  Any file (files that have checksums, see "Any file mode" below).
;
;  How to use:
;    1. Choose the folder ("…", typing, drag and drop or command line) and
;       press "Scan". Every archive is listed with: type (real format, a
;       mismatch with the extension is flagged), size, unpacked size and
;       ratio, method and estimated compression level, protection (data or
;       data + names), password found and where it came from, archive date
;       and newest item inside, internal ___checksums file, external checksum
;       file, integrity test and warnings about inner names.
;    2. Check rows (the check buttons help: "Candidates" = archives worth
;       recompressing) and use "Set date to newest item" and/or "Recompress".
;
;  Scan details:
;    * Formats: .7z, .zip, .zipx, .rar, and multi-volume sets (.7z.001…,
;      .part1.rar…, old .rar + .r00…, .zip + .z01…): only the first volume is
;      listed, sizes are the sum of all parts, and all parts move together.
;      Also .exe files that are self-extracting 7z, RAR or ZIP archives,
;      recognized by their content (foSfxInfo).
;    * Passwords: the list in the window (kept in ArchiveRepacker.ini,
;      [Passwords], lines as typed; Rafael's initial list is merged once)
;      plus the password in the file name, tried first. Name patterns:
;        <sep>pass|password|pwd|pw|senha<same sep><password>   e.g. x_pass_abc.zip
;        (pass: abc) [senha=abc] {pwd abc}                     brackets
;        pass:abc  senha=abc                                   colon / equals
;      "sem senha" is ignored. A password may contain the separator: the whole
;      rest of the name is tried first, then shorter parts. A password found
;      in a name that is not in the list is added to it.
;    * Password test: archives with encrypted names are opened with each
;      candidate; otherwise the cheapest encrypted file is tested (the first
;      of the first solid block, or the smallest file) and its CRC checked.
;    * Compression level (7z): estimated from the LZMA/LZMA2 dictionary,
;      using 7-Zip's table: 1 = 256 KB, 2 = 1 MB, 3 Fast = 4 MB, 4 = 16 MB,
;      5 Normal = 32 MB, 6 = 64 MB, 7 Maximum = 128 MB, 8/9 Ultra = 256 MB.
;      7-Zip shrinks the dictionary for small data, so a dictionary that
;      covers all the unpacked data counts as Ultra too ("≈ Ultra").
;    * Newest item: the newest modified date of the files inside (and of the
;      folders when "Include folders" is checked); root ___checksums files are
;      left out (they carry that same date anyway).
;    * Names: warns about inner names that change when extracted on Windows
;      (forbidden or control characters, reserved names, dot/space at the
;      end, Mac/Samba/WSL private-use substitutes, invalid Unicode),
;      decomposed accents (NFD) and paths longer than 259 characters when
;      extracted next to the archive (folder named after it).
;    * Optional: integrity test of the whole archive, check of the internal
;      ___checksums file (content decoded in memory, nothing written to
;      disk), check of external checksum files in the archive's folder
;      (sidecars and lists).
;
;  Set date to newest item:
;    The checked archives (all volume parts) get the newest item's date as
;    their modified date; their single-entry sidecars get it too. Hard links
;    share one date: option "Hard links:" decides (all names get it, skip the
;    archive, or make that name an independent identical copy first: data,
;    streams, permissions when allowed, attributes, dates).
;
;  Hard links: the scan reads each archive's link count; "Hard links…" (button
;  or context menu) lists all paths of the selected archive.
;
;  Any file mode (functions of ChecksumSidecars): reads the checksum files of
;    the folder tree and lists each file they name, with the check of its
;    hashes. A sidecar here is a checksum file with a single entry (besides
;    the originals) whose file is in the same folder: it gets the file's
;    dates, as in the other modes.
;
;  Recompress (7z.exe):
;    * "Output": 7z Ultra (-mx=9 -md=256m -ms=on, the default), 7z Fastest
;      (-mx=1), 7z Store (-mx=0), ZIP Maximum (Deflate, -mx=9), ZIP Fastest
;      (Deflate, -mx=1) or ZIP Store (-mx=0); a ZIP
;      password uses AES-256, names cannot be encrypted. Ctime and mtime kept
;      (-mtc=on), access time not stored, attributes and empty folders
;      kept; NTFS alternate streams are not kept.
;    * Password: removed, or a new one (with "Encrypt names" = -mhe=on).
;      When the old password came from the file name, that part of the name
;      is removed from the new name.
;    * Extracted names in decomposed form (NFD) are composed (NFC).
;    * Internal checksum: ___checksums.<ext> at the root with the hash of
;      every file (GNU format, "/" paths, UTF-8), dated with the newest item.
;      An existing one is checked first; a mismatch (missing, extra or
;      different files) only warns, and the file is generated again from
;      the real content.
;    * External sidecar: <archive>.7z.<ext>, same date as the archive, only
;      when the chosen size (packed or unpacked) is within the min/max range.
;      Old single-entry sidecars of the original are removed; checksum lists
;      that named the original get their line replaced.
;    * Reference to the original: name, size, password, MD5, SHA-1 and chosen
;      hash in a comment on the first line of both checksum files; the external one
;      also lists it as a normal entry.
;    * New archive date: newest item inside (default) or the original's.
;    * The new archive is tested (7z t) and its listing compared with the
;      original (count, sizes, CRCs) before the original is taken away, as
;      chosen in "Original:":
;        - Recycle Bin: only when the drive really has a working bin (fixed
;          drive, bin not turned off, policy NoRecycleFiles off) with room
;          for the original without dropping older items (MaxCapacity of
;          BitBucket\Volume\{GUID}, else Windows' default 10 % of the first
;          40 GB + 5 % of the rest, minus SHQueryRecycleBin's use); otherwise the original is moved as below, so
;          it is never deleted permanently by surprise;
;        - Move to \ArchiveRepackerTrash: folder at the root of the
;          archive's drive (or mounted volume), same relative path, the
;          password added to the name as _PASS_<password> (unless the name
;          already carried it); old single sidecars move along unchanged;
;        - Delete permanently.
;    * Hard links (option "Hard links:"): "all links follow" puts a hard link
;      of the new archive where each other name of the original was (named
;      after that name, .7z) and removes those old names (the original's data
;      stays in the bin / moved copy, unless "Delete permanently");
;      "skip" leaves archives with several links alone; "only this name"
;      replaces only the checked name, the other names keep the old archive.
;    * Temporary folder: %TEMP%, the archive's own folder, or a temporary
;      virtual disk (VHDX, dynamic) in %TEMP% or on the archive's drive, so
;      the extracted files never touch the host drive's MFT. A VHD needs
;      administrator rights ("Restart as administrator").
;    * Parallel: archives whose unpacked size is up to the "In parallel up
;      to" value run several at a time (the "Jobs" value); larger ones (or
;      unknown sizes) run alone afterwards. A job only starts when its
;      estimated memory and temporary space are available.
;    * Every recompression is appended to ArchiveRepacker-log.tsv next to the
;      script.
;
;  Interface: English or Portuguese (selector at the bottom-right corner), always starts in
;  English; settings in ArchiveRepacker.ini next to the script (command line
;  folder wins). Folder picker starts with the folder of the field selected
;  (not expanded), or its nearest existing parent, or "This PC" expanded
;  when the field is empty. Every path uses the \\?\ prefix (long paths). AutoHotkey's
;  PCRE error -10 is avoided by wrapping names in Chr(1) marks before RegEx.
;
;  Naming convention (type-prefixed, as in the other scripts):
;    variables <type><Name>, functions f<returnType><Name>() (f<Name>() returns nothing),
;    parameters p<type><Name>, classes C<Name>; types: s string, i integer, f float,
;    l logical, a array, o object, h handle/pointer, p pointer (COM), t FILETIME, x mixed.
;    GUI control names (edFolder, btnScan, lv...) are the exception.
; =============================================================================

; ----------------------------------------------------------------------------- constants
sAppName := "ArchiveRepacker"
sAppVersion := "1.4.59"        ; keep in step with the "Version" line of the header
;@Ahk2Exe-Let U_Version = %A_PriorLine~U)^.*"(.*)".*$~$1%
sAppDate := "2026-12-31"
;  Properties of the .exe (its "Details" tab). Version and date come from the two lines above; only the time is typed.
;  A comma inside a value is written `, — hence U_File, U_From and U_To: names and paths with their commas escaped.
;@Ahk2Exe-Let U_DateTime = %A_PriorLine~U)^.*"(.*)".*$~$1% 14:20:00-03:00   ; date of the version, ISO 8601 with offset
;@Ahk2Exe-Let U_File = %A_ScriptName~,~``````,%
;@Ahk2Exe-SetProductName ArchiveRepacker
;@Ahk2Exe-SetDescription Recompresses archives`, fixes file dates and checks checksums [EN`, PT-BR] %U_DateTime%
;@Ahk2Exe-SetVersion %U_Version%
;@Ahk2Exe-SetInternalName %U_File~i)\.ahk$~%
;@Ahk2Exe-SetOrigFilename %U_File~i)\.ahk$~.exe%
;@Ahk2Exe-SetLanguage 0x0409   ; one code only: English (United States)
;  Modified date of the .exe = modified date of this script (its creation date is the one of the compilation).
;  Compiling over an .exe that already exists keeps its old creation date: delete it before, if that matters.
;  The ' in the paths are doubled for PowerShell.
;  One command before the compression, and one after each kind of it, as it writes the file again (1 MPRESS, 2 UPX).
;@Ahk2Exe-Let U_From = %A_ScriptFullPath~,~``````,%
;@Ahk2Exe-Let U_To = %A_WorkFileName~,~``````,%
;@Ahk2Exe-PostExec powershell.exe -NoProfile -Command "(Get-Item -LiteralPath '%U_To~['\x{2018}-\x{201B}]~$0$0%').LastWriteTimeUtc = (Get-Item -LiteralPath '%U_From~['\x{2018}-\x{201B}]~$0$0%').LastWriteTimeUtc", , , 1
;@Ahk2Exe-PostExec powershell.exe -NoProfile -Command "(Get-Item -LiteralPath '%U_To~['\x{2018}-\x{201B}]~$0$0%').LastWriteTimeUtc = (Get-Item -LiteralPath '%U_From~['\x{2018}-\x{201B}]~$0$0%').LastWriteTimeUtc", 1, , 1
;@Ahk2Exe-PostExec powershell.exe -NoProfile -Command "(Get-Item -LiteralPath '%U_To~['\x{2018}-\x{201B}]~$0$0%').LastWriteTimeUtc = (Get-Item -LiteralPath '%U_From~['\x{2018}-\x{201B}]~$0$0%').LastWriteTimeUtc", 2, , 1
aTarEndings := [".tar", ".tar.gz", ".tgz", ".tar.bz2", ".tbz2", ".tbz", ".tar.xz", ".txz"]   ; date only
sIniPath := A_ScriptDir "\" sAppName ".ini"
sLogPath := A_ScriptDir "\" sAppName "-log.tsv"
sDebugPath := A_ScriptDir "\" sAppName "-debug.log"
; initial lines of the password box (Rafael, 2026-11-28): known site passwords; "|" separates passwords
aDefaultPasswordLines := ["taiwebs.com", "nirsoft123! | nirsoft9876$ | SoftNirPre987@", "sordum | sordum.org", "strelec", "bytecode77", "cresstone"]
iInitialPasswordsVersion := 3   ; raise when aDefaultPasswordLines changes: the box is reorganized once
sRepackedFolder := "ArchiveRepackerTrash"   ; originals moved here (volume root) when chosen or when there is no Recycle Bin

; Modes 2-4: the extensions each mode looks for, grouped by how the file is read (edit the lists freely;
; space-separated, no dot). Mode 1 (archives) recognizes its files by name (foVolumeInfo). Readers:
;   pe   - PE certificate table (Authenticode)     ps   - PowerShell "SIG # Begin signature block"
;   msi  - OLE package: \x05DigitalSignature, summary information
;   cab  - CAB/MSU reserve area signature, description files inside
;   cat  - signed catalog (PKCS #7 file)           appx - AppxSignature.p7x, Appx*.xml description files
;   apk  - META-INF signature, manifest files      pdf  - signature dictionaries, /ModDate, XMP ModifyDate
;   ooxml - _xmlsignatures, docProps\core.xml      ole  - legacy Office: _xmlsignatures, summary information
;   odf  - META-INF\documentsignatures.xml, meta.xml
aModeTypes := [[]
    , [["pe", "exe dll sys efi ocx cpl scr drv mui ax acm winmd tsp"]
        , ["ps", "ps1 psm1 psd1 ps1xml psc1 cdxml pssc"]
        , ["msi", "msi msp msm"]
        , ["cab", "msu cab"]
        , ["cat", "cat"]
        , ["appx", "msix appx msixbundle appxbundle"]]
    , [["apk", "apk aab"]]
    , [["pdf", "pdf"]
        , ["ooxml", "docx docm dotx dotm xlsx xlsm xltx xltm xlsb xlam pptx pptm potx potm ppsx ppsm vsdx vsdm"]
        , ["ole", "doc dot xls xlt xla ppt pot pps vsd"]
        , ["odf", "odt ott ods ots odp otp odg otg odf"]]
    , []]   ; mode 5 (any file): the files come from the checksum files, not from their extension
; what mode 1 recognizes, only for its help text (keep in step with foVolumeInfo, foSfxInfo and aTarEndings)
aArchiveHelpTypes := [["archive", "7z zip zipx rar"], ["volumes", "7z.001… part1.rar… rar+r00… zip+z01… part1.exe+part2.rar…"], ["sfx", "exe"]
    , ["disc", "iso img"], ["cabinet", "cab"], ["tar", "tar tar.gz tgz tar.bz2 tbz2 tbz tar.xz txz"]]
aModeKeys := ["modeArchives", "modeMicrosoft", "modeAndroid", "modeDocuments", "modeAnyFile"]
iAnyFileMode := 5
oModeKinds := []   ; per mode: Map(extension -> reader kind)
for aTypes in aModeTypes {
    oKinds := Map(), oKinds.CaseSense := false
    for aType in aTypes
        for sExtension in StrSplit(aType[2], " ")
            if (sExtension != "")
                oKinds[sExtension] := aType[1]
    oModeKinds.Push(oKinds)
}

; 7-Zip dictionary of each GUI level (Rafael's 7-Zip): level => bytes
aLevelDict := [256 * 1024, 1024 ** 2, 4 * 1024 ** 2, 16 * 1024 ** 2, 32 * 1024 ** 2, 64 * 1024 ** 2, 128 * 1024 ** 2, 256 * 1024 ** 2]
iUltraDict := 256 * 1024 ** 2

; What "Recompress" writes, in the order of the "Output" list: text key, format (7z type and extension),
; 7-Zip level (-mx; 0 = no compression), without compression or not, largest dictionary (memory estimate).
aOutputProfiles := [{sKey: "out7zUltra", sType: "7z", iLevel: 9, lStore: false, iDict: iUltraDict}
    , {sKey: "out7zFastest", sType: "7z", iLevel: 1, lStore: false, iDict: 1024 ** 2}
    , {sKey: "out7zStore", sType: "7z", iLevel: 0, lStore: true, iDict: 1024 ** 2}
    , {sKey: "outZipMax", sType: "zip", iLevel: 9, lStore: false, iDict: 1024 ** 2}
    , {sKey: "outZipFastest", sType: "zip", iLevel: 1, lStore: false, iDict: 1024 ** 2}
    , {sKey: "outZipStore", sType: "zip", iLevel: 0, lStore: true, iDict: 1024 ** 2}]

; "online-only" files (Files On-Demand): RECALL_ON_DATA_ACCESS | RECALL_ON_OPEN | OFFLINE
iOnlineMask := 0x400000 | 0x40000 | 0x1000
iMaxChecksumFileBytes := 64 * 1024 * 1024
iMaxCloudSumFileBytes := 4 * 1024 * 1024   ; online-only checksum files read with "Use cloud MD5"

; Hash algorithms (same set and engines as ChecksumSidecars).
oAlgorithms := Map(
    "CRC32", {iHexLength: 8, sEngine: "crc32", sCngId: "", iCodeOp: 0, iRate: 0, sExtension: "sfv", sTag: "CRC32", sDisplay: "CRC-32"},
    "MD5", {iHexLength: 32, sEngine: "cng", sCngId: "MD5", iCodeOp: 0, iRate: 0, sExtension: "md5", sTag: "MD5", sDisplay: "MD5"},
    "SHA1", {iHexLength: 40, sEngine: "cng", sCngId: "SHA1", iCodeOp: 0, iRate: 0, sExtension: "sha1", sTag: "SHA1", sDisplay: "SHA-1"},
    "SHA256", {iHexLength: 64, sEngine: "cng", sCngId: "SHA256", iCodeOp: 0, iRate: 0, sExtension: "sha256", sTag: "SHA256", sDisplay: "SHA-256"},
    "SHA512", {iHexLength: 128, sEngine: "cng", sCngId: "SHA512", iCodeOp: 0, iRate: 0, sExtension: "sha512", sTag: "SHA512", sDisplay: "SHA-512"},
    "SHA3-256", {iHexLength: 64, sEngine: "code", sCngId: "", iCodeOp: 7, iRate: 136, sExtension: "sha3-256", sTag: "SHA3-256", sDisplay: "SHA3-256"},
    "SHA3-512", {iHexLength: 128, sEngine: "code", sCngId: "", iCodeOp: 7, iRate: 72, sExtension: "sha3-512", sTag: "SHA3-512", sDisplay: "SHA3-512"},
    "BLAKE3", {iHexLength: 64, sEngine: "code", sCngId: "", iCodeOp: 0, iRate: 0, sExtension: "blake3", sTag: "BLAKE3", sDisplay: "BLAKE3"},
    "XXH3", {iHexLength: 16, sEngine: "code", sCngId: "", iCodeOp: 3, iRate: 0, sExtension: "xxh3", sTag: "XXH3", sDisplay: "XXH3-64"},
    "XXH128", {iHexLength: 32, sEngine: "code", sCngId: "", iCodeOp: 3, iRate: 0, sExtension: "xxh128", sTag: "XXH128", sDisplay: "XXH3-128"}
)
aAlgorithmOrder := ["CRC32", "MD5", "SHA1", "SHA256", "SHA512", "SHA3-256", "SHA3-512", "BLAKE3", "XXH3", "XXH128"]
oExtensionAlgorithms := Map()
oExtensionAlgorithms.CaseSense := false
for sAlgorithmName, oAlgorithm in oAlgorithms
    oExtensionAlgorithms[oAlgorithm.sExtension] := sAlgorithmName
sInternalSumBase := "___checksums"
; First words of the comment line that keeps the original archives of a recompressed one (see fsOriginalsComment).
sOriginalMark := "; Original before ArchiveRepacker: "

; Grid columns: visible ones, then hidden sort/index columns.
aColumnKeys := ["colStatus", "colPath", "colType", "colSize", "colUnpacked", "colRatio", "colMethod", "colLevel"
    , "colProtection", "colPassword", "colSource", "colArcDate", "colNewest", "colInternal", "colSidecar", "colIntegrity", "colNames"
    , "colLinks", "colDuplicate", "colSigDate", "colDateSource", "colFilesIn", "colFoldersIn", "colDelta", "colCloudMd5", "colPlace", "colRoot", "colDeltaSig", "colSymlink"]
iColStatus := 1, iColPath := 2, iColType := 3, iColSize := 4, iColUnpacked := 5, iColRatio := 6, iColLevel := 8
iColPassword := 10, iColArcDate := 12, iColNewest := 13, iColSidecar := 15, iColNames := 17, iColLinks := 18, iColDuplicate := 19
iColSigDate := 20, iColDateSource := 21
iColFilesIn := 22, iColFoldersIn := 23   ; shown right after "Unpacked" (display order, Archives mode)
iColDelta := 24          ; iColNewest (newest item, metadata or document date) minus the file's date
iColCloudMd5 := 25       ; MD5 that Google Drive has, shown right after the external checksum with "Use cloud MD5" on
iColPlace := 26          ; whether the content of a file of the cloud is on this PC (beside iColCloudMd5)
iColRoot := 27           ; folder of the field that the row belongs to, shown before the path with two or more
iColDeltaSig := 28       ; iColSigDate minus the file's date
iColSymlink := 29        ; tells the file symlinks, shown beside iColType
iIndexColumn := 30       ; row index in oApp.aRows (survives sorting)
iSizeSortColumn := 31    ; exact bytes (Float) of iColSize
iUnpackedSortColumn := 32
iRatioSortColumn := 33
iDeltaSortColumn := 34   ; iColDelta in 100 ns units (Float)
iDeltaSigSortColumn := 35   ; iColDeltaSig in 100 ns units (Float); the last column

oApp := {sLang: "en", aHistory: [], iMode: 1, iSidecarGrouping: 1, sSizeLimits: "1m 16m 128m 1g", lSplitDelete: 0, lJoinDelete: 0, iSumDatesFixed: 0, iSumLinksMade: 0, iSumUnified: 0, iSumsOnline: 0, aLinkFolders: [], iLinksSkipped: 0, oOutsideLinks: Map(), oOutsideFolders: Map(), oDriveFolders: Map(), oScanSizes: {iMin: -1, iMax: -1}, aRows: [], lBusy: false, lCancel: false, iDateOffset: 0, lDateOffsetOk: true, iLastTick: 0
    , aLocalized: [], aLocalizedLists: [], lBulkCheck: false, oRules: "", oListCache: Map(), oPlainLines: Map(), oListWildcards: Map(), lWildcards: false, lRulesEdited: false, hModeTip: 0
    , sUnitStyle: "binary", sNumberStyle: "eu"
    , aPasswords: [], sPasswordLines: "", sEngine: "dll"
    , aRoots: []          ; folders of the last scan: {sPath, sRealPath} (faScanRoots)
    , sStage: "", sStageRoot: ""   ; with several folders: "[2/3] " before the progress texts, and the folder being processed
    , lFolderMulti: false, iFolderLines: 1, iFolderGrown: 0, iPlacedShift: 0, iPlacedLeft: 0, iPlacedTop: 0, oFolderPopup: "", iPopupClosed: 0   ; folder field (fShowFolderField)
    , oRun: ""            ; recompress run in progress (see fStartRepack)
    , lInTick: false, iNextJobId: 0
    , oWork: "", oPool: ""   ; taskbar progress (fBeginWork); content reads of the scan (CScanPool)
    , oSumCache: Map()    ; checksum file path -> parsed content (one read per scan)
    , oStripes: Map(), oGroupRows: Map(), aGroupIds: [], iGroupPitch: 0, iSpaceStage: 0
    , aTextWidths: [], aWidestTexts: []   ; widest text of each grid column (fNoteWidths)
    , oColumnsShown: Map()   ; optional columns with something to show (fNoteShownColumns)
    , oIgnoredLinks: Map()   ; file symlinks left out by "Ignore file symlinks"
    , oReads: Map()   ; files read by the scan or check in progress, by File ID (CScanPool.flShareRead)
    , iGroupColumn: 0, iSortHolds: 0, nGridRoom: 0, lGrouping: false, lGroupAgain: false, sGroupItems: "", lDebug: false, iMainThread: DllCall("GetCurrentThreadId"), iDebugReads: 0, iDebugForeign: 0}

; ----------------------------------------------------------------------------- UI texts [English, Portuguese]
oStrings := Map(
    "appTitle", ["ArchiveRepacker", "ArchiveRepacker"],
    "lblFolder", ["Folder:", "Pasta:"],
    "pickFolder", ["Select the folder to scan", "Selecione a pasta a varrer"],
    "pickFolderMore", ["Select one more folder to scan", "Selecione mais uma pasta a varrer"],
    "tipFolderAdd", ["Add one more folder", "Acrescentar mais uma pasta"],
    "tipFolderHistory", ["Path history", "Histórico de caminhos"],
    "historySet", ["{} folders:   ", "{} pastas:   "],
    "historyEmpty", ["The path history is empty (each scan adds to it).", "O histórico de caminhos está vazio (cada varredura o alimenta)."],
    "sbFoldersInside", [" Folders inside another one, scanned with it: {}.", " Pastas dentro de outra, varridas junto com ela: {}."],
    "colRoot", ["Scanned folder", "Pasta varrida"],
    "grpAllBaseMany", ["One per scanned folder ({}), paths relative to it:`n{} …", "Um por pasta varrida ({}), caminhos relativos a ela:`n{} …"],
    "grpAllCommonMany", ["One per drive ({}), paths relative to the deepest common folder:`n{} …", "Um por unidade ({}), caminhos relativos à pasta comum mais próxima:`n{} …"],
    "chkRecurse", ["Include subfolders", "Incluir subpastas"],
    "btnScan", ["Scan", "Varrer"],
    "btnCancel", ["Cancel", "Cancelar"],
    "lblPasswords", ["Passwords (one per line or a|b; \| = |; kept in the INI):", "Senhas (uma por linha ou a|b; \| = |; no INI):"],
    "lblRules", ["Filters (one per line or |; ! excludes):", "Filtros (um por linha ou |; ! exclui):"],
    "btnRulesHelp", ["?", "?"],
    "chkConfirm", ["Confirm filters", "Confirmar filtros"],
    "askClass", ["{} ({} of {})`n`nFilter:  {}`n`n{}  matches {}.`n`nIs this what you meant?`n`nYes: keep it as a wildcard.`nNo: it is plain text, and the filter becomes  {}`nCancel: do not go on.", "{} ({} de {})`n`nFiltro:  {}`n`n{}  combina com {}.`n`nEra isso mesmo?`n`nSim: continua como curinga.`nNão: é texto comum, e o filtro passa a ser  {}`nCancelar: não continuar."],
    "askComment", ["{} ({} of {})`n`nFilter:  {}`n`nA # no longer starts a comment: now it is one digit.`n`nIs it a comment?`n`nYes: comment, it becomes  {}`nNo: it is a filter.`nCancel: do not go on.", "{} ({} de {})`n`nFiltro:  {}`n`nO # não começa mais um comentário: agora ele é um dígito.`n`nIsso é um comentário?`n`nSim: comentário, passa a ser  {}`nNão: é um filtro.`nCancelar: não continuar."],
    "askAllPlain", ["{}`n`nThere are {} parts with [ or # that may be wildcards, such as:`n{}`n`nAre ALL of them plain text (parts of names)?`n`nYes: none of them is a wildcard.`nNo: ask about each one.`nCancel: do not go on.", "{}`n`nHá {} trechos com [ ou # que podem ser curingas, como:`n{}`n`nTODOS são texto comum (partes de nomes)?`n`nSim: nenhum deles é curinga.`nNão: perguntar um por um.`nCancelar: não continuar."],
    "askListWrite", ["{}`n`nChange the list itself? Lines to change: {}, such as:`n{}`n`nYes: change it. The file as it is now stays beside it as a backup, with its modification date after the extension.`nNo: leave the file alone, and only take these lines as plain text until the filters are edited or the program is closed.`nCancel: do not go on.", "{}`n`nAlterar a própria lista? Linhas a alterar: {}, como:`n{}`n`nSim: alterar. O arquivo como está agora fica ao lado como backup, com a data de modificação dele depois da extensão.`nNão: não mexer no arquivo, só tratar essas linhas como texto comum até os filtros serem editados ou o programa ser fechado.`nCancelar: não continuar."],
    "errListWrite", ["The list was not changed: {}`n{}`n`nIts lines are taken as you answered, only in the program.", "A lista não foi alterada: {}`n{}`n`nAs linhas dela valem como você respondeu, só no programa."],
    "boxRules", ["Filters", "Filtros"],
    "boxInner", ["Inside archives", "Dentro dos arquivos"],
    "errInnerLists", ["`"Inside archives`" does not accept lists (+ and !+), only filters written in the box:`n`n{}`n`nTake them out. For a name that really starts with +, put **\ before it.", "`"Dentro dos arquivos`" não aceita listas (+ e !+), só filtros escritos na própria caixa:`n`n{}`n`nTire esses itens. Para um nome que começa mesmo com +, ponha **\ antes."],
    "clsOne", ["one character: {}", "um caractere: {}"],
    "clsExact", ["{} characters in a row, each one: {}", "{} caracteres seguidos, cada um: {}"],
    "clsRange", ["{} to {} characters in a row, each one: {}", "de {} a {} caracteres seguidos, cada um: {}"],
    "clsMin", ["{} or more characters in a row, each one: {}", "{} ou mais caracteres seguidos, cada um: {}"],
    "clsNone", ["any name that does not have, at that point, a character of this group: {}", "nomes que não têm, naquele ponto, um caractere deste grupo: {}"],
    "clsTo", ["{} to {}", "{} a {}"],
    "clsNot", ["any except {}", "qualquer um exceto {}"],
    "clsSpace", ["space", "espaço"],
    "sbConfirmCanceled", ["Stopped: the filters were not confirmed.", "Parado: os filtros não foram confirmados."],
    "tipListAdd", ["Add a list (checksum file or text file): the files it names are included or excluded.", "Adicionar uma lista (arquivo de checksum ou texto): os arquivos citados nela são incluídos ou excluídos."],
    "ctxListIn", ["Include the files of a list…", "Incluir os arquivos de uma lista…"],
    "ctxListOut", ["Exclude the files of a list…", "Excluir os arquivos de uma lista…"],
    "listTypes", ["Lists", "Listas"],
    "sbListAdded", ["Filter added: {}. It counts from the next scan.", "Filtro adicionado: {}. Vale a partir da próxima busca."],
    "askList", ["{}: list not found.`n`nFilter:  {}`nLooked for:`n{}`n`n{}Yes: comment the item out (`; at the start).`nNo: ignore it only this time.`nCancel: do not go on.", "{}: lista não encontrada.`n`nFiltro:  {}`nProcurada em:`n{}`n`n{}Sim: comentar o item (`; no começo).`nNão: ignorar só desta vez.`nCancelar: não continuar."],
    "askListOnly", ["CAUTION: it is the only include. Without it, everything that is not excluded gets in.`n`n", "ATENÇÃO: é o único include. Sem ele, entra tudo que não estiver excluído.`n`n"],
    "errListMissing", ["Filter {}: list not found", "Filtro {}: lista não encontrada"],
    "errListRead", ["Filter {}: {} — {}", "Filtro {}: {} — {}"],
    "chkInclFolders", ["Newest item: include folders", "Item mais novo: incluir pastas"],
    "chkIntegrity", ["Test integrity (slower)", "Testar integridade (mais lento)"],
    "chkVerifyInternal", ["Check internal ___checksums file", "Verificar arquivo ___checksums interno"],
    "sbHashesReused", [" {} unchanged file(s) not read again ({}).", " {} arquivo(s) sem mudança não relido(s) ({})."],
    "sbHashesShared", [" {} more link(s) to the files read, answered by the same reading ({}).", " {} outro(s) link(s) dos arquivos lidos, respondido(s) pela mesma leitura ({})."],
    "chkDebugLog", ["Detailed log (ArchiveRepacker-debug.log)", "Log detalhado (ArchiveRepacker-debug.log)"],
    "chkVerifyExternal", ["Check external checksum files", "Verificar arquivos de checksum externos"],
    "engineInfo", ["7-Zip bins: {}", "7-Zip bins: {}"],
    "engineMissing", ["not found (install 7-Zip 64-bit or put it next to the script)", "não encontrado (instale o 7-Zip 64 bits ou coloque-o junto do script)"],
    "engineExeMode", ["· scan through 7z.exe (Engine=exe)", "· varredura pelo 7z.exe (Engine=exe)"],

    "grpRepack", ["Recompress", "Recompactar"],
    "lblOutput", ["Output:", "Saída:"],
    "out7zUltra", ["7z · Ultra (-mx=9 -md=256m, solid)", "7z · Ultra (-mx=9 -md=256m, sólido)"],
    "out7zFastest", ["7z · Fastest (-mx=1)", "7z · Mais rápido (-mx=1)"],
    "out7zStore", ["7z · Store (no compression)", "7z · Store (sem compressão)"],
    "outZipMax", ["ZIP · Maximum (Deflate, -mx=9)", "ZIP · Máximo (Deflate, -mx=9)"],
    "outZipFastest", ["ZIP · Fastest (Deflate, -mx=1)", "ZIP · Mais rápido (Deflate, -mx=1)"],
    "outZipStore", ["ZIP · Store (no compression)", "ZIP · Store (sem compressão)"],
    "lblPwdMode", ["Password:", "Senha:"],
    "rdoPwdRemove", ["Remove", "Remover"],
    "rdoPwdNew", ["New:", "Nova:"],
    "cueNewPwd", ["new password", "nova senha"],
    "chkEncryptNames", ["Encrypt names", "Criptografar nomes"],
    "lblDateMode", ["New archive date:", "Data do novo arquivo:"],
    "dateNewest", ["Newest item inside", "Item mais novo de dentro"],
    "dateOriginal", ["Same as the original", "Igual à do original"],
    "lblOriginal", ["Original:", "Original:"],
    "origRecycle", ["Recycle Bin (moved when the drive has none)", "Lixeira (movido se a unidade não tiver)"],
    "origMove", ["Move to \ArchiveRepackerTrash", "Mover para \ArchiveRepackerTrash"],
    "origDelete", ["Delete permanently", "Excluir definitivamente"],
    "lblHardLinks", ["Hard links (set date and recompress):", "Hard links (ajustar data e recompactar):"],
    "hlAll", ["All links follow (re-link the new archive)", "Todos os links acompanham (religa o novo arquivo)"],
    "hlSkip", ["Skip archives with several links", "Ignorar arquivos com vários links"],
    "hlCopy", ["Only this name (the others keep the old file)", "Só este nome (os outros ficam com o antigo)"],
    "lblTempMode", ["Temporary folder:", "Pasta temporária:"],
    "tempSystem", ["%TEMP%", "%TEMP%"],
    "tempSameFolder", ["Archive's own folder", "Própria pasta do arquivo"],
    "tempVhdSystem", ["Virtual disk in %TEMP% (admin)", "Disco virtual no %TEMP% (admin)"],
    "tempVhdSameDrive", ["Virtual disk on the archive's drive (admin)", "Disco virtual na unidade do arquivo (admin)"],
    "lblParallel", ["In parallel up to:", "Em paralelo até:"],
    "lblParallelUnit", ["unpacked", "descompactado"],
    "lblJobs", ["Jobs:", "Tarefas:"],
    "btnAdmin", ["Restart as administrator", "Reiniciar como administrador"],
    "history0", ["No path history", "Sem histórico"],
    "history10", ["Last 10 paths", "Últimos 10 caminhos"],
    "history20", ["Last 20 paths", "Últimos 20 caminhos"],
    "history30", ["Last 30 paths", "Últimos 30 caminhos"],
    "history40", ["Last 40 paths", "Últimos 40 caminhos"],
    "history50", ["Last 50 paths", "Últimos 50 caminhos"],
    "history60", ["Last 60 paths", "Últimos 60 caminhos"],
    "history70", ["Last 70 paths", "Últimos 70 caminhos"],
    "history80", ["Last 80 paths", "Últimos 80 caminhos"],
    "history90", ["Last 90 paths", "Últimos 90 caminhos"],
    "history100", ["Last 100 paths", "Últimos 100 caminhos"],
    "sbHistory", ["Path history: Shift+Delete (or Ctrl+Delete) removes the highlighted path.", "Histórico de caminhos: Shift+Delete (ou Ctrl+Delete) apaga o caminho destacado."],
    "sbHistoryRemoved", ["Removed from the path history: {}", "Apagado do histórico de caminhos: {}"],
    "unitsBinary", ["Binary: KiB, MiB, GiB", "Binário: KiB, MiB, GiB"],
    "unitsSI", ["SI: kB, MB, GB", "SI: kB, MB, GB"],
    "numbersEU", ["1.234,56 (EU)", "1.234,56 (UE)"],
    "numbersUS", ["1,234.56 (US)", "1,234.56 (EUA)"],
    "scaleSystem", ["System", "Sistema"],
    "scaleCustom", ["Custom…", "Personalizada…"],
    "tipScale", ["Interface scale. System: the scale of Windows ({}%). The others ignore the scale of Windows.", "Escala da interface. Sistema: a escala do Windows ({}%). As outras ignoram a escala do Windows."],
    "dlgScaleTitle", ["Interface scale", "Escala da interface"],
    "dlgScaleText", ["Scale in percent, from {} to {}.`nThe largest that fits on this screen is {}%.", "Escala em porcentagem, de {} a {}.`nA maior que cabe nesta tela é {}%."],
    "askScaleFit", ["At {}% the window does not fit on this screen. The largest scale that fits is {}%.`n`nUse this one?", "Em {}% a janela não cabe nesta tela. A maior escala que cabe é {}%.`n`nUsar essa?"],
    "sbScale", ["Interface scale: {}%.", "Escala da interface: {}%."],
    "sbScaleFit", ["The chosen scale ({}%) does not fit on this screen: using {}%.", "A escala escolhida ({}%) não cabe nesta tela: usando {}%."],
    "sbFormat", ["Format: {} · {}.", "Formato: {} · {}."],
    "lblChecksums", ["Checksums:", "Checksums:"],
    "chkInternalSum", ["Internal ___checksums file", "Arquivo ___checksums interno"],
    "chkExternalSum", ["External sidecar", "Sidecar externo"],
    "lblAlgorithm", ["Algorithm:", "Algoritmo:"],
    "lblSidecarWhen", ["Sidecar when", "Sidecar quando"],
    "sizeUnpacked", ["unpacked size", "tam. descompactado"],
    "sizePacked", ["archive size", "tam. do arquivo"],
    "lblBetween", ["between", "entre"],
    "sizeCueNone", ["no limit", "sem limite"],

    "colStatus", ["Status", "Situação"],
    "colPath", ["Archive", "Arquivo"],
    "colType", ["Type", "Tipo"],
    "colSymlink", ["Symlink", "Symlink"],
    "isSymlink", ["Symlink", "Symlink"],
    "tipFitColumns", ["Fit all columns", "Ajustar todas as colunas"],
    "colSize", ["Size", "Tamanho"],
    "colUnpacked", ["Unpacked", "Descompactado"],
    "colRatio", ["Ratio", "Taxa"],
    "colMethod", ["Method", "Método"],
    "colLevel", ["Level", "Nível"],
    "colProtection", ["Protection", "Proteção"],
    "colPassword", ["Password", "Senha"],
    "colSource", ["Password from", "Origem da senha"],
    "colArcDate", ["Date modified", "Data de modificação"],
    "colNewest", ["Newest item", "Item mais novo"],
    "colCloudMd5", ["Cloud MD5", "MD5 da nuvem"],
    "colPlace", ["Content", "Conteúdo"],
    "placeCached", ["On this PC (cached)", "Neste PC (em cache)"],
    "placeOnline", ["Only in the cloud", "Só na nuvem"],
    "colDelta", ["Δ newest", "Δ mais novo"],
    "colDeltaMeta", ["Δ metadata", "Δ metadados"],
    "colDeltaDoc", ["Δ document", "Δ documento"],
    "colDeltaSig", ["Δ signature", "Δ assinatura"],
    "colInternal", ["Internal checksum", "Checksum interno"],
    "colSidecar", ["External checksum", "Checksum externo"],
    "colIntegrity", ["Integrity", "Integridade"],
    "colNames", ["Name warnings", "Avisos de nomes"],
    "colLinks", ["Hard links", "Hard links"],
    "colDuplicate", ["Duplicate of", "Duplicado de"],
    "colSigDate", ["Signature date", "Data da assinatura"],
    "colDateSource", ["Date source", "Origem da data"],
    "colFilesIn", ["Files", "Arquivos"],
    "colFoldersIn", ["Folders", "Pastas"],
    "colFile", ["File", "Arquivo"],
    "colMetaDate", ["Metadata date", "Data dos metadados"],
    "colDocDate", ["Document date", "Data do documento"],

    "modeArchives", ["Archives", "Compactados"],
    "modeMicrosoft", ["Microsoft execs and packs", "Execs e pacotes Microsoft"],
    "modeAndroid", ["Android packages", "Pacotes Android"],
    "modeDocuments", ["Documents", "Documentos"],
    "modeAnyFile", ["Any file", "Qualquer tipo"],
    "colSumFile", ["Checksum file", "Arquivo de checksum"],
    "btnSplitList", ["Split / join list…", "Dividir / juntar…"],
    "menuSplitFiles", ["Sidecar for each checked file", "Sidecar para cada arquivo marcado"],
    "menuSplitSize", ["Split by file size…", "Separar por tamanho de arquivo…"],
    "menuJoinSize", ["Join lists split by size…", "Juntar listas separadas por tamanho…"],
    "dlgSizeTitle", ["Split checksum list by file size", "Separar lista de checksum por tamanho de arquivo"],
    "dlgSizeIntro", ["Each checked list becomes several, one per range of file size, beside it. Nothing is hashed again.", "Cada lista marcada vira várias, uma por faixa de tamanho de arquivo, ao lado dela. Nenhum hash é calculado de novo."],
    "lblSizeLimits", ["Size limits (up to):", "Limites (até):"],
    "lblSizeLimitsHint", ["separated by spaces, e.g. 1m 16m 128m 1g; larger files get a list of their own", "separados por espaço, ex.: 1m 16m 128m 1g; os maiores ficam em uma lista só deles"],
    "lblSizeExample", ["Names: {}  …  {}", "Nomes: {}  …  {}"],
    "lblSizeInvalid", ["Type at least one size, such as 1m or 500k.", "Digite pelo menos um tamanho, como 1m ou 500k."],
    "rangeUnknown", ["unknown size", "tamanho desconhecido"],
    "colSizeParts", ["Parts", "Partes"],
    "colLines", ["Lines", "Linhas"],
    "chkDeleteList", ["Afterwards, move the full list to the Recycle Bin", "Depois, mandar a lista inteira para a Lixeira"],
    "btnSplitNow", ["Split", "Separar"],
    "dlgJoinTitle", ["Join checksum lists split by size", "Juntar listas de checksum separadas por tamanho"],
    "dlgJoinIntro", ["The parts of each checked list become one list again.", "As partes de cada lista marcada voltam a ser uma lista só."],
    "colJoined", ["List to make", "Lista a criar"],
    "colNow", ["The full list now", "A lista inteira hoje"],
    "joinNew", ["does not exist: created", "não existe: será criada"],
    "joinSame", ["exists, already complete", "existe e já está completa"],
    "joinBackup", ["exists: joined too, old one kept as backup", "existe: entra junto, a antiga fica de backup"],
    "chkDeleteParts", ["Afterwards, move the parts to the Recycle Bin", "Depois, mandar as partes para a Lixeira"],
    "btnJoinNow", ["Join", "Juntar"],
    "sbReadingSizes", ["Reading file sizes — {} of {} — {}", "Lendo os tamanhos — {} de {} — {}"],
    "sbNoListRead", ["No list could be used.", "Nenhuma lista pôde ser usada."],
    "sbSizeSplit", ["Lists split: {} · parts created: {} · full lists removed: {} · errors: {}", "Listas separadas: {} · partes criadas: {} · listas inteiras retiradas: {} · erros: {}"],
    "sbSizeJoin", ["Lists joined: {} · parts removed: {} · errors: {}", "Listas juntadas: {} · partes retiradas: {} · erros: {}"],
    "errsSizeSplit", ["Lists that could not be split", "Listas que não puderam ser separadas"],
    "errsSizeJoin", ["Lists that could not be joined", "Listas que não puderam ser juntadas"],
    "errListInvalid", ["{} line(s) not understood: correct the list first", "{} linha(s) não reconhecida(s): corrija a lista antes"],
    "errPartsExist", ["it already has parts ({}): join them or delete them first", "ela já tem partes ({}): junte ou apague as partes antes"],
    "errOneRange", ["all its files are in the same size range", "todos os arquivos dela estão na mesma faixa de tamanho"],
    "errJoinConflict", ["{}: different hashes, {} in {} and {} in {}", "{}: hashes diferentes, {} em {} e {} em {}"],
    "ctxNoRead", ["Do not read checksum file (filter !!)", "Não ler o arquivo de checksum (filtro !!)"],
    "errSumOther", ["its checksum files list different {} hashes: verify it first", "os arquivos de checksum citam hashes {} diferentes: confira antes"],
    "errSumLength", ["the hash listed in {} is not valid for its algorithm", "o hash citado em {} não é válido para o algoritmo"],
    "errSumWrong", ["the file does not match the hash listed in {}", "o arquivo não bate com o hash citado em {}"],
    "ctxInclude", ["Filters: include", "Filtros: incluir"],
    "ctxExclude", ["Filters: exclude", "Filtros: excluir"],
    "ctxRuleName", ["Name:   {}", "Nome:   {}"],
    "ctxRuleExt", ["Extension:   {}", "Extensão:   {}"],
    "ctxRuleDir", ["Folder:   {}", "Pasta:   {}"],
    "ctxRuleSum", ["Checksum file:   {}", "Arquivo de checksum:   {}"],
    "sbRuleAdded", ["Filter added: {} · rows taken off the list: {}. Scan again to list files the filters now allow.", "Filtro adicionado: {} · linhas retiradas da lista: {}. Varra de novo para listar arquivos que os filtros agora permitem."],
    "btnSumDate", ["Date checksum file…", "Datar checksum…"],
    "menuDateFile", ["Date of the checked file", "Data do arquivo marcado"],
    "menuDateNewest", ["Newest date among the files of each list…", "Data mais recente entre os arquivos de cada lista…"],
    "dlgDateTitle", ["Date checksum lists by their newest file", "Datar listas de checksum pelo arquivo mais recente"],
    "dlgDateIntro", ["Modified = the newest modified date of the files each list names. Created = the creation date they all share, else the one of the folder.", "Modificação = a data de modificação mais recente dos arquivos que cada lista cita. Criação = a data de criação igual em todos eles, senão a da pasta."],
    "colDateFiles", ["Files found", "Achados"],
    "colDateLeft", ["Left out", "De fora"],
    "colDateNow", ["Modified now", "Modificação atual"],
    "colDateNew", ["New modified date", "Nova modificação"],
    "colDateCreated", ["New creation date", "Nova criação"],
    "colDateReason", ["Reason", "Motivo"],
    "colDateFile", ["File", "Arquivo"],
    "dateSame", ["{} (same)", "{} (igual)"],
    "lblLeftNone", ["No file was left out: every file of the checked lists counts.", "Nenhum arquivo ficou de fora: todos os arquivos das listas marcadas contam."],
    "lblLeftSome", ["Files left out of the checked lists: {}. Continue with the newest date among the files found, or cancel?", "Arquivos que ficaram de fora nas listas marcadas: {}. Continuar com a data mais recente entre os encontrados, ou cancelar?"],
    "leftFilter", ["Left out by the filters", "Fora pelos filtros"],
    "leftSize", ["Outside the size range of the scan", "Fora da faixa de tamanho da varredura"],
    "leftLines", ["{} line(s) of the list not understood", "{} linha(s) da lista não entendida(s)"],
    "btnDateNow", ["Set date", "Aplicar data"],
    "btnDateAnyway", ["Continue without them", "Continuar sem eles"],
    "sbReadingDates", ["Reading dates — {} of {} — {}", "Lendo as datas — {} de {} — {}"],
    "sbNoListToDate", ["No checksum list with several files here: the scan already dates the sidecars of one file.", "Nenhuma lista de checksum com vários arquivos aqui: a varredura já data os sidecars de um arquivo só."],
    "sbListsDated", ["Lists dated by their newest file: {} · errors: {}", "Listas datadas pelo arquivo mais recente: {} · erros: {}"],
    "ctxSumDate", ["Give this file's date to {}", "Aplicar a data deste arquivo em {}"],
    "sbSumDated", ["Date of {} given to: {}", "Data de {} aplicada em: {}"],
    "errsSumDate", ["Checksum files whose date could not be set", "Arquivos de checksum cuja data não pôde ser ajustada"],
    "btnVerifySums", ["Verify hashes", "Conferir hashes"],
    "btnUpdateSums", ["Update hash…", "Atualizar hash…"],
    "dlgUpdateTitle", ["Update hash", "Atualizar hash"],
    "dlgUpdateIntro", ["{} listed hash(es) do not match the file. If you did not change a file yourself, a different hash may mean that it is damaged: leave it unchecked.`nThe old checksum file is kept beside the new one, with its date and time after the extension."
        , "{} hash(es) da lista não batem com o arquivo. Se você não alterou o arquivo, o hash diferente pode ser sinal de que ele está corrompido: deixe desmarcado.`nO arquivo de checksum antigo fica ao lado do novo, com a data e a hora dele depois da extensão."],
    "chkListMissing", ["List checksums without related file", "Listar checksums sem o arquivo"],
    "btnAddToList", ["Add to list…", "Pôr na lista…"],
    "btnRemoveListed", ["Remove from list…", "Tirar da lista…"],
    "dlgAddTitle", ["Add to checksum list", "Acrescentar à lista de checksum"],
    "dlgAddIntro", ["{} checked file(s) without checksum. A list can take the files of its own folder and subfolders. Add them to:"
        , "{} arquivo(s) marcado(s) sem checksum. Uma lista pode receber os arquivos da pasta dela e das subpastas. Acrescentar em:"],
    "btnAddNow", ["Add", "Acrescentar"],
    "colListed", ["Lines now", "Linhas hoje"],
    "colTakes", ["Files to add", "Arquivos a entrar"],
    "takesOf", ["{} of {}", "{} de {}"],
    "msgNoList", ["There is no checksum list in the folders of the checked files, nor in the folders above them up to the scanned one.`n`nUse `"Checksum sidecar…`" to make one."
        , "Não há lista de checksum nas pastas dos arquivos marcados, nem nas pastas acima delas até a pasta varrida.`n`nUse `"Criar sidecar…`" para criar uma."],
    "sbSumsAdded", ["Files added: {} to {} · errors: {} · backup: {}", "Arquivos acrescentados: {} em {} · erros: {} · backup: {}"],
    "errsSumAdd", ["Files that could not be added", "Arquivos que não puderam ser acrescentados"],
    "errSumName", ["its name cannot be written in the format of this list", "o nome dele não pode ser escrito no formato desta lista"],
    "dlgRemoveTitle", ["Remove from the checksum files", "Tirar dos arquivos de checksum"],
    "dlgRemoveIntro", ["{} line(s), {} of them of files that still exist. The checked ones leave the checksum files; the files themselves are not touched.`nEach old checksum file is kept beside the new one, with its date and time after the extension. When no line is left, only that backup stays."
        , "{} linha(s), {} delas de arquivos que ainda existem. As marcadas saem dos arquivos de checksum; os arquivos em si não são tocados.`nCada arquivo de checksum antigo fica ao lado do novo, com a data e a hora dele depois da extensão. Se não sobrar nenhuma linha, fica só esse backup."],
    "btnRemoveNow", ["Remove", "Tirar"],
    "sbSumsRemoved", ["Lines removed: {} · errors: {} · backup: {}", "Linhas retiradas: {} · erros: {} · backup: {}"],
    "errsSumRemove", ["Lines that could not be removed", "Linhas que não puderam ser retiradas"],
    "btnUpdateNow", ["Update", "Atualizar"],
    "colOldHash", ["Old hash (listed)", "Hash antigo (da lista)"],
    "colNewHash", ["New hash (of the file)", "Hash novo (do arquivo)"],
    "sbSumsUpdated", ["Hashes updated: {} · errors: {} · backup: {}", "Hashes atualizados: {} · erros: {} · backup: {}"],
    "sbSumsAlreadyOk", ["Nothing to update: files that already match: {} · errors: {}.", "Nada a atualizar: arquivos que já batem: {} · erros: {}."],
    "errsSumUpdate", ["Hashes that could not be updated", "Hashes que não puderam ser atualizados"],
    "errSumChanged", ["some lines are no longer the same as when it was read: scan again", "algumas linhas não são mais as que foram lidas: varra de novo"],
    "errSumEncoding", ["its text encoding cannot be kept, not changed", "não dá para manter a codificação do texto, não foi alterado"],
    "btnCheckBadSums", ["Wrong hash", "Hash errado"],
    "btnCheckNoSums", ["No checksum", "Sem checksum"],
    "btnCheckMissing", ["Missing", "Ausentes"],
    "chkIncludeOnline", ["Include online-only files (cloud)", "Incluir arquivos só na nuvem"],
    "chkCloudSum", ["Use cloud MD5 (Google Drive)", "Usar o MD5 da nuvem (Google Drive)"],
    "sumCloud", ["(cloud)", "(nuvem)"],
    "sbCloudSums", [" {} online-only item(s) checked with the MD5 of the cloud, not read.", " {} item(ns) só na nuvem conferido(s) pelo MD5 da nuvem, sem ler."],
    "stSum_okCloud", ["Hash OK (cloud MD5, not downloaded)", "Hash OK (MD5 da nuvem, sem baixar)"],
    "stSum_badCloud", ["Hash DIFFERENT (cloud MD5)", "Hash DIFERENTE (MD5 da nuvem)"],
    "stSum_todoCloud", ["MD5 OK (cloud); other hashes need a download", "MD5 OK (da nuvem); os outros hashes exigem baixar"],
    "chkFollowDir", ["Follow folder symlinks/junctions", "Seguir symlinks/junctions de pastas"],
    "chkFollowFile", ["Follow file symlinks", "Seguir symlinks de arquivos"],
    "chkIgnoreOutside", ["Ignore links outside the base path", "Ignorar links para fora da pasta base"],
    "chkIgnoreFileLinks", ["Ignore file symlinks", "Ignorar symlinks de arquivos"],
    "sbScanLinksIgnored", [" File symlinks ignored: {}.", " Symlinks de arquivos ignorados: {}."],
    "errLinkTarget", ["{} — link target unreachable", "{} — alvo do link inacessível"],
    "sbScanLinkSkipped", [" {} folder link(s) to folders already scanned: not repeated.", " {} link(s) para pastas já varridas: não repetido(s)."],
    "noteWasLink", ["it was a symlink: only the link was replaced, its target was not touched", "era um symlink: só o link foi substituído, o alvo não foi alterado"],
    "sbScanOnline", [" {} online-only item(s) not read.", " {} item(ns) só na nuvem não lido(s)."],
    "chkListNoSums", ["List files without checksum", "Listar arquivos sem checksum"],
    "stSum_missing", ["File missing", "Arquivo ausente"],
    "stSum_broken", ["Broken link: target missing", "Link quebrado: alvo ausente"],
    "stSum_unfollowed", ["Link not followed: hash not checked", "Link não seguido: hash não conferido"],
    "stSum_unfollowedBroken", ["Link not followed, and broken: target missing", "Link não seguido e quebrado: alvo ausente"],
    "stSum_outside", ["Ignored: link outside the base path", "Ignorado: link para fora da pasta base"],
    "stSum_none", ["No checksum", "Sem checksum"],
    "stSum_ok", ["Hash OK", "Hash OK"],
    "stSum_bad", ["Hash DIFFERENT", "Hash DIFERENTE"],
    "stSum_err", ["Hash not checked: unreadable file or unknown algorithm", "Hash não conferido: arquivo ilegível ou algoritmo desconhecido"],
    "stSum_todo", ["Not checked yet", "Ainda não conferido"],
    "sumOriginal", ["(original)", "(original)"],
    "errSumDiffers", ["the file does not match the hash listed in {}: sidecar not created", "o arquivo não bate com o hash listado em {}: sidecar não criado"],
    "sbSumBroken", [" Broken links: {}.", " Links quebrados: {}."],
    "sbSumOutside", [" Files ignored, links outside the base path: {}.", " Arquivos ignorados, links para fora da pasta base: {}."],
    "sbScanLinkOutside", [" Links outside the base path ignored: {}.", " Links para fora da pasta base ignorados: {}."],
    "sbSumUnfollowed", [" Links not followed: {}.", " Links não seguidos: {}."],
    "sbSumScanDone", ["{} files · hash OK: {} · different: {} · not checked: {} · missing: {} · without checksum: {}."
        , "{} arquivos · hash OK: {} · diferentes: {} · não conferidos: {} · ausentes: {} · sem checksum: {}."],
    "ctxCopyCloudMd5", ["Copy cloud MD5", "Copiar MD5 da nuvem"],
    "menuCloudHas", ["(the cloud already has it)", "(a nuvem já tem)"],
    "sbCloudColumn", ["Columns `"Cloud MD5`" and `"Content`" on.", "Colunas `"MD5 da nuvem`" e `"Conteúdo`" ligadas."],
    "sbCloudListHint", [" Files that no checksum file names are listed only with `"List files without checksum`" on.", " Os arquivos que nenhum checksum cita só aparecem com `"Listar arquivos sem checksum`" ligado."],
    "sbCloudReading", ["Asking the cloud for the MD5 — {} of {}", "Consultando o MD5 da nuvem — {} de {}"],
    "dlgSourceTitle", ["Where do the hashes come from?", "De onde vêm os hashes?"],
    "dlgSourceIntro", ["Google Drive already has the MD5 of {} of the {} checked file(s). Content on this PC: {} file(s). Only in the cloud: {} file(s), {}."
        , "O Google Drive já tem o MD5 de {} dos {} arquivos marcados. Conteúdo neste PC: {} arquivo(s). Só na nuvem: {} arquivo(s), {}."],
    "srcMixed", ["Calculate the MD5 of the files on this PC ({}) and use the one of the cloud for the others: nothing is downloaded.", "Calcular o MD5 dos arquivos que estão neste PC ({}) e usar o da nuvem para os outros: nada é baixado."],
    "srcCloud", ["Use the MD5 of the cloud: nothing is read or downloaded.", "Usar o MD5 da nuvem: nada é lido nem baixado."],
    "srcCloudInstead", ["Make MD5 instead of {}, from the cloud: nothing is read or downloaded.", "Gerar MD5 em vez de {}, a partir da nuvem: nada é lido nem baixado."],
    "srcCloudLeftOut", ["{} file(s) without an MD5 there are left out and listed at the end.", "{} arquivo(s) sem MD5 lá ficam de fora e são listados no fim."],
    "srcContent", ["Calculate {} from the content of the files.", "Calcular {} a partir do conteúdo dos arquivos."],
    "srcDownload", ["This downloads the {} file(s) that are only in the cloud: {}.", "Isso baixa os {} arquivo(s) que estão só na nuvem: {}."],
    "srcSkipped", ["{} online-only file(s) give an error: `"Include online-only files`" is off (downloading them: {}).", "{} arquivo(s) só na nuvem darão erro: `"Incluir arquivos só na nuvem`" está desligado (baixar seriam {})."],
    "errNoCloudMd5", ["the cloud has no MD5 for it (Google Docs file, not uploaded yet, or not on Google Drive): left out", "a nuvem não tem MD5 dele (documento do Google, ainda não enviado, ou fora do Google Drive): ficou de fora"],
    "errCloudOnlyMd5", ["the cloud gives only MD5: its lines of other algorithms were not updated", "a nuvem só fornece MD5: as linhas dele em outros algoritmos não foram atualizadas"],
    "colNewHashCloud", ["New hash (of the cloud)", "Hash novo (da nuvem)"],
    "ctxCopyHash", ["Copy {} hash", "Copiar hash {}"],
    "ctxShowSumFile", ["Show checksum file in Explorer", "Mostrar arquivo de checksum no Explorer"],
    "btnModeHelp", ["?", "?"],
    "btnModeExt", ["+", "+"],
    "dlgExtTitle", ["Extra extensions: {}", "Extensões adicionais: {}"],
    "dlgExtText", ["More extensions for this mode, separated by spaces or lines (e.g. jar xpi). They are read only as formats this mode already handles, chosen by the file's content; anything else is listed as invalid.", "Mais extensões para este modo, separadas por espaços ou linhas (ex.: jar xpi). Elas só são lidas como formatos que este modo já trata, escolhidos pelo conteúdo do arquivo; o resto aparece como inválido."],
    "dlgOk", ["OK", "OK"],
    "dlgCancel", ["Cancel", "Cancelar"],
    "sbExtSaved", ["Extra extensions saved: {}. Press Scan.", "Extensões adicionais salvas: {}. Clique em Varrer."],
    "sbExtNone", ["(none)", "(nenhuma)"],
    "tipExtraExt", ["* Extra extensions: {}", "* Extensões adicionais: {}"],
    "helpExtra", ["* Extra extensions (button +, read by content as the formats above): {}", "* Extensões adicionais (botão +, lidas pelo conteúdo como os formatos acima): {}"],
    "btnMakeSums", ["Checksum sidecar…", "Criar sidecar…"],
    "sbSidecarsMade", ["Sidecars created: {} · already existed: {} · errors: {}.", "Sidecars criados: {} · já existiam: {} · erros: {}."],
    "errsSidecars", ["Sidecars that could not be created", "Sidecars que não puderam ser criados"],
    "dlgGroupTitle", ["Checksum sidecar — {}", "Sidecar de checksum — {}"],
    "dlgGroupIntro", ["{} files checked. Make:", "{} arquivos marcados. Criar:"],
    "grpOnePerFile", ["One sidecar per file, next to each file", "Um sidecar por arquivo, ao lado de cada arquivo"],
    "grpAllBase", ["One for all, paths relative to the scanned folder:`n{}", "Um para todos, caminhos relativos à pasta varrida:`n{}"],
    "grpAllCommon", ["One for all, paths relative to their common folder:`n{}", "Um para todos, caminhos relativos à pasta comum:`n{}"],
    "grpPerFolder", ["One per folder, saved in each folder (named after it): {} file(s)", "Um por pasta, salvo em cada pasta (com o nome dela): {} arquivo(s)"],
    "btnOk", ["OK", "OK"],
    "errSumExists", ["already exists, kept as it is", "já existe, mantido como está"],
    "lblInnerRules", ["Inside archives:", "Dentro dos arq.:"],
    "errInnerDelete", ["could not delete {} (`"Inside archives`" rules): {}", "não foi possível apagar {} (regras de `"Dentro dos arquivos`"): {}"],
    "errInnerAllOut", ["the `"Inside archives`" rules leave nothing to recompress", "as regras de `"Dentro dos arquivos`" não deixam nada para recompactar"],
    "noteInnerOut", ["{} item(s) inside left out by the rules", "{} item(ns) internos deixados de fora pelas regras"],
    "innerListHead", ["ArchiveRepacker {}: items of {} left out of the recompressed archive {} by the `"Inside archives`" rules:", "ArchiveRepacker {}: itens de {} deixados de fora do arquivo recompactado {} pelas regras de `"Dentro dos arquivos`":"],
    "sbModeChanged", ["Mode: {}. Press Scan.", "Modo: {}. Clique em Varrer."],
    "modeHelp1", ["Archives.`n`nPasswords, compression level, newest item inside, checksums, duplicates and recompression (7z Ultra, Fastest or Store; ZIP Maximum, Fastest or Store). This is the only mode with passwords and recompression.`n`nSelf-extracting files (SFX) made with 7-Zip, WinRAR, WinZip and the like are recognized by their content; other .exe files are not listed. Setting their date does not change their content: it can be the newest item's or, in signed ones, the signature's. Recompressed, they become a plain 7z or ZIP, without the self-extracting program and its settings.`n`nDisc images, CAB and tar files only get the date of their newest item: they are never recompressed.`n`nExtensions:`n{}",
        "Compactados.`n`nSenhas, nível de compressão, item mais novo de dentro, checksums, duplicados e recompactação (7z Ultra, Mais rápido ou Store; ZIP Máximo, Mais rápido ou Store). É o único modo com senhas e recompactação.`n`nOs autoextraíveis (SFX) feitos com 7-Zip, WinRAR, WinZip e similares são reconhecidos pelo conteúdo; os outros .exe não são listados. Ajustar a data não altera o conteúdo deles: pode ser a do item mais novo ou, nos assinados, a da assinatura. Recompactados, viram um 7z ou ZIP comum, sem a parte executável e as configurações dela.`n`nImagens de disco, CABs e tars só recebem a data do item mais novo: nunca são recompactados.`n`nExtensões:`n{}"],
    "modeHelp2", ["Microsoft executables and packages.`n`nSignature date: explicit timestamp (RFC 3161 or countersignature), else the signer's signing time; with several signatures, the oldest. The signature is not validated.`nMetadata date (packages only): newest date of the package's description files (AppxManifest.xml, AppxBlockMap.xml, AppxSignature.p7x, the .xml/.txt/.inf/.cat of a CAB/MSU) or the MSI summary information (last saved); never the newest file inside.`nUnsigned PE and PowerShell files get no date.`n`nExtensions:`n{}",
        "Executáveis e pacotes Microsoft.`n`nData da assinatura: carimbo de tempo explícito (RFC 3161 ou contra-assinatura), senão a hora da assinatura do assinante; com várias assinaturas, a mais antiga. A assinatura não é validada.`nData dos metadados (só pacotes): a mais recente dos arquivos de descrição do pacote (AppxManifest.xml, AppxBlockMap.xml, AppxSignature.p7x, os .xml/.txt/.inf/.cat de um CAB/MSU) ou as informações de resumo do MSI (último salvamento); nunca o arquivo mais novo de dentro.`nArquivos PE e PowerShell sem assinatura ficam sem data.`n`nExtensões:`n{}"],
    "modeHelp3", ["Android packages.`n`nSignature date: timestamp or signing time of the v1 signature (META-INF\*.RSA/DSA/EC), when it has one (most have none; v2/v3 signatures carry no date).`nMetadata date: newest date of the package's description files (AndroidManifest.xml, META-INF\MANIFEST.MF, *.SF/*.RSA, BundleConfig.pb, base\manifest\…); the fixed build dates 1981-01-01 and 2008-01-01 are ignored.`n`nExtensions:`n{}",
        "Pacotes Android.`n`nData da assinatura: carimbo de tempo ou hora da assinatura v1 (META-INF\*.RSA/DSA/EC), quando houver (a maioria não tem; as assinaturas v2/v3 não têm data).`nData dos metadados: a mais recente dos arquivos de descrição do pacote (AndroidManifest.xml, META-INF\MANIFEST.MF, *.SF/*.RSA, BundleConfig.pb, base\manifest\…); as datas fixas de build 1981-01-01 e 2008-01-01 são ignoradas.`n`nExtensões:`n{}"],
    "modeHelp4", ["Documents.`n`nSignature date: timestamp, else signing time (PDF signature /M, Office SignatureTime / XAdES SigningTime, ODF signature date).`nDocument date: last modified date written in the document (PDF /ModDate or XMP ModifyDate, the latest one; docProps\core.xml; meta.xml; OLE summary information of DOC/XLS/PPT); the creation date only when there is no modified date. Never the newest file inside.`nPDFs whose metadata is only inside compressed object streams show no document date.`n`nExtensions:`n{}",
        "Documentos.`n`nData da assinatura: carimbo de tempo, senão a hora da assinatura (/M da assinatura do PDF, SignatureTime / SigningTime XAdES do Office, data da assinatura ODF).`nData do documento: a última data de modificação gravada no documento (/ModDate ou ModifyDate XMP do PDF, a mais recente; docProps\core.xml; meta.xml; informações de resumo OLE de DOC/XLS/PPT); a data de criação só quando não há data de modificação. Nunca o arquivo mais novo de dentro.`nPDFs cujos metadados estão só em fluxos de objetos compactados ficam sem data do documento.`n`nExtensões:`n{}"],
    "modeHelp5", ["Any file that has a checksum.`n`nThe scan reads the checksum files (.sfv, .md5, .sha1, .sha256, .sha512, .sha3-256, .sha3-512, .blake3, .xxh3, .xxh128), sidecars and lists, and shows each file they name, whatever its extension.`n`nWith `"Check external checksum files`" the hashes are checked during the scan; `"Verify hashes`" checks the checked rows. Files that no longer exist are shown in red, except the original of a recompressed archive, when the comment at the top of the checksum file names it.`n`n`"Date checksum file…`" gives the checksum files that name the one checked file its dates, or dates each list by the newest of its files, telling which ones were left out and why. `"Split / join list…`" uses the hashes the lists already have, without hashing again: it writes a sidecar beside each checked file, splits a list into several by file size, or joins those again.`n`n`"Update hash…`" hashes the checked files again and, after you confirm, replaces only their lines in the checksum files; the old checksum file is kept beside it with its date and time after the extension.`n`n`"Add to list…`" hashes the checked files without checksum and adds them to a list of their folder or of a folder above. `"Remove from list…`" takes the checked files, missing or not, out of the checksum files, and never touches the files themselves. The `"Missing`" button checks the ones that no longer exist; `"List checksums without related file`" shows them. Both keep the same backup.`n`n`"List files without checksum`" also lists the other files, for example to make their sidecars. The filters match the file or its checksum file."
        , "Qualquer arquivo que tenha checksum.`n`nA varredura lê os arquivos de checksum (.sfv, .md5, .sha1, .sha256, .sha512, .sha3-256, .sha3-512, .blake3, .xxh3, .xxh128), sidecars e listas, e mostra cada arquivo que eles citam, seja qual for a extensão.`n`nCom `"Verificar arquivos de checksum externos`" os hashes são conferidos na varredura; `"Conferir hashes`" confere as linhas marcadas. Arquivos que não existem mais aparecem em vermelho, exceto o original de um arquivo recompactado, quando o comentário no topo do arquivo de checksum cita ele.`n`n`"Datar checksum…`" aplica as datas do único arquivo marcado aos arquivos de checksum que o citam, ou data cada lista pelo mais recente dos arquivos dela, avisando quais ficaram de fora e por quê. `"Dividir / juntar…`" usa os hashes que as listas já têm, sem calcular de novo: cria um sidecar ao lado de cada arquivo marcado, separa uma lista em várias por tamanho de arquivo ou junta essas de novo.`n`n`"Atualizar hash…`" calcula de novo o hash dos arquivos marcados e, depois que você confirma, troca só as linhas deles nos arquivos de checksum; o arquivo de checksum antigo fica ao lado, com a data e a hora dele depois da extensão.`n`n`"Pôr na lista…`" calcula o hash dos arquivos marcados sem checksum e acrescenta em uma lista da pasta deles ou de uma pasta acima. `"Tirar da lista…`" tira dos arquivos de checksum os arquivos marcados, ausentes ou não, e nunca mexe nos arquivos em si. O botão `"Ausentes`" marca os que não existem mais; `"Listar checksums sem o arquivo`" mostra eles. Os dois guardam o mesmo backup.`n`n`"Listar arquivos sem checksum`" lista também os outros arquivos, por exemplo para criar os sidecars deles. Os filtros valem para o arquivo ou para o arquivo de checksum."],
    "kind_archive", ["Archives", "Compactados"],
    "kind_volumes", ["Volume sets", "Conjuntos de volumes"],
    "kind_sfx", ["Self-extracting archives (SFX)", "Autoextraíveis (SFX)"],
    "kind_disc", ["Disc images", "Imagens de disco"],
    "kind_cabinet", ["Cabinet", "Cabinet"],
    "kind_tar", ["Tar, plain or compressed", "Tar, puro ou compactado"],
    "kind_pe", ["PE binaries (Authenticode)", "Binários PE (Authenticode)"],
    "kind_ps", ["PowerShell", "PowerShell"],
    "kind_msi", ["Windows Installer", "Windows Installer"],
    "kind_cab", ["CAB / Windows Update (MSU)", "CAB / Windows Update (MSU)"],
    "kind_cat", ["Security catalogs", "Catálogos de segurança"],
    "kind_appx", ["MSIX / AppX", "MSIX / AppX"],
    "kind_apk", ["Android", "Android"],
    "kind_pdf", ["PDF", "PDF"],
    "kind_ooxml", ["Office Open XML", "Office Open XML"],
    "kind_ole", ["Legacy Office (OLE compound file)", "Office legado (arquivo composto OLE)"],
    "kind_odf", ["OpenDocument", "OpenDocument"],
    "btnSetSigDate", ["Set signature date", "Data da assinatura"],
    "btnSetMetaDate", ["Set metadata date", "Data dos metadados"],
    "btnSetDocDate", ["Set document date", "Data do documento"],
    "btnCheckSigned", ["Signed", "Assinados"],
    "btnCheckUnsigned", ["Unsigned", "Sem assinatura"],
    "stSigned", ["Signed", "Assinado"],
    "stSignedNoDate", ["Signed, no date", "Assinado, sem data"],
    "stUnsigned", ["Not signed", "Sem assinatura"],
    "stNoDate", ["no date", "sem data"],
    "sigTimestamp", ["Timestamp (RFC 3161)", "Carimbo de tempo (RFC 3161)"],
    "sigCounter", ["Timestamp (countersignature)", "Carimbo de tempo (contra-assinatura)"],
    "sigSigningTime", ["Signing time (signer's clock)", "Hora da assinatura (relógio do assinante)"],
    "sigPdfM", ["PDF signature time (/M)", "Hora da assinatura do PDF (/M)"],
    "sigXmlTime", ["Signature time (XML)", "Hora da assinatura (XML)"],
    "sigCount", ["{} signatures", "{} assinaturas"],
    "metaPackage", ["Package description files (no time zone)", "Arquivos de descrição do pacote (sem fuso)"],
    "dlgMetaZoneTitle", ["Metadata date without time zone", "Data dos metadados sem fuso"],
    "dlgMetaZoneIntro", ["{}`n`nThe package stores the date of its description files with no time zone (the clock of the machine that built it). How should it be read?", "{}`n`nO pacote guarda a data dos arquivos de descrição sem fuso (o relógio da máquina que o montou). Como ela deve ser lida?"],
    "dlgMetaZoneSig", ["Signature ({}):", "Assinatura ({}):"],
    "dlgMetaZoneStored", ["Metadata as stored:", "Metadados como estão:"],
    "dlgMetaZoneUtc", ["Metadata as UTC:", "Metadados como UTC:"],
    "dlgMetaZoneGuess", ["Metadata in {} (probable zone):", "Metadados em {} (fuso provável):"],
    "dlgMetaZoneGap", ["{} s from the signature", "{} s da assinatura"],
    "dlgMetaZoneNoSig", ["(not signed: no probable zone)", "(sem assinatura: sem fuso provável)"],
    "btnZoneStored", ["As stored", "Como está"],
    "btnZoneUtc", ["As UTC", "Como UTC"],
    "btnZoneGuess", ["Probable zone", "Fuso provável"],
    "btnZoneSkip", ["Skip", "Pular"],
    "btnZoneStop", ["Stop", "Parar"],
    "hintZoneUtc", ["Hint: the metadata seems to have been written in UTC ({} s from the signature). Suggested: As UTC.", "Dica: os metadados parecem ter sido gravados em UTC ({} s da assinatura). Sugerido: Como UTC."],
    "hintZoneLocal", ["Hint: the metadata seems to have been written in this computer's time zone ({} s from the signature). Suggested: As stored.", "Dica: os metadados parecem ter sido gravados no fuso deste computador ({} s da assinatura). Sugerido: Como está."],
    "hintZoneOther", ["Hint: the metadata seems to have been written in {} ({} s from the signature). Suggested: Probable zone.", "Dica: os metadados parecem ter sido gravados em {} ({} s da assinatura). Sugerido: Fuso provável."],
    "hintZoneUnclear", ["Hint: no clear time zone: in any zone the metadata is {} min away from the signature. Compare the dates yourself.", "Dica: sem fuso claro: em qualquer fuso os metadados ficam a {} min da assinatura. Compare as datas."],
    "hintZoneNoSig", ["Hint: the package is not signed, so there is nothing to compare with.", "Dica: o pacote não é assinado, então não há com o que comparar."],
    "chkZoneAll", ["Same choice for the remaining {} item(s)", "Mesma escolha para os {} item(ns) restante(s)"],
    "metaSummary", ["Summary information: last saved", "Informações de resumo: último salvamento"],
    "metaSummaryCreated", ["Summary information: created", "Informações de resumo: criação"],
    "metaDocModified", ["Document: last modified", "Documento: última modificação"],
    "metaDocCreated", ["Document: created (no modified date)", "Documento: criação (sem data de modificação)"],
    "errNotPe", ["Not a PE file", "Não é um arquivo PE"],
    "errBadCertTable", ["Damaged certificate table", "Tabela de certificados danificada"],
    "errNotFormat", ["Not a valid {} file", "Não é um arquivo {} válido"],
    "sbSigScanDone", ["{} files · {} with signature date · {} signed without date · {} with only a metadata date · {} without date.",
        "{} arquivos · {} com data de assinatura · {} assinados sem data · {} só com data de metadados · {} sem data."],
    "stOkPartial", ["OK (partial: {})", "OK parcial ({})"],
    "partialSigning", ["signer's clock, no timestamp", "relógio do assinante, sem carimbo"],
    "partialMetadata", ["metadata date", "data dos metadados"],
    "partialDocument", ["document date", "data do documento"],
    "stNoTimestamp", ["no timestamp", "sem carimbo"],
    "chkHideInvalid", ["Hide invalid", "Ocultar inválidos"],
    "chkHideOk", ["Hide already OK", "Ocultar já OK"],
    "lblScanSize", ["Size:", "Tamanho:"],
    "lblScanJobs", ["Jobs:", "Tarefas:"],
    "lblScanParallel", ["up to", "até"],
    "diskSsd", ["SSD", "SSD"],
    "diskHdd", ["HD", "HD"],
    "diskNet", ["Network", "Rede"],
    "diskCloud", ["Cloud", "Nuvem"],
    "diskUnknown", ["SSD or HD?", "SSD ou HD?"],
    "diskTesting", ["Testing the drive…", "Medindo a unidade…"],
    "tipDiskNow", ["Measured now ({}): access time (scattered 4 KiB reads) and sequential read speed.", "Medido agora ({}): tempo de acesso (leituras de 4 KiB espalhadas) e velocidade de leitura sequencial."],
    "tipDiskSaved", ["Remembered from the INI, measured on {}: access time (scattered 4 KiB reads) and sequential read speed. The button beside it measures again.", "Lembrado do INI, medido em {}: tempo de acesso (leituras de 4 KiB espalhadas) e velocidade de leitura sequencial. O botão ao lado mede de novo."],
    "lblDateOffset", ["Time offset:", "Offset de tempo:"],
    "cueDateOffset", ["none", "nenhum"],
    "tipDateOffset", ["Added to the dates that are set and compared: {}", "Somado às datas aplicadas e comparadas: {}"],
    "offsetHelpTitle", [" — offset", " — offset"],
    "offsetHelpNow", ["In the field now: {}  =  {}", "No campo agora: {}  =  {}"],
    "offsetHelp", ["The offset is a time added to the dates. Up to four numbers, all optional:`n`n"
        . "        days  hours:minutes:seconds`n`n"
        . "• One number alone is hours; two with `":`" are hours:minutes; three are hours:minutes:seconds.`n"
        . "• Days come before the time, with a `"d`" or just a space after them. Days alone need the `"d`".`n"
        . "• An empty place is the same as zero.`n"
        . "• A sign (+ or -) holds from its number on, until the next sign, even in front of a zero. With no sign at all, the offset is positive.`n`n"
        . "Examples:`n"
        . "3`t`t3 hours`n"
        . "-3:30`t`tminus 3 hours and 30 minutes`n"
        . "3::15`t`t3 hours and 15 seconds`n"
        . ":20`t`t20 minutes`n"
        . "-0:20`t`tminus 20 minutes`n"
        . "2d`t`t2 days`n"
        . "1 -3`t`t1 day minus 3 hours (the same as 1d -3)`n"
        . "+1d -3:+20:15`t1 day, minus 3 hours, plus 20 minutes and 15 seconds",
        "O offset é um tempo somado às datas. Até quatro números, todos opcionais:`n`n"
        . "        dias  horas:minutos:segundos`n`n"
        . "• Um número sozinho é horas; dois com `":`" são horas:minutos; três são horas:minutos:segundos.`n"
        . "• Os dias vêm antes do horário, com um `"d`" ou só um espaço depois deles. Dias sozinhos precisam do `"d`".`n"
        . "• Um lugar vazio é o mesmo que zero.`n"
        . "• Um sinal (+ ou -) vale do seu número em diante, até o próximo sinal, mesmo na frente de um zero. Sem sinal nenhum, o offset é positivo.`n`n"
        . "Exemplos:`n"
        . "3`t`t3 horas`n"
        . "-3:30`t`tmenos 3 horas e 30 minutos`n"
        . "3::15`t`t3 horas e 15 segundos`n"
        . ":20`t`t20 minutos`n"
        . "-0:20`t`tmenos 20 minutos`n"
        . "2d`t`t2 dias`n"
        . "1 -3`t`t1 dia menos 3 horas (o mesmo que 1d -3)`n"
        . "+1d -3:+20:15`t1 dia, menos 3 horas, mais 20 minutos e 15 segundos"],
    "offsetInvalid", ["not a valid offset", "offset inválido"],
    "sbDatesOffset", [" Time offset: {}.", " Offset de tempo: {}."],
    "tipDiskTest", ["Test the speed of this drive again", "Medir de novo a velocidade desta unidade"],
    "lblScanOrder", ["Order:", "Ordem:"],
    "orderSmall", ["Smallest first", "Menores primeiro"],
    "orderLarge", ["Largest first", "Maiores primeiro"],
    "orderNatural", ["Natural order", "Ordem natural"],
    "stWaiting", ["Waiting for the check…", "Aguardando conferência…"],
    "stChecking", ["Checking…", "Conferindo…"],
    "sbPreparing", ["Preparing {}/{}: {}", "Preparando {}/{}: {}"],
    "sbChecking", ["Checking: {}/{} files · {} running · {} % · {}/s", "Conferindo: {}/{} arquivos · {} em andamento · {} % · {}/s"],
    "sbContentRead", [" Read {} in {} s ({}/s, {} job(s)).", " Lidos {} em {} s ({}/s, {} tarefa(s))."],
    "errScanSize", ["Scan size filter: invalid value or minimum larger than the maximum.", "Filtro de tamanho da varredura: valor inválido ou mínimo maior que o máximo."],
    "dupSameFile", ["{} (same file)", "{} (mesmo arquivo)"],
    "btnCheckDup", ["Duplicates", "Duplicados"],
    "btnDeleteDup", ["Delete duplicates", "Apagar duplicados"],
    "askDeleteDup", ["{} checked duplicate(s) will be removed ({}). Each one is identical to the file named in `"Duplicate of`".`n`nContinue?", "{} duplicado(s) marcado(s) serão removidos ({}). Cada um é idêntico ao arquivo indicado em `"Duplicado de`".`n`nContinuar?"],
    "stDupRemoved", ["Duplicate removed{}", "Duplicado removido{}"],
    "errsDup", ["Duplicates that were not removed", "Duplicados que não foram removidos"],
    "infoDup", ["Notes about the removed duplicates", "Observações sobre os duplicados removidos"],
    "sbDupDone", ["Duplicates removed: {} · errors: {}.", "Duplicados removidos: {} · erros: {}."],
    "sbScanRepacked", [" {} already recompressed before.", " {} já recompactado(s) antes."],
    "sbScanDup", [" {} Windows duplicate(s).", " {} duplicado(s) do Windows."],
    "sbCheckingDup", ["Comparing duplicates: {}", "Comparando duplicados: {}"],
    "srcPresumed", ["Presumed list", "Lista presumida"],
    "ctxToggle", ["Toggle selected ({})", "Inverter selecionados ({})"],
    "colSizeBytes", ["Size (bytes)", "Tamanho (bytes)"],
    "colUnpackedBytes", ["Unpacked (bytes)", "Descompactado (bytes)"],

    "lblCheck", ["Check:", "Marcar:"],
    "btnCheckCandidates", ["Candidates", "Candidatos"],
    "btnCheckProtected", ["Protected", "Protegidos"],
    "btnCheckAll", ["All", "Todos"],
    "btnCheckNone", ["None", "Nenhum"],
    "btnToggle", ["Toggle selected", "Inverter"],
    "lblGroup", ["Group by:", "Agrupar por:"],
    "groupNone", ["(none)", "(nenhum)"],
    "groupBlank", ["(empty)", "(vazio)"],
    "groupSameDate", ["(no difference)", "(sem diferença)"],
    "btnRetest", ["Retest pending", "Testar pendentes"],
    "btnSetDate", ["Set date to newest item", "Data = item mais novo"],
    "btnRepack", ["Recompress", "Recompactar"],
    "btnExport", ["Export list…", "Exportar lista…"],
    "btnLinks", ["Hard links…", "Hard links…"],
    "btnLinksCount", ["Hard links ({})…", "Hard links ({})…"],
    "ctxLinks", ["Show hard links ({})…", "Mostrar hard links ({})…"],
    "linksTitle", ["{} has {} hard links (names of the same file):", "{} tem {} hard links (nomes do mesmo arquivo):"],
    "linksPart", ["Volume {}: {}", "Volume {}: {}"],
    "linksSingle", ["one name only", "um nome só"],
    "linksThis", ["(this one)", "(este)"],
    "linksUnreadable", ["the other names cannot be listed on this drive", "os outros nomes não podem ser listados nesta unidade"],
    "linksCopyHint", ["Ctrl+C copies this message.", "Ctrl+C copia esta mensagem."],
    "exportTitle", ["Export list", "Exportar lista"],
    "ctxCopyPath", ["Copy path", "Copiar caminho"],
    "ctxCopyPassword", ["Copy password", "Copiar senha"],
    "ctxShow", ["Show in Explorer", "Mostrar no Explorer"],
    "ctxRename", ["Rename…`tF2", "Renomear…`tF2"],
    "dlgRenameTitle", ["Rename", "Renomear"],
    "dlgRenameText", ["New name (its checksum sidecars follow):", "Novo nome (os sidecars de checksum acompanham):"],
    "msgRenameLinks", ["This file has {} other hard link(s) (other names of the same file):{}`n`nRename them to {} too, each in its own folder, with their sidecars?`n`nYes: rename them too.`nNo: rename only the selected one.`nCancel: rename nothing."
        , "Este arquivo tem {} outro(s) hard link(s) (outros nomes do mesmo arquivo):{}`n`nRenomeá-los também para {}, cada um na sua pasta, com os sidecars deles?`n`nSim: renomear também.`nNão: renomear só o selecionado.`nCancelar: não renomear nada."],
    "errNameEmpty", ["Type a name.", "Digite um nome."],
    "errNameChar", ["Windows does not accept {} in a name.", "O Windows não aceita {} em um nome."],
    "errNameEnd", ["A name cannot end with a dot or a space.", "Um nome não pode terminar com ponto ou espaço."],
    "errNameReserved", ["{} is a name reserved by Windows.", "{} é um nome reservado do Windows."],
    "errRenameExists", ["{} already exists.", "{} já existe."],
    "errRenameVolumes", ["The parts of this volume set do not share one base name: rename them in Explorer.", "As partes deste conjunto de volumes não têm o mesmo nome base: renomeie-as no Explorer."],
    "errRenameEnding", ["Keep the volume ending {} at the end of the name (all the parts are renamed together).", "Mantenha a terminação de volume {} no fim do nome (todas as partes são renomeadas juntas)."],
    "sbRenamedSet", ["{} volumes renamed to {}…", "{} volumes renomeados para {}…"],
    "errRenameGone", ["The file is no longer there:`n{}", "O arquivo não está mais lá:`n{}"],
    "errRename", ["{} could not be renamed to {}:`n{}", "Não foi possível renomear {} para {}:`n{}"],
    "noteSidecarNotRenamed", ["sidecar {} not renamed ({})", "sidecar {} não renomeado ({})"],
    "noteRenameProblems", ["Renamed, with problems:`n`n{}", "Renomeado, com problemas:`n`n{}"],
    "sbRenamed", ["Renamed to {}.", "Renomeado para {}."],
    "sbRenamedLinks", ["Renamed to {} (also {} hard link(s)).", "Renomeado para {} (também {} hard link(s))."],

    "stOk", ["OK", "OK"],
    "stPending", ["Password not found", "Senha não encontrada"],
    "stCandidate", ["Candidate", "Candidato"],
    "stRepacked", ["Already recompressed: {}", "Já recompactado: {}"],
    "stjQueued", ["Queued", "Na fila"],
    "stjextract", ["Extracting…", "Extraindo…"],
    "stjprepare", ["Preparing…", "Preparando…"],
    "stjcompress", ["Compressing…", "Compactando…"],
    "stjtest", ["Testing…", "Testando…"],
    "stjfinish", ["Finishing…", "Finalizando…"],
    "stjDone", ["Done: {} → {}{}", "Concluído: {} → {}{}"],
    "stjFailed", ["Failed: {}", "Falhou: {}"],
    "stjCanceled", ["Canceled", "Cancelado"],
    "stjSkippedLinks", ["Not recompressed: {} hard links", "Não recompactado: {} hard links"],
    "stjSameFile", ["Same file as {} (hard link or symlink): recompressed there", "Mesmo arquivo que {} (hard link ou symlink): recompactado lá"],
    "stjRelinked", ["Re-linked to the new archive", "Religado ao novo arquivo"],
    "typeMismatch", ["(extension .{}!)", "(extensão .{}!)"],
    "encryptedShort", ["(encrypted)", "(criptografado)"],
    "notSolid", ["not solid", "não sólido"],
    "protNone", ["None", "Nenhuma"],
    "protData", ["Data", "Dados"],
    "protNames", ["Data + names", "Dados + nomes"],
    "srcList", ["List", "Lista"],
    "srcName", ["File name", "Nome do arquivo"],
    "srcNameAdded", ["File name (added to the list)", "Nome do arquivo (incluída na lista)"],
    "srcNew", ["Applied here", "Aplicada aqui"],
    "lvlStore", ["0 · Store", "0 · Store"],
    "lvl1", ["1 · Fastest", "1 · Mais rápido"],
    "lvl2", ["2", "2"],
    "lvl3", ["3 · Fast", "3 · Rápido"],
    "lvl4", ["4", "4"],
    "lvl5", ["5 · Normal", "5 · Normal"],
    "lvl6", ["6", "6"],
    "lvl7", ["7 · Maximum", "7 · Máximo"],
    "lvl8", ["8 · Ultra", "8 · Ultra"],
    "lvlUltra", ["9 · Ultra", "9 · Ultra"],
    "lvlUltraSmall", ["≈ Ultra (dictionary ≥ data)", "≈ Ultra (dicionário ≥ dados)"],
    "intOk", ["OK", "OK"],
    "intBad", ["{} error(s)", "{} erro(s)"],
    "intBadCount", ["{} wrong, {} missing", "{} divergente(s), {} ausente(s)"],
    "intReadError", ["cannot be read", "não pôde ser lido"],
    "intDiskCount", ["{} wrong, {} missing, {} extra{}", "{} divergente(s), {} ausente(s), {} a mais{}"],
    "intDiskExample", [" (e.g. {})", " (ex.: {})"],
    "noteIntRegen", ["internal checksum did not match ({}) — generated again from the content", "checksum interno não batia ({}) — gerado de novo a partir do conteúdo"],
    "warnsRepack", ["Recompressed with a new internal checksum (the old one did not match the content)", "Recompactados com checksum interno novo (o antigo não batia com o conteúdo)"],
    "msgSfxRepack", ["{} of the checked files are self-extracting (.exe), for example:`n{}`n`nThe result is a plain {}: the self-extracting program and its settings (title, destination folder, command to run afterwards) are lost, so an installer no longer installs by itself.`n`nYes: recompress them too.`nNo: skip them (they are unchecked).`nCancel: recompress nothing now.", "{} dos arquivos marcados são autoextraíveis (.exe), por exemplo:`n{}`n`nO resultado é um {} comum: a parte executável e as configurações dela (título, pasta de destino, comando a executar depois) se perdem, então um instalador deixa de instalar sozinho.`n`nSim: recompactar também esses.`nNão: pular esses (são desmarcados).`nCancelar: não recompactar nada agora."],
    "noteSfxGone", ["self-extracting part not kept", "parte autoextraível não mantida"],
    "msgIntBad", ["The internal ___checksums file of {} archive(s) to recompress does not match their content, for example:`n{}`n`n(This happens when the archive was edited by hand: renamed folder, deleted or added file.)`n`nYes: recompress them anyway; their ___checksums file is generated again from the real content.`nNo: skip them (they are unchecked).`nCancel: recompress nothing now.", "O arquivo ___checksums interno de {} arquivo(s) a recompactar não bate com o conteúdo, por exemplo:`n{}`n`n(Acontece quando o arquivo foi editado à mão: pasta renomeada, arquivo apagado ou acrescentado.)`n`nSim: recompactar assim mesmo; o ___checksums é gerado de novo a partir do conteúdo real.`nNão: pular esses (são desmarcados).`nCancelar: não recompactar nada agora."],
    "intUnsupported", ["{} not available", "{} indisponível"],
    "intNeedsDll", ["needs 7z.dll", "requer o 7z.dll"],
    "sumList", ["(list)", "(lista)"],
    "sumParts", ["{}/{} parts", "{}/{} partes"],
    "nNfd", ["{} decomposed (NFD)", "{} decompostos (NFD)"],
    "nChars", ["{} with forbidden/control characters", "{} com caracteres proibidos/de controle"],
    "nReserved", ["{} reserved names", "{} nomes reservados"],
    "nTrailing", ["{} ending in dot/space", "{} terminando em ponto/espaço"],
    "nMapped", ["{} Mac/WSL substitute characters", "{} caracteres substitutos Mac/WSL"],
    "nSurrogate", ["{} invalid Unicode", "{} Unicode inválido"],
    "nLong", ["{} paths > 259 chars when extracted (up to {})", "{} caminhos > 259 caract. ao extrair (até {})"],

    "errOpen", ["Cannot open: {}", "Não abre: {}"],
    "errNotArchive", ["Not a supported archive", "Não é um arquivo compactado suportado"],
    "errOnlineOnly", ["Online-only file (not downloaded)", "Arquivo só online (não baixado)"],
    "errInternal", ["Error: {}", "Erro: {}"],
    "err7z", ["7-Zip: {}", "7-Zip: {}"],
    "err7zStep", ["{} 7-Zip exit {}: {}", "{} 7-Zip saída {}: {}"],
    "errStart7z", ["7z.exe did not start: {}", "o 7z.exe não iniciou: {}"],
    "errTempFolder", ["Temporary folder: {}", "Pasta temporária: {}"],
    "errQuotePassword", ["A password with a double quote (`") cannot be passed to 7z.exe.", "Uma senha com aspas duplas (`") não pode ser passada ao 7z.exe."],
    "errSizeField", ["Invalid size value.", "Tamanho inválido."],
    "errSizeRange", ["The minimum size is larger than the maximum.", "O tamanho mínimo é maior que o máximo."],
    "errNoSpace", ["Not enough free space: {} needed", "Espaço livre insuficiente: {} necessários"],
    "errVhd", ["Virtual disk: {}", "Disco virtual: {}"],
    "errHash", ["Cannot hash {}: {}", "Não foi possível calcular o hash de {}: {}"],
    "errWrite", ["Cannot write {}:`n{}", "Não foi possível gravar {}:`n{}"],
    "errListNew", ["The new archive cannot be listed: {}", "O novo arquivo não pôde ser listado: {}"],
    "errCompare", ["New archive differs: {} missing, {} extra, {} folders, {} streams", "Novo arquivo difere: {} ausente(s), {} a mais, {} pastas, {} fluxos"],
    "errRenameNew", ["The new archive kept the name {}: {}", "O novo arquivo ficou com o nome {}: {}"],
    "errRecycle", ["Recycle Bin refused {}", "A Lixeira recusou {}"],
    "errRecycleLong", ["{}: path too long for the Recycle Bin (no short name)", "{}: caminho longo demais para a Lixeira (sem nome curto)"],
    "noteOriginalKept", ["original kept ({})", "original mantido ({})"],
    "binPolicy", ["Recycle Bin turned off by policy", "Lixeira desativada por política"],
    "binNone", ["{} has no Recycle Bin (removable, network or optical drive)", "{} não tem Lixeira (unidade removível, de rede ou óptica)"],
    "binOff", ["the Recycle Bin of {} deletes files immediately", "a Lixeira de {} exclui os arquivos na hora"],
    "binTooSmall", ["Recycle Bin of {}: {} is larger than its maximum size ({})", "Lixeira de {}: {} é maior que o tamanho máximo dela ({})"],
    "binFull", ["Recycle Bin of {}: {} more would overflow it ({} used of {}), older items would be lost", "Lixeira de {}: mais {} a transbordaria ({} usados de {}), itens antigos seriam perdidos"],
    "noteMovedTo", ["original moved to {}", "original movido para {}"],
    "notePasswordFile", ["password in {}", "senha em {}"],
    "noteRelinked", ["{} other link(s) now point to the new archive", "{} outro(s) link(s) agora apontam para o novo arquivo"],
    "noteLinksKept", ["{} other link(s) keep the old archive", "{} outro(s) link(s) ficaram com o arquivo antigo"],
    "noteRelinkFailed", ["link {} not replaced: {}", "link {} não substituído: {}"],
    "errMove", ["{} not moved: {}", "{} não movido: {}"],
    "errReadOnlyReplace", ["read-only file: this Windows cannot replace it", "arquivo somente leitura: este Windows não consegue substituí-lo"],
    "noteSidecarSkipped", ["sidecar not written ({})", "sidecar não gravado ({})"],
    "errEnterFolder", ["Enter a folder.", "Informe uma pasta."],
    "errInvalidPath", ["Invalid path:`n{}`n{}", "Caminho inválido:`n{}`n{}"],
    "errPathLimit", ["The path exceeds the Windows limit (~32,767 characters).", "Caminho excede o limite do Windows (~32.767 caracteres)."],
    "errFolderNotFound", ["Folder not found or inaccessible:`n{}`n{}", "Pasta não encontrada ou inacessível:`n{}`n{}"],
    "errNotFolder", ["Not a folder:`n{}", "Não é uma pasta:`n{}"],
    "errTooLarge", ["too large to be a checksum file ({})", "grande demais para ser um arquivo de checksum ({})"],
    "errsScan", ["Folders that could not be read", "Pastas que não puderam ser lidas"],
    "errsSetDate", ["Dates that could not be set", "Datas que não puderam ser ajustadas"],
    "errsRepack", ["Archives that were not recompressed", "Arquivos que não foram recompactados"],
    "andMore", ["… and {} more", "… e mais {}"],
    "pathTooLongExplorer", ["Path too long for Explorer ({} characters). Copied to the clipboard.", "Caminho longo demais para o Explorer ({} caracteres). Copiado para a área de transferência."],
    "askCloseBusy", ["Work is in progress. Stop it and close?", "Há trabalho em andamento. Interromper e fechar?"],

    "sbReady", ["Ready.", "Pronto."],
    "versionCopied", ["copied", "copiado"],
    "versionLatest", ["Latest version: {1} — {2}", "Última versão: {1} — {2}"],
    "sbLanguage", ["Language: English.", "Idioma: português."],
    "sbCanceling", ["Canceling…", "Cancelando…"],
    "sbCanceled", ["Canceled.", "Cancelado."],
    "sbListing", ["Listing: {}", "Listando: {}"],
    "sbReadingList", ["Reading {}: {}/{} lines", "Lendo {}: {}/{} linhas"],
    "sbMatchingList", ["Looking for the files of {}: {}/{}", "Procurando os arquivos de {}: {}/{}"],
    "sbArranging", ["Arranging the grid…", "Arrumando a tabela…"],
    "sbArrangingRows", ["Arranging the grid: {}/{}", "Arrumando a tabela: {}/{}"],
    "sbAskLimits", ["Waiting for the size limits…", "Aguardando os limites de tamanho…"],
    "sbWritingParts", ["Writing the parts of {}…", "Gravando as partes de {}…"],
    "sbLookingDup", ["Looking for duplicates…", "Procurando duplicados…"],
    "groupTitleOne", ["{}  —  1 file{}", "{}  —  1 arquivo{}"],
    "groupTitle", ["{}  —  {} files{}", "{}  —  {} arquivos{}"],
    "sbGrouping", ["Grouping: {}/{}", "Agrupando: {}/{}"],
    "sbRefreshing", ["Updating the rows of the list: {}/{}", "Atualizando as linhas da lista: {}/{}"],
    "sbInspecting", ["Inspecting {}/{}: {}", "Inspecionando {}/{}: {}"],
    "sbHashing", ["Hashing: {}", "Calculando hash: {}"],
    "sbScanDone", ["{} archives · {} without password found · {} candidates.", "{} arquivos · {} sem senha encontrada · {} candidatos."],
    "sbScanStopped", ["Stopped: {} archives · {} without password found · {} candidates.", "Interrompido: {} arquivos · {} sem senha encontrada · {} candidatos."],
    "sbRetesting", ["Retesting: {}", "Testando de novo: {}"],
    "sbRetestDone", ["Retest done · {} still without password.", "Novo teste concluído · {} ainda sem senha."],
    "sbDatesSet", ["Dates set: {} · errors: {} · without date: {}.", "Datas ajustadas: {} · erros: {} · sem data: {}."],
    "sbDatesLinks", [" Skipped (hard links): {}.", " Ignorados (hard links): {}."],
    "sbScanLinks", [" {} with hard links.", " {} com hard links."],
    "sbScanSumDates", [" {} sidecar date(s) adjusted.", " {} data(s) de sidecar ajustada(s)."],
    "sbScanSumLinks", [" {} sidecar(s) created for hard links.", " {} sidecar(s) criado(s) para hard links."],
    "sbScanSumUnified", [" {} volume set(s): part sidecars joined into one.", " {} conjunto(s) de volumes: sidecars das partes unidos em um."],
    "msgLinkSums", ["The other hard links of the archives to recompress have {} old checksum sidecar(s) of their own, for example:`n{}`n`nThey would no longer match the new archive.`n`nYes: remove them the same way as the original.`nNo: keep them.`nCancel: recompress nothing now.", "Os outros hard links dos arquivos a recompactar têm {} sidecar(s) de checksum antigo(s) próprio(s), por exemplo:`n{}`n`nEles deixariam de bater com o arquivo novo.`n`nSim: removê-los do mesmo jeito que o original.`nNão: mantê-los.`nCancelar: não recompactar nada agora."],
    "sbExported", ["{} rows exported to {}", "{} linhas exportadas para {}"],
    "sbRepackProgress", ["Recompressing: {}/{} finished · {} running", "Recompactando: {}/{} concluídos · {} em andamento"],
    "sbPhaseExtract", ["Extracting: {}/{} files · {}/{}", "Extraindo: {}/{} arq. · {}/{}"],
    "sbPhaseCompress", ["Compressing: {}/{} files · {}/{}", "Compactando: {}/{} arq. · {}/{}"],
    "sbRepackDone", ["Recompressed: {} · failed: {} · {} → {}.", "Recompactados: {} · falhas: {} · {} → {}."],
    "sbRepackCanceled", ["Recompression canceled · done: {} · failed: {}.", "Recompactação cancelada · concluídos: {} · falhas: {}."],
    "msgIsoRepack", ["{} checked disc image(s), CAB or tar file(s) (ISO, IMG, CAB, TAR) cannot be recompressed.`n`nYes: skip them and recompress the other {} checked item(s).`nNo: uncheck them (nothing is recompressed now).`nCancel: change nothing.", "{} imagem(ns) de disco, CAB(s) ou tar(s) marcado(s) (ISO, IMG, CAB, TAR) não pode(m) ser recompactado(s).`n`nSim: ignorá-los e recompactar os outros {} item(ns) marcado(s).`nNão: desmarcá-los (nada é recompactado agora).`nCancelar: não mudar nada."],
    "msgIsoOnly", ["Only disc images or CAB files are checked ({}), and they cannot be recompressed.`n`nOK: uncheck them.`nCancel: change nothing.", "Só há imagens de disco ou CABs marcados ({}), e eles não podem ser recompactados.`n`nOK: desmarcá-los.`nCancelar: não mudar nada."],
    "sbVhdNeedsAdmin", ["A virtual disk needs administrator rights: use `"Restart as administrator`".", "Disco virtual exige administrador: use `"Reiniciar como administrador`"."],
    "sbElevationCanceled", ["Elevation canceled.", "Elevação cancelada."],

    "helpFilters", ["One filter per line, or several separated by |. Upper and lower case are the same.`n"
        . "`n"
        . "= START OF THE ITEM`n"
        . "A space after the sign is allowed.`n"
        . "  *.rar|Plain item|includes. When there is at least one, only what is cited is listed.`n"
        . "  ! *.tmp|Exclude|always wins, whatever the order. Same: ^ *.tmp`n"
        . "  !! SHA*.sha256|Do not read|checksum file that is not read, but is still checked when another list names it. Same: ^^ SHA*.sha256`n"
        . "  + list.txt|Include a list|the files named in a checksum file or text file.`n"
        . "  !+ list.txt|Exclude a list|the files named in it. Same: +! list.txt, ^+ list.txt, +^ list.txt (the two signs together).`n"
        . "  `; text|Comment|to the end of the line.`n"
        . "`n"
        . "= PATH`n"
        . "  *.rar|File|at any level.`n"
        . "  docs\*.zip|File in a folder|inside any folder `"docs`", at any level.`n"
        . "  \docs\*.zip|From the base|starts with \ : only inside `"docs`" of the scanned folder (of each one, when there are several).`n"
        . "  backup\|Folder|ends with \ : any folder `"backup`", at any level, with everything in it.`n"
        . "  \backup\|Folder of the base|only the one of the scanned folder, with everything in it.`n"
        . "`n",
        "Um filtro por linha, ou vários separados por |. Maiúsculas e minúsculas são iguais.`n"
        . "`n"
        . "= COMEÇO DO ITEM`n"
        . "Pode haver um espaço depois do sinal.`n"
        . "  *.rar|Item simples|inclui. Havendo algum, só entra o que foi citado.`n"
        . "  ! *.tmp|Excluir|sempre vence, em qualquer ordem. Igual: ^ *.tmp`n"
        . "  !! SHA*.sha256|Não ler|arquivo de checksum que não é lido, mas ainda é conferido quando outra lista cita ele. Igual: ^^ SHA*.sha256`n"
        . "  + lista.txt|Incluir lista|os arquivos citados em um arquivo de checksum ou de texto.`n"
        . "  !+ lista.txt|Excluir lista|os arquivos citados nela. Igual: +! lista.txt, ^+ lista.txt, +^ lista.txt (os dois sinais juntos).`n"
        . "  `; texto|Comentário|até o fim da linha.`n"
        . "`n"
        . "= CAMINHO`n"
        . "  *.rar|Arquivo|em qualquer nível.`n"
        . "  docs\*.zip|Arquivo em pasta|dentro de qualquer pasta `"docs`", em qualquer nível.`n"
        . "  \docs\*.zip|A partir da base|começa com \ : só dentro da `"docs`" da pasta varrida (de cada uma, quando há várias).`n"
        . "  backup\|Pasta|termina com \ : qualquer pasta `"backup`", em qualquer nível, com tudo dentro.`n"
        . "  \backup\|Pasta da base|só a da pasta varrida, com tudo dentro.`n"
        . "`n"],
    "helpWildcards", ["= WILDCARDS`n"
        . "  *|Any text|zero or more characters, except \`n"
        . "  ?|One character|any, except \`n"
        . "  **|Any text and \|zero or more characters, \ too.`n"
        . "  **\|Any folders|zero or more folders.`n"
        . "  #|One digit|####-##*.zip = names that start as 2024-12`n"
        . "`n"
        . "= CHARACTER CLASSES`n"
        . "  [a-z0-9_]|One of them|one character of the class, with as many ranges as needed.`n"
        . "  [^0-9]|None of them|one character that is not in the class. Same: [!0-9]`n"
        . "  [0-9]{4}|Exactly|4 of them in a row.`n"
        . "  [0-9]{1,3}|Range|1 to 3 in a row.`n"
        . "  [0-9]{2,}|At least|2 or more.`n"
        . "  [0-9]{,3}|At most|0 to 3.`n"
        . "  [0-9]{0}|Not there|none of them at that point: [0-9]{0}*.zip = names that do not start with a digit.`n"
        . "Braces only count right after a class.`n"
        . "`n"
        . "= SPECIAL CHARACTERS IN A NAME`n"
        . "  [[]|Real [|[[]2024]*.zip = names that start with [2024]`n"
        . "  [#]|Real #|[#]1*.zip = names that start with #1`n"
        . "  **\!name|Sign at the start|a name that starts with !, ^, + or `; gets **\ before it: ! **\!name`n"
        . "`n",
        "= CURINGAS`n"
        . "  *|Qualquer texto|zero ou mais caracteres, exceto \`n"
        . "  ?|Um caractere|qualquer um, exceto \`n"
        . "  **|Qualquer texto e \|zero ou mais caracteres, inclusive \`n"
        . "  **\|Quaisquer pastas|zero ou mais pastas.`n"
        . "  #|Um dígito|####-##*.zip = nomes que começam como 2024-12`n"
        . "`n"
        . "= CLASSES DE CARACTERES`n"
        . "  [a-z0-9_]|Um deles|um caractere da classe, com quantas faixas quiser.`n"
        . "  [^0-9]|Nenhum deles|um caractere fora da classe. Igual: [!0-9]`n"
        . "  [0-9]{4}|Exatamente|4 deles seguidos.`n"
        . "  [0-9]{1,3}|Faixa|de 1 a 3 seguidos.`n"
        . "  [0-9]{2,}|No mínimo|2 ou mais.`n"
        . "  [0-9]{,3}|No máximo|de 0 a 3.`n"
        . "  [0-9]{0}|Não pode haver|nenhum deles naquele ponto: [0-9]{0}*.zip = nomes que não começam com número.`n"
        . "As chaves só valem logo depois de uma classe.`n"
        . "`n"
        . "= CARACTERES ESPECIAIS EM UM NOME`n"
        . "  [[]|[ de verdade|[[]2024]*.zip = nomes que começam com [2024]`n"
        . "  [#]|# de verdade|[#]1*.zip = nomes que começam com #1`n"
        . "  **\!nome|Sinal no começo|um nome que começa com !, ^, + ou `; leva **\ antes: ! **\!nome`n"
        . "`n"],
    "helpFiltersEnd", ["= LISTS (+ and !+)`n"
        . "  + sub\list.txt|Where it is|counts from the scanned folder, never at any level. A whole path (D:\lists\a.txt) is taken as it is.`n"
        . "  a\b.zip|Paths in it|count from the folder of the list. When the list is outside the scanned folder, they count from the scanned folder.`n"
        . "  .sha256 .md5 …|Checksum file|its names are always real names, never wildcards.`n"
        . "  .txt …|Text file|one item per line, written as in the filter box, without the signs: *.zip = at any level below that folder, \*.zip = only in that very folder, docs\ = a folder with everything in it.`n"
        . "  +|Button|beside the box: picks a list to include or exclude.`n"
        . "When a list does not exist, the scan asks: comment the item out, ignore it only this time or cancel.`n"
        . "`n"
        . "= CONFIRM FILTERS`n"
        . "Turned on by itself when the filters are edited, or loaded when the program starts, and they or the text files they name have a [ or a #. The next scan shows what each class and # matches and asks whether that was meant. If not, it becomes plain text`; a text file is only changed if you agree, and its old text stays beside it. Then it turns off.`n"
        . "`n"
        . "= RIGHT-CLICK`n"
        . "On a row of the results: adds its name, extension or folder to the filters.`n",
        "= LISTAS (+ e !+)`n"
        . "  + sub\lista.txt|Onde ela está|conta a partir da pasta varrida, nunca em qualquer nível. Um caminho completo (D:\listas\a.txt) vale como está.`n"
        . "  a\b.zip|Caminhos nela|contam a partir da pasta da lista. Se a lista está fora da pasta varrida, contam a partir da pasta varrida.`n"
        . "  .sha256 .md5 …|Checksum|os nomes são sempre nomes de verdade, nunca curingas.`n"
        . "  .txt …|Texto|um item por linha, escrito como na caixa de filtros, sem os sinais: *.zip = em qualquer nível abaixo dessa pasta, \*.zip = só nessa pasta, docs\ = uma pasta com tudo dentro.`n"
        . "  +|Botão|ao lado da caixa: escolhe uma lista para incluir ou excluir.`n"
        . "Se uma lista não existir, a busca pergunta: comentar o item, ignorar só desta vez ou cancelar.`n"
        . "`n"
        . "= CONFIRMAR FILTROS`n"
        . "Liga sozinho quando os filtros são editados, ou carregados ao abrir o programa, e eles ou os arquivos de texto que eles citam têm [ ou #. A próxima busca mostra o que cada classe e cada # pega e pergunta se era isso mesmo. Se não era, vira texto comum`; um arquivo de texto só é alterado se você concordar, e o antigo fica ao lado. Depois ele desliga.`n"
        . "`n"
        . "= BOTÃO DIREITO`n"
        . "Em uma linha dos resultados: adiciona aos filtros o nome, a extensão ou a pasta dela.`n"],
    "helpInner", ["Files and folders inside each archive, used only when recompressing: what is left out here does not go into the new archive.`n"
        . "One filter per line, or several separated by |. Upper and lower case are the same.`n"
        . "`n"
        . "= START OF THE ITEM`n"
        . "A space after the sign is allowed.`n"
        . "  *.txt|Plain item|includes. When there is at least one, only what is cited goes into the new archive.`n"
        . "  ! *.url|Exclude|always wins, whatever the order. Same: ^ *.url`n"
        . "  `; text|Comment|to the end of the line.`n"
        . "Lists (+ and !+) are not accepted here, only filters written in the box. !! and ^^ have no special meaning.`n"
        . "`n"
        . "= PATH`n"
        . "  *.url|File|at any level.`n"
        . "  docs\*.txt|File in a folder|inside any folder `"docs`", at any level.`n"
        . "  \docs\*.txt|From the root|starts with \ : only inside `"docs`" of the root of the archive.`n"
        . "  __MACOSX\|Folder|ends with \ : any folder with that name, at any level, with everything in it.`n"
        . "  \docs\|Folder of the root|only the one of the root of the archive, with everything in it.`n"
        . "`n",
        "Arquivos e pastas de dentro de cada arquivo compactado, usados só ao recompactar: o que ficar de fora aqui não entra no arquivo novo.`n"
        . "Um filtro por linha, ou vários separados por |. Maiúsculas e minúsculas são iguais.`n"
        . "`n"
        . "= COMEÇO DO ITEM`n"
        . "Pode haver um espaço depois do sinal.`n"
        . "  *.txt|Item simples|inclui. Havendo algum, só o que foi citado entra no arquivo novo.`n"
        . "  ! *.url|Excluir|sempre vence, em qualquer ordem. Igual: ^ *.url`n"
        . "  `; texto|Comentário|até o fim da linha.`n"
        . "Listas (+ e !+) não são aceitas aqui, só filtros escritos na própria caixa. !! e ^^ não têm significado especial.`n"
        . "`n"
        . "= CAMINHO`n"
        . "  *.url|Arquivo|em qualquer nível.`n"
        . "  docs\*.txt|Arquivo em pasta|dentro de qualquer pasta `"docs`", em qualquer nível.`n"
        . "  \docs\*.txt|A partir da raiz|começa com \ : só dentro da `"docs`" da raiz do arquivo compactado.`n"
        . "  __MACOSX\|Pasta|termina com \ : qualquer pasta com esse nome, em qualquer nível, com tudo dentro.`n"
        . "  \docs\|Pasta da raiz|só a da raiz do arquivo compactado, com tudo dentro.`n"
        . "`n"],
    "helpInnerEnd", ["= CONFIRM FILTERS`n"
        . "The check box above the main filter box is for this box too: when it is on, the recompression asks what each class and # means before it starts.`n",
        "= CONFIRMAR FILTROS`n"
        . "A caixa de marcar acima do filtro principal vale para esta caixa também: ligada, a recompactação pergunta o que é cada classe e cada # antes de começar.`n"]
)

; ----------------------------------------------------------------------------- GUI
oUi := {}
if (!A_IsCompiled && FileExist(A_ScriptDir "\" sAppName ".ico"))
    TraySetIcon(A_ScriptDir "\" sAppName ".ico")   ; before Gui(): a window keeps the icon of the moment it is created
iMinClientWidth := 1350, iMinClientHeight := 680   ; at 100 %
aScales := ["system", 100, 125, 150], iScaleMin := 75, iScaleMax := 300
oApp.xScaleSaved := oApp.xScale := fxReadScale()   ; what was chosen, and what is in use
CUiScale.fStart(oApp.xScaleSaved != "system")
oMainWin := Gui("+Resize -DPIScale", sAppName)
oMainWin.SetFont("s9", "Segoe UI")
oMainWin.OnEvent("Close", fOnClose)
oMainWin.OnEvent("Size", fOnMainSize)
oMainWin.OnEvent("DropFiles", fOnDrop)

; row 1: mode (small push buttons, one radio group) + "?", then the folder
oUi.aModeButtons := []
; path history limits, 0 to 100 (list items of the bottom strip; the item number - 1, times 10, is the limit)
aHistoryKeys := []
Loop 11
    aHistoryKeys.Push("history" (A_Index - 1) * 10)
aModeWidths := [80, 160, 110, 85, 95]
for iModeIndex, sModeKey in aModeKeys {
    sModeOptions := iModeIndex = 1 ? "x10 y9 Group" : "x+2 yp"
    oModeButton := foAddLocalized("Radio", sModeOptions " h26 0x1000 w" aModeWidths[iModeIndex], sModeKey)   ; BS_PUSHLIKE
    oModeButton.OnEvent("Click", fSetMode.Bind(iModeIndex))
    oUi.aModeButtons.Push(oModeButton)
}
oUi.aModeButtons[1].Value := 1
oUi.btnModeHelp := foAddLocalized("Button", "x+4 yp w22 h26", "btnModeHelp")
oUi.btnModeHelp.OnEvent("Click", fShowModeHelp)
oUi.btnModeExt := foAddLocalized("Button", "x+2 yp w22 h26", "btnModeExt")   ; extra extensions (modes 1-2)
oUi.btnModeExt.OnEvent("Click", fEditExtraExtensions)
foAddLocalized("Text", "x610 y14 w45", "lblFolder")
; one folder: single-line field (Windows suggests folders while typing, only possible in a single line);
; several: multi-line field in the same place, one folder per line (fShowFolderField)
oUi.edFolderOne := oMainWin.AddEdit("x658 y10 w292 h23")
oUi.edFolder := oMainWin.AddEdit("x658 y10 w292 h23 Multi WantReturn -Wrap Hidden")
oUi.edFolderOne.OnEvent("Change", fOnPathTyped)
oUi.edFolder.OnEvent("Change", (*) => (fLayoutFolder(), fOnPathTyped()))
oUi.edFolder.OnEvent("LoseFocus", (*) => SetTimer(fTidyFolder, -50))
oUi.btnFolderHistory := oMainWin.AddButton("x+0 y9 w20 h25", "▼")
oUi.btnFolderHistory.SetFont("s7")
oUi.btnFolderHistory.OnEvent("Click", fOpenHistory)
oUi.btnBrowse := oMainWin.AddButton("x+4 y9 w30 h24", "…")
oUi.btnBrowse.OnEvent("Click", (*) => fBrowseFolder(false))
oUi.btnFolderAdd := oMainWin.AddButton("x+2 y9 w26 h24", "+")   ; picks one more folder
oUi.btnFolderAdd.OnEvent("Click", (*) => fBrowseFolder(true))
oUi.chkRecurse := foAddLocalized("Checkbox", "x+10 yp+4 Checked", "chkRecurse")
oUi.btnScan := foAddLocalized("Button", "x+12 yp-5 w90 h26 Default", "btnScan")
oUi.btnScan.OnEvent("Click", fDoScan)
oUi.btnCancel := foAddLocalized("Button", "x+6 yp w80 h26 Disabled", "btnCancel")
oUi.btnCancel.OnEvent("Click", (*) => (oApp.lCancel := true, fSetStatus(fsLoc("sbCanceling"))))

; row 2: passwords, filters, scan options
oUi.lblPasswords := foAddLocalized("Text", "x10 y44", "lblPasswords")
oUi.edPasswords := oMainWin.AddEdit("x10 y62 w260 r5 -Wrap +HScroll")
oUi.edPasswords.OnEvent("LoseFocus", (*) => fSavePasswords())
; scan filters: right column, under Scan / Cancel (fLayoutScanFilters moves them with the window width)
oUi.lblRules := foAddLocalized("Text", "x1040 y44 w300", "lblRules")
oUi.edRules := oMainWin.AddEdit("x1040 y62 w300 r4 -Wrap +HScroll", "! System Volume Information\`n! $RECYCLE.BIN\")
oUi.btnRulesHelp := foAddLocalized("Button", "x1344 y61 w26 h22", "btnRulesHelp")
oUi.btnRulesHelp.OnEvent("Click", (*) => fShowRulesHelp("boxRules", fsLoc("helpFilters") fsLoc("helpWildcards") fsLoc("helpFiltersEnd")))
oUi.chkConfirm := foAddLocalized("Checkbox", "x1240 y43 Disabled", "chkConfirm")   ; right end of the label's line (fLayoutScanFilters)
oUi.chkConfirm.OnEvent("Click", (*) => oApp.lRulesEdited := false)
oUi.edRules.OnEvent("Change", fOnRulesEdited)
oUi.btnListAdd := oMainWin.AddButton("x1344 y85 w26 h22", "+")   ; adds a list file (Rafael, 2026-12-26)
oUi.btnListAdd.OnEvent("Click", fShowListMenu)
oUi.edRules.SetFont("s8", "Consolas")   ; as the other filter box: the ! is hard to see in Segoe UI (Rafael, 2026-12-25)
; scan size filter (a copy of the sidecar range block, applied while listing)
oUi.lblScanSize := foAddLocalized("Text", "x1040 y152 w50", "lblScanSize")
oUi.edScanMin := oMainWin.AddEdit("x+4 yp-3 w70 r1")
oUi.btnScanMinUp := oMainWin.AddButton("x+1 yp w20 h22", "▲")
oUi.btnScanMinDown := oMainWin.AddButton("x+1 yp w20 h22", "▼")
oUi.btnScanSwap := oMainWin.AddButton("x+4 yp w24 h22", "⇄")
oUi.edScanMax := oMainWin.AddEdit("x+4 yp w70 r1")
oUi.btnScanMaxUp := oMainWin.AddButton("x+1 yp w20 h22", "▲")
oUi.btnScanMaxDown := oMainWin.AddButton("x+1 yp w20 h22", "▼")
for oSizeEdit in [oUi.edScanMin, oUi.edScanMax] {
    oSizeEdit.OnEvent("Focus", fOnSizeFieldFocus.Bind(oSizeEdit, true))
    oSizeEdit.OnEvent("LoseFocus", fOnSizeFieldFocus.Bind(oSizeEdit, false))
    oSizeEdit.OnEvent("Change", fUpdateButtonStates)
}
oUi.btnScanMinUp.OnEvent("Click", (*) => fStepSizeField(oUi.edScanMin, 1))
oUi.btnScanMinDown.OnEvent("Click", (*) => fStepSizeField(oUi.edScanMin, -1))
oUi.btnScanMaxUp.OnEvent("Click", (*) => fStepSizeField(oUi.edScanMax, 1))
oUi.btnScanMaxDown.OnEvent("Click", (*) => fStepSizeField(oUi.edScanMax, -1))
oUi.btnScanSwap.OnEvent("Click", (*) => fSwapSizeFields(oUi.edScanMin, oUi.edScanMax))
for oButton in [oUi.btnScanMinUp, oUi.btnScanMinDown, oUi.btnScanMaxUp, oUi.btnScanMaxDown, oUi.btnScanSwap]
    oButton.SetFont("s10 bold")
; files read at the same time by the scan, and what the drive of the folder looks like (every mode)
oUi.lblScanJobs := foAddLocalized("Text", "x1040 y177 w50", "lblScanJobs")
aScanJobs := ["Auto", "1", "2", "4", "8", "16", "32", "64"]
oUi.ddlScanJobs := oMainWin.AddDropDownList("x1094 y173 w70 Choose1", aScanJobs)
oUi.lblScanParallel := foAddLocalized("Text", "x1168 y177 w30 h16", "lblScanParallel")
oUi.edScanParallel := oMainWin.AddEdit("x1198 y174 w56 r1", "100m")   ; larger files are read one at a time
oUi.lblDisk := oMainWin.AddText("x1262 y177 w78 h16 0x100", "")   ; SS_NOTIFY: gets the mouse, for its tooltip
oUi.lblScanOrder := foAddLocalized("Text", "x1040 y201 w50", "lblScanOrder")
oUi.ddlScanOrder := foAddLocalizedList("x1094 y197 w120", ["orderSmall", "orderLarge", "orderNatural"])
oUi.lblDiskSpeed := oMainWin.AddText("x1220 y201 w150 h16 0x100", "")   ; SS_NOTIFY too
; tests the drive again: a bordered text, because a button cannot have a text colour (SS_CENTERIMAGE | SS_NOTIFY)
oUi.btnDiskTest := oMainWin.AddText("x1346 y173 w24 h23 Border Center 0x300", Chr(0x21BB))
oUi.btnDiskTest.SetFont("s11", "Segoe UI Symbol")
oUi.btnDiskTest.OnEvent("Click", fRetestDisk)
oUi.edScanParallel.OnEvent("Focus", (*) => fOnSizeFieldFocus(oUi.edScanParallel, true))
oUi.edScanParallel.OnEvent("LoseFocus", (*) => fOnSizeFieldFocus(oUi.edScanParallel, false))
oUi.edScanParallel.OnEvent("Change", fUpdateButtonStates)
oUi.chkInclFolders := foAddLocalized("Checkbox", "x285 y62", "chkInclFolders")
oUi.chkInclFolders.OnEvent("Click", (*) => fRefreshNewest())
oUi.chkIntegrity := foAddLocalized("Checkbox", "x285 y82", "chkIntegrity")
oUi.chkVerifyInternal := foAddLocalized("Checkbox", "x285 y102", "chkVerifyInternal")
oUi.chkVerifyExternal := foAddLocalized("Checkbox", "x285 y122", "chkVerifyExternal")
oUi.chkIncludeOnline := foAddLocalized("Checkbox", "x650 y148", "chkIncludeOnline")   ; every mode; two columns left of the size range
oUi.chkCloudSum := foAddLocalized("Checkbox", "x650 y166", "chkCloudSum")
oUi.chkCloudSum.OnEvent("Click", fOnCloudSumChanged)
oUi.chkFollowDir := foAddLocalized("Checkbox", "x875 y148", "chkFollowDir")
oUi.chkFollowFile := foAddLocalized("Checkbox", "x875 y166", "chkFollowFile")
oUi.chkIgnoreOutside := foAddLocalized("Checkbox", "x875 y184", "chkIgnoreOutside")
oUi.chkIgnoreFileLinks := foAddLocalized("Checkbox", "x875 y202", "chkIgnoreFileLinks")
oUi.chkIgnoreFileLinks.OnEvent("Click", fOnIgnoreLinksChanged)
oUi.lblHardLinks := foAddLocalized("Text", "x580 y92", "lblHardLinks")
oUi.ddlHardLinks := foAddLocalizedList("x580 y110 w320", ["hlAll", "hlSkip", "hlCopy"])

; recompress options: created here, placed by fOnSize under the grid's buttons (fPlaceRepackBlock)
oUi.grpRepack := foAddLocalized("GroupBox", "x10 y188 w1260 h112", "grpRepack")
oUi.aRepackLabels := []   ; texts of the recompress block (greyed outside mode 1)
oUi.aRepackLabels.Push(foAddLocalized("Text", "x22 y210", "lblPwdMode"))
oUi.rdoPwdRemove := foAddLocalized("Radio", "x+8 yp Checked Group", "rdoPwdRemove")
oUi.rdoPwdNew := foAddLocalized("Radio", "x+12 yp", "rdoPwdNew")
oUi.edNewPwd := oMainWin.AddEdit("x+4 yp-3 w150 r1 Password")
oUi.chkEncryptNames := foAddLocalized("Checkbox", "x+10 yp+3", "chkEncryptNames")
for oControl in [oUi.rdoPwdRemove, oUi.rdoPwdNew]
    oControl.OnEvent("Click", fUpdateButtonStates)
oUi.edNewPwd.OnEvent("Change", fUpdateButtonStates)
oUi.aRepackLabels.Push(foAddLocalized("Text", "x+24 yp", "lblDateMode"))
oUi.ddlDateMode := foAddLocalizedList("x+6 yp-3 w190", ["dateNewest", "dateOriginal"])
oUi.ddlDateMode.OnEvent("Change", fUpdateButtonStates)
oUi.aRepackLabels.Push(foAddLocalized("Text", "x+18 yp+3", "lblOriginal"))
oUi.ddlOriginal := foAddLocalizedList("x+6 yp-3 w260", ["origRecycle", "origMove", "origDelete"])

oUi.aRepackLabels.Push(foAddLocalized("Text", "x22 y240", "lblTempMode"))
oUi.ddlTempMode := foAddLocalizedList("x+8 yp-3 w230", ["tempSystem", "tempSameFolder", "tempVhdSystem", "tempVhdSameDrive"])
oUi.ddlTempMode.OnEvent("Change", fUpdateButtonStates)
oUi.aRepackLabels.Push(foAddLocalized("Text", "x+18 yp+3", "lblParallel"))
oUi.edParallel := oMainWin.AddEdit("x+6 yp-3 w70 r1", "256m")
oUi.edParallel.OnEvent("Focus", (*) => fOnSizeFieldFocus(oUi.edParallel, true))
oUi.edParallel.OnEvent("LoseFocus", (*) => fOnSizeFieldFocus(oUi.edParallel, false))
oUi.aRepackLabels.Push(foAddLocalized("Text", "x+6 yp+3", "lblParallelUnit"))
oUi.aRepackLabels.Push(foAddLocalized("Text", "x+18 yp", "lblJobs"))
oUi.ddlJobs := oMainWin.AddDropDownList("x+6 yp-3 w50", ["1", "2", "4", "8", "16", "32", "64"])
oUi.ddlJobs.Value := 3
oUi.aRepackLabels.Push(foAddLocalized("Text", "x+18 yp+3", "lblOutput"))
aOutputKeys := []
for oProfile in aOutputProfiles
    aOutputKeys.Push(oProfile.sKey)
oUi.ddlOutput := foAddLocalizedList("x+6 yp-3 w230", aOutputKeys)
oUi.ddlOutput.OnEvent("Change", fOnOutputChanged)

oUi.aRepackLabels.Push(foAddLocalized("Text", "x22 y270", "lblChecksums"))
oUi.chkInternalSum := foAddLocalized("Checkbox", "x+8 yp Checked", "chkInternalSum")
oUi.chkExternalSum := foAddLocalized("Checkbox", "x+12 yp Checked", "chkExternalSum")
oUi.chkExternalSum.OnEvent("Click", fUpdateButtonStates)
oUi.aRepackLabels.Push(foAddLocalized("Text", "x+14 yp", "lblAlgorithm"))
aAlgorithmNames := []
for sAlgorithmName in aAlgorithmOrder
    aAlgorithmNames.Push(oAlgorithms[sAlgorithmName].sDisplay)
oUi.ddlAlgorithm := oMainWin.AddDropDownList("x+6 yp-3 w90", aAlgorithmNames)
oUi.ddlAlgorithm.Value := 4   ; SHA-256
oUi.aRepackLabels.Push(foAddLocalized("Text", "x+16 yp+3", "lblSidecarWhen"))
oUi.ddlSizeBase := foAddLocalizedList("x+6 yp-3 w120", ["sizeUnpacked", "sizePacked"])
oUi.aRepackLabels.Push(foAddLocalized("Text", "x+6 yp+3", "lblBetween"))
oUi.edMinSize := oMainWin.AddEdit("x+6 yp-3 w70 r1")
oUi.btnMinUp := oMainWin.AddButton("x+1 yp w20 h22", "▲")
oUi.btnMinDown := oMainWin.AddButton("x+1 yp w20 h22", "▼")
oUi.btnSizeSwap := oMainWin.AddButton("x+4 yp w24 h22", "⇄")
oUi.edMaxSize := oMainWin.AddEdit("x+4 yp w70 r1")
oUi.btnMaxUp := oMainWin.AddButton("x+1 yp w20 h22", "▲")
oUi.btnMaxDown := oMainWin.AddButton("x+1 yp w20 h22", "▼")
for oSizeEdit in [oUi.edMinSize, oUi.edMaxSize] {
    oSizeEdit.OnEvent("Focus", fOnSizeFieldFocus.Bind(oSizeEdit, true))
    oSizeEdit.OnEvent("LoseFocus", fOnSizeFieldFocus.Bind(oSizeEdit, false))
    oSizeEdit.OnEvent("Change", fUpdateButtonStates)
}
oUi.btnMinUp.OnEvent("Click", (*) => fStepSizeField(oUi.edMinSize, 1))
oUi.btnMinDown.OnEvent("Click", (*) => fStepSizeField(oUi.edMinSize, -1))
oUi.btnMaxUp.OnEvent("Click", (*) => fStepSizeField(oUi.edMaxSize, 1))
oUi.btnMaxDown.OnEvent("Click", (*) => fStepSizeField(oUi.edMaxSize, -1))
oUi.btnSizeSwap.OnEvent("Click", (*) => fSwapSizeFields(oUi.edMinSize, oUi.edMaxSize))
for oButton in [oUi.btnMinUp, oUi.btnMinDown, oUi.btnMaxUp, oUi.btnMaxDown, oUi.btnSizeSwap]
    oButton.SetFont("s10 bold")
; rules for the items INSIDE the archives: right end of the block, after its longest row (fPlaceRepackBlock gives the width)
oUi.lblInnerRules := foAddLocalized("Text", "x1190 y204 w124", "lblInnerRules")
oUi.edInnerRules := oMainWin.AddEdit("x1190 y222 w124 h70 Multi -Wrap +HScroll")
oUi.edInnerRules.SetFont("s8", "Consolas")
oUi.edInnerRules.OnEvent("Change", fOnRulesEdited)
oUi.btnInnerHelp := foAddLocalized("Button", "x1290 y200 w24 h20", "btnRulesHelp")
oUi.btnInnerHelp.OnEvent("Click", (*) => fShowRulesHelp("boxInner", fsLoc("helpInner") fsLoc("helpWildcards") fsLoc("helpInnerEnd")))
; every control of the block with its y as created (group box top = iRepackDesignY); fOnSize shifts them all
iRepackDesignY := 188
oUi.aRepackBlock := []
for oControl in [oUi.grpRepack, oUi.rdoPwdRemove, oUi.rdoPwdNew, oUi.edNewPwd, oUi.chkEncryptNames, oUi.ddlDateMode
        , oUi.ddlOriginal, oUi.ddlTempMode, oUi.edParallel, oUi.ddlJobs, oUi.ddlOutput, oUi.chkInternalSum
        , oUi.chkExternalSum, oUi.ddlAlgorithm, oUi.ddlSizeBase, oUi.edMinSize, oUi.btnMinUp, oUi.btnMinDown, oUi.btnSizeSwap
        , oUi.edMaxSize, oUi.btnMaxUp, oUi.btnMaxDown, oUi.lblInnerRules, oUi.edInnerRules, oUi.btnInnerHelp] {
    oControl.GetPos(, &iControlY)
    oUi.aRepackBlock.Push([oControl, iControlY])
}
for oLabel in oUi.aRepackLabels {
    oLabel.GetPos(, &iControlY)
    oUi.aRepackBlock.Push([oLabel, iControlY])
}

oMainWin.oScaleModel := oUi.aModeButtons[1]   ; a control with the font that the window had when its fields were created
iInnerRulesX := 0   ; where the longest row ends, plus a gap
for aEntry in oUi.aRepackBlock {
    if (aEntry[1] = oUi.grpRepack || aEntry[1] = oUi.lblInnerRules || aEntry[1] = oUi.edInnerRules || aEntry[1] = oUi.btnInnerHelp)
        continue
    aEntry[1].GetPos(&iControlX, , &iControlWidth)
    iInnerRulesX := Max(iInnerRulesX, iControlX + iControlWidth + 14)
}

; above the grid: how the list is shown (grouping, display filters, export)
oUi.lblGroup := foAddLocalized("Text", "x10 y191", "lblGroup")
oUi.ddlGroup := oMainWin.AddDropDownList("x+6 yp-3 w115", [])
oUi.ddlGroup.OnEvent("Change", fOnGroupChanged)
; display filters: hide rows without scanning again (partial OK stays visible)
oUi.chkHideInvalid := foAddLocalized("Checkbox", "x+16 yp+3", "chkHideInvalid")
oUi.chkHideOk := foAddLocalized("Checkbox", "x+12 yp", "chkHideOk")
for oControl in [oUi.chkHideInvalid, oUi.chkHideOk]
    oControl.OnEvent("Click", (*) => (oApp.aRows.Length ? fRebuildGrid() : 0, fUpdateButtonStates()))
oUi.btnExport := foAddLocalized("Button", "x+16 yp-5 w105 h26", "btnExport")
oUi.btnExport.OnEvent("Click", fDoExport)
oUi.chkListNoSums := foAddLocalized("Checkbox", "x+16 yp-2 Hidden", "chkListNoSums")   ; "Any file" mode only, as the next ones
oUi.chkListMissing := foAddLocalized("Checkbox", "xp yp+18 Hidden Checked", "chkListMissing")
oUi.chkListMissing.OnEvent("Click", (*) => (oApp.aRows.Length ? fRebuildGrid() : 0, fUpdateButtonStates()))
; offset added to the dates that are set and compared (modes 1-4, in the place of the two boxes above)
oUi.btnExport.GetPos(&iControlX, &iControlY, &iControlWidth)
oUi.lblDateOffset := foAddLocalized("Text", "x" iControlX + iControlWidth + 16 " y" iControlY + 5 " 0x100", "lblDateOffset")   ; SS_NOTIFY: tooltip
oUi.edDateOffset := oMainWin.AddEdit("x+6 yp-3 w100 r1")
oUi.edDateOffset.OnEvent("Change", fOnDateOffsetChanged)
oUi.btnOffsetHelp := foAddLocalized("Button", "x+4 yp w26 h22", "btnRulesHelp")
oUi.btnOffsetHelp.OnEvent("Click", fShowOffsetHelp)

; grid
iGridTopBase := 226, iGridTop := iGridTopBase   ; iGridTop follows the height of the folder field
aColumnTitles := []
for sColumnKey in aColumnKeys
    aColumnTitles.Push(fsLoc(sColumnKey))
aColumnTitles.Push("#", "bytes", "unpacked", "ratio", "delta", "delta signature")
oUi.lv := oMainWin.AddListView("x10 y" iGridTop " w1260 h300 Checked Grid +LV0x10000", aColumnTitles)
oUi.lv.ModifyCol(iIndexColumn, "0 Integer")
oUi.lv.ModifyCol(iColLinks, "Integer")
oUi.lv.ModifyCol(iColFilesIn, "Integer")
oUi.lv.ModifyCol(iColFoldersIn, "Integer")
oUi.lv.ModifyCol(iSizeSortColumn, "0 Float")
oUi.lv.ModifyCol(iUnpackedSortColumn, "0 Float")
oUi.lv.ModifyCol(iRatioSortColumn, "0 Float")
oUi.lv.ModifyCol(iDeltaSortColumn, "0 Float")
oUi.lv.ModifyCol(iDeltaSigSortColumn, "0 Float")
for iExactColumn in [iColSize, iColUnpacked, iColRatio, iColDelta, iColDeltaSig]
    oUi.lv.ModifyCol(iExactColumn, "NoSort")   ; never by the text shown: fOnGridColumnClick sorts them
oUi.lv.OnEvent("ItemCheck", fUpdateButtonStates)
oUi.lv.OnEvent("ItemSelect", fOnGridSelect)
oUi.lv.OnEvent("ColClick", fOnGridColumnClick)
oUi.lv.OnEvent("ContextMenu", fGridContextMenu)
oUi.lv.OnEvent("DoubleClick", (poLv, piRow) => piRow ? fShowInExplorer(foRowAt(piRow).sPath) : 0)
oUi.lv.OnNotify(-12, fOnGridCustomDraw)   ; NM_CUSTOMDRAW: striped rows

; under the grid: what gets checked, then the actions on the checked rows (widths and places: fLayoutGridButtons)
oUi.lblCheck := foAddLocalized("Text", "x10 y600", "lblCheck")
oUi.btnCheckCandidates := foAddLocalized("Button", "x+6 yp-5 w90 h26", "btnCheckCandidates")
oUi.btnCheckProtected := foAddLocalized("Button", "x+4 yp w90 h26", "btnCheckProtected")
oUi.btnCheckMissing := foAddLocalized("Button", "x+4 yp w90 h26 Hidden", "btnCheckMissing")   ; mode 5
oUi.btnCheckAll := foAddLocalized("Button", "x+4 yp w60 h26", "btnCheckAll")
oUi.btnCheckNone := foAddLocalized("Button", "x+4 yp w60 h26", "btnCheckNone")
oUi.btnToggle := foAddLocalized("Button", "x+4 yp w110 h26", "btnToggle")
; Windows duplicates ("name (1).zip"): check them, then delete the checked ones
oUi.btnCheckDup := foAddLocalized("Button", "x+4 yp w90 h26", "btnCheckDup")
oUi.btnDeleteDup := foAddLocalized("Button", "x+4 yp w165 h26", "btnDeleteDup")
oUi.btnCheckCandidates.OnEvent("Click", (*) => fCheckRows("candidates"))
oUi.btnCheckProtected.OnEvent("Click", (*) => fCheckRows("protected"))
oUi.btnCheckMissing.OnEvent("Click", (*) => fCheckRows("missing"))
oUi.btnCheckAll.OnEvent("Click", (*) => fCheckRows("all"))
oUi.btnCheckNone.OnEvent("Click", (*) => fCheckRows("none"))
oUi.btnToggle.OnEvent("Click", fToggleSelectedChecks)
oUi.btnCheckDup.OnEvent("Click", (*) => fCheckRows("duplicates"))
oUi.btnDeleteDup.OnEvent("Click", fDeleteDuplicates)
oUi.btnRetest := foAddLocalized("Button", "x+12 yp w110 h26", "btnRetest")
oUi.btnRetest.OnEvent("Click", fDoRetest)
oUi.btnSplitList := foAddLocalized("Button", "xp yp w110 h26 Hidden", "btnSplitList")   ; same place (mode 5)
oUi.btnSplitList.OnEvent("Click", fShowSplitMenu)
oUi.btnSetDate := foAddLocalized("Button", "x+4 yp w155 h26", "btnSetDate")
oUi.btnSetDate.OnEvent("Click", (*) => fDoSetDate("newest"))
oUi.btnSumDate := foAddLocalized("Button", "xp yp w155 h26 Hidden", "btnSumDate")   ; same place (mode 5)
oUi.btnSumDate.OnEvent("Click", fShowDateMenu)
oUi.btnSigDate := foAddLocalized("Button", "x+4 yp w125 h26", "btnSetSigDate")   ; modes 1-4
oUi.btnSigDate.OnEvent("Click", (*) => fDoSetDate("signature"))
oUi.btnVerifySums := foAddLocalized("Button", "xp yp w125 h26 Hidden", "btnVerifySums")   ; same place (mode 5)
oUi.btnVerifySums.OnEvent("Click", fDoVerifySums)
oUi.btnRepack := foAddLocalized("Button", "x+4 yp w125 h26", "btnRepack")   ; mode 1; the sidecar button takes its place in the others
oUi.btnRepack.OnEvent("Click", fStartRepack)
oUi.btnUpdateSums := foAddLocalized("Button", "xp yp w125 h26 Hidden", "btnUpdateSums")   ; same place (mode 5)
oUi.btnUpdateSums.OnEvent("Click", fDoUpdateSums)
oUi.btnMakeSums := foAddLocalized("Button", "x+4 yp w130 h26", "btnMakeSums")   ; every mode
oUi.btnMakeSums.OnEvent("Click", fShowSidecarMenu)
oUi.btnAddToList := foAddLocalized("Button", "x+4 yp w130 h26 Hidden", "btnAddToList")   ; mode 5, as the next one
oUi.btnAddToList.OnEvent("Click", fDoAddToList)
oUi.btnRemoveListed := foAddLocalized("Button", "xp yp w130 h26 Hidden", "btnRemoveListed")
oUi.btnRemoveListed.OnEvent("Click", fDoRemoveListed)
oUi.btnFitColumns := oMainWin.AddButton("x1244 yp w26 h26", "↔")   ; right end of the row (fOnSize)
oUi.btnFitColumns.SetFont("s10 bold")
oUi.btnFitColumns.OnEvent("Click", fFitColumnsAgain)
; bottom-right corner strip: "Restart as administrator" (red text: a button cannot have a text colour),
; then the detailed log, the path history limit, the size units and number format lists, then the language selector in the corner (fOnSize places them)
oUi.lblEngine := oMainWin.AddText("x10 y639 w600 h16 cGray 0x80", "")   ; 7-Zip in use, left end of the strip; SS_NOPREFIX: "&" in a path
oMainWin.SetFont("s9 Bold cRed")
oUi.btnAdmin := foAddLocalized("Text", "x798 y634 w200 h23 Border Center 0x200", "btnAdmin")   ; SS_CENTERIMAGE
oMainWin.SetFont("s9 Norm cDefault")
oUi.chkDebugLog := foAddLocalized("Checkbox", "x590 y639", "chkDebugLog")
oUi.chkDebugLog.OnEvent("Click", (*) => fSetDebug(oUi.chkDebugLog.Value))
oUi.ddlHistory := foAddLocalizedList("x862 y635 w136", aHistoryKeys)
oUi.ddlHistory.Value := 2   ; last 10 paths
oUi.ddlScale := oMainWin.AddDropDownList("x751 y635 w105", [])   ; interface scale (fFillScaleList)
oUi.ddlUnits := foAddLocalizedList("x1004 y635 w150", ["unitsBinary", "unitsSI"])
oUi.ddlNumbers := foAddLocalizedList("x1160 y635 w110", ["numbersEU", "numbersUS"])
oUi.ddlLang := oMainWin.AddDropDownList("x1275 y635 w95 Choose1", ["English", "Português"])
oUi.btnAdmin.OnEvent("Click", fRelaunchAdmin)
oUi.ddlScale.OnCommand(9, (*) => SetTimer(fOnScaleChosen, -1))   ; CBN_SELENDOK: also when the item that is already selected is chosen again
oUi.ddlUnits.OnEvent("Change", (*) => fSetDisplayFormat(true))
oUi.ddlNumbers.OnEvent("Change", (*) => fSetDisplayFormat(true))
oUi.ddlLang.OnEvent("Change", (*) => fSetLanguage(oUi.ddlLang.Value = 2 ? "pt" : "en"))
oUi.statusBar := oMainWin.AddStatusBar()
; controls between the folder field and the grid: they move down as the field grows (fLayoutFolder); the recompress
; block is created there too, but fOnSize places it
aBelowFolder := [], oInBlock := Map()
for aEntry in oUi.aRepackBlock
    oInBlock[aEntry[1].Hwnd] := true
for hControl, oControl in oMainWin {
    oControl.GetPos(, &iControlY)
    if (iControlY > 40 && iControlY < iGridTopBase && !oInBlock.Has(hControl))
        aBelowFolder.Push([oControl, iControlY])
}

fStartScale()
fLoadSettings()
fParseCommandLine()
fApplyLanguage()
C7z.fLocate()
fShowEngineInfo()
fSetDebug(oUi.chkDebugLog.Value)
; default size: 1440x720, less on a small screen (1366x768); laid out hidden, then placed as last time
MonitorGetWorkArea(, &iWorkLeft, &iWorkTop, &iWorkRight, &iWorkBottom)
oMainWin.Show("Hide w" Round(CUiScale.nFactor * Max(iMinClientWidth, Min(1440, Floor((iWorkRight - iWorkLeft) / CUiScale.nFactor) - 16)))
    . " h" Round(CUiScale.nFactor * Max(iMinClientHeight, Min(720, Floor((iWorkBottom - iWorkTop) / CUiScale.nFactor) - 40))))
fRestoreWindowPlacement()
fScheduleRepaint()   ; first paint after the window shows
fUpdateButtonStates()
fSetupStatusVersion()
OnMessage(0x200, fOnModeMouseMove)   ; WM_MOUSEMOVE: extra extensions tooltip over the mode buttons
OnMessage(0x100, fOnFolderKeyDown) ; WM_KEYDOWN: Enter in the folder field, Delete in the path history
OnMessage(0x202, fOnPopupClick)    ; WM_LBUTTONUP in the path history
OnMessage(0x202, fOnHeaderRelease) ; WM_LBUTTONUP on the titles of the grid: a column may have another width
OnMessage(0x6, fOnActivate)        ; WM_ACTIVATE: the path history closes when it loses the focus
OnMessage(0x100, fOnGridKeyDown)   ; WM_KEYDOWN: Space on several selected rows
fSetStatus(oApp.xScale = oApp.xScaleSaved ? fsLoc("sbReady") : fsLoc("sbScaleFit", oApp.xScaleSaved, oApp.xScale))
OnExit(fOnExitCleanup)
CLatestVersion.fStart(sAppName, sAppVersion, fPaintVersion)

; ----------------------------------------------------------------------------- language
; Returns the UI text for a key in the current language, filling its {} placeholders.
;   psKey - oStrings key (unknown keys are returned as-is); paParams - values for the placeholders
;   (integers get the thousands separator).
fsLoc(psKey, paParams*) {
    aTexts := oStrings.Has(psKey) ? oStrings[psKey] : [psKey, psKey]
    sTemplate := aTexts[oApp.sLang = "pt" ? 2 : 1]
    if !paParams.Length
        return sTemplate
    aDisplayParams := []
    for xParam in paParams
        aDisplayParams.Push(xParam is Integer ? fsFormatNumber(xParam) : xParam)
    return Format(sTemplate, aDisplayParams*)
}

; Renders a stored note [key, params...] in the current language (params that are keys are translated).
;   paNote - array, or "" (renders as "").
fsNoteText(paNote) {
    if !IsObject(paNote)
        return paNote
    aParams := []
    for iIndex, xParam in paNote
        if (iIndex > 1)
            aParams.Push(xParam is String && oStrings.Has(xParam) ? fsLoc(xParam) : xParam)
    return fsLoc(paNote[1], aParams*)
}

; Creates a main-window control with a translatable text (sized for the longer translation).
;   psControlType - AHK control type; psOptions - GUI options; psKey - oStrings key.
foAddLocalized(psControlType, psOptions, psKey) {
    sLongest := StrLen(oStrings[psKey][1]) >= StrLen(oStrings[psKey][2]) ? oStrings[psKey][1] : oStrings[psKey][2]
    oControl := oMainWin.Add(psControlType, psOptions CUiScale.fsCheckSize(psControlType, psOptions, sLongest, oUi.aModeButtons.Length ? oUi.aModeButtons[1] : 0), sLongest)
    oControl.aScaleTexts := oStrings[psKey]
    oControl.Text := fsLoc(psKey)
    oApp.aLocalized.Push([oControl, psKey])
    return oControl
}

; Creates a drop-down list with translatable items; the first item starts selected.
;   psOptions - GUI options; paItemKeys - oStrings keys of the items.
foAddLocalizedList(psOptions, paItemKeys) {
    aItemTexts := []
    for sItemKey in paItemKeys
        aItemTexts.Push(fsLoc(sItemKey))
    oDropDown := oMainWin.AddDropDownList(psOptions " Choose1", aItemTexts)
    oApp.aLocalizedLists.Push([oDropDown, paItemKeys])
    return oDropDown
}

; Switches the UI language.
;   psLang - "en" or "pt".
; Applies the size units and number format chosen in the bottom strip.
;   plRefresh - true when the user changed a list: re-renders the texts and the grid
;               and shows an example in the status bar.
fSetDisplayFormat(plRefresh := false) {
    oApp.sUnitStyle := oUi.ddlUnits.Value = 2 ? "si" : "binary"
    oApp.sNumberStyle := oUi.ddlNumbers.Value = 2 ? "us" : "eu"
    if !plRefresh
        return
    fApplyLanguage()
    fUpdateButtonStates()   ; typed sizes now mean another number of bytes
    fSetStatus(fsLoc("sbFormat", fsFormatNumber(1234567.89, 2), fsFormatBytes(1536000000)))
}

fSetLanguage(psLang) {
    oApp.sLang := psLang
    fApplyLanguage()
    fShowEngineInfo()
    fSetStatus(fsLoc("sbLanguage"))
}

; Re-applies all texts (controls, lists, grid headers, title) and re-renders the grid.
fApplyLanguage() {
    for aPair in oApp.aLocalized
        aPair[1].Text := fsLoc(aPair[2])
    for aPair in oApp.aLocalizedLists {
        oDropDown := aPair[1], iSelectedIndex := oDropDown.Value
        aItemTexts := []
        for sItemKey in aPair[2]
            aItemTexts.Push(fsLoc(sItemKey))
        oDropDown.Delete(), oDropDown.Add(aItemTexts), oDropDown.Value := iSelectedIndex
    }
    fFillScaleList()
    for oSizeEdit in [oUi.edMinSize, oUi.edMaxSize, oUi.edScanMin, oUi.edScanMax, oUi.edScanParallel]
        SendMessage(0x1501, 1, StrPtr(fsLoc("sizeCueNone")), oSizeEdit)   ; EM_SETCUEBANNER
    SendMessage(0x1501, 1, StrPtr(fsLoc("cueNewPwd")), oUi.edNewPwd)
    SendMessage(0x1501, 1, StrPtr(fsLoc("cueDateOffset")), oUi.edDateOffset)
    for iColumnNumber, sColumnKey in aColumnKeys
        oUi.lv.ModifyCol(iColumnNumber, , fsColumnTitle(iColumnNumber))
    fApplyModeTexts()
    fRefreshModeLabels()
    SetTimer(fShowDisk, -300)
    oMainWin.Title := fsLoc("appTitle")
    if oApp.aRows.Length
        fRebuildGrid()
    else
        fApplyColumnLayout()
    fUpdateLinksButton()
}

; Columns the grid shows in the current mode, in display order. The only list of them: the layout of the grid
; (fApplyColumnLayout) and "Group by" (fFillGroupList) both use it, so a new column goes here.
; Archives: the inner file/folder counts come right after "Unpacked"; the signature columns only when the list has
; self-extracting files. Modes 1-4: each difference comes right after its date; the columns of faOptionalColumns
; only when some row has something there (as noted by the last fApplyColumnLayout). Mode 5: iColDateSource = checksum file.
faVisibleColumns() {
    aColumns := faModeColumns()
    if !oUi.chkIgnoreFileLinks.Value
        for iPosition, iColumn in aColumns
            if (iColumn = iColType) {
                aColumns.InsertAt(iPosition + 1, iColSymlink)
                break
            }
    if oUi.chkCloudSum.Value
        for iPosition, iColumn in aColumns
            if (iColumn = iColSidecar) {
                aColumns.InsertAt(iPosition + 1, iColCloudMd5, iColPlace)
                break
            }
    if (oApp.aRoots.Length > 1)
        aColumns.InsertAt(2, iColRoot)
    for iOptional in faOptionalColumns()
        if !oApp.oColumnsShown.Has(iOptional)
            fRemoveValue(aColumns, iOptional)
    return aColumns
}

; Columns that hide when no row has anything there: symlink, dates and differences (Rafael, 2026-12-31). "Newest item" (Archives) always shows.
faOptionalColumns() => oApp.iMode = iAnyFileMode ? [iColSymlink] : oApp.iMode = 1 ? [iColSymlink, iColDelta, iColSigDate, iColDeltaSig, iColDateSource]
    : [iColSymlink, iColSigDate, iColDeltaSig, iColNewest, iColDelta, iColDateSource]

; Notes which of those columns have something to show in the rows of the grid. Only fApplyColumnLayout calls it:
; the columns must not change between the filling of the "Group by" list and its use.
fNoteShownColumns() {
    oShown := Map(), aOptional := faOptionalColumns()
    if aOptional.Length
        for oRow in oApp.aRows {
            if (oRow.lRemoved || flRowHidden(oRow))
                continue
            for iColumn in aOptional
                if (!oShown.Has(iColumn) && flHasText(oRow, iColumn))
                    oShown[iColumn] := true
            if (oShown.Count = aOptional.Length)
                break
        }
    oApp.oColumnsShown := oShown
}

; Tells whether a row has something in one of the columns of faOptionalColumns.
flHasText(poRow, piColumn) {
    switch piColumn {
        case iColSymlink: return poRow.lSymlink
        case iColNewest: return ftNewest(poRow) > 0
        case iColSigDate: return poRow.tSigned > 0 || (oApp.iMode = 1 && poRow.iSignatures > 0)   ; "Signed, no date"
        case iColDateSource: return fsSignatureSource(poRow) != "" || (oApp.iMode != 1 && poRow.sMetaKind != "")
    }
    return fsDeltaText(fxDateDelta(poRow, piColumn)) != ""
}

; The columns of the current mode, without the optional ones (symlink, cloud, scanned folder) and with every date.
faModeColumns() {
    if (oApp.iMode = iAnyFileMode)
        return [iColStatus, iColPath, iColType, iColSize, iColArcDate, iColSidecar, iColDateSource, iColLinks, iColDuplicate]
    if (oApp.iMode != 1)
        return [iColStatus, iColPath, iColType, iColSize, iColArcDate, iColSigDate, iColDeltaSig, iColNewest, iColDelta, iColDateSource
            , iColSidecar, iColLinks, iColDuplicate]
    aColumns := [iColStatus, iColPath, iColType, iColSize, iColUnpacked, iColFilesIn, iColFoldersIn, iColRatio, 7, iColLevel, 9
        , iColPassword, 11, iColArcDate, iColNewest, iColDelta]
    for oRow in oApp.aRows
        if (oRow.sKind = "sfx" && !oRow.lRemoved) {
            aColumns.Push(iColSigDate, iColDeltaSig, iColDateSource)
            break
        }
    aColumns.Push(14, iColSidecar, 16, iColNames, iColLinks, iColDuplicate)
    return aColumns
}

; Columns offered in "Group by": the visible ones but the path.
faGroupableColumns() {
    aColumns := []
    for iColumn in faVisibleColumns()
        if (iColumn != iColPath)
            aColumns.Push(iColumn)
    return aColumns
}

; "Group by" list: none + the groupable columns, rebuilt when they (or their titles) changed. The chosen column
; (oApp.iGroupColumn) stays selected; while it is not in the grid the list shows "(none)".
fFillGroupList() {
    aItems := [fsLoc("groupNone")], iChoice := 1
    for iColumn in faGroupableColumns() {
        aItems.Push(fsColumnTitle(iColumn))
        if (iColumn = oApp.iGroupColumn)
            iChoice := aItems.Length
    }
    sItems := fsJoinArray(aItems, "|")
    if (sItems != oApp.sGroupItems) {
        oApp.sGroupItems := sItems
        oUi.ddlGroup.Delete(), oUi.ddlGroup.Add(aItems)
    }
    if (oUi.ddlGroup.Value != iChoice)
        oUi.ddlGroup.Value := iChoice
}

; "Group by" chosen by the user.
fOnGroupChanged(*) {
    iChoice := oUi.ddlGroup.Value
    oApp.iGroupColumn := iChoice > 1 ? faGroupableColumns()[iChoice - 1] : 0
    fApplyGrouping()
}

; Grid column title in the current language and mode (modes 2-4 rename the path and date columns).
;   piColumn - column number (1-based, visible columns).
fsColumnTitle(piColumn) {
    if (oApp.iMode != 1)
        switch piColumn {
            case iColPath: return fsLoc("colFile")
            case iColDateSource: return fsLoc(oApp.iMode = iAnyFileMode ? "colSumFile" : "colDateSource")
            case iColNewest: return fsLoc(oApp.iMode = 4 ? "colDocDate" : "colMetaDate")
            case iColDelta: return fsLoc(oApp.iMode = 4 ? "colDeltaDoc" : "colDeltaMeta")
        }
    return fsLoc(aColumnKeys[piColumn])
}

; ----------------------------------------------------------------------------- modes
; Mode buttons: 1 archives, 2 Microsoft execs and packs, 3 Android packages, 4 documents, 5 any file. The list of
; another mode is cleared (its rows have other columns); the window texts and enabled blocks follow.
;   piMode - 1 to 5.
fSetMode(piMode, *) {
    if oApp.lBusy {
        oUi.aModeButtons[oApp.iMode].Value := 1
        return
    }
    if (piMode = oApp.iMode)
        return
    oApp.iMode := piMode
    oUi.aModeButtons[piMode].Value := 1
    if oApp.aRows.Length {
        oApp.aRows := []
        fRemoveGroups()
        fClearGrid()
    }
    oApp.iGroupColumn := 0
    fApplyLanguage()
    fUpdateButtonStates()
    oMainWin.GetClientPos(, , &iClientWidth, &iClientHeight)   ; show or hide the recompress block, resize the grid
    fOnSize(oMainWin, 0, iClientWidth / CUiScale.nFactor, iClientHeight / CUiScale.nFactor)
    fSetStatus(fsLoc("sbModeChanged", fsLoc(aModeKeys[piMode])))
}

; Texts and buttons that change with the mode (after the language texts).
fApplyModeTexts() {
    iMode := oApp.iMode
    oUi.btnSetDate.Text := fsLoc(iMode = 1 || iMode = iAnyFileMode ? "btnSetDate" : iMode = 4 ? "btnSetDocDate" : "btnSetMetaDate")
    oUi.btnCheckCandidates.Text := fsLoc(iMode = 1 ? "btnCheckCandidates" : iMode = iAnyFileMode ? "btnCheckBadSums" : "btnCheckSigned")
    oUi.btnCheckProtected.Text := fsLoc(iMode = 1 ? "btnCheckProtected" : iMode = iAnyFileMode ? "btnCheckNoSums" : "btnCheckUnsigned")
    oUi.btnRepack.Visible := iMode = 1
    oUi.btnSigDate.Visible := iMode != iAnyFileMode
    oUi.btnVerifySums.Visible := iMode = iAnyFileMode
    oUi.btnSetDate.Visible := iMode != iAnyFileMode
    oUi.btnSumDate.Visible := iMode = iAnyFileMode
    oUi.btnRetest.Visible := iMode != iAnyFileMode
    oUi.btnSplitList.Visible := iMode = iAnyFileMode
    oUi.btnUpdateSums.Visible := iMode = iAnyFileMode
    for oControl in [oUi.chkListNoSums, oUi.chkListMissing, oUi.btnAddToList, oUi.btnRemoveListed, oUi.btnCheckMissing]
        oControl.Visible := iMode = iAnyFileMode
    for oControl in [oUi.lblDateOffset, oUi.edDateOffset, oUi.btnOffsetHelp]
        oControl.Visible := iMode != iAnyFileMode
    fLayoutGridButtons()
}

; Buttons under the grid, in order: the ones that check rows, then the actions ("" = wider gap).
faGridButtons() => [oUi.btnCheckCandidates, oUi.btnCheckProtected, oUi.btnCheckMissing, oUi.btnCheckAll, oUi.btnCheckNone, oUi.btnToggle, oUi.btnCheckDup, oUi.btnDeleteDup, ""
    , oUi.btnRetest, oUi.btnSetDate, oUi.btnSigDate, oUi.btnRepack
    , oUi.btnVerifySums, oUi.btnUpdateSums, oUi.btnAddToList, oUi.btnRemoveListed, oUi.btnSplitList, oUi.btnSumDate, oUi.btnMakeSums]

; Places the visible buttons under the grid side by side, each as wide as its text in the current language; the
; space around the texts shrinks (24 to 8) when the row, with the "↔" at its end, would not fit in the smallest window.
fLayoutGridButtons() {
    fScale := CUiScale.nFactor, iTexts := 0, iGaps := 0, aPlaced := []
    for oButton in faGridButtons() {
        if !IsObject(oButton)
            iGaps += 8
        else if oButton.Visible {
            iTextWidth := Ceil(fiTextPixels(oButton, oButton.Text) / fScale)
            aPlaced.Push([oButton, iTextWidth, iGaps]), iTexts += iTextWidth
        }
    }
    oUi.lblCheck.GetPos(&iX)
    iX += Ceil(fiTextPixels(oUi.lblCheck, oUi.lblCheck.Text) / fScale) + 8
    iPadding := Max(8, Min(24, (1310 - iX - iTexts - iGaps - 4 * (aPlaced.Length - 1)) // aPlaced.Length))
    for aEntry in aPlaced {
        aEntry[1].Move(iX + aEntry[3], , aEntry[2] + iPadding)
        iX += aEntry[2] + iPadding + 4
    }
    fScheduleRepaint()
}

; Controls used only by the archives mode (passwords, archive scan options, recompress block).
faArchiveOnlyControls() {
    aControls := [oUi.lblPasswords, oUi.edPasswords, oUi.lblInnerRules, oUi.edInnerRules, oUi.btnInnerHelp, oUi.chkInclFolders, oUi.chkIntegrity, oUi.chkVerifyInternal
        , oUi.grpRepack, oUi.rdoPwdRemove, oUi.rdoPwdNew, oUi.edNewPwd, oUi.chkEncryptNames, oUi.ddlDateMode, oUi.ddlOriginal
        , oUi.ddlTempMode, oUi.edParallel, oUi.ddlJobs, oUi.ddlOutput
        , oUi.chkInternalSum, oUi.chkExternalSum, oUi.ddlAlgorithm, oUi.ddlSizeBase, oUi.edMinSize, oUi.btnMinUp
        , oUi.btnMinDown, oUi.btnSizeSwap, oUi.edMaxSize, oUi.btnMaxUp, oUi.btnMaxDown, oUi.btnRetest]
    for oLabel in oUi.aRepackLabels
        aControls.Push(oLabel)
    return aControls
}

; ----------------------------------------------------------------------------- extra extensions
; Extensions typed by the user for modes 1 and 2 (oApp.aExtraExt, saved in the INI). They never add a
; format: mode 1 opens them with the archive handlers it already has, mode 2 picks its reader by content.

; Normalizes an extension list typed by the user: lowercase, no dots or "*", letters/digits/_/- only,
; no duplicates, separated by one space.
fsNormalizeExtensions(psText) {
    sText := StrLower(psText)
    for sSeparator in [",", ";", "`r", "`n", "`t", "|"]
        sText := StrReplace(sText, sSeparator, " ")
    oSeen := Map(), aExtensions := []
    for sToken in StrSplit(sText, " ") {
        sToken := LTrim(sToken, "*.")
        if (sToken = "" || oSeen.Has(sToken))
            continue
        lValid := true
        Loop Parse sToken
            if !(IsAlnum(A_LoopField) || A_LoopField = "_" || A_LoopField = "-")
                lValid := false
        if lValid
            oSeen[sToken] := true, aExtensions.Push(sToken)
    }
    return fsJoinArray(aExtensions, " ")
}

; Puts the extra extensions to work: mode 1 (oApp.oExtraArchive) and mode 2 (reader kind "auto" in
; oModeKinds[2]; built-in extensions keep their own reader). Refreshes the mode labels.
fApplyExtraExtensions() {
    oApp.oExtraArchive := Map(), oApp.oExtraArchive.CaseSense := false
    for sExtension in StrSplit(oApp.aExtraExt[1], " ")
        if (sExtension != "")
            oApp.oExtraArchive[sExtension] := true
    oKinds := Map(), oKinds.CaseSense := false
    for aType in aModeTypes[2]
        for sExtension in StrSplit(aType[2], " ")
            if (sExtension != "")
                oKinds[sExtension] := aType[1]
    for sExtension in StrSplit(oApp.aExtraExt[2], " ")
        if (sExtension != "" && !oKinds.Has(sExtension))
            oKinds[sExtension] := "auto"
    oModeKinds[2] := oKinds
    fRefreshModeLabels()
}

; Mode buttons: "*" after the name of a mode that has extra extensions.
fRefreshModeLabels() {
    if !oApp.HasOwnProp("aExtraExt")
        return
    for iModeIndex, oModeButton in oUi.aModeButtons
        oModeButton.Text := fsLoc(aModeKeys[iModeIndex]) (iModeIndex <= 2 && oApp.aExtraExt[iModeIndex] != "" ? " *" : "")
    ; they share the room up to the "?" button: each one its text plus the same padding
    fScale := CUiScale.nFactor, iRoom := 0, aTextWidths := []
    oUi.btnModeHelp.GetPos(&iHelpX), oUi.aModeButtons[1].GetPos(&iX)
    for oModeButton in oUi.aModeButtons
        aTextWidths.Push(Ceil(fiTextPixels(oModeButton, oModeButton.Text) / fScale)), iRoom -= aTextWidths[A_Index]
    iPadding := (iRoom + iHelpX - 4 - iX - 2 * (aTextWidths.Length - 1)) // aTextWidths.Length
    for iModeIndex, oModeButton in oUi.aModeButtons {
        oModeButton.Move(iX, , aTextWidths[iModeIndex] + iPadding)
        iX += aTextWidths[iModeIndex] + iPadding + 2
    }
}

; "+" button: a small window to edit the extra extensions of the current mode (1 or 2).
fEditExtraExtensions(*) {
    iMode := oApp.iMode
    if (iMode > 2 || oApp.lBusy)
        return
    oDialog := Gui("+Owner" oMainWin.Hwnd " -DPIScale -MinimizeBox", fsLoc("dlgExtTitle", fsLoc(aModeKeys[iMode])))
    oDialog.SetFont("s9", "Segoe UI")
    oDialog.AddText("x12 y12 w380", fsLoc("dlgExtText"))
    oEdit := oDialog.AddEdit("x12 y+8 w380 r4", StrReplace(oApp.aExtraExt[iMode], " ", "`r`n"))
    oOk := oDialog.AddButton("x212 y+10 w88 h26 Default", fsLoc("dlgOk"))
    oCancel := oDialog.AddButton("x+4 yp w88 h26", fsLoc("dlgCancel"))
    oState := {lSaved: false}   ; set by fSave (a property, so the nested function changes it here)
    oOk.OnEvent("Click", fSave)
    oCancel.OnEvent("Click", (*) => oDialog.Destroy())
    oDialog.OnEvent("Escape", (*) => oDialog.Destroy())
    hDialog := oDialog.Hwnd
    oMainWin.Opt("+Disabled")
    CUiScale.fShow(oDialog)
    WinWaitClose("ahk_id " hDialog)
    oMainWin.Opt("-Disabled")
    WinActivate("ahk_id " oMainWin.Hwnd)
    if oState.lSaved {
        fApplyExtraExtensions()
        fSaveSettings()
        fSetStatus(fsLoc("sbExtSaved", oApp.aExtraExt[iMode] != "" ? oApp.aExtraExt[iMode] : fsLoc("sbExtNone")))
    }

    fSave(*) {
        oApp.aExtraExt[iMode] := fsNormalizeExtensions(oEdit.Value)
        oState.lSaved := true
        oDialog.Destroy()
    }
}

; WM_MOUSEMOVE over a mode button with extra extensions: tooltip listing them (hidden by a timer once the
; pointer leaves the button).
fOnModeMouseMove(pwParam, plParam, piMsg, phWnd) {
    if !oApp.HasOwnProp("aExtraExt")
        return
    if (phWnd = oUi.lblDiskSpeed.Hwnd || phWnd = oUi.lblDisk.Hwnd || phWnd = oUi.btnDiskTest.Hwnd) {
        sTip := phWnd = oUi.btnDiskTest.Hwnd ? fsLoc("tipDiskTest") : fsDiskTip()
        if (sTip != "" && oApp.hModeTip != phWnd) {
            ToolTip(sTip, , , 18)
            oApp.hModeTip := phWnd
            SetTimer(fHideModeTip, 250)
        }
        return
    }
    if (phWnd = oUi.btnFolderAdd.Hwnd || phWnd = oUi.btnFolderHistory.Hwnd) {
        if (oApp.hModeTip != phWnd) {
            ToolTip(fsLoc(phWnd = oUi.btnFolderAdd.Hwnd ? "tipFolderAdd" : "tipFolderHistory"), , , 18)
            oApp.hModeTip := phWnd
            SetTimer(fHideModeTip, 250)
        }
        return
    }
    if (phWnd = oUi.btnListAdd.Hwnd || phWnd = oUi.btnFitColumns.Hwnd) {
        if (oApp.hModeTip != phWnd) {
            ToolTip(fsLoc(phWnd = oUi.btnListAdd.Hwnd ? "tipListAdd" : "tipFitColumns"), , , 18)
            oApp.hModeTip := phWnd
            SetTimer(fHideModeTip, 250)
        }
        return
    }
    if (phWnd = oUi.edDateOffset.Hwnd || phWnd = oUi.lblDateOffset.Hwnd) {
        if (oApp.hModeTip != phWnd) {
            ToolTip(fsLoc("tipDateOffset", fsOffsetText()), , , 18)
            oApp.hModeTip := phWnd
            SetTimer(fHideModeTip, 250)
        }
        return
    }
    if (phWnd = oUi.ddlScale.Hwnd) {
        if (oApp.hModeTip != phWnd) {
            ToolTip(fsLoc("tipScale", Round(A_ScreenDPI * 100 / 96)), , , 18)
            oApp.hModeTip := phWnd
            SetTimer(fHideModeTip, 250)
        }
        return
    }
    for iModeIndex, oModeButton in oUi.aModeButtons {
        if (oModeButton.Hwnd != phWnd)
            continue
        if (iModeIndex <= 2 && oApp.aExtraExt[iModeIndex] != "" && oApp.hModeTip != phWnd) {
            ToolTip(fsLoc("tipExtraExt", oApp.aExtraExt[iModeIndex]), , , 18)
            oApp.hModeTip := phWnd
            SetTimer(fHideModeTip, 250)
        }
        return
    }
}

fHideModeTip() {
    MouseGetPos(, , , &hControl, 2)
    if (hControl = oApp.hModeTip)
        return
    ToolTip(, , , 18)
    oApp.hModeTip := 0
    SetTimer(fHideModeTip, 0)
}

; Reader of a mode 2 file with an extra extension, from its first bytes: PE ("MZ"), Windows Installer
; (OLE compound), CAB ("MSCF"), MSIX/AppX (ZIP), catalog (DER SEQUENCE), else a script signature block.
;   psPath - full path.
fsSniffSignedKind(psPath) {
    sError := ""
    oHead := foReadFileBytes(psPath, 0, 8, &sError)
    if !IsObject(oHead)
        return "ps"
    sHex := fsBytesToHex(oHead, 8)
    if (SubStr(sHex, 1, 4) = "4d5a")
        return "pe"
    if (SubStr(sHex, 1, 16) = "d0cf11e0a1b11ae1")
        return "msi"
    if (SubStr(sHex, 1, 8) = "4d534346")
        return "cab"
    if (SubStr(sHex, 1, 8) = "504b0304")
        return "appx"
    if (SubStr(sHex, 1, 2) = "30" && InStr("80,81,82,83,84", SubStr(sHex, 3, 2)))
        return "cat"
    return "ps"
}

; ----------------------------------------------------------------------------- checksum sidecars (any mode)
; "Checksum sidecar…" button: menu of algorithms (the last one used is checked).
fShowSidecarMenu(*) {
    if oApp.lBusy
        return
    oMenu := Menu(), lCloud := false
    for iIndex in faCheckedIndexes()
        lCloud := lCloud || oApp.aRows[iIndex].sCloudMd5 != ""
    for sAlgorithmKey in aAlgorithmOrder {
        sLabel := oAlgorithms[sAlgorithmKey].sDisplay (sAlgorithmKey = "MD5" && lCloud ? "  " fsLoc("menuCloudHas") : "")
        oMenu.Add(sLabel, fDoMakeSidecars.Bind(sAlgorithmKey))
        if (sAlgorithmKey = oApp.sSidecarAlgorithm)
            oMenu.Check(sLabel)
    }
    oMenu.Show()
}

; Makes a sidecar (file.ext.<algorithm extension>, dated like the file) for each checked row and for the
; other hard links of its file; a sidecar that already exists is kept (its dates aligned). A volume set gets
; one sidecar listing all its parts (fMakeVolumeSetSidecar). With two or more files checked it first asks
; how to group them (fiAskSidecarGrouping); grouped lists are made by fMakeGroupedSidecars. Before that, when the
; cloud has the MD5 of some of them, it asks if that MD5 is used, also instead of another algorithm (fiAskHashSource).
;   psAlgorithm - oAlgorithms key.
fDoMakeSidecars(psAlgorithm, *) {
    aErrors := [], iDone := 0, iExisting := 0
    aChecked := faCheckedInOrder(), aFiles := []
    for iIndex in aChecked
        for sPart in oApp.aRows[iIndex].aParts
            aFiles.Push(sPart)
    if !(iSource := fiAskHashSource(aFiles, psAlgorithm)) {
        fSetStatus(fsLoc("sbCanceled"))
        return
    }
    if (iSource >= 2)
        psAlgorithm := "MD5"
    oApp.sSidecarAlgorithm := psAlgorithm
    iGrouping := 1
    if (aFiles.Length > 1 && aChecked.Length > 1) {
        iGrouping := fiAskSidecarGrouping(aFiles, psAlgorithm)
        if !iGrouping
            return
    }
    fSetBusy(true)
    try {
        fBeginWork(faToRead(aFiles, iSource))
        if (iGrouping > 1) {
            fMakeGroupedSidecars(aFiles, iGrouping, psAlgorithm, iSource, aErrors, &iDone, &iExisting)
            aChecked := oApp.lCancel ? [] : aChecked   ; rows refreshed below
            oApp.oSumCache := Map()   ; the new lists are read again
        }
        for iIndex in aChecked {
            if (iGrouping > 1) {   ; grouped: only refresh what the rows show
                oRow := oApp.aRows[iIndex]
                oRow.aChecksumFiles := faFolderChecksumFiles(oRow.sFolder)
                if (oApp.iMode = iAnyFileMode)
                    fAddGroupedSums(oRow, aFiles, iGrouping, psAlgorithm)
                fFindSums(oRow)
                fReadCloudState(oRow)
                fUpdateGridRow(oRow)
                continue
            }
            if oApp.lCancel
                break
            oRow := oApp.aRows[iIndex]
            if (oRow.aParts.Length > 1)   ; volume set: one sidecar for all the parts
                fMakeVolumeSetSidecar(oRow, psAlgorithm, iSource, aErrors, &iDone, &iExisting)
            else {
                for sPart in oRow.aParts {
                    if oApp.lCancel
                        break
                    sExtension := oAlgorithms[psAlgorithm].sExtension
                    oPartInfo := foQueryFile(sPart)
                    ; every name of the file: this one first, then its other hard links
                    aNames := [sPart]
                    if (foLinkInfo(sPart).iLinks > 1)
                        for sLink in faHardLinkPaths(sPart)
                            if (sLink != sPart)
                                aNames.Push(sLink)
                    sHash := ""   ; computed once, only when some name lacks a sidecar
                    for sName in aNames {
                        sSidecar := sName "." sExtension
                        if foQueryFile(sSidecar).lExists {
                            iExisting++
                            fsSetTimes(sSidecar, oPartInfo.tCreatedFiletime, oPartInfo.tModifiedFiletime)
                            continue
                        }
                        if (sHash = "") {
                            sError := ""
                            aDigests := faHashOf(sPart, [psAlgorithm], iSource, &sError)
                            if !IsObject(aDigests) {
                                if !oApp.lCancel
                                    aErrors.Push(fsShownPath(sPart) " — " sError)
                                break
                            }
                            sHash := aDigests[1]
                            if ((sListedIn := fsSumContradicting(oRow, psAlgorithm, sHash)) != "") {
                                aErrors.Push(fsShownPath(sPart) " — " fsLoc("errSumDiffers", fsShownPath(sListedIn)))
                                break
                            }
                        }
                        sLine := fsNewSidecarLine(psAlgorithm, sHash, fsFileName(sName)) "`n"
                        if ((sError := fsWriteNewTextFile(fsLongPath(sSidecar), sLine)) != "") {
                            aErrors.Push(sSidecar " — " sError)
                            continue
                        }
                        fsSetTimes(sSidecar, oPartInfo.tCreatedFiletime, oPartInfo.tModifiedFiletime)
                        iDone++
                    }
                }
            }
            oRow.aChecksumFiles := faFolderChecksumFiles(oRow.sFolder)
            fFindSums(oRow)
            fReadCloudState(oRow)
            fUpdateGridRow(oRow)
        }
    } finally {
        fSetBusy(false)
    }
    fUpdateButtonStates()
    fSaveSettings()
    fSetStatus(fsLoc("sbSidecarsMade", iDone, iExisting, aErrors.Length))
    fShowErrors(aErrors, "errsSidecars")
}

; Asks how to group the sidecars of several checked files (Rafael, 2026-12-14): 1 one per file, 2 one for all
; relative to the scanned folder, 3 one for all relative to their deepest common folder, 4 one per folder.
; The last choice is preselected. Returns the choice, or 0 when cancelled.
;   paFiles - full paths of the files; psAlgorithm - oAlgorithms key.
fiAskSidecarGrouping(paFiles, psAlgorithm) {
    sExtension := oAlgorithms[psAlgorithm].sExtension
    fsLabel(paGroups, psKey) => paGroups.Length = 1 ? fsLoc(psKey, fsSidecarPathOf(paGroups[1].sFolder, sExtension))
        : fsLoc(psKey "Many", paGroups.Length, fsSidecarPathOf(paGroups[1].sFolder, sExtension))
    iFolders := foSidecarGroups(paFiles, 4).Length
    oResult := {iChoice: 0}
    oDialog := Gui("+Owner" oMainWin.Hwnd " -DPIScale -MinimizeBox", fsLoc("dlgGroupTitle", oAlgorithms[psAlgorithm].sDisplay))
    oDialog.SetFont("s9", "Segoe UI")
    oDialog.AddText("x12 y12 w620", fsLoc("dlgGroupIntro", paFiles.Length))
    aRadios := []
    aRadios.Push(oDialog.AddRadio("x20 y+10 w610 Group", fsLoc("grpOnePerFile")))
    aRadios.Push(oDialog.AddRadio("x20 y+8 w610 r2", fsLabel(foSidecarGroups(paFiles, 2), "grpAllBase")))
    aRadios.Push(oDialog.AddRadio("x20 y+8 w610 r2", fsLabel(foSidecarGroups(paFiles, 3), "grpAllCommon")))
    aRadios.Push(oDialog.AddRadio("x20 y+8 w610", fsLoc("grpPerFolder", iFolders)))
    aRadios[oApp.iSidecarGrouping].Value := 1
    oOk := oDialog.AddButton("x440 y+16 w90 h26 Default", fsLoc("btnOk"))
    oCancel := oDialog.AddButton("x+8 yp w90 h26", fsLoc("btnCancel"))
    oOk.OnEvent("Click", fChoose)
    oCancel.OnEvent("Click", (*) => oDialog.Destroy())
    oDialog.OnEvent("Close", (*) => oDialog.Destroy())
    oDialog.OnEvent("Escape", (*) => oDialog.Destroy())
    hDialog := oDialog.Hwnd
    oMainWin.Opt("+Disabled")
    CUiScale.fShow(oDialog)
    WinWaitClose("ahk_id " hDialog)
    oMainWin.Opt("-Disabled")
    WinActivate("ahk_id " oMainWin.Hwnd)
    if oResult.iChoice
        oApp.iSidecarGrouping := oResult.iChoice
    return oResult.iChoice

    fChoose(*) {
        for iIndex, oRadio in aRadios
            if oRadio.Value
                oResult.iChoice := iIndex
        oDialog.Destroy()
    }
}

; Asks where the hashes of the checked files come from, when Google Drive already has the MD5 of some of them
; (Rafael, 2026-12-25). Returns 1 the content of the files (also without asking, when no file has such an MD5),
; 2 the MD5 of the cloud, 3 the content of the files on this PC and the MD5 of the cloud for the others, 0 cancelled.
;   paFiles - full paths; psAlgorithm - chosen algorithm (oAlgorithms key): with another one than MD5, the
;   question is whether to make MD5 instead.
fiAskHashSource(paFiles, psAlgorithm) {
    iWithMd5 := 0, iOnline := 0, iBytes := 0, iCloudOnline := 0, lCanceled := false
    fForgetDriveFolders()
    fSetBusy(true)
    try
        for iIndex, sFile in paFiles {
            if (lCanceled := oApp.lCancel)
                break
            if !Mod(iIndex, 50)
                fShowProgress(fsLoc("sbCloudReading", iIndex, paFiles.Length))
            oInfo := foQueryFile(sFile)
            lOnline := flIsOnlineOnly(oInfo.iAttr) || flDriveOnlineOnly(sFile, oInfo.iAttr)
            lHasMd5 := fsDriveMd5(sFile, oInfo.iAttr) != ""
            iWithMd5 += lHasMd5, iCloudOnline += lHasMd5 && lOnline
            if lOnline
                iOnline++, iBytes += Max(0, oInfo.iSize)
        }
    finally
        fSetBusy(false)
    if lCanceled
        return 0
    if !iWithMd5
        return 1
    sName := oAlgorithms[psAlgorithm].sDisplay
    sCloud := psAlgorithm = "MD5" ? fsLoc("srcCloud") : fsLoc("srcCloudInstead", sName)
    if (iWithMd5 < paFiles.Length)
        sCloud .= "`n" fsLoc("srcCloudLeftOut", fsFormatNumber(paFiles.Length - iWithMd5))
    sContent := fsLoc("srcContent", sName)
    if iOnline
        sContent .= "`n" fsLoc(!oUi.chkIncludeOnline.Value ? "srcSkipped" : "srcDownload", fsFormatNumber(iOnline), fsFormatBytes(iBytes))
    oResult := {iChoice: 0}
    oDialog := Gui("+Owner" oMainWin.Hwnd " -DPIScale -MinimizeBox", fsLoc("dlgSourceTitle"))
    oDialog.SetFont("s9", "Segoe UI")
    oDialog.AddText("x12 y12 w620", fsLoc("dlgSourceIntro", fsFormatNumber(iWithMd5), fsFormatNumber(paFiles.Length)
        , fsFormatNumber(paFiles.Length - iOnline), fsFormatNumber(iOnline), fsFormatBytes(iBytes)))
    oCloud := oDialog.AddRadio("x20 y+12 w610 Group", sCloud)
    ; offered when it differs from the others: some files are here, and the cloud has the MD5 of some that are not
    oMixed := psAlgorithm = "MD5" && iOnline < paFiles.Length && iCloudOnline
        ? oDialog.AddRadio("x20 y+10 w610", fsLoc("srcMixed", fsFormatNumber(paFiles.Length - iOnline))) : ""
    oContent := oDialog.AddRadio("x20 y+10 w610", sContent)
    ; the chosen algorithm stays the first choice when it costs no download
    oDefault := psAlgorithm = "MD5" || iOnline ? oCloud : oContent
    oDefault.Value := 1
    oOk := oDialog.AddButton("x440 y+16 w90 h26 Default", fsLoc("btnOk"))
    oCancel := oDialog.AddButton("x+8 yp w90 h26", fsLoc("btnCancel"))
    oOk.OnEvent("Click", (*) => (oResult.iChoice := oCloud.Value ? 2 : oMixed && oMixed.Value ? 3 : 1, oDialog.Destroy()))
    oCancel.OnEvent("Click", (*) => oDialog.Destroy())
    oDialog.OnEvent("Close", (*) => oDialog.Destroy())
    oDialog.OnEvent("Escape", (*) => oDialog.Destroy())
    hDialog := oDialog.Hwnd
    oMainWin.Opt("+Disabled")
    CUiScale.fShow(oDialog)
    WinWaitClose("ahk_id " hDialog)
    oMainWin.Opt("-Disabled")
    WinActivate("ahk_id " oMainWin.Hwnd)
    return oResult.iChoice
}

; Groups files for grouped sidecars. Returns [{sFolder, aFiles}]: piMode 2 one group per scanned folder (as mode 3
; when a file is outside them), 3 one group at the deepest folder common to the files (one per drive or share, when
; they are on several), 4 one group per folder (in the order the folders first appear).
;   paFiles - full paths; piMode - 2, 3 or 4.
foSidecarGroups(paFiles, piMode) {
    lByRoot := piMode = 2
    if lByRoot
        for sFile in paFiles
            lByRoot := lByRoot && fsRootOf(sFile) != ""
    lCommon := piMode != 4 && !lByRoot
    aGroups := [], oByKey := Map(), oByKey.CaseSense := false
    for sFile in paFiles {
        sFolder := fsParentPath(sFile)
        sKey := piMode = 4 ? sFolder : lByRoot ? fsRootOf(sFile) : SubStr(sFolder, 1, fiShareRootLength(sFolder) || 2)
        if !oByKey.Has(sKey)
            aGroups.Push(oByKey[sKey] := {sFolder: lCommon ? sFolder : sKey, aFiles: []})
        oGroup := oByKey[sKey], oGroup.aFiles.Push(sFile)
        while (lCommon && !flIsInFolder(sFolder, oGroup.sFolder)) {
            sParent := fsParentPath(oGroup.sFolder)
            if (sParent = oGroup.sFolder || sParent = "")
                break
            oGroup.sFolder := sParent
        }
    }
    return aGroups
}

; True when psFolder is psAncestor or one of its subfolders (compared without case).
flIsInFolder(psFolder, psAncestor) {
    sAncestor := RTrim(psAncestor, "\")
    return psFolder = sAncestor || SubStr(psFolder, 1, StrLen(sAncestor) + 1) = sAncestor "\"
}

; Path of the grouped sidecar saved in a folder: <folder>\<folder name>.<ext>; a drive root takes its volume
; label, else its letter ("D:\Data.sha256" or "D:\D.sha256").
;   psFolder - folder (no trailing "\"); psExtension - algorithm extension.
fsSidecarPathOf(psFolder, psExtension) {
    sFolder := RTrim(psFolder, "\")
    sName := fsFileName(sFolder)
    if (sName = "" || InStr(sName, ":") || sFolder = sName) {   ; drive root ("D:") or share root
        sLabel := ""
        oLabel := Buffer(2 * 261, 0)
        if DllCall("GetVolumeInformationW", "Str", sFolder "\", "Ptr", oLabel, "UInt", 261, "Ptr", 0, "Ptr", 0, "Ptr", 0, "Ptr", 0, "UInt", 0)
            sLabel := Trim(StrGet(oLabel))
        sName := sLabel != "" && flNameSafePassword(sLabel) ? sLabel : RTrim(SubStr(sFolder, 1, 2), ":")
    }
    return sFolder "\" sName "." psExtension
}

; Makes the grouped sidecars (modes 2-4 of fiAskSidecarGrouping): one checksum list per group, saved in the
; group's folder, paths relative to it ("/" separators, as in ___checksums), sorted. Dates: modified = the
; newest modified date of its files; created = the creation date every file shares (to the second), else
; the folder's own creation date. An existing list of that name is kept as it is (reported).
;   paFiles - full paths; piMode - 2, 3 or 4; psAlgorithm - oAlgorithms key; paErrors - output;
;   piSource - see fiAskHashSource; files without an MD5 in the cloud are left out of a list made from it;
;   piDone / piExisting - counters.
fMakeGroupedSidecars(paFiles, piMode, psAlgorithm, piSource, paErrors, &piDone, &piExisting) {
    sExtension := oAlgorithms[psAlgorithm].sExtension
    for oGroup in foSidecarGroups(paFiles, piMode) {
        if oApp.lCancel
            return
        sSidecar := fsSidecarPathOf(oGroup.sFolder, sExtension)
        if (DllCall("GetFileAttributesW", "Str", fsLongPath(sSidecar), "UInt") != 0xFFFFFFFF) {
            piExisting++
            paErrors.Push(sSidecar " — " fsLoc("errSumExists"))
            continue
        }
        iPrefix := StrLen(RTrim(oGroup.sFolder, "\")) + 2
        sNames := ""
        for sFile in oGroup.aFiles
            sNames .= SubStr(sFile, iPrefix) "`n"
        aNames := StrSplit(Sort(RTrim(sNames, "`n"), "C U"), "`n")
        sText := "", tModified := 0, tCommonCreated := -1, lFailed := false
        aFiles := [], oDigests := Map()   ; hashed in the chosen order, written by name
        for sName in aNames {
            sFile := RTrim(oGroup.sFolder, "\") "\" sName
            aFiles.Push({sName: sName, sPath: sFile, iSize: foQueryFile(sFile).iSize})
        }
        for oFile in faInOrder(aFiles) {
            sName := oFile.sName, sFile := oFile.sPath
            oInfo := foQueryFile(sFile)
            sError := ""
            aDigests := faHashOf(sFile, [psAlgorithm], piSource, &sError)
            if !IsObject(aDigests) {
                if (piSource >= 2 && flFromCloud(sFile, piSource) && !oApp.lCancel) {   ; the rest of the list is still right without it
                    paErrors.Push(fsShownPath(sFile) " — " sError)
                    continue
                }
                if !oApp.lCancel
                    paErrors.Push(fsShownPath(sFile) " — " sError)
                lFailed := true
                break
            }
            oDigests[sName] := aDigests[1]
            tModified := Max(tModified, oInfo.tModifiedFiletime)
            iCreatedSecond := oInfo.tCreatedFiletime // 10000000
            if (tCommonCreated = -1)
                tCommonCreated := oInfo.tCreatedFiletime
            else if (tCommonCreated != 0 && tCommonCreated // 10000000 != iCreatedSecond)
                tCommonCreated := 0
        }
        if (lFailed || !oDigests.Count)
            continue
        for sName in aNames
            if oDigests.Has(sName)
                sText .= fsNewSidecarLine(psAlgorithm, oDigests[sName], StrReplace(sName, "\", "/")) "`n"
        if (tCommonCreated <= 0)
            tCommonCreated := ftFolderCreated(oGroup.sFolder)
        if ((sError := fsWriteNewTextFile(fsLongPath(sSidecar), sText)) != "") {
            paErrors.Push(sSidecar " — " sError)
            continue
        }
        fsSetTimes(sSidecar, tCommonCreated, tModified)
        piDone++
    }
}

; Creation date (FILETIME) of a folder, 0 when unknown.
ftFolderCreated(psFolder) {
    oData := Buffer(36, 0)   ; WIN32_FILE_ATTRIBUTE_DATA
    if !DllCall("GetFileAttributesExW", "Str", fsLongPath(RTrim(psFolder, "\") "\"), "Int", 0, "Ptr", oData)
        return 0
    return NumGet(oData, 4, "Int64")
}

; One sidecar for a whole volume set (Rafael, 2026-12-08), one line per part in order: name.7z.001… ->
; name.7z.000.<ext>; name.part1.rar… -> name.rar.<ext>; name.rar + .r00… -> name.rar.<ext>; name.zip + .z01…
; -> name.zip.<ext>. Dated like the first part. Kept when it already exists (its dates aligned).
;   poRow - row (aParts in order); psAlgorithm - oAlgorithms key; paErrors - output; piDone/piExisting - counters;
;   piSource - see fiAskHashSource: with the MD5 of the cloud there is no line of the joined 7z, which it does not have.
fMakeVolumeSetSidecar(poRow, psAlgorithm, piSource, paErrors, &piDone, &piExisting) {
    sSidecar := fsVolumeSetSumBase(poRow) "." oAlgorithms[psAlgorithm].sExtension
    oFirstInfo := foQueryFile(poRow.sPath)
    if foQueryFile(sSidecar).lExists {
        piExisting++
        fsSetTimes(sSidecar, oFirstInfo.tCreatedFiletime, oFirstInfo.tModifiedFiletime)
        return
    }
    sText := ""
    lFromCloud := false
    for sPart in poRow.aParts
        lFromCloud := lFromCloud || flFromCloud(sPart, piSource)
    if (poRow.sKind = "7zsplit" && !lFromCloud) {   ; first line: the whole name.7z (the parts joined), then each part
        sError := ""
        aDigests := faHashVolumes(poRow.aParts, psAlgorithm, fsLoc("sbHashing", fsShownPath(poRow.sPath)), &sError)
        if !IsObject(aDigests) {
            if !oApp.lCancel
                paErrors.Push(fsShownPath(poRow.sPath) " — " sError)
            return
        }
        sWholeName := fsJoinedSplitName(poRow)
        sText := fsNewSidecarLine(psAlgorithm, aDigests[1], sWholeName) "`n"
        for iPart, sPart in poRow.aParts
            sText .= fsNewSidecarLine(psAlgorithm, aDigests[iPart + 1], fsFileName(sPart)) "`n"
    } else {
        for sPart in poRow.aParts {
            if oApp.lCancel
                return
            sError := ""
            aDigests := faHashOf(sPart, [psAlgorithm], piSource, &sError)
            if !IsObject(aDigests) {
                if !oApp.lCancel
                    paErrors.Push(fsShownPath(sPart) " — " sError)
                return
            }
            sText .= fsNewSidecarLine(psAlgorithm, aDigests[1], fsFileName(sPart)) "`n"
        }
    }
    if ((sError := fsWriteNewTextFile(fsLongPath(sSidecar), sText)) != "") {
        paErrors.Push(sSidecar " — " sError)
        return
    }
    fsSetTimes(sSidecar, oFirstInfo.tCreatedFiletime, oFirstInfo.tModifiedFiletime)
    piDone++
}

; Scan, with external verification on: when every part of a volume set has its own sidecar of an algorithm
; and all of them checked OK, they are joined into the set sidecar (fMakeVolumeSetSidecar's format; for a
; split 7z the whole name.7z is hashed too) and the single ones are taken away as "Original:" says
; (Rafael, 2026-12-08). Skipped when the set sidecar of that algorithm already exists.
;   poRow - row of a volume set, checked by fQueueSums.
fUnifyPartSidecars(poRow) {
    oFirstInfo := foQueryFile(poRow.sPath)
    for sAlgorithm in aAlgorithmOrder {
        sSidecar := fsVolumeSetSumBase(poRow) "." oAlgorithms[sAlgorithm].sExtension
        if foQueryFile(sSidecar).lExists
            continue
        oSingles := Map()   ; part -> its single sum
        for aSumList in [poRow.aSums, poRow.aPartSums]
            for oSum in aSumList
                if (oSum.lSingle && oSum.sAlgorithm = sAlgorithm && oSum.sCheck = "ok")
                    oSingles[oSum.HasOwnProp("sPart") ? oSum.sPart : poRow.sPath] := oSum
        if (oSingles.Count != poRow.aParts.Length)
            continue
        sText := ""
        if (poRow.sKind = "7zsplit") {
            sError := ""
            aDigests := faHashVolumes(poRow.aParts, sAlgorithm, fsLoc("sbHashing", fsShownPath(poRow.sPath)), &sError)
            if !IsObject(aDigests)
                continue
            lSame := true
            for iPart, sPart in poRow.aParts
                lSame := lSame && aDigests[iPart + 1] = oSingles[sPart].sHash
            if !lSame   ; changed since the check: leave everything as it is
                continue
            sText := fsNewSidecarLine(sAlgorithm, aDigests[1], fsJoinedSplitName(poRow)) "`n"
        }
        aOld := []
        for sPart in poRow.aParts
            sText .= fsNewSidecarLine(sAlgorithm, oSingles[sPart].sHash, fsFileName(sPart)) "`n", aOld.Push(oSingles[sPart].sPath)
        if ((sError := fsWriteNewTextFile(fsLongPath(sSidecar), sText)) != "") {
            fDebug("  set sidecar not written: " sSidecar " — " sError)
            continue
        }
        fsSetTimes(sSidecar, oFirstInfo.tCreatedFiletime, oFirstInfo.tModifiedFiletime)
        aNotes := []
        fsDisposeFiles(aOld, ["recycle", "move", "delete"][oUi.ddlOriginal.Value], "", "", false, aNotes)
        for sOld in aOld
            if oApp.oSumCache.Has(sOld)
                oApp.oSumCache.Delete(sOld)
        oApp.iSumUnified++
        fDebug("  part sidecars joined: " sSidecar (aNotes.Length ? " | " fsJoinArray(aNotes, " | ") : ""))
        ; the row now reads the set sidecar (already checked: same hashes)
        poRow.aChecksumFiles := faFolderChecksumFiles(poRow.sFolder)
        fFindSums(poRow)
        for aSumList in [poRow.aSums, poRow.aPartSums]
            for oSum in aSumList
                if (oSum.sAlgorithm = sAlgorithm && oSum.sPath = sSidecar)
                    oSum.sCheck := "ok"
    }
}

; Path (without the algorithm extension) of the sidecar of a volume set.
;   poRow - row of a volume set.
fsVolumeSetSumBase(poRow) {
    sName := fsFileName(poRow.sPath), sLower := StrLower(sName)
    if (poRow.sKind = "7zsplit" && (iDot := InStr(sName, ".", , -1)))   ; name.7z.001 -> name.7z.000
        return poRow.sFolder "\" SubStr(sName, 1, iDot) "000"
    if ((SubStr(sLower, -4) = ".rar" || SubStr(sLower, -4) = ".exe") && (iPart := InStr(sLower, ".part", , -1))) {   ; name.part01.rar or .exe -> name.rar
        sDigits := SubStr(sName, iPart + 5, StrLen(sName) - 4 - (iPart + 4))
        if (sDigits != "" && IsDigit(sDigits))
            return poRow.sFolder "\" SubStr(sName, 1, iPart - 1) ".rar"
    }
    return poRow.sPath   ; name.rar (+ .r00…), name.zip (+ .z01…): the primary name
}

; "?" next to the mode buttons: what the current mode looks for and the extensions it handles.
fShowModeHelp(*) {
    sExtensions := ""
    for aType in (oApp.iMode = 1 ? aArchiveHelpTypes : aModeTypes[oApp.iMode])
        sExtensions .= "• " fsLoc("kind_" aType[1]) ": " aType[2] "`n"
    sText := fsLoc("modeHelp" oApp.iMode, RTrim(sExtensions, "`n"))
    if (oApp.iMode <= 2 && oApp.aExtraExt[oApp.iMode] != "")
        sText .= "`n`n" fsLoc("helpExtra", oApp.aExtraExt[oApp.iMode])
    oMainWin.Opt("+OwnDialogs")
    MsgBox(sText, fsLoc(aModeKeys[oApp.iMode]), "Iconi")
}

; Reader kind of a file name in the current mode ("" when the mode does not handle it).
;   psName - file name.
fsModeKind(psName) => oModeKinds[oApp.iMode].Get(fsExtension(psName, 2), "")

; Shows the 7-Zip in use (or what is missing) at the bottom left, in one line: the version, then the folder;
; 7z.dll and 7z.exe apart only when their folders or versions differ. Long folders lose their middle.
fShowEngineInfo() {
    sMode := oApp.sEngine = "exe" ? " " fsLoc("engineExeMode") : ""
    oUi.lblEngine.GetPos(, , &iWidth)
    iRoom := Floor(iWidth * CUiScale.nFactor) - 4
    sDllVersion := fsEngineVersion(C7z.sDllPath), sExeVersion := fsEngineVersion(C7z.sExePath)
    SplitPath(C7z.sDllPath, , &sDllDir), SplitPath(C7z.sExePath, , &sExeDir)
    aParts := []   ; [text, folder or ""]
    if (C7z.sDllPath = "" && C7z.sExePath = "")
        aParts.Push([fsLoc("engineMissing"), ""])
    else if (sDllDir = sExeDir)
        aParts.Push([sDllVersion = sExeVersion ? sDllVersion : "7z.dll " sDllVersion ", 7z.exe " sExeVersion, sDllDir])
    else {
        aParts.Push(["7z.dll " (sDllDir = "" ? fsLoc("engineMissing") : sDllVersion), sDllDir])
        aParts.Push(["7z.exe " (sExeDir = "" ? fsLoc("engineMissing") : sExeVersion), sExeDir])
    }
    ; room of the folders: the line minus its fixed texts; the last folder gets what the first leaves
    sFixed := "", aFolders := []
    for iIndex, aPart in aParts {
        sFixed .= (iIndex > 1 ? "   ·   " : "") aPart[1] (aPart[2] != "" ? " · " : "")
        if (aPart[2] != "")
            aFolders.Push(aPart)
    }
    iRoom -= fiTextPixels(oUi.lblEngine, fsLoc("engineInfo", sFixed) sMode)
    for iIndex, aPart in aFolders {
        iShare := iRoom
        if (iIndex < aFolders.Length)
            iShare := Max(iRoom // 2, iRoom - fiTextPixels(oUi.lblEngine, aFolders[iIndex + 1][2]))
        aPart[2] := fsShortenPath(oUi.lblEngine, aPart[2], iShare)
        iRoom -= fiTextPixels(oUi.lblEngine, aPart[2])
    }
    sText := ""
    for iIndex, aPart in aParts
        sText .= (iIndex > 1 ? "   ·   " : "") aPart[1] (aPart[2] != "" ? " · " aPart[2] : "")
    sText := fsLoc("engineInfo", sText) sMode
    if (oUi.lblEngine.Text !== sText)
        oUi.lblEngine.Text := sText
    oUi.lblEngine.Opt((C7z.sExePath = "" || (C7z.sDllPath = "" && oApp.sEngine = "dll")) ? "cRed" : "cGray")
}

; Version of a 7-Zip file the way 7-Zip writes it ("26.06"); "?" when the file has none, "" without a file.
; Read once per path: the label is rebuilt on every resize.
fsEngineVersion(psPath) {
    static oVersions := Map()
    if (psPath = "")
        return ""
    if !oVersions.Has(psPath) {
        sVersion := "?"
        try {
            aNumbers := StrSplit(FileGetVersion(psPath), ".")
            sVersion := aNumbers[1] "." Format("{:02}", aNumbers[2])
        }
        oVersions[psPath] := sVersion
    }
    return oVersions[psPath]
}

; Path that fits a width: folders leave the middle ("D:\Programs\…\7z.exe"); the last name always stays.
;   poControl - control whose font counts; psPath - path; piPixels - room in screen pixels.
fsShortenPath(poControl, psPath, piPixels) {
    if (fiTextPixels(poControl, psPath) <= piPixels)
        return psPath
    iCut := InStr(psPath, "\", , -1)
    sTail := SubStr(psPath, iCut), sHead := SubStr(psPath, 1, iCut - 1)
    while (sHead != "" && fiTextPixels(poControl, sHead "…" sTail) > piPixels)
        sHead := SubStr(sHead, 1, -1)
    return sHead "…" sTail
}

; Size event of the main window. The layout is not interrupted by the next event: started twice as the window opens
; (default size, then maximized), the first one would finish last, with the old size. Always the size of now.
fOnMainSize(poGui, piMinMax, piWidth, piHeight) {
    Critical("On")
    if (piMinMax = -1)
        return
    poGui.GetClientPos(, , &piWidth, &piHeight)
    fOnSize(poGui, piMinMax, piWidth / CUiScale.nFactor, piHeight / CUiScale.nFactor)
}

; ----------------------------------------------------------------------------- layout / window events
; Main window "Size" event.
fOnSize(poGuiObj, piMinMax, piWidth, piHeight) {
    if (piMinMax = -1)
        return
    oApp.iClientHeight := piHeight
    oUi.edFolderOne.Move(, , piWidth - 1102), oUi.edFolder.Move(, , piWidth - 1102)
    oUi.btnFolderHistory.Move(piWidth - 444)
    oUi.btnBrowse.Move(piWidth - 420)
    oUi.btnFolderAdd.Move(piWidth - 388)
    oUi.chkRecurse.Move(piWidth - 354)
    oUi.btnScan.Move(piWidth - 186)
    oUi.btnCancel.Move(piWidth - 90)
    fLayoutStatusParts(piWidth)
    fLayoutScanFilters(piWidth)
    iFootY := piHeight - 23 - 30               ; bottom strip, above the status bar
    oUi.ddlLang.Move(piWidth - 10 - 95, iFootY)
    oUi.ddlNumbers.Move(piWidth - 10 - 95 - 6 - 110, iFootY)
    oUi.ddlUnits.Move(piWidth - 10 - 95 - 6 - 110 - 6 - 150, iFootY)
    oUi.ddlHistory.Move(piWidth - 10 - 95 - 6 - 110 - 6 - 150 - 6 - 136, iFootY)
    oUi.ddlScale.Move(piWidth - 10 - 95 - 6 - 110 - 6 - 150 - 6 - 136 - 6 - 105, iFootY)
    oUi.chkDebugLog.GetPos(, , &iLogWidth)
    iLogX := piWidth - 10 - 95 - 6 - 110 - 6 - 150 - 6 - 136 - 6 - 105 - 12 - iLogWidth
    oUi.chkDebugLog.Move(iLogX, iFootY + 4)
    oUi.btnAdmin.Move(iLogX - 12 - 200, iFootY)
    ; 7-Zip in use: from the left margin up to the first control of the strip (no admin button when elevated)
    oUi.lblEngine.Move(10, iFootY + 4, iLogX - (A_IsAdmin ? 0 : 12 + 200) - 10 - 10)
    fShowEngineInfo()
    if (oApp.iMode = 1) {                      ; Archives: recompress block (112 high) right above the bottom strip
        iGroupY := iFootY - 6 - 112
        fPlaceRepackBlock(iGroupY, piWidth, true)
        iButtonY := iGroupY - 34               ; grid buttons above the block
    } else {                                   ; other modes: block hidden, the grid takes its room
        fPlaceRepackBlock(iFootY, piWidth, false)
        iButtonY := iFootY - 36
    }
    oApp.nGridRoom := iButtonY - iGridTop - 6
    oUi.lv.Move(, iGridTop, piWidth - 20, oApp.nGridRoom)
    fFitGridHeight()
    for oControl in faGridButtons()
        if IsObject(oControl)
            oControl.Move(, iButtonY)
    oUi.lblCheck.Move(, iButtonY + 5)
    oUi.btnFitColumns.Move(piWidth - 36, iButtonY)
    fScheduleRepaint()   ; clear leftover fragments of moved controls
}

; Makes the grid as high as a whole number of lines, within the room that fOnSize gave it (Rafael, 2026-12-31).
; The title row, the borders and the horizontal scroll bar, when there is one, do not count as lines.
; With groups the height depends on what is in view: fAlignGrid finds it.
fFitGridHeight() {
    if oApp.oStripes.Count {
        SetTimer(fAlignGrid, -80)   ; in a thread of its own: it is Critical
        return
    }
    hGrid := oUi.lv.Hwnd, oRect := Buffer(16, 0)
    Loop 3 {   ; another height can show or hide a scroll bar
        DllCall("GetWindowRect", "Ptr", hGrid, "Ptr", oRect)
        iWidth := NumGet(oRect, 8, "Int") - NumGet(oRect, 0, "Int"), iHeight := NumGet(oRect, 12, "Int") - NumGet(oRect, 4, "Int")
        DllCall("GetClientRect", "Ptr", hGrid, "Ptr", oRect)
        iOther := iHeight - NumGet(oRect, 12, "Int")          ; borders and horizontal scroll bar
        DllCall("GetWindowRect", "Ptr", SendMessage(0x101F, 0, 0, oUi.lv), "Ptr", oRect)   ; LVM_GETHEADER
        iOther += NumGet(oRect, 12, "Int") - NumGet(oRect, 4, "Int")
        if ((iLine := fiGridLineHeight()) < 1)
            return
        iFitted := iOther + Max(1, (Round(oApp.nGridRoom * CUiScale.nFactor) - iOther) // iLine) * iLine
        if (iFitted = iHeight)
            return
        DllCall("SetWindowPos", "Ptr", hGrid, "Ptr", 0, "Int", 0, "Int", 0, "Int", iWidth, "Int", iFitted, "UInt", 0x16)   ; SWP_NOMOVE | SWP_NOZORDER | SWP_NOACTIVATE
    }
}

; With groups: the grid once it stopped moving. Windows scrolls a grouped list by pixels, not by lines. Scrolls the few
; pixels that put a whole line, or a group title, right under the titles of the columns, always in the direction of the
; last movement, and moves the bottom of the grid to the end of the last whole line. Waits while the lines are being
; changed or grouped and while the mouse is held (scroll bar being dragged): another height would move the scroll bar
; under the pointer. (The same as in TimestampSync 1.23.0.)
fAlignGrid() {
    static iLastPosition := 0, sLastState := ""
    Critical   ; nothing changes the groups half way
    if (!oApp.oStripes.Count || !oUi.lv.GetCount() || DllCall("IsIconic", "Ptr", oMainWin.Hwnd))
        return
    if (oApp.lGrouping || oApp.oStripes.Count != oUi.lv.GetCount() || DllCall("GetCapture", "Ptr")) {
        SetTimer(fAlignGrid, -200)
        return
    }
    if (oApp.iGroupPitch < 1)
        return
    hGrid := oUi.lv.Hwnd, oRect := Buffer(16, 0), DllCall("GetClientRect", "Ptr", hGrid, "Ptr", oRect)
    iBottom := NumGet(oRect, 12, "Int"), iFixed := foWindowSize(hGrid).iHeight - iBottom   ; borders and scroll bar
    iTitles := foWindowSize(fhGridHeader()).iHeight, iRoom := Round(oApp.nGridRoom * CUiScale.nFactor) - iFixed   ; as a client height
    if (iRoom - iTitles < 3 * oApp.iGroupPitch)
        return
    iWhole := iTitles + (iRoom - iTitles) // oApp.iGroupPitch * oApp.iGroupPitch   ; when the end of the list is in view
    iPosition := DllCall("GetScrollPos", "Ptr", hGrid, "Int", 1), lUp := iPosition < iLastPosition
    iEnd := fiGroupedEnd()
    iShift := iPosition ? fiGroupedEdge(iTitles, lUp ? -1 : 1) - iTitles : 0
    lDone := !iShift && iBottom = (iEnd <= iWhole ? iWhole : fiGroupedEdge(iRoom, -1, true))
    sState := iPosition " " iBottom " " iRoom " " iEnd " " iShift
    if (!lDone && sState != sLastState) {   ; the same as after the last time: nothing better is possible
        SendMessage(0xB, 0, 0, hGrid)   ; WM_SETREDRAW: painted once, at the end
        if iShift {
            SendMessage(0x1014, 0, iShift, hGrid)   ; LVM_SCROLL
            if fiGroupedEdge(iTitles, 1) != iTitles {   ; end of the list: back to the row before, if the last one stays in view
                iBack := fiGroupedEdge(iTitles, -1) - iTitles
                if (fiGroupedEnd() - iBack <= iWhole)
                    SendMessage(0x1014, 0, iBack, hGrid)
            }
        }
        fSetGridHeight(iFixed + (fiGroupedEnd() <= iWhole ? iWhole : fiGroupedEdge(iRoom, -1, true)))
        SendMessage(0xB, 1, 0, hGrid), DllCall("RedrawWindow", "Ptr", hGrid, "Ptr", 0, "Ptr", 0, "UInt", 0x5)   ; RDW_INVALIDATE | RDW_ERASE
    }
    if !lDone {
        DllCall("GetClientRect", "Ptr", hGrid, "Ptr", oRect), iPosition := DllCall("GetScrollPos", "Ptr", hGrid, "Int", 1)
        sLastState := iPosition " " NumGet(oRect, 12, "Int") " " iRoom " " fiGroupedEnd() " " (iPosition ? fiGroupedEdge(iTitles, lUp ? -1 : 1) - iTitles : 0)
    }
    iLastPosition := iPosition
}

; Changes the height of the grid, in real pixels, when it is another one.
fSetGridHeight(piHeight) {
    oSize := foWindowSize(oUi.lv.Hwnd)
    if (piHeight != oSize.iHeight)   ; NOMOVE | NOZORDER | NOACTIVATE
        DllCall("SetWindowPos", "Ptr", oUi.lv.Hwnd, "Ptr", 0, "Int", 0, "Int", 0, "Int", oSize.iWidth, "Int", piHeight, "UInt", 0x16)
}

; Top of a row in client pixels of the grid, also out of view.
;   piRow - 0-based row.
fiRowTop(piRow) {
    oRect := Buffer(16, 0), SendMessage(0x100E, piRow, oRect.Ptr, oUi.lv)   ; LVM_GETITEMRECT, LVIR_BOUNDS
    return NumGet(oRect, 4, "Int")
}

; Where the list ends, in client pixels of the grid (groups).
fiGroupedEnd() {
    oArea := foGroupArea(oApp.aGroupIds[-1])
    return oArea.iRows ? oArea.iFirst + oArea.iRows * oApp.iGroupPitch : oArea.iBottom
}

; The edge nearest to a height of the grid, in client pixels: the start of a row or of a group title, or, with plEnds,
; the end of a row or of a collapsed group.
;   piY - the height; piDirection - 1 = at it or below, -1 = at it or above.
fiGroupedEdge(piY, piDirection, plEnds := false) {
    aIds := oApp.aGroupIds, iLow := 1, iHigh := aIds.Length   ; last group that starts at piY or above
    while (iLow < iHigh) {
        iMiddle := (iLow + iHigh + 1) // 2
        if (foGroupArea(aIds[iMiddle]).iTop <= piY)
            iLow := iMiddle
        else
            iHigh := iMiddle - 1
    }
    oArea := foGroupArea(aIds[iLow]), iPitch := oApp.iGroupPitch
    if (oArea.iTop >= piY)
        return oArea.iTop
    if (piDirection > 0) {
        if (oArea.iRows && piY <= oArea.iFirst + (oArea.iRows - 1) * iPitch)
            return oArea.iFirst + (piY <= oArea.iFirst ? 0 : (piY - oArea.iFirst + iPitch - 1) // iPitch * iPitch)
        return iLow < aIds.Length ? foGroupArea(aIds[iLow + 1]).iTop : piY
    }
    if (oArea.iRows && piY >= oArea.iFirst + (plEnds ? iPitch : 0))
        return oArea.iFirst + Min((piY - oArea.iFirst) // iPitch, oArea.iRows - (plEnds ? 0 : 1)) * iPitch
    return plEnds && !oArea.iRows && oArea.iBottom <= piY ? oArea.iBottom : oArea.iTop   ; a title alone at the bottom stays out
}

; Place of a group in the grid, in client pixels: {iTop, iBottom, iFirst (top of its first row), iRows (0 = collapsed)}.
;   piGroup - group id.
foGroupArea(piGroup) {
    oRect := Buffer(16, 0), SendMessage(0x1062, piGroup, oRect.Ptr, oUi.lv)   ; LVM_GETGROUPRECT, LVGGR_GROUP: title and rows
    oArea := {iTop: NumGet(oRect, 4, "Int"), iBottom: NumGet(oRect, 12, "Int"), iFirst: 0, iRows: 0}
    if ((oRows := oApp.oGroupRows.Get(piGroup, 0)) && !(SendMessage(0x105C, piGroup, 0x1, oUi.lv) & 0x1))   ; LVM_GETGROUPSTATE, LVGS_COLLAPSED
        oArea.iFirst := fiRowTop(oRows.iFirst), oArea.iRows := oRows.iRows
    else {   ; Windows still gives the height that a collapsed group has when open: only its title counts
        NumPut("Int", 0, "Int", 1, oRect), SendMessage(0x1062, piGroup, oRect.Ptr, oUi.lv)   ; LVGGR_HEADER
        oArea.iBottom := NumGet(oRect, 12, "Int")
    }
    return oArea
}

; Size of a window or control in real pixels: {iWidth, iHeight}.
foWindowSize(phWindow) {
    oRect := Buffer(16, 0), DllCall("GetWindowRect", "Ptr", phWindow, "Ptr", oRect)
    return {iWidth: NumGet(oRect, 8, "Int") - NumGet(oRect, 0, "Int"), iHeight: NumGet(oRect, 12, "Int") - NumGet(oRect, 4, "Int")}
}

; The titles of the columns: a control inside the grid.
fhGridHeader() => SendMessage(0x101F, 0, 0, oUi.lv)   ; LVM_GETHEADER

; Height of a grid line in pixels, also with the grid empty.
fiGridLineHeight() {
    if oUi.lv.GetCount() {
        oRect := Buffer(16, 0)
        if (SendMessage(0x100E, 0, oRect.Ptr, oUi.lv) && (iHeight := NumGet(oRect, 12, "Int") - NumGet(oRect, 4, "Int")) > 0)   ; LVM_GETITEMRECT, LVIR_BOUNDS
            return iHeight
    }
    fiHeightOf(piLines) => (SendMessage(0x1040, piLines, -1, oUi.lv) >> 16) & 0xFFFF   ; LVM_APPROXIMATEVIEWRECT
    return fiHeightOf(2) - fiHeightOf(1)
}

; The same a moment later, when the scroll bars are settled: after columns or lines changed, or a column was dragged.
fScheduleGridFit() => SetTimer(fFitGridHeight, -80)
fOnHeaderRelease(pwParam, plParam, piMsg, phWnd) {
    if (phWnd = SendMessage(0x101F, 0, 0, oUi.lv))
        fScheduleGridFit()
}

; ----------------------------------------------------------------------------- repaint after resize
; Repaints the whole main window (frame and every child control) a moment after the last size change, so
; moved buttons and labels leave no stale fragments behind (seen after maximize/restore, mostly over RDP).
; Debounced: each call restarts a 60 ms one-shot timer, so a drag-resize repaints once when it pauses.
; Only this window is repainted, never the whole screen.
fScheduleRepaint(*) {
    SetTimer(fRepaintMainWindow, -60)
}

; Timer target of fScheduleRepaint: RedrawWindow with RDW_INVALIDATE|RDW_ERASE|RDW_ALLCHILDREN|
; RDW_UPDATENOW|RDW_FRAME (0x585). Skipped while the window is hidden, minimized or already destroyed.
fRepaintMainWindow() {
    try {
        iHwnd := oMainWin.Hwnd
    } catch {
        return
    }
    if !DllCall("IsWindowVisible", "Ptr", iHwnd) || DllCall("IsIconic", "Ptr", iHwnd)
        return
    DllCall("RedrawWindow", "Ptr", iHwnd, "Ptr", 0, "Ptr", 0, "UInt", 0x585)
}

; Recompress block: every control keeps its offset from the group box top, which goes to piGroupY.
;   piGroupY - new top of the group box; piWidth - client width in GUI units;
;   plVisible - false hides the whole block (modes other than Archives).
fPlaceRepackBlock(piGroupY, piWidth, plVisible) {
    iShift := piGroupY - iRepackDesignY
    for aEntry in oUi.aRepackBlock {
        aEntry[1].Move(, aEntry[2] + iShift)
        aEntry[1].Visible := plVisible
    }
    for oControl in [oUi.lblInnerRules, oUi.edInnerRules]
        oControl.Move(iInnerRulesX, , piWidth - 20 - iInnerRulesX - (oControl = oUi.lblInnerRules ? 28 : 0))
    oUi.btnInnerHelp.Move(piWidth - 44)
    oUi.grpRepack.Move(, , piWidth - 20)
    oUi.grpRepack.Redraw()
}

; Scan filters (rules box, its "?", size range): a right-hand column under Scan / Cancel, flush with the
; window's right margin.
;   piWidth - client width in GUI units.
fLayoutScanFilters(piWidth) {
    iLeft := piWidth - 340
    oUi.chkConfirm.GetPos(, , &iConfirmWidth)
    oUi.lblRules.Move(iLeft, , 330 - iConfirmWidth - 4)
    oUi.chkConfirm.Move(piWidth - 10 - iConfirmWidth)
    oUi.btnListAdd.Move(piWidth - 36)
    oUi.edRules.Move(iLeft)
    oUi.btnRulesHelp.Move(piWidth - 36)
    oUi.lblScanSize.Move(iLeft)
    oUi.lblScanJobs.Move(iLeft)
    oUi.ddlScanJobs.Move(iLeft + 54)
    oUi.lblScanOrder.Move(iLeft)
    oUi.ddlScanOrder.Move(iLeft + 54)
    oUi.lblDiskSpeed.Move(iLeft + 180)
    oUi.lblScanParallel.Move(iLeft + 128)
    oUi.edScanParallel.Move(iLeft + 158)
    oUi.lblDisk.Move(iLeft + 222)
    fPlaceDiskButton()
    ; narrower than 1440 (screen of 1366) the last link options would reach "Time offset": the four go up, and the hard
    ; links list with them
    iShift := iGridTop - iGridTopBase, iTop := 148 + iShift, iStep := 18
    if (piWidth < 1440)
        iTop -= 30, iStep := 16
    oUi.lblHardLinks.Move(, (piWidth < 1440 ? 74 : 92) + iShift)
    oUi.ddlHardLinks.Move(, (piWidth < 1440 ? 92 : 110) + iShift)
    for oControl in [oUi.chkIncludeOnline, oUi.chkCloudSum]
        oControl.Move(iLeft - 462)
    for oControl in [oUi.chkFollowDir, oUi.chkFollowFile, oUi.chkIgnoreOutside, oUi.chkIgnoreFileLinks]
        oControl.Move(iLeft - 231, iTop + iStep * (A_Index - 1))
    iX := iLeft + 54
    for aPart in [[oUi.edScanMin, 70, 1], [oUi.btnScanMinUp, 20, 1], [oUi.btnScanMinDown, 20, 4], [oUi.btnScanSwap, 24, 4]
            , [oUi.edScanMax, 70, 1], [oUi.btnScanMaxUp, 20, 1], [oUi.btnScanMaxDown, 20, 0]] {
        aPart[1].Move(iX)
        iX += aPart[2] + aPart[3]
    }
}

; ----------------------------------------------------------------------------- interface scale
; The window is described in units of 100 % (12 px text) everywhere in this script. CUiScale turns them into pixels:
; every window is created at 100 % without AutoHotkey's DPI scaling, then fApply gives each control its font and its
; place at the chosen scale. From then on Move and GetPos of its controls still take and return units of 100 %, so the
; layout code does not know about the scale. "System" is the scale that Windows uses (A_ScreenDPI); with the other
; choices the script does the scaling and Windows none.
class CUiScale {
    static nFactor := 1   ; pixels per unit of 100 %
    static oFonts := Map()

    ; Before the first window: hooks on the controls, and Windows stops stretching the windows on a monitor with another
    ; scale (not with "System": there it does as with any program).
    ;   plOwn - true when the script does the scaling.
    static fStart(plOwn) {
        if plOwn   ; -3 = per monitor aware (Windows 10 1607 or newer)
            try DllCall("SetThreadDpiAwarenessContext", "Ptr", -3, "Ptr")
        oControl := Gui.Control.Prototype
        this.fMoveNative := oControl.GetOwnPropDesc("Move").Call
        this.fGetPosNative := oControl.GetOwnPropDesc("GetPos").Call
        this.fSetFontNative := oControl.GetOwnPropDesc("SetFont").Call
        this.fGuiFontNative := Gui.Prototype.GetOwnPropDesc("SetFont").Call
        oControl.DefineProp("Move", {Call: (poControl, pnX?, pnY?, pnWidth?, pnHeight?) => CUiScale.fMove(poControl, pnX?, pnY?, pnWidth?, pnHeight?)})
        oControl.DefineProp("GetPos", {Call: (poControl, &piX?, &piY?, &piWidth?, &piHeight?) => CUiScale.fGetPos(poControl, &piX, &piY, &piWidth, &piHeight)})
        oControl.DefineProp("SetFont", {Call: (poControl, psOptions := "", psName := "") => CUiScale.fSetFont(poControl, psOptions, psName)})
        Gui.Prototype.DefineProp("SetFont", {Call: (poGui, psOptions := "", psName := "") => CUiScale.fSetPlainFont(CUiScale.fGuiFontNative, poGui, psOptions, psName)})
    }

    ; A system metric as on a screen without scale: 71 = box of a check box (SM_CXMENUCHECK), 3 = height of a scroll bar.
    static fiPlainMetric(piMetric) {
        try return DllCall("GetSystemMetricsForDpi", "Int", piMetric, "UInt", 96)
        return Round(DllCall("GetSystemMetrics", "Int", piMetric) * 96 / A_ScreenDPI)
    }

    ; Size options for a check box or radio button without a width: AutoHotkey would count the box with the scale of
    ; Windows, and push the controls to its right.
    static fsCheckSize(psType, psOptions, psText, poModel) {
        if (A_ScreenDPI = 96 || !(psType ~= "i)^(Checkbox|Radio)$") || psOptions ~= "i)(?<!\S)[wrh]\d")
            return ""
        oSize := foTextSize(poModel, psText)
        return " w" oSize.iWidth + this.fiPlainMetric(71) + 9 " h" oSize.iHeight
    }

    ; SetFont with the size that the points have on a screen without scale. AutoHotkey turns points into pixels with the
    ; DPI that Windows tells it: 96 to a thread that is not DPI aware. Older Windows: the nearest whole point.
    ;   pfNative - SetFont of AutoHotkey; poTarget - window or control.
    static fSetPlainFont(pfNative, poTarget, psOptions, psName) {
        if (A_ScreenDPI = 96 || !RegExMatch(psOptions, "i)(?<!\S)s(\d+)", &oSize)) {
            pfNative(poTarget, psOptions, psName)
            return
        }
        pOld := 0
        try pOld := DllCall("SetThreadDpiAwarenessContext", "Ptr", -1, "Ptr")
        try {
            hDC := DllCall("GetDC", "Ptr", 0, "Ptr"), iDpi := DllCall("GetDeviceCaps", "Ptr", hDC, "Int", 90)   ; LOGPIXELSY
            DllCall("ReleaseDC", "Ptr", 0, "Ptr", hDC)
            pfNative(poTarget, StrReplace(psOptions, oSize[0], "s" Max(1, Round(oSize[1] * 96 / iDpi)), true, , 1), psName)
        } finally {
            if pOld
                DllCall("SetThreadDpiAwarenessContext", "Ptr", pOld, "Ptr")
        }
    }

    static fSetFont(poControl, psOptions, psName) {
        if RegExMatch(psOptions, "i)(?<!\S)s(\d+)", &oSize)
            poControl.iScalePoints := Integer(oSize[1])
        this.fSetPlainFont(this.fSetFontNative, poControl, psOptions, psName)
    }

    static fGetPos(poControl, &piX, &piY, &piWidth, &piHeight) {
        (this.fGetPosNative)(poControl, &piX, &piY, &piWidth, &piHeight)
        if !poControl.HasOwnProp("oScale")
            return
        oBase := poControl.oScale
        piX := Round(oBase.nX), piY := Round(oBase.nY), piWidth := Round(this.fnShownWidth(oBase)), piHeight := Round(oBase.nHeight)
    }

    static fMove(poControl, pnX?, pnY?, pnWidth?, pnHeight?) {
        if !poControl.HasOwnProp("oScale") {
            (this.fMoveNative)(poControl, pnX?, pnY?, pnWidth?, pnHeight?)
            return
        }
        oBase := poControl.oScale
        if IsSet(pnX)
            oBase.nX := pnX
        if IsSet(pnY)
            oBase.nY := pnY
        if IsSet(pnWidth)
            oBase.nWidth := Max(0, pnWidth), oBase.iMinPixels := 0   ; the layout decides the width
        if IsSet(pnHeight)
            oBase.nHeight := Max(0, pnHeight)
        this.fPlace(poControl)
    }

    ; Width in units of 100 %: a label whose text got wider than the scale (letters have whole pixels) takes what it needs.
    static fnShownWidth(poBase) => Max(poBase.nWidth, poBase.iMinPixels / this.nFactor)

    ; Puts a control at its place in pixels. The right and bottom edges are rounded, not the sizes, so that controls
    ; that touch each other still do. A drop-down list gets its height from its font.
    static fPlace(poControl) {
        oBase := poControl.oScale, nFactor := this.nFactor
        iX := Round(oBase.nX * nFactor), iY := Round(oBase.nY * nFactor)
        iWidth := Max(Round((oBase.nX + oBase.nWidth) * nFactor) - iX, oBase.iMinPixels)
        if (poControl.Type = "DDL" || poControl.Type = "ComboBox")
            (this.fMoveNative)(poControl, iX, iY, iWidth)
        else
            (this.fMoveNative)(poControl, iX, iY, iWidth, Max(Round((oBase.nY + oBase.nHeight) * nFactor) - iY, oBase.iMinLine))
    }

    ; Applies the current scale to a window: at its creation, and again after the scale changed.
    ;   plDialog - true for a small window: a text that needs more lines pushes down what is below it.
    static fApply(poGui, plDialog := false) {
        if !poGui.HasOwnProp("aScaleMargins")
            poGui.aScaleMargins := [poGui.MarginX, poGui.MarginY]
        poGui.MarginX := Round(poGui.aScaleMargins[1] * this.nFactor), poGui.MarginY := Round(poGui.aScaleMargins[2] * this.nFactor)
        iCreatedLine := poGui.HasOwnProp("oScaleModel") && !poGui.oScaleModel.HasOwnProp("oScale") ? foTextSize(poGui.oScaleModel, "Ag").iHeight : 0
        aPushes := []   ; [bottom of a text, units to push]
        for hControl, oControl in poGui {
            if !oControl.HasOwnProp("oScale") {
                (this.fGetPosNative)(oControl, &iX, &iY, &iWidth, &iHeight)
                oBase := {nX: iX, nY: iY, nWidth: iWidth, nHeight: iHeight, iMinPixels: 0, iMinLine: 0, iLabelRoom: -1, lWraps: false}
                if (oControl.Type = "Edit" && iCreatedLine && A_ScreenDPI != 96) {   ; sized in rows: what AutoHotkey adds to them grows with the scale of Windows
                    lScrollBar := WinGetStyle(oControl) & 0x100000   ; WS_HSCROLL
                    iRows := iHeight - Round(8 * A_ScreenDPI / 96) - (lScrollBar ? DllCall("GetSystemMetrics", "Int", 3) : 0)
                    if (Mod(iRows, iCreatedLine) = 0)
                        oBase.nHeight := iRows + 8 + (lScrollBar ? this.fiPlainMetric(3) : 0)
                }
                if (oControl.Type ~= "^(Text|CheckBox|Radio)$") {
                    oBase.lWraps := iHeight > 1.6 * foTextSize(oControl, "Ag").iHeight && !(WinGetStyle(oControl) & 0x200)
                    ; one line that showed its whole text at 100 %: it must do so at any scale (iLabelRoom = box of a check box)
                    iRoom := oControl.Type = "Text" ? 0 : DllCall("GetSystemMetrics", "Int", 71) + 4   ; SM_CXMENUCHECK
                    iRoomPlain := iRoom ? this.fiPlainMetric(71) + 4 : 0
                    if (!oBase.lWraps && !(WinGetStyle(oControl) & 0x1000 && oControl.Type = "Radio") && this.fiLabelPixels(oControl) + iRoomPlain <= iWidth + 4)
                        oBase.iLabelRoom := iRoom
                }
                oControl.oScale := oBase, oControl.hScaleFont := SendMessage(0x31, 0, 0, oControl)   ; WM_GETFONT
            }
            oBase := oControl.oScale
            if (oControl.Type = "Custom")   ; rich edit: its text has its own sizes, in points of the Windows scale
                SendMessage(0x4E1, Round(1000 * this.nFactor * 96 / A_ScreenDPI), 1000, oControl)   ; EM_SETZOOM
            else if (oControl.Type = "ListBox") {
                iOldItem := SendMessage(0x1A1, 0, 0, oControl)   ; LB_GETITEMHEIGHT
                this.fGiveFont(oControl)
                oBase.nHeight := oBase.nHeight * SendMessage(0x1A1, 0, 0, oControl) / iOldItem / this.nFactor
            } else
                this.fGiveFont(oControl)
            if (oControl.Type = "StatusBar") {
                SendMessage(0x5, 0, 0, oControl)   ; WM_SIZE: takes the height of its font
                continue
            }
            for aPush in (plDialog ? aPushes : [])
                if (oBase.nY >= aPush[1] - 2)
                    oBase.nY += aPush[2]
            if (oControl.Type ~= "^(Text|CheckBox|Radio)$")   ; the line of a font does not grow exactly with its size
                oBase.iMinLine := foTextSize(oControl, "Ag").iHeight
            if (oBase.iLabelRoom >= 0)
                oBase.iMinPixels := this.fiLabelPixels(oControl) + oBase.iLabelRoom + 1
            else if (plDialog && oBase.lWraps && (iMore := this.fiWrappedHeight(oControl, Round(oBase.nWidth * this.nFactor)) / this.nFactor - oBase.nHeight) > 0) {
                for aPush in aPushes
                    aPush[1] += oBase.nY < aPush[1] - 2 ? 0 : iMore
                aPushes.Push([oBase.nY + oBase.nHeight, iMore])
                oBase.nHeight += iMore
            }
            this.fPlace(oControl)
            if (plDialog && oControl.Type = "ListView")
                Loop oControl.GetCount("Col")
                    SendMessage(0x101E, A_Index - 1, Round(SendMessage(0x101D, A_Index - 1, 0, oControl) * this.nFactor), oControl)   ; LVM_SETCOLUMNWIDTH
        }
    }

    ; Shows a small window at the current scale.
    static fShow(poGui) {
        this.fApply(poGui, true)
        poGui.Show("AutoSize")
    }

    ; Gives a control its own font (face, bold) in the size of the current scale.
    static fGiveFont(poControl) {
        oFont := Buffer(92, 0)   ; LOGFONTW
        hFont := SendMessage(0x31, 0, 0, poControl)   ; WM_GETFONT: as it is now, a colour change may have made another one
        if !DllCall("GetObjectW", "Ptr", hFont ? hFont : poControl.hScaleFont, "Int", 92, "Ptr", oFont)
            return
        iPixels := Round((poControl.HasOwnProp("iScalePoints") ? poControl.iScalePoints : 9) * this.nFactor * 96 / 72)
        sKey := iPixels "|" NumGet(oFont, 16, "Int") "|" NumGet(oFont, 20, "UInt") "|" StrGet(oFont.Ptr + 28, 32)
        if !this.oFonts.Has(sKey) {
            NumPut("Int", -iPixels, "Int", 0, oFont)
            this.oFonts[sKey] := DllCall("CreateFontIndirectW", "Ptr", oFont, "Ptr")
        }
        SendMessage(0x30, this.oFonts[sKey], 1, poControl)   ; WM_SETFONT
    }

    ; Width in pixels of the text of a label, of the longer language when it has two (aScaleTexts).
    static fiLabelPixels(poControl) {
        iWidest := 0
        for sText in (poControl.HasOwnProp("aScaleTexts") ? poControl.aScaleTexts : [poControl.Text])
            iWidest := Max(iWidest, fiTextPixels(poControl, sText))
        return iWidest
    }

    ; Height in pixels that the text of a control needs in a width.
    static fiWrappedHeight(poControl, piWidth) {
        if (poControl.Type != "Text")
            piWidth -= DllCall("GetSystemMetrics", "Int", 71) + 4
        oRect := Buffer(16, 0), NumPut("Int", piWidth, oRect, 8)
        hDC := DllCall("GetDC", "Ptr", poControl.Hwnd, "Ptr")
        hOld := DllCall("SelectObject", "Ptr", hDC, "Ptr", SendMessage(0x31, 0, 0, poControl), "Ptr")
        DllCall("DrawTextW", "Ptr", hDC, "Str", poControl.Text, "Int", -1, "Ptr", oRect, "UInt", 0x450)   ; DT_CALCRECT | DT_EXPANDTABS | DT_WORDBREAK
        DllCall("SelectObject", "Ptr", hDC, "Ptr", hOld), DllCall("ReleaseDC", "Ptr", poControl.Hwnd, "Ptr", hDC)
        return NumGet(oRect, 12, "Int")
    }
}

; Scale in the INI: "system" or a percentage. 100 when there is none.
fxReadScale() {
    sScale := IniRead(sIniPath, "Settings", "UiScale", "100")
    return sScale = "system" ? "system" : IsInteger(sScale) && sScale >= iScaleMin && sScale <= iScaleMax ? Integer(sScale) : 100
}

; Largest scale, in percent, at which the smallest main window fits in the work area of a monitor.
;   phMonitor - monitor; 0 = the one of the main window.
fiLargestScale(phMonitor := 0) {
    oInfo := Buffer(40, 0), NumPut("UInt", 40, oInfo)   ; MONITORINFO: rcWork
    DllCall("GetMonitorInfoW", "Ptr", phMonitor ? phMonitor : DllCall("MonitorFromWindow", "Ptr", oMainWin.Hwnd, "UInt", 2, "Ptr"), "Ptr", oInfo)
    iWidth := NumGet(oInfo, 28, "Int") - NumGet(oInfo, 20, "Int"), iHeight := NumGet(oInfo, 32, "Int") - NumGet(oInfo, 24, "Int")
    iTitle := DllCall("GetSystemMetrics", "Int", 4) + DllCall("GetSystemMetrics", "Int", 33) + DllCall("GetSystemMetrics", "Int", 92)   ; caption, frame, padding
    return Floor(100 * Min(iWidth / iMinClientWidth, (iHeight - iTitle) / iMinClientHeight))
}

; First scale of the main window, before it shows: the one of the INI or, when that one does not fit in the screen, the
; largest that does (the INI keeps the choice, for the next time on a larger screen).
fStartScale() {
    hMonitor := 0
    aRect := StrSplit(IniRead(sIniPath, "Settings", "WindowRect", ""), ",")
    if (aRect.Length = 4 && IsInteger(aRect[1]) && IsInteger(aRect[2]) && IsInteger(aRect[3]) && IsInteger(aRect[4])) {
        oRect := Buffer(16, 0), NumPut("Int", aRect[1], "Int", aRect[2], "Int", aRect[3], "Int", aRect[4], oRect)
        hMonitor := DllCall("MonitorFromRect", "Ptr", oRect, "UInt", 2, "Ptr")   ; the nearest one
    }
    oApp.xScale := oApp.xScaleSaved
    if (oApp.xScale != "system" && oApp.xScale > 100)
        oApp.xScale := Min(oApp.xScale, Max(100, fiLargestScale(hMonitor)))
    CUiScale.nFactor := oApp.xScale = "system" ? A_ScreenDPI / 96 : oApp.xScale / 100
    CUiScale.fApply(oMainWin)
    fSetMinimumSize()
}

; Smallest main window at the current scale.
fSetMinimumSize() => oMainWin.Opt("+MinSize" Round(iMinClientWidth * CUiScale.nFactor) "x" Round(iMinClientHeight * CUiScale.nFactor))

; Fills the scale list of the bottom strip; its last item is the custom scale, marked with an asterisk while in use.
fFillScaleList() {
    iItem := 5
    for xScale in aScales
        if (xScale = oApp.xScale)
            iItem := A_Index
    oUi.ddlScale.Delete()
    oUi.ddlScale.Add([fsLoc("scaleSystem"), "100%", "125%", "150%", iItem = 5 ? oApp.xScale "% *" : fsLoc("scaleCustom")])
    oUi.ddlScale.Value := iItem
}

; An item of the scale list was chosen. The last one asks for the number, every time.
fOnScaleChosen() {
    iItem := oUi.ddlScale.Value
    if (oApp.lBusy || !iItem || !DllCall("IsWindowEnabled", "Ptr", oMainWin.Hwnd))
        return
    xScale := iItem = 5 ? fxAskScale() : aScales[iItem]
    if (xScale != "" && xScale != "system" && xScale > 100 && xScale != oApp.xScale && xScale > (iLargest := Max(100, fiLargestScale()))) {
        oMainWin.Opt("+OwnDialogs")
        xScale := MsgBox(fsLoc("askScaleFit", xScale, iLargest), fsLoc("appTitle"), "YesNo Icon?") = "Yes" ? iLargest : ""
    }
    if (xScale = oApp.xScale)
        oApp.xScaleSaved := xScale
    if (xScale = "" || xScale = oApp.xScale)
        fFillScaleList()
    else
        fSetScale(xScale)
}

; Small window that asks for a custom scale. Returns the percentage, or "" when canceled.
fxAskScale() {
    oResult := {xScale: ""}
    oDialog := Gui("+Owner" oMainWin.Hwnd " -DPIScale -MinimizeBox", fsLoc("dlgScaleTitle"))
    oDialog.SetFont("s9", "Segoe UI")
    oDialog.AddText("x12 y12 w300", fsLoc("dlgScaleText", iScaleMin, iScaleMax, Max(100, fiLargestScale())))
    oEdit := oDialog.AddEdit("x12 y+8 w60 r1 Number Limit3", oApp.xScale = "system" ? Round(CUiScale.nFactor * 100) : oApp.xScale)
    oDialog.AddText("x+4 yp+3 w20", "%")
    oOk := oDialog.AddButton("x132 y+12 w88 h26 Default", fsLoc("dlgOk"))
    oCancel := oDialog.AddButton("x+4 yp w88 h26", fsLoc("dlgCancel"))
    oEdit.OnEvent("Change", fCheck)
    oOk.OnEvent("Click", (*) => (oResult.xScale := Integer(oEdit.Value), oDialog.Destroy()))
    oCancel.OnEvent("Click", (*) => oDialog.Destroy())
    oDialog.OnEvent("Escape", (*) => oDialog.Destroy())
    hDialog := oDialog.Hwnd
    oMainWin.Opt("+Disabled")
    CUiScale.fShow(oDialog)
    WinWaitClose("ahk_id " hDialog)
    oMainWin.Opt("-Disabled")
    WinActivate("ahk_id " oMainWin.Hwnd)
    return oResult.xScale

    fCheck(*) => oOk.Enabled := IsInteger(oEdit.Value) && oEdit.Value >= iScaleMin && oEdit.Value <= iScaleMax
}

; Changes the scale of the open window, which grows or shrinks with it, inside the work area of its monitor.
;   pxScale - "system" or a percentage.
fSetScale(pxScale) {
    nOld := CUiScale.nFactor
    oApp.xScale := oApp.xScaleSaved := pxScale
    CUiScale.nFactor := pxScale = "system" ? A_ScreenDPI / 96 : pxScale / 100
    nRatio := CUiScale.nFactor / nOld
    SendMessage(0xB, 0, 0, oMainWin)   ; WM_SETREDRAW
    CUiScale.fApply(oMainWin)
    fSetMinimumSize()
    fFillScaleList()
    oApp.iFolderGrown := Round(oApp.iFolderGrown * nRatio)
    Loop oApp.aTextWidths.Length
        oApp.aTextWidths[A_Index] := Ceil(oApp.aTextWidths[A_Index] * nRatio * 1.02)   ; noted at the old scale (fNoteWidths)
    if !WinGetMinMax(oMainWin) {
        WinGetPos(&iLeft, &iTop, &iWidth, &iHeight, oMainWin), WinGetClientPos(, , &iClientWidth, &iClientHeight, oMainWin)
        oInfo := Buffer(40, 0), NumPut("UInt", 40, oInfo)   ; MONITORINFO: rcWork
        DllCall("GetMonitorInfoW", "Ptr", DllCall("MonitorFromWindow", "Ptr", oMainWin.Hwnd, "UInt", 2, "Ptr"), "Ptr", oInfo)
        iWorkLeft := NumGet(oInfo, 20, "Int"), iWorkTop := NumGet(oInfo, 24, "Int"), iWorkRight := NumGet(oInfo, 28, "Int"), iWorkBottom := NumGet(oInfo, 32, "Int")
        iFrameWidth := iWidth - iClientWidth, iFrameHeight := iHeight - iClientHeight
        iWidth := Max(Round(iMinClientWidth * CUiScale.nFactor), Min(Round(iClientWidth * nRatio), iWorkRight - iWorkLeft - iFrameWidth)) + iFrameWidth
        iHeight := Max(Round(iMinClientHeight * CUiScale.nFactor), Min(Round(iClientHeight * nRatio), iWorkBottom - iWorkTop - iFrameHeight)) + iFrameHeight
        iBorder := Max(0, DllCall("GetSystemMetrics", "Int", 33) + DllCall("GetSystemMetrics", "Int", 92) - 1)   ; Windows 10: frame that is not seen
        WinMove(Max(iWorkLeft - iBorder, Min(iLeft, iWorkRight + iBorder - iWidth)), Max(iWorkTop, Min(iTop, iWorkBottom + iBorder - iHeight)), iWidth, iHeight, oMainWin)
    }
    oApp.iFolderLines := 0
    fLayoutFolder()   ; and fOnSize
    fRefreshModeLabels()
    fLayoutGridButtons()
    fApplyColumnLayout()
    SendMessage(0xB, 1, 0, oMainWin)
    if oApp.oStripes.Count   ; lines and group titles of another height
        fComputeStripes(), fLevelGroupTitles()
    fRepaintMainWindow()
    fSetStatus(fsLoc("sbScale", Round(CUiScale.nFactor * 100)))
}

; ----------------------------------------------------------------------------- files dropped, command line
; "DropFiles": the folders fill the folder field (a file means its folder); dropped on the field while it has several
; folders, they are added.
fOnDrop(poGuiObj, poDroppedOn, paFileList, piPosX, piPosY) {
    if oApp.lBusy
        return
    aFolders := oApp.lFolderMulti && IsObject(poDroppedOn) && poDroppedOn.Hwnd = oUi.edFolder.Hwnd ? faFolders() : []
    for sDropped in paFileList
        aFolders.Push(InStr(FileExist(sDropped), "D") ? sDropped : fsParentPath(sDropped))
    fSetFolders(aFolders)
    fUpdateButtonStates()
}

; Command line: the existing paths fill the folder field (a file means its folder).
fParseCommandLine() {
    aFolders := []
    for sArgument in A_Args
        if ((sAttributes := FileExist(sArgument)) != "")
            aFolders.Push(InStr(sAttributes, "D") ? sArgument : fsParentPath(sArgument))
    if aFolders.Length
        fSetFolders(aFolders)
    flEnablePathAutoComplete(oUi.edFolderOne.Hwnd)
}

; Enables the Windows folder autocomplete on a path field.
;   phEdit - handle of the edit field.
flEnablePathAutoComplete(phEdit) {
    static iComReady := DllCall("ole32\CoInitialize", "Ptr", 0)
    return DllCall("shlwapi\SHAutoComplete", "Ptr", phEdit, "UInt", 0x20 | 0x10000000, "Int") = 0
}

; "…" button: folder picker (the folder of the field selected, or its nearest existing parent, or "This PC"
; expanded when the field is empty); replaces the folder of the line with the caret. "+": adds one more folder.
fBrowseFolder(plAdd) {
    aLines := StrSplit(fsFolderText(), "`n", "`r")
    iLine := !oApp.lFolderMulti ? 1 : SendMessage(0xC9, -1, 0, oUi.edFolder) + 1   ; EM_LINEFROMCHAR: line of the caret
    if !aLines.Length
        aLines.Push("")
    iLine := Min(iLine, aLines.Length)
    sChosen := CFolderPicker.fsPick(oMainWin, Trim(aLines[iLine], " `t`""), fsLoc(plAdd ? "pickFolderMore" : "pickFolder"))
    if (sChosen = "")
        return
    if plAdd
        aLines.Push(sChosen)
    else
        aLines[iLine] := sChosen
    fSetFolders(aLines)
    fUpdateButtonStates()
}

; ----------------------------------------------------------------------------- folder field
; One folder: single-line field (edFolderOne), where Windows suggests folders while typing. Enter there turns it into
; the multi-line field (edFolder) in the same place, one folder per line, which grows with its lines.

; Text of the folder field, as typed.
fsFolderText() => oApp.lFolderMulti ? oUi.edFolder.Value : oUi.edFolderOne.Value

; Folders typed, without empty and repeated lines.
faFolders() => faFolderList(StrSplit(fsFolderText(), ["`n", "|"], " `t`r`""))

; Drops empty and repeated folders (case-insensitive, "C:\x" = "C:\x\") from an array of folders.
faFolderList(paFolders) {
    aFolders := [], oSeen := Map()
    oSeen.CaseSense := false
    for sFolder in paFolders {
        sFolder := Trim(sFolder, " `t`r`n`"")
        sKey := RTrim(StrReplace(sFolder, "/", "\"), "\")
        if (sFolder != "" && !oSeen.Has(sKey))
            oSeen[sKey] := true, aFolders.Push(sFolder)
    }
    return aFolders
}

; Fills the folder field.
;   paFolders - array of folders; more than one brings up the multi-line field.
fSetFolders(paFolders) {
    aFolders := faFolderList(paFolders)
    lMulti := aFolders.Length > 1
    if lMulti
        oUi.edFolder.Value := fsJoinArray(aFolders, "`r`n")
    else
        oUi.edFolderOne.Value := aFolders.Length ? aFolders[1] : ""
    fShowFolderField(lMulti)
    fOnPathTyped()
}

; Shows the single-line or the multi-line folder field.
fShowFolderField(plMulti) {
    oApp.lFolderMulti := plMulti
    oUi.edFolder.Visible := plMulti, oUi.edFolderOne.Visible := !plMulti
    fLayoutFolder()
}

; Gives the folder field the height of its lines (10 at most, then it scrolls), moves everything under it and
; makes the window taller by the same amount, as FastCopy does (never beyond the screen; a maximized window keeps
; its size and the grid gives the room). With fewer lines the window goes back.
fLayoutFolder() {
    iLines := oApp.lFolderMulti ? Max(2, Min(10, SendMessage(0xBA, 0, 0, oUi.edFolder))) : 1   ; EM_GETLINECOUNT
    if (iLines = oApp.iFolderLines)
        return
    oApp.iFolderLines := iLines
    iHeight := iLines = 1 ? 23 : 8 + Ceil(iLines * foTextSize(oUi.edFolder, "Ag").iHeight / CUiScale.nFactor)
    oUi.edFolder.Move(, , , iHeight)
    for aEntry in aBelowFolder
        aEntry[1].Move(, aEntry[2] + iHeight - 23)
    global iGridTop
    iOldTop := iGridTop, iGridTop := iGridTopBase + iHeight - 23
    if !oApp.HasOwnProp("iClientHeight")
        return
    if !WinGetMinMax(oMainWin) {
        iChange := Round((iGridTop - iOldTop) * CUiScale.nFactor)
        WinGetPos(, &iTop, , &iWindowHeight, oMainWin)
        oInfo := Buffer(40, 0), NumPut("UInt", 40, oInfo)   ; MONITORINFO: rcWork
        DllCall("GetMonitorInfoW", "Ptr", DllCall("MonitorFromWindow", "Ptr", oMainWin.Hwnd, "UInt", 2, "Ptr"), "Ptr", oInfo)
        iWorkTop := NumGet(oInfo, 24, "Int"), iWorkBottom := NumGet(oInfo, 32, "Int")
        if (iChange > 0)
            iChange := Max(0, Min(iChange, iWorkBottom - iWorkTop - iWindowHeight))
        else
            iChange := Max(iChange, -oApp.iFolderGrown)   ; only what was added
        oApp.iFolderGrown += iChange
        if (iChange > 0 && iTop + iWindowHeight + iChange > iWorkBottom)
            iTop := iWorkBottom - iWindowHeight - iChange
        if iChange
            WinMove(, iTop, , iWindowHeight + iChange, oMainWin)
    }
    oMainWin.GetClientPos(, , &iClientWidth, &iClientHeight)
    fOnSize(oMainWin, 0, iClientWidth / CUiScale.nFactor, iClientHeight / CUiScale.nFactor)
}

; Enter (or a paste with several lines) in the single-line field: continues in the multi-line one.
;   psInsert - text to put in the place of the selection.
fExpandFolder(psInsert) {
    iStart := 0, iEnd := 0
    DllCall("SendMessageW", "Ptr", oUi.edFolderOne.Hwnd, "UInt", 0xB0, "UInt*", &iStart, "UInt*", &iEnd)   ; EM_GETSEL
    sText := oUi.edFolderOne.Value
    sBefore := SubStr(sText, 1, iStart) psInsert
    oUi.edFolder.Value := sBefore SubStr(sText, iEnd + 1)
    fShowFolderField(true)
    oUi.edFolder.Focus()
    SendMessage(0xB1, StrLen(sBefore), StrLen(sBefore), oUi.edFolder)   ; EM_SETSEL: caret
    fOnPathTyped()
}

; A moment after the multi-line field loses the focus: drops empty and repeated lines, and goes back to one line
; when one folder is left. Not while a mouse button is down (the controls would move under the click) nor on the
; way to the buttons of the field, which use its lines as they are.
fTidyFolder() {
    if (!oApp.lFolderMulti || oApp.lBusy)
        return
    if GetKeyState("LButton", "P") {
        SetTimer(fTidyFolder, -250)
        return
    }
    hFocus := DllCall("GetFocus", "Ptr")
    for oControl in [oUi.edFolder, oUi.btnBrowse, oUi.btnFolderAdd, oUi.btnFolderHistory]
        if (hFocus = oControl.Hwnd)
            return
    aFolders := faFolders()
    if (aFolders.Length < 2 || fsJoinArray(aFolders, "`r`n") != RegExReplace(oUi.edFolder.Value, "\r?\n", "`r`n"))
        fSetFolders(aFolders)
}

; The text of the field changed: the buttons and the drive follow a moment later.
fOnPathTyped(*) => (SetTimer(fUpdateConfirm, -300), SetTimer(fUpdateButtonStates, -300), SetTimer(fShowDisk, -300))

; ----------------------------------------------------------------------------- path history
; "▼" opens the last folders scanned, newest first; one entry holds one or more folders, separated by "|" (which no
; path can have). Every scan puts its folders on top; the limit is the "Last N paths" list of the bottom strip.
; Shift+Delete or Ctrl+Delete removes the highlighted entry (Shift+Delete is what browsers use). Kept in the INI,
; section FolderHistory; read again before each change, because several windows may be running.

; Highest number of paths kept, as chosen in the bottom strip.
fiHistoryLimit() => (oUi.ddlHistory.Value - 1) * 10

; Reads the history from the INI. The one of versions up to 1.4.43 (PathHistory, one folder per entry) is taken over
; once; it stays there for those versions.
fLoadHistory() {
    aEntries := [], sSection := ""
    if (IniRead(sIniPath, "Settings", "FolderHistoryUsed", 0) != "1") {
        for sEntry in StrSplit(IniRead(sIniPath, "Settings", "PathHistory", ""), "|")
            if (sEntry != "")
                aEntries.Push(sEntry)
    } else {
        try sSection := IniRead(sIniPath, "FolderHistory")
        Loop Parse sSection, "`n", "`r"
            if ((iEqual := InStr(A_LoopField, "=")) && (sEntry := Trim(SubStr(A_LoopField, iEqual + 1))) != "")
                aEntries.Push(sEntry)
    }
    oApp.aHistory := aEntries
}

; Changes the history: reads it again, applies the change and writes it, one window at a time (mutex).
;   psEntry - entry to put on top, or to remove when plRemove is true.
fChangeHistory(psEntry, plRemove) {
    hMutex := DllCall("CreateMutexW", "Ptr", 0, "Int", false, "Str", "ArchiveRepacker_history", "Ptr")
    if hMutex
        DllCall("WaitForSingleObject", "Ptr", hMutex, "UInt", 2000)
    try {
        fLoadHistory()
        aNew := plRemove ? [] : [psEntry]
        for sEntry in oApp.aHistory
            if (sEntry != psEntry)   ; case-insensitive, like Windows
                aNew.Push(sEntry)
        while (!plRemove && aNew.Length > fiHistoryLimit())   ; entries over the limit are only hidden until the next one is added
            aNew.Pop()
        oApp.aHistory := aNew, sPairs := ""
        for sEntry in aNew
            sPairs .= (A_Index > 1 ? "`n" : "") A_Index "=" sEntry
        if (sPairs = "")
            IniDelete(sIniPath, "FolderHistory")
        else
            IniWrite(sPairs, sIniPath, "FolderHistory")
        IniWrite(1, sIniPath, "Settings", "FolderHistoryUsed")
    } catch OSError {
        ; read-only folder: the history lasts as long as the window
    } finally {
        if hMutex
            DllCall("ReleaseMutex", "Ptr", hMutex), DllCall("CloseHandle", "Ptr", hMutex)
    }
}

; Puts the folders of the field on top of the history, as one entry (written in full, a drive with its backslash).
fAddToHistory() {
    aFolders := [], sError := ""
    for sFolder in faFolders() {
        sRoot := fsNormalizeRoot(sFolder, &sError)
        aFolders.Push(sRoot = "" ? sFolder : SubStr(sRoot, -1) = ":" ? sRoot "\" : sRoot)
    }
    fChangeHistory(fsJoinArray(faFolderList(aFolders), "|"), false)
}

; "▼" button of the folder field: list of the last sets of folders, under the field.
fOpenHistory(*) {
    if (A_TickCount - oApp.iPopupClosed < 250)   ; this click has just closed it
        return
    fLoadHistory()
    aEntries := []
    for sEntry in oApp.aHistory
        if (A_Index <= fiHistoryLimit())
            aEntries.Push(sEntry)
    if !aEntries.Length {
        fSetStatus(fsLoc("historyEmpty"))
        return
    }
    fClosePopup()
    aTexts := [], iWidest := 0
    for sEntry in aEntries {
        aFolders := StrSplit(sEntry, "|")
        aTexts.Push((aFolders.Length > 1 ? fsLoc("historySet", aFolders.Length) : "") fsJoinArray(aFolders, "   |   "))
        iWidest := Max(iWidest, fiTextPixels(oUi.edFolderOne, aTexts[A_Index]))
    }
    oField := Buffer(16, 0), oWindow := Buffer(16, 0)
    DllCall("GetWindowRect", "Ptr", (oApp.lFolderMulti ? oUi.edFolder : oUi.edFolderOne).Hwnd, "Ptr", oField)
    DllCall("GetWindowRect", "Ptr", oMainWin.Hwnd, "Ptr", oWindow)
    iLeft := NumGet(oField, 0, "Int"), fScale := CUiScale.nFactor
    iFieldWidth := NumGet(oField, 8, "Int") - iLeft + Round(20 * fScale)
    iWidth := Max(iFieldWidth, Min(iWidest + Round(30 * fScale), NumGet(oWindow, 8, "Int") - iLeft - 12))
    oPopup := Gui("-Caption +Border +ToolWindow -DPIScale +Owner" oMainWin.Hwnd)
    oPopup.MarginX := 0, oPopup.MarginY := 0
    oPopup.SetFont("s9", "Segoe UI")
    oPopup.oList := oPopup.AddListBox("x0 y0 w" Round(iWidth / CUiScale.nFactor) " r" Min(15, aTexts.Length) " -E0x200 +0x100 Choose1", aTexts)   ; LBS_NOINTEGRALHEIGHT
    oPopup.aEntries := aEntries
    oPopup.OnEvent("Escape", (*) => fClosePopup())
    oApp.oFolderPopup := oPopup
    CUiScale.fApply(oPopup)
    oPopup.Show("AutoSize x" iLeft " y" NumGet(oField, 12, "Int"))
    fSetStatus(fsLoc("sbHistory"))
}

fClosePopup() {
    if !oApp.oFolderPopup
        return
    oPopup := oApp.oFolderPopup, oApp.oFolderPopup := "", oApp.iPopupClosed := A_TickCount
    oPopup.Destroy()
}

; Puts the highlighted entry of the path history in the field, one folder per line.
fChooseHistory() {
    if (!oApp.oFolderPopup || !(iItem := oApp.oFolderPopup.oList.Value))
        return
    aFolders := StrSplit(oApp.oFolderPopup.aEntries[iItem], "|")
    fClosePopup()
    fSetFolders(aFolders)
    fUpdateButtonStates()
}

; WM_ACTIVATE: the path history closes when another window becomes active.
fOnActivate(pwParam, plParam, piMsg, phWnd) {
    if (oApp.oFolderPopup && phWnd = oApp.oFolderPopup.Hwnd && !(pwParam & 0xFFFF))
        SetTimer(fClosePopup, -1)
}

; WM_LBUTTONUP: a click on an entry of the path history chooses it.
fOnPopupClick(pwParam, plParam, piMsg, phWnd) {
    if (oApp.oFolderPopup && phWnd = oApp.oFolderPopup.oList.Hwnd
        && !(SendMessage(0x1A9, 0, plParam, oApp.oFolderPopup.oList) >> 16))   ; LB_ITEMFROMPOINT: high word 1 = outside the items
        SetTimer(fChooseHistory, -1)
}

; WM_KEYDOWN: Enter in the folder field and in its history; Shift+Delete or Ctrl+Delete in the lists.
fOnFolderKeyDown(pwParam, plParam, piMsg, phWnd) {
    if (phWnd = oUi.edFolderOne.Hwnd) {
        if (pwParam = 0x0D) {   ; Enter: one more line
            if (Trim(oUi.edFolderOne.Value) != "")
                SetTimer(fExpandFolder.Bind("`r`n"), -1)
            return 0
        }
        if (pwParam = 0x56 && GetKeyState("Ctrl") && !GetKeyState("Alt")) {   ; Ctrl+V: a list of folders
            sPasted := RegExReplace(Trim(A_Clipboard, " `t`r`n"), "\R", "`r`n")
            if InStr(sPasted, "`n") {
                SetTimer(fExpandFolder.Bind(sPasted), -1)
                return 0
            }
        }
        return
    }
    if (oApp.oFolderPopup && phWnd = oApp.oFolderPopup.oList.Hwnd) {
        if (pwParam = 0x0D)
            SetTimer(fChooseHistory, -1)
        else if (pwParam = 0x2E && (GetKeyState("Shift") || GetKeyState("Ctrl")))
            SetTimer(fRemoveHistoryEntry, -1)
        else
            return
        return 0
    }
}

; Removes the highlighted entry of the path history.
fRemoveHistoryEntry() {
    if (!(oPopup := oApp.oFolderPopup) || !(iItem := oPopup.oList.Value))
        return
    sRemoved := oPopup.aEntries.RemoveAt(iItem)
    fChangeHistory(sRemoved, true)
    oPopup.oList.Delete(iItem)
    if oPopup.aEntries.Length
        oPopup.oList.Choose(Min(iItem, oPopup.aEntries.Length))
    else
        fClosePopup()
    fSetStatus(fsLoc("sbHistoryRemoved", StrReplace(sRemoved, "|", " | ")))
}

fSetStatus(psMessage) => oUi.statusBar.SetText(" " psMessage, 1)

; ----------------------------------------------------------------------------- status bar: version
; Part 2 of the status bar holds the version number, right-aligned. Over its text: tooltip "name version —
; date"; a click there copies the same text. The size grip (bottom-right corner) never counts.
; With a newer version in the repository (CLatestVersion) the number is red; the tooltip also tells the latest version.
fsVersionInfo() => sAppName " " sAppVersion " — " sAppDate

fSetupStatusVersion() {
    oUi.statusBar.OnEvent("Click", fOnStatusClick)
    OnMessage(0x200, fOnStatusMouseMove)   ; WM_MOUSEMOVE
    OnMessage(0x2B, fOnDrawVersion)        ; WM_DRAWITEM: the version in red
}

; Text of the version tooltip: this version and, when it is known, the latest one below.
fsVersionTip() => fsVersionInfo() (CLatestVersion.sVersion = "" ? "" : "`n" fsLoc("versionLatest", CLatestVersion.sVersion, CLatestVersion.sDate))

; Writes the version in its part. A status bar has no text colour of its own: for red the part is drawn by fOnDrawVersion.
fPaintVersion() {
    if CLatestVersion.lNewer
        SendMessage(0x40B, 1 | 0x1000, 0, oUi.statusBar.Hwnd)   ; SB_SETTEXTW, part 2 (0-based 1), SBT_OWNERDRAW
    else
        oUi.statusBar.SetText("`t`t" sAppVersion, 2)   ; two tabs = right-aligned
}

; Draws the version part in red, in the place where the status bar would write it. Other controls are left alone.
;   plParam - DRAWITEMSTRUCT.
fOnDrawVersion(pwParam, plParam, piMsg, phWnd) {
    if (phWnd != oMainWin.Hwnd || NumGet(plParam, 24, "Ptr") != oUi.statusBar.Hwnd)
        return
    hDC := NumGet(plParam, 32, "Ptr")
    hOld := DllCall("SelectObject", "Ptr", hDC, "Ptr", SendMessage(0x31, 0, 0, oUi.statusBar.Hwnd), "Ptr")   ; WM_GETFONT
    DllCall("SetBkMode", "Ptr", hDC, "Int", 1)               ; TRANSPARENT
    DllCall("SetTextColor", "Ptr", hDC, "UInt", 0x0000D0)    ; BGR: red
    oRect := Buffer(16)
    DllCall("RtlMoveMemory", "Ptr", oRect, "Ptr", plParam + 40, "UPtr", 16)
    NumPut("Int", NumGet(oRect, 8, "Int") - 2, oRect, 8)
    DllCall("DrawTextW", "Ptr", hDC, "Str", sAppVersion, "Int", -1, "Ptr", oRect, "UInt", 0x826)   ; DT_RIGHT | DT_VCENTER | DT_SINGLELINE | DT_NOPREFIX
    DllCall("SelectObject", "Ptr", hDC, "Ptr", hOld)
    return true
}

; Sizes the parts: messages, then the version (as wide as its text), then an empty part under the size
; grip (the grip covers the end of the last part, so the version cannot be the last one).
;   piWidth - client width in GUI units (as the Size event gives it).
fLayoutStatusParts(piWidth) {
    iVersion := fiStatusTextWidth(sAppVersion) + 16   ; pixels
    iGrip := DllCall("GetSystemMetrics", "Int", 2) + 4   ; SM_CXVSCROLL
    oUi.statusBar.SetParts(Max(50, Round(piWidth * CUiScale.nFactor) - iVersion - iGrip), iVersion)
    fPaintVersion()
}

; Width in pixels of a text in the status bar's font.
fiStatusTextWidth(psText) => fiTextPixels(oUi.statusBar, psText)

; Width in pixels of a text in the font of a control.
fiTextPixels(poControl, psText) => foTextSize(poControl, psText).iWidth

; Size in pixels of a text in the font of a control: {iWidth, iHeight}.
foTextSize(poControl, psText) {
    hWnd := poControl.Hwnd
    hFont := SendMessage(0x31, 0, 0, hWnd)   ; WM_GETFONT
    hDC := DllCall("GetDC", "Ptr", hWnd, "Ptr")
    hOld := DllCall("SelectObject", "Ptr", hDC, "Ptr", hFont, "Ptr")
    oSize := Buffer(8, 0)
    DllCall("GetTextExtentPoint32W", "Ptr", hDC, "Str", psText, "Int", StrLen(psText), "Ptr", oSize)
    DllCall("SelectObject", "Ptr", hDC, "Ptr", hOld)
    DllCall("ReleaseDC", "Ptr", hWnd, "Ptr", hDC)
    return {iWidth: NumGet(oSize, 0, "Int"), iHeight: NumGet(oSize, 4, "Int")}
}

; True when the mouse pointer is over the version text itself (not elsewhere in the status bar, not over
; the size grip).
flOverVersionText() {
    hWnd := oUi.statusBar.Hwnd
    oPoint := Buffer(8, 0)
    DllCall("GetCursorPos", "Ptr", oPoint)
    if (DllCall("WindowFromPoint", "Int64", NumGet(oPoint, 0, "Int64"), "Ptr") != hWnd)
        return false
    DllCall("ScreenToClient", "Ptr", hWnd, "Ptr", oPoint)
    iX := NumGet(oPoint, 0, "Int"), iY := NumGet(oPoint, 4, "Int")
    oRect := Buffer(16, 0)
    DllCall("GetClientRect", "Ptr", hWnd, "Ptr", oRect)
    iGripLeft := NumGet(oRect, 8, "Int") - DllCall("GetSystemMetrics", "Int", 2)
    if !SendMessage(0x40A, 1, oRect, hWnd)   ; SB_GETRECT, part 2 (0-based 1)
        return false
    iRight := Min(NumGet(oRect, 8, "Int"), iGripLeft) - 2
    iLeft := iRight - fiStatusTextWidth(sAppVersion) - 6
    return iX >= iLeft && iX < iRight && iY >= NumGet(oRect, 4, "Int") && iY < NumGet(oRect, 12, "Int")
}

fOnStatusMouseMove(pwParam, plParam, piMsg, phWnd) {
    if (phWnd = oUi.statusBar.Hwnd)
        fUpdateVersionTip()
}

; Shows or hides the version tooltip; while shown, a timer hides it once the pointer leaves the text.
fUpdateVersionTip() {
    static lShown := false
    lOver := flOverVersionText()
    if (lOver && !lShown)
        ToolTip(fsVersionTip(), , , 19)
    else if (!lOver && lShown)
        ToolTip(, , , 19)
    lShown := lOver
    SetTimer(fUpdateVersionTip, lOver ? 200 : 0)
}

; Status bar click (button released over the bar, so a drag on the size grip never gets here): copies
; the version text when the click is over it.
fOnStatusClick(poControl, piPart) {
    if (piPart != 2 || !flOverVersionText())
        return
    A_Clipboard := fsVersionInfo()
    ToolTip(fsVersionInfo() "  ✓ " fsLoc("versionCopied"), , , 19)
}

; Shows progress in the status bar, at most every 150 ms.
fShowProgress(psText) {
    if (A_TickCount - oApp.iLastTick < 150)
        return
    oApp.iLastTick := A_TickCount
    psText := oApp.sStage psText
    fSetStatus(StrLen(psText) > 220 ? SubStr(psText, 1, 100) "…" SubStr(psText, -119) : psText)
}

; Several folders are processed one at a time, and each one has its own taskbar progress, from 0 to 100 % (Rafael,
; 2026-12-25): call this when the work goes on in another folder. The status bar shows "[2/3] " from here on.
;   psRoot - scanned folder.
fEnterFolder(psRoot) {
    oApp.sStageRoot := psRoot
    oApp.sStage := oApp.aRoots.Length > 1 ? "[" fiRootPosition(psRoot) "/" oApp.aRoots.Length "] " : ""
    CTaskbarProgress.fSet(oMainWin.Hwnd, 0, 1)
    fShowDisk()
}

; Timer while a long list is inspected with the painting of the grid off: shows the lines written so far.
fPaintGrid() {
    oUi.lv.Opt("+Redraw")
    DllCall("UpdateWindow", "Ptr", oUi.lv.Hwnd)
    oUi.lv.Opt("-Redraw")
}

; Splits rows by scanned folder, in the order of the folders: [{sRoot, aRows}]. Only folders with rows.
faRowsByFolder(paRows) {
    aGroups := [], oByRoot := Map(), oByRoot.CaseSense := false
    for oRow in paRows {
        if !oByRoot.Has(oRow.sRoot)
            oByRoot[oRow.sRoot] := []
        oByRoot[oRow.sRoot].Push(oRow)
    }
    for oRoot in oApp.aRoots
        if oByRoot.Has(oRoot.sPath)
            aGroups.Push({sRoot: oRoot.sPath, aRows: oByRoot[oRoot.sPath]})
    return aGroups
}

; Taskbar progress of an operation that hashes files one after the other: fBeginWork gives the bytes to read,
; the hashing functions tell the file they start (fWorkOn) and the bytes read (fAddWork), fSetBusy(false) ends it.
; The bytes are counted per scanned folder.
;   paPaths - full paths of the files to read.
fBeginWork(paPaths) {
    oTotals := Map(), oTotals.CaseSense := false
    for sPath in paPaths
        sRoot := fsRootOf(sPath), oTotals[sRoot] := oTotals.Get(sRoot, 0) + Max(0, foQueryFile(sPath).iSize)
    oApp.oWork := {oTotals: oTotals, sRoot: "", iTotal: 0, iDone: 0, iTick: 0}
    if paPaths.Length
        fWorkOn(paPaths[1])
}

; A file is about to be hashed: another scanned folder starts its own progress.
fWorkOn(psPath) {
    if !IsObject(oApp.oWork)
        return
    sRoot := fsRootOf(psPath)
    if (oApp.oWork.iTotal && sRoot = oApp.oWork.sRoot)
        return
    oApp.oWork.sRoot := sRoot, oApp.oWork.iDone := 0, oApp.oWork.iTotal := Max(1, oApp.oWork.oTotals.Get(sRoot, 0))
    if (sRoot != "")   ; else a file named by a list, out of every scanned folder
        fEnterFolder(sRoot)
}

fAddWork(piBytes) {
    if !IsObject(oApp.oWork)
        return
    oApp.oWork.iDone += piBytes
    if (A_TickCount - oApp.oWork.iTick < 200)
        return
    oApp.oWork.iTick := A_TickCount
    CTaskbarProgress.fSet(oMainWin.Hwnd, Min(oApp.oWork.iDone, oApp.oWork.iTotal), oApp.oWork.iTotal)
}

fEndWork() {
    oApp.oWork := "", oApp.sStage := "", oApp.sStageRoot := ""
    CTaskbarProgress.fClear(oMainWin.Hwnd)
}

; Every input control except Cancel, for fSetBusy.
faInputControls() {
    aControls := faInputControlList()
    for oControl in oUi.aModeButtons
        aControls.Push(oControl)
    aControls.Push(oUi.btnModeHelp, oUi.btnSigDate, oUi.btnVerifySums, oUi.btnSumDate, oUi.btnSplitList, oUi.btnUpdateSums, oUi.btnAddToList, oUi.btnRemoveListed, oUi.btnCheckMissing, oUi.btnFitColumns, oUi.chkIgnoreFileLinks, oUi.chkListMissing, oUi.chkListNoSums, oUi.chkIncludeOnline, oUi.chkCloudSum, oUi.chkFollowDir, oUi.chkFollowFile, oUi.chkIgnoreOutside, oUi.chkHideInvalid, oUi.chkHideOk, oUi.ddlScanJobs, oUi.ddlScanOrder, oUi.btnDiskTest, oUi.edScanParallel, oUi.edScanMin, oUi.btnScanMinUp, oUi.btnScanMinDown, oUi.btnScanSwap
        , oUi.edScanMax, oUi.btnScanMaxUp, oUi.btnScanMaxDown)
    return aControls
}

faInputControlList() => [oUi.edFolderOne, oUi.edFolder, oUi.btnFolderHistory, oUi.btnBrowse, oUi.btnFolderAdd, oUi.chkRecurse, oUi.btnScan, oUi.ddlLang, oUi.edPasswords, oUi.edRules, oUi.edInnerRules
    , oUi.chkConfirm, oUi.btnListAdd, oUi.btnInnerHelp, oUi.btnRulesHelp, oUi.chkInclFolders, oUi.chkIntegrity, oUi.chkVerifyInternal, oUi.chkVerifyExternal, oUi.chkDebugLog
    , oUi.rdoPwdRemove, oUi.rdoPwdNew, oUi.edNewPwd, oUi.chkEncryptNames, oUi.ddlDateMode, oUi.ddlOriginal
    , oUi.ddlTempMode, oUi.edParallel, oUi.ddlJobs, oUi.ddlOutput, oUi.btnAdmin, oUi.ddlScale, oUi.ddlHistory, oUi.ddlUnits, oUi.ddlNumbers
    , oUi.chkInternalSum, oUi.chkExternalSum, oUi.ddlAlgorithm, oUi.ddlSizeBase, oUi.edMinSize, oUi.btnMinUp
    , oUi.btnMinDown, oUi.btnSizeSwap, oUi.edMaxSize, oUi.btnMaxUp, oUi.btnMaxDown
    , oUi.btnCheckCandidates, oUi.btnCheckProtected, oUi.btnCheckAll, oUi.btnCheckNone, oUi.btnToggle, oUi.ddlGroup
    , oUi.btnRetest, oUi.btnSetDate, oUi.btnRepack, oUi.btnExport, oUi.ddlHardLinks, oUi.btnCheckDup, oUi.btnDeleteDup
    , oUi.btnModeExt, oUi.btnMakeSums, oUi.edDateOffset, oUi.btnOffsetHelp]

; Enables/disables every input control around long operations (only Cancel stays active).
fSetBusy(plBusy) {
    oApp.lBusy := plBusy
    if plBusy
        oApp.lCancel := false, CDiskTest.fStop()
    for oControl in faInputControls()
        oControl.Enabled := !plBusy
    oUi.btnCancel.Enabled := plBusy
    if !plBusy {
        fEndWork()
        fUpdateButtonStates()
        SetTimer(fShowDisk, -300)   ; a disk test that the operation interrupted runs now
    }
}

; Enables each action button only when it can act (no "missing X" message boxes).
fUpdateButtonStates(*) {
    if (oApp.lBusy || oApp.lBulkCheck)
        return
    oUi.chkConfirm.Enabled := oApp.lWildcards
    lArchives := oApp.iMode = 1
    lScanSizesOk := !!foScanSizeRange() && foParseSize(oUi.edScanParallel.Value).lOk
    oUi.btnScan.Enabled := flAnyFolderExists() && lScanSizesOk
        && (!lArchives || (oApp.sEngine = "exe" ? C7z.sExePath != "" : C7z.sDllPath != ""))
    iCheckedSums := 0, iCheckedUpdatable := 0, iMissing := 0, iCheckedListed := 0, iCheckedNone := 0, iChecked := 0, iCheckedOpen := 0, iPending := 0, iDated := 0, iDuplicates := 0, iCheckedDuplicates := 0, iSigned := 0
    for oRow in oApp.aRows
        iPending += oRow.lPending, iDuplicates += oRow.sDuplicateOf != "", iMissing += oRow.lMissing && !oRow.lRemoved
    for iIndex in faCheckedIndexes() {
        oRow := oApp.aRows[iIndex], iChecked++
        iCheckedDuplicates += oRow.sDuplicateOf != ""
        iCheckedOpen += oRow.lListed && !oRow.lPending
        iDated += oRow.tNewestFiles > 0 || oRow.tNewestAll > 0
        iSigned += oRow.tSigned > 0
        iCheckedSums += oRow.aSums.Length > 0 && !oRow.lMissing
        lHasSums := faUpdatableSums(oRow).Length > 0
        iCheckedUpdatable += !oRow.lMissing && lHasSums
        iCheckedListed += lHasSums, iCheckedNone += !oRow.lMissing && !lHasSums
    }
    ; archives-only block first; the lines below refine the ones that have their own conditions
    for oControl in faArchiveOnlyControls()
        oControl.Enabled := lArchives
    lAnySums := false   ; the menu of "Split / join list…" tells what each action can use
    if (oApp.iMode = iAnyFileMode)
        for oRow in oApp.aRows
            if (!oRow.lRemoved && oRow.aSums.Length) {
                lAnySums := true
                break
            }
    lNeedsAdmin := lArchives && oUi.ddlTempMode.Value >= 3 && !A_IsAdmin
    lPasswordOk := oUi.rdoPwdRemove.Value || oUi.edNewPwd.Value != ""
    oUi.chkEncryptNames.Enabled := lArchives && oUi.rdoPwdNew.Value && foOutputProfile().sType = "7z"   ; ZIP cannot
    lSizesOk := foParseSize(oUi.edMinSize.Value).lOk && foParseSize(oUi.edMaxSize.Value).lOk && foParseSize(oUi.edParallel.Value).lOk
    oUi.btnRepack.Enabled := lArchives && iCheckedOpen > 0 && C7z.sExePath != "" && !lNeedsAdmin && lPasswordOk && lSizesOk
        && (oApp.lDateOffsetOk || oUi.ddlDateMode.Value != 1)
    oUi.btnSetDate.Enabled := iDated > 0 && oApp.lDateOffsetOk
    oUi.btnSigDate.Enabled := oApp.iMode != iAnyFileMode && iSigned > 0 && oApp.lDateOffsetOk
    oUi.btnVerifySums.Enabled := iCheckedSums > 0 && lScanSizesOk
    oUi.btnSplitList.Enabled := lAnySums
    oUi.btnUpdateSums.Enabled := oApp.iMode = iAnyFileMode && iCheckedUpdatable > 0
    oUi.btnAddToList.Enabled := oApp.iMode = iAnyFileMode && iCheckedNone > 0
    oUi.btnRemoveListed.Enabled := oApp.iMode = iAnyFileMode && iCheckedListed > 0
    oUi.chkHideInvalid.Enabled := oApp.iMode != iAnyFileMode   ; "List checksums without related file" does it there
    oUi.btnSumDate.Enabled := lAnySums   ; its menu tells what each action can use
    oUi.ddlHardLinks.Enabled := oApp.iMode != iAnyFileMode   ; nothing there sets dates or recompresses
    oUi.btnMakeSums.Enabled := !oApp.lBusy && iChecked > 0
    oUi.btnModeExt.Enabled := !oApp.lBusy && oApp.iMode <= 2
    oUi.btnRetest.Enabled := lArchives && iPending > 0 && lScanSizesOk
    oUi.btnCheckDup.Enabled := iDuplicates > 0
    oUi.btnCheckMissing.Enabled := iMissing > 0 && oUi.chkListMissing.Value
    oUi.chkFollowFile.Enabled := !oUi.chkIgnoreFileLinks.Value   ; no file symlink left to follow
    oUi.btnDeleteDup.Enabled := iCheckedDuplicates > 0
    oUi.btnAdmin.Visible := !A_IsAdmin
    oUi.btnAdmin.Enabled := !A_IsAdmin
    lHasRows := oUi.lv.GetCount() > 0
    for oButton in [oUi.btnCheckCandidates, oUi.btnCheckProtected, oUi.btnCheckAll, oUi.btnCheckNone, oUi.btnExport, oUi.btnFitColumns]
        oButton.Enabled := lHasRows
    oUi.btnToggle.Enabled := oUi.lv.GetNext(0) > 0
    oUi.btnSizeSwap.Enabled := lArchives && (Trim(oUi.edMinSize.Value) = "") != (Trim(oUi.edMaxSize.Value) = "")
    oUi.btnScanSwap.Enabled := (Trim(oUi.edScanMin.Value) = "") != (Trim(oUi.edScanMax.Value) = "")
    fUpdateLinksButton()
    if lNeedsAdmin
        fSetStatus(fsLoc("sbVhdNeedsAdmin"))
}

; Scan size filter: returns {iMin, iMax} in bytes (-1 = no limit), or "" when a field is invalid or the
; minimum is larger than the maximum.
foScanSizeRange() {
    oMin := foParseSize(oUi.edScanMin.Value), oMax := foParseSize(oUi.edScanMax.Value)
    if (!oMin.lOk || !oMax.lOk || (oMin.iBytes >= 0 && oMax.iBytes >= 0 && oMin.iBytes > oMax.iBytes))
        return ""
    return {iMin: oMin.iBytes, iMax: oMax.iBytes}
}

; True when a size passes the scan size filter (oApp.oScanSizes, read at the start of the scan).
;   piBytes - file size (sum of the volumes for an archive set).
flScanSizeAllows(piBytes) => (oApp.oScanSizes.iMin < 0 || piBytes >= oApp.oScanSizes.iMin)
    && (oApp.oScanSizes.iMax < 0 || piBytes <= oApp.oScanSizes.iMax)

; Tells whether at least one of the typed folders exists (the scan reports the other ones).
flAnyFolderExists() {
    sIgnoredError := ""
    for sFolder in faFolders()
        if (fsNormalizeRoot(sFolder, &sIgnoredError) != "")
            return true
    return false
}

; Shows up to 20 errors in a message box.
;   paErrors - array of strings; psTitleKey - oStrings key of the first line.
fShowErrors(paErrors, psTitleKey := "errsScan") {
    if !paErrors.Length
        return
    oMainWin.Opt("+OwnDialogs")
    sMessage := ""
    for sErrorLine in paErrors {
        if (A_Index > 20) {
            sMessage .= "`n" fsLoc("andMore", paErrors.Length - 20)
            break
        }
        sMessage .= "`n• " sErrorLine
    }
    MsgBox(fsLoc(psTitleKey) " (" paErrors.Length "):" sMessage, fsLoc("appTitle"), "Icon!")
}

; "?" buttons of the filter boxes: window with the syntax of the filters, in Consolas 8 with titles and names in bold
; (Rafael, 2026-12-26).
;   psTitleKey, psText - title (oStrings key) and text, see fsHelpRtf.
fShowRulesHelp(psTitleKey, psText) {
    static hLibrary := DllCall("LoadLibraryW", "Str", "msftedit.dll", "Ptr")   ; RichEdit50W
    oDialog := Gui("+Owner" oMainWin.Hwnd " -DPIScale +Resize +MinSize400x200 -MinimizeBox", fsLoc(psTitleKey) " — " sAppName)
    oDialog.MarginX := 0, oDialog.MarginY := 0
    MonitorGetWorkArea(, , &iTop, , &iBottom)
    iHeight := Min(800, Floor((iBottom - iTop) / CUiScale.nFactor) - 60)
    oText := oDialog.Add("Custom", "ClassRichEdit50W x0 y0 w900 h" iHeight " 0x210844")   ; WS_VSCROLL | WS_TABSTOP | ES_READONLY | ES_AUTOVSCROLL | ES_MULTILINE
    SendMessage(0xD3, 3, 12 | (12 << 16), oText)   ; EM_SETMARGINS
    sRtf := fsHelpRtf(psText), oRtf := Buffer(StrPut(sRtf, "CP0")), StrPut(sRtf, oRtf, "CP0")
    SendMessage(0x461, Buffer(8, 0), oRtf, oText)   ; EM_SETTEXTEX
    SendMessage(0x445, 0, 0x10000, oText)   ; EM_SETEVENTMASK, ENM_KEYEVENTS: the control keeps Esc for itself
    oText.OnNotify(0x700, (poText, pNotify) => NumGet(pNotify, 24, "UInt") = 0x100 && NumGet(pNotify, 32, "UPtr") = 27 ? SetTimer(fClose, -1) : 0)   ; EN_MSGFILTER
    oDialog.OnEvent("Size", (poGui, piMinMax, piWidth, piHeight) => piMinMax = -1 ? 0 : oText.Move(0, 0, piWidth / CUiScale.nFactor, piHeight / CUiScale.nFactor))
    oDialog.OnEvent("Escape", fClose)
    oDialog.OnEvent("Close", fClose)
    CUiScale.fShow(oDialog)
    PostMessage(0xB1, 0, 0, oText)   ; EM_SETSEL: the focus selected everything
    PostMessage(0x115, 6, 0, oText)   ; WM_VSCROLL, SB_TOP

    fClose(*) {
        try oDialog.Destroy()
    }
}

; Rich text of a help text. Lines: "= TITLE", "  example|Name|explanation" (a • list in two columns) and plain text.
fsHelpRtf(psText) {
    sRtf := "{\rtf1\ansi\deff0{\fonttbl{\f0\fmodern Consolas;}}\f0\fs16 "
    for sLine in StrSplit(RTrim(psText, "`n"), "`n") {
        aParts := SubStr(sLine, 1, 2) = "  " ? StrSplit(SubStr(sLine, 3), "|", , 3) : []
        if (aParts.Length = 3)
            sRtf .= "\pard\li2070\fi-1890\tx2070\sb30 \u8226? \b " fsEscape(aParts[1]) "\tab " fsEscape(aParts[2]) "\b0 : " fsEscape(aParts[3]) "\par`n"
        else if (SubStr(sLine, 1, 2) = "= ")
            sRtf .= "\pard\sb60\b " fsEscape(SubStr(sLine, 3)) "\b0\par`n"
        else
            sRtf .= "\pard" (sRtf ~= "pard" ? "" : "\sb80") " " fsEscape(sLine) "\par`n"
    }
    return sRtf "}"

    fsEscape(psPlain) {
        sOut := ""
        Loop Parse psPlain
            sOut .= InStr("\{}", A_LoopField) ? "\" A_LoopField : Ord(A_LoopField) < 128 ? A_LoopField : "\u" Ord(A_LoopField) "?"
        return sOut
    }
}

; ----------------------------------------------------------------------------- "Confirm filters"
; Rafael, 2026-12-26: a [ or a # in a filter may be a wildcard or part of a name, so what each one matches is confirmed
; once after an edit, also in the text files named by a + or !+. Not kept in the INI on purpose: saved filters are
; confirmed again after a start. The names in checksum files are never wildcards and those files are never written.

; A filter box was edited ("Change" is only sent for what the user types).
fOnRulesEdited(*) {
    oApp.lRulesEdited := true
    SetTimer(fUpdateConfirm, -300)
}

; The check box is only available while a filter, or a text file named by one, has a [ or a #; it is checked when that
; is so after an edit. While a list is not found, the edit keeps pending: another folder may have it.
fUpdateConfirm() {
    lWildcards := false, lPending := false
    for oEdit in [oUi.edRules, oUi.edInnerRules]
        for oItem in faFilterItems(oEdit.Value, false)
            lWildcards := lWildcards || InStr(oItem.sItem, "[") || InStr(oItem.sItem, "#")
    for sPath in faTextLists(&lPending)
        lWildcards := lWildcards || flListHasWildcards(sPath)
    oApp.lWildcards := lWildcards
    if !lWildcards
        oUi.chkConfirm.Value := 0
    else if oApp.lRulesEdited
        oUi.chkConfirm.Value := 1
    oApp.lRulesEdited := oApp.lRulesEdited && lPending
    oUi.chkConfirm.Enabled := lWildcards && !oApp.lBusy
}

; Text files (not the checksum files) named as lists in the filter box.
;   plMissing - output: true when a list was not found.
faTextLists(&plMissing) {
    aPaths := [], oSeen := Map(), aBases := faBaseFolders(), plMissing := false
    for oItem in faFilterItems(oUi.edRules.Value, true) {
        if ((oItem.sSign != "+" && oItem.sSign != "!+") || oItem.sBody = "")
            continue
        aPlaces := faListPaths(foMakeList(oItem), aBases), lFound := !aPlaces.Length
        for sPath in aPlaces {
            if !foQueryFile(sPath).lExists
                continue
            lFound := true
            if (!flIsSumList(sPath) && !oSeen.Has(StrUpper(sPath)))
                oSeen[StrUpper(sPath)] := true, aPaths.Push(sPath)
        }
        plMissing := plMissing || !lFound
    }
    return aPaths
}

; Folders typed in the folder field.
faBaseFolders() {
    aBases := [], sError := ""
    for sFolder in faFolders()
        if ((sBase := fsNormalizeRoot(sFolder, &sError)) != "")
            aBases.Push(sBase)
    return aBases
}

; Tells whether a text list has a [ or a # in a line that is a pattern. Read again only when the file changed.
flListHasWildcards(psPath) {
    oInfo := foQueryFile(psPath), sStamp := oInfo.tModifiedFiletime "|" oInfo.iSize
    if (oApp.oListWildcards.Has(psPath) && oApp.oListWildcards[psPath].sStamp = sStamp)
        return oApp.oListWildcards[psPath].lWildcards
    lWildcards := false
    if !flSkipOnline(oInfo.iAttr, psPath) {
        sText := fsReadTextFile(fsLongPath(psPath), &sError)
        if (InStr(sText, "[") || InStr(sText, "#"))
            Loop Parse sText, "`n", "`r"
                if ((InStr(A_LoopField, "[") || InStr(A_LoopField, "#")) && (oLine := foListLine(A_LoopField)) && !oLine.lChecksum) {
                    lWildcards := true
                    break
                }
    }
    oApp.oListWildcards[psPath] := {sStamp: sStamp, lWildcards: lWildcards}
    return lWildcards
}

; Asks about every class and # of both filter boxes and of their text lists when "Confirm filters" is checked, writes
; the ones that were not meant as plain text and unchecks it. A text list is only written when the user agrees; else its
; lines are corrected in oApp.oPlainLines. Returns false, with nothing changed, when the user cancels.
flConfirmFilters() {
    fUpdateConfirm()
    if !(oApp.lWildcards && oUi.chkConfirm.Value)
        return true
    aBoxes := [], aLists := [], oPlainLines := Map()
    for aBox in [[oUi.edRules, "boxRules", true], [oUi.edInnerRules, "boxInner", false]] {
        sText := aBox[1].Value
        if !flAskWildcards(fsLoc(aBox[2]), sText, faBoxWildcards(sText, aBox[3]), &sNew)
            return false
        aBoxes.Push({oEdit: aBox[1], sText: sText, sNew: sNew})
    }
    for sPath in faTextLists(&lMissing) {
        if flSkipOnline(foQueryFile(sPath).iAttr, sPath)
            continue
        sText := fsReadTextFile(fsLongPath(sPath), &sError)
        if (sError != "" || !flAskWildcards(sPath, sText, faListWildcards(sText), &sNew)) {
            if (sError != "")   ; the scan tells about it
                continue
            return false
        }
        if (sNew == sText)
            continue
        oLines := Map(), aNewLines := StrSplit(sNew, "`n", "`r"), sShown := ""
        for iLine, sLine in StrSplit(sText, "`n", "`r")
            if (sLine !== aNewLines[iLine]) {
                oLines[Trim(sLine)] := aNewLines[iLine]
                if (oLines.Count <= 3)
                    sShown .= (sShown = "" ? "" : "`n") Trim(sLine) "  →  " Trim(aNewLines[iLine])
            }
        oMainWin.Opt("+OwnDialogs")
        sAnswer := MsgBox(fsLoc("askListWrite", sPath, oLines.Count, sShown), fsLoc("chkConfirm") " — " sAppName, "YesNoCancel Icon?")
        if (sAnswer != "Yes" && sAnswer != "No")
            return false
        oPlainLines[StrUpper(sPath)] := oLines
        if (sAnswer = "Yes")
            aLists.Push({sPath: sPath, sText: sText, sNew: sNew})
    }
    for oBox in aBoxes
        if (oBox.sNew !== oBox.sText)
            oBox.oEdit.Value := oBox.sNew
    for oList in aLists
        if ((sError := fsRewriteList(oList.sPath, oList.sText, oList.sNew)) = "")
            oPlainLines.Delete(StrUpper(oList.sPath))
        else {
            oMainWin.Opt("+OwnDialogs")
            MsgBox(fsLoc("errListWrite", sError, oList.sPath), sAppName, "Icon!")
        }
    oApp.oPlainLines := oPlainLines, oApp.lRulesEdited := false
    fUpdateConfirm()
    oUi.chkConfirm.Value := 0
    return true
}

; Asks about the classes and # of a text, or once about all of them when they are many. Returns false when canceled.
;   psName - name of the box or list; paFound - faBoxWildcards or faListWildcards; psNew - output: corrected text.
flAskWildcards(psName, psText, paFound, &psNew) {
    psNew := psText, aChanges := [], lAllPlain := false, iSkipTo := 0
    if (paFound.Length > 5) {
        sShown := "", sLast := "", iShown := 0
        for oFound in paFound
            if (oFound.sItem !== sLast) {
                sShown .= (sShown = "" ? "" : "`n") (sLast := oFound.sItem)
                if (++iShown = 5)
                    break
            }
        oMainWin.Opt("+OwnDialogs")
        sAnswer := MsgBox(fsLoc("askAllPlain", psName, paFound.Length, sShown), fsLoc("chkConfirm") " — " sAppName, "YesNoCancel Icon? Default2")
        if (sAnswer != "Yes" && sAnswer != "No")
            return false
        lAllPlain := sAnswer = "Yes"
    }
    for iAsked, oFound in paFound {
        if (oFound.iInText < iSkipTo)   ; in a line that became a comment
            continue
        sPlain := oFound.oClass ? fsLiteralPattern(oFound.sRaw) : "`; "
        sItem := SubStr(oFound.sItem, 1, oFound.iInItem - 1) sPlain SubStr(oFound.sItem, oFound.iInItem + StrLen(oFound.sRaw))
        if lAllPlain
            lChange := oFound.oClass || StrLen(oFound.sRaw) > 1   ; "# text", with a space, was a comment
        else {
            oMainWin.Opt("+OwnDialogs")
            sAnswer := MsgBox(oFound.oClass ? fsLoc("askClass", psName, iAsked, paFound.Length, oFound.sItem, oFound.sRaw, fsClassText(oFound.oClass), sItem)
                : fsLoc("askComment", psName, iAsked, paFound.Length, oFound.sItem, sItem), fsLoc("chkConfirm") " — " sAppName, "YesNoCancel Icon?")
            if (sAnswer != "Yes" && sAnswer != "No")
                return false
            lChange := sAnswer = (oFound.oClass ? "No" : "Yes")
        }
        if !lChange
            continue
        aChanges.InsertAt(1, {iAt: oFound.iInText, iLength: StrLen(oFound.sRaw), sNew: sPlain})   ; last ones first, so the positions of the others stay right
        if !oFound.oClass
            iSkipTo := (iEnd := InStr(psText, "`n", , oFound.iInText)) ? iEnd : StrLen(psText) + 1
    }
    for oChange in aChanges
        psNew := SubStr(psNew, 1, oChange.iAt - 1) oChange.sNew SubStr(psNew, oChange.iAt + oChange.iLength)
    return true
}

; Writes a text list with corrected lines; the file as it was stays beside it as a backup (fsBackupSumPath). Returns ""
; or an error message.
;   psText - text it had when read; psNew - text to write.
fsRewriteList(psPath, psText, psNew) {
    sEncoding := "", sError := "", sRead := fsReadExactText(psPath, &sEncoding, &sError)
    if (sError != "" || sRead !== psText)
        return sError != "" ? sError : fsLoc("errSumChanged")
    oInfo := foQueryFile(psPath), sBackupPath := fsBackupSumPath(psPath, oInfo.tModifiedFiletime)
    if !DllCall("MoveFileExW", "Str", fsLongPath(psPath), "Str", fsLongPath(sBackupPath), "UInt", 0)
        return OSError(A_LastError).Message
    if ((sError := fsWriteSumList(psPath, psNew, sEncoding, oInfo.tCreatedFiletime, 0)) != "")   ; modified = now
        DllCall("MoveFileExW", "Str", fsLongPath(sBackupPath), "Str", fsLongPath(psPath), "UInt", 0)   ; the old one comes back
    return sError
}

; Asks about every list of the filter box that does not exist: comment the item out in the box, ignore it this time or
; stop (Rafael, 2026-12-26). Returns false, with nothing changed, when the user cancels.
;   paBases - see faListPaths; psText - output: text of the box without the missing lists.
flAskMissingLists(paBases, &psText) {
    oEdit := oUi.edRules, psText := oEdit.Value, oAnswers := Map()
    fsLeft() => fsRebuildItems(oEdit.Value, true, (poItem) => oAnswers.Has(poItem.iStart) ? "drop" : "")
    for oItem in faMissingLists(oEdit.Value, true, paBases) {
        oAnswers[oItem.iStart] := ""
        lOnlyInclude := oItem.sSign = "+" && !foParseFilterRules(fsLeft()).lIncludes
        oMainWin.Opt("+OwnDialogs")
        sAnswer := MsgBox(fsLoc("askList", fsLoc("boxRules"), oItem.sItem, fsJoinArray(faListPaths(foMakeList(oItem), paBases), "`n"), lOnlyInclude ? fsLoc("askListOnly") : "")
            , sAppName, "YesNoCancel Icon! Default3")
        if (sAnswer = "Cancel")
            return false
        oAnswers[oItem.iStart] := sAnswer = "Yes" ? "comment" : ""
    }
    if !oAnswers.Count
        return true
    psText := fsLeft()
    sBox := fsRebuildItems(oEdit.Value, true, (poItem) => oAnswers.Get(poItem.iStart, ""))
    if (sBox != oEdit.Value)
        oEdit.Value := sBox
    return true
}

; "+" button beside the filter box: include or exclude, then the file.
fShowListMenu(*) {
    oMenu := Menu()
    oMenu.Add(fsLoc("ctxListIn"), (*) => fPickLists("+"))
    oMenu.Add(fsLoc("ctxListOut"), (*) => fPickLists("!+"))
    oUi.btnListAdd.GetPos(&iX, &iY, , &iHeight)
    oMenu.Show(iX, iY + iHeight)
}

; Picks list files and adds them to the filter box: from the base folder when they are inside it, else the whole path.
;   psSign - "+" or "!+".
fPickLists(psSign) {
    aBases := faBaseFolders(), sTypes := "*.txt"
    for sExtension in oExtensionAlgorithms
        sTypes .= ";*." sExtension
    oMainWin.Opt("+OwnDialogs")
    aFiles := FileSelect("M3", aBases.Length ? RTrim(aBases[1], "\") "\" : "", fsLoc(psSign = "+" ? "ctxListIn" : "ctxListOut"), fsLoc("listTypes") " (" sTypes ")")
    if !aFiles.Length
        return
    for sFile in aFiles
        oUi.edRules.Value := fsAddItem(oUi.edRules.Value, psSign, sBody := fsListBody(sFile, aBases))
    fOnRulesEdited()   ; a text list may have wildcards
    fSetStatus(fsLoc("sbListAdded", fsItemText(psSign, sBody)))
}

; Path of a list as written in the filter box: "\sub\list.txt" inside a base folder, whole outside.
;   psPath - full path; paBases - base folders.
fsListBody(psPath, paBases) {
    for sBase in paBases
        if flIsInFolder(psPath, sBase)
            return fsLiteralPattern(SubStr(psPath, StrLen(RTrim(sBase, "\")) + 1))
    return fsLiteralPattern(psPath)
}

; What to confirm in a filter text: its classes and #, and a # at the start of an item, which was a comment up to 1.4.46.
; Returns [{sItem: the item it is in, sRaw, iInItem and iInText: 1-based positions of sRaw, oClass: foReadClass object, or
; "" for an old comment}]. Paths of lists have no wildcards.
;   psText - text of the box; plNoRead - see foParseFilterRules.
faBoxWildcards(psText, plNoRead) {
    aFound := []
    for oItem in faFilterItems(psText, plNoRead)
        if (oItem.sSign != "+" && oItem.sSign != "!+")
            fAddWildcards(aFound, oItem.sItem, oItem.iStart, oItem.sBody, oItem.iBody)
    return aFound
}

; The same for the text of a list.
faListWildcards(psText) {
    aFound := [], iNext := 1
    for sLine in StrSplit(psText, "`n") {
        iLine := iNext, iNext += StrLen(sLine) + 1
        if (!InStr(sLine, "[") && !InStr(sLine, "#")) || !(oLine := foListLine(sLine)) || oLine.lChecksum
            continue
        sItem := Trim(sLine, " `t`r")
        fAddWildcards(aFound, sItem, iLine + InStr(sLine, sItem, true) - 1, oLine.sName, iLine + InStr(sLine, oLine.sName, true) - 1)
    }
    return aFound
}

; Adds what one item has to confirm, see faBoxWildcards. The ones that fsLiteralPattern writes are left out.
;   piItem, piBody - 1-based positions in the text of psItem and of its pattern, psBody.
fAddWildcards(paFound, psItem, piItem, psBody, piBody) {
    if (SubStr(psItem, 1, 1) = "#")
        paFound.Push({sItem: psItem, sRaw: SubStr(psItem, 1, 1 + StrLen(psItem) - 1 - StrLen(LTrim(SubStr(psItem, 2), " `t"))), iInItem: 1, iInText: piItem, oClass: ""})
    for oToken in faPatternTokens(StrReplace(psBody, "/", "\"))
        if (oToken.oClass && !InStr("|[[]|[{]|[#]|", "|" oToken.sRaw "|"))
            paFound.Push({sItem: psItem, sRaw: oToken.sRaw, iInItem: piBody - piItem + oToken.iPos, iInText: piBody + oToken.iPos - 1, oClass: oToken.oClass})
}

; What a character class matches, in words.
;   poClass - foReadClass object.
fsClassText(poClass) {
    sGroup := "", oSeen := Map()
    fsName(psChar) => psChar = " " ? fsLoc("clsSpace") : psChar
    for aMember in poClass.aMembers {
        sMember := aMember[1] = aMember[2] ? fsName(aMember[1]) : fsLoc("clsTo", fsName(aMember[1]), fsName(aMember[2]))
        if !oSeen.Has(StrUpper(sMember))
            oSeen[StrUpper(sMember)] := true, sGroup .= (sGroup = "" ? "" : ", ") sMember
    }
    if poClass.lNegated
        sGroup := fsLoc("clsNot", sGroup)
    if (poClass.iMax = 0)
        return fsLoc("clsNone", sGroup)
    if (poClass.iMin = 1 && poClass.iMax = 1)
        return fsLoc("clsOne", sGroup)
    if (poClass.iMax = -1)
        return fsLoc("clsMin", poClass.iMin, sGroup)
    return poClass.iMin = poClass.iMax ? fsLoc("clsExact", poClass.iMin, sGroup) : fsLoc("clsRange", poClass.iMin, poClass.iMax, sGroup)
}

; "Restart as administrator": saves the settings and reopens the script through UAC with the folders.
fRelaunchAdmin(*) {
    fSaveSettings()
    sArguments := " /restart"   ; see fiFreeShift
    for sFolder in faFolders()
        sArguments .= " " fsQuoteArgument(sFolder)
    sScriptCommand := A_IsCompiled ? fsQuoteArgument(A_ScriptFullPath) : fsQuoteArgument(A_AhkPath) " " fsQuoteArgument(A_ScriptFullPath)
    try Run("*RunAs " sScriptCommand sArguments)
    catch {
        fSetStatus(fsLoc("sbElevationCanceled"))
        return
    }
    ExitApp
}

; Window close: stops the work, saves the settings, detaches the VHDs, exits.
fOnClose(*) {
    if (oApp.lBusy) {
        oMainWin.Opt("+OwnDialogs")
        if (MsgBox(fsLoc("askCloseBusy"), fsLoc("appTitle"), "YesNo Icon?") != "Yes")
            return true
        oApp.lCancel := true
        if IsObject(oApp.oRun)
            fCancelRun()
    }
    ExitApp
}

; OnExit: saves the settings and removes temporary virtual disks and folders.
fOnExitCleanup(*) {
    for iMessage, fHandler in Map(0x6, fOnActivate, 0x100, fOnFolderKeyDown, 0x202, fOnPopupClick)
        OnMessage(iMessage, fHandler, 0)   ; Windows still sends messages while the window is destroyed
    try fSaveSettings()
    if IsObject(oApp.oPool)
        try oApp.oPool.fStop()
    try fCancelRun()
    try CVhd.fDetachAll()
    try C7z.fRemoveTemp()
}

; True when a file exists and is not empty.
flUsableFile(psPath) {
    try return FileGetSize(psPath) > 0
    return false
}

; ----------------------------------------------------------------------------- settings (INI)
; Loads the settings and the password list (the built-in list is written the first time).
fLoadSettings() {
    oApp.sLang := IniRead(sIniPath, "Settings", "Lang", "en") = "pt" ? "pt" : "en"
    oApp.sLang := "en"   ; the interface always starts in English (Portuguese stays in the list)
    oApp.sEngine := IniRead(sIniPath, "Settings", "Engine", "dll") = "exe" ? "exe" : "dll"
    fSetFolders(StrSplit(IniRead(sIniPath, "Settings", "Folder", ""), "|"))
    fLoadRules()
    sGrouping := IniRead(sIniPath, "Settings", "SidecarGrouping", 1)
    oApp.iSidecarGrouping := IsInteger(sGrouping) && sGrouping >= 1 && sGrouping <= 4 ? Integer(sGrouping) : 1
    for aSetting in faCheckboxSettings()
        aSetting[1].Value := Integer(IniRead(sIniPath, "Settings", aSetting[2], aSetting[1].Value))
    oUi.chkIncludeOnline.Value := !Integer(IniRead(sIniPath, "Settings", "SkipOnlineOnly", 1))   ; the INI has the opposite: see fSaveSettings
    if Integer(IniRead(sIniPath, "Settings", "PwdNew", 0))
        oUi.rdoPwdNew.Value := 1
    iOldOutput := IniRead(sIniPath, "Settings", "OutputProfile", "")   ; up to 1.4.20: four outputs, other numbers
    if (IsInteger(iOldOutput) && iOldOutput >= 1 && iOldOutput <= 4)
        oUi.ddlOutput.Value := [1, 3, 4, 6][iOldOutput]   ; used below while OutputFormat is not in the INI
    for aSetting in faListSettings() {
        iValue := Integer(IniRead(sIniPath, "Settings", aSetting[2], aSetting[1].Value))
        if (iValue >= 1)
            try aSetting[1].Value := iValue
    }
    oApp.sSizeLimits := IniRead(sIniPath, "Settings", "ListSizeLimits", oApp.sSizeLimits)
    oApp.lSplitDelete := IniRead(sIniPath, "Settings", "SplitDeletesList", 0) = "1", oApp.lJoinDelete := IniRead(sIniPath, "Settings", "JoinDeletesParts", 0) = "1"
    for aSetting in faTextSettings()
        aSetting[1].Value := IniRead(sIniPath, "Settings", aSetting[2], aSetting[1].Value)
    iMode := IniRead(sIniPath, "Settings", "Mode", 1)
    oApp.iMode := IsInteger(iMode) && iMode >= 1 && iMode <= aModeKeys.Length ? Integer(iMode) : 1
    oUi.aModeButtons[oApp.iMode].Value := 1
    oUi.edPasswords.Value := fsJoinArray(faLoadPasswords(), "`r`n")
    oApp.aExtraExt := [fsNormalizeExtensions(IniRead(sIniPath, "Settings", "ExtraExtensions1", ""))
        , fsNormalizeExtensions(IniRead(sIniPath, "Settings", "ExtraExtensions2", ""))]
    oApp.sSidecarAlgorithm := IniRead(sIniPath, "Settings", "SidecarAlgorithm", "SHA256")
    if !oAlgorithms.Has(oApp.sSidecarAlgorithm)
        oApp.sSidecarAlgorithm := "SHA256"
    fApplyExtraExtensions()
    fSetDisplayFormat()
    fLoadHistory()
}

; Fills both filter boxes from the INI, as they were typed. Up to 1.4.42 the line breaks were saved as "|", which
; separates items too, so those texts load in one line and mean the same.
fLoadRules() {
    for aBox in [[oUi.edRules, "Rules"], [oUi.edInnerRules, "InnerRules"]]
        if ((sPacked := IniRead(sIniPath, "Settings", aBox[2], "")) != "")   ; none: the default text stays
            aBox[1].Value := fsUnpackLines(sPacked)
    fOnRulesEdited()   ; saved filters with a [ or # are confirmed again
}

; Text of several lines as one INI value, and back, unchanged: "<n>" is a line break and "<<" a "<", which no file
; name has. "<b>" and "<e>" at the ends keep the INI functions from trimming spaces and quotes.
fsPackLines(psText) => "<b>" StrReplace(StrReplace(StrReplace(psText, "`r"), "<", "<<"), "`n", "<n>") "<e>"
fsUnpackLines(psPacked) {
    if (SubStr(psPacked, 1, 3) = "<b>")
        psPacked := SubStr(psPacked, 4)
    if (SubStr(psPacked, -3) = "<e>")
        psPacked := SubStr(psPacked, 1, -3)
    return StrReplace(StrReplace(StrReplace(psPacked, "<<", Chr(1)), "<n>", "`r`n"), Chr(1), "<")
}

faCheckboxSettings() => [[oUi.chkHideInvalid, "HideInvalid"], [oUi.chkHideOk, "HideOk"], [oUi.chkListNoSums, "ListNoChecksum"], [oUi.chkListMissing, "ListMissingFiles"], [oUi.chkCloudSum, "UseCloudMd5"], [oUi.chkFollowDir, "FollowFolderLinks"], [oUi.chkFollowFile, "FollowFileLinks"], [oUi.chkIgnoreOutside, "IgnoreOutsideLinks"], [oUi.chkIgnoreFileLinks, "IgnoreFileLinks"], [oUi.chkDebugLog, "DebugLog"], [oUi.chkRecurse, "Recurse"], [oUi.chkInclFolders, "IncludeFolders"], [oUi.chkIntegrity, "TestIntegrity"]
    , [oUi.chkVerifyInternal, "VerifyInternal"], [oUi.chkVerifyExternal, "VerifyExternal"], [oUi.chkEncryptNames, "EncryptNames"]
    , [oUi.chkInternalSum, "InternalChecksum"], [oUi.chkExternalSum, "ExternalChecksum"]]
faListSettings() => [[oUi.ddlDateMode, "DateMode"], [oUi.ddlOriginal, "OriginalAction"], [oUi.ddlHardLinks, "HardLinks"], [oUi.ddlTempMode, "TempMode"]
    , [oUi.ddlJobs, "Jobs"], [oUi.ddlScanJobs, "ScanJobs"], [oUi.ddlScanOrder, "ScanOrder"], [oUi.ddlOutput, "OutputFormat"], [oUi.ddlAlgorithm, "Algorithm"], [oUi.ddlSizeBase, "SidecarSizeBase"]
    , [oUi.ddlHistory, "PathHistoryLimit"], [oUi.ddlUnits, "SizeUnits"], [oUi.ddlNumbers, "NumberFormat"]]
faTextSettings() => [[oUi.edParallel, "ParallelUpTo"], [oUi.edMinSize, "SidecarMin"], [oUi.edMaxSize, "SidecarMax"]
    , [oUi.edScanMin, "ScanSizeMin"], [oUi.edScanMax, "ScanSizeMax"], [oUi.edScanParallel, "ScanParallelUpTo"]]

; Saves the settings (the new password typed for recompression is never saved).
fSaveSettings() {
    IniWrite(oApp.sLang, sIniPath, "Settings", "Lang")
    IniWrite(oApp.sEngine, sIniPath, "Settings", "Engine")
    IniWrite(oApp.xScaleSaved, sIniPath, "Settings", "UiScale")
    IniWrite(fsJoinArray(faFolders(), "|"), sIniPath, "Settings", "Folder")
    IniWrite(fsPackLines(oUi.edRules.Value), sIniPath, "Settings", "Rules")
    IniWrite(fsPackLines(oUi.edInnerRules.Value), sIniPath, "Settings", "InnerRules")
    IniWrite(oApp.iSidecarGrouping, sIniPath, "Settings", "SidecarGrouping")
    IniWrite(oApp.sSizeLimits, sIniPath, "Settings", "ListSizeLimits")
    IniWrite(oApp.lSplitDelete, sIniPath, "Settings", "SplitDeletesList")
    IniWrite(oApp.lJoinDelete, sIniPath, "Settings", "JoinDeletesParts")
    for aSetting in faCheckboxSettings()
        IniWrite(aSetting[1].Value, sIniPath, "Settings", aSetting[2])
    IniWrite(!oUi.chkIncludeOnline.Value, sIniPath, "Settings", "SkipOnlineOnly")   ; the box said "Skip" up to 1.4.44; same INI for every version
    IniWrite(oUi.rdoPwdNew.Value, sIniPath, "Settings", "PwdNew")
    IniWrite(oApp.iMode, sIniPath, "Settings", "Mode")
    IniWrite(oApp.aExtraExt[1], sIniPath, "Settings", "ExtraExtensions1")
    IniWrite(oApp.aExtraExt[2], sIniPath, "Settings", "ExtraExtensions2")
    IniWrite(oApp.sSidecarAlgorithm, sIniPath, "Settings", "SidecarAlgorithm")
    for aSetting in faListSettings()
        IniWrite(aSetting[1].Value, sIniPath, "Settings", aSetting[2])
    for aSetting in faTextSettings()
        IniWrite(aSetting[1].Value, sIniPath, "Settings", aSetting[2])
    fSaveWindowPlacement()
    fSavePasswords()
}

; Saves the main window's state (maximized or not) and its normal (restored) rectangle, read with
; GetWindowPlacement so the size before maximizing is kept. Nothing is saved before the window is shown.
fSaveWindowPlacement() {
    if !DllCall("IsWindowVisible", "Ptr", oMainWin.Hwnd)
        return
    oPlacement := Buffer(44, 0)                                  ; WINDOWPLACEMENT
    NumPut("UInt", 44, oPlacement, 0)
    if !DllCall("GetWindowPlacement", "Ptr", oMainWin.Hwnd, "Ptr", oPlacement)
        return
    iShowCmd := NumGet(oPlacement, 8, "UInt"), iFlags := NumGet(oPlacement, 4, "UInt")
    ; maximized, or minimized from a maximized window (WPF_RESTORETOMAXIMIZED)
    lMaximized := iShowCmd = 3 || (iShowCmd = 2 && (iFlags & 0x2))
    iLeft := NumGet(oPlacement, 28, "Int"), iTop := NumGet(oPlacement, 32, "Int")
    ; opened aside from another window and not moved since: without it, or each time would add up
    iShift := iLeft = oApp.iPlacedLeft && iTop = oApp.iPlacedTop ? oApp.iPlacedShift : 0
    sRect := iLeft - iShift "," iTop - iShift "," NumGet(oPlacement, 36, "Int") - iShift "," NumGet(oPlacement, 40, "Int") - iShift
    IniWrite(lMaximized ? 1 : 0, sIniPath, "Settings", "WindowMaximized")
    IniWrite(sRect, sIniPath, "Settings", "WindowRect")
    IniWrite(oApp.iFolderGrown, sIniPath, "Settings", "WindowGrown")   ; part of the height that the folder field added
}

; Shows the main window (created hidden at the default size) as it was last closed. The saved normal
; rectangle is used only when its title bar still falls on a monitor and it is not tiny; otherwise
; the default size stays, centered.
fRestoreWindowPlacement() {
    lMaximized := IniRead(sIniPath, "Settings", "WindowMaximized", 0) = "1"
    aRect := StrSplit(IniRead(sIniPath, "Settings", "WindowRect", ""), ",")
    oPlacement := Buffer(44, 0)                                  ; WINDOWPLACEMENT
    NumPut("UInt", 44, oPlacement, 0)
    DllCall("GetWindowPlacement", "Ptr", oMainWin.Hwnd, "Ptr", oPlacement)
    lValid := aRect.Length = 4
    for sValue in aRect
        lValid := lValid && IsInteger(Trim(sValue))
    if lValid {
        iLeft := Integer(aRect[1]), iTop := Integer(aRect[2]), iRight := Integer(aRect[3]), iBottom := Integer(aRect[4])
        lValid := iRight - iLeft >= 400 && iBottom - iTop >= 300
    }
    if lValid {   ; the title bar strip (top 30 px, inset) must be on some monitor
        oStrip := Buffer(16, 0)
        NumPut("Int", iLeft + 40, "Int", iTop, "Int", Max(iLeft + 41, iRight - 40), "Int", iTop + 30, oStrip)
        lValid := DllCall("MonitorFromRect", "Ptr", oStrip, "UInt", 0, "Ptr") != 0   ; MONITOR_DEFAULTTONULL
    }
    if (lValid && IsInteger(sGrown := IniRead(sIniPath, "Settings", "WindowGrown", 0)))
        oApp.iFolderGrown := Max(0, Integer(sGrown))
    if lValid {
        iShift := lMaximized ? 0 : fiFreeShift(iLeft, iTop)
        oApp.iPlacedShift := iShift, oApp.iPlacedLeft := iLeft + iShift, oApp.iPlacedTop := iTop + iShift
        NumPut("Int", iLeft + iShift, "Int", iTop + iShift, "Int", iRight + iShift, "Int", iBottom + iShift, oPlacement, 28)
    }
    NumPut("UInt", lMaximized ? 3 : 1, oPlacement, 8)            ; SW_SHOWMAXIMIZED / SW_SHOWNORMAL
    NumPut("UInt", 0, oPlacement, 4)
    if !lValid && !lMaximized {
        oMainWin.Show("Center")
        return
    }
    if !DllCall("SetWindowPlacement", "Ptr", oMainWin.Hwnd, "Ptr", oPlacement)
        oMainWin.Show(lMaximized ? "Maximize" : "Center")
}

; Distance, in pixels to the right and down, at which a window does not cover another ArchiveRepacker window
; exactly: 0 when none is at that position (a maximized one does not count).
fiFreeShift(piLeft, piTop) {
    for sArgument in A_Args
        if (sArgument = "/restart")   ; as administrator: takes the place of the window that is closing
            return 0
    oTaken := Map(), oPlacement := Buffer(44, 0), NumPut("UInt", 44, oPlacement)   ; WINDOWPLACEMENT
    for hWnd in WinGetList(fsLoc("appTitle") " ahk_class AutoHotkeyGUI")
        if (hWnd != oMainWin.Hwnd && InStr(WinGetTitle(hWnd), fsLoc("appTitle")) = 1
            && DllCall("GetWindowPlacement", "Ptr", hWnd, "Ptr", oPlacement) && NumGet(oPlacement, 8, "UInt") != 3)   ; SW_SHOWMAXIMIZED
            oTaken[NumGet(oPlacement, 28, "Int") "," NumGet(oPlacement, 32, "Int")] := true
    iShift := 0
    while (iShift < 300 && oTaken.Has(piLeft + iShift "," piTop + iShift))
        iShift += 30
    return iShift
}

; Reads [Passwords] (keys 01, 02...; duplicates removed); writes the built-in list when empty.
faLoadPasswords() {
    aLines := faReadIniPasswords()
    lChanged := false
    ; initial list, applied once: its lines first, exactly as written, then the other lines without
    ; the passwords that the initial lines already hold
    if (Integer(IniRead(sIniPath, "Settings", "InitialPasswords", 0)) < iInitialPasswordsVersion) {
        oInitial := Map()
        for sPassword in faParseLines(aDefaultPasswordLines)
            oInitial[sPassword] := true
        aMerged := aDefaultPasswordLines.Clone()
        for sLine in aLines {
            aParts := faTrimmedParts(sLine), aRest := []
            for sPassword in aParts
                if !oInitial.Has(sPassword)
                    aRest.Push(StrReplace(sPassword, "|", "\|"))
            if (aRest.Length = aParts.Length)
                aMerged.Push(sLine)
            else if aRest.Length
                aMerged.Push(fsJoinArray(aRest, " | "))
        }
        aLines := aMerged
        try IniWrite(iInitialPasswordsVersion, sIniPath, "Settings", "InitialPasswords")
        lChanged := true
    }
    ; passwords that the presumed list already tries are not kept in the box
    oPresumed := Map()
    for sPassword in faPresumedPasswords()
        oPresumed[sPassword] := true
    aKept := []
    for sLine in aLines {
        aParts := [], lDropped := false
        for sPassword in faTrimmedParts(sLine) {
            if oPresumed.Has(sPassword)
                lDropped := true
            else
                aParts.Push(StrReplace(sPassword, "|", "\|"))
        }
        if !lDropped {
            aKept.Push(sLine)
            continue
        }
        lChanged := true
        if aParts.Length
            aKept.Push(fsJoinArray(aParts, " | "))
    }
    if lChanged
        fWritePasswords(aKept)
    oApp.aPasswords := faParseLines(aKept)
    oApp.sPasswordLines := fsJoinArray(aKept, "`n")
    return aKept
}

; Built-in presumed passwords, tried after the name password and the list (Rafael, 2026-11-28):
; 1, 12 ... 1234567890; odd 13 ... 13579; even 2 ... 24680; 1357924680, 2468013579; a ... abcdef;
; 123abc, abc123, abcd1234, 1234abcd; every one with letters also in UPPER case and Capitalized;
; years from the current one down to 2000. No duplicates (case-sensitive).
faPresumedPasswords() {
    static aList := ""
    if IsObject(aList)
        return aList
    aList := [], oSeen := Map()
    oSeen.CaseSense := true
    fAdd(sPassword) {
        if !oSeen.Has(sPassword)
            oSeen[sPassword] := true, aList.Push(sPassword)
    }
    fAddCased(sPassword) {   ; lower, UPPER, Capitalized (first letter only)
        fAdd(sPassword), fAdd(StrUpper(sPassword))
        Loop Parse sPassword {
            if IsAlpha(A_LoopField) {
                fAdd(SubStr(sPassword, 1, A_Index - 1) StrUpper(A_LoopField) SubStr(sPassword, A_Index + 1))
                break
            }
        }
    }
    sDigits := "1234567890"
    Loop 10
        fAdd(SubStr(sDigits, 1, A_Index))
    for sSequence in ["13579", "24680"]
        Loop 5
            fAdd(SubStr(sSequence, 1, A_Index))
    fAdd("1357924680"), fAdd("2468013579")
    sLetters := "abcdef"
    Loop 6
        fAddCased(SubStr(sLetters, 1, A_Index))
    for sMixed in ["123abc", "abc123", "abcd1234", "1234abcd"]
        fAddCased(sMixed)
    iYear := Integer(A_YYYY)
    while (iYear >= 2000)
        fAdd(String(iYear)), iYear--
    return aList
}

; Lines of the password box saved in [Passwords] (keys 01, 02...; a line may hold "a | b").
faReadIniPasswords() {
    aLines := []
    sSection := ""
    try sSection := IniRead(sIniPath, "Passwords")
    Loop Parse sSection, "`n", "`r" {
        iEqual := InStr(A_LoopField, "=")
        if (iEqual > 1 && Trim(sLine := SubStr(A_LoopField, iEqual + 1)) != "")
            aLines.Push(Trim(sLine))
    }
    return aLines
}

; Writes the lines of the password box to [Passwords] (keys 01, 02...).
fWritePasswords(paLines) {
    try IniDelete(sIniPath, "Passwords")
    if !paLines.Length
        return
    iWidth := Max(2, StrLen(paLines.Length))
    sSection := ""
    for iIndex, sLine in paLines
        sSection .= Format("{:0" iWidth "}", iIndex) "=" sLine "`n"
    try IniWrite(RTrim(sSection, "`n"), sIniPath, "Passwords")
}

; Reads the password box into oApp.aPasswords and saves its lines when they changed.
fSavePasswords() {
    aLines := faPasswordBoxLines()
    oApp.aPasswords := faParseLines(aLines)
    sJoined := fsJoinArray(aLines, "`n")
    if !(sJoined == oApp.sPasswordLines)
        fWritePasswords(aLines), oApp.sPasswordLines := sJoined
}

; Non-empty lines of the password box, trimmed.
faPasswordBoxLines() {
    aLines := []
    Loop Parse oUi.edPasswords.Value, "`n", "`r"
        if (Trim(A_LoopField) != "")
            aLines.Push(Trim(A_LoopField))
    return aLines
}

; Passwords of box lines, in order, without duplicates (case-sensitive).
faParseLines(paLines) {
    aPasswords := [], oSeen := Map()
    for sLine in paLines
        for sPassword in faTrimmedParts(sLine)
            if !oSeen.Has(sPassword)
                oSeen[sPassword] := true, aPasswords.Push(sPassword)
    return aPasswords
}

; The passwords of one line: split at "|" ("\|" = literal), spaces around each one removed, empty ones dropped.
faTrimmedParts(psLine) {
    aParts := []
    for sPart in faSplitPasswordLine(psLine)
        if ((sPart := Trim(sPart)) != "")
            aParts.Push(sPart)
    return aParts
}

; Splits one line of the password box at "|"; "\|" stands for a literal "|" (no other escapes).
faSplitPasswordLine(psLine) {
    aParts := [], sCurrent := "", iPos := 1, iLength := StrLen(psLine)
    while (iPos <= iLength) {
        sChar := SubStr(psLine, iPos, 1)
        if (sChar = "\" && SubStr(psLine, iPos + 1, 1) = "|")
            sCurrent .= "|", iPos += 2
        else if (sChar = "|")
            aParts.Push(sCurrent), sCurrent := "", iPos++
        else
            sCurrent .= sChar, iPos++
    }
    aParts.Push(sCurrent)
    return aParts
}

; Adds a password found in a file name to the list (box and INI) when neither the list nor the
; presumed list holds it yet (presumed ones are tried anyway and would be dropped from the box at
; the next start).
;   psPassword - password. Returns true when it was added.
flAddPassword(psPassword) {
    for sPassword in oApp.aPasswords
        if (sPassword == psPassword)
            return false
    for sPassword in faPresumedPasswords()
        if (sPassword == psPassword)
            return false
    sText := oUi.edPasswords.Value
    oUi.edPasswords.Value := sText (sText = "" || SubStr(sText, -1) = "`n" ? "" : "`r`n") StrReplace(psPassword, "|", "\|")
    fSavePasswords()
    return true
}

; ----------------------------------------------------------------------------- scan
; "Scan" button: walks the folder, groups volume sets, inspects every archive and fills the grid.
fDoScan(*) {
    aErrors := [], iInside := 0
    aRoots := faScanRoots(aErrors, &iInside)
    if !aRoots.Length {
        fSetStatus(aErrors.Length ? aErrors[1] : fsLoc("errEnterFolder"))
        return
    }
    oScanSizes := foScanSizeRange()
    if !oScanSizes {
        fSetStatus(fsLoc("errScanSize"))
        return
    }
    if !flConfirmFilters() {
        fSetStatus(fsLoc("sbConfirmCanceled"))
        return
    }
    aRootPaths := []
    for oRoot in aRoots
        aRootPaths.Push(oRoot.sPath)
    if !flAskMissingLists(aRootPaths, &sRules) {
        fSetStatus(fsLoc("sbConfirmCanceled"))
        return
    }
    oApp.oScanSizes := oScanSizes
    fSavePasswords()
    fSaveSettings()
    oApp.aRoots := aRoots
    fAddToHistory()
    sRoots := ""
    for oRoot in aRoots
        sRoots .= (A_Index > 1 ? " + " : "") oRoot.sPath
    fDebug("SCAN " sRoots " | mode " oApp.iMode " | size " oScanSizes.iMin ".." oScanSizes.iMax " | subfolders " oUi.chkRecurse.Value
        . " | follow folder links " oUi.chkFollowDir.Value " | follow file links " oUi.chkFollowFile.Value " | ignore links outside " oUi.chkIgnoreOutside.Value " | ignore file links " oUi.chkIgnoreFileLinks.Value " | integrity " oUi.chkIntegrity.Value
        . " | include online-only " oUi.chkIncludeOnline.Value " | cloud MD5 " oUi.chkCloudSum.Value " | internal check " oUi.chkVerifyInternal.Value " | external check " oUi.chkVerifyExternal.Value " | " oApp.aPasswords.Length " passwords")
    fDebugVersions()
    oApp.aRows := []
    oApp.oSumCache := Map(), oApp.oListCache := Map()
    oApp.oRules := foParseFilterRules(sRules)
    fLoadFilterLists(oApp.oRules, aRootPaths, aErrors)
    oApp.iSumDatesFixed := 0, oApp.iSumLinksMade := 0, oApp.iSumUnified := 0, oApp.iSumsOnline := 0
    oApp.aLinkFolders := [], oApp.iLinksSkipped := 0
    oApp.oOutsideLinks := Map(), oApp.oOutsideLinks.CaseSense := false   ; links ignored by the scan
    oApp.oIgnoredLinks := Map(), oApp.oIgnoredLinks.CaseSense := false
    fForgetOutsideFolders()
    fForgetDriveFolders()
    fClearGrid()
    fRemoveGroups()
    fSetBusy(true)
    CTaskbarProgress.fBusy(oMainWin.Hwnd)   ; listing: no total yet
    fDebug("filters: " oApp.oRules.aInclude.Length " include, " oApp.oRules.aExclude.Length " exclude, " oApp.oRules.aNoRead.Length " do not read, "
        . oApp.oRules.aListIn.Length " include list(s), " oApp.oRules.aListOut.Length " exclude list(s)")
    iStep := iScanStart := A_TickCount
    try {
        ; every folder is listed first (a file that several lists name is one row); then they are read one at a time
        oFound := {aArchives: [], oChecksumFiles: Map(), aOthers: []}, oFound.oChecksumFiles.CaseSense := false
        oVisited := Map()
        for oRoot in aRoots
            fFindArchives(oRoot.sPath, oUi.chkRecurse.Value, aErrors, oFound, oVisited)
        if oApp.lCancel {
            fSetStatus(fsLoc("sbCanceled"))
            return
        }
        iStep := fiDebugStep("folders listed: " oFound.aArchives.Length " file(s), " oFound.aOthers.Length " other(s), checksum files in " oFound.oChecksumFiles.Count " folder(s)", iStep)
        if (oApp.iMode = iAnyFileMode) {
            fCollectSummedFiles(oFound, aErrors)
            iStep := fiDebugStep("checksum files read and compared: " oFound.aArchives.Length " file(s) to list", iStep)
            if oApp.lCancel {
                fSetStatus(fsLoc("sbCanceled"))
                return
            }
        }
        oOptions := foScanOptions()
        iTotal := oFound.aArchives.Length
        ; every row first, in the order of the folders: the size of the whole work is known before it starts
        for iIndex, oArchive in oFound.aArchives {
            if oApp.lCancel {
                oApp.aRows := []
                fSetStatus(fsLoc("sbCanceled"))
                return
            }
            fShowProgress(fsLoc("sbPreparing", iIndex, iTotal, fsShownPath(oArchive.sPath)))
            oApp.aRows.Push(foNewRow(oArchive, oFound.oChecksumFiles))
        }
        aGroups := faRowsByFolder(oApp.aRows), oApp.aRows := []
        for oGroup in aGroups
            for oRow in oGroup.aRows
                oApp.aRows.Push(oRow), oRow.iIndex := oApp.aRows.Length
        iStep := fiDebugStep("rows prepared: " oApp.aRows.Length, iStep)
        oUi.lv.Opt("+Count" oApp.aRows.Length)
        sContentRead := fsInspectRows(oApp.aRows, oOptions, true)
        iStep := fiDebugStep("files inspected" (sContentRead = "" ? "" : ":" sContentRead), iStep)
        CTaskbarProgress.fBusy(oMainWin.Hwnd)
        fSetStatus(fsLoc("sbLookingDup"))
        iDuplicates := oApp.lCancel ? 0 : fiDetectDuplicates()
        iRepacked := oApp.lCancel ? 0 : fiDetectRepacked()
        iStep := fiDebugStep("duplicates: " iDuplicates ", already recompressed: " iRepacked, iStep)
        fSetStatus(fsLoc("sbArranging"))
        if oUi.chkHideOk.Value   ; rows that turned out OK leave the list
            fRebuildGrid()
        else {
            fListOrder()
            fApplyColumnLayout()
            fApplyGrouping()
        }
        iStep := fiDebugStep("grid arranged: " oUi.lv.GetCount() " line(s)", iStep)
        iLinked := 0, iListed := 0
        for oRow in oApp.aRows
            if !oRow.lRemoved
                iLinked += oRow.iLinks > 1, iListed++
        if (oApp.iMode = 1)
            sSummary := fsLoc(oApp.lCancel ? "sbScanStopped" : "sbScanDone", iListed, fiCountRows("lPending"), fiCountRows("lCandidate"))
        else if (oApp.iMode = iAnyFileMode)
            sSummary := (oApp.lCancel ? fsLoc("sbCanceled") " " : "") fsSumScanSummary()
        else {
            iWithSignature := 0, iSignedNoDate := 0, iMetaOnly := 0, iNoDate := 0
            for oRow in oApp.aRows
                if oRow.lRemoved
                    continue
                else if oRow.tSigned
                    iWithSignature++
                else if oRow.iSignatures
                    iSignedNoDate++
                else if ftNewest(oRow)
                    iMetaOnly++
                else
                    iNoDate++
            sSummary := (oApp.lCancel ? fsLoc("sbCanceled") " " : "") fsLoc("sbSigScanDone", iListed, iWithSignature, iSignedNoDate, iMetaOnly, iNoDate)
        }
        fSetStatus(sSummary (iLinked ? fsLoc("sbScanLinks", iLinked) : "") (iDuplicates ? fsLoc("sbScanDup", iDuplicates) : "")
            . (iRepacked ? fsLoc("sbScanRepacked", iRepacked) : "")
            . (oApp.iSumDatesFixed ? fsLoc("sbScanSumDates", oApp.iSumDatesFixed) : "")
            . (oApp.iSumLinksMade ? fsLoc("sbScanSumLinks", oApp.iSumLinksMade) : "")
            . (oApp.iSumUnified ? fsLoc("sbScanSumUnified", oApp.iSumUnified) : "")
            . ((iOnline := fiCountOnline() + oApp.iSumsOnline) ? fsLoc("sbScanOnline", iOnline) : "")
            . (oApp.iMode != iAnyFileMode && (iCloud := fiCountRows("lCloudSum")) ? fsLoc("sbCloudSums", iCloud) : "")
            . (oApp.iLinksSkipped ? fsLoc("sbScanLinkSkipped", oApp.iLinksSkipped) : "")
            . (oApp.oOutsideLinks.Count ? fsLoc("sbScanLinkOutside", oApp.oOutsideLinks.Count) : "")
            . (oApp.oIgnoredLinks.Count ? fsLoc("sbScanLinksIgnored", oApp.oIgnoredLinks.Count) : "")
            . (iInside ? fsLoc("sbFoldersInside", iInside) : "") sContentRead)
    } finally {
        fSetBusy(false)
        fDebug("SCAN END" (oApp.lCancel ? " (canceled)" : "") " | " (A_TickCount - iScanStart) " ms in all | " aErrors.Length " error(s)")
    }
    fShowErrors(aErrors)
}

; Folders to scan, from the field: [{sPath: normalized folder, sRealPath: real place, "" when unknown}]. The same
; folder counts once and, with "Include subfolders", so does a folder inside another one of the list.
;   paErrors - output: folders that cannot be scanned; piInside - output: folders left to the one they are in.
faScanRoots(paErrors, &piInside) {
    aAll := [], aRoots := [], piInside := 0, sError := ""
    for sFolder in faFolders() {
        if ((sRoot := fsNormalizeRoot(sFolder, &sError)) = "")
            paErrors.Push(sError)
        else
            aAll.Push({sPath: sRoot, sRealPath: foLinkTarget(sRoot).sRealPath})
    }
    fsPlace(poRoot) => poRoot.sRealPath != "" ? poRoot.sRealPath : poRoot.sPath
    for iIndex, oRoot in aAll {
        lInside := false
        for iOther, oOther in aAll
            if (iOther != iIndex && (fsPlace(oRoot) = fsPlace(oOther) ? iOther < iIndex
                    : oUi.chkRecurse.Value && flIsInFolder(fsPlace(oRoot), fsPlace(oOther))))
                lInside := true
        if lInside
            piInside++
        else
            aRoots.Push(oRoot)
    }
    return aRoots
}

; Scanned folder that holds a path (the deepest one), "" when it is outside all of them.
fsRootOf(psPath) {
    sFound := ""
    for oRoot in oApp.aRoots
        if (StrLen(oRoot.sPath) > StrLen(sFound) && flIsInFolder(psPath, oRoot.sPath))
            sFound := oRoot.sPath
    return sFound
}

; Place of a scanned folder in the list of the scan (0 = not there).
fiRootPosition(psRoot) {
    for iIndex, oRoot in oApp.aRoots
        if (oRoot.sPath = psRoot)
            return iIndex
    return 0
}

; Text of the column "Scanned folder".
fsRootText(poRow) => SubStr(poRow.sRoot, -1) = ":" ? poRow.sRoot "\" : poRow.sRoot

; Inspects rows folder by folder, each one with its own progress. Same parameters and result as
; foInspectFolderRows, but for the text about the bytes read ("" when none).
fsInspectRows(paRows, poOptions, plScan) {
    aPools := [], oApp.oReads := Map()
    for oGroup in faRowsByFolder(paRows) {
        fEnterFolder(oGroup.sRoot)
        aPools.Push(foInspectFolderRows(oGroup.aRows, poOptions, plScan, oGroup.sRoot))
    }
    oApp.sStage := "", oApp.sStageRoot := "", oApp.oReads := Map()
    return fsReadSummary(aPools)
}

; Text for the end of a scan or check: files not read again, bytes read, time and speed, all folders together ("" when none).
;   paPools - CScanPool objects, ended.
fsReadSummary(paPools) {
    iBytes := 0, iMs := 0, iLow := 0, iHigh := 0, iReused := 0, iReusedBytes := 0, iShared := 0, iSharedBytes := 0
    for oPool in paPools {
        iReused += oPool.iReused, iReusedBytes += oPool.iReusedBytes, iShared += oPool.iShared, iSharedBytes += oPool.iSharedBytes
        if oPool.iBytesRead {
            iBytes += oPool.iBytesRead, iMs += Max(1, oPool.iLastTick - oPool.iFirstTick)
            iLow := iLow ? Min(iLow, oPool.iLimit) : oPool.iLimit, iHigh := Max(iHigh, oPool.iLimit)
        }
    }
    return (iReused ? fsLoc("sbHashesReused", fsFormatNumber(iReused), fsFormatBytes(iReusedBytes)) : "") (iShared ? fsLoc("sbHashesShared", fsFormatNumber(iShared), fsFormatBytes(iSharedBytes)) : "") (!iBytes ? "" : fsLoc("sbContentRead", fsFormatBytes(iBytes), fsFormatNumber(iMs / 1000, 1), fsFormatBytes(iBytes * 1000 // iMs)
        , iLow = iHigh ? iLow : iLow "–" iHigh))
}

; Inspects rows in the order of the "Order" list and reads their content (hashes, integrity tests) in up to
; fiScanJobs() parallel jobs (files over the "up to" size: one at a time). With one job each row is finished before the next one starts, so a hard disk is
; never asked for two files at a time. Returns the CScanPool, ended.
; Rows of a scan not reached because of Cancel are marked as removed.
;   paRows - rows of one scanned folder (psRoot); poOptions - foScanOptions(); plScan - true: new rows, added to the grid; false: retest.
foInspectFolderRows(paRows, poOptions, plScan, psRoot) {
    aOrder := faInOrder(paRows), iPlanned := 0
    for iIndex, oRow in aOrder {
        if oApp.lCancel
            break
        fShowProgress(fsLoc("sbPreparing", iIndex, aOrder.Length, fsShownPath(oRow.sPath)))
        iPlanned += fiPlanRow(oRow, poOptions, plScan)
    }
    oPool := oApp.oPool := CScanPool(fiScanJobs(psRoot), iPlanned, aOrder.Length)
    iReached := 0, iLayoutTick := 0, iLayoutCost := 0
    lQuiet := aOrder.Length > 1000   ; long lists: the grid is painted 2.5 times a second, not after every line (half of the time of a line)
    if lQuiet
        oUi.lv.Opt("-Redraw"), SetTimer(fPaintGrid, 400)
    try {
        for iIndex, oRow in aOrder {
            if oApp.lCancel
                break
            sRelPath := fsShownPath(oRow.sPath)
            fShowProgress(plScan ? fsLoc("sbInspecting", iIndex, aOrder.Length, sRelPath) : fsLoc("sbRetesting", sRelPath))
            if !plScan
                fResetRow(oRow)
            iReached := iIndex
            fInspectRow(oRow, poOptions)
            if plScan
                fAddGridRow(oRow)
            else
                fUpdateGridRow(oRow)
            if !oRow.iTasks
                oPool.fRowDone(oRow)
            if (oPool.iLimit = 1)
                oPool.fDrain()
            else
                oPool.fPump()
            ; fitting the columns measures every row: at most once a second, and 5 % of the time
            if (iIndex = 1 || A_TickCount - iLayoutTick > Max(1000, 20 * iLayoutCost)) {
                iStart := A_TickCount
                fApplyColumnLayout()
                iLayoutTick := A_TickCount, iLayoutCost := iLayoutTick - iStart
            }
        }
        oPool.fDrain()
    } finally {
        if lQuiet
            SetTimer(fPaintGrid, 0), oUi.lv.Opt("+Redraw")
        oPool.fStop()
        oApp.oPool := ""
    }
    if plScan
        while (iReached < aOrder.Length)
            aOrder[++iReached].lRemoved := true
    return oPool
}

; Rows (or any objects with sPath and iSize) in the order in which their content is read:
;   piOrder - item of the "Order" list: 1 smallest first, 2 largest first (whole set for volumes; same size: as they
;   came), 3 natural (with several scanned folders, always one folder after the other): folder by folder, name by name, as the file system lists them.
faInOrder(paRows, piOrder := 0) {
    iOrder := piOrder ? piOrder : oUi.ddlScanOrder.Value
    sKeys := "", aSorted := []
    for iIndex, oRow in paRows {
        iSize := Max(oRow.iSize, 0)
        if (oApp.aRoots.Length > 1)   ; one scanned folder after the other
            sKeys .= Format("{:06}|", fiRootPosition(oRow.HasOwnProp("sRoot") ? oRow.sRoot : fsRootOf(oRow.sPath)))
        sKeys .= (iOrder = 3 ? StrReplace(StrUpper(oRow.sPath), "\", Chr(1)) : Format("{:020}", iOrder = 2 ? 10 ** 18 - iSize : iSize))
            . Format("|{:010}`n", iIndex)
    }
    Loop Parse Sort(RTrim(sKeys, "`n"), "C"), "`n"
        if (A_LoopField != "")
            aSorted.Push(paRows[Integer(LTrim(SubStr(A_LoopField, -10), "0"))])
    return aSorted
}

; Row indexes of the checked grid lines, in the order of the "Order" list.
faCheckedInOrder() {
    aRows := [], aIndexes := []
    for iIndex in faCheckedIndexes()
        aRows.Push(oApp.aRows[iIndex])
    for oRow in faInOrder(aRows)
        aIndexes.Push(oRow.iIndex)
    return aIndexes
}

; Bytes that the scan will read for a row (iPlan), for the progress: its hashes and tests, plus a small fixed
; part for the inspection itself. Its checksums are looked up here, once.
;   plFind - false keeps the checksums that the row already has (retest).
fiPlanRow(poRow, poOptions, plFind) {
    iPlan := 65536
    poRow.iCredited := 0, poRow.iTasks := 0
    if (!poRow.lMissing && poRow.sLinkState = "" && !flSkipOnline(poRow.iAttr, poRow.sPath)) {
        if poOptions.lVerifyExternal {
            if plFind
                fFindSums(poRow), poRow.lSumsFound := true
            if poRow.aSums.Length
                iPlan += fiBytesToHash(poRow.sPath, poRow.iAttr, poRow.aSums, poRow.aParts.Length = 1 ? poRow.iSize : foQueryFile(poRow.sPath).iSize, true, poRow.sFileId)
            oParts := Map()
            for oSum in poRow.aPartSums
                if !oParts.Has(oSum.sPart)
                    oParts[oSum.sPart] := true, oInfo := foQueryFile(oSum.sPart), iPlan += fiBytesToHash(oSum.sPart, oInfo.iAttr, poRow.aPartSums, oInfo.iSize, true, foLinkInfo(oSum.sPart).sId)
        }
        if (oApp.iMode = 1)
            iPlan += Max(0, poRow.iSize) * (!!poOptions.lIntegrity + !!poOptions.lVerifyInternal)
    }
    return poRow.iPlan := iPlan
}

; Bytes to read for the hashes of a file: none when all its entries are answered by the MD5 of the cloud.
;   paSums - entries (those of other volumes are ignored); piSize - size of the file; plReuse - known hashes count
;   (an estimate: fQueueSums is the one that looks whether the file changed); psFileId - sId of foLinkInfo.
fiBytesToHash(psPath, piAttributes, paSums, piSize, plReuse := false, psFileId := "") {
    if (plReuse) {
        aOwn := []
        for oSum in paSums
            if (!oSum.HasOwnProp("sPart") || oSum.sPart = psPath)
                aOwn.Push(oSum)
        if CHashCache.flAllKnown(psFileId, psPath, aOwn)
            return 0
    }
    if (oUi.chkCloudSum.Value && fsCloudMd5(psPath, piAttributes) != "") {
        lOnlyMd5 := true
        for oSum in paSums
            if (!oSum.HasOwnProp("sPart") || oSum.sPart = psPath)
                lOnlyMd5 := lOnlyMd5 && oSum.sAlgorithm = "MD5"
        if lOnlyMd5
            return 0
    }
    return Max(0, piSize)
}

; Puts the grid back in the order of the rows (the scan fills it in the order of the reads).
fListOrder() {
    oUi.lv.ModifyCol(iIndexColumn, "Sort")
    Loop oUi.lv.GetCount()
        foRowAt(A_Index).iGridRow := A_Index
}

; "Retest pending": inspects again the archives whose password was not found (after the list changed).
fDoRetest(*) {
    fSavePasswords()
    oOptions := foScanOptions()
    fSetBusy(true)
    try {
        aPending := []
        for oRow in oApp.aRows
            if oRow.lPending
                aPending.Push(oRow)
        fsInspectRows(aPending, oOptions, false)
        if !oApp.lCancel
            fiDetectRepacked()
        fApplyColumnLayout()
        fApplyGrouping()
        fSetStatus(fsLoc("sbRetestDone", fiCountRows("lPending")))
    } finally {
        fSetBusy(false)
    }
}

; Scan options read from the window.
foScanOptions() => {lInclFolders: oUi.chkInclFolders.Value, lIntegrity: oUi.chkIntegrity.Value
    , lVerifyInternal: oUi.chkVerifyInternal.Value, lVerifyExternal: oUi.chkVerifyExternal.Value}

fiCountRows(psFlag) {
    iCount := 0
    for oRow in oApp.aRows
        iCount += oRow.%psFlag% ? 1 : 0
    return iCount
}

; Online-only rows neither read nor checked with the MD5 of the cloud.
fiCountOnline() {
    iCount := 0
    for oRow in oApp.aRows
        iCount += oRow.lOnlineOnly && !oRow.lCloudSum
    return iCount
}

; Walks the folder tree (long paths; links/junctions followed only with their options on, and not out of the root
; with "Ignore links outside the base path"; file symlinks left out with "Ignore file symlinks"; filter rules applied) and
; adds to poResult {aArchives: [{sPath, aParts, iSize, tModified, iAttr}], oChecksumFiles: Map(folder -> [paths]), aOthers: files that
; are not checksum files (mode 5 with "List files without checksum")}.
; Linked folders wait until every ordinary folder is done and are entered only when their real folder was not
; scanned yet: no loops, nothing listed twice, and a file inside a scanned folder is shown by its own path.
;   psRoot - root folder; plRecurse - walk subfolders; paErrors - output: read errors; poVisited - Map of the
;   identities of the real folders scanned, the same one for all the roots (only used while following folder links).
fFindArchives(psRoot, plRecurse, paErrors, poResult, poVisited) {
    aFolders := [{sPath: psRoot, lLinked: false}], aLinks := []   ; lLinked: reached through a link
    lFollowDir := oUi.chkFollowDir.Value, lFollowFile := oUi.chkFollowFile.Value, lIgnoreOutside := oUi.chkIgnoreOutside.Value, lIgnoreFileLinks := oUi.chkIgnoreFileLinks.Value
    oData := Buffer(592, 0)   ; WIN32_FIND_DATAW
    while (aFolders.Length || aLinks.Length) {
        if oApp.lCancel
            return
        lIsLink := !aFolders.Length
        oFolder := lIsLink ? aLinks.RemoveAt(1) : aFolders.Pop()
        sFolder := oFolder.sPath
        if (lIsLink && lIgnoreOutside && flLeadsOutside(sFolder)) {
            oApp.oOutsideLinks[sFolder] := true
            fDebug("  folder link outside the base path, ignored: " sFolder)
            continue
        }
        if lFollowDir {
            oTarget := foLinkTarget(sFolder)
            if (lIsLink && (oTarget.sId = "" || oTarget.sRealPath = "")) {
                paErrors.Push(fsLoc("errLinkTarget", fsShownPath(sFolder)))
                continue
            }
            if (oFolder.lLinked && (flInOtherRoot(oTarget.sRealPath, psRoot) || (oTarget.sId != "" && poVisited.Has(oTarget.sId)))) {
                oApp.iLinksSkipped += lIsLink
                fDebug("  folder already scanned, not repeated: " sFolder)
                continue
            }
            if (oTarget.sId != "")
                poVisited[oTarget.sId] := true
            if lIsLink {
                oApp.aLinkFolders.Push({sPath: sFolder, sRealPath: oTarget.sRealPath})
                fDebug("  folder link followed: " sFolder " -> " oTarget.sRealPath)
            }
        }
        fShowProgress(fsLoc("sbListing", fsShownPath(sFolder)))
        hFind := DllCall("FindFirstFileExW", "Str", fsLongPath(sFolder) "\*", "Int", 1, "Ptr", oData, "Int", 0, "Ptr", 0, "UInt", 2, "Ptr")
        if (hFind = -1) {
            if (A_LastError != 2 && A_LastError != 18)
                paErrors.Push(fsShownPath(sFolder) " — " OSError(A_LastError).Message)
            continue
        }
        aFiles := []
        loop {
            sName := StrGet(oData.Ptr + 44, 260, "UTF-16")
            iAttributes := NumGet(oData, 0, "UInt")
            if (sName != "." && sName != "..") {
                sPath := sFolder "\" sName
                sRelPath := fsRelativeToRoot(sPath)
                iReparseTag := (iAttributes & 0x400) ? NumGet(oData, 36, "UInt") : 0
                ; MOUNT_POINT (junction), SYMLINK, LX_SYMLINK; cloud files and folders are not links
                lIsLink := iReparseTag = 0xA0000003 || iReparseTag = 0xA000000C || iReparseTag = 0xA000001D
                if (iAttributes & 0x10) {
                    if (plRecurse && (!lIsLink || lFollowDir) && !flFolderExcluded(sRelPath, sPath, oApp.oRules)
                            && flFolderMayHoldIncluded(sRelPath, sPath, oApp.oRules))
                        (lIsLink ? aLinks : aFolders).Push({sPath: sPath, lLinked: lIsLink || oFolder.lLinked})
                } else if (lIsLink && lIgnoreFileLinks) {
                    oApp.oIgnoredLinks[sPath] := true
                } else if (lIsLink && lFollowFile && lIgnoreOutside && flLeadsOutside(sPath)) {
                    oApp.oOutsideLinks[sPath] := true
                    fDebug("  file link outside the base path, ignored: " sPath)
                } else if (!lIsLink || lFollowFile) {
                    iSize := (NumGet(oData, 28, "UInt") << 32) | NumGet(oData, 32, "UInt")
                    if lIsLink {   ; size and online-only state of the target, dates of the link
                        oTarget := foLinkTarget(sPath)
                        iSize := oTarget.iSize, iAttributes |= oTarget.iAttr & iOnlineMask
                    }
                    if (lIsLink && !oTarget.lOk)
                        paErrors.Push(fsLoc("errLinkTarget", fsShownPath(sPath)))
                    else
                        aFiles.Push({sName: sName, sPath: sPath, sRelPath: sRelPath, iSize: iSize, iAttr: iAttributes
                            , tModified: NumGet(oData, 20, "Int64")})
                }
            }
            if !DllCall("FindNextFileW", "Ptr", hFind, "Ptr", oData)
                break
        }
        DllCall("FindClose", "Ptr", hFind)
        fGroupArchives(sFolder, aFiles, poResult)
    }
}

; Tells whether a real folder, reached through a link, is in one of the other scanned folders (which lists it).
flInOtherRoot(psRealPath, psRoot) {
    for oRoot in oApp.aRoots
        if (oRoot.sPath != psRoot && psRealPath != "" && oRoot.sRealPath != "" && flIsInFolder(psRealPath, oRoot.sRealPath))
            return true
    return false
}

; Groups the files of one folder into archives (volume sets become one entry with all parts) and collects
; its checksum files.
;   psFolder - folder; paFiles - its files; poResult - see fFindArchives (filled).
fGroupArchives(psFolder, paFiles, poResult) {
    oByName := Map(), oByName.CaseSense := false
    for oFile in paFiles
        oByName[oFile.sName] := oFile
    oSets := Map(), oSets.CaseSense := false   ; primary name -> [part numbers -> file]
    aChecksumFiles := [], aSfx := []
    oSfxByName := Map(), oSfxByName.CaseSense := false
    for oFile in paFiles {
        if oApp.lCancel
            return
        sExtension := fsExtension(oFile.sName, 2)
        if oExtensionAlgorithms.Has(sExtension) {
            if !flSumFileExcluded(oFile.sPath)
                aChecksumFiles.Push(oFile.sPath)
            continue
        }
        if (oApp.iMode = iAnyFileMode) {   ; rows are made from the checksum files (fCollectSummedFiles)
            if oUi.chkListNoSums.Value
                poResult.aOthers.Push(oFile)
            continue
        }
        if (oApp.iMode != 1) {   ; signed files and documents: one file per row, by extension
            sKind := fsModeKind(oFile.sName)
            if (sKind != "" && flRulesAllow(oFile.sPath, oFile.sRelPath) && flScanSizeAllows(oFile.iSize))
                poResult.aArchives.Push({sPath: oFile.sPath, aParts: [oFile.sPath], iSize: oFile.iSize, tModified: oFile.tModified
                    , iAttr: oFile.iAttr, sKind: sKind})
            continue
        }
        ; .exe: listed when it is a self-extracting archive (read only when the filters allow it)
        if (sExtension = "exe" && flRulesAllow(oFile.sPath, oFile.sRelPath) && !flSkipOnline(oFile.iAttr, oFile.sPath)
                && (oApp.oScanSizes.iMax < 0 || oFile.iSize <= oApp.oScanSizes.iMax)) {
            fShowProgress(fsLoc("sbListing", oFile.sRelPath))
            if (oSfx := foSfxInfo(oFile.sPath)) {
                aSfx.Push({oFile: oFile, oSfx: oSfx})
                continue
            }
        }
        oVolume := foVolumeInfo(oFile.sName)
        if !oVolume
            continue
        if !oSets.Has(oVolume.sPrimary)
            oSets[oVolume.sPrimary] := []
        oSets[oVolume.sPrimary].Push({iOrder: oVolume.iOrder, oFile: oFile})
    }
    if aChecksumFiles.Length
        poResult.oChecksumFiles[psFolder] := aChecksumFiles
    ; a RAR .exe takes the place of the missing first volume of its set (name.part1.exe + name.part2.rar…,
    ; name.exe + name.r00…); any other one is an archive of its own
    for oEntry in aSfx {
        sFirst := SubStr(oEntry.oFile.sName, 1, -4) ".rar"
        if (InStr(oEntry.oSfx.sFormat, "rar") && oSets.Has(sFirst) && !oByName.Has(sFirst)) {
            oSets[sFirst].Push({iOrder: 0, oFile: oEntry.oFile})
            aParts := oSets.Delete(sFirst)
        } else
            aParts := [{iOrder: 0, oFile: oEntry.oFile}]
        oSets[oEntry.oFile.sName] := aParts, oSfxByName[oEntry.oFile.sName] := oEntry.oSfx
    }
    for sPrimary, aMembers in oSets {
        if !oByName.Has(sPrimary)
            continue   ; continuation parts without their first volume
        oPrimary := oByName[sPrimary]
        if !flRulesAllow(oPrimary.sPath, oPrimary.sRelPath)
            continue
        fSortByOrder(aMembers)
        aParts := [], iTotal := 0
        for oMember in aMembers
            aParts.Push(oMember.oFile.sPath), iTotal += oMember.oFile.iSize
        if !flScanSizeAllows(iTotal)
            continue
        oSfx := oSfxByName.Get(sPrimary, "")
        poResult.aArchives.Push({sPath: oPrimary.sPath, aParts: aParts, iSize: iTotal, tModified: oPrimary.tModified
            , iAttr: oPrimary.iAttr, sKind: oSfx ? "sfx" : foVolumeInfo(sPrimary).sKind
            , sSfxFormat: oSfx ? oSfx.sFormat : "", iSfxOffset: oSfx ? oSfx.iOffset : 0})
    }
}

; Tells whether a file passes the filter rules (no exclusion matches; an inclusion matches when there are any).
flRulesAllow(psPath, psRelPath) => flRulesAllowIn(oApp.oRules, psPath, psRelPath)

; Same test with any set of rules (the filters box, or the "Inside archives" box for paths inside an archive).
;   poRules - foParseFilterRules output; psPath - full path; psRelPath - path relative to the searched folder or
;   archive root.
flRulesAllowIn(poRules, psPath, psRelPath) => !flAnyRuleMatches(poRules.oExclude, psPath, psRelPath)
    && (!poRules.lIncludes || flAnyRuleMatches(poRules.oInclude, psPath, psRelPath))

; Sorts volume members by their order number (insertion sort; sets are small).
fSortByOrder(paMembers) {
    Loop paMembers.Length - 1 {
        iPos := A_Index + 1, oCurrent := paMembers[iPos]
        while (iPos > 1 && paMembers[iPos - 1].iOrder > oCurrent.iOrder)
            paMembers[iPos] := paMembers[iPos - 1], iPos--
        paMembers[iPos] := oCurrent
    }
}

; Recognizes archive names and volume parts. Returns {sPrimary (name of the volume opened first), iOrder,
; sKind ("7z", "zip", "rar", "7zsplit", "iso", "img", "cab", "tar" or "extra" = extra extension)}, or "" when the
; name is not an archive.
;   psName - file name.
foVolumeInfo(psName) {
    sMarked := Chr(1) psName Chr(1)
    try {
        if RegExMatch(sMarked, "i)^\x01(.*\.7z)\.(\d{3,})\x01$", &oMatch)
            return {sPrimary: oMatch[1] ".001", iOrder: Integer(oMatch[2]), sKind: "7zsplit"}
        if RegExMatch(sMarked, "i)^\x01(.*)\.part(\d+)\.rar\x01$", &oMatch)
            return {sPrimary: oMatch[1] ".part" Format("{:0" StrLen(oMatch[2]) "}", 1) ".rar", iOrder: Integer(oMatch[2]), sKind: "rar"}
        if RegExMatch(sMarked, "i)^\x01(.*)\.r(\d{2,})\x01$", &oMatch)
            return {sPrimary: oMatch[1] ".rar", iOrder: Integer(oMatch[2]) + 1, sKind: "rar"}
        if RegExMatch(sMarked, "i)^\x01(.*)\.z(\d{2,})\x01$", &oMatch)
            return {sPrimary: oMatch[1] ".zip", iOrder: Integer(oMatch[2]), sKind: "zip"}
    }
    sExtension := StrLower(fsExtension(psName, 2))
    if (sExtension = "7z")
        return {sPrimary: psName, iOrder: 0, sKind: "7z"}
    if (sExtension = "zip" || sExtension = "zipx")   ; the .zip of a split set is opened first, listed last
        return {sPrimary: psName, iOrder: 1000000, sKind: "zip"}
    if (sExtension = "rar")
        return {sPrimary: psName, iOrder: 0, sKind: "rar"}
    if (sExtension = "iso" || sExtension = "img" || sExtension = "cab")   ; disc images, CAB: date only, never recompressed
        return {sPrimary: psName, iOrder: 0, sKind: sExtension}
    sLowerName := StrLower(psName)
    for sTarEnd in aTarEndings   ; tar, plain or compressed: date only, never recompressed
        if (StrLen(sLowerName) > StrLen(sTarEnd) && SubStr(sLowerName, -StrLen(sTarEnd)) = sTarEnd)
            return {sPrimary: psName, iOrder: 0, sKind: "tar"}
    if oApp.oExtraArchive.Has(sExtension)   ; extra extension: any format the mode handles, by content
        return {sPrimary: psName, iOrder: 0, sKind: "extra"}
    return ""
}

; Tells whether an .exe is a self-extracting archive. Returns {sFormat ("7z", "zip", "rar" or "rar5"), iOffset (where
; the archive starts)}, or "" when it is not one. Reads little: the headers (enough for a program with nothing after
; its sections), then up to 64 KB from the end of the program part, and the last 64 KB when a ZIP may be there.
;   * 7z, RAR: the archive starts right after the program (7z: also after a configuration text, ";!@Install@!…");
;   * ZIP: after the program or in a section named "_winzip_" (WinZip), and its directory at the end of the file
;     must belong to it. Java programs (META-INF first) and Python launchers (__main__.py) are not archives.
;   A digital signature, at the end of the file, is left out of the search. NSIS installers may hold a whole 7z or
;   ZIP as one of their files: not taken.
;   psPath - full path.
foSfxInfo(psPath) {
    hFile := fhOpenForRead(fsLongPath(psPath))
    if (hFile = -1)
        return ""
    oInfo := ""
    try oInfo := foSfxInfoCore(hFile)
    catch as oError
        fDebug("  SFX check: " psPath " | " oError.Message)
    DllCall("CloseHandle", "Ptr", hFile)
    if oInfo
        fDebug("SFX " psPath " | " oInfo.sFormat " at " oInfo.iOffset)
    return oInfo
}

foSfxInfoCore(phFile) {
    iSize := 0
    DllCall("GetFileSizeEx", "Ptr", phFile, "Int64*", &iSize)
    if (iSize < 1024)
        return ""
    oHead := foBlock(0, 4096)
    if (NumGet(oHead, 0, "UShort") != 0x5A4D)   ; "MZ"
        return ""
    ; where the program part ends (iStart), where the archive must end (iEnd)
    iHeader := NumGet(oHead, 0x3C, "UInt"), iStart := 0, iEnd := iSize, iZipSection := 0
    lPe := iHeader + 264 < iSize
    if lPe {
        oPe := foBlock(iHeader, 4096)
        lPe := NumGet(oPe, 0, "UInt") = 0x4550   ; "PE\0\0"
    }
    if lPe {
        iSections := NumGet(oPe, 6, "UShort"), iOptional := NumGet(oPe, 20, "UShort"), iMagic := NumGet(oPe, 24, "UShort")
        iTable := 24 + iOptional
        if (iTable + iSections * 40 > oPe.Size)
            return ""
        Loop iSections {
            iEntry := iTable + (A_Index - 1) * 40
            iRawSize := NumGet(oPe, iEntry + 16, "UInt"), iRaw := NumGet(oPe, iEntry + 20, "UInt")
            if iRawSize
                iStart := Max(iStart, iRaw + iRawSize)
            if (StrGet(oPe.Ptr + iEntry, 8, "CP0") = "_winzip_")
                iZipSection := iRaw
        }
        iDirectories := 24 + (iMagic = 0x20B ? 112 : 96)
        if (iOptional >= iDirectories - 24 + 40) {   ; entry 4: certificate table (file offset, size)
            iCertificate := NumGet(oPe, iDirectories + 32, "UInt")
            if (iCertificate && NumGet(oPe, iDirectories + 36, "UInt") && iCertificate >= iStart && iCertificate < iSize)
                iEnd := iCertificate
        }
    } else {   ; DOS or 16-bit Windows program: only the size of the DOS part is known
        iLastPage := NumGet(oHead, 2, "UShort")
        iStart := NumGet(oHead, 4, "UShort") * 512 - (iLastPage ? 512 - iLastPage : 0)
    }
    if (iZipSection)
        iStart := iZipSection
    if (iStart <= 0 || iEnd - iStart < 32)
        return ""
    oBlock := foBlock(iStart, Min(65536, iEnd - iStart))
    sHex := fsBytesToHex(oBlock, oBlock.Size)
    if (SubStr(sHex, 9, 8) = "efbeadde" || SubStr(sHex, 1, 4) = "2321")   ; NSIS; "#!" of a script launcher
        return ""
    if !iZipSection {
        iFound := fiFindSignature("377abcaf271c")
        if (iFound >= 0 && (iFound <= 4096 || fiHexFind(sHex, ";!@Install@!") >= 0)) {
            oStart := foBlock(iStart + iFound, 32)   ; signature, version, CRC of the start header, start header
            if (oStart.Size = 32 && NumGet(oStart, 6, "UChar") = 0
                    && DllCall("ntdll\RtlComputeCrc32", "UInt", 0, "Ptr", oStart.Ptr + 12, "UInt", 20, "UInt") = NumGet(oStart, 8, "UInt"))
                return {sFormat: "7z", iOffset: iStart + iFound}
        }
        iFound := fiFindSignature("526172211a07")
        if (iFound >= 0 && iFound <= 4096) {
            sVersion := SubStr(sHex, (iFound + 6) * 2 + 1, 4)
            if (SubStr(sVersion, 1, 2) = "00" || sVersion = "0100")
                return {sFormat: sVersion = "0100" ? "rar5" : "rar", iOffset: iStart + iFound}
        }
    }
    iZip := fiFindSignature("504b0304")
    if (iZip < 0 && lPe)
        return ""
    ; the ZIP directory: its end record is the last one before iEnd (a section may be padded with zeros)
    iTail := Min(65536 + 22, iEnd)
    oTail := foBlock(iEnd - iTail, iTail)
    sHex := fsBytesToHex(oTail, oTail.Size)
    iRecord := -1, iFrom := 0
    while ((iFound := fiFindSignature("504b0506", iFrom)) >= 0) {
        if (iFound + 22 <= oTail.Size && iFound + 22 + NumGet(oTail, iFound + 20, "UShort") <= oTail.Size)
            iRecord := iFound
        iFrom := iFound + 1
    }
    if (iRecord < 0 || !NumGet(oTail, iRecord + 10, "UShort"))
        return ""
    iDirectory := iEnd - iTail + iRecord - NumGet(oTail, iRecord + 12, "UInt")   ; real position
    iBase := iDirectory - NumGet(oTail, iRecord + 16, "UInt")   ; 0 = offsets count from the start of the .exe
    if (iDirectory < 0 || iBase < 0 || iDirectory + 46 > iEnd)
        return ""
    oEntry := foBlock(iDirectory, 46 + 260)
    if (NumGet(oEntry, 0, "UInt") != 0x02014B50)
        return ""
    if lPe {
        iOffset := iStart + iZip
        if (iBase && Abs(iBase - iOffset) > 4096)   ; the directory of another ZIP, not of the one at the start
            return ""
    } else {
        iOffset := iBase + NumGet(oEntry, 42, "UInt")
        if (iOffset + 30 > iEnd || NumGet(foBlock(iOffset, 30), 0, "UInt") != 0x04034B50)
            return ""
    }
    sFirstName := StrGet(oEntry.Ptr + 46, Min(NumGet(oEntry, 28, "UShort"), oEntry.Size - 46), "CP0")
    if (SubStr(sFirstName, 1, 9) = "META-INF/" || sFirstName = "__main__.py")
        return ""
    return {sFormat: "zip", iOffset: iOffset}

    foBlock(piOffset, piCount) {   ; up to piCount bytes (fewer at the end of the file)
        oData := Buffer(Min(piCount, iSize - piOffset), 0)
        if !flReadAt(phFile, piOffset, oData, oData.Size)
            throw OSError(A_LastError)
        return oData
    }

    fiFindSignature(psNeedle, piFromByte := 0) {   ; byte position in sHex, -1 = absent
        iPos := piFromByte * 2 + 1
        while (iPos := InStr(sHex, psNeedle, true, iPos)) {
            if (iPos & 1)
                return (iPos - 1) // 2
            iPos++
        }
        return -1
    }
}

; Returns the base name of an archive for the new 7z: without archive/volume extensions.
;   psName - primary file name.
fsArchiveBaseName(psName) {
    sMarked := Chr(1) psName Chr(1)
    for sPattern in ["i)^\x01(.*)\.7z\.\d{3,}\x01$", "i)^\x01(.*)\.part\d+\.(?:rar|exe)\x01$", "i)^\x01(.*?)(?:\.(?:7z|zip|rar|sfx))?\.exe\x01$"
            , "i)^\x01(.*)\.(?:7z|zipx?|rar)\x01$"
            , "i)^\x01(.*)\.(?:tar(?:\.(?:gz|bz2|xz))?|tgz|tbz2?|txz)\x01$"]
        try if RegExMatch(sMarked, sPattern, &oMatch)
            return oMatch[1]
    return psName
}

; Creates the row object of an archive (inspection fields are reset by fResetRow).
;   poArchive - fFindArchives entry; poChecksumFiles - folder -> checksum file paths.
foNewRow(poArchive, poChecksumFiles) {
    sFolder := fsParentPath(poArchive.sPath)
    oRow := {sPath: poArchive.sPath, aParts: poArchive.aParts, iSize: poArchive.iSize, tModified: poArchive.tModified
        , iAttr: poArchive.iAttr, sKind: poArchive.sKind, sFolder: sFolder, sRoot: fsRootOf(poArchive.sPath), iIndex: 0
        , aChecksumFiles: poChecksumFiles.Has(sFolder) ? poChecksumFiles[sFolder] : [], iLinks: 1, sFileId: "", lSymlink: false
        , sDuplicateOf: "", lDuplicateSameFile: false, lRemoved: false
        , sSfxFormat: poArchive.HasOwnProp("sSfxFormat") ? poArchive.sSfxFormat : ""   ; sKind "sfx": see foSfxInfo
        , iSfxOffset: poArchive.HasOwnProp("iSfxOffset") ? poArchive.iSfxOffset : 0
        , iGridRow: 0, aShown: [], iPlan: 0, iCredited: 0, iTasks: 0   ; see CScanPool
        , lMissing: false, sLinkState: "", aFarFiles: [], aScanSums: ""}   ; mode 5: see fCollectSummedFiles
    if (oApp.iMode = iAnyFileMode)
        oRow.lMissing := poArchive.lMissing, oRow.sLinkState := poArchive.sLinkState, oRow.aFarFiles := poArchive.aFarFiles, oRow.aScanSums := poArchive.aSums
    if (oRow.sRoot = "" && IsObject(oRow.aScanSums) && oRow.aScanSums.Length)   ; file out of the scanned folders: the one of its list
        oRow.sRoot := fsRootOf(oRow.aScanSums[1].sPath)
    if (oRow.sRoot = "")
        oRow.sRoot := oApp.aRoots[1].sPath
    fResetRow(oRow)
    fRefreshLinks(oRow)
    return oRow
}

; Clears the inspection results of a row.
fResetRow(poRow) {
    for sKey, xValue in {sType: "", lMismatch: false, lListed: false, sError: "", lHeaderEnc: false, lDataEnc: false
            , sPassword: "", sPwdSource: "", lPending: false, sNameSuffix: "", iUnpacked: -1, iFiles: 0, iFolders: 0, iFolderCount: 0
            , sMethod: "", iDict: 0, lSolid: false, iBlocks: 0, sLevel: "", lUltra: false, lStored: false, lCandidate: false
            , tNewestFiles: 0, tNewestAll: 0, sInternalAlg: "", sInternalPath: "", sInternalCheck: ""
            , aSums: [], aPartSums: [], sSumCheck: "", sIntegrity: "", aNameNotes: [], iMaxPath: 0, lPathTooLong: false
            , aItems: [], sNote: "", sJob: "", lOnlineOnly: false, lCloudSum: false, sCloudMd5: "", sPlace: "", lSumsFound: false, lTestQueued: false
            , aOriginals: [], sRepackedAs: ""   ; originals listed in the internal ___checksums file; archive made from this one
            , tSigned: 0, sSigKind: "", iSignatures: 0, sMetaKind: "", lInvalid: false}.OwnProps()
        poRow.%sKey% := IsObject(xValue) ? [] : xValue
}

; ----------------------------------------------------------------------------- passwords in file names
; Returns the password candidates found in a file name, in the order to try them: [{sPassword, sStripped}]
; where sStripped is the base name with that password part removed.
;   psBase - file name without the archive extension(s).
faNamePasswords(psBase) {
    aCandidates := [], oSeen := Map()
    sMarked := Chr(1) psBase Chr(1)
    fAdd(sPassword, sStripped) {
        sPassword := Trim(sPassword)
        if (sPassword != "" && !oSeen.Has(sPassword))
            oSeen[sPassword] := true, aCandidates.Push({sPassword: sPassword, sStripped: RTrim(sStripped, " _-.")})
    }
    try {
        ; brackets: (pass: abc) [senha=abc] {pwd abc}
        if RegExMatch(sMarked, "i)\s*[\(\[\{]\s*(?:pass(?:word)?|pwd|pw|senha)\s*(?:is\s*)?[:=_\-]?\s*([^\)\]\}]+?)\s*[\)\]\}]", &oMatch)
            fAdd(oMatch[1], SubStr(psBase, 1, oMatch.Pos - 2) SubStr(psBase, oMatch.Pos + oMatch.Len - 1))
        ; Rafael's pattern: <sep>keyword<same sep><password...>
        if RegExMatch(sMarked, "i)(?<!sem)([_\-. ])(?:pass(?:word)?|pwd|pw|senha)\1(.+?)\x01$", &oMatch) {
            sSeparator := oMatch[1], sRest := oMatch[2]
            iStart := oMatch.Pos - 1   ; position in psBase of the separator before the keyword
            sBefore := SubStr(psBase, 1, iStart - 1)
            ; whole rest first, then shorter parts cut at the separator (the rest after the password stays in the name)
            sTry := sRest
            loop {
                fAdd(sTry, sBefore SubStr(sRest, StrLen(sTry) + 1))
                iCut := InStr(sTry, sSeparator, , -1)
                if (iCut <= 1)
                    break
                sTry := SubStr(sTry, 1, iCut - 1)
            }
        }
        ; colon / equals: pass:abc  senha=abc
        if RegExMatch(sMarked, "i)(?<!sem )(?<![a-z])(?:pass(?:word)?|pwd|pw|senha)\s*[:=]\s*([^\s\x01]+)", &oMatch)
            fAdd(oMatch[1], SubStr(psBase, 1, oMatch.Pos - 2) SubStr(psBase, oMatch.Pos + oMatch.Len - 1))
    }
    return aCandidates
}

; Candidate passwords of a row: name candidates first, then the list. Returns [{sPassword, sSource, sStripped}].
;   poRow - row.
faPasswordPool(poRow) {
    aPool := [], oSeen := Map()
    if (poRow.HasOwnProp("sRepackPassword") && poRow.sRepackPassword != "")   ; the password this script just applied
        oSeen[poRow.sRepackPassword] := true, aPool.Push({sPassword: poRow.sRepackPassword, sSource: "new", sStripped: ""})
    for oCandidate in faNamePasswords(fsArchiveBaseName(fsFileName(poRow.sPath)))
        if !oSeen.Has(oCandidate.sPassword)
            oSeen[oCandidate.sPassword] := true, aPool.Push({sPassword: oCandidate.sPassword, sSource: "name", sStripped: oCandidate.sStripped})
    for sPassword in oApp.aPasswords
        if !oSeen.Has(sPassword)
            oSeen[sPassword] := true, aPool.Push({sPassword: sPassword, sSource: "list", sStripped: ""})
    for sPassword in faPresumedPasswords()
        if !oSeen.Has(sPassword)
            oSeen[sPassword] := true, aPool.Push({sPassword: sPassword, sSource: "presumed", sStripped: ""})
    return aPool
}

; Records the password that opened an archive (and adds a name password to the list).
;   poRow - row; poCandidate - faPasswordPool entry.
fSetFoundPassword(poRow, poCandidate) {
    poRow.sPassword := poCandidate.sPassword, poRow.lPending := false
    if (poCandidate.sSource = "name") {
        poRow.sNameSuffix := poCandidate.sStripped   ; new base name without the password part
        poRow.sPwdSource := flAddPassword(poCandidate.sPassword) ? "srcNameAdded" : "srcName"
    } else
        poRow.sPwdSource := poCandidate.sSource = "new" ? "srcNew" : poCandidate.sSource = "presumed" ? "srcPresumed" : "srcList"
}

; ----------------------------------------------------------------------------- inspection
; Inspects one archive: listing, password, level, dates, names, checksums (fills the row).
;   poRow - row; poOptions - foScanOptions().
fInspectRow(poRow, poOptions) {
    iStartTick := A_TickCount
    fDebug("ARCHIVE " poRow.sPath " | kind " poRow.sKind " | parts " poRow.aParts.Length " | " poRow.iSize " bytes | engine " oApp.sEngine)
    fReadCloudState(poRow)
    fInspectRowCore(poRow, poOptions)
    fDebug("  done in " (A_TickCount - iStartTick) " ms | type " poRow.sType " | listed " poRow.lListed " | items " poRow.aItems.Length
        " | headerEnc " poRow.lHeaderEnc " | dataEnc " poRow.lDataEnc " | pending " poRow.lPending " | error " fsNoteText(IsObject(poRow.sError) ? poRow.sError : poRow.sError != "" ? [poRow.sError] : ""))
}

fInspectRowCore(poRow, poOptions) {
    if (oApp.iMode = iAnyFileMode) {
        fInspectAnyFile(poRow, poOptions)
        return
    }
    for sPart in poRow.aParts
        if flSkipOnline(sPart = poRow.sPath ? poRow.iAttr : foQueryFile(sPart).iAttr, sPart) {
            poRow.lOnlineOnly := true, poRow.sError := "errOnlineOnly"
            if (oUi.chkCloudSum.Value && poOptions.lVerifyExternal) {   ; its MD5 can still be compared with the one of the cloud
                fFindRowSums(poRow)
                fReadRowContent(poRow, poOptions)
            }
            return
        }
    if (oApp.iMode != 1) {   ; signed files and documents
        try fInspectSigned(poRow)
        catch as oError
            poRow.sError := ["errInternal", oError.Message]
        fFindRowSums(poRow)
        fReadRowContent(poRow, poOptions)
        return
    }
    try {
        if (oApp.sEngine = "exe")
            fInspectExe(poRow, poOptions)
        else if (fInspectDll(poRow, poOptions) = "exe")   ; bzip2/xz: 7z.dll would decode in worker threads
            fInspectExe(poRow, poOptions)
    } catch as oError
        poRow.sError := ["errInternal", oError.Message]
    if (poRow.sKind = "sfx")
        try fReadSfxSignature(poRow)
    poRow.lInvalid := poRow.sError = "errNotArchive"
    poRow.lCandidate := flCandidate(poRow)
    fFindRowSums(poRow)
    fReadRowContent(poRow, poOptions)
}

; fFindSums, unless fiPlanRow already did it for this inspection.
fFindRowSums(poRow) {
    if !poRow.lSumsFound
        fFindSums(poRow)
    poRow.lSumsFound := false
}

; Last part of an inspection: gives the files to hash and the archive to test to the parallel jobs of the scan
; (oApp.oPool); what depends on their results is done when the last one ends (fFinishRowContent).
fReadRowContent(poRow, poOptions) {
    lVerify := poOptions.lVerifyExternal && IsObject(oApp.oPool)
    if (lVerify && poRow.aSums.Length)
        fQueueSums(poRow)
    if poRow.lTestQueued
        oApp.oPool.fAdd({sKind: "test", oRow: poRow, sPath: poRow.sPath, iBytes: Max(0, poRow.iSize)})
    if poRow.iTasks
        poRow.sJob := ["stWaiting"]
    else
        fFinishRowContent(poRow, lVerify)
}

; A row's content was read: joins the part sidecars of a volume set and aligns the sidecar dates.
;   plVerified - the external checksum files were checked.
fFinishRowContent(poRow, plVerified) {
    if (oApp.iMode = 1 && plVerified && !poRow.lOnlineOnly && !poRow.lCloudSum && poRow.aParts.Length > 1 && !oApp.lCancel)
        fUnifyPartSidecars(poRow)
    if (poRow.sPlace = "placeOnline")   ; reading it may have downloaded it
        fReadCloudState(poRow)
    fSyncSumDates(poRow)
}

; Tells whether the integrity test of an archive goes to a parallel job (7z.exe) instead of being done here.
flQueueTest(poRow) {
    if (!IsObject(oApp.oPool) || C7z.sExePath = "" || !FileExist(C7z.sExePath) || InStr(poRow.sPassword, '"'))
        return false
    return poRow.lTestQueued := true
}

; The chosen output of "Recompress" (aOutputProfiles entry).
foOutputProfile() => aOutputProfiles[oUi.ddlOutput.Value]

; Tells whether a row is worth recompressing: readable, not self-extracting (only when chosen), not the original of an archive already recompressed,
; and not yet like the chosen output (format, stored or compressed; for 7z Ultra also level and solid).
flCandidate(poRow) {
    if (!poRow.lListed || poRow.lPending || flNoRepack(poRow) || poRow.sKind = "sfx" || poRow.sRepackedAs != "")
        return false
    oProfile := foOutputProfile()
    if (poRow.sType != oProfile.sType || poRow.lMismatch)
        return true
    if oProfile.lStore
        return !poRow.lStored
    if (oProfile.iLevel < 9)   ; Fastest: any archive of that format with compression is fine
        return poRow.lStored
    return oProfile.sType = "7z" ? !poRow.lUltra || (!poRow.lSolid && poRow.iFiles > 1) : poRow.lStored
}

; "Output" list: the candidates depend on it.
fOnOutputChanged(*) {
    if (oApp.iMode = 1 && oApp.aRows.Length) {
        for oRow in oApp.aRows
            oRow.lCandidate := flCandidate(oRow)
        fRebuildGrid()
    }
    fUpdateButtonStates()
}

; Format handlers to try, the expected one first.
faFormatOrder(poRow) {
    switch poRow.sKind {
        case "zip": return ["zip", "7z", "rar5", "rar"]
        case "rar": return ["rar5", "rar", "7z", "zip"]
        case "iso": return ["udf", "iso"]   ; UDF first: bridge discs (Windows ISOs…) carry both, UDF has the full names
        case "img": return ["udf", "iso", "fat"]   ; Office .img = ISO/UDF; floppy/disk images = FAT
        case "cab": return ["cab"]
        case "tar": return ["tar", "gzip", "bzip2", "xz"]
        case "sfx": return [poRow.sSfxFormat]
        case "extra": return ["7z", "zip", "rar5", "rar", "udf", "iso", "cab", "tar", "gzip", "bzip2", "xz"]
        default: return ["7z", "zip", "rar5", "rar"]
    }
}

; Inspection through 7z.dll. Returns "exe" when the archive must be inspected through 7z.exe instead
; (bzip2/xz, decoded by worker threads), else "".
fInspectDll(poRow, poOptions) {
    sError := ""
    oStream := CInStream.foOpen(poRow.sKind = "7zsplit" ? poRow.aParts : [poRow.sPath], &sError)
    if !oStream {
        poRow.sError := ["errOpen", sError]
        return
    }
    oArchive := ""
    try {
        sEncryptedFormat := ""
        for sFormat in faFormatOrder(poRow) {
            oAttempt := foOpenArchive(oStream, poRow, sFormat, "", false)
            if (oAttempt.iResult = 0) {
                oArchive := oAttempt
                break
            }
            fCloseArchive(oAttempt)
            if oAttempt.lAsked {   ; the handler recognized the archive and wants a password: names are encrypted
                sEncryptedFormat := sFormat
                break
            }
        }
        if (!oArchive && sEncryptedFormat != "") {
            poRow.lHeaderEnc := true, poRow.lDataEnc := true, poRow.sType := sEncryptedFormat
            poRow.lMismatch := !flFormatMatchesKind(sEncryptedFormat, poRow.sKind)
            for oCandidate in faPasswordPool(poRow) {
                if oApp.lCancel
                    break
                oAttempt := foOpenArchive(oStream, poRow, sEncryptedFormat, oCandidate.sPassword, true)
                if (oAttempt.iResult = 0) {
                    oArchive := oAttempt
                    fSetFoundPassword(poRow, oCandidate)
                    break
                }
                fCloseArchive(oAttempt)
            }
            if !oArchive {
                poRow.lPending := true
                return
            }
        }
        if !oArchive {
            poRow.sError := "errNotArchive"
            return
        }
        ; bzip2 and xz decoders of 7z.dll run worker threads even with "mt" = 1, and those threads would call
        ; this script's stream callbacks (AutoHotkey dies silently): such archives go through 7z.exe instead
        if ((oArchive.sFormat = "bzip2" || oArchive.sFormat = "xz") && C7z.sExePath != "" && FileExist(C7z.sExePath)) {
            fDebug("  " oArchive.sFormat ": decoded by worker threads in 7z.dll -> inspected through 7z.exe")
            return "exe"
        }
        poRow.sType := oArchive.sFormat
        poRow.lMismatch := !flFormatMatchesKind(oArchive.sFormat, poRow.sKind)
        fReadListing(poRow, oArchive.pArchive)
        if (oArchive.sFormat = "bzip2" || oArchive.sFormat = "xz") {   ; no 7z.exe: listing only, nothing decoded
            poRow.lListed := true
            fAnalyzeItems(poRow, poOptions)
            return ""
        }
        poRow.lListed := true
        if (InStr(",gzip,bzip2,xz,", "," oArchive.sFormat ",") && poRow.aItems.Length = 1)
            fReadInnerTar(poRow, oArchive)
        fAnalyzeItems(poRow, poOptions)
        if (poRow.lDataEnc && !poRow.lHeaderEnc) {
            iTestIndex := fiPasswordTestItem(poRow)
            if (iTestIndex >= 0) {
                for oCandidate in faPasswordPool(poRow) {
                    if oApp.lCancel
                        break
                    oTest := foExtractItems(oArchive.pArchive, [iTestIndex], oCandidate.sPassword, true, Map())
                    if (oTest.oResults.Get(iTestIndex, -1) = 0) {
                        fSetFoundPassword(poRow, oCandidate)
                        break
                    }
                }
                poRow.lPending := poRow.sPassword = ""
            }
        }
        if poRow.lPending
            return
        lHasPassword := poRow.sPassword != ""
        if (poOptions.lIntegrity && !oApp.lCancel && !flQueueTest(poRow)) {
            oTest := foExtractItems(oArchive.pArchive, "", poRow.sPassword, lHasPassword, Map())
            iBad := 0
            for iIndex, iResult in oTest.oResults
                iBad += iResult != 0
            poRow.sIntegrity := oTest.iResult = 0x80004004 ? "" : (oTest.iResult != 0 || iBad) ? ["intBad", Max(iBad, 1)] : "intOk"
        }
        if (poOptions.lVerifyInternal && poRow.sInternalPath != "" && !oApp.lCancel)
            poRow.sInternalCheck := fxVerifyInternalDll(poRow, oArchive.pArchive)
    } finally {
        if oArchive
            fCloseArchive(oArchive)
        oStream.fClose()
    }
}

; A .tar.gz/.tar.bz2/.tar.xz opens as one compressed item: when that item is a tar, its entries replace
; the listing (read on the fly while decompressing, nothing written to disk), so the newest item inside
; dates the archive. A compressed file that is not a tar keeps its one-item listing.
;   poRow - row; poArchive - foOpenArchive result (gzip, bzip2 or xz).
fReadInnerTar(poRow, poArchive) {
    oTar := CTarScan()
    foExtractItems(poArchive.pArchive, [0], "", false, Map(0, {oTar: oTar}))
    fDebug("  inner tar: " oTar.aItems.Length " item(s)" (oTar.lBad ? " | not a tar / bad header" : ""))
    if !oTar.aItems.Length
        return
    poRow.aItems := oTar.aItems
    poRow.sType := "tar." Map("gzip", "gz", "bzip2", "bz2", "xz", "xz")[poArchive.sFormat]
}

; Tells whether a detected format is the one the extension promises (RAR4/RAR5 both are "rar", UDF/ISO 9660 both
; "iso"; an IMG may be UDF, ISO 9660 or FAT; an extra extension or .exe promises nothing).
flFormatMatchesKind(psFormat, psKind) {
    switch psKind {
        case "extra", "sfx": return true
        case "img": return InStr(",udf,iso,fat,", "," psFormat ",") > 0
        case "iso": return psFormat = "udf" || psFormat = "iso"
        case "7zsplit": return psFormat = "7z"
        case "tar": return InStr(",tar,gzip,bzip2,xz,", "," psFormat ",") > 0
    }
    return psKind = (psFormat = "rar5" ? "rar" : psFormat)
}

; Rows never recompressed: disc images, CAB and tar files, by extension or by the format they opened as.
flNoRepack(poRow) => InStr(",iso,img,cab,tar,", "," poRow.sKind ",")
    || InStr(",udf,iso,fat,cab,tar,gzip,bzip2,xz,tar.gz,tar.bz2,tar.xz,", "," StrLower(poRow.sType) ",")

; Opens an archive with one format handler. Returns {pArchive, oOpenCallback, sFormat, iResult (HRESULT), lAsked}.
;   poStream - CInStream; poRow - row (folder and first volume name); psFormat - C7z.oFormats key;
;   psPassword/plHasPassword - password offered when asked.
foOpenArchive(poStream, poRow, psFormat, psPassword, plHasPassword) {
    oResult := {pArchive: 0, oOpenCallback: "", sFormat: psFormat, iResult: -1, lAsked: false}
    oResult.pArchive := C7z.fpNewArchive(psFormat)
    if !oResult.pArchive
        return oResult
    poStream.iPos := poRow.sKind = "sfx" ? poRow.iSfxOffset : 0   ; the handlers read from the current position
    oResult.oOpenCallback := COpenCallback.foNew(poRow.sFolder, fsFileName(poRow.sPath), psPassword, plHasPassword)
    fDebug("  open as " psFormat (plHasPassword ? " with password (length " StrLen(psPassword) ")" : "") " ...")
    iTick := A_TickCount, oApp.iDebugReads := 0
    oResult.iResult := ComCall(3, oResult.pArchive, "Ptr", poStream.pCom, "Ptr", 0, "Ptr", oResult.oOpenCallback.pCom, "Int") & 0xFFFFFFFF
    oResult.lAsked := oResult.oOpenCallback.lAsked
    fDebug("  open as " psFormat " -> " Format("0x{:08X}", oResult.iResult) " | asked password " oResult.lAsked " | " (A_TickCount - iTick) " ms | " oApp.iDebugReads " reads")
    return oResult
}

fCloseArchive(poArchive) {
    if poArchive.pArchive {
        try ComCall(4, poArchive.pArchive, "Int")
        ObjRelease(poArchive.pArchive)
        poArchive.pArchive := 0
    }
    if IsObject(poArchive.oOpenCallback)
        poArchive.oOpenCallback.fClose()
}

; Reads the archive properties and the item list into the row (aItems).
fReadListing(poRow, ppArchive) {
    iCount := 0
    ComCall(5, ppArchive, "UInt*", &iCount, "Int")
    poRow.sMethod := C7z.fxArchiveProp(ppArchive, C7z.kpidMethod)
    poRow.lSolid := C7z.fxArchiveProp(ppArchive, C7z.kpidSolid) = 1
    xBlocks := C7z.fxArchiveProp(ppArchive, C7z.kpidNumBlocks)
    poRow.iBlocks := xBlocks = "" ? 0 : xBlocks
    oMethods := Map(), aMethodOrder := []
    aItems := []
    Loop iCount {
        iIndex := A_Index - 1
        xCrc := C7z.fxItemProp(ppArchive, iIndex, C7z.kpidCRC)
        xBlock := C7z.fxItemProp(ppArchive, iIndex, C7z.kpidBlock)
        xSize := C7z.fxItemProp(ppArchive, iIndex, C7z.kpidSize)
        xCreated := C7z.fxItemProp(ppArchive, iIndex, C7z.kpidCTime)
        xModified := C7z.fxItemProp(ppArchive, iIndex, C7z.kpidMTime)
        xAttributes := C7z.fxItemProp(ppArchive, iIndex, C7z.kpidAttrib)
        oItem := {iIndex: iIndex, sPath: C7z.fxItemProp(ppArchive, iIndex, C7z.kpidPath)
            , lDir: C7z.fxItemProp(ppArchive, iIndex, C7z.kpidIsDir) = 1
            , iSize: xSize = "" ? 0 : xSize, iCrc: xCrc = "" ? -1 : xCrc, iBlock: xBlock = "" ? -1 : xBlock
            , tModified: xModified = "" ? 0 : xModified, tCreated: xCreated = "" ? 0 : xCreated
            , iAttr: xAttributes = "" ? 0 : xAttributes & 0x7FFF
            , lEnc: C7z.fxItemProp(ppArchive, iIndex, C7z.kpidEncrypted) = 1
            , lAlt: C7z.fxItemProp(ppArchive, iIndex, C7z.kpidIsAltStream) = 1
            , lSplitBefore: C7z.fxItemProp(ppArchive, iIndex, C7z.kpidSplitBefore) = 1}
        if oItem.lEnc
            poRow.lDataEnc := true
        if (poRow.sMethod = "" && aMethodOrder.Length < 3 && !oItem.lDir) {
            sItemMethod := C7z.fxItemProp(ppArchive, iIndex, C7z.kpidMethod)
            if (sItemMethod != "" && !oMethods.Has(sItemMethod))
                oMethods[sItemMethod] := true, aMethodOrder.Push(sItemMethod)
        }
        aItems.Push(oItem)
    }
    if (poRow.sMethod = "")
        poRow.sMethod := fsJoinArray(aMethodOrder, " | ")
    poRow.aItems := aItems
}

; Picks the cheapest encrypted file to test a password: in a solid archive the first file of the first
; block (nothing before it to decode), otherwise the smallest file. Returns its index or -1.
fiPasswordTestItem(poRow) {
    oBest := ""
    for oItem in poRow.aItems {
        if (!oItem.lEnc || oItem.lDir || oItem.lAlt || oItem.lSplitBefore || oItem.iSize <= 0)
            continue
        if !oBest
            oBest := oItem
        else if poRow.lSolid ? (oItem.iBlock < oBest.iBlock || (oItem.iBlock = oBest.iBlock && oItem.iIndex < oBest.iIndex))
                : oItem.iSize < oBest.iSize
            oBest := oItem
    }
    return oBest ? oBest.iIndex : -1
}

; Extracts (tests) items. paIndices: array of indices or "" for all. poTargets: Map(index -> COutStream target)
; for items whose data is wanted (then extract mode is used). Returns {iResult (HRESULT), oResults: Map(index -> result)}.
foExtractItems(ppArchive, paIndices, psPassword, plHasPassword, poTargets) {
    oCallback := CExtractCallback.foNew(psPassword, plHasPassword)
    oCallback.oTargets := poTargets
    fDebug("  extract " (IsObject(paIndices) ? paIndices.Length " item(s)" : "all items") (poTargets.Count ? " (data wanted)" : " (test)")
        . (plHasPassword ? " with password (length " StrLen(psPassword) ")" : "") " ...")
    iTick := A_TickCount, oApp.iDebugReads := 0
    try {
        if IsObject(paIndices) {
            aSorted := paIndices.Clone()
            fSortNumbers(aSorted)
            oIndices := Buffer(4 * Max(1, aSorted.Length), 0)
            for iPosition, iIndex in aSorted
                NumPut("UInt", iIndex, oIndices, (iPosition - 1) * 4)
            iResult := ComCall(7, ppArchive, "Ptr", oIndices, "UInt", aSorted.Length, "Int", poTargets.Count ? 0 : 1, "Ptr", oCallback.pCom, "Int") & 0xFFFFFFFF
        } else
            iResult := ComCall(7, ppArchive, "Ptr", 0, "UInt", 0xFFFFFFFF, "Int", poTargets.Count ? 0 : 1, "Ptr", oCallback.pCom, "Int") & 0xFFFFFFFF
        fDebug("  extract -> " Format("0x{:08X}", iResult) " | " oCallback.oResults.Count " result(s) | " (A_TickCount - iTick) " ms | " oApp.iDebugReads " reads")
        return {iResult: iResult, oResults: oCallback.oResults}
    } finally {
        oCallback.fClose()
    }
}

fSortNumbers(paNumbers) {
    if (paNumbers.Length < 2)
        return
    sText := ""
    for iNumber in paNumbers
        sText .= iNumber "`n"
    sText := Sort(RTrim(sText, "`n"), "N")
    paNumbers.Length := 0
    Loop Parse sText, "`n"
        paNumbers.Push(Integer(A_LoopField))
}

; Checks the root ___checksums file against the content, decoded in memory. Returns "intOk" or a note.
fxVerifyInternalDll(poRow, ppArchive) {
    sPassword := poRow.sPassword, lHasPassword := sPassword != ""
    oCollect := {oData: Buffer(65536), iSize: 0}
    oTest := foExtractItems(ppArchive, [poRow.iInternalIndex], sPassword, lHasPassword, Map(poRow.iInternalIndex, {oCollect: oCollect}))
    if (oTest.iResult != 0 || oTest.oResults.Get(poRow.iInternalIndex, -1) != 0)
        return ["intReadError"]
    oParsed := foParseChecksumText(StrGet(oCollect.oData, oCollect.iSize, "UTF-8"), poRow.sInternalAlg = "CRC32")
    poRow.aOriginals := oParsed.aOriginals
    oByPath := Map(), oByPath.CaseSense := false
    for oItem in poRow.aItems
        if (!oItem.lDir && !oItem.lAlt)
            oByPath[oItem.sPath] := oItem.iIndex
    oTargets := Map(), aIndices := [], iMissing := 0, aExpected := Map()
    for oEntry in oParsed.aEntries {
        sKey := StrReplace(oEntry.sName, "/", "\")
        if !oByPath.Has(sKey) {
            iMissing++
            continue
        }
        iIndex := oByPath[sKey]
        oHasher := foHasherStart(oAlgorithms[poRow.sInternalAlg])
        if !oHasher
            return ["intUnsupported", oAlgorithms[poRow.sInternalAlg].sDisplay]
        oTargets[iIndex] := {aHashers: [oHasher], iBytes: 0}
        aIndices.Push(iIndex), aExpected[iIndex] := StrLower(oEntry.sHash)
    }
    if !aIndices.Length
        return ["intBadCount", 0, iMissing]
    oTest := foExtractItems(ppArchive, aIndices, sPassword, lHasPassword, oTargets)
    if (oTest.iResult = 0x80004004)
        return ""
    iBad := 0
    for iIndex, oTarget in oTargets {
        sDigest := fsHasherFinish(oTarget.aHashers[1])
        fHasherFree(oTarget.aHashers[1])
        iBad += (oTest.oResults.Get(iIndex, -1) != 0 || sDigest != aExpected[iIndex])
    }
    return (iBad || iMissing) ? ["intBadCount", iBad, iMissing] : "intOk"
}

; Totals, newest dates, internal checksum, name warnings and compression level of a listed archive.
fAnalyzeItems(poRow, poOptions) {
    iUnpacked := 0, iFiles := 0, iFolders := 0, tNewestFiles := 0, tNewestAll := 0, iLargest := 0
    iBaseLength := StrLen(poRow.sFolder "\" fsArchiveBaseName(fsFileName(poRow.sPath))) + 1
    oCounts := Map(), oSeen := Map(), iMaxPath := 0, iLong := 0
    oSeen.CaseSense := true
    oFolderPaths := Map(), oFolderPaths.CaseSense := false   ; stored folders + folders implied by the paths
    for oItem in poRow.aItems {
        if oItem.lAlt
            continue
        sParent := RTrim(oItem.sPath, "\")
        if (oItem.lDir && sParent != "")
            oFolderPaths[sParent] := true
        while (iSlash := InStr(sParent, "\", , -1)) {
            sParent := SubStr(sParent, 1, iSlash - 1)
            if (sParent = "" || oFolderPaths.Has(sParent))
                break
            oFolderPaths[sParent] := true
        }
        if !InStr(oItem.sPath, "\") && !oItem.lDir && flIsInternalSumName(oItem.sPath) {
            poRow.sInternalPath := oItem.sPath, poRow.iInternalIndex := oItem.iIndex
            poRow.sInternalAlg := oExtensionAlgorithms[SubStr(oItem.sPath, StrLen(sInternalSumBase) + 2)]
            iFiles++, iUnpacked += oItem.iSize
            continue
        }
        if oItem.lDir
            iFolders++
        else {
            iFiles++, iUnpacked += oItem.iSize, iLargest := Max(iLargest, oItem.iSize)
            tNewestFiles := Max(tNewestFiles, oItem.tModified)
        }
        tNewestAll := Max(tNewestAll, oItem.tModified)
        for sComponent in StrSplit(oItem.sPath, "\")
            if !oSeen.Has(sComponent) {
                oSeen[sComponent] := true
                for sIssue in faNameIssues(sComponent)
                    oCounts[sIssue] := oCounts.Get(sIssue, 0) + 1
            }
        iPathLength := iBaseLength + StrLen(oItem.sPath)
        if (iPathLength > 259)
            iLong++, iMaxPath := Max(iMaxPath, iPathLength)
    }
    poRow.iUnpacked := iUnpacked, poRow.iFiles := iFiles, poRow.iFolders := iFolders, poRow.iFolderCount := oFolderPaths.Count
    poRow.tNewestFiles := tNewestFiles, poRow.tNewestAll := tNewestAll
    aNotes := []
    for sIssue in ["nNfd", "nChars", "nReserved", "nTrailing", "nMapped", "nSurrogate"]
        if oCounts.Has(sIssue)
            aNotes.Push([sIssue, oCounts[sIssue]])
    if iLong
        aNotes.Push(["nLong", iLong, iMaxPath]), poRow.lPathTooLong := true
    poRow.aNameNotes := aNotes, poRow.iMaxPath := iMaxPath
    fEstimateLevel(poRow, iLargest)
}

; Tells whether a root item name is an internal checksum file (___checksums.<known extension>).
flIsInternalSumName(psName) => StrLower(SubStr(psName, 1, StrLen(sInternalSumBase) + 1)) = sInternalSumBase "."
    && oExtensionAlgorithms.Has(SubStr(psName, StrLen(sInternalSumBase) + 2))

; Returns the issue keys of one name component: characters that change on Windows, NFD, reserved...
faNameIssues(psName) {
    aIssues := [], lAscii := true, lControl := false, lMapped := false, lSurrogate := false
    iPendingHigh := 0
    Loop Parse psName {
        iCode := Ord(A_LoopField)
        if iPendingHigh {
            iPendingHigh := 0
            if (iCode >= 0xDC00 && iCode <= 0xDFFF)
                continue          ; second half of a valid pair (emoji etc.): fine
            lSurrogate := true    ; a high surrogate without its low half
        }
        if (iCode < 0x20 || (iCode < 0x80 && InStr('<>:"|?*', A_LoopField)))
            lControl := true
        else if (iCode >= 0x80) {
            lAscii := false
            if (iCode >= 0xF001 && iCode <= 0xF07F)
                lMapped := true
            else if (iCode >= 0xD800 && iCode <= 0xDBFF)
                iPendingHigh := iCode
            else if (iCode >= 0xDC00 && iCode <= 0xDFFF)
                lSurrogate := true   ; a low surrogate without a high one before it
        }
    }
    if iPendingHigh
        lSurrogate := true
    if lControl
        aIssues.Push("nChars")
    if lMapped
        aIssues.Push("nMapped")
    if lSurrogate
        aIssues.Push("nSurrogate")
    sLast := SubStr(psName, -1)
    if ((sLast = "." || sLast = " ") && psName != "." && psName != "..")
        aIssues.Push("nTrailing")
    if CNameRules.flIsReservedBase(CNameRules.fsReservedBase(psName))
        aIssues.Push("nReserved")
    if (!lAscii && !lSurrogate && !(CNameRules.fsNfc(psName) == psName))
        aIssues.Push("nNfd")
    return aIssues
}

; Estimates the compression level from the method text (7z LZMA/LZMA2 dictionary).
;   poRow - row (sType, sMethod, lSolid, iUnpacked); piLargest - largest file size.
fEstimateLevel(poRow, piLargest) {
    poRow.lUltra := false, poRow.iDict := 0
    if (poRow.lStored := flMethodStored(poRow.sMethod)) {
        poRow.sLevel := "lvlStore"
        return
    }
    if (poRow.sType != "7z") {
        poRow.sLevel := ""
        return
    }
    iDict := 0, sFirstMethod := ""
    for sToken in StrSplit(poRow.sMethod, " ") {
        aParts := StrSplit(sToken, ":")
        if (sFirstMethod = "")
            sFirstMethod := aParts[1]
        if ((aParts[1] = "LZMA2" || aParts[1] = "LZMA") && aParts.Length >= 2)
            iDict := Max(iDict, fiDictBytes(aParts[2]))
    }
    poRow.iDict := iDict
    if !iDict {
        poRow.sLevel := sFirstMethod
        return
    }
    if (iDict >= iUltraDict) {
        poRow.sLevel := "lvlUltra", poRow.lUltra := true
        return
    }
    if (poRow.iUnpacked > 0 && (iDict >= poRow.iUnpacked || (!poRow.lSolid && iDict >= piLargest))) {
        poRow.sLevel := "lvlUltraSmall", poRow.lUltra := true   ; 7-Zip shrank the dictionary to the data
        return
    }
    iLevel := 1
    for iCandidate, iLevelDict in aLevelDict
        if (iDict >= iLevelDict)
            iLevel := iCandidate
    poRow.sLevel := "lvl" iLevel
}

; Tells whether a Method text means no compression at all: only "Copy" (7z) or "Store" (ZIP), encrypted or not.
flMethodStored(psMethod) {
    lStored := false
    for sToken in StrSplit(psMethod, " ") {
        if (sToken = "Copy" || sToken = "Store")
            lStored := true
        else if !(sToken = "" || sToken = "|" || InStr(sToken, "AES") || sToken = "ZipCrypto")
            return false
    }
    return lStored
}

; Dictionary size of a method parameter: "27" = 2^27 bytes, "1536m", "64k", "1g", plain bytes "b".
fiDictBytes(psText) {
    if IsInteger(psText)
        return Integer(psText) <= 40 ? 2 ** Integer(psText) : Integer(psText)
    sUnit := StrLower(SubStr(psText, -1)), sNumber := SubStr(psText, 1, -1)
    if !IsInteger(sNumber)
        return 0
    return Integer(sNumber) * (sUnit = "k" ? 1024 : sUnit = "m" ? 1024 ** 2 : sUnit = "g" ? 1024 ** 3 : 1)
}

; "Include folders" changed: the newest date shown follows it (no new scan needed).
fRefreshNewest() {
    if oApp.aRows.Length
        fRebuildGrid()
}

; Newest item date of a row under the current "Include folders" option (0 when unknown).
ftNewest(poRow) => oUi.chkInclFolders.Value ? poRow.tNewestAll : poRow.tNewestFiles

; ----------------------------------------------------------------------------- inspection through 7z.exe (fallback, Engine=exe)
; Same results as fInspectDll, by running 7z.exe (slower: one process per password tried).
fInspectExe(poRow, poOptions) {
    oList := foRun7zList(poRow.sPath, "", false, fsSfxSwitch(poRow))
    if (oList.iExit != 0) {
        if !InStr(oList.sOutput, "ncrypted") && !InStr(oList.sOutput, "assword") {
            poRow.sError := ["err7z", fsLastLines(oList.sOutput)]
            return
        }
        poRow.lHeaderEnc := true, poRow.lDataEnc := true
        for oCandidate in faPasswordPool(poRow) {
            if oApp.lCancel
                break
            if InStr(oCandidate.sPassword, '"')   ; cannot be passed to 7z.exe
                continue
            oList := foRun7zList(poRow.sPath, oCandidate.sPassword, true, fsSfxSwitch(poRow))
            if (oList.iExit = 0) {
                fSetFoundPassword(poRow, oCandidate)
                break
            }
        }
        if (poRow.sPassword = "") {
            poRow.lPending := true, poRow.sType := poRow.sKind = "7zsplit" ? "7z" : poRow.sKind = "sfx" ? poRow.sSfxFormat : poRow.sKind
            return
        }
    }
    fParseSltListing(poRow, oList.sOutput)
    if (poRow.sKind = "extra" && !InStr(",7z,zip,rar,rar5,udf,iso,cab,tar,gzip,bzip2,xz,", "," poRow.sType ",")) {   ; only formats this mode handles
        poRow.sError := "errNotArchive"
        return
    }
    poRow.lMismatch := !flFormatMatchesKind(poRow.sType, poRow.sKind)
    poRow.lListed := true
    if (InStr(",gzip,bzip2,xz,", "," poRow.sType ",") && poRow.aItems.Length = 1)
        fReadInnerTarExe(poRow)
    fAnalyzeItems(poRow, poOptions)
    if (poRow.lDataEnc && !poRow.lHeaderEnc) {
        iTestIndex := fiPasswordTestItem(poRow)
        if (iTestIndex >= 0) {
            sItemPath := poRow.aItems[iTestIndex + 1].sPath
            for oCandidate in faPasswordPool(poRow) {
                if oApp.lCancel
                    break
                if InStr(oCandidate.sPassword, '"')
                    continue
                aArguments := ["t", "-spd", "-p" oCandidate.sPassword]
                if (poRow.sKind = "sfx")
                    aArguments.Push(fsSfxSwitch(poRow))
                aArguments.Push("--", fs7zPath(poRow.sPath), sItemPath)
                if (foRun7zWait(aArguments).iExit = 0) {
                    fSetFoundPassword(poRow, oCandidate)
                    break
                }
            }
            poRow.lPending := poRow.sPassword = ""
        }
    }
    if poRow.lPending
        return
    if (poOptions.lIntegrity && !oApp.lCancel && !flQueueTest(poRow)) {
        aArguments := ["t"]
        if (poRow.sPassword != "")
            aArguments.Push("-p" poRow.sPassword)
        if (poRow.sKind = "sfx")
            aArguments.Push(fsSfxSwitch(poRow))
        aArguments.Push("--", fs7zPath(poRow.sPath))
        poRow.sIntegrity := foRun7zWait(aArguments).iExit = 0 ? "intOk" : ["intBad", 1]
    }
    if (poOptions.lVerifyInternal && poRow.sInternalPath != "")
        poRow.sInternalCheck := ["intNeedsDll"]
}

; Same as fReadInnerTar, through 7z.exe: "7z x -so" piped into "7z l -slt -ttar -si" (nothing written to
; disk). When the item is a tar, its entries replace the listing and the type becomes tar.gz/bz2/xz.
;   poRow - row listed by fParseSltListing as gzip, bzip2 or xz with one item.
fReadInnerTarExe(poRow) {
    oList := foRun7zTarPipe(poRow.sPath)
    oTemp := {sType: "", sMethod: "", lSolid: false, iBlocks: 0, aItems: [], lDataEnc: false}
    if (oList.iExit = 0)
        fParseSltListing(oTemp, oList.sOutput)
    fDebug("  inner tar (7z.exe): " oTemp.aItems.Length " item(s)" (oList.iExit != 0 ? " | not a tar / exit " oList.iExit : ""))
    if !oTemp.aItems.Length
        return
    sOuter := poRow.sType
    poRow.aItems := oTemp.aItems
    poRow.sType := "tar." Map("gzip", "gz", "bzip2", "bz2", "xz", "xz")[sOuter]
}

; Runs "7z x -so -- <file>" with its output piped into "7z l -slt -ttar -si", hidden, and waits (Cancel stops
; both). Only the pipe end each process needs is inheritable while it starts, so the lister sees the end of
; the data when the decoder exits. Returns {iExit (of the lister), sOutput}.
foRun7zTarPipe(psPath) {
    sExe := fsQuote7z(C7z.sExePath) " -sccUTF-8 -scsUTF-8 -bd"
    sDecode := sExe " x -so -- " fsQuote7z(fs7zPath(psPath))
    sList := sExe " l -slt -ttar -si"
    sLogFile := A_Temp "\" sAppName "-" DllCall("GetCurrentProcessId") "-scan.log"
    hRead := 0, hWrite := 0
    if !DllCall("CreatePipe", "Ptr*", &hRead, "Ptr*", &hWrite, "Ptr", 0, "UInt", 1024 * 1024)
        return {iExit: -1, sOutput: OSError(A_LastError).Message}
    DllCall("SetHandleInformation", "Ptr", hWrite, "UInt", 1, "UInt", 1)   ; HANDLE_FLAG_INHERIT
    oDecoder := foStartPiped(sDecode, 0, hWrite, "")
    DllCall("CloseHandle", "Ptr", hWrite)
    if !oDecoder.hProcess {
        DllCall("CloseHandle", "Ptr", hRead)
        return {iExit: -1, sOutput: oDecoder.sError}
    }
    DllCall("SetHandleInformation", "Ptr", hRead, "UInt", 1, "UInt", 1)
    oLister := foStartPiped(sList, hRead, 0, sLogFile)
    DllCall("CloseHandle", "Ptr", hRead)
    fDebug("  7z.exe pipe: " sDecode " | " sList)
    if !oLister.hProcess {
        fKillProcess(oDecoder)
        return {iExit: -1, sOutput: oLister.sError}
    }
    iTick := A_TickCount
    while (DllCall("WaitForSingleObject", "Ptr", oLister.hProcess, "UInt", 50, "UInt") = 0x102) {
        Sleep(10)
        if oApp.lCancel {
            fKillProcess(oLister), fKillProcess(oDecoder)
            try FileDelete(sLogFile)
            fDebug("  7z.exe pipe stopped by Cancel")
            return {iExit: -1, sOutput: ""}
        }
    }
    iExit := fiProcessExit(oLister)
    if (DllCall("WaitForSingleObject", "Ptr", oDecoder.hProcess, "UInt", 2000, "UInt") = 0x102)
        fKillProcess(oDecoder)
    else
        fiProcessExit(oDecoder)
    fDebug("  7z.exe pipe exit " iExit " | " (A_TickCount - iTick) " ms")
    sOutput := ""
    try sOutput := FileRead(sLogFile, "UTF-8")
    try FileDelete(sLogFile)
    return {iExit: iExit, sOutput: sOutput}
}

; Starts a hidden process with given standard handles (inherited). Standard input: phStdIn, or NUL when 0.
; Standard output: phStdOut, or psLogFile (created) when 0; error output: psLogFile, or NUL when "".
; Returns {hProcess (0 on failure), iPid, sError}.
foStartPiped(psCommand, phStdIn, phStdOut, psLogFile) {
    oResult := {hProcess: 0, iPid: 0, sError: ""}
    oSecurity := Buffer(24, 0)                    ; SECURITY_ATTRIBUTES, inheritable handles
    NumPut("UInt", 24, oSecurity, 0), NumPut("Int", 1, oSecurity, 16)
    hLog := -1
    if (psLogFile != "") {
        hLog := DllCall("CreateFileW", "Str", fsLongPath(psLogFile), "UInt", 0x40000000, "UInt", 3, "Ptr", oSecurity, "UInt", 2, "UInt", 0x80, "Ptr", 0, "Ptr")
        if (hLog = -1) {
            oResult.sError := OSError(A_LastError).Message
            return oResult
        }
    }
    hNul := DllCall("CreateFileW", "Str", "NUL", "UInt", 0xC0000000, "UInt", 3, "Ptr", oSecurity, "UInt", 3, "UInt", 0, "Ptr", 0, "Ptr")
    hNulPtr := hNul = -1 ? 0 : hNul
    oStartup := Buffer(104, 0)                    ; STARTUPINFOW (x64)
    NumPut("UInt", 104, oStartup, 0)
    NumPut("UInt", 0x101, oStartup, 60)           ; STARTF_USESTDHANDLES | STARTF_USESHOWWINDOW
    NumPut("UShort", 0, oStartup, 64)             ; SW_HIDE
    NumPut("Ptr", phStdIn ? phStdIn : hNulPtr, oStartup, 80)
    NumPut("Ptr", phStdOut ? phStdOut : hLog != -1 ? hLog : hNulPtr, oStartup, 88)
    NumPut("Ptr", hLog != -1 ? hLog : hNulPtr, oStartup, 96)
    oProcessInfo := Buffer(24, 0)
    sCommandLine := psCommand   ; CreateProcessW may modify the buffer
    lStarted := DllCall("CreateProcessW", "Ptr", 0, "Str", sCommandLine, "Ptr", 0, "Ptr", 0, "Int", 1
        , "UInt", 0x08000400                   ; CREATE_NO_WINDOW | CREATE_UNICODE_ENVIRONMENT
        , "Ptr", 0, "Ptr", 0, "Ptr", oStartup, "Ptr", oProcessInfo)
    iLastError := A_LastError
    if (hLog != -1)
        DllCall("CloseHandle", "Ptr", hLog)
    if (hNul != -1)
        DllCall("CloseHandle", "Ptr", hNul)
    if !lStarted {
        oResult.sError := OSError(iLastError).Message
        return oResult
    }
    DllCall("CloseHandle", "Ptr", NumGet(oProcessInfo, 8, "Ptr"))   ; thread handle
    oResult.hProcess := NumGet(oProcessInfo, 0, "Ptr"), oResult.iPid := NumGet(oProcessInfo, 16, "UInt")
    return oResult
}

; 7z.exe switch with the archive format of a self-extracting file ("" for the other rows). Without it 7z.exe
; opens some of them (signed ones, WinZip's) as a program and lists its sections.
fsSfxSwitch(poRow) => poRow.sKind = "sfx" ? "-t" poRow.sSfxFormat : ""

; Runs "7z l -slt" (with a password when given; psSwitch - one more switch). Returns {iExit, sOutput}.
foRun7zList(psPath, psPassword, plHasPassword, psSwitch := "") {
    aArguments := ["l", "-slt"]
    if (psSwitch != "")
        aArguments.Push(psSwitch)
    if plHasPassword
        aArguments.Push("-p" psPassword)
    aArguments.Push("--", fs7zPath(psPath))
    return foRun7zWait(aArguments)
}

; Runs 7z.exe hidden and waits (UTF-8 output, stdin = NUL so it never waits for a password).
;   paArguments - arguments (each quoted for the command line). Returns {iExit, sOutput}.
foRun7zWait(paArguments) {
    sCommand := fsQuote7z(C7z.sExePath) " -sccUTF-8 -scsUTF-8 -bd"
    for sArgument in paArguments
        sCommand .= " " fsQuote7z(sArgument)
    sLogFile := A_Temp "\" sAppName "-" DllCall("GetCurrentProcessId") "-scan.log"
    oProcess := foStartProcess(sCommand, "", sLogFile)
    fDebug("  7z.exe " fsMaskPasswords(sCommand))
    iTick := A_TickCount
    if !oProcess.hProcess
        return {iExit: -1, sOutput: oProcess.sError}
    ; waits without freezing the window; Cancel stops 7z.exe
    while (DllCall("WaitForSingleObject", "Ptr", oProcess.hProcess, "UInt", 50, "UInt") = 0x102) {
        Sleep(10)
        if oApp.lCancel {
            fKillProcess(oProcess)
            try FileDelete(sLogFile)
            fDebug("  7z.exe stopped by Cancel")
            return {iExit: -1, sOutput: ""}
        }
    }
    iExit := fiProcessExit(oProcess)
    fDebug("  7z.exe exit " iExit " | " (A_TickCount - iTick) " ms")
    sOutput := ""
    try sOutput := FileRead(sLogFile, "UTF-8")
    try FileDelete(sLogFile)
    return {iExit: iExit, sOutput: sOutput}
}

; Parses the "-slt" listing into the row (type, method, solid, blocks, items).
fParseSltListing(poRow, psOutput) {
    sText := StrReplace(psOutput, "`r", "")
    iItemsStart := InStr(sText, "`n----------`n")
    sHeader := iItemsStart ? SubStr(sText, 1, iItemsStart) : sText
    sBody := iItemsStart ? SubStr(sText, iItemsStart + 12) : ""
    oHeader := foSltFields(sHeader)
    sType := StrLower(oHeader.Get("Type", ""))
    poRow.sType := sType = "rar5" ? "rar5" : sType = "rar" ? "rar" : sType = "zip" ? "zip" : sType = "7z" ? "7z" : sType
    poRow.sMethod := oHeader.Get("Method", "")
    poRow.lSolid := oHeader.Get("Solid", "") = "+"
    poRow.iBlocks := IsInteger(oHeader.Get("Blocks", "")) ? Integer(oHeader["Blocks"]) : 0
    aItems := [], oMethods := Map(), aMethodOrder := []
    for sBlock in StrSplit(sBody, "`n`n") {
        if !InStr(sBlock, "Path = ")
            continue
        oFields := foSltFields(sBlock)
        sAttributes := oFields.Get("Attributes", "")
        lDir := oFields.Get("Folder", "") = "+" || SubStr(sAttributes, 1, 1) = "D"
        sCrc := oFields.Get("CRC", "")
        sBlockNumber := oFields.Get("Block", "")
        oItem := {iIndex: aItems.Length, sPath: oFields.Get("Path", ""), lDir: lDir
            , iSize: IsInteger(oFields.Get("Size", "")) ? Integer(oFields["Size"]) : 0
            , iCrc: sCrc != "" ? Integer("0x" sCrc) : -1, iBlock: IsInteger(sBlockNumber) ? Integer(sBlockNumber) : -1
            , tModified: ftLocalTextToFiletime(oFields.Get("Modified", "")), tCreated: ftLocalTextToFiletime(oFields.Get("Created", ""))
            , iAttr: fiAttributeLetters(sAttributes), lEnc: oFields.Get("Encrypted", "") = "+"
            , lAlt: InStr(oFields.Get("Path", ""), ":") > 0, lSplitBefore: oFields.Get("Split Before", "") = "+"}
        if oItem.lEnc
            poRow.lDataEnc := true
        sItemMethod := oFields.Get("Method", "")
        if (poRow.sMethod = "" && sItemMethod != "" && !lDir && !oMethods.Has(sItemMethod) && aMethodOrder.Length < 3)
            oMethods[sItemMethod] := true, aMethodOrder.Push(sItemMethod)
        aItems.Push(oItem)
    }
    if (poRow.sMethod = "")
        poRow.sMethod := fsJoinArray(aMethodOrder, " | ")
    poRow.aItems := aItems
}

; "Key = Value" lines of one -slt block -> Map (first occurrence wins).
foSltFields(psBlock) {
    oFields := Map()
    Loop Parse psBlock, "`n" {
        iEqual := InStr(A_LoopField, " = ")
        if (iEqual > 1) {
            sKey := SubStr(A_LoopField, 1, iEqual - 1)
            if !oFields.Has(sKey)
                oFields[sKey] := SubStr(A_LoopField, iEqual + 3)
        }
    }
    return oFields
}

; Attribute letters of a 7z listing ("RHSDA...") -> attribute bits.
fiAttributeLetters(psText) {
    iAttributes := 0
    for sLetter, iBit in Map("R", 1, "H", 2, "S", 4, "D", 0x10, "A", 0x20)
        if InStr(SubStr(psText, 1, 6), sLetter, true)
            iAttributes |= iBit
    return iAttributes
}

; Local time text "yyyy-mm-dd hh:mm:ss[.fffffff]" -> FILETIME (UTC), 0 when empty or invalid.
ftLocalTextToFiletime(psText) {
    sMarked := Chr(1) psText Chr(1)
    if !RegExMatch(sMarked, "^\x01(\d{4})-(\d\d)-(\d\d) (\d\d):(\d\d):(\d\d)(?:\.(\d{1,7}))?", &oMatch)
        return 0
    oLocal := Buffer(16, 0), oUtc := Buffer(16, 0), oFileTime := Buffer(8, 0)
    for iOffset, iValue in Map(0, oMatch[1], 2, oMatch[2], 6, oMatch[3], 8, oMatch[4], 10, oMatch[5], 12, oMatch[6])
        NumPut("UShort", Integer(iValue), oLocal, iOffset)
    if !DllCall("TzSpecificLocalTimeToSystemTime", "Ptr", 0, "Ptr", oLocal, "Ptr", oUtc)
        return 0
    if !DllCall("SystemTimeToFileTime", "Ptr", oUtc, "Ptr", oFileTime)
        return 0
    sFraction := oMatch[7]
    return NumGet(oFileTime, 0, "Int64") + (sFraction != "" ? Integer(SubStr(sFraction "0000000", 1, 7)) : 0)
}

; Last lines of a 7z output (for error messages).
fsLastLines(psOutput, piLines := 3) {
    aLines := []
    Loop Parse StrReplace(psOutput, "`r", ""), "`n" {
        sLine := Trim(A_LoopField)
        if (sLine != "")
            aLines.Push(sLine)
    }
    sText := ""
    Loop Min(piLines, aLines.Length)
        sText := aLines[aLines.Length - A_Index + 1] (sText = "" ? "" : " | ") sText
    return sText
}

; ----------------------------------------------------------------------------- grid
; Visible texts of a row (one per visible column) followed by the hidden sort values.
faRowFields(poRow) {
    if (oApp.iMode = iAnyFileMode)
        return faAnyFileRowFields(poRow)
    if (oApp.iMode != 1)
        return faSignedRowFields(poRow)
    sStatus := poRow.sJob != "" ? fsNoteText(poRow.sJob) : poRow.sError != "" ? fsNoteText(IsObject(poRow.sError) ? poRow.sError : [poRow.sError])
        : poRow.sRepackedAs != "" ? fsLoc("stRepacked", fsShownPath(poRow.sRepackedAs))
        : poRow.lPending ? fsLoc("stPending") : poRow.lCandidate ? fsLoc("stCandidate") : poRow.lListed ? fsLoc("stOk") : ""
    sType := poRow.sType = "" ? "" : StrUpper(poRow.sType = "7zsplit" ? "7z" : poRow.sType)
    if (poRow.sKind = "sfx" && sType != "")
        sType .= " SFX"
    if (poRow.aParts.Length > 1)
        sType .= " ×" poRow.aParts.Length
    if poRow.lMismatch
        sType .= " " fsLoc("typeMismatch", StrUpper(fsExtension(poRow.sPath, 2)))
    sUnpacked := poRow.iUnpacked >= 0 ? fsFormatBytes(poRow.iUnpacked) : poRow.lHeaderEnc ? fsLoc("encryptedShort") : ""
    fRatio := poRow.iUnpacked > 0 ? poRow.iSize * 100 / poRow.iUnpacked : -1
    sRatio := fRatio >= 0 ? fsFormatNumber(fRatio, 1) " %" : ""
    sLevel := poRow.sLevel = "" ? "" : oStrings.Has(poRow.sLevel) ? fsLoc(poRow.sLevel) : poRow.sLevel
    if (poRow.sType = "7z" && poRow.sLevel != "" && !poRow.lStored)
        sLevel .= poRow.lSolid ? "" : " · " fsLoc("notSolid")
    sProtection := poRow.lHeaderEnc ? fsLoc("protNames") : poRow.lDataEnc ? fsLoc("protData") : poRow.lListed ? fsLoc("protNone") : ""
    sSource := poRow.sPwdSource != "" ? fsLoc(poRow.sPwdSource) : ""
    tNewest := ftNewest(poRow)
    sNewest := tNewest ? fsFileTimeToText(tNewest, false) : poRow.lHeaderEnc && !poRow.lListed ? fsLoc("encryptedShort") : ""
    xDelta := fxDateDelta(poRow, iColDelta), xDeltaSig := fxDateDelta(poRow, iColDeltaSig)
    sInternal := poRow.sInternalAlg = "" ? (poRow.lListed ? "—" : "") : oAlgorithms[poRow.sInternalAlg].sDisplay
    if (poRow.sInternalCheck != "")
        sInternal .= " " (poRow.sInternalCheck = "intOk" ? "✓" : "✗ " fsNoteText(poRow.sInternalCheck))
    sIntegrity := poRow.sIntegrity = "" ? "" : poRow.sIntegrity = "intOk" ? fsLoc("intOk") : fsNoteText(poRow.sIntegrity)
    aNotes := []
    for aNote in poRow.aNameNotes
        aNotes.Push(fsNoteText(aNote))
    return [sStatus, fsRelativeToRoot(poRow.sPath), sType, fsFormatBytes(poRow.iSize), sUnpacked, sRatio, poRow.sMethod, sLevel
        , sProtection, poRow.sPassword, sSource, fsFileTimeToText(poRow.tModified, false), sNewest, sInternal, fsSumsText(poRow)
        , sIntegrity, fsJoinArray(aNotes, " · ")
        , poRow.iLinks > 1 ? poRow.iLinks : ""
        , poRow.sDuplicateOf = "" ? "" : poRow.lDuplicateSameFile ? fsLoc("dupSameFile", poRow.sDuplicateOf) : poRow.sDuplicateOf
        , poRow.iSignatures && !poRow.tSigned ? fsLoc("stSignedNoDate") : poRow.tSigned ? fsFileTimeToText(poRow.tSigned, false) : "", fsSignatureSource(poRow)
        , poRow.lListed ? poRow.iFiles : "", poRow.lListed ? poRow.iFolderCount : ""
        , fsDeltaText(xDelta), poRow.sCloudMd5, poRow.sPlace = "" ? "" : fsLoc(poRow.sPlace), fsRootText(poRow), fsDeltaText(xDeltaSig), fsSymlinkText(poRow)
        , poRow.iIndex, poRow.iSize, poRow.iUnpacked, fRatio, xDelta, xDeltaSig]
}

; Difference between a date of a row plus the time offset and the file's modified date, in 100 ns units but in whole
; seconds (positive = that date is newer than the file's); "" when the row does not have that date.
;   piColumn - iColDelta: newest item, metadata or document date; iColDeltaSig: signature date.
fxDateDelta(poRow, piColumn) => (tDate := ftWithOffset(piColumn = iColDeltaSig ? poRow.tSigned : ftNewest(poRow))) ? fiTimeDelta(poRow.tModified, tDate, false) : ""

; Text of the difference columns: empty without a date to compare with and when both dates are equal.
fsDeltaText(pxDelta) => pxDelta = "" || pxDelta = 0 ? "" : fsFormatDelta(pxDelta, false)

; Text of the "Symlink" column.
fsSymlinkText(poRow) => poRow.lSymlink ? fsLoc("isSymlink") : ""

; Where the signature date of a row comes from, with the number of signatures when there are several.
fsSignatureSource(poRow) => poRow.sSigKind != "" ? fsLoc(poRow.sSigKind) (poRow.iSignatures > 1 ? " (" fsLoc("sigCount", poRow.iSignatures) ")" : "")
    : poRow.iSignatures > 1 ? fsLoc("sigCount", poRow.iSignatures) : ""

; Grid texts of a row of modes 2-4 (signed files and documents); the archive columns stay empty.
faSignedRowFields(poRow) {
    sStatus := poRow.sJob != "" ? fsNoteText(poRow.sJob) : poRow.sError != "" ? fsNoteText(IsObject(poRow.sError) ? poRow.sError : [poRow.sError])
        : fsSignedStatus(poRow)
    tMeta := ftNewest(poRow), xDelta := fxDateDelta(poRow, iColDelta), xDeltaSig := fxDateDelta(poRow, iColDeltaSig)
    aSources := []
    if ((sSignature := fsSignatureSource(poRow)) != "")
        aSources.Push(sSignature)
    if (poRow.sMetaKind != "")
        aSources.Push(fsLoc(poRow.sMetaKind))
    return [sStatus, fsRelativeToRoot(poRow.sPath), poRow.sType, fsFormatBytes(poRow.iSize), "", "", "", "", "", "", ""
        , fsFileTimeToText(poRow.tModified, false), fsFileTimeToText(tMeta, false), "", fsSumsText(poRow), "", ""
        , poRow.iLinks > 1 ? poRow.iLinks : ""
        , poRow.sDuplicateOf = "" ? "" : poRow.lDuplicateSameFile ? fsLoc("dupSameFile", poRow.sDuplicateOf) : poRow.sDuplicateOf
        , poRow.tSigned ? fsFileTimeToText(poRow.tSigned, false) : "", fsJoinArray(aSources, " · "), "", ""
        , fsDeltaText(xDelta), poRow.sCloudMd5, poRow.sPlace = "" ? "" : fsLoc(poRow.sPlace), fsRootText(poRow), fsDeltaText(xDeltaSig), fsSymlinkText(poRow)
        , poRow.iIndex, poRow.iSize, -1, -1, xDelta, xDeltaSig]
}

; Status of a row of modes 2-4: "OK" when the file already has the best date and it came from a
; timestamp, "OK (partial: …)" when it already has the best date but that date is the signer's clock or
; the metadata/document date; otherwise whether it is signed (and "no date" when it has none).
fsSignedStatus(poRow) {
    sState := fsDateState(poRow)
    if (sState = "ok")
        return fsLoc("stOk")
    if (sState = "partial")
        return fsLoc("stOkPartial", fsLoc(poRow.tSigned ? "partialSigning" : oApp.iMode = 4 ? "partialDocument" : "partialMetadata"))
    sText := fsLoc(poRow.tSigned ? "stSigned" : poRow.iSignatures ? "stSignedNoDate" : "stUnsigned")
    if (!poRow.tSigned && !ftNewest(poRow))
        sText .= " · " fsLoc("stNoDate")
    else if (poRow.tSigned && poRow.sSigKind != "sigTimestamp" && poRow.sSigKind != "sigCounter")
        sText .= " · " fsLoc("stNoTimestamp")
    return sText
}

; The date a row should get: archives the newest item; signed files and documents the signature date,
; else the metadata/document date; plus the date offset. 0 when there is none.
ftBestDate(poRow) => ftWithOffset(oApp.iMode = 1 || !poRow.tSigned ? ftNewest(poRow) : poRow.tSigned)

; A date (FILETIME) plus the date offset; 0 (no date) stays 0, and so does a result before the year 1601.
;   piOffset - offset in 100 ns units (default: the one of the field).
ftWithOffset(ptDate, piOffset := oApp.iDateOffset) => ptDate > 0 ? Max(0, ptDate + piOffset) : 0

; Reads a date offset typed by the user: up to four numbers, "days hours:minutes:seconds", all optional.
; A single number is hours ("3"), two with ":" are hours:minutes ("3:30"), three hours:minutes:seconds. Days come
; before the time, with a "d" or only a space: "2d", "1d -3", "1 -3" (1 day, -3 hours), "2 0" (2 days). An empty
; place is zero: "3::15", ":20". A sign holds from its number (or empty place) on until the next sign, also before
; a zero: "+1d -3:+20:15", "-0:20" = -20 minutes. Minutes and seconds may exceed 59. Empty text = no offset.
; Same rules in ArchiveRepacker and TimestampSync.
;   psText - text of the field. Returns {lOk, i100ns} (offset in 100 ns units; 0 when not valid).
foParseDateOffset(psText) {
    oOffset := {lOk: true, i100ns: 0}
    psText := Trim(StrReplace(psText, Chr(0x2212), "-"), " `t")   ; typographic minus sign
    if (psText = "")
        return oOffset
    try lMatches := RegExMatch(psText, "\d") && !RegExMatch(psText, "[+-]$") && RegExMatch(psText
        , "i)^(?:([+-]?)\s*(\d{1,5})(?:\s*d\s*|\s+(?=[+\-:\d])))?([+-]?)\s*(\d{0,6})(?::\s*([+-]?)\s*(\d{0,6})(?::\s*([+-]?)\s*(\d{0,6}))?)?$", &oMatch)
    catch   ; text that the regular expressions of AutoHotkey refuse
        lMatches := false
    if !lMatches {
        oOffset.lOk := false
        return oOffset
    }
    iSign := 1, iSeconds := 0
    for iUnit in [86400, 3600, 60, 1] {   ; days, hours, minutes, seconds
        if (oMatch[A_Index * 2 - 1] != "")
            iSign := oMatch[A_Index * 2 - 1] = "-" ? -1 : 1
        if (oMatch[A_Index * 2] != "")
            iSeconds += iSign * Integer(oMatch[A_Index * 2]) * iUnit
    }
    oOffset.i100ns := iSeconds * 10000000
    return oOffset
}

; "Date offset" changed: the new value counts at once, the list follows a moment after the last key. A text that
; is not an offset turns red and keeps the last valid value for the list.
fOnDateOffsetChanged(*) {
    oOffset := foParseDateOffset(oUi.edDateOffset.Value)
    oUi.edDateOffset.SetFont(oOffset.lOk ? "cDefault" : "cRed")
    oApp.lDateOffsetOk := oOffset.lOk
    if (oOffset.lOk && oOffset.i100ns != oApp.iDateOffset) {
        oApp.iDateOffset := oOffset.i100ns
        SetTimer(fRefreshOffsetRows, -400)
    }
    fUpdateButtonStates()
}

; The offset as it was understood ("+21h"), for the tooltip and the help.
fsOffsetText() => oApp.lDateOffsetOk ? fsFormatDelta(oApp.iDateOffset) : fsLoc("offsetInvalid")

; "?" button beside the offset.
fShowOffsetHelp(*) {
    oMainWin.Opt("+OwnDialogs")
    sTyped := Trim(oUi.edDateOffset.Value)
    MsgBox(fsLoc("offsetHelp") (sTyped = "" ? "" : "`n`n" fsLoc("offsetHelpNow", sTyped, fsOffsetText())), sAppName fsLoc("offsetHelpTitle"), "Iconi")
}

fRefreshOffsetRows() {
    if oApp.lBusy {   ; not in the middle of an operation
        SetTimer(fRefreshOffsetRows, -400)
        return
    }
    fRefreshNewest()
    fUpdateButtonStates()
}

; Date state of a row: "ok" (modified date already the best one, from the best kind of source: newest
; item for archives, or the signature date of a self-extracting one; a timestamp for signed files), "partial" (already the best date available, but from
; a weaker source), "" (different, or no date).
fsDateState(poRow) {
    if (oApp.iMode = 1 && poRow.tSigned && poRow.tModified // 10000000 = ftWithOffset(poRow.tSigned) // 10000000)
        return "ok"
    tBest := ftBestDate(poRow)
    if (!tBest || poRow.tModified // 10000000 != tBest // 10000000)
        return ""
    if (oApp.iMode = 1)
        return "ok"
    return poRow.sSigKind = "sigTimestamp" || poRow.sSigKind = "sigCounter" ? "ok" : "partial"
}

; True when the display filters hide a row ("Hide invalid", "Hide already OK" - partial OK stays).
; Mode 5 has its own option for the missing files instead of "Hide invalid".
flRowHidden(poRow) => (oApp.iMode = iAnyFileMode ? !oUi.chkListMissing.Value && poRow.lMissing : oUi.chkHideInvalid.Value && poRow.lInvalid) || (oUi.chkHideOk.Value
    && (oApp.iMode = iAnyFileMode ? fsSumState(poRow) : fsDateState(poRow)) = "ok")

fAddGridRow(poRow) {
    if !flRowHidden(poRow)
        poRow.iGridRow := oUi.lv.Add("", faNewCells(poRow)*)
}

; Rewrites the grid line of a row (wherever sorting put it).
fUpdateGridRow(poRow) {
    if (iGridRow := fiGridRowOf(poRow)) {
        aCells := faNewCells(poRow, true)
        if aCells.Length
            oUi.lv.Modify(iGridRow, "", aCells*)
    }
}

; Cells of a row that have to be written in the grid, the others left out: each cell is a call to the list view, half
; of them are empty, and an update normally changes one or two. Also notes the widths and the texts (poRow.aShown).
;   plUpdate - true: only the cells that changed since they were written ([] = none); false: new line, all that have text.
faNewCells(poRow, plUpdate := false) {
    aFields := faRowFields(poRow), fNoteWidths(aFields)
    aShown := plUpdate ? poRow.aShown : [], poRow.aShown := aFields.Clone(), lAny := false
    Loop aFields.Length {
        if (A_Index != iDeltaSortColumn && A_Index != iDeltaSigSortColumn && String(aFields[A_Index]) == (aShown.Length ? String(aShown[A_Index]) : ""))   ; a sort writes its own keys in those columns
            aFields.Delete(A_Index)
        else
            lAny := true
    }
    return lAny ? aFields : []
}

fiGridRowOf(poRow) {
    iCount := oUi.lv.GetCount()
    if (poRow.iGridRow >= 1 && poRow.iGridRow <= iCount && Integer(oUi.lv.GetText(poRow.iGridRow, iIndexColumn)) = poRow.iIndex)
        return poRow.iGridRow   ; still where it was last seen
    iLast := Max(0, Min(poRow.iGridRow, iCount))   ; deleted lines move the others up: nearest line above first
    Loop iLast
        if (Integer(oUi.lv.GetText(iLast + 1 - A_Index, iIndexColumn)) = poRow.iIndex)
            return poRow.iGridRow := iLast + 1 - A_Index
    Loop iCount - iLast
        if (Integer(oUi.lv.GetText(iLast + A_Index, iIndexColumn)) = poRow.iIndex)
            return poRow.iGridRow := iLast + A_Index
    return 0
}

foRowAt(piGridRow) => oApp.aRows[Integer(oUi.lv.GetText(piGridRow, iIndexColumn))]

; Rebuilds every grid line keeping the check marks.
fRebuildGrid() {
    oChecked := Map()
    for iIndex in faCheckedIndexes()
        oChecked[iIndex] := true
    iTick := A_TickCount
    oUi.lv.Opt("-Redraw")
    fClearGrid()
    for iIndex, oRow in oApp.aRows {
        if !(iIndex & 255)
            fShowProgress(fsLoc("sbArrangingRows", iIndex, oApp.aRows.Length))
        if (!oRow.lRemoved && !flRowHidden(oRow)) {
            oRow.iGridRow := oUi.lv.Add(oChecked.Has(oRow.iIndex) ? "Check" : "", faNewCells(oRow)*)
        }
    }
    fApplyColumnLayout()
    fApplyGrouping()
    oUi.lv.Opt("+Redraw")
    fiDebugStep("grid filled again: " oUi.lv.GetCount() " line(s)", iTick)
}

; Empties the grid and the widths noted for its columns.
fClearGrid() {
    oUi.lv.Delete()
    oApp.aTextWidths := [], oApp.aWidestTexts := []
    Loop aColumnKeys.Length
        oApp.aTextWidths.Push(0), oApp.aWidestTexts.Push("")
}

; Notes the widest text of each column as the lines are written: in a long grid the list view would measure every
; line each time a column is fitted, for seconds. Only texts almost as long as the widest one so far are measured.
;   paFields - texts of a line (faRowFields).
fNoteWidths(paFields) {
    Loop aColumnKeys.Length {
        sText := paFields[A_Index], sWidest := oApp.aWidestTexts[A_Index]
        if (sText = "" || sText == sWidest || StrLen(sText) * 10 < StrLen(sWidest) * 7 || oApp.aTextWidths[A_Index] >= 2000)
            continue
        iWidth := SendMessage(0x1057, 0, StrPtr(String(sText)), oUi.lv)   ; LVM_GETSTRINGWIDTHW
        if (iWidth > oApp.aTextWidths[A_Index])
            oApp.aTextWidths[A_Index] := iWidth, oApp.aWidestTexts[A_Index] := sText
    }
}

; Row indexes (oApp.aRows) of the checked grid lines.
faCheckedIndexes() {
    aIndexes := [], iGridRow := 0
    while (iGridRow := oUi.lv.GetNext(iGridRow, "Checked"))
        aIndexes.Push(Integer(oUi.lv.GetText(iGridRow, iIndexColumn)))
    return aIndexes
}

; Decides the date columns to show and fits the visible columns to content and header (paths capped); hidden columns stay at 0.
fApplyColumnLayout() {
    fNoteShownColumns()
    aOrder := faVisibleColumns(), oPlaced := Map()
    for iColumn in aOrder
        oPlaced[iColumn] := true
    Loop aColumnKeys.Length {
        if !oPlaced.Has(A_Index)
            oUi.lv.ModifyCol(A_Index, 0)
        else
            fFitColumn(A_Index, "", A_Index = iColPath ? 520 : A_Index = 7 ? 220 : A_Index = iColNames ? 360 : A_Index = iColStatus ? 300
                : A_Index = iColDateSource || A_Index = iColRoot ? 360 : 0)
    }
    ; display order: the visible columns first
    Loop iDeltaSigSortColumn
        if !oPlaced.Has(A_Index)
            aOrder.Push(A_Index)
    oOrder := Buffer(4 * aOrder.Length, 0)
    for iPosition, iColumn in aOrder
        NumPut("Int", iColumn - 1, oOrder, (iPosition - 1) * 4)
    SendMessage(0x103A, aOrder.Length, oOrder.Ptr, oUi.lv)   ; LVM_SETCOLUMNORDERARRAY
    DllCall("InvalidateRect", "Ptr", oUi.lv.Hwnd, "Ptr", 0, "Int", true)   ; that message moves the titles only: the rows need a paint
    fFillGroupList()
    fScheduleGridFit()
}

; "↔" button: every column fitted and placed as when the grid was filled, whatever was changed by hand.
fFitColumnsAgain(*) {
    if oApp.lBusy
        return
    oUi.lv.Opt("-Redraw")
    fApplyColumnLayout()
    oUi.lv.Opt("+Redraw")
}

fFitColumn(piColumn, psSample, piMaxWidth := 0) {
    if (oUi.lv.GetCount() > 1000) {   ; from the widths noted; 12 px = the margins that the list view adds (the first column has the check box too)
        sTitle := fsColumnTitle(piColumn)
        iContentWidth := !oApp.aTextWidths[piColumn] ? 0 : oApp.aTextWidths[piColumn] + 12 + (piColumn = 1 ? Ceil(22 * A_ScreenDPI / 96) : 0)
        iHeaderWidth := SendMessage(0x1057, 0, StrPtr(sTitle), oUi.lv) + Ceil(18 * A_ScreenDPI / 96)
    } else {
        oUi.lv.ModifyCol(piColumn, "Auto")
        iContentWidth := SendMessage(0x101D, piColumn - 1, 0, oUi.lv)
        oUi.lv.ModifyCol(piColumn, "AutoHdr")
        iHeaderWidth := SendMessage(0x101D, piColumn - 1, 0, oUi.lv)
    }
    if (piColumn = iColPath && iContentWidth)
        iContentWidth += foSmallIcons().iRoom   ; drawn by fDrawPathCell: the list view does not know of it
    iSampleWidth := psSample = "" ? 0 : SendMessage(0x1057, 0, StrPtr(psSample), oUi.lv) + 12
    iWidth := Max(iContentWidth, iHeaderWidth, iSampleWidth)
    iMaxPixels := Round(piMaxWidth * CUiScale.nFactor)
    if (iMaxPixels && iWidth > iMaxPixels)
        iWidth := Max(iMaxPixels, iHeaderWidth)
    SendMessage(0x101E, piColumn - 1, iWidth, oUi.lv)
}

; Striped rows (every other row slightly darker), selection keeps the system highlight. Then the cell of the file name is
; drawn again with the icon of the file type (fDrawPathCell).
fOnGridCustomDraw(poListView, piParam) {
    static iStripeColor := fiStripeColor()
    iDrawStage := NumGet(piParam, 24, "UInt")
    if (iDrawStage = 0x1) {                              ; CDDS_PREPAINT
        if oApp.oStripes.Count
            SetTimer(fAlignGrid, -80)                    ; scrolled, or a group collapsed or expanded: once it stops
        return 0x20
    }
    if (iDrawStage != 0x10001 && iDrawStage != 0x10002)  ; CDDS_ITEMPREPAINT, CDDS_ITEMPOSTPAINT
        return 0
    iRow := NumGet(piParam, 56, "UPtr")
    lSelected := SendMessage(0x102C, iRow, 0x2, poListView)
    ; display position: the item index, or its position inside its group in group view
    lStriped := (oApp.oStripes.Count ? oApp.oStripes.Get(iRow, false) : Mod(iRow, 2) = 1) && !lSelected
    lRed := false, oDrawnRow := ""
    try {   ; invalid / damaged files in red
        oDrawnRow := oApp.aRows[Integer(poListView.GetText(iRow + 1, iIndexColumn))]
        lRed := !lSelected && (oDrawnRow.lInvalid || (oApp.iMode = iAnyFileMode && fsSumState(oDrawnRow) = "bad"))
    }
    if (iDrawStage = 0x10001) {
        if lStriped
            NumPut("UInt", iStripeColor, piParam, 84)
        if lRed
            NumPut("UInt", 0x0000C0, piParam, 80)   ; clrText (BGR)
        return 0x2 | 0x10                                ; CDRF_NEWFONT | CDRF_NOTIFYPOSTPAINT
    }
    if oDrawnRow {
        iBack := 5, iText := 8                           ; COLOR_WINDOW, COLOR_WINDOWTEXT
        if lSelected                                     ; as the list view paints it: COLOR_HIGHLIGHT, or COLOR_BTNFACE while the focus is elsewhere
            lFocused := DllCall("GetFocus", "Ptr") = poListView.Hwnd, iBack := lFocused ? 13 : 15, iText := lFocused ? 14 : 18
        fDrawPathCell(poListView, NumGet(piParam, 32, "Ptr"), iRow, oDrawnRow.sPath
            , lStriped ? iStripeColor : DllCall("GetSysColor", "Int", iBack, "UInt"), lRed ? 0x0000C0 : DllCall("GetSysColor", "Int", iText, "UInt"))
    }
    return 0
}

; Draws the cell of the file name again, over what the list view has just drawn: icon, then the text. (An image list in
; the grid would leave an empty place in the first column, and cost time in every line of a long list.)
;   phDc - device context; piRow - 0-based line; psPath - file; piBackColor, piTextColor - colours of the line (BGR).
fDrawPathCell(poListView, phDc, piRow, psPath, piBackColor, piTextColor) {
    oRect := Buffer(16, 0), NumPut("Int", 0, "Int", iColPath - 1, oRect)   ; in: LVIR_BOUNDS, column
    if ((iIcon := fiTypeIcon(StrLower(fsExtension(fsFileName(psPath))))) < 0 || !SendMessage(0x1038, piRow, oRect.Ptr, poListView))   ; LVM_GETSUBITEMRECT
        return
    iLeft := NumGet(oRect, 0, "Int"), iTop := NumGet(oRect, 4, "Int"), iRight := NumGet(oRect, 8, "Int"), iBottom := NumGet(oRect, 12, "Int")
    oIcons := foSmallIcons()
    if (iRight <= 0 || iRight - iLeft <= oIcons.iRoom + 6)   ; scrolled out, or too narrow
        return
    NumPut("Int", iLeft + 1, "Int", iTop + 1, "Int", iRight - 1, "Int", iBottom - 1, oRect)   ; inside the grid lines
    hBrush := DllCall("CreateSolidBrush", "UInt", piBackColor, "Ptr")
    DllCall("FillRect", "Ptr", phDc, "Ptr", oRect, "Ptr", hBrush), DllCall("DeleteObject", "Ptr", hBrush)
    DllCall("comctl32\ImageList_Draw", "Ptr", oIcons.hList, "Int", iIcon, "Ptr", phDc, "Int", iLeft + 4, "Int", iTop + (iBottom - iTop - oIcons.iHeight) // 2, "UInt", 0x1)   ; ILD_TRANSPARENT
    hOldFont := DllCall("SelectObject", "Ptr", phDc, "Ptr", SendMessage(0x31, 0, 0, poListView), "Ptr")   ; WM_GETFONT
    iOldColor := DllCall("SetTextColor", "Ptr", phDc, "UInt", piTextColor, "UInt"), iOldMode := DllCall("SetBkMode", "Ptr", phDc, "Int", 1)
    NumPut("Int", iLeft + 6 + oIcons.iRoom, "Int", iTop, "Int", iRight - 4, "Int", iBottom, oRect)
    DllCall("DrawTextW", "Ptr", phDc, "Str", poListView.GetText(piRow + 1, iColPath), "Int", -1, "Ptr", oRect, "UInt", 0x8824)   ; SINGLELINE | VCENTER | NOPREFIX | END_ELLIPSIS
    DllCall("SetTextColor", "Ptr", phDc, "UInt", iOldColor), DllCall("SetBkMode", "Ptr", phDc, "Int", iOldMode)
    DllCall("SelectObject", "Ptr", phDc, "Ptr", hOldFont, "Ptr")
}

; Icon that Windows shows for a file type: its place in the list of foSmallIcons, -1 when there is none. Only the
; extension counts and each one is asked once: no file is opened, on slow drives and online-only files either.
;   psExtension - lowercase, without the dot ("" = no extension).
fiTypeIcon(psExtension) {
    static oKnown := Map()
    if !oKnown.Has(psExtension) {
        oInfo := Buffer(696, 0)                          ; SHFILEINFOW (x64)
        ; FILE_ATTRIBUTE_NORMAL; SHGFI_SYSICONINDEX | SHGFI_SMALLICON | SHGFI_USEFILEATTRIBUTES
        lFound := DllCall("shell32\SHGetFileInfoW", "Str", "file" (psExtension = "" ? "" : "." psExtension), "UInt", 0x80, "Ptr", oInfo, "UInt", oInfo.Size, "UInt", 0x4011, "Ptr")
        oKnown[psExtension] := lFound ? NumGet(oInfo, 8, "Int") : -1
    }
    return oKnown[psExtension]
}

; Small icons of the system: {hList (image list, owned by Windows), iHeight, iRoom (width taken in a cell, with the gap)}.
foSmallIcons() {
    static oIcons := ""
    if !oIcons {
        oInfo := Buffer(696, 0), iWidth := 16, iHeight := 16
        hList := DllCall("shell32\SHGetFileInfoW", "Str", "file", "UInt", 0x80, "Ptr", oInfo, "UInt", oInfo.Size, "UInt", 0x4011, "Ptr")
        if hList
            DllCall("comctl32\ImageList_GetIconSize", "Ptr", hList, "Int*", &iWidth, "Int*", &iHeight)
        oIcons := {hList: hList, iHeight: iHeight, iRoom: hList ? iWidth + 2 : 0}
    }
    return oIcons
}

fiStripeColor() {   ; window colour darkened, with a light blue tint (white -> RGB 225, 232, 242)
    iWindowColor := DllCall("GetSysColor", "Int", 5, "UInt")
    iRed := iWindowColor & 0xFF, iGreen := (iWindowColor >> 8) & 0xFF, iBlue := (iWindowColor >> 16) & 0xFF
    return Round(iRed * 0.88) | (Round(iGreen * 0.91) << 8) | (Round(iBlue * 0.95) << 16)
}

; Group view lists each group's items in index order, so the stripes are computed per group: item index
; (0-based) -> striped. Without groups the map stays empty and the index parity is used. Also what fAlignGrid needs: first
; line (0-based) and number of lines of each group (oApp.oGroupRows), distance between two lines (oApp.iGroupPitch).
fComputeStripes() {
    oStripes := Map(), oGroupRows := Map(), iPitch := 0
    if SendMessage(0x10AF, 0, 0, oUi.lv) {               ; LVM_ISGROUPVIEWENABLED
        oItem := Buffer(88, 0)                           ; LVITEMW (x64)
        Loop oUi.lv.GetCount() {
            NumPut("UInt", 0x100, oItem, 0)              ; LVIF_GROUPID
            NumPut("Int", A_Index - 1, oItem, 4)
            NumPut("Int", 0, oItem, 8)
            SendMessage(0x104B, 0, oItem.Ptr, oUi.lv)    ; LVM_GETITEMW
            iGroup := NumGet(oItem, 52, "Int")
            if !(oRows := oGroupRows.Get(iGroup, 0))
                oGroupRows[iGroup] := oRows := {iFirst: A_Index - 1, iRows: 0}
            oStripes[A_Index - 1] := Mod(oRows.iRows, 2) = 1
            if (++oRows.iRows = 2 && iPitch < 1)
                iPitch := fiRowTop(A_Index - 1) - fiRowTop(oRows.iFirst)
        }
        if (iPitch < 1)   ; no group with two lines in view: one line and the space under it, else as before
            iPitch := (iHeight := fiGridLineHeight()) > 1 ? iHeight + 1 : oApp.iGroupPitch
    }
    oApp.oGroupRows := oGroupRows, oApp.iGroupPitch := iPitch, oApp.oStripes := oStripes   ; all at once: painting and fAlignGrid use them
}

; Makes a group title take the height of a line (it is a little higher), so that the grid always holds a whole number of
; both: the space between the groups gives the difference. Measured between two groups, for any font and scale.
fLevelGroupTitles() {
    static iMargin := 0
    Loop oApp.aGroupIds.Length - 1 {
        oUpper := foGroupArea(oApp.aGroupIds[A_Index]), oLower := foGroupArea(oApp.aGroupIds[A_Index + 1])
        if (!oUpper.iRows || !oLower.iRows)   ; collapsed
            continue
        iTitle := oLower.iFirst - oUpper.iFirst - oUpper.iRows * oApp.iGroupPitch
        if (iTitle = oApp.iGroupPitch || iTitle < 1 || iTitle > 3 * oApp.iGroupPitch)   ; done, or not placed yet
            return
        iMargin += oApp.iGroupPitch - iTitle
        oMetrics := Buffer(48, 0), NumPut("UInt", 48, "UInt", 0x1, "UInt", 0, "Int", iMargin, "UInt", 0, "Int", iMargin, oMetrics)   ; LVGROUPMETRICS, LVGMF_BORDERSIZE
        SendMessage(0x109B, 0, oMetrics.Ptr, oUi.lv)   ; LVM_SETGROUPMETRICS
        return
    }
}

; Column click: size, unpacked, ratio and difference sort by their exact numbers (hidden Float columns), also while
; an operation runs, as the other columns do; their built-in sorting, by the text shown, is off ("NoSort").
fOnGridColumnClick(poListView, piColumnNumber) {
    static oDescendingByColumn := Map()
    if oApp.iSortHolds
        return
    SetTimer(fRestripe, -30)   ; after the sort (the built-in one runs around this event)
    oSortColumns := Map(iColSize, iSizeSortColumn, iColUnpacked, iUnpackedSortColumn, iColRatio, iRatioSortColumn
        , iColDelta, iDeltaSortColumn, iColDeltaSig, iDeltaSigSortColumn)
    if !oSortColumns.Has(piColumnNumber)
        return
    lDescending := !oDescendingByColumn.Get(piColumnNumber, true)
    oDescendingByColumn[piColumnNumber] := lDescending
    if (piColumnNumber = iColDelta || piColumnNumber = iColDeltaSig) {   ; rows without a difference go last in both directions, those without a date after them
        sSameKey := lDescending ? "-88888888888888888888" : "88888888888888888888"   ; both beyond any 100 ns delta
        sNoDateKey := lDescending ? "-99999999999999999999" : "99999999999999999999"
        poListView.Opt("-Redraw")
        Loop poListView.GetCount()
            if (poListView.GetText(A_Index, piColumnNumber) = "")
                poListView.Modify(A_Index, "Col" oSortColumns[piColumnNumber], fxDateDelta(foRowAt(A_Index), piColumnNumber) = "" ? sNoDateKey : sSameKey)
        poListView.Opt("+Redraw")
    }
    poListView.ModifyCol(oSortColumns[piColumnNumber], lDescending ? "SortDesc" : "Sort")
}

; Recomputes the stripes after a sort and repaints the grid.
fRestripe() {
    fComputeStripes()
    DllCall("InvalidateRect", "Ptr", oUi.lv.Hwnd, "Ptr", 0, "Int", true)
}

; Check buttons: "candidates" (worth recompressing), "protected", "missing" (mode 5), "all", "none".
fCheckRows(psMode) {
    oApp.lBulkCheck := true
    fHoldSorting(true)
    oUi.lv.Opt("-Redraw")
    if (psMode = "all" || psMode = "none")
        oUi.lv.Modify(0, psMode = "all" ? "Check" : "-Check")
    else
        Loop oUi.lv.GetCount() {
            oRow := foRowAt(A_Index)
            if (oApp.iMode = iAnyFileMode && psMode != "duplicates") {   ; "Wrong hash", "No checksum" and "Missing" buttons
                oUi.lv.Modify(A_Index, fsSumState(oRow) = (psMode = "candidates" ? "bad" : psMode = "missing" ? "missing" : "none") ? "Check" : "-Check")
                continue
            }
            lSigned := oApp.iMode != 1
            oUi.lv.Modify(A_Index, (psMode = "candidates" ? (lSigned ? oRow.tSigned > 0 : oRow.lCandidate)
                : psMode = "duplicates" ? oRow.sDuplicateOf != ""
                : lSigned ? !oRow.tSigned && ftNewest(oRow) > 0 : oRow.lDataEnc) ? "Check" : "-Check")
        }
    fHoldSorting(false)
    oUi.lv.Opt("+Redraw")
    oApp.lBulkCheck := false
    fUpdateButtonStates()
}

; "Toggle selected": flips the check box of every selected row.
fToggleSelectedChecks(*) {
    oApp.lBulkCheck := true
    oUi.lv.Opt("-Redraw")
    iGridRow := 0
    while (iGridRow := oUi.lv.GetNext(iGridRow))
        oUi.lv.Modify(iGridRow, (SendMessage(0x102C, iGridRow - 1, 0xF000, oUi.lv) >> 12) = 2 ? "-Check" : "Check")
    oUi.lv.Opt("+Redraw")
    oApp.lBulkCheck := false
    fUpdateButtonStates()
}

fOnGridSelect(*) {
    if (oApp.lBusy || oApp.lBulkCheck)
        return
    oUi.btnToggle.Enabled := oUi.lv.GetNext(0) > 0
    oApp.iSpaceStage := 0   ; a new selection starts the Space cycle again
    fUpdateLinksButton()
}

; Context menu: copy path / password, show in Explorer.
fGridContextMenu(poListView, piRow, plIsRightClick, piPosX, piPosY) {
    if (!piRow || oApp.lBusy)
        return
    oRow := foRowAt(piRow)
    oContextMenu := Menu()
    if (iSelected := oUi.lv.GetCount("Selected")) {
        oContextMenu.Add(fsLoc("ctxToggle", iSelected), fToggleSelectedChecks)
        oContextMenu.Add()
    }
    if (iSelected = 1) {   ; rename: one file at a time
        oContextMenu.Add(fsLoc("ctxRename"), fRenameSelected)
        oContextMenu.Add()
    }
    oIncludeMenu := Menu(), oExcludeMenu := Menu()
    for aSuggestion in faRuleSuggestions(oRow) {
        sLabel := StrReplace(fsLoc(aSuggestion[1], aSuggestion[2]), "&", "&&")   ; & would mark an accelerator
        oIncludeMenu.Add(sLabel, fAddFilterLine.Bind("", aSuggestion[2]))
        oExcludeMenu.Add(sLabel, fAddFilterLine.Bind("!", aSuggestion[2]))
    }
    oContextMenu.Add(fsLoc("ctxInclude"), oIncludeMenu)
    oContextMenu.Add(fsLoc("ctxExclude"), oExcludeMenu)
    if (oApp.iMode = iAnyFileMode && oRow.aSums.Length) {   ; Rafael, 2026-12-25
        oNoReadMenu := Menu()
        for sSumPath in faRowSumFiles(oRow)   ; always the whole path from the scanned folder, as "!!\path"
            oNoReadMenu.Add(StrReplace(fsRelativeToRoot(sSumPath), "&", "&&"), fAddFilterLine.Bind("!!", "\" fsLiteralPattern(fsRelativeToRoot(sSumPath))))
        oContextMenu.Add(fsLoc("ctxNoRead"), oNoReadMenu)
    }
    oContextMenu.Add()
    oContextMenu.Add(fsLoc("ctxCopyPath"), (*) => A_Clipboard := oRow.sPath)
    if (oRow.sPassword != "")
        oContextMenu.Add(fsLoc("ctxCopyPassword"), (*) => A_Clipboard := oRow.sPassword)
    oContextMenu.Add(fsLoc("ctxShow"), (*) => fShowInExplorer(oRow.sPath))
    if (oRow.aParts.Length = 1 && oRow.sCloudMd5 != "")
        oContextMenu.Add(fsLoc("ctxCopyCloudMd5"), fCopyText.Bind(oRow.sCloudMd5))
    if (oApp.iMode = iAnyFileMode && oRow.aSums.Length) {
        for oSum in oRow.aSums
            oContextMenu.Add(fsLoc("ctxCopyHash", oAlgorithms[oSum.sAlgorithm].sDisplay), fCopyText.Bind(oSum.sHash))
        oContextMenu.Add(fsLoc("ctxShowSumFile"), (*) => fShowInExplorer(oRow.aSums[1].sPath))
        if !oRow.lMissing
            for sSumPath in faRowSumFiles(oRow)
                oContextMenu.Add(fsLoc("ctxSumDate", fsFileName(sSumPath)), fSetSumDate.Bind(oRow, [sSumPath]))
    }
    if (oRow.iLinks > 1)
        oContextMenu.Add(fsLoc("ctxLinks", oRow.iLinks), (*) => fShowHardLinks(oRow))
    oContextMenu.Show(piPosX, piPosY)
}

; Filter lines the context menu offers for a row: [oStrings key, rule] for its name, extension, folder and
; (mode 5) checksum files. Files outside the scanned folder have no folder rule.
faRuleSuggestions(poRow) {
    aSuggestions := []
    sName := fsFileName(poRow.sPath)
    aSuggestions.Push(["ctxRuleName", fsNameRule(sName)])
    if ((sExtension := fsExtension(sName, 2)) != "")
        aSuggestions.Push(["ctxRuleExt", "*." fsLiteralPattern(sExtension)])
    sRelPath := fsRelativeToRoot(poRow.sPath)
    if (sRelPath != poRow.sPath && InStr(sRelPath, "\"))
        aSuggestions.Push(["ctxRuleDir", "\" fsLiteralPattern(fsParentPath(sRelPath)) "\"])
    if (oApp.iMode = iAnyFileMode)
        for sSumPath in faRowSumFiles(poRow)
            aSuggestions.Push(["ctxRuleSum", "\" fsLiteralPattern(fsRelativeToRoot(sSumPath))])   ; whole path (Rafael, 2026-12-25)
    return aSuggestions
}

; Filter line that means exactly this file name, at any level: a name starting with a character that has a
; meaning in the filters box gets "**\" (any folder) before it.
fsNameRule(psName) => (InStr("!^+; ", SubStr(psName, 1, 1)) ? "**\" : "") fsLiteralPattern(psName)

; A real name (or path) written as a filter: [ becomes [[] and # becomes [#]. A { right after them is written [{], or it
; would be read as the count of that class.
fsLiteralPattern(psName) => StrReplace(StrReplace(StrReplace(StrReplace(psName, "[", "[[]"), "#", "[#]"), "[[]{", "[[][{]"), "[#]{", "[#][{]")

; Adds an item to the filters box (context menu) and takes off the list the rows the filters no longer allow,
; without a new scan.
;   psSign, psBody - see fsAddItem.
fAddFilterLine(psSign, psBody, *) {
    oUi.edRules.Value := fsAddItem(oUi.edRules.Value, psSign, psBody)
    aRootPaths := faRootPaths(), oMissing := Map()   ; lists that do not exist: the scan ignored or never saw them
    for oItem in faMissingLists(oUi.edRules.Value, true, aRootPaths)
        oMissing[oItem.iStart] := true
    oApp.oRules := foParseFilterRules(fsRebuildItems(oUi.edRules.Value, true, (poItem) => oMissing.Has(poItem.iStart) ? "drop" : ""))
    fLoadFilterLists(oApp.oRules, aRootPaths, [])
    iTaken := 0
    for oRow in oApp.aRows
        if (!oRow.lRemoved && !(flKeepReadSums(oRow) && flRowAllowed(oRow)))
            oRow.lRemoved := true, oRow.sDuplicateOf := "", oRow.lPending := false, iTaken++
    fRebuildGrid()
    fUpdateButtonStates()
    fSetStatus(fsLoc("sbRuleAdded", fsItemText(psSign, psBody), iTaken))
}

; Mode 5: takes off a row the hashes of checksum files that the filters no longer let be read. Returns false when
; none is left and the row is not one that "List files without checksum" shows.
flKeepReadSums(poRow) {
    if (oApp.iMode != iAnyFileMode || !poRow.aSums.Length)
        return true
    aKept := []
    for oSum in poRow.aSums
        if !flSumFileExcluded(oSum.sPath)
            aKept.Push(oSum)
    poRow.aSums := aKept
    return aKept.Length > 0 || (oUi.chkListNoSums.Value && !poRow.lMissing)
}

; True when the filters allow a row already listed (mode 5: its file or one of its checksum files).
flRowAllowed(poRow) {
    if (oApp.iMode != iAnyFileMode)
        return flRulesAllow(poRow.sPath, fsRelativeToRoot(poRow.sPath))
    for sSumPath in faRowSumFiles(poRow)
        if flSummedFileAllowed(poRow.sPath, sSumPath)
            return true
    return !poRow.aSums.Length && flSummedFileAllowed(poRow.sPath, "")
}

; Opens Explorer with the item selected (or its closest existing parent).
fShowInExplorer(psPath) {
    oMainWin.Opt("+OwnDialogs")
    while (psPath != "" && DllCall("GetFileAttributesW", "Str", fsApiPath(psPath), "UInt") = 0xFFFFFFFF) {
        sParentPath := fsParentPath(psPath)
        if (sParentPath = psPath)
            return
        psPath := sParentPath
    }
    if (StrLen(psPath) > 259) {
        A_Clipboard := psPath
        MsgBox(fsLoc("pathTooLongExplorer", StrLen(psPath)), fsLoc("appTitle"), "Icon!")
        return
    }
    Run('explorer.exe /select,"' psPath '"')
}

; ----------------------------------------------------------------------------- grouping (as in v25)
fRemoveGroups() {
    oApp.oStripes := Map()
    fScheduleGridFit()
    SendMessage(0x10A0, 0, 0, oUi.lv)   ; LVM_REMOVEALLGROUPS
    SendMessage(0x109D, 0, 0, oUi.lv)   ; LVM_ENABLEGROUPVIEW off
}

; Keeps the lines where they are while something goes through them by position: the column titles do not sort meanwhile
; (AutoHotkey answers clicks between two lines of code). Calls may be nested; each true needs its false.
fHoldSorting(plHold) {
    oApp.iSortHolds += plHold ? 1 : -1
    oUi.lv.Opt(oApp.iSortHolds ? "+NoSort" : "-NoSort")
}

; Groups the grid by the column chosen in "Group by" (native ListView groups). Ranges and days come in order,
; other values in the order they appear in the grid. Called again before it ends (another column chosen), it starts over.
fApplyGrouping() {
    if oApp.lGrouping {
        oApp.lGroupAgain := true
        return
    }
    oApp.lGrouping := true
    fHoldSorting(true)
    try {
        Loop {
            oApp.lGroupAgain := false
            fGroupGrid()
        } until !oApp.lGroupAgain
    } finally {
        oApp.lGrouping := false
        fHoldSorting(false)
        fScheduleGridFit()
    }
}

; Does the work of fApplyGrouping, the only one that calls it.
fGroupGrid() {
    fRemoveGroups()
    if (oUi.ddlGroup.Value <= 1 || !oUi.lv.GetCount())
        return
    iColumn := faGroupableColumns()[oUi.ddlGroup.Value - 1]
    oGroups := Map(), aGroups := [], aLineGroups := []   ; the lines keep their places until the end (fHoldSorting)
    Loop oUi.lv.GetCount() {
        oRow := foRowAt(A_Index)
        oValue := foGroupValue(iColumn, oRow, Trim(oRow.aShown[iColumn]))   ; the text in the grid
        if !oGroups.Has(oValue.sText) {
            oGroups[oValue.sText] := oValue, oValue.iGroup := oGroups.Count, oValue.iFiles := 0, oValue.iBytes := -1
            iPlace := aGroups.Length + 1   ; insertion by rank, equal ranks as they come
            while (iPlace > 1 && aGroups[iPlace - 1].iRank > oValue.iRank)
                iPlace--
            aGroups.InsertAt(iPlace, oValue)
        }
        oValue := oGroups[oValue.sText], oValue.iFiles++
        if (oRow.iSize >= 0 && oRow.aShown[iColSize] != "")   ; missing files and ignored links show no size
            oValue.iBytes := Max(oValue.iBytes, 0) + oRow.iSize
        aLineGroups.Push(oValue.iGroup)
    }
    SendMessage(0x109D, 1, 0, oUi.lv)   ; LVM_ENABLEGROUPVIEW
    oUi.lv.Opt("-Redraw")
    aIds := []
    for oValue in aGroups {
        aIds.Push(oValue.iGroup)
        sTitle := fsGroupTitle(oValue)
        oGroup := Buffer(152, 0)                         ; LVGROUP (x64)
        NumPut("UInt", 152, oGroup, 0)
        NumPut("UInt", 0x15, oGroup, 4)                  ; LVGF_HEADER | LVGF_STATE | LVGF_GROUPID
        NumPut("Ptr", StrPtr(sTitle), oGroup, 8)         ; pszHeader
        NumPut("Int", oValue.iGroup, oGroup, 36)         ; iGroupId
        NumPut("UInt", 0x8, oGroup, 40)                  ; stateMask: LVGS_COLLAPSIBLE
        NumPut("UInt", 0x8, oGroup, 44)                  ; state
        SendMessage(0x1091, -1, oGroup.Ptr, oUi.lv)      ; LVM_INSERTGROUP
    }
    for iLine, iGroup in aLineGroups {
        if (oApp.lBusy && !(iLine & 1023))
            fShowProgress(fsLoc("sbGrouping", iLine, aLineGroups.Length))
        oItem := Buffer(88, 0)                           ; LVITEMW (x64)
        NumPut("UInt", 0x100, oItem, 0)                  ; LVIF_GROUPID
        NumPut("Int", iLine - 1, oItem, 4)
        NumPut("Int", iGroup, oItem, 52)
        SendMessage(0x104C, 0, oItem.Ptr, oUi.lv)        ; LVM_SETITEMW
    }
    oApp.aGroupIds := aIds
    fComputeStripes()
    oUi.lv.Opt("+Redraw")
    fLevelGroupTitles()   ; Windows only places the groups while the grid is not held
}

; Title of a group: its value, how many files it has and their size (left out when no file shows one).
;   poGroup - group of fGroupGrid (sText, iFiles, iBytes: -1 = no size).
fsGroupTitle(poGroup) {
    sSize := poGroup.iBytes < 0 ? "" : ", " fsFormatBytes(poGroup.iBytes)
    return poGroup.iFiles = 1 ? fsLoc("groupTitleOne", poGroup.sText, sSize) : fsLoc("groupTitle", poGroup.sText, fsFormatNumber(poGroup.iFiles), sSize)
}

; Group of a row for a column: {sText (group title), iRank (order; 0 = as it comes)}. Sizes, ratio, difference
; and dates go by range, any other column by its text; empty cells and texts such as "encrypted" come last there.
;   piColumn - column number; poRow - row; psText - text of the cell.
foGroupValue(piColumn, poRow, psText) {
    iLast := 0x7FFFFFFFFFFFFFFF
    switch piColumn {
        case iColSize, iColUnpacked:
            iBytes := piColumn = iColSize ? poRow.iSize : poRow.iUnpacked
            if (psText != "" && iBytes >= 0) {
                iMega := (oApp.sUnitStyle = "si" ? 1000 : 1024) ** 2, iGiga := oApp.sUnitStyle = "si" ? 1000 : 1024
                return foRangeOf(iBytes, [iMega, 10 * iMega, 100 * iMega, iGiga * iMega, 10 * iGiga * iMega], fsGroupBytes)
            }
        case iColRatio:
            if (psText != "") {
                iTen := Min(Floor(poRow.iSize * 10 / poRow.iUnpacked), 10)
                return {sText: iTen = 10 ? "≥ 100 %" : iTen * 10 " … " (iTen + 1) * 10 " %", iRank: iTen + 1}
            }
        case iColDelta, iColDeltaSig:
            xDelta := fxDateDelta(poRow, piColumn)
            if (xDelta = 0 && xDelta != "")   ; empty cell, but there is a date and it is the same
                return {sText: fsLoc("groupSameDate"), iRank: iLast - 1}
            if (psText != "") {
                iSeconds := xDelta // 10000000
                oRange := foRangeOf(Abs(iSeconds), [60, 3600, 86400, 30 * 86400, 365 * 86400], fsGroupTime)
                return iSeconds > 0 ? {sText: "+ (" oRange.sText ")", iRank: oRange.iRank} : {sText: "- (" oRange.sText ")", iRank: -oRange.iRank}
            }
        case iColArcDate, iColNewest, iColSigDate:
            if RegExMatch(psText, "^(\d{4})-(\d\d)-(\d\d)", &oDate)
                return {sText: oDate[0], iRank: Integer(oDate[1] oDate[2] oDate[3])}
        default:
            return {sText: psText = "" ? fsLoc("groupBlank") : psText, iRank: 0}
    }
    return {sText: psText = "" ? fsLoc("groupBlank") : psText, iRank: psText = "" ? iLast : iLast - 1}
}

; Range of a number between ascending limits: {sText "< a" / "a … b" / "≥ z", iRank 1, 2…}.
;   piValue - number; paLimits - limits; pfsText - function that writes a limit.
foRangeOf(piValue, paLimits, pfsText) {
    for iIndex, iLimit in paLimits
        if (piValue < iLimit)
            return {sText: iIndex = 1 ? "< " pfsText(iLimit) : pfsText(paLimits[iIndex - 1]) " … " pfsText(iLimit), iRank: iIndex}
    return {sText: "≥ " pfsText(paLimits[paLimits.Length]), iRank: paLimits.Length + 1}
}

; Limits of the size and time ranges, without decimals ("10 MiB", "30d").
fsGroupBytes(piBytes) => RegExReplace(fsFormatBytes(piBytes), "[.,]0+(?= )")
fsGroupTime(piSeconds) => SubStr(fsFormatDelta(piSeconds * 10000000, false), 2)

; ----------------------------------------------------------------------------- export
; "Export list…": writes the visible grid as TSV (UTF-8 with BOM), with exact byte counts.
fDoExport(*) {
    oMainWin.Opt("+OwnDialogs")
    sFile := FileSelect("S16", A_ScriptDir "\" sAppName "-list-" FormatTime(, "yyyyMMdd-HHmmss") ".tsv", fsLoc("exportTitle"), "TSV (*.tsv)")
    if (sFile = "")
        return
    sText := ""
    for iColumnNumber, sColumnKey in aColumnKeys
        sText .= fsColumnTitle(iColumnNumber) "`t"
    sText .= fsLoc("colSizeBytes") "`t" fsLoc("colUnpackedBytes") "`r`n"
    Loop oUi.lv.GetCount() {
        oRow := foRowAt(A_Index)
        aFields := faRowFields(oRow)
        sLine := ""
        Loop aColumnKeys.Length
            sLine .= StrReplace(StrReplace(aFields[A_Index], "`t", " "), "`n", " ") "`t"
        sText .= sLine oRow.iSize "`t" oRow.iUnpacked "`r`n"
    }
    try {
        oFile := FileOpen(sFile, "w", "UTF-8")
        oFile.Write(sText)
        oFile.Close()
        fSetStatus(fsLoc("sbExported", oUi.lv.GetCount(), sFile))
    } catch as oError
        MsgBox(fsLoc("errWrite", sFile, oError.Message), fsLoc("appTitle"), "Iconx")
}

; Text of the external checksum column: algorithms found (lists marked) and the check result.
fsSumsText(poRow) {
    if !poRow.aSums.Length
        return poRow.lListed ? "—" : ""
    aTexts := [], oSeen := Map()
    for oSum in poRow.aSums {
        sCheck := oSum.sCheck, sPartsText := ""
        if (poRow.aParts.Length > 1) {   ; volume set: other parts with this algorithm, worst result shown
            oCovered := Map()
            for oPartSum in poRow.aPartSums {
                if (oPartSum.sAlgorithm != oSum.sAlgorithm)
                    continue
                oCovered[oPartSum.sPart] := true
                if (oPartSum.sCheck = "bad" || (oPartSum.sCheck = "err" && sCheck != "bad") || (oPartSum.sCheck = "" && sCheck = "ok"))
                    sCheck := oPartSum.sCheck
            }
            sPartsText := " " fsLoc("sumParts", oCovered.Count + 1, poRow.aParts.Length)
        }
        sText := oAlgorithms[oSum.sAlgorithm].sDisplay (oSum.lSingle ? "" : " " fsLoc(oSum.oEntry.lOriginal ? "sumOriginal" : "sumList")) sPartsText
        if (sCheck != "")
            sText .= (sCheck = "ok" ? " ✓" : sCheck = "bad" ? " ✗" : " ?")
                . (poRow.lCloudSum && oSum.sAlgorithm = "MD5" && sCheck != "err" ? " " fsLoc("sumCloud") : "")
        if !oSeen.Has(sText)
            oSeen[sText] := true, aTexts.Push(sText)
    }
    return fsJoinArray(aTexts, ", ")
}

; ----------------------------------------------------------------------------- external checksum files
; Finds the checksum files of the archive's folder that name it: single sidecars (<archive>.<ext>, one
; entry) and lists (several entries, one of them the archive). Fills poRow.aSums with
; {sAlgorithm, lSingle, sPath, sHash, sCheck, oEntry}. The other volumes of a set are looked up the same
; way, in any checksum file of the folder whatever its name (name.7z.000.sha256, a list of the whole
; folder…), into poRow.aPartSums (same fields + sPart).
;   poRow - row (sPath, aParts, aChecksumFiles).
fFindSums(poRow) {
    if (oApp.iMode = iAnyFileMode) {
        fFindAnyFileSums(poRow)
        return
    }
    oAllowed := poRow.aParts.Length > 1 ? foSetSumNames(poRow) : ""
    poRow.aSums := foFindSumsOf(poRow, poRow.sPath, oAllowed)
    poRow.aPartSums := []
    for sPart in poRow.aParts
        if (sPart != poRow.sPath)
            for oSum in foFindSumsOf(poRow, sPart, oAllowed)
                oSum.sPart := sPart, poRow.aPartSums.Push(oSum)
}

; Names (without the algorithm extension) of the checksum files a volume set is looked up in (Rafael,
; 2026-12-08): only explicit ones, no other list of the folder: each part's own sidecar (name.7z.002.<ext>),
; the set sidecar (name.7z.000.<ext>, name.rar.<ext>) and, for a split 7z, the joined name (name.7z.<ext>).
; Returns Map(lowercase name -> true).
;   poRow - row of a volume set.
foSetSumNames(poRow) {
    oNames := Map()
    for sPart in poRow.aParts
        oNames[StrLower(fsFileName(sPart))] := true
    oNames[StrLower(fsFileName(fsVolumeSetSumBase(poRow)))] := true
    if (poRow.sKind = "7zsplit")
        oNames[StrLower(fsJoinedSplitName(poRow))] := true
    return oNames
}

; Name of a split 7z once joined: name.7z.001 -> name.7z.
fsJoinedSplitName(poRow) {
    sName := fsFileName(poRow.sPath)
    return SubStr(sName, 1, InStr(sName, ".", , -1) - 1)
}

; Checksum entries of the folder's checksum files that name one file. Returns [{sAlgorithm, lSingle, sPath,
; sHash, sCheck, oEntry}].
;   poRow - row (aChecksumFiles); psFile - full path of the file; poAllowed - Map of the checksum file
;   names (lowercase, without the extension) to read, or "" for all.
foFindSumsOf(poRow, psFile, poAllowed := "") {
    aFound := []
    sName := fsFileName(psFile)
    for sSumPath in poRow.aChecksumFiles {
        sSumName := fsFileName(sSumPath)
        sAlgorithm := oExtensionAlgorithms.Get(fsExtension(sSumName, 2), "")
        if (sAlgorithm = "" || flSumFileExcluded(sSumPath))
            continue
        if (IsObject(poAllowed) && !poAllowed.Has(StrLower(SubStr(sSumName, 1, InStr(sSumName, ".", , -1) - 1))))
            continue
        lSingle := SubStr(sSumName, 1, StrLen(sName) + 1) = sName "." && !InStr(SubStr(sSumName, StrLen(sName) + 2), ".")
        for oEntry in foCachedChecksumFile(sSumPath).aEntries {
            if oEntry.lOriginal   ; the original of a recompressed archive, kept for reference
                continue
            if (oEntry.sStyle = "bare" ? lSingle : fsSumEntryName(oEntry.sName) = sName) {
                aFound.Push({sAlgorithm: sAlgorithm, lSingle: lSingle
                    , sPath: sSumPath, sHash: StrLower(oEntry.sHash), sCheck: "", oEntry: oEntry})
                break
            }
        }
    }
    return aFound
}

; Gives the single-file sidecars of a row (<file>.<algorithm>) the creation and modified dates of the
; file, when they differ (no question asked). Lists that name several files are left alone.
; When the file has other hard links, their sidecars get the same dates, and a link without a sidecar
; of an algorithm the file has gets a copy (naming the link's file name); a sidecar that failed the
; external check is never copied.
;   poRow - row with aSums (checked by fQueueSums when that option is on).
fSyncSumDates(poRow) {
    for oSum in poRow.aPartSums {   ; single sidecars of the other volumes: dated like their own part
        if !oSum.lSingle
            continue
        oPartInfo := foQueryFile(oSum.sPart), oSumInfo := foQueryFile(oSum.sPath)
        if (!oPartInfo.lExists || !oSumInfo.lExists
                || (oSumInfo.tCreatedFiletime = oPartInfo.tCreatedFiletime && oSumInfo.tModifiedFiletime = oPartInfo.tModifiedFiletime))
            continue
        if (fsSetTimes(oSum.sPath, oPartInfo.tCreatedFiletime, oPartInfo.tModifiedFiletime) = "")
            oApp.iSumDatesFixed++
    }
    aSingles := []
    for oSum in poRow.aSums
        if oSum.lSingle
            aSingles.Push(oSum)
    if !aSingles.Length
        return
    oFileInfo := foQueryFile(poRow.sPath)
    if !oFileInfo.lExists
        return
    aSidecars := []
    for oSum in aSingles
        aSidecars.Push(oSum.sPath)
    ; other hard links of the file (first volume): their sidecars, and the missing ones
    if (poRow.iLinks > 1 && foLinkInfo(poRow.sPath).iLinks > 1)
        for sLink in faHardLinkPaths(poRow.sPath) {
            if (sLink = poRow.sPath)
                continue
            oDone := Map()
            for sSidecar in faSidecarsOf([sLink]) {
                aSidecars.Push(sSidecar)
                oDone[fsExtension(sSidecar, 2)] := true
            }
            for oSum in aSingles {
                sExtension := oAlgorithms[oSum.sAlgorithm].sExtension
                if (oDone.Has(sExtension) || oSum.sCheck = "bad" || oSum.sCheck = "err"
                        || StrLen(oSum.sHash) != oAlgorithms[oSum.sAlgorithm].iHexLength)
                    continue
                oDone[sExtension] := true
                sNewSidecar := sLink "." sExtension
                sLine := fsSidecarText(oSum.sAlgorithm, oSum.sHash, fsFileName(sLink), foCachedChecksumFile(oSum.sPath).aOriginals)
                if ((sError := fsWriteNewTextFile(fsLongPath(sNewSidecar), sLine)) = "") {
                    fsSetTimes(sNewSidecar, oFileInfo.tCreatedFiletime, oFileInfo.tModifiedFiletime)
                    oApp.iSumLinksMade++
                    fDebug("  sidecar created for hard link: " sNewSidecar)
                } else
                    fDebug("  sidecar not created for hard link: " sNewSidecar " — " sError)
            }
        }
    for sSidecar in aSidecars {
        oSumInfo := foQueryFile(sSidecar)
        if !oSumInfo.lExists
            continue
        if (oSumInfo.tCreatedFiletime = oFileInfo.tCreatedFiletime && oSumInfo.tModifiedFiletime = oFileInfo.tModifiedFiletime)
            continue
        if ((sError := fsSetTimes(sSidecar, oFileInfo.tCreatedFiletime, oFileInfo.tModifiedFiletime)) = "") {
            oApp.iSumDatesFixed++
            fDebug("  sidecar dates set: " sSidecar)
        } else
            fDebug("  sidecar dates not set: " sSidecar " — " sError)
    }
}

; Single-file checksum sidecars (<name>.<algorithm extension>) that exist next to the given files.
;   paPaths - full paths.
faSidecarsOf(paPaths) {
    aFound := []
    for sPath in paPaths
        for sExtension in oExtensionAlgorithms
            if FileExist(fsLongPath(sPath "." sExtension))
                aFound.Push(sPath "." sExtension)
    return aFound
}

; Parsed checksum file, read once per scan (lists are shared by all the archives of a folder).
foCachedChecksumFile(psPath) {
    if !oApp.oSumCache.Has(psPath)
        oApp.oSumCache[psPath] := foParseChecksumFile(psPath)
    return oApp.oSumCache[psPath]
}

; Name of a checksum entry as a file name of the same folder: "/" -> "\", without "./" or a leading "*".
fsSumEntryName(psName) {
    sName := StrReplace(psName, "/", "\")
    if (SubStr(sName, 1, 2) = ".\")
        sName := SubStr(sName, 3)
    return LTrim(sName, "*")
}

; Queues the check of the archive (its first volume) and of the other volumes of a set against their checksum
; files: one read of each file for all its algorithms. With "Use cloud MD5", the MD5 of an online-only file is
; compared here with the one that Google Drive has, and lCloudSum is set; the other hashes of a file that must
; not be downloaded stay unchecked. In a scan, a file already read that did not change since is not
; queued (CHashCache): its entries are answered here. Another hard link of a file of this scan is not read again
; either (CScanPool.flShareRead).
;   poRow - row with aSums and aPartSums.
fQueueSums(poRow) {
    for sPart in poRow.aParts {
        aSums := [], aKeys := [], oSeen := Map()
        iAttributes := sPart = poRow.sPath ? poRow.iAttr : foQueryFile(sPart).iAttr
        sCloudMd5 := fsCloudMd5(sPart, iAttributes)
        for oSum in (sPart = poRow.sPath ? poRow.aSums : poRow.aPartSums) {
            if (oSum.HasOwnProp("sPart") && oSum.sPart != sPart)
                continue
            if (StrLen(oSum.sHash) != oAlgorithms[oSum.sAlgorithm].iHexLength) {
                oSum.sCheck := "err"
                continue
            }
            if (sCloudMd5 != "" && oSum.sAlgorithm = "MD5") {
                oSum.sCheck := sCloudMd5 = oSum.sHash ? "ok" : "bad", poRow.lCloudSum := true
                fDebug("  MD5 of the cloud " oSum.sCheck ": " sPart)
                continue
            }
            aSums.Push(oSum)
            if !oSeen.Has(oSum.sAlgorithm)
                oSeen[oSum.sAlgorithm] := true, aKeys.Push(oSum.sAlgorithm)
        }
        if (!aKeys.Length || flSkipOnline(iAttributes, sPart))
            continue
        iBytes := Max(0, poRow.aParts.Length = 1 ? poRow.iSize : foQueryFile(sPart).iSize)
        oStamp := CHashCache.foStamp(sPart)
        if oApp.oPool.flShareRead(poRow, sPart, aKeys, aSums, iBytes, oStamp)
            continue
        if (!oApp.oPool.lOnlyCheck && CHashCache.flAllMatch(oStamp, aSums)) {
            for oSum in aSums
                oSum.sCheck := "ok"
            oApp.oPool.iReused++, oApp.oPool.iReusedBytes += iBytes
        } else
            oApp.oPool.fAdd({sKind: "hash", oRow: poRow, sPath: sPart, aKeys: aKeys, aSums: aSums, iBytes: iBytes, oStamp: oStamp})
    }
}

; Line that replaces a list entry for a new file, in the entry's own style (BSD, SFV, GNU / xxhsum).
;   poEntry - parsed entry; psName - new file name; psHash - new hash (lowercase hex).
fsListLine(poEntry, psName, psHash) {
    lUpper := poEntry.sHash == StrUpper(poEntry.sHash) && poEntry.sHash !== StrLower(poEntry.sHash)
    sHash := lUpper ? StrUpper(psHash) : psHash
    switch poEntry.sStyle {
        case "bsd": return poEntry.sTag " (" psName ") = " sHash
        case "sfv": return psName " " sHash
        default: return (poEntry.sTag = "XXH3" ? "XXH3_" : "") sHash (poEntry.sSeparator != "" ? poEntry.sSeparator : "  ") psName
    }
}

; Replaces, in a checksum list, the line of an old file by the line of the new one (other lines kept as
; they are, the ones of original archives kept for reference too; the list keeps its modified date).
; Returns "" or an error message.
;   psListPath - list path; psOldName - name in the list; psNewName - new name; psHash - new hash
;   ("" = keep the entry's hash: the file was only renamed).
fsReplaceListLine(psListPath, psOldName, psNewName, psHash) {
    oInfo := foQueryFile(psListPath)
    sError := ""
    sText := fsReadTextFile(fsLongPath(psListPath), &sError)
    if (sError != "")
        return sError
    lSfvFirst := SubStr(psListPath, -4) = ".sfv"
    sNewline := InStr(sText, "`r`n") || !InStr(sText, "`n") ? "`r`n" : "`n"
    aOriginals := foParseChecksumText(sText, lSfvFirst).aOriginals
    sNewText := "", lReplaced := false
    Loop Parse sText, "`n", "`r" {
        sLine := A_LoopField
        sTrimmed := Trim(sLine)
        if (sTrimmed != "" && !InStr(";#", SubStr(sTrimmed, 1, 1))) {
            oEntry := foParseChecksumLine(LTrim(sLine), sTrimmed, lSfvFirst)
            if (oEntry && oEntry.sStyle != "bare" && fsSumEntryName(oEntry.sName) = psOldName && !flIsOriginalEntry(oEntry, aOriginals))
                sLine := fsListLine(oEntry, psNewName, psHash != "" ? psHash : oEntry.sHash), lReplaced := true
        }
        sNewText .= (A_Index > 1 ? sNewline : "") sLine
    }
    if !lReplaced
        return ""
    sTempPath := psListPath ".~" DllCall("GetCurrentProcessId")
    if ((sError := fsWriteNewTextFile(fsLongPath(sTempPath), sNewText)) != "")
        return sError
    if !DllCall("MoveFileExW", "Str", fsLongPath(sTempPath), "Str", fsLongPath(psListPath), "UInt", 0x1) {   ; REPLACE_EXISTING
        sError := OSError(A_LastError).Message
        DllCall("DeleteFileW", "Str", fsLongPath(sTempPath))
        return sError
    }
    if oInfo.lExists
        fsSetTimes(psListPath, oInfo.tCreatedFiletime, oInfo.tModifiedFiletime)   ; the list keeps its dates
    if oApp.oSumCache.Has(psListPath)
        oApp.oSumCache.Delete(psListPath)
    return ""
}

; ----------------------------------------------------------------------------- any file mode (mode 5)
; Files named by checksum files, whatever their extension (functions of ChecksumSidecars 1.1.9).

; Resolves the file an entry refers to and returns its full path ("" when it cannot be known).
; A bare hash (no name) refers to the checksum file's name without its extension (movie.mkv.md5 -> movie.mkv);
; names may use \ or /, be relative to the checksum file's folder (with ..) or absolute; an absolute path that
; does not exist is looked up by name in the checksum file's folder (lists made on another machine).
;   psSumPath - full path of the checksum file; psFolder - its folder; psName - name as written in the line.
fsResolveReference(psSumPath, psFolder, psName) {
    if (psName = "") {
        iDot := InStr(psSumPath, ".", , -1)   ; last "." with no "\" after it
        return (iDot && !InStr(SubStr(psSumPath, iDot), "\")) ? SubStr(psSumPath, 1, iDot - 1) : ""
    }
    sName := StrReplace(psName, "/", "\")
    lAbsolute := (flHasDrivePrefix(sName) && SubStr(sName, 3, 1) = "\") || SubStr(sName, 1, 2) = "\\"
    if (!lAbsolute) {
        while (SubStr(sName, 1, 2) = ".\")
            sName := SubStr(sName, 3)
        sName := LTrim(sName, "\")
    }
    sCandidate := fsFullPath(lAbsolute ? sName : psFolder "\" sName)
    if (lAbsolute && (sCandidate = "" || !foQueryFile(sCandidate).lExists)) {
        sLocalPath := psFolder "\" fsFileName(sName)
        if foQueryFile(sLocalPath).lExists
            return sLocalPath
    }
    return sCandidate
}

; Returns the algorithm of an entry: its BSD tag when there is one (normalized: SHA-256 -> SHA256,
; XXH3_64 -> XXH3...), else the checksum file's extension algorithm when the hash has its length, else "".
;   psExtensionAlgorithm - algorithm given by the extension; psTag - BSD tag ("" = none);
;   piHexLength - number of hex digits of the hash.
fsResolveAlgorithm(psExtensionAlgorithm, psTag, piHexLength) {
    if (psTag != "") {
        sName := StrUpper(StrReplace(psTag, "_", "-"))
        sName := RegExReplace(sName, "^SHA-?(1|256|512)$", "SHA$1")
        sName := RegExReplace(sName, "^SHA3-?(256|512)$", "SHA3-$1")
        sName := RegExReplace(sName, "^CRC-?32$", "CRC32")
        sName := RegExReplace(sName, "^XXH3(?:-64)?$", "XXH3")
        sName := RegExReplace(sName, "^XXH3-128$", "XXH128")
        return oAlgorithms.Has(sName) && oAlgorithms[sName].iHexLength = piHexLength ? sName : ""
    }
    return oAlgorithms[psExtensionAlgorithm].iHexLength = piHexLength ? psExtensionAlgorithm : ""
}

; Files named by a checksum file: Map(full path -> [{sAlgorithm, lSingle, sPath, sHash, sCheck, oEntry}]), kept
; with the cached parse. lSingle: the only entry of the file besides the originals of recompressed archives, for
; a file of the same folder (a sidecar; its dates follow the file's). A list split by size is never one.
;   psSumPath - full path of the checksum file.
foSumReferences(psSumPath) {
    oParsed := foCachedChecksumFile(psSumPath)
    if oParsed.HasOwnProp("oReferences")
        return oParsed.oReferences
    oReferences := Map(), oReferences.CaseSense := false
    sFolder := fsParentPath(psSumPath), iOwnEntries := 0
    sExtensionAlgorithm := oExtensionAlgorithms[fsExtension(psSumPath)], lSizePart := fsSizePartTarget(psSumPath) != ""
    for oEntry in oParsed.aEntries
        iOwnEntries += !oEntry.lOriginal
    for iEntry, oEntry in oParsed.aEntries {
        if !(iEntry & 255)
            fShowProgress(fsLoc("sbMatchingList", fsShownPath(psSumPath), iEntry, oParsed.aEntries.Length))
        sFile := fsResolveReference(psSumPath, sFolder, oEntry.sName)
        if (sFile = "")
            continue
        ; unknown algorithm (length or tag): the extension's one, so the check reports it as not checked
        sAlgorithm := fsResolveAlgorithm(sExtensionAlgorithm, oEntry.sTag, StrLen(oEntry.sHash))
        if !oReferences.Has(sFile)
            oReferences[sFile] := []
        oReferences[sFile].Push({sAlgorithm: sAlgorithm != "" ? sAlgorithm : sExtensionAlgorithm
            , lSingle: iOwnEntries = 1 && !lSizePart && !oEntry.lOriginal && fsParentPath(sFile) = sFolder
            , sPath: psSumPath, sHash: StrLower(oEntry.sHash), sCheck: "", oEntry: oEntry})
    }
    return oParsed.oReferences := oReferences
}

; True when the filters say that a checksum file is not read: a line with !! matches it or, in mode 5, an
; exclusion does.
;   psSumPath - full path of the checksum file.
flSumFileExcluded(psSumPath) => IsObject(oApp.oRules) && foSumFileRules(psSumPath).lExcluded

; What the filters say of a checksum file, asked once for each one: {lExcluded: see flSumFileExcluded, lExcludedPath: an
; exclusion matches it, lIncluded: an inclusion matches it}.
;   psSumPath - full path of the checksum file.
foSumFileRules(psSumPath) {
    if oApp.oRules.oSumFiles.Has(psSumPath)
        return oApp.oRules.oSumFiles[psSumPath]
    sRelPath := fsRelativeToRoot(psSumPath), lExcludedPath := flAnyRuleMatches(oApp.oRules.oExclude, psSumPath, sRelPath)
    return oApp.oRules.oSumFiles[psSumPath] := {lExcludedPath: lExcludedPath, lIncluded: flAnyRuleMatches(oApp.oRules.oInclude, "", sRelPath)   ; "": a checksum file that a + list names does not bring its own files
        , lExcluded: (lExcludedPath && oApp.iMode = iAnyFileMode) || flAnyRuleMatches(oApp.oRules.oNoRead, "", sRelPath)}
}

; Filter rules of mode 5: neither the file nor its checksum file matches an exclusion and, when there are
; inclusions, one of them matches.
;   psFile, psSumPath - full paths ("" = no checksum file).
flSummedFileAllowed(psFile, psSumPath) {
    oSumRules := psSumPath != "" ? foSumFileRules(psSumPath) : {lExcluded: false, lExcludedPath: false, lIncluded: false}
    if (oSumRules.lExcluded || oSumRules.lExcludedPath)
        return false
    sRelPath := fsRelativeToRoot(psFile)
    if flAnyRuleMatches(oApp.oRules.oExclude, psFile, sRelPath)
        return false
    return !oApp.oRules.lIncludes || oSumRules.lIncluded || flAnyRuleMatches(oApp.oRules.oInclude, psFile, sRelPath)
}

; Builds the entries of mode 5 (poFound.aArchives) from the checksum files found: one per file named, with its
; checksums (aSums), the checksum files of other folders that name it (aFarFiles) and lMissing; then, with "List
; files without checksum", the other files. Left out: missing originals of recompressed archives, and the
; joined name of a split set (name.7z, when only its volumes name.7z.001... exist).
;   poFound - fFindArchives result; paErrors - receives the checksum files that could not be read.
fCollectSummedFiles(poFound, paErrors) {
    oByPath := Map(), oByPath.CaseSense := false
    aOrder := [], iDone := 0, iTotal := 0
    for sFolder, aSumFiles in poFound.oChecksumFiles
        iTotal += aSumFiles.Length
    for sFolder, aSumFiles in poFound.oChecksumFiles
        for sSumPath in aSumFiles {
            if oApp.lCancel
                return
            fShowProgress(fsLoc("sbInspecting", ++iDone, iTotal, fsShownPath(sSumPath)))
            oParsed := foCachedChecksumFile(sSumPath)
            if (oParsed.sError != "") {
                if (oParsed.sError != "online")   ; those are only counted
                    paErrors.Push(fsShownPath(sSumPath) " — " oParsed.sError)
                continue
            }
            oReferences := foSumReferences(sSumPath), iFile := 0
            for sFile, aSums in oReferences {
                if !(++iFile & 63) {
                    if oApp.lCancel
                        return
                    fShowProgress(fsLoc("sbMatchingList", fsShownPath(sSumPath), iFile, oReferences.Count))
                }
                if !flSummedFileAllowed(sFile, sSumPath)
                    continue
                if !oByPath.Has(sFile) {
                    oInfo := foQueryFile(sFile)
                    if (oInfo.lLink && oUi.chkIgnoreFileLinks.Value) {
                        oApp.oIgnoredLinks[sFile] := true
                        continue
                    }
                    sLinkState := fsLinkState(oInfo, sFile)
                    if (!oInfo.lExists && foQueryFile(sFile ".001").lExists)
                        continue
                    if (oInfo.lExists && !oInfo.lBrokenLink && !flScanSizeAllows(oInfo.iSize))
                        continue
                    oByPath[sFile] := {sPath: sFile, aParts: [sFile], iSize: oInfo.iSize, tModified: oInfo.tModifiedFiletime
                        , iAttr: oInfo.iAttr, sKind: "file", lMissing: !oInfo.lExists && sLinkState != "outside", sLinkState: sLinkState
                        , aFarFiles: [], aSums: []}
                    aOrder.Push(sFile)
                }
                oItem := oByPath[sFile]
                for oSum in aSums
                    oItem.aSums.Push(oSum)
                if (fsParentPath(sSumPath) != fsParentPath(sFile))
                    oItem.aFarFiles.Push(sSumPath)
            }
        }
    for sFile in aOrder {
        oItem := oByPath[sFile]
        if (oItem.sLinkState = "outside" && oApp.oOutsideLinks.Has(sFile))   ; counted by its row
            oApp.oOutsideLinks.Delete(sFile)
        if (oItem.sLinkState = "broken")   ; its row says so: not repeated in the list of errors
            fRemoveValue(paErrors, fsLoc("errLinkTarget", fsShownPath(sFile)))
        lOnlyOriginal := true
        for oSum in oItem.aSums
            lOnlyOriginal := lOnlyOriginal && oSum.oEntry.lOriginal
        if !((oItem.lMissing || (oItem.sLinkState = "outside" && !foQueryFile(sFile).lExists)) && lOnlyOriginal)
            poFound.aArchives.Push(oItem)
    }
    for oFile in poFound.aOthers
        if (!oByPath.Has(oFile.sPath) && !flIsSumBackup(oFile.sPath) && flSummedFileAllowed(oFile.sPath, "") && flScanSizeAllows(oFile.iSize))
            poFound.aArchives.Push({sPath: oFile.sPath, aParts: [oFile.sPath], iSize: oFile.iSize, tModified: oFile.tModified
                , iAttr: oFile.iAttr, sKind: "file", lMissing: false, sLinkState: "", aFarFiles: [], aSums: []})
}

; What a file symlink is in mode 5: "broken" (its target does not exist), "unfollowed" ("Follow file symlinks" is off),
; "unfollowedBroken" (both) or "" (ordinary file, or a link to follow). With "Ignore links outside the base path",
; "outside" comes before them all: a link that leads out of the scanned folder, or any file (also a missing one)
; behind such a linked folder. Its hash is checked only when "".
;   poInfo - foQueryFile result; psPath - full path of the file.
fsLinkState(poInfo, psPath) {
    if (oUi.chkIgnoreOutside.Value && (poInfo.lLink ? flLeadsOutside(psPath) : flFolderLeadsOutside(fsParentPath(psPath))))
        return "outside"
    if !poInfo.lLink
        return ""
    if oUi.chkFollowFile.Value
        return poInfo.lBrokenLink ? "broken" : ""
    return poInfo.lBrokenLink ? "unfollowedBroken" : "unfollowed"
}

; "Ignore file symlinks" clicked: it counts from the next scan; the "Symlink" column follows at once.
fOnIgnoreLinksChanged(*) {
    fApplyColumnLayout()
    fApplyGrouping()
    fUpdateButtonStates()
}

; Takes a value out of an array (every occurrence).
fRemoveValue(paValues, psValue) {
    iPos := paValues.Length   ; from the end, so a removal does not move the ones still to check
    while (iPos > 0) {
        if (paValues[iPos] == psValue)
            paValues.RemoveAt(iPos)
        iPos--
    }
}

; fFindSums of mode 5: every entry that names the file, in the checksum files of its folder and in aFarFiles.
; The scan already collected them (aScanSums, used once). Results of earlier checks are kept while the listed
; hash is the same.
fFindAnyFileSums(poRow) {
    poRow.aPartSums := []
    if IsObject(poRow.aScanSums) {
        poRow.aSums := poRow.aScanSums, poRow.aScanSums := ""
        return
    }
    oChecks := Map()
    for oSum in poRow.aSums
        oChecks[StrLower(oSum.sPath) "|" oSum.sHash] := oSum.sCheck
    poRow.aSums := []
    for aSumFiles in [poRow.aChecksumFiles, poRow.aFarFiles]
        for sSumPath in aSumFiles
            for oSum in foSumReferences(sSumPath).Get(poRow.sPath, []) {
                if !flSummedFileAllowed(poRow.sPath, sSumPath)
                    continue
                oSum.sCheck := oChecks.Get(StrLower(oSum.sPath) "|" oSum.sHash, "")
                poRow.aSums.Push(oSum)
            }
}

; Inspection of a row of mode 5: its checksums, their check (when the option is on) and the sidecar dates.
fInspectAnyFile(poRow, poOptions) {
    poRow.sType := StrUpper(fsExtension(fsFileName(poRow.sPath), 2))
    fFindRowSums(poRow)
    if (poRow.lMissing || poRow.sLinkState != "") {
        poRow.lInvalid := poRow.sLinkState != "unfollowed" && poRow.sLinkState != "outside"
        return
    }
    lReadable := !(poOptions.lVerifyExternal && poRow.aSums.Length) || flReadyToVerify(poRow)
    fReadRowContent(poRow, {lVerifyExternal: poOptions.lVerifyExternal && lReadable})
}

; Clears the results of a row of mode 5 before its hashes are checked again. Returns false when it cannot be
; read (online-only file) and the MD5 of the cloud does not help either.
flReadyToVerify(poRow) {
    poRow.sError := ""
    poRow.lOnlineOnly := flSkipOnline(poRow.iAttr, poRow.sPath)
    if (poRow.lOnlineOnly && !flHasCloudSum(poRow)) {
        poRow.sError := "errOnlineOnly"
        return false
    }
    poRow.lCloudSum := false
    for oSum in poRow.aSums
        oSum.sCheck := ""
    return true
}

; Tells whether one of the hashes of a row can be compared with the MD5 of the cloud.
flHasCloudSum(poRow) {
    for oSum in poRow.aSums
        if (oSum.sAlgorithm = "MD5" && StrLen(oSum.sHash) = 32)
            return fsCloudMd5(poRow.sPath, poRow.iAttr) != ""
    return false
}

; "Verify hashes": checks the checked rows that have a checksum, in the order of the "Order" list, with the parallel
; jobs of the scan; the file is looked up again first.
fDoVerifySums(*) {
    fSetBusy(true)
    sContentRead := "", oPool := "", aPools := [], oApp.oReads := Map()
    try {
        aToRead := []
        fForgetOutsideFolders()
        fForgetDriveFolders()
        for iIndex in faCheckedIndexes() {
            if oApp.lCancel
                break
            oRow := oApp.aRows[iIndex]
            if !oRow.aSums.Length
                continue
            oInfo := foQueryFile(oRow.sPath)
            oRow.sLinkState := fsLinkState(oInfo, oRow.sPath), oRow.lMissing := !oInfo.lExists && oRow.sLinkState != "outside"
            oRow.lInvalid := oRow.lMissing || (oInfo.lBrokenLink && oRow.sLinkState != "outside")
            oRow.iSize := oInfo.iSize, oRow.tModified := oInfo.tModifiedFiletime, oRow.iAttr := oInfo.iAttr
            if !(oRow.lMissing || oRow.sLinkState != "") {
                if flReadyToVerify(oRow) {
                    oRow.iCredited := 0, oRow.iTasks := 0
                    oRow.iPlan := 65536 + fiBytesToHash(oRow.sPath, oRow.iAttr, oRow.aSums, oRow.iSize)
                    aToRead.Push(oRow)
                    continue
                }
            } else
                for oSum in oRow.aSums   ; results of an earlier check no longer hold
                    oSum.sCheck := ""
            fUpdateGridRow(oRow)
        }
        for oGroup in faRowsByFolder(aToRead) {
            if oApp.lCancel
                break
            fEnterFolder(oGroup.sRoot), iPlanned := 0
            for oRow in oGroup.aRows
                iPlanned += oRow.iPlan
            oPool := oApp.oPool := CScanPool(fiScanJobs(oGroup.sRoot), iPlanned, oGroup.aRows.Length, true)
            aPools.Push(oPool)
            for oRow in faInOrder(oGroup.aRows) {
                fQueueSums(oRow)
                if oRow.iTasks
                    oRow.sJob := ["stWaiting"]
                else
                    oPool.fRowDone(oRow)
                fUpdateGridRow(oRow)
            }
            oPool.fDrain()
            oPool.fStop()
        }
        oApp.oReads := Map()
        sContentRead := fsReadSummary(aPools)
        if (oUi.chkHideOk.Value || !oUi.chkListMissing.Value)
            fRebuildGrid()
        else {
            fApplyColumnLayout()
            fApplyGrouping()
        }
        fSetStatus((oApp.lCancel ? fsLoc("sbCanceled") " " : "") fsSumScanSummary() sContentRead)
    } finally {
        if IsObject(oPool)
            oPool.fStop()
        oApp.oPool := ""
        fSetBusy(false)
    }
}

; State of a row of mode 5: "missing", the link states of fsLinkState, "none" (no checksum), "bad" (some hash
; differs), "err" (some could not be checked), "ok" (all match) or "todo" (some not checked yet).
fsSumState(poRow) {
    if poRow.lMissing
        return "missing"
    if (poRow.sLinkState != "")
        return poRow.sLinkState
    if !poRow.aSums.Length
        return "none"
    oSeen := Map()
    for oSum in poRow.aSums
        oSeen[oSum.sCheck] := true
    return oSeen.Has("bad") ? "bad" : oSeen.Has("err") ? "err" : oSeen.Has("") ? "todo" : "ok"
}

; Hashes of a row that come from a list (or from a checksum file of another folder), not from its own sidecar.
; The original of a recompressed archive is not one of them.
faListedSums(poRow) {
    aListed := []
    for oSum in poRow.aSums
        if !(oSum.lSingle || oSum.oEntry.lOriginal)
            aListed.Push(oSum)
    return aListed
}

; "Split list" button: writes, beside each checked file, its own sidecar with the hash its list already has
; (nothing is hashed; Rafael, 2026-12-24). The list stays as it is and no existing sidecar is changed. A hash
; that failed the check, or that another checksum file of the row contradicts, is not copied.
fDoSplitList(*) {
    aErrors := [], iDone := 0, iExisting := 0
    fSetBusy(true)
    try {
        for iIndex in faCheckedIndexes() {
            oRow := oApp.aRows[iIndex]
            oInfo := foQueryFile(oRow.sPath)
            if (!oInfo.lExists || oInfo.lBrokenLink || !(aListed := faListedSums(oRow)).Length)
                continue
            oSeen := Map(), lWritten := false
            for oSum in aListed {
                if oSeen.Has(oSum.sAlgorithm)
                    continue
                oSeen[oSum.sAlgorithm] := true
                if ((sError := fsSplitProblem(oRow, oSum)) != "") {
                    aErrors.Push(fsShownPath(oRow.sPath) " — " sError)
                    continue
                }
                sSidecar := oRow.sPath "." oAlgorithms[oSum.sAlgorithm].sExtension
                if foQueryFile(sSidecar).lExists {
                    iExisting++
                    continue
                }
                sLine := fsNewSidecarLine(oSum.sAlgorithm, oSum.sHash, fsFileName(oRow.sPath)) "`n"
                if ((sError := fsWriteNewTextFile(fsLongPath(sSidecar), sLine)) != "") {
                    aErrors.Push(fsShownPath(sSidecar) " — " sError)
                    continue
                }
                fsSetTimes(sSidecar, oInfo.tCreatedFiletime, oInfo.tModifiedFiletime)
                iDone++, lWritten := true
            }
            if !lWritten
                continue
            aOldSums := oRow.aSums
            oRow.aChecksumFiles := faFolderChecksumFiles(oRow.sFolder)
            fFindSums(oRow)
            for oSum in oRow.aSums   ; same hash as one already checked: same result
                for oOld in aOldSums
                    if (oSum.sCheck = "" && oOld.sAlgorithm = oSum.sAlgorithm && oOld.sHash = oSum.sHash)
                        oSum.sCheck := oOld.sCheck
            fUpdateGridRow(oRow)
        }
    } finally {
        fSetBusy(false)
    }
    fSetStatus(fsLoc("sbSidecarsMade", iDone, iExisting, aErrors.Length))
    fShowErrors(aErrors, "errsSidecars")
}

; Why the hash of a list must not become a sidecar ("" = it may).
fsSplitProblem(poRow, poSum) {
    if (StrLen(poSum.sHash) != oAlgorithms[poSum.sAlgorithm].iHexLength)
        return fsLoc("errSumLength", fsShownPath(poSum.sPath))
    if (poSum.sCheck = "bad")
        return fsLoc("errSumWrong", fsShownPath(poSum.sPath))
    if (poSum.sCheck != "ok")
        for oOther in poRow.aSums
            if (oOther.sAlgorithm = poSum.sAlgorithm && oOther.sHash != poSum.sHash)
                return fsLoc("errSumOther", oAlgorithms[poSum.sAlgorithm].sDisplay)
    return ""
}

; ----------------------------------------------------------------------------- lists split by file size
; A checksum list can be split into several, one per range of file size, and joined back (Rafael, 2026-12-25).
; The parts stay beside the list, so their lines do not change: list.sha256 -> list.1_~1M.sha256 (up to 1M),
; list.2_1M~16M.sha256… list.5_1G~.sha256 (over 1G), and list.6_~unknown.sha256 for files whose size cannot be known
; (missing ones). Nothing is hashed. 1.4.39 named them list.size1-up-to-1MiB.sha256, still understood.

; Tells whether a checksum file is one of those parts: {sTarget (path of the list it was split from, which may not
; exist), fOrder (parts of a list sorted by it go from the smallest files on)}, or "" when it is not.
;   psSumPath - full path of the checksum file.
foSizePart(psSumPath) {
    sName := fsFileName(psSumPath), sExtension := fsExtension(sName)
    sName := SubStr(sName, 1, -StrLen(sExtension) - 1)
    if !InStr(sName, "~") && !InStr(sName, ".size")
        return ""
    ; marks at both ends: see foParseChecksumLine. Limits have no "." (1,5G), so the list may be called "a.2"
    sLimit := "\d+(?:,\d+)?[BKMGTPkmgtp]"
    if RegExMatch(Chr(1) sName Chr(1), "\.(\d+)_(?:~unknown|" sLimit "~(?:" sLimit ")?|~" sLimit ")\x01$", &oMatch) {
        fOrder := Number(oMatch[1])
    } else if RegExMatch(Chr(1) sName Chr(1), "i)\.size(?:-unknown|(\d+)-(?:up-to|over)-\d+(?:\.\d+)?(?:[KMGTP]i?)?B)\x01$", &oMatch)
        fOrder := oMatch[1] = "" ? 1e30 : Number(oMatch[1])
    else
        return ""
    if (oMatch.Pos < 3)   ; nothing before the ending
        return ""
    return {sTarget: RTrim(fsParentPath(psSumPath), "\") "\" SubStr(sName, 1, oMatch.Pos - 2) "." sExtension, fOrder: fOrder}
}

; Path of the list a part was split from, or "" when the file is not such a part.
fsSizePartTarget(psSumPath) => (oPart := foSizePart(psSumPath)) ? oPart.sTarget : ""

; "Split / join list…" button: menu with the three actions.
fShowSplitMenu(*) {
    if oApp.lBusy
        return
    lChecked := false
    for iIndex in faCheckedIndexes() {
        oRow := oApp.aRows[iIndex]
        if (!oRow.lMissing && faListedSums(oRow).Length) {
            lChecked := true
            break
        }
    }
    oLists := foListsOfRows(), oMenu := Menu()
    for aItem in [["menuSplitFiles", fDoSplitList, lChecked], ["menuSplitSize", fDoSplitBySize, oLists.aLists.Length > 0], ["menuJoinSize", fDoJoinSizeParts, oLists.oTargets.Count > 0]] {
        sLabel := fsLoc(aItem[1])
        oMenu.Add(sLabel, aItem[2])
        if !aItem[3]
            oMenu.Disable(sLabel)
    }
    oMenu.Show()
}

; Lists that name the files of the grid: {aLists: paths of the lists with two or more files, oTargets: Map(list
; to make -> true) of the parts found}.
foListsOfRows() {
    oResult := {aLists: [], oTargets: Map()}, oSeen := Map()
    oResult.oTargets.CaseSense := false, oSeen.CaseSense := false
    for oRow in oApp.aRows {
        if oRow.lRemoved
            continue
        for oSum in oRow.aSums {
            if oSeen.Has(oSum.sPath)
                continue
            oSeen[oSum.sPath] := true
            if ((sTarget := fsSizePartTarget(oSum.sPath)) != "") {
                oResult.oTargets[sTarget] := true
                continue
            }
            iOwn := 0
            for oEntry in foCachedChecksumFile(oSum.sPath).aEntries
                if (!oEntry.lOriginal && ++iOwn > 1) {
                    oResult.aLists.Push(oSum.sPath)
                    break
                }
        }
    }
    return oResult
}

; Parts of a list that exist now, from the smallest files on. Excluded ones are not read, so not returned.
faSizeParts(psTarget) {
    aParts := [], aOrders := []
    for sSumPath in faFolderChecksumFiles(fsParentPath(psTarget)) {
        if !(oPart := foSizePart(sSumPath)) || oPart.sTarget != psTarget || flSumFileExcluded(sSumPath)
            continue
        iPlace := 1
        while (iPlace <= aParts.Length && aOrders[iPlace] <= oPart.fOrder)
            iPlace++
        aParts.InsertAt(iPlace, sSumPath), aOrders.InsertAt(iPlace, oPart.fOrder)
    }
    return aParts
}

; Reads a whole list to split or join it. Returns {sPath, sError, sText, sEncoding, sNewline, aComments, aItems:
; [{sLine, sName, sFile, sHash, sKey (file and algorithm), iSize, lOriginal}], aOriginals}. A list with lines that
; are not understood is refused: they could not be put in the right place.
foReadSumList(psPath) {
    oList := {sPath: psPath, sError: "", sText: "", sEncoding: "", sNewline: "`r`n", aComments: [], aItems: [], aOriginals: []}
    sEncoding := "", sError := ""
    oList.sText := fsReadExactText(psPath, &sEncoding, &sError)
    oList.sEncoding := sEncoding
    if ((oList.sError := sError) != "")
        return oList
    lSfvFirst := SubStr(psPath, -4) = ".sfv", sFolder := fsParentPath(psPath), sExtensionAlgorithm := oExtensionAlgorithms[fsExtension(psPath)]
    oParsed := foParseChecksumText(oList.sText, lSfvFirst)
    oList.sNewline := oParsed.sNewline, oList.aOriginals := oParsed.aOriginals
    iInvalid := oParsed.iInvalid
    for sLine in StrSplit(oList.sText, "`n") {
        sLine := Trim(sLine, "`r"), sTrimmed := Trim(sLine)
        if (sTrimmed = "")
            continue
        if InStr(";#", SubStr(sTrimmed, 1, 1)) {
            oList.aComments.Push(sTrimmed)
            continue
        }
        oEntry := foParseChecksumLine(LTrim(sLine), sTrimmed, lSfvFirst)
        if (!oEntry || oEntry.sStyle = "bare") {
            iInvalid := Max(iInvalid, 1)
            continue
        }
        sFile := fsResolveReference(psPath, sFolder, oEntry.sName)
        sAlgorithm := fsResolveAlgorithm(sExtensionAlgorithm, oEntry.sTag, StrLen(oEntry.sHash))
        oList.aItems.Push({sLine: sLine, sName: oEntry.sName, sFile: sFile, sHash: StrLower(oEntry.sHash), iSize: -1
            , sKey: StrLower(sFile != "" ? sFile : oEntry.sName) "|" (sAlgorithm != "" ? sAlgorithm : oEntry.sTag StrLen(oEntry.sHash))
            , lOriginal: flIsOriginalEntry(oEntry, oParsed.aOriginals)})
    }
    if iInvalid
        oList.sError := fsLoc("errListInvalid", iInvalid)
    return oList
}

; Looks up the size of every file of a list (-1 = unknown); the missing original of a recompressed archive has it
; in the comment. Returns false when canceled.
flMeasureList(poList) {
    for oItem in poList.aItems {
        if oApp.lCancel
            return false
        fShowProgress(fsLoc("sbReadingSizes", A_Index, poList.aItems.Length, fsShownPath(poList.sPath)))
        oItem.iSize := foQueryFile(oItem.sFile).iSize
        if (oItem.iSize < 0 && oItem.lOriginal)
            for oOriginal in poList.aOriginals
                if (oOriginal.sName = oItem.sName)
                    oItem.iSize := oOriginal.iSize
        if !Mod(A_Index, 200)
            Sleep(-1)   ; Cancel button
    }
    return true
}

; Reads the size limits typed by the user ("1m 16m; 1,5g"), in any order. Returns [{iBytes, sLabel}] from the
; smallest to the largest, or "" when one is not a size or there is none.
faParseSizeLimits(psText) {
    aLimits := []
    if !flRegExSafe(psText)
        return ""
    psText := RegExReplace(psText, "i)(\d)\s+(?=[kmgtp]?i?b?(?:[\s;,]|$))(?=[kmgtpb])", "$1")   ; "16 m" is one size
    for sPart in StrSplit(RegExReplace(psText, "[\s;]+", ";"), ";") {
        if ((sPart := Trim(sPart, ",")) = "")
            continue
        oSize := foParseSize(sPart)
        if (!oSize.lOk || oSize.lEmpty)
            return ""
        iPlace := 1
        while (iPlace <= aLimits.Length && aLimits[iPlace].iBytes < oSize.iBytes)
            iPlace++
        if (iPlace <= aLimits.Length && aLimits[iPlace].iBytes = oSize.iBytes)
            continue
        sNumber := RTrim(RTrim(Format("{:.4f}", oSize.fNumber), "0"), ".")   ; it goes into file names: see foSizePart
        aLimits.InsertAt(iPlace, {iBytes: oSize.iBytes, sLabel: StrReplace(sNumber, ".", ",") SubStr(oApp.sUnitStyle = "si" ? "Bkmgtp" : "BKMGTP", oSize.iUnit + 1, 1)})
    }
    return aLimits.Length ? aLimits : ""
}

; Range of a size: 1 = up to the first limit… limits + 1 = over the last one, limits + 2 = unknown size.
fiSizeRange(piSize, paLimits) {
    if (piSize < 0)
        return paLimits.Length + 2
    for oLimit in paLimits
        if (piSize <= oLimit.iBytes)
            return A_Index
    return paLimits.Length + 1
}

; Path of the part of a list for one range (fiSizeRange). The number has only the digits that the ranges need.
;   plUnknown - whether the list has files of unknown size (one range more).
fsSizePartPath(psListPath, paLimits, piRange, plUnknown) {
    iCount := paLimits.Length, sExtension := fsExtension(psListPath)
    sNumber := Format("{:0" StrLen(iCount + 1 + plUnknown) "}", piRange)   ; same width: the names sort from the smallest files on
    sRange := sNumber "_" (piRange > iCount + 1 ? "~unknown" : (piRange > 1 ? paLimits[piRange - 1].sLabel : "") "~" (piRange > iCount ? "" : paLimits[piRange].sLabel))
    return SubStr(psListPath, 1, -StrLen(sExtension) - 1) "." sRange "." sExtension
}

; "Split by file size…": asks for the limits and the lists, then writes the parts of each one.
fDoSplitBySize(*) {
    aErrors := [], aLists := [], oChecked := Map(), oChecked.CaseSense := false
    for iIndex in faCheckedIndexes()
        for oSum in oApp.aRows[iIndex].aSums
            oChecked[oSum.sPath] := true
    fSetBusy(true)
    try {
        for sPath in foListsOfRows().aLists {
            oList := foReadSumList(sPath)
            if (oList.sError != "")
                aErrors.Push(fsShownPath(sPath) " — " oList.sError)
            else if flMeasureList(oList)
                aLists.Push(oList)
            if oApp.lCancel
                break
        }
        lCanceled := oApp.lCancel
    } finally
        fSetBusy(false)
    if (!lCanceled && aLists.Length)
        fSetStatus(fsLoc("sbAskLimits"))
    oChoice := lCanceled || !aLists.Length ? "" : foAskSizeSplit(aLists, oChecked)
    if !oChoice {
        fSetStatus(fsLoc(lCanceled || aLists.Length ? "sbCanceled" : "sbNoListRead"))
        fShowErrors(aErrors, "errsSizeSplit")
        return
    }
    aNew := [], aGone := [], aNotes := [], iDone := 0
    fSetBusy(true)
    try {
        for oList in oChoice.aLists {
            if flCanceledNow()
                break
            fSetStatus(fsLoc("sbWritingParts", fsShownPath(oList.sPath)))
            aParts := faWriteSizeParts(oList, oChoice.aLimits, aErrors)
            if !aParts.Length
                continue
            iDone++
            for sPart in aParts
                aNew.Push(sPart)
            if !oChoice.lDelete
                continue
            if ((sError := fsDisposeFiles([oList.sPath], "recycle", "", "", true, aNotes)) != "")
                aErrors.Push(fsShownPath(oList.sPath) " — " sError)
            else
                aGone.Push(oList.sPath)
        }
        lCanceled := oApp.lCancel
        if aNew.Length
            fSumFilesChanged(aNew, aGone)
    } finally
        fSetBusy(false)
    fSetStatus(lCanceled && !iDone ? fsLoc("sbCanceled") : fsLoc("sbSizeSplit", iDone, aNew.Length, aGone.Length, aErrors.Length) (aNotes.Length ? " " fsJoinArray(aNotes, " · ") : ""))
    fShowErrors(aErrors, "errsSizeSplit")
}

; Lets a click on Cancel arrive; true when it did.
flCanceledNow() {
    Sleep(-1)
    return oApp.lCancel
}

; Writes the parts of one list, all or none (none after Cancel), each read back and with the dates of the list. Returns their paths.
faWriteSizeParts(poList, paLimits, paErrors) {
    sShown := fsShownPath(poList.sPath), sEncoding := "", sError := "", aParts := []
    if (fsReadExactText(poList.sPath, &sEncoding, &sError) !== poList.sText || sError != "")
        sError := sError != "" ? sError : fsLoc("errSumChanged")
    else
        for sSumPath in faFolderChecksumFiles(fsParentPath(poList.sPath))
            if (fsSizePartTarget(sSumPath) = poList.sPath) {
                sError := fsLoc("errPartsExist", fsFileName(sSumPath))
                break
            }
    if (sError != "") {
        paErrors.Push(sShown " — " sError)
        return aParts
    }
    sComments := "", oLines := Map()   ; range -> lines
    for sComment in poList.aComments
        sComments .= sComment poList.sNewline
    for oItem in poList.aItems {
        if (!Mod(A_Index, 1000) && flCanceledNow())
            return aParts
        iRange := fiSizeRange(oItem.iSize, paLimits)
        if !oLines.Has(iRange)
            oLines[iRange] := []
        oLines[iRange].Push(oItem.sLine)
    }
    if (oLines.Count < 2) {
        paErrors.Push(sShown " — " fsLoc("errOneRange"))
        return aParts
    }
    oInfo := foQueryFile(poList.sPath)
    for iRange, aLines in oLines {
        sText := sComments   ; every part keeps the comment about the originals
        for sLine in aLines   ; only a variable grows in place: text in a Map would be copied whole at every line
            sText .= sLine poList.sNewline
        sPart := fsSizePartPath(poList.sPath, paLimits, iRange, oLines.Has(paLimits.Length + 2))
        if (lCanceled := flCanceledNow()) || (sError := fsWriteSumList(sPart, sText, poList.sEncoding, oInfo.tCreatedFiletime, oInfo.tModifiedFiletime)) != "" {
            if !lCanceled
                paErrors.Push(fsShownPath(sPart) " — " sError)
            fsRemoveFiles(aParts, false)   ; only the ones just written here
            return []
        }
        aParts.Push(sPart)
    }
    return aParts
}

; Writes a new checksum list and reads it back. Returns "" or an error message (then no file is left).
;   ptCreated, ptModified - dates to give it (0 = left as they are).
fsWriteSumList(psPath, psText, psEncoding, ptCreated, ptModified) {
    if !flSameWhenEncoded(psText, psEncoding)
        return fsLoc("errSumEncoding")
    if ((sError := fsWriteNewTextFile(fsLongPath(psPath), psText, psEncoding)) != "")
        return sError
    sRead := fsReadExactText(psPath, &psEncoding, &sError)
    if (sError = "" && sRead !== psText)
        sError := fsLoc("errSumEncoding")
    if (sError != "")
        fsRemoveFiles([psPath], false)
    else
        fsSetTimes(psPath, ptCreated, ptModified)
    return sError
}

; Asks for the size limits and which lists to split. Returns {aLists, aLimits, lDelete} or "" when canceled.
;   paLists - foReadSumList objects, measured; poChecked - Map(path -> true): lists of the checked files, which
;   come checked (all of them when there is none).
foAskSizeSplit(paLists, poChecked) {
    oResult := {xChosen: ""}, aLimits := "", lAny := false
    for oList in paLists
        lAny := lAny || poChecked.Has(oList.sPath)
    oDialog := Gui("+Owner" oMainWin.Hwnd " -DPIScale -MinimizeBox", fsLoc("dlgSizeTitle"))
    oDialog.SetFont("s9", "Segoe UI")
    oDialog.AddText("x12 y12 w960", fsLoc("dlgSizeIntro"))
    oDialog.AddText("x12 y+12 w130", fsLoc("lblSizeLimits"))
    oLimits := oDialog.AddEdit("x+4 yp-3 w360", oApp.sSizeLimits)
    oDialog.AddText("x+10 yp+3 w450 cGray", fsLoc("lblSizeLimitsHint"))
    oGrid := oDialog.AddListView("x12 y+12 w960 r10 Checked Grid NoSort", [fsLoc("colSumFile"), fsLoc("colListed"), fsLoc("colSizeParts")])
    for oList in paLists
        oGrid.Add(!lAny || poChecked.Has(oList.sPath) ? "Check" : "", fsShownPath(oList.sPath), fsFormatNumber(oList.aItems.Length))
    for iWidth in [330, 80, 525]
        oGrid.ModifyCol(A_Index, iWidth)
    oExample := oDialog.AddText("x12 y+10 w960 r2 0x80")   ; SS_NOPREFIX
    oDelete := oDialog.AddCheckbox("x12 y+8 w690", fsLoc("chkDeleteList"))
    oDelete.Value := oApp.lSplitDelete
    oOk := oDialog.AddButton("x766 yp-4 w110 h26 Default", fsLoc("btnSplitNow"))
    oCancel := oDialog.AddButton("x+6 yp w90 h26", fsLoc("btnCancel"))
    oOk.OnEvent("Click", fChoose)
    oLimits.OnEvent("Change", (*) => (oOk.Enabled := false, SetTimer(fPreview, -300)))
    oGrid.OnEvent("ItemCheck", (*) => fUpdateOk())
    oCancel.OnEvent("Click", fClose)
    oDialog.OnEvent("Close", fClose)
    oDialog.OnEvent("Escape", fClose)
    fPreview()
    hDialog := oDialog.Hwnd
    oMainWin.Opt("+Disabled")
    CUiScale.fShow(oDialog)
    WinWaitClose("ahk_id " hDialog)
    oMainWin.Opt("-Disabled")
    WinActivate("ahk_id " oMainWin.Hwnd)
    return oResult.xChosen

    fClose(*) {
        SetTimer(fPreview, 0)
        oDialog.Destroy()
    }

    fUpdateOk() => oOk.Enabled := IsObject(aLimits) && oGrid.GetNext(0, "Checked") > 0

    fPreview() {
        aLimits := faParseSizeLimits(oLimits.Value)
        oLimits.SetFont(IsObject(aLimits) ? "cDefault" : "cRed")
        lUnknown := false
        for iList, oList in paLists {
            sParts := ""
            if IsObject(aLimits) {
                aCounts := []
                Loop aLimits.Length + 2
                    aCounts.Push(0)
                for oItem in oList.aItems
                    aCounts[fiSizeRange(oItem.iSize, aLimits)]++
                if (iList = 1)   ; its names are the example
                    lUnknown := aCounts[aCounts.Length] > 0
                for iRange, iFiles in aCounts
                    if iFiles
                        sParts .= (sParts = "" ? "" : "  ·  ") (iRange > aLimits.Length + 1 ? fsLoc("rangeUnknown")
                            : ((iRange > 1 ? aLimits[iRange - 1].sLabel : "") "~" (iRange > aLimits.Length ? "" : aLimits[iRange].sLabel))) ": " fsFormatNumber(iFiles)
            }
            oGrid.Modify(iList, "Col3", sParts)
        }
        oExample.Text := IsObject(aLimits) ? fsLoc("lblSizeExample", fsFileName(fsSizePartPath(paLists[1].sPath, aLimits, 1, lUnknown))
            , fsFileName(fsSizePartPath(paLists[1].sPath, aLimits, aLimits.Length + 1, lUnknown))) : fsLoc("lblSizeInvalid")
        fUpdateOk()
    }

    fChoose(*) {
        if !IsObject(aLimits)
            return
        aChosen := [], iItem := 0
        while (iItem := oGrid.GetNext(iItem, "Checked"))
            aChosen.Push(paLists[iItem])
        oApp.sSizeLimits := oLimits.Value, oApp.lSplitDelete := oDelete.Value
        oResult.xChosen := {aLists: aChosen, aLimits: aLimits, lDelete: oDelete.Value}
        fClose()
    }
}

; "Join lists split by size…": makes one list again from the parts of each one. The full list, when it is still
; there, joins too, so a line found only in it is not lost. Equal lines enter once; a file with two different
; hashes stops the join of that list.
fDoJoinSizeParts(*) {
    aErrors := [], aJoins := []
    fSetBusy(true)
    try {
        for sTarget in foListsOfRows().oTargets {
            fShowProgress(fsShownPath(sTarget))
            oJoin := foJoinedList(sTarget, aErrors)
            if IsObject(oJoin)
                aJoins.Push(oJoin)
            Sleep(-1)
            if oApp.lCancel
                break
        }
        lCanceled := oApp.lCancel
    } finally
        fSetBusy(false)
    oChoice := lCanceled || !aJoins.Length ? "" : foAskSizeJoin(aJoins)
    if !oChoice {
        fSetStatus(fsLoc(lCanceled || aJoins.Length ? "sbCanceled" : "sbNoListRead"))
        fShowErrors(aErrors, "errsSizeJoin")
        return
    }
    aNew := [], aGone := [], aNotes := [], aBackups := []
    fSetBusy(true)
    try {
        for oJoin in oChoice.aJoins {
            sBackup := ""
            if ((sError := fsWriteJoinedList(oJoin, &sBackup)) != "") {
                aErrors.Push(fsShownPath(oJoin.sTarget) " — " sError)
                continue
            }
            aNew.Push(oJoin.sTarget)
            if (sBackup != "")
                aBackups.Push(fsShownPath(sBackup))
            if !oChoice.lDelete
                continue
            if ((sError := fsDisposeFiles(oJoin.aParts, "recycle", "", "", true, aNotes)) != "")
                aErrors.Push(fsShownPath(oJoin.sTarget) " — " sError)
            for sPart in oJoin.aParts
                if !foQueryFile(sPart).lExists
                    aGone.Push(sPart)
        }
        fSumFilesChanged(aNew, aGone)
    } finally
        fSetBusy(false)
    fSetStatus(fsLoc("sbSizeJoin", aNew.Length, aGone.Length, aErrors.Length) (aBackups.Length ? " · backup: " fsJoinArray(aBackups, ", ") : "")
        (aNotes.Length ? " " fsJoinArray(aNotes, " · ") : ""))
    fShowErrors(aErrors, "errsSizeJoin")
}

; Reads the parts of a list (and the full one, when it exists) and joins them in memory. Returns {sTarget, aParts,
; aSources (foReadSumList), lExists, iLines, sText, sEncoding, tCreated, tModified}, or "" (reason in paErrors).
foJoinedList(psTarget, paErrors) {
    aParts := faSizeParts(psTarget), lExists := foQueryFile(psTarget).lExists
    if !aParts.Length
        return ""
    aPaths := aParts.Clone(), aSources := [], iProblems := paErrors.Length
    if lExists
        aPaths.InsertAt(1, psTarget)
    oSeen := Map(), aComments := [], oComments := Map(), sOriginals := "", aGroups := [], iLines := 0, tCreated := 0, tModified := 0
    for sPath in aPaths {
        oList := foReadSumList(sPath)
        if (oList.sError != "") {
            paErrors.Push(fsShownPath(sPath) " — " oList.sError)
            continue
        }
        aSources.Push(oList)
        oInfo := foQueryFile(sPath)
        tCreated := tCreated ? Min(tCreated, oInfo.tCreatedFiletime) : oInfo.tCreatedFiletime, tModified := Max(tModified, oInfo.tModifiedFiletime)
        for sComment in oList.aComments {
            lOriginals := SubStr(sComment, 1, StrLen(sOriginalMark)) = sOriginalMark
            for sPiece in lOriginals ? StrSplit(SubStr(sComment, StrLen(sOriginalMark) + 1), " || ") : [sComment] {
                if oComments.Has(sPiece)
                    continue
                oComments[sPiece] := true
                if lOriginals
                    sOriginals .= (sOriginals = "" ? "" : " || ") sPiece   ; one line, or 7-Zip refuses the file
                else
                    aComments.Push(sPiece)
            }
        }
        aKept := []
        for oItem in oList.aItems {
            if !oSeen.Has(oItem.sKey) {
                oSeen[oItem.sKey] := {sHash: oItem.sHash, sPath: sPath}
                aKept.Push(oItem), iLines++
            } else if (oSeen[oItem.sKey].sHash != oItem.sHash)
                paErrors.Push(fsLoc("errJoinConflict", oItem.sName, SubStr(oSeen[oItem.sKey].sHash, 1, 12) "…", fsShownPath(oSeen[oItem.sKey].sPath)
                    , SubStr(oItem.sHash, 1, 12) "…", fsShownPath(sPath)))
        }
        aGroups.Push(aKept)
    }
    if (paErrors.Length > iProblems)
        return ""
    if (sOriginals != "")
        aComments.InsertAt(1, sOriginalMark sOriginals)
    sEncoding := aSources[1].sEncoding, sNewline := aSources[1].sNewline, sText := ""
    for oList in aSources
        if (oList.sEncoding != sEncoding)
            sEncoding := "UTF-8-RAW"
    for sComment in aComments
        sText .= sComment sNewline
    for oItem in faMergeByName(aGroups)
        sText .= oItem.sLine sNewline
    return {sTarget: psTarget, aParts: aParts, aSources: aSources, lExists: lExists, iLines: iLines, sText: sText, sEncoding: sEncoding
        , tCreated: tCreated, tModified: tModified}
}

; Puts the lines of several lists in one sequence. When every list is sorted by name (as a list sorted before the
; split is), the result is sorted the same way; else they follow one another.
;   paGroups - arrays of items of foReadSumList.
faMergeByName(paGroups) {
    aOrders := [(psA, psB) => StrCompare(StrReplace(psA, "/", "\"), StrReplace(psB, "/", "\"), true)
        , (psA, psB) => StrCompare(StrReplace(psA, "\", "/"), StrReplace(psB, "\", "/"), true)
        , (psA, psB) => StrCompare(psA, psB), (psA, psB) => StrCompare(psA, psB, "Locale"), (psA, psB) => StrCompare(psA, psB, "Logical")]
    fiOrder := ""
    for fiTest in aOrders {
        lSorted := true
        for aItems in paGroups
            Loop aItems.Length - 1
                if (fiTest(aItems[A_Index].sName, aItems[A_Index + 1].sName) > 0) {
                    lSorted := false
                    break 2
                }
        if lSorted {
            fiOrder := fiTest
            break
        }
    }
    aMerged := [], aNext := []
    for aItems in paGroups {
        aNext.Push(1)
        if !fiOrder
            aMerged.Push(aItems*)
    }
    if !fiOrder
        return aMerged
    loop {
        iBest := 0
        for iGroup, aItems in paGroups
            if (aNext[iGroup] <= aItems.Length && (!iBest || fiOrder(aItems[aNext[iGroup]].sName, paGroups[iBest][aNext[iBest]].sName) < 0))
                iBest := iGroup
        if !iBest
            return aMerged
        aMerged.Push(paGroups[iBest][aNext[iBest]++])
    }
}

; Writes a joined list. An existing one with other text stays beside it as a backup (fsBackupSumPath), as in
; "Update hash…"; with the same text nothing is written. Returns "" or an error message.
;   poJoin - foJoinedList; psBackup - output: path of the backup ("" = none).
fsWriteJoinedList(poJoin, &psBackup) {
    psBackup := "", sEncoding := "", sError := ""
    for oList in poJoin.aSources   ; still the files that were read?
        if (fsReadExactText(oList.sPath, &sEncoding, &sError) !== oList.sText || sError != "")
            return sError != "" ? sError : fsLoc("errSumChanged")
    if !poJoin.lExists
        return fsWriteSumList(poJoin.sTarget, poJoin.sText, poJoin.sEncoding, poJoin.tCreated, poJoin.tModified)
    if (poJoin.aSources[1].sText == poJoin.sText)
        return ""
    oInfo := foQueryFile(poJoin.sTarget)
    sBackupPath := fsBackupSumPath(poJoin.sTarget, oInfo.tModifiedFiletime)
    if !DllCall("MoveFileExW", "Str", fsLongPath(poJoin.sTarget), "Str", fsLongPath(sBackupPath), "UInt", 0)
        return OSError(A_LastError).Message
    if ((sError := fsWriteSumList(poJoin.sTarget, poJoin.sText, poJoin.sEncoding, oInfo.tCreatedFiletime, 0)) != "") {   ; modified = now
        DllCall("MoveFileExW", "Str", fsLongPath(sBackupPath), "Str", fsLongPath(poJoin.sTarget), "UInt", 0)   ; the old one comes back
        return sError
    }
    psBackup := sBackupPath
    return ""
}

; Shows the lists that can be joined. Returns {aJoins, lDelete} or "" when canceled.
;   paJoins - foJoinedList objects.
foAskSizeJoin(paJoins) {
    oResult := {xChosen: ""}
    oDialog := Gui("+Owner" oMainWin.Hwnd " -DPIScale -MinimizeBox", fsLoc("dlgJoinTitle"))
    oDialog.SetFont("s9", "Segoe UI")
    oDialog.AddText("x12 y12 w860", fsLoc("dlgJoinIntro"))
    oGrid := oDialog.AddListView("x12 y+12 w860 r10 Checked Grid NoSort", [fsLoc("colJoined"), fsLoc("colSizeParts"), fsLoc("colLines"), fsLoc("colNow")])
    for oJoin in paJoins
        oGrid.Add("Check", fsShownPath(oJoin.sTarget), fsFormatNumber(oJoin.aParts.Length), fsFormatNumber(oJoin.iLines)
            , fsLoc(!oJoin.lExists ? "joinNew" : oJoin.aSources[1].sText == oJoin.sText ? "joinSame" : "joinBackup"))
    for iWidth in [400, 70, 80, 285]
        oGrid.ModifyCol(A_Index, iWidth)
    oDelete := oDialog.AddCheckbox("x12 y+14 w590", fsLoc("chkDeleteParts"))
    oDelete.Value := oApp.lJoinDelete
    oOk := oDialog.AddButton("x666 yp-4 w110 h26 Default", fsLoc("btnJoinNow"))
    oCancel := oDialog.AddButton("x+6 yp w90 h26", fsLoc("btnCancel"))
    oOk.OnEvent("Click", fChoose)
    oGrid.OnEvent("ItemCheck", (*) => oOk.Enabled := oGrid.GetNext(0, "Checked") > 0)
    oCancel.OnEvent("Click", (*) => oDialog.Destroy())
    oDialog.OnEvent("Close", (*) => oDialog.Destroy())
    oDialog.OnEvent("Escape", (*) => oDialog.Destroy())
    hDialog := oDialog.Hwnd
    oMainWin.Opt("+Disabled")
    CUiScale.fShow(oDialog)
    WinWaitClose("ahk_id " hDialog)
    oMainWin.Opt("-Disabled")
    WinActivate("ahk_id " oMainWin.Hwnd)
    return oResult.xChosen

    fChoose(*) {
        aChosen := [], iItem := 0
        while (iItem := oGrid.GetNext(iItem, "Checked"))
            aChosen.Push(paJoins[iItem])
        oApp.lJoinDelete := oDelete.Value
        oResult.xChosen := {aJoins: aChosen, lDelete: oDelete.Value}
        oDialog.Destroy()
    }
}

; Rows and grid after checksum files were made or taken away: each row finds its hashes again, and a hash that
; was already checked keeps its result, also in the new file.
;   paNew, paGone - full paths of the checksum files.
fSumFilesChanged(paNew, paGone) {
    oGone := Map(), oRefs := Map(), oFolders := Map()
    oGone.CaseSense := false, oRefs.CaseSense := false, oFolders.CaseSense := false
    for sSumPath in paGone
        oGone[sSumPath] := true
    for aPaths in [paNew, paGone]
        for sSumPath in aPaths
            if oApp.oSumCache.Has(sSumPath)
                oApp.oSumCache.Delete(sSumPath)
    for sSumPath in paNew
        for sFile in foSumReferences(sSumPath)
            (oRefs.Has(sFile) ? oRefs[sFile] : oRefs[sFile] := []).Push(sSumPath)
    oUi.lv.Opt("-Redraw")
    try {
        for iIndex, oRow in oApp.aRows {
            if !(iIndex & 63)
                fShowProgress(fsLoc("sbRefreshing", iIndex, oApp.aRows.Length))
            if oRow.lRemoved
                continue
            lTouched := oRefs.Has(oRow.sPath), oChecks := Map(), lHidden := flRowHidden(oRow)
            for oSum in oRow.aSums {
                lTouched := lTouched || oGone.Has(oSum.sPath)
                if (oSum.sCheck != "")
                    oChecks[oSum.sAlgorithm "|" oSum.sHash] := oSum.sCheck
            }
            if !lTouched
                continue
            aFar := [], oFar := Map(), oFar.CaseSense := false
            for aPaths in [oRow.aFarFiles, oRefs.Get(oRow.sPath, [])]
                for sSumPath in aPaths
                    if !(oGone.Has(sSumPath) || oFar.Has(sSumPath) || fsParentPath(sSumPath) = oRow.sFolder)
                        oFar[sSumPath] := true, aFar.Push(sSumPath)
            if !oFolders.Has(oRow.sFolder)
                oFolders[oRow.sFolder] := faFolderChecksumFiles(oRow.sFolder)
            oRow.aFarFiles := aFar, oRow.aChecksumFiles := oFolders[oRow.sFolder], oRow.aScanSums := ""
            fFindSums(oRow)
            for oSum in oRow.aSums
                if (oSum.sCheck = "")
                    oSum.sCheck := oChecks.Get(oSum.sAlgorithm "|" oSum.sHash, "")
            if !lHidden
                fUpdateGridRow(oRow)   ; only the cells that changed: faster than filling the whole grid again
        }
        fRefreshSumGrid()   ; rows that must hide or come back
        fApplyColumnLayout()   ; longer names of lists
    } finally
        oUi.lv.Opt("+Redraw")
}

; "Update hash…" button (Rafael, 2026-12-25): hashes the checked files again and, after showing the old and the
; new hash of each line that differs, writes the new ones in their checksum files (lists and sidecars). Only
; those lines change; the old checksum file stays beside the new one as a backup with the date after its
; extension (fsBackupSumPath), which no scan reads. Lines of originals of recompressed archives are left alone.
fDoUpdateSums(*) {
    aErrors := [], aChanges := [], aHashed := [], iDone := 0, aBackups := []
    aIndexes := faCheckedInOrder(), aPaths := [], aMd5Paths := []
    for iIndex in aIndexes {
        oRow := oApp.aRows[iIndex], aSums := faUpdatableSums(oRow)
        if aSums.Length
            aPaths.Push(oRow.sPath)
        for oSum in aSums
            if (oSum.sAlgorithm = "MD5" && !oRow.lMissing) {
                aMd5Paths.Push(oRow.sPath)
                break
            }
    }
    if !(iSource := aMd5Paths.Length ? fiAskHashSource(aMd5Paths, "MD5") : 1) {
        fSetStatus(fsLoc("sbCanceled"))
        return
    }
    fSetBusy(true)
    try {
        fBeginWork(faToRead(aPaths, iSource))
        fForgetOutsideFolders()
        for iIndex in aIndexes {
            if oApp.lCancel
                break
            oRow := oApp.aRows[iIndex]
            oInfo := foQueryFile(oRow.sPath)
            if (!oInfo.lExists || !(aSums := faUpdatableSums(oRow)).Length)
                continue
            if ((sLinkState := fsLinkState(oInfo, oRow.sPath)) != "") {
                aErrors.Push(fsShownPath(oRow.sPath) " — " fsLoc("stSum_" sLinkState))
                continue
            }
            oRow.lMissing := false, oRow.sLinkState := "", oRow.lInvalid := false
            oRow.iSize := oInfo.iSize, oRow.tModified := oInfo.tModifiedFiletime, oRow.iAttr := oInfo.iAttr
            aKeys := [], oPosition := Map(), aValid := [], lOthers := false, lCloud := flFromCloud(oRow.sPath, iSource)
            for oSum in aSums {
                if (lCloud && oSum.sAlgorithm != "MD5") {
                    lOthers := true
                    continue
                }
                if (StrLen(oSum.sHash) != oAlgorithms[oSum.sAlgorithm].iHexLength) {
                    aErrors.Push(fsShownPath(oRow.sPath) " — " fsLoc("errSumLength", fsShownPath(oSum.sPath)))
                    continue
                }
                aValid.Push(oSum)
                if !oPosition.Has(oSum.sAlgorithm)
                    aKeys.Push(oSum.sAlgorithm), oPosition[oSum.sAlgorithm] := aKeys.Length
            }
            if lOthers
                aErrors.Push(fsShownPath(oRow.sPath) " — " fsLoc("errCloudOnlyMd5"))
            if !aKeys.Length
                continue
            sError := ""
            aDigests := faHashOf(oRow.sPath, aKeys, iSource, &sError)
            if !IsObject(aDigests) {
                if !oApp.lCancel
                    aErrors.Push(fsShownPath(oRow.sPath) " — " sError)
                continue
            }
            oRow.sError := "", oRow.lOnlineOnly := lCloud && flSkipOnline(oRow.iAttr, oRow.sPath), oRow.lCloudSum := lCloud
            fReadCloudState(oRow)
            for oSum in aValid {
                sNewHash := aDigests[oPosition[oSum.sAlgorithm]]
                oSum.sCheck := sNewHash = oSum.sHash ? "ok" : "bad"
                if (oSum.sCheck = "bad")
                    aChanges.Push({oRow: oRow, oSum: oSum, sNewHash: sNewHash, lDone: false})
            }
            aHashed.Push(oRow)
            fUpdateGridRow(oRow)
        }
        lCanceled := oApp.lCancel
    } finally {
        fSetBusy(false)
    }
    lConfirmed := false
    if (!lCanceled && aChanges.Length) {
        aItems := []
        for oChange in aChanges
            aItems.Push([fsShownPath(oChange.oRow.sPath), fsFileTimeToText(oChange.oRow.tModified, false), fsShownPath(oChange.oSum.sPath)
                , oAlgorithms[oChange.oSum.sAlgorithm].sDisplay, oChange.oSum.sHash, oChange.sNewHash])
        aChosen := faConfirmSumLines(aChanges, aItems, fsLoc("dlgUpdateTitle"), fsLoc("dlgUpdateIntro", aChanges.Length), fsLoc("btnUpdateNow")
            , [fsLoc("colFile"), fsLoc("colArcDate"), fsLoc("colSumFile"), "Hash", fsLoc("colOldHash"), fsLoc(iSource = 2 ? "colNewHashCloud" : "colNewHash")], [215, 140, 190, 70, 215, 215])
        lConfirmed := aChosen.Length > 0
    }
    fSetBusy(true)
    try {
        if lConfirmed
            fWriteSumChanges(aChosen, aErrors, &iDone, aBackups)
        fRefreshSumGrid()
    } finally
        fSetBusy(false)
    if (lCanceled || (aChanges.Length && !lConfirmed))
        fSetStatus(fsLoc("sbCanceled"))
    else if !aChanges.Length
        fSetStatus(fsLoc("sbSumsAlreadyOk", aHashed.Length, aErrors.Length))
    else
        fSetStatus(fsLoc("sbSumsUpdated", iDone, aErrors.Length, fsJoinArray(aBackups, ", ")))
    fShowErrors(aErrors, "errsSumUpdate")
}

; Hashes of a row that "Update hash…" may rewrite: all but the ones of the original of a recompressed archive.
faUpdatableSums(poRow) {
    aFound := []
    for oSum in poRow.aSums
        if !oSum.oEntry.lOriginal
            aFound.Push(oSum)
    return aFound
}

; "Remove from list…" button (Rafael, 2026-12-25; since 2026-12-31 for every checked row, not only the missing ones):
; takes out of the checksum files the lines of the checked files, after showing them. Only the checksum files
; change. Same backup as "Update hash…". A checksum file left without any line (e.g. the sidecar of a missing
; file) is not written again: only its backup stays.
fDoRemoveListed(*) {
    aErrors := [], aChanges := [], aItems := [], iDone := 0, aBackups := [], iExisting := 0
    for iIndex in faCheckedIndexes() {
        oRow := oApp.aRows[iIndex]
        aSums := faUpdatableSums(oRow)
        if (aSums.Length && !flSurelyMissing(oRow.sPath))
            iExisting += aSums.Length
        for oSum in aSums {
            aChanges.Push({oRow: oRow, oSum: oSum, sNewHash: "", lDone: false})
            aItems.Push([fsShownPath(oRow.sPath), faRowFields(oRow)[iColStatus], fsShownPath(oSum.sPath), oAlgorithms[oSum.sAlgorithm].sDisplay, oSum.sHash])
        }
    }
    aChosen := !aChanges.Length ? [] : faConfirmSumLines(aChanges, aItems, fsLoc("dlgRemoveTitle"), fsLoc("dlgRemoveIntro", aChanges.Length, iExisting)
        , fsLoc("btnRemoveNow"), [fsLoc("colFile"), fsLoc("colStatus"), fsLoc("colSumFile"), "Hash", fsLoc("colOldHash")], [370, 210, 250, 65, 150])
    if aChosen.Length {
        fSetBusy(true)
        try {
            fWriteSumChanges(aChosen, aErrors, &iDone, aBackups)
            fRefreshSumGrid()
        } finally
            fSetBusy(false)
    }
    fUpdateButtonStates()
    fSetStatus(aChosen.Length ? fsLoc("sbSumsRemoved", iDone, aErrors.Length, fsJoinArray(aBackups, ", ")) : fsLoc("sbCanceled"))
    fShowErrors(aErrors, "errsSumRemove")
}

; "Add to list…" button (Rafael, 2026-12-25): hashes the checked files that have no checksum and adds them to an
; existing list of their folder or of a folder above it, inside the scanned folder; the user picks the list.
; Same backup as "Update hash…". The new lines copy the style of the list (foListStyle).
fDoAddToList(*) {
    aRows := [], oLists := Map(), oLists.CaseSense := false, oByFolder := Map(), oByFolder.CaseSense := false
    for iIndex in faCheckedIndexes() {
        oRow := oApp.aRows[iIndex]
        if (faUpdatableSums(oRow).Length || !foQueryFile(oRow.sPath).lExists)
            continue
        aRows.Push(oRow)
        sFolder := oRow.sFolder
        Loop {
            if !oByFolder.Has(sFolder)
                oByFolder[sFolder] := faListsIn(sFolder)
            for sListPath in oByFolder[sFolder] {
                if !flSummedFileAllowed(oRow.sPath, sListPath)
                    continue
                if !oLists.Has(sListPath)
                    oLists[sListPath] := {sPath: sListPath, aRows: []}
                oLists[sListPath].aRows.Push(oRow)
            }
            if ((sTop := fsRootOf(sFolder)) = "" || sFolder = sTop || fsParentPath(sFolder) = sFolder)
                break
            sFolder := fsParentPath(sFolder)
        }
    }
    if !aRows.Length
        return
    if !oLists.Count {
        oMainWin.Opt("+OwnDialogs")
        MsgBox(fsLoc("msgNoList"), fsLoc("dlgAddTitle"), "Iconi")
        return
    }
    if !(oList := foAskList(oLists, aRows.Length)) {
        fSetStatus(fsLoc("sbCanceled"))
        return
    }
    oStyle := foListStyle(oList.sPath), oLines := Map(), aPaths := []
    for oRow in oList.aRows
        aPaths.Push(oRow.sPath)
    if !(iSource := oStyle.sAlgorithm = "MD5" ? fiAskHashSource(aPaths, "MD5") : 1) {
        fSetStatus(fsLoc("sbCanceled"))
        return
    }
    aErrors := [], aAdded := [], sBackup := "", sText := ""
    fSetBusy(true)
    try {
        fBeginWork(faToRead(aPaths, iSource))
        for oRow in faInOrder(oList.aRows) {
            sError := ""
            aDigests := faHashOf(oRow.sPath, [oStyle.sAlgorithm], iSource, &sError)
            if oApp.lCancel
                break
            if (IsObject(aDigests) && (sLine := fsStyledListLine(oList.sPath, oStyle, oRow.sPath, aDigests[1])) = "")
                sError := fsLoc("errSumName")
            if (sError != "") {
                aErrors.Push(fsShownPath(oRow.sPath) " — " sError)
                continue
            }
            oLines[oRow.iIndex] := sLine
            aAdded.Push({oRow: oRow, sHash: aDigests[1]})
        }
        lCanceled := oApp.lCancel
        for iIndex, sLine in oLines   ; written in the order of the list, not of the reads
            sText .= sLine "`n"
        if (!lCanceled && aAdded.Length) {
            if ((sError := fsEditSumFile(oList.sPath, [], sText, &sBackup)) != "")
                aErrors.Push(fsShownPath(oList.sPath) " — " sError), aAdded := []
            else {
                oFolders := Map(), oFolders.CaseSense := false
                for oItem in aAdded {
                    oRow := oItem.oRow
                    if (fsParentPath(oList.sPath) != oRow.sFolder)
                        oRow.aFarFiles.Push(oList.sPath)
                    fReadCloudState(oRow), oRow.lCloudSum := flFromCloud(oRow.sPath, iSource)
                    fRefreshSumRow(oRow, Map(StrLower(oList.sPath) "|" oItem.sHash, true), oFolders)
                }
                fRefreshRowsOf([oList.sPath], Map())
            }
        }
        fRefreshSumGrid()
    } finally {
        fSetBusy(false)
    }
    fSetStatus(lCanceled ? fsLoc("sbCanceled") : fsLoc("sbSumsAdded", aAdded.Length, fsShownPath(oList.sPath), aErrors.Length, fsShownPath(sBackup)))
    fShowErrors(aErrors, "errsSumAdd")
}

; Checksum files of a folder that are lists (read again): not the sidecar of a single file, not unreadable ones.
faListsIn(psFolder) {
    aLists := []
    for sSumPath in faFolderChecksumFiles(psFolder) {
        if oApp.oSumCache.Has(sSumPath)
            oApp.oSumCache.Delete(sSumPath)
        oParsed := foCachedChecksumFile(sSumPath), iOwn := 0, sOwnName := ""
        for oEntry in oParsed.aEntries
            if !oEntry.lOriginal
                iOwn++, sOwnName := oEntry.sName
        sSumName := fsFileName(sSumPath)
        if (iOwn > 1 || (iOwn = 1 && sOwnName != ""
                && fsFileName(StrReplace(sOwnName, "/", "\")) != SubStr(sSumName, 1, -StrLen(fsExtension(sSumName)) - 1)))
            aLists.Push(sSumPath)
    }
    return aLists
}

; Style for new lines of a list, taken from its last entry: {sAlgorithm, oEntry, sSlash, sPrefix, lAbsolute, lUpper}.
foListStyle(psListPath) {
    sExtensionAlgorithm := oExtensionAlgorithms[fsExtension(psListPath)]
    oStyle := {sAlgorithm: sExtensionAlgorithm, oEntry: "", sSlash: "", sPrefix: "", lAbsolute: false, lUpper: false}
    for oEntry in foCachedChecksumFile(psListPath).aEntries {
        if oEntry.lOriginal
            continue
        sFound := fsResolveAlgorithm(sExtensionAlgorithm, oEntry.sTag, StrLen(oEntry.sHash))
        if (sFound = "" && oStyle.oEntry)
            continue
        oStyle.oEntry := oEntry, oStyle.sAlgorithm := sFound != "" ? sFound : sExtensionAlgorithm
        oStyle.lAbsolute := flHasDrivePrefix(oEntry.sName) || SubStr(oEntry.sName, 1, 2) = "\\"
        oStyle.sPrefix := SubStr(oEntry.sName, 1, 2) = "./" || SubStr(oEntry.sName, 1, 2) = ".\" ? SubStr(oEntry.sName, 1, 2) : ""
        if InStr(oEntry.sName, "\")
            oStyle.sSlash := "\"
        else if (InStr(oEntry.sName, "/"))
            oStyle.sSlash := "/"
        if !(StrUpper(oEntry.sHash) == StrLower(oEntry.sHash))   ; it has letters
            oStyle.lUpper := oEntry.sHash == StrUpper(oEntry.sHash)
    }
    if (oStyle.sSlash = "")
        oStyle.sSlash := "/"
    return oStyle
}

; Line of a file in the style of a list, or "" when the line would not be read back as the same name and hash.
fsStyledListLine(psListPath, poStyle, psFile, psHash) {
    sName := poStyle.lAbsolute ? psFile : poStyle.sPrefix SubStr(psFile, StrLen(RTrim(fsParentPath(psListPath), "\")) + 2)
    sName := StrReplace(sName, "\", poStyle.sSlash)
    oEntry := poStyle.oEntry.Clone()
    oEntry.sHash := poStyle.lUpper ? "A" : "a"   ; only its case is used
    sLine := fsListLine(oEntry, sName, psHash)
    oAgain := InStr(";#", SubStr(sLine, 1, 1)) ? "" : foParseChecksumLine(LTrim(sLine), Trim(sLine), SubStr(psListPath, -4) = ".sfv")
    return oAgain && oAgain.sName == sName && oAgain.sHash = psHash ? sLine : ""
}

; Asks which list receives the files. Returns the chosen item of poLists ({sPath, aRows}) or "".
;   poLists - Map(path -> {sPath, aRows: files below its folder}); piFiles - files checked without checksum.
foAskList(poLists, piFiles) {
    aItems := [], oResult := {xChosen: ""}
    for sPath, oItem in poLists {   ; the ones that take more files first, then the nearest to the files
        iPlace := 1
        while (iPlace <= aItems.Length && (aItems[iPlace].aRows.Length > oItem.aRows.Length
                || (aItems[iPlace].aRows.Length = oItem.aRows.Length && StrLen(fsParentPath(aItems[iPlace].sPath)) >= StrLen(fsParentPath(sPath)))))
            iPlace++
        aItems.InsertAt(iPlace, oItem)
    }
    oDialog := Gui("+Owner" oMainWin.Hwnd " -DPIScale -MinimizeBox", fsLoc("dlgAddTitle"))
    oDialog.SetFont("s9", "Segoe UI")
    oDialog.AddText("x12 y12 w760", fsLoc("dlgAddIntro", piFiles))
    oList := oDialog.AddListView("x12 y+10 w760 r10 Grid NoSort -Multi", [fsLoc("colSumFile"), "Hash", fsLoc("colListed"), fsLoc("colTakes")])
    for oItem in aItems
        oList.Add("", fsShownPath(oItem.sPath), oAlgorithms[foListStyle(oItem.sPath).sAlgorithm].sDisplay
            , fsFormatNumber(foCachedChecksumFile(oItem.sPath).aEntries.Length), fsLoc("takesOf", oItem.aRows.Length, piFiles))
    for iWidth in [430, 80, 100, 125]
        oList.ModifyCol(A_Index, iWidth)
    oOk := oDialog.AddButton("x546 y+12 w130 h26 Default", fsLoc("btnAddNow"))
    oCancel := oDialog.AddButton("x+6 yp w90 h26", fsLoc("btnCancel"))
    oOk.OnEvent("Click", fChoose)
    oList.OnEvent("DoubleClick", fChoose)
    oList.OnEvent("ItemSelect", (*) => oOk.Enabled := oList.GetNext(0) > 0)
    oList.Modify(1, "Select Focus")
    oCancel.OnEvent("Click", (*) => oDialog.Destroy())
    oDialog.OnEvent("Close", (*) => oDialog.Destroy())
    oDialog.OnEvent("Escape", (*) => oDialog.Destroy())
    hDialog := oDialog.Hwnd
    oMainWin.Opt("+Disabled")
    CUiScale.fShow(oDialog)
    WinWaitClose("ahk_id " hDialog)
    oMainWin.Opt("-Disabled")
    WinActivate("ahk_id " oMainWin.Hwnd)
    return oResult.xChosen

    fChoose(*) {
        if !(iItem := oList.GetNext(0))
            return
        oResult.xChosen := aItems[iItem]
        oDialog.Destroy()
    }
}

; True when nothing exists at a path: Windows says "not found" and its drive or share answers (an unplugged
; drive or a folder without permission is not a missing file).
flSurelyMissing(psPath) {
    if (DllCall("GetFileAttributesW", "Str", fsLongPath(psPath), "UInt") != 0xFFFFFFFF)
        return false
    if (A_LastError != 2 && A_LastError != 3)   ; ERROR_FILE_NOT_FOUND, ERROR_PATH_NOT_FOUND
        return false
    SplitPath(psPath, , , , , &sDrive)
    return sDrive = "" || DllCall("GetFileAttributesW", "Str", sDrive "\", "UInt") != 0xFFFFFFFF
}

; Applies confirmed changes, one checksum file at a time, and refreshes the rows.
;   paChanges - [{oRow, oSum, sNewHash ("" = remove the line), lDone}]; paErrors - receives the problems;
;   piDone - output: lines changed; paBackups - receives the names of the backups made.
fWriteSumChanges(paChanges, paErrors, &piDone, paBackups) {
    oByFile := Map(), oByFile.CaseSense := false
    for oChange in paChanges {
        if !oByFile.Has(oChange.oSum.sPath)
            oByFile[oChange.oSum.sPath] := []
        oByFile[oChange.oSum.sPath].Push(oChange)
    }
    aWritten := []
    for sSumPath, aFileChanges in oByFile {
        sBackup := "", iTick := A_TickCount
        sError := fsEditSumFile(sSumPath, aFileChanges, "", &sBackup)
        fiDebugStep("checksum file written: " sSumPath " | " aFileChanges.Length " change(s) | backup " sBackup (sError = "" ? "" : " | " sError), iTick)
        if (sError != "")
            paErrors.Push(fsShownPath(sSumPath) " — " sError)
        if (sBackup != "")
            paBackups.Push(fsShownPath(sBackup)), aWritten.Push(sSumPath)
    }
    oGood := Map()   ; row index -> hashes just written: they match the file
    for oChange in paChanges {
        piDone += oChange.lDone
        if (!oChange.lDone || oChange.sNewHash = "")
            continue
        if !oGood.Has(oChange.oRow.iIndex)
            oGood[oChange.oRow.iIndex] := Map()
        oGood[oChange.oRow.iIndex][StrLower(oChange.oSum.sPath) "|" oChange.sNewHash] := true
    }
    fRefreshRowsOf(aWritten, oGood)
}

; Reads again the hashes of every row that names one of the checksum files just written.
;   paSumPaths - checksum files; poGood - Map(row index -> Map("path in lowercase|hash" -> true)): known matches.
fRefreshRowsOf(paSumPaths, poGood) {
    oWritten := Map(), oWritten.CaseSense := false
    for sSumPath in paSumPaths
        oWritten[sSumPath] := true
    iTick := A_TickCount, oFolders := Map(), oFolders.CaseSense := false, iRefreshed := 0
    for iIndex, oRow in oApp.aRows {
        if !(iIndex & 63)
            fShowProgress(fsLoc("sbRefreshing", iIndex, oApp.aRows.Length))
        if oRow.lRemoved
            continue
        for oSum in oRow.aSums
            if oWritten.Has(oSum.sPath) {
                fRefreshSumRow(oRow, poGood.Get(oRow.iIndex, Map()), oFolders), iRefreshed++
                break
            }
    }
    fiDebugStep("rows of the checksum files written: " iRefreshed, iTick)
}

; Finds the hashes of a row again (unchanged ones keep their result). A file that no checksum file names any more
; leaves the list when a scan would not show it: a missing one, a link that is not followed, or any file while "List
; files without checksum" is off.
;   poGood - see fRefreshRowsOf; poFolders - Map(folder -> its checksum files), filled here: each folder is listed once.
fRefreshSumRow(poRow, poGood, poFolders) {
    sOldTexts := fsSumState(poRow) fsSumsText(poRow)
    for oSum in poRow.aSums
        sOldTexts .= "|" oSum.sPath
    if !poFolders.Has(poRow.sFolder)
        poFolders[poRow.sFolder] := faFolderChecksumFiles(poRow.sFolder)
    poRow.aChecksumFiles := poFolders[poRow.sFolder]
    fFindSums(poRow)
    for oSum in poRow.aSums
        if poGood.Has(StrLower(oSum.sPath) "|" oSum.sHash)
            oSum.sCheck := "ok"
    if (!faUpdatableSums(poRow).Length && (poRow.lMissing || (!poRow.aSums.Length && (poRow.sLinkState != "" || !oUi.chkListNoSums.Value)))) {
        poRow.lRemoved := true, poRow.sDuplicateOf := ""
        if (iGridRow := fiGridRowOf(poRow))
            oUi.lv.Delete(iGridRow)
        return
    }
    sNewTexts := fsSumState(poRow) fsSumsText(poRow)
    for oSum in poRow.aSums
        sNewTexts .= "|" oSum.sPath
    if (poGood.Count || sNewTexts != sOldTexts)
        fUpdateGridRow(poRow)
}

; Grid after hashes changed: rows that a display filter now hides leave it.
fRefreshSumGrid() {
    iTick := A_TickCount
    if ((oUi.chkHideOk.Value || !oUi.chkListMissing.Value) && !flPruneGrid())
        fRebuildGrid()
    else {
        fComputeStripes()
        fApplyColumnLayout()
        fApplyGrouping()
    }
    fiDebugStep("grid arranged: " oUi.lv.GetCount() " line(s)", iTick)
}

; Deletes the grid lines of rows that a display filter now hides; the others stay, in their order. Much faster than
; filling a long grid again. Returns false, with nothing changed, when that is needed: a row must come back, or too many leave.
flPruneGrid() {
    fHoldSorting(true)
    try
        return flPruneLines()
    finally
        fHoldSorting(false)
}

; Does the work of flPruneGrid, the only one that calls it.
flPruneLines() {
    oInGrid := Map(), aGone := []
    Loop oUi.lv.GetCount() {
        oRow := foRowAt(A_Index), oInGrid[oRow.iIndex] := true, oRow.iGridRow := A_Index
        if (oRow.lRemoved || flRowHidden(oRow))
            aGone.Push(A_Index)
    }
    if (aGone.Length > 1000)
        return false
    for oRow in oApp.aRows
        if (!oRow.lRemoved && !oInGrid.Has(oRow.iIndex) && !flRowHidden(oRow))
            return false
    while aGone.Length
        oUi.lv.Delete(aGone.Pop())
    return true
}

; Key that finds the line of an entry again in its checksum file.
fsEntryKey(poEntry) => poEntry.sStyle "|" poEntry.sTag "|" poEntry.sHash "|" poEntry.sName

; Edits a checksum file: replaces hashes (only their hex digits, in the same case), removes lines and adds lines
; at the end. The other bytes, the encoding and the line ends stay. The old file is renamed to the backup name,
; with its dates. The new one keeps the creation date; its modified date is now, because a list has the same
; size with other hashes and sync tools compare size and date (a sidecar takes the dates of its file instead).
; When no entry is left, only the backup stays. Returns "" or an error message.
;   psSumPath - checksum file; paChanges - see fWriteSumChanges (lDone set for the ones written);
;   psAdded - new lines, each ended by "`n"; psBackup - output: path of the backup ("" = nothing changed).
fsEditSumFile(psSumPath, paChanges, psAdded, &psBackup) {
    psBackup := "", sError := "", sEncoding := ""
    oInfo := foQueryFile(psSumPath)
    sText := fsReadExactText(psSumPath, &sEncoding, &sError)
    if (sError != "")
        return sError
    lSfvFirst := SubStr(psSumPath, -4) = ".sfv"
    oWanted := Map(), oFound := Map()   ; keys are compared with case
    for oChange in paChanges
        oWanted[fsEntryKey(oChange.oSum.oEntry)] := oChange.sNewHash
    aLines := []
    for sLine in StrSplit(sText, "`n") {
        sContent := Trim(sLine, "`r"), sTrimmed := Trim(sContent)
        oEntry := oWanted.Count && sTrimmed != "" && !InStr(";#", SubStr(sTrimmed, 1, 1)) ? foParseChecksumLine(LTrim(sContent), sTrimmed, lSfvFirst) : ""
        if !(oEntry && oWanted.Has(sKey := fsEntryKey(oEntry))) {
            aLines.Push(sLine)
            continue
        }
        oFound[sKey] := true
        if ((sNewHash := oWanted[sKey]) = "")   ; the line goes away
            continue
        ; the hash ends the line in the SFV and BSD styles (a name may hold the same digits) and starts it in the others
        iPosition := InStr(sLine, oEntry.sHash, true, oEntry.sStyle = "sfv" || oEntry.sStyle = "bsd" ? -1 : 1)
        lUpper := oEntry.sHash == StrUpper(oEntry.sHash) && !(oEntry.sHash == StrLower(oEntry.sHash))
        aLines.Push(SubStr(sLine, 1, iPosition - 1) (lUpper ? StrUpper(sNewHash) : sNewHash) SubStr(sLine, iPosition + StrLen(oEntry.sHash)))
    }
    sProblem := oFound.Count < oWanted.Count ? fsLoc("errSumChanged") : ""
    if (!oFound.Count && psAdded = "")
        return sProblem
    sNewText := fsJoinArray(aLines, "`n")
    if (psAdded != "") {
        sNewline := InStr(sText, "`r`n") || !InStr(sText, "`n") ? "`r`n" : "`n"
        if (sNewText != "" && SubStr(sNewText, -1) != "`n")
            sNewText .= sNewline
        sNewText .= StrReplace(psAdded, "`n", sNewline)
    }
    if !flSameWhenEncoded(sNewText, sEncoding)
        return fsLoc("errSumEncoding")
    ; does any entry stay? (lines that are not understood count too: they are not ours to drop)
    oParsed := foParseChecksumText(sNewText, lSfvFirst), lKeep := oParsed.iInvalid > 0
    for oEntry in oParsed.aEntries
        lKeep := lKeep || !oEntry.lOriginal
    sTempPath := psSumPath ".~" DllCall("GetCurrentProcessId")
    if (lKeep && (sError := fsWriteNewTextFile(fsLongPath(sTempPath), sNewText, sEncoding)) != "")
        return sError
    ; no flags: a backup is never replaced
    sBackupPath := fsBackupSumPath(psSumPath, oInfo.tModifiedFiletime)
    if !DllCall("MoveFileExW", "Str", fsLongPath(psSumPath), "Str", fsLongPath(sBackupPath), "UInt", 0) {
        sError := OSError(A_LastError).Message
        if lKeep
            DllCall("DeleteFileW", "Str", fsLongPath(sTempPath))
        return sError
    }
    if (lKeep && !DllCall("MoveFileExW", "Str", fsLongPath(sTempPath), "Str", fsLongPath(psSumPath), "UInt", 0)) {
        sError := OSError(A_LastError).Message
        DllCall("MoveFileExW", "Str", fsLongPath(sBackupPath), "Str", fsLongPath(psSumPath), "UInt", 0)   ; the old one comes back
        DllCall("DeleteFileW", "Str", fsLongPath(sTempPath))
        return sError
    }
    psBackup := sBackupPath
    for oChange in paChanges
        oChange.lDone := oFound.Has(fsEntryKey(oChange.oSum.oEntry))
    if lKeep {
        tCreated := oInfo.tCreatedFiletime, tModified := 0   ; 0 = left as it is (now)
        if (paChanges.Length && paChanges[1].oSum.lSingle && paChanges[1].sNewHash != "") {
            oFileInfo := foQueryFile(paChanges[1].oRow.sPath)
            tCreated := oFileInfo.tCreatedFiletime, tModified := oFileInfo.tModifiedFiletime
        }
        fsSetTimes(psSumPath, tCreated, tModified)
    }
    if oApp.oSumCache.Has(psSumPath)
        oApp.oSumCache.Delete(psSumPath)
    return sProblem
}

; Tells whether a text can be written in an encoding without losing characters (names in an ANSI list).
flSameWhenEncoded(psText, psEncoding) => psEncoding != "CP0" || StrGet(oData := foEncodeText(psText, "CP0"), oData.Size, "CP0") == psText

; Reads a checksum file to be written back: its text and the encoding that gives the same bytes again. When
; nothing does (e.g. mixed encodings), the file is refused, so no other line can be damaged.
;   psPath - full path; psEncoding - output: "UTF-16", "UTF-8" (both with BOM), "UTF-8-RAW" or "CP0";
;   psError - output: error message ("" on success).
fsReadExactText(psPath, &psEncoding, &psError) {
    sText := fsReadTextFile(fsLongPath(psPath), &psError)
    if (psError != "")
        return ""
    try
        oBytes := FileRead(fsLongPath(psPath), "RAW")
    catch as oError {
        psError := oError.Message
        return ""
    }
    for sEncoding in ["UTF-8-RAW", "UTF-8", "UTF-16", "CP0"] {
        oAgain := foEncodeText(sText, sEncoding)
        if (oAgain.Size = oBytes.Size && (!oBytes.Size || DllCall("ntdll\RtlCompareMemory", "Ptr", oAgain, "Ptr", oBytes, "UPtr", oBytes.Size, "UPtr") = oBytes.Size)) {
            psEncoding := sEncoding
            return sText
        }
    }
    psError := fsLoc("errSumEncoding")
    return ""
}

; Bytes of a text in an encoding of fsReadExactText, with its BOM and no ending zero.
foEncodeText(psText, psEncoding) {
    if (psEncoding = "UTF-8" || psEncoding = "UTF-16")
        psText := Chr(0xFEFF) psText
    sTarget := psEncoding = "UTF-8-RAW" ? "UTF-8" : psEncoding
    iZeroBytes := sTarget = "UTF-16" ? 2 : 1
    oData := Buffer(StrPut(psText, sTarget))
    StrPut(psText, oData, sTarget)
    oData.Size -= iZeroBytes
    return oData
}

; Free name for the backup of a checksum file, with the local date and time of its last change (Rafael,
; 2026-12-25): list.sha256.20261225-143012, then -2, -3… The extension is no longer one of a checksum file.
;   ptModified - modified date of the checksum file (FILETIME).
fsBackupSumPath(psSumPath, ptModified) {
    sStamped := psSumPath "." StrReplace(StrReplace(StrReplace(fsFileTimeToText(ptModified, false), "-"), ":"), " ", "-"), sCandidate := sStamped
    while (DllCall("GetFileAttributesW", "Str", fsLongPath(sCandidate), "UInt") != 0xFFFFFFFF)
        sCandidate := sStamped "-" (A_Index + 1)
    return sCandidate
}

; Tells whether a file is a backup made by fsBackupSumPath ("List files without checksum" leaves it out).
flIsSumBackup(psPath) {
    sStamp := fsExtension(fsFileName(psPath))
    if !RegExMatch(sStamp, "^\d{8}-\d{6}(-\d+)?$")
        return false
    return oExtensionAlgorithms.Has(fsExtension(SubStr(psPath, 1, -StrLen(sStamp) - 1)))
}

; Shows the lines about to change, each with a check box, and returns the changes confirmed ([] = canceled).
;   paChanges - changes (fWriteSumChanges); paItems - the cells of each one; psButton - text of the action
;   button; paHeaders, paWidths - columns.
faConfirmSumLines(paChanges, paItems, psTitle, psIntro, psButton, paHeaders, paWidths) {
    aChosen := []
    oDialog := Gui("+Owner" oMainWin.Hwnd " -DPIScale -MinimizeBox", psTitle)
    oDialog.SetFont("s9", "Segoe UI")
    oDialog.AddText("x12 y12 w1070", psIntro)
    oList := oDialog.AddListView("x12 y+10 w1070 r14 Checked Grid NoSort", paHeaders)
    for aCells in paItems
        oList.Add("Check", aCells*)
    for iWidth in paWidths
        oList.ModifyCol(A_Index, iWidth)
    oOk := oDialog.AddButton("x876 y+12 w110 h26", psButton)
    oCancel := oDialog.AddButton("x+6 yp w90 h26 Default", fsLoc("btnCancel"))
    oOk.OnEvent("Click", fChoose)
    oCancel.OnEvent("Click", (*) => oDialog.Destroy())
    oDialog.OnEvent("Close", (*) => oDialog.Destroy())
    oDialog.OnEvent("Escape", (*) => oDialog.Destroy())
    oList.OnEvent("ItemCheck", (*) => oOk.Enabled := oList.GetNext(0, "Checked") > 0)
    hDialog := oDialog.Hwnd
    oMainWin.Opt("+Disabled")
    CUiScale.fShow(oDialog)
    oCancel.Focus()
    WinWaitClose("ahk_id " hDialog)
    oMainWin.Opt("-Disabled")
    WinActivate("ahk_id " oMainWin.Hwnd)
    return aChosen

    fChoose(*) {
        iItem := 0
        while (iItem := oList.GetNext(iItem, "Checked"))
            aChosen.Push(paChanges[iItem])
        oDialog.Destroy()
    }
}

; Checksum files that name the file of a row, each one once.
faRowSumFiles(poRow) {
    aPaths := [], oSeen := Map(), oSeen.CaseSense := false
    for oSum in poRow.aSums
        if !oSeen.Has(oSum.sPath)
            oSeen[oSum.sPath] := true, aPaths.Push(oSum.sPath)
    return aPaths
}

; "Date checksum file…" button: menu with the two actions.
fShowDateMenu(*) {
    if oApp.lBusy
        return
    aChecked := faCheckedIndexes(), oMenu := Menu()
    oMenu.Add(fsLoc("menuDateFile"), fDoSetSumDate)
    if !(aChecked.Length = 1 && !oApp.aRows[aChecked[1]].lMissing && oApp.aRows[aChecked[1]].aSums.Length)
        oMenu.Disable(fsLoc("menuDateFile"))
    oMenu.Add(fsLoc("menuDateNewest"), fDoDateLists)
    oMenu.Show()
}

; "Newest date among the files of each list…" (Rafael, 2026-12-25): shows the dates each list would get and the
; files that do not count, then sets them.
fDoDateLists(*) {
    aLists := [], oSeen := Map(), oSeen.CaseSense := false
    oChecked := Map(), oChecked.CaseSense := false
    for iIndex in faCheckedIndexes()
        for oSum in oApp.aRows[iIndex].aSums
            oChecked[oSum.sPath] := true
    fSetBusy(true)
    try {
        for oRow in oApp.aRows {
            if oRow.lRemoved
                continue
            for oSum in oRow.aSums {
                if oSeen.Has(oSum.sPath)
                    continue
                oSeen[oSum.sPath] := true
                if (!flIsSidecarOfOne(oSum.sPath) && (oDates := foListDates(oSum.sPath)))
                    aLists.Push(oDates)
                if oApp.lCancel
                    break 2
            }
        }
        lCanceled := oApp.lCancel
    } finally
        fSetBusy(false)
    aChosen := lCanceled || !aLists.Length ? "" : faAskListDates(aLists, oChecked)
    if !aChosen {
        fSetStatus(fsLoc(lCanceled || aLists.Length ? "sbCanceled" : "sbNoListToDate"))
        return
    }
    iDone := 0, aErrors := []
    for oDates in aChosen {
        if ((sError := fsSetTimes(oDates.sPath, oDates.tCreated, oDates.tModified)) = "")
            iDone++
        else
            aErrors.Push(fsShownPath(oDates.sPath) " — " sError)
    }
    fSetStatus(fsLoc("sbListsDated", iDone, aErrors.Length))
    fShowErrors(aErrors, "errsSumDate")
}

; Tells whether a checksum file is the sidecar of one file, which the scan already dates.
flIsSidecarOfOne(psSumPath) {
    for sFile, aSums in foSumReferences(psSumPath)
        for oSum in aSums
            if oSum.lSingle
                return true
    return false
}

; Dates of a list by the files it names, with the rule of fMakeGroupedSidecars. Returns {sPath, iFound, tNow,
; tCreatedNow, tCreated, tModified (0 = no file found), aLeft: [{sName, sReason}]}, or "" when canceled. Not
; counted, and in aLeft: missing files, links that the options leave alone or that are broken, and files that the
; filters or the size range of the scan leave out. The missing original of a recompressed archive is normal, and so
; is the joined name of a split set: neither is reported.
;   psSumPath - full path of the list.
foListDates(psSumPath) {
    oInfo := foQueryFile(psSumPath), oReferences := foSumReferences(psSumPath), iInvalid := foCachedChecksumFile(psSumPath).iInvalid
    oResult := {sPath: psSumPath, iFound: 0, tNow: oInfo.tModifiedFiletime, tCreatedNow: oInfo.tCreatedFiletime, tCreated: -1, tModified: 0, aLeft: []}
    for sFile, aSums in oReferences {
        if !Mod(A_Index, 200) {
            fShowProgress(fsLoc("sbReadingDates", A_Index, oReferences.Count, fsShownPath(psSumPath)))
            Sleep(-1)   ; Cancel button
            if oApp.lCancel
                return ""
        }
        if (sFile = psSumPath)
            continue
        oFile := foQueryFile(sFile), sReason := fsLinkState(oFile, sFile)
        if (sReason != "")
            sReason := fsLoc("stSum_" sReason)
        else if !oFile.lExists {
            lOnlyOriginal := true
            for oSum in aSums
                lOnlyOriginal := lOnlyOriginal && oSum.oEntry.lOriginal
            if (lOnlyOriginal || foQueryFile(sFile ".001").lExists)
                continue
            sReason := fsLoc("stSum_missing")
        } else if !flSummedFileAllowed(sFile, psSumPath)
            sReason := fsLoc("leftFilter")
        else if !flScanSizeAllows(oFile.iSize)
            sReason := fsLoc("leftSize")
        if (sReason != "") {
            oResult.aLeft.Push({sName: fsShownPath(sFile), sReason: sReason})
            continue
        }
        oResult.iFound++
        oResult.tModified := Max(oResult.tModified, oFile.tModifiedFiletime)
        if (oResult.tCreated = -1)
            oResult.tCreated := oFile.tCreatedFiletime
        else if (oResult.tCreated // 10000000 != oFile.tCreatedFiletime // 10000000)
            oResult.tCreated := 0
    }
    if iInvalid
        oResult.aLeft.Push({sName: "", sReason: fsLoc("leftLines", iInvalid)})
    if (oResult.tCreated <= 0)
        oResult.tCreated := oResult.iFound ? ftFolderCreated(fsParentPath(psSumPath)) : 0
    return oResult
}

; Shows the dates that lists would get and the files left out of them. Returns the lists to date, or "" when
; canceled.
;   paLists - foListDates objects; poChecked - Map(path -> true): lists of the checked files, which come checked
;   (all of them when there is none).
faAskListDates(paLists, poChecked) {
    oResult := {xChosen: ""}, lAny := false
    for oDates in paLists
        lAny := lAny || poChecked.Has(oDates.sPath)
    oDialog := Gui("+Owner" oMainWin.Hwnd " -DPIScale -MinimizeBox", fsLoc("dlgDateTitle"))
    oDialog.SetFont("s9", "Segoe UI")
    oDialog.AddText("x12 y12 w960", fsLoc("dlgDateIntro"))
    oGrid := oDialog.AddListView("x12 y+10 w960 r8 Checked Grid NoSort", [fsLoc("colSumFile"), fsLoc("colDateFiles"), fsLoc("colDateLeft"), fsLoc("colDateNow"), fsLoc("colDateNew"), fsLoc("colDateCreated")])
    for oDates in paLists
        oGrid.Add(oDates.iFound && (!lAny || poChecked.Has(oDates.sPath)) ? "Check" : "", fsShownPath(oDates.sPath), fsFormatNumber(oDates.iFound)
            , oDates.aLeft.Length ? fsFormatNumber(oDates.aLeft.Length) : "", fsFileTimeToText(oDates.tNow, false)
            , fNewDate(oDates.tModified, oDates.tNow), fNewDate(oDates.tCreated, oDates.tCreatedNow))
    for iWidth in [300, 95, 65, 130, 172, 172]
        oGrid.ModifyCol(A_Index, iWidth)
    oLeftLabel := oDialog.AddText("x12 y+12 w960")
    oLeft := oDialog.AddListView("x12 y+6 w960 r9 Grid NoSort", [fsLoc("colSumFile"), fsLoc("colDateFile"), fsLoc("colDateReason")])
    for iWidth in [260, 390, 284]
        oLeft.ModifyCol(A_Index, iWidth)
    oOk := oDialog.AddButton("x696 y+12 w180 h26 Default", fsLoc("btnDateAnyway"))
    oCancel := oDialog.AddButton("x+6 yp w90 h26", fsLoc("btnCancel"))
    oOk.OnEvent("Click", fChoose)
    oGrid.OnEvent("ItemCheck", (*) => SetTimer(fShowLeft, -50))   ; once for several boxes
    oCancel.OnEvent("Click", fClose)
    oDialog.OnEvent("Close", fClose)
    oDialog.OnEvent("Escape", fClose)
    fShowLeft()
    hDialog := oDialog.Hwnd
    oMainWin.Opt("+Disabled")
    CUiScale.fShow(oDialog)
    WinWaitClose("ahk_id " hDialog)
    oMainWin.Opt("-Disabled")
    WinActivate("ahk_id " oMainWin.Hwnd)
    return oResult.xChosen

    fNewDate(ptNew, ptNow) => ptNew && ptNew // 10000000 = ptNow // 10000000 ? fsLoc("dateSame", fsFileTimeToText(ptNew, false)) : fsFileTimeToText(ptNew, false)

    fClose(*) {
        SetTimer(fShowLeft, 0)
        oDialog.Destroy()
    }

    faChecked() {   ; a list with no file found has no date to get
        aChecked := [], iItem := 0
        while (iItem := oGrid.GetNext(iItem, "Checked"))
            if paLists[iItem].iFound
                aChecked.Push(paLists[iItem])
        return aChecked
    }

    fShowLeft() {
        aChecked := faChecked(), iLeft := 0
        oLeft.Opt("-Redraw")
        oLeft.Delete()
        for oDates in aChecked
            for oFile in oDates.aLeft
                if (++iLeft <= 1000)
                    oLeft.Add("", fsShownPath(oDates.sPath), oFile.sName, oFile.sReason)
        if (iLeft > 1000)
            oLeft.Add("", "", fsLoc("andMore", iLeft - 1000))
        oLeft.Opt("+Redraw")
        oLeftLabel.SetFont(iLeft ? "cRed" : "cDefault")
        oLeftLabel.Text := iLeft ? fsLoc("lblLeftSome", fsFormatNumber(iLeft)) : fsLoc("lblLeftNone")
        oOk.Text := fsLoc(iLeft ? "btnDateAnyway" : "btnDateNow")
        oOk.Enabled := aChecked.Length > 0
    }

    fChoose(*) {
        aChecked := faChecked()
        if !aChecked.Length
            return
        oResult.xChosen := aChecked
        fClose()
    }
}

; "Date of the checked file": the one checked file is the date reference of the checksum files that name it.
fDoSetSumDate(*) {
    aChecked := faCheckedIndexes()
    if (aChecked.Length = 1)
        fSetSumDate(oApp.aRows[aChecked[1]], faRowSumFiles(oApp.aRows[aChecked[1]]))
}

; Gives checksum files the creation and modified dates of one file they name (Rafael, 2026-12-24). The scan
; does it alone for sidecars; for a list of several files the user chooses which one is the reference.
;   poRow - row of the reference file; paSumPaths - checksum files to date.
fSetSumDate(poRow, paSumPaths, *) {
    oInfo := foQueryFile(poRow.sPath)
    if !oInfo.lExists {
        fSetStatus(fsLoc("stSum_missing") ": " fsShownPath(poRow.sPath))
        return
    }
    aDone := [], aErrors := []
    for sSumPath in paSumPaths {
        sError := fsSetTimes(sSumPath, oInfo.tCreatedFiletime, oInfo.tModifiedFiletime)
        if (sError = "")
            aDone.Push(fsShownPath(sSumPath))
        else
            aErrors.Push(fsShownPath(sSumPath) " — " sError)
    }
    if aDone.Length
        fSetStatus(fsLoc("sbSumDated", fsShownPath(poRow.sPath), fsJoinArray(aDone, ", ")))
    fShowErrors(aErrors, "errsSumDate")
}

; Status bar counts of mode 5.
fsSumScanSummary() {
    oCounts := Map("ok", 0, "bad", 0, "err", 0, "todo", 0, "missing", 0, "broken", 0, "unfollowed", 0, "unfollowedBroken", 0, "outside", 0, "none", 0), iRows := 0
    for oRow in oApp.aRows
        if !oRow.lRemoved
            oCounts[fsSumState(oRow)]++, iRows++
    return fsLoc("sbSumScanDone", iRows, oCounts["ok"], oCounts["bad"], oCounts["err"] + oCounts["todo"], oCounts["missing"], oCounts["none"])
        . ((iBroken := oCounts["broken"] + oCounts["unfollowedBroken"]) ? fsLoc("sbSumBroken", iBroken) : "")
        . (oCounts["unfollowed"] ? fsLoc("sbSumUnfollowed", oCounts["unfollowed"]) : "")
        . (oCounts["outside"] ? fsLoc("sbSumOutside", oCounts["outside"]) : "")
        . ((iCloud := fiCountRows("lCloudSum")) ? fsLoc("sbCloudSums", iCloud) : "")
}

; For a row checked with the MD5 of the cloud: that is the hash that differs (not one of a file that was read).
flCloudMd5Differs(poRow) {
    for oSum in poRow.aSums
        if (oSum.sAlgorithm = "MD5" && oSum.sCheck = "bad")
            return true
    return false
}

; Grid texts of a row of mode 5 (same columns as faRowFields; the archive columns stay empty).
faAnyFileRowFields(poRow) {
    sState := fsSumState(poRow)
    sStatus := poRow.sJob != "" ? fsNoteText(poRow.sJob) : poRow.sError != "" ? fsNoteText(IsObject(poRow.sError) ? poRow.sError : [poRow.sError])
        : poRow.sRepackedAs != "" && sState != "bad" ? fsLoc("stRepacked", fsShownPath(poRow.sRepackedAs))
        : fsLoc("stSum_" sState (poRow.lCloudSum && (sState = "ok" || sState = "todo" || (sState = "bad" && flCloudMd5Differs(poRow))) ? "Cloud" : ""))
    aSumPaths := [], oSeen := Map(), oSeen.CaseSense := false
    for oSum in poRow.aSums
        if !oSeen.Has(oSum.sPath)
            oSeen[oSum.sPath] := true, aSumPaths.Push(fsShownPath(oSum.sPath))
    return [sStatus, fsRelativeToRoot(poRow.sPath), poRow.sType, poRow.lMissing || poRow.sLinkState != "" ? "" : fsFormatBytes(poRow.iSize), "", "", "", "", "", "", ""
        , poRow.lMissing ? "" : fsFileTimeToText(poRow.tModified, false), "", "", fsSumsText(poRow), "", ""
        , poRow.iLinks > 1 ? poRow.iLinks : ""
        , poRow.sDuplicateOf = "" ? "" : poRow.lDuplicateSameFile ? fsLoc("dupSameFile", poRow.sDuplicateOf) : poRow.sDuplicateOf
        , "", fsJoinArray(aSumPaths, " · "), "", "", "", poRow.sCloudMd5, poRow.sPlace = "" ? "" : fsLoc(poRow.sPlace), fsRootText(poRow), "", fsSymlinkText(poRow)
        , poRow.iIndex, poRow.iSize, -1, -1, "", ""]
}

; Mode 5: checksum file that lists another hash of the same algorithm for the file of a row ("" = none), so a
; new sidecar never hides a file that changed.
;   psHash - hash just computed (lowercase hex).
fsSumContradicting(poRow, psAlgorithm, psHash) {
    if (oApp.iMode = iAnyFileMode)
        for oSum in poRow.aSums
            if (oSum.sAlgorithm = psAlgorithm && StrLen(oSum.sHash) = StrLen(psHash) && oSum.sHash != psHash)
                return oSum.sPath
    return ""
}

; Mode 5, after making grouped sidecars: the new list of another folder also names the file of the row.
fAddGroupedSums(poRow, paFiles, piGrouping, psAlgorithm) {
    for oGroup in foSidecarGroups(paFiles, piGrouping) {
        sSumPath := fsSidecarPathOf(oGroup.sFolder, oAlgorithms[psAlgorithm].sExtension)
        lKnown := fsParentPath(sSumPath) = poRow.sFolder || !flIsInFolder(poRow.sFolder, oGroup.sFolder) || !foQueryFile(sSumPath).lExists
        for sFarFile in poRow.aFarFiles
            lKnown := lKnown || sFarFile = sSumPath
        if !lKnown
            poRow.aFarFiles.Push(sSumPath)
    }
}

; Mode 5, after a rename: writes the new name in the checksum files of other folders that name the file.
;   paNotes - output: problems.
fRenameInFarSums(poRow, psOldName, psNewName, paNotes) {
    for sSumPath in poRow.aFarFiles
        for oSum in foSumReferences(sSumPath).Get(poRow.sPath, []) {
            sListed := oSum.oEntry.sName
            sNewListed := SubStr(sListed, 1, StrLen(sListed) - StrLen(psOldName)) psNewName
            if ((sError := fsReplaceListLine(sSumPath, fsSumEntryName(sListed), sNewListed, "")) != "")
                paNotes.Push(fsFileName(sSumPath) ": " sError)
        }
}

fCopyText(psText, *) => A_Clipboard := psText

; ----------------------------------------------------------------------------- set date to newest item
; "Set date to newest item": every part of the checked archives (and their single sidecars) gets the
; newest item's date ("Include folders" decides whether folders count).
; Hard links share one set of dates; option "Hard links:": "all" dates every name, "skip" leaves the
; archive alone, "copy" first turns that name into an independent identical copy (as in TimestampSync).
; Modes 2-4 use the same routine: "newest" = metadata/document date, "signature" = signature date (also for
; the self-extracting archives of mode 1). Only
; the modified date changes.
;   psWhich - "newest" or "signature". The date offset is added to either.
fDoSetDate(psWhich) {
    aErrors := [], iDone := 0, iSkipped := 0, iSkippedLinks := 0
    sLinkMode := fsLinkMode()
    ; package metadata dates have no time zone: asked item by item (or once for the rest)
    sZoneAll := "", iZoneless := 0
    if (psWhich != "signature" && oApp.iMode != 1)
        for iIndex in faCheckedIndexes()
            iZoneless += oApp.aRows[iIndex].sMetaKind = "metaPackage" && ftNewest(oApp.aRows[iIndex]) > 0
    for iIndex in faCheckedIndexes() {
        oRow := oApp.aRows[iIndex]
        tNewest := psWhich = "signature" ? oRow.tSigned : ftNewest(oRow)
        if (tNewest && iZoneless && psWhich != "signature" && oRow.sMetaKind = "metaPackage") {
            iZoneless--
            oZone := foMetaZoneOptions(oRow, tNewest)
            sChoice := sZoneAll
            if (sChoice = "" || (sChoice = "zone" && !oZone.lZone)) {
                oAnswer := foAskMetaZone(oRow, tNewest, oZone, iZoneless)
                if (oAnswer.sChoice = "stop")
                    break
                sChoice := oAnswer.sChoice
                if oAnswer.lAll
                    sZoneAll := sChoice
            }
            if (sChoice = "skip") {
                iSkipped++
                continue
            }
            tNewest := sChoice = "utc" ? oZone.tUtc : sChoice = "zone" ? oZone.tZone : tNewest
        }
        tNewest := ftWithOffset(tNewest)
        if !tNewest {
            iSkipped++
            continue
        }
        fRefreshLinks(oRow)   ; live count: it may have changed since the scan
        if (oRow.iLinks > 1 && sLinkMode = "skip") {
            iSkippedLinks++
            continue
        }
        sOldId := oRow.sFileId
        lOk := true
        for sPart in oRow.aParts {
            sLongPart := fsLongPath(sPart)
            if (sLinkMode = "copy" && foLinkInfo(sPart).iLinks > 1) {
                sCopyResult := fsBreakHardlink(sLongPart)
                if (sCopyResult != "" && sCopyResult != "noowner" && sCopyResult != "nosecurity") {
                    aErrors.Push(fsShownPath(sPart) " — " sCopyResult), lOk := false
                    continue
                }
            }
            if ((sError := fsSetModifiedTime(sLongPart, tNewest)) != "")
                aErrors.Push(fsShownPath(sPart) " — " sError), lOk := false
        }
        for aSumList in [oRow.aSums, oRow.aPartSums]
            for oSum in aSumList
                if (oSum.lSingle && (sError := fsSetModifiedTime(fsLongPath(oSum.sPath), tNewest)) != "")
                    aErrors.Push(fsShownPath(oSum.sPath) " — " sError)
        if lOk
            oRow.tModified := tNewest, iDone++
        fRefreshLinks(oRow)
        fUpdateGridRow(oRow)
        ; other rows that are names of the same file: same date ("all") or fewer links ("copy")
        if (sOldId != "")
            for oOther in oApp.aRows
                if (oOther != oRow && oOther.sFileId = sOldId) {
                    if (lOk && sLinkMode = "all")
                        oOther.tModified := tNewest
                    fRefreshLinks(oOther)
                    fUpdateGridRow(oOther)
                }
    }
    if oUi.chkHideOk.Value   ; rows that became OK leave the list
        fRebuildGrid()
    else {
        fApplyColumnLayout()   ; the differences may be all gone
        fApplyGrouping()
    }
    fUpdateButtonStates()
    fSetStatus(fsLoc("sbDatesSet", iDone, aErrors.Length, iSkipped) (iSkippedLinks ? fsLoc("sbDatesLinks", iSkippedLinks) : "")
        (oApp.iDateOffset ? fsLoc("sbDatesOffset", fsFormatDelta(oApp.iDateOffset)) : ""))
    fShowErrors(aErrors, "errsSetDate")
}

; ----------------------------------------------------------------------------- recompress: run and jobs
; A run is a list of jobs, one per checked archive, driven by a 250 ms timer (fRunTick). Each job goes
; queued -> extract (7z x) -> prepare (names, checksums, dates; in the script) -> compress (7z a) ->
; test (7z t) -> finish (listing check, swap, sidecars, log) -> done / failed. Archives whose unpacked size
; is up to the "In parallel up to" value run several at a time; the others run alone, afterwards.

; "Recompress" button.
; Recompress with ISO images checked (they are never recompressed): asks whether to skip them or uncheck them.
; Returns true when the recompression goes on (the ISO images are then skipped by fStartRepack).
flResolveCheckedIso() {
    iIso := 0, iOthers := 0
    for iIndex in faCheckedIndexes()
        flNoRepack(oApp.aRows[iIndex]) ? iIso++ : iOthers++
    if !iIso
        return true
    if iOthers
        sAnswer := MsgBox(fsLoc("msgIsoRepack", iIso, iOthers), sAppName, "YesNoCancel Icon! Default3")
    else
        sAnswer := MsgBox(fsLoc("msgIsoOnly", iIso), sAppName, "OKCancel Icon! Default2") = "OK" ? "No" : "Cancel"
    if (sAnswer = "Yes")
        return true
    if (sAnswer = "No") {
        oApp.lBulkCheck := true
        Loop oUi.lv.GetCount()
            if flNoRepack(foRowAt(A_Index))
                oUi.lv.Modify(A_Index, "-Check")
        oApp.lBulkCheck := false
        fUpdateButtonStates()
    }
    return false
}

fStartRepack(*) {
    if (oApp.lBusy || IsObject(oApp.oRun))
        return
    oInnerRules := foParseFilterRules(oUi.edInnerRules.Value, false), sLists := ""
    for aLists in [oInnerRules.aListIn, oInnerRules.aListOut]
        for oList in aLists
            sLists .= (sLists = "" ? "" : "`n") oList.sItem
    if (sLists != "") {   ; "Inside archives" only takes filters written in the box (Rafael, 2026-12-26)
        oMainWin.Opt("+OwnDialogs")
        MsgBox(fsLoc("errInnerLists", sLists), sAppName, "Icon!")
        return
    }
    if !flConfirmFilters() {   ; "Inside archives" may have changed since the scan
        fSetStatus(fsLoc("sbConfirmCanceled"))
        return
    }
    sError := ""
    oOptions := foRepackOptions(&sError)
    if !IsObject(oOptions) {
        fSetStatus(sError)
        return
    }
    if !flResolveCheckedIso()
        return
    aJobs := [], oQueuedIds := Map()
    oTargets := Map()   ; identity of each real file checked (then of each link's target) -> path of its row
    for iIndex in faCheckedIndexes() {
        oRow := oApp.aRows[iIndex]
        if (!oRow.lListed || oRow.lPending || oRow.lOnlineOnly || flNoRepack(oRow) || foQueryFile(oRow.sPath).lLink)
            continue
        oInfo := foLinkInfo(oRow.sPath)
        if (oInfo.sId != "" && !(oInfo.iLinks > 1 && oOptions.sLinkMode = "skip"))
            oTargets[oInfo.sId] := oRow.sPath
    }
    for iIndex in faCheckedIndexes() {
        oRow := oApp.aRows[iIndex]
        if !(oRow.lListed && !oRow.lPending && !oRow.lOnlineOnly) || flNoRepack(oRow)   ; disc images, CAB: never recompressed
            continue
        fRefreshLinks(oRow)   ; live count
        if (oRow.iLinks > 1 && oOptions.sLinkMode = "skip") {
            oRow.sJob := ["stjSkippedLinks", oRow.iLinks]
            fUpdateGridRow(oRow)
            continue
        }
        ; "all links follow": names of one file are recompressed once (the others get re-linked)
        if (oOptions.sLinkMode = "all" && oRow.sFileId != "") {
            if oQueuedIds.Has(oRow.sFileId) {
                oRow.sJob := ["stjSameFile", fsShownPath(oQueuedIds[oRow.sFileId])]
                fUpdateGridRow(oRow)
                continue
            }
            oQueuedIds[oRow.sFileId] := oRow.sPath
        }
        ; a file symlink whose target, or another link to it, is also checked: recompressed once, the real file first
        if foQueryFile(oRow.sPath).lLink {
            sTargetId := foLinkTarget(oRow.sPath).sId
            if (sTargetId != "" && oTargets.Has(sTargetId)) {
                oRow.sJob := ["stjSameFile", fsShownPath(oTargets[sTargetId])]
                fUpdateGridRow(oRow)
                continue
            }
            if (sTargetId != "")
                oTargets[sTargetId] := oRow.sPath
        }
        aJobs.Push(foNewJob(oRow, oOptions))
    }
    if !aJobs.Length
        return
    ; self-extracting files become plain archives: ask once, recompress or skip them
    aSfxJobs := [], sExamples := ""
    for oJob in aJobs
        if (oJob.oRow.sKind = "sfx") {
            aSfxJobs.Push(oJob)
            if (aSfxJobs.Length <= 5)
                sExamples .= "`n• " fsShownPath(oJob.oRow.sPath)
        }
    if aSfxJobs.Length {
        oMainWin.Opt("+OwnDialogs")
        sAnswer := MsgBox(fsLoc("msgSfxRepack", aSfxJobs.Length, sExamples, StrUpper(oOptions.oProfile.sType)), sAppName, "YesNoCancel Icon! Default2")
        if (sAnswer = "Cancel" || (sAnswer = "No" && !(aJobs := faSkipJobs(aJobs, aSfxJobs)).Length))
            return
    }
    ; internal checksums the scan already found wrong: warn once, recompress (generated again) or skip them
    aIntBad := []
    for oJob in aJobs
        if (IsObject(oJob.oRow.sInternalCheck) && oJob.oRow.sInternalCheck[1] = "intBadCount")
            aIntBad.Push(oJob)
    if aIntBad.Length {
        sExamples := ""
        for oJob in aIntBad
            if (A_Index <= 5)
                sExamples .= "`n• " fsShownPath(oJob.oRow.sPath) " — " fsNoteText(oJob.oRow.sInternalCheck)
        oMainWin.Opt("+OwnDialogs")
        sAnswer := MsgBox(fsLoc("msgIntBad", aIntBad.Length, sExamples), sAppName, "YesNoCancel Icon! Default1")
        if (sAnswer = "Cancel")
            return
        if (sAnswer = "No" && !(aJobs := faSkipJobs(aJobs, aIntBad)).Length)
            return
    }
    ; "all links follow": old sidecars next to the other links would no longer match the new archive
    oOptions.lRemoveLinkSums := false
    if (oOptions.sLinkMode = "all") {
        aLinkSums := []
        for oJob in aJobs
            if (oJob.oRow.iLinks > 1)
                for sSidecar in faSidecarsOf(foLinkPlan(oJob.oRow).aPrimary)
                    aLinkSums.Push(sSidecar)
        if aLinkSums.Length {
            sExamples := ""
            for sSidecar in aLinkSums
                if (A_Index <= 5)
                    sExamples .= "`n• " sSidecar
            oMainWin.Opt("+OwnDialogs")
            sAnswer := MsgBox(fsLoc("msgLinkSums", aLinkSums.Length, sExamples), sAppName, "YesNoCancel Icon? Default1")
            if (sAnswer = "Cancel")
                return
            oOptions.lRemoveLinkSums := sAnswer = "Yes"
        }
    }
    fSaveSettings()
    fSortJobs(aJobs)
    oApp.oRun := {aJobs: aJobs, oOptions: oOptions, iDone: 0, iFailed: 0, oReserved: Map(), iReservedMemory: 0
        , iBytesBefore: 0, iBytesAfter: 0, aErrors: [], aWarnings: [], iCompressVariant: 0}
    fDebugVersions()
    for oJob in aJobs {
        oJob.oRow.sJob := ["stjQueued"]
        fUpdateGridRow(oJob.oRow)
    }
    fSetBusy(true)
    oUi.btnCancel.Enabled := true
    SetTimer(fRunTick, 250)
    fRunTick()
}

; Takes jobs out of a list before the run starts and unchecks their rows. Returns the remaining jobs.
faSkipJobs(paJobs, paSkipped) {
    oSkip := Map(), aKept := []
    for oJob in paSkipped
        oSkip[oJob.oRow.iIndex] := true
    for oJob in paJobs
        if !oSkip.Has(oJob.oRow.iIndex)
            aKept.Push(oJob)
    oApp.lBulkCheck := true
    Loop oUi.lv.GetCount()
        if oSkip.Has(Integer(oUi.lv.GetText(A_Index, iIndexColumn)))
            oUi.lv.Modify(A_Index, "-Check")
    oApp.lBulkCheck := false
    fUpdateButtonStates()
    return aKept
}

; Recompress options read from the window. Returns the options object, or "" with the reason in psError.
foRepackOptions(&psError) {
    psError := ""
    sNewPassword := oUi.rdoPwdNew.Value ? oUi.edNewPwd.Value : ""
    if InStr(sNewPassword, '"') {
        psError := fsLoc("errQuotePassword")
        return ""
    }
    oParallel := foParseSize(oUi.edParallel.Value), oMinSize := foParseSize(oUi.edMinSize.Value), oMaxSize := foParseSize(oUi.edMaxSize.Value)
    if !(oParallel.lOk && oMinSize.lOk && oMaxSize.lOk) {
        psError := fsLoc("errSizeField")
        return ""
    }
    iMinBytes := oMinSize.lEmpty ? 0 : oMinSize.iBytes, iMaxBytes := oMaxSize.lEmpty ? -1 : oMaxSize.iBytes
    if (iMaxBytes >= 0 && iMinBytes > iMaxBytes) {
        psError := fsLoc("errSizeRange")
        return ""
    }
    iJobs := Integer(oUi.ddlJobs.Text)
    oInnerRules := foParseFilterRules(oUi.edInnerRules.Value, false)
    iCores := EnvGet("NUMBER_OF_PROCESSORS")
    iCores := IsInteger(iCores) && iCores > 0 ? Integer(iCores) : 4
    return {sNewPassword: sNewPassword, oProfile: foOutputProfile()
        , lEncryptNames: oUi.rdoPwdNew.Value && oUi.chkEncryptNames.Value && foOutputProfile().sType = "7z"
        , lDateNewest: oUi.ddlDateMode.Value = 1, iDateOffset: oApp.iDateOffset, sOriginalAction: ["recycle", "move", "delete"][oUi.ddlOriginal.Value]
        , sLinkMode: fsLinkMode(), iTempMode: oUi.ddlTempMode.Value
        , iParallelBytes: oParallel.lEmpty ? 0 : oParallel.iBytes, iJobs: iJobs, iThreads: Max(1, iCores // iJobs)
        , lInternalSum: oUi.chkInternalSum.Value, lExternalSum: oUi.chkExternalSum.Value
        , sAlgorithm: aAlgorithmOrder[oUi.ddlAlgorithm.Value], lSizePacked: oUi.ddlSizeBase.Value = 2
        , iMinBytes: iMinBytes, iMaxBytes: iMaxBytes, lInclFolders: oUi.chkInclFolders.Value
        , oInnerRules: oInnerRules, lInnerRules: oInnerRules.aInclude.Length + oInnerRules.aExclude.Length > 0}
}

; Creates the job of one archive.
foNewJob(poRow, poOptions) {
    oApp.iNextJobId++
    lParallel := poOptions.iJobs > 1 && poRow.iUnpacked >= 0 && poRow.iUnpacked <= poOptions.iParallelBytes
    oJob := {iId: oApp.iNextJobId, oRow: poRow, sState: "queued", oProcess: "", sDir: "", sExtractDir: "", sLog: "", sProgress: ""
        , sTempArchive: "", lKeepTemp: false, lParallel: lParallel, iMemory: 0, oReserve: Map(), iComposed: 0
        , lNewInternal: false, tNewest: 0, sFinal: "", sIntWarning: ""
        , aCarried: [], aOriginals: ""   ; originals: read from the internal ___checksums file; all to write ("" = not read yet)
        , aInnerOut: [], oInnerOut: Map()}   ; items left out by the "Inside archives" rules (relative paths)
    if lParallel {   ; LZMA2 needs about 11 x dictionary per block of 2 threads; 7-Zip shrinks the dictionary to the data
        iDictionary := Min(poOptions.oProfile.iDict, Max(1024 ** 2, poRow.iUnpacked))
        oJob.iMemory := Max(1, poOptions.iThreads // 2) * iDictionary * 11 + 64 * 1024 ** 2
    }
    return oJob
}

; Scanned folder by scanned folder; in each one parallel jobs first, then the ones that run alone; smallest first in
; each part (unknown sizes last).
fSortJobs(paJobs) {
    flAfter(poJobA, poJobB) => (iPosA := fiRootPosition(poJobA.oRow.sRoot)) != (iPosB := fiRootPosition(poJobB.oRow.sRoot))
        ? iPosA > iPosB : fKey(poJobA) > fKey(poJobB)
    fKey(poJob) => (poJob.lParallel ? 0 : 1) * 2 ** 62 + (poJob.oRow.iUnpacked >= 0 ? poJob.oRow.iUnpacked : 2 ** 61)
    Loop paJobs.Length - 1 {
        iPos := A_Index + 1, oCurrent := paJobs[iPos]
        while (iPos > 1 && flAfter(paJobs[iPos - 1], oCurrent))
            paJobs[iPos] := paJobs[iPos - 1], iPos--
        paJobs[iPos] := oCurrent
    }
}

; Timer of the run: collects finished processes, moves jobs on, starts queued jobs, ends the run.
fRunTick() {
    oRun := oApp.oRun
    if !IsObject(oRun) {
        SetTimer(fRunTick, 0)
        return
    }
    if oApp.lInTick
        return
    oApp.lInTick := true
    try {
        if oApp.lCancel {
            fCancelRun()
            return
        }
        for oJob in oRun.aJobs {
            if (IsObject(oJob.oProcess) && !flProcessRunning(oJob.oProcess))
                fJobProcessDone(oJob)
            if oApp.lCancel {
                fCancelRun()
                return
            }
        }
        fStartQueuedJobs(oRun)
        iActive := 0, iQueued := 0
        for oJob in oRun.aJobs
            iActive += flJobActive(oJob), iQueued += oJob.sState = "queued"
        if (!iActive && !iQueued)
            fFinishRun()
        else
            fShowProgress(fsLoc("sbRepackProgress", oRun.iDone + oRun.iFailed, oRun.aJobs.Length, iActive) fsRunPhases(oRun)), fTaskbarRun(oRun)
    } finally {
        oApp.lInTick := false
    }
}

; Folder being recompressed: the one of the first job not finished (the jobs are in folder order).
fsRunFolder(poRun) {
    for oJob in poRun.aJobs
        if (oJob.sState != "done" && oJob.sState != "failed")
            return oJob.oRow.sRoot
    return ""
}

; Taskbar progress of a recompress run in the current folder, by unpacked bytes: of each archive, extraction counts 15 %, compression
; 75 % and the test 10 %.
fTaskbarRun(poRun) {
    fDone := 0, fTotal := 0, sRoot := fsRunFolder(poRun)
    for oJob in poRun.aJobs {
        if (oJob.oRow.sRoot != sRoot)
            continue
        fBytes := Max(oJob.oRow.iUnpacked, 0) + 65536, fTotal += fBytes
        if (oJob.sState = "done" || oJob.sState = "failed")
            fDone += fBytes
        else if IsObject(oJob.oProcess) {
            iPercent := foJobProgress(oJob).iPercent
            fDone += fBytes * (oJob.sState = "extract" ? 0.0015 * iPercent : oJob.sState = "compress" ? 0.15 + 0.0075 * iPercent
                : 0.9 + 0.001 * iPercent)
        }
    }
    CTaskbarProgress.fSet(oMainWin.Hwnd, Round(fDone), Round(fTotal))
}

; Extraction and compression progress of the running jobs, summed per step: " · Extracting: f/F · s/S…".
fsRunPhases(poRun) {
    sText := ""
    for sPhase in ["extract", "compress"] {
        iJobs := 0, iFilesDone := 0, iFilesTotal := 0, iBytesDone := 0, iBytesTotal := 0
        for oJob in poRun.aJobs {
            if (oJob.sState != sPhase || !IsObject(oJob.oProcess))
                continue
            oProgress := foJobProgress(oJob)
            iFiles := oJob.oRow.iFiles + (sPhase = "compress" && poRun.oOptions.lInternalSum)
            iBytes := Max(oJob.oRow.iUnpacked, 0)
            iJobs++
            iFilesTotal += iFiles, iFilesDone += Min(oProgress.iFiles, iFiles)
            iBytesTotal += iBytes, iBytesDone += oProgress.iPercent * iBytes // 100
        }
        if iJobs
            sText .= " · " fsLoc(sPhase = "extract" ? "sbPhaseExtract" : "sbPhaseCompress"
                , iFilesDone, iFilesTotal, fsFormatBytes(iBytesDone), fsFormatBytes(iBytesTotal))
    }
    return sText
}

; Progress of a job's running 7z.exe step, from the end of its progress file (-bsp2: "  45% 12 - name",
; redrawn with backspaces): {iPercent, iFiles}.
foJobProgress(poJob) {
    oResult := {iPercent: 0, iFiles: 0}
    if (poJob.sProgress = "")
        return oResult
    try {
        oFile := FileOpen(fsLongPath(poJob.sProgress), "r", "UTF-8-RAW")
        iLength := oFile.Length
        if (iLength > 1024)
            oFile.Pos := iLength - 1024
        sText := oFile.Read()
        oFile.Close()
    } catch
        return oResult
    aLines := StrSplit(StrReplace(StrReplace(sText, "`b", "`n"), "`r", "`n"), "`n")
    Loop aLines.Length {
        sLine := Trim(aLines[aLines.Length - A_Index + 1])
        iPos := InStr(sLine, "%")
        if (iPos < 2 || !IsInteger(SubStr(sLine, 1, iPos - 1)))
            continue
        oResult.iPercent := Min(Integer(SubStr(sLine, 1, iPos - 1)), 100)
        aParts := StrSplit(Trim(SubStr(sLine, iPos + 1)), " ")
        if (aParts.Length && IsInteger(aParts[1]))
            oResult.iFiles := Integer(aParts[1])
        break
    }
    return oResult
}

flJobActive(poJob) => poJob.sState != "queued" && poJob.sState != "done" && poJob.sState != "failed"

; Starts queued jobs in order while the job limit, memory and disk space allow it. The next scanned folder waits
; until every job of the current one ended.
fStartQueuedJobs(poRun) {
    if ((sRoot := fsRunFolder(poRun)) != "" && sRoot != oApp.sStageRoot)
        fEnterFolder(sRoot)
    iRunning := 0, lAloneRunning := false
    for oJob in poRun.aJobs
        if flJobActive(oJob)
            iRunning++, lAloneRunning := lAloneRunning || !oJob.lParallel
    for oJob in poRun.aJobs {
        if (oJob.sState != "queued")
            continue
        if (oJob.oRow.sRoot != sRoot)
            return
        if (lAloneRunning || iRunning >= (oJob.lParallel ? poRun.oOptions.iJobs : 1) || (!oJob.lParallel && iRunning))
            return
        xReason := fsResourcesMissing(oJob, poRun)
        if (xReason != "") {
            if iRunning
                return   ; waits for a running job to free memory or space
            if (xReason != "memory") {
                fJobFail(oJob, xReason)
                continue
            }
        }
        fJobStart(oJob)
        if flJobActive(oJob)
            iRunning++, lAloneRunning := !oJob.lParallel
    }
}

; Folder whose free space a job's temporary files use (the host drive of a virtual disk).
fsJobSpaceFolder(poJob) {
    switch oApp.oRun.oOptions.iTempMode {
        case 2: return poJob.oRow.sFolder
        case 4: return flHasDrivePrefix(poJob.oRow.sFolder) ? SubStr(poJob.oRow.sFolder, 1, 2) "\" : A_Temp
        default: return A_Temp
    }
}

; Checks memory and disk space for a job (minus what running jobs reserved). Returns "" when it may start,
; "memory", or an error note when the space is missing.
fsResourcesMissing(poJob, poRun) {
    oRow := poJob.oRow
    iTemp := (oRow.iUnpacked >= 0 ? oRow.iUnpacked : oRow.iSize * 4) + 64 * 1024 ** 2
    oProfile := poRun.oOptions.oProfile   ; only 7z Ultra is expected not to outgrow the original
    iDest := (oProfile.sType = "7z" && oProfile.iLevel = 9 ? oRow.iSize : Max(oRow.iSize, iTemp)) + 64 * 1024 ** 2
    sTempVolume := fsVolumeRoot(fsJobSpaceFolder(poJob)), sDestVolume := fsVolumeRoot(oRow.sFolder)
    oNeed := Map()
    oNeed[sTempVolume] := iTemp
    oNeed[sDestVolume] := oNeed.Get(sDestVolume, 0) + iDest
    for sVolume, iBytes in oNeed {
        iFree := fiFreeBytes(sVolume)
        if (iFree >= 0 && iFree - poRun.oReserved.Get(sVolume, 0) < iBytes)
            return ["errNoSpace", fsFormatBytes(iBytes) " (" sVolume ")"]
    }
    if (poJob.iMemory && fiAvailableMemory() - poRun.iReservedMemory < poJob.iMemory)
        return "memory"
    poJob.oReserve := oNeed
    return ""
}

; Reserves or releases a job's memory and space in the run.
fJobReserve(poJob, piSign) {
    oRun := oApp.oRun
    for sVolume, iBytes in poJob.oReserve
        oRun.oReserved[sVolume] := oRun.oReserved.Get(sVolume, 0) + piSign * iBytes
    oRun.iReservedMemory += piSign * poJob.iMemory
    if (piSign < 0)
        poJob.oReserve := Map(), poJob.iMemory := 0
}

; Starts a job: temporary folder (virtual disk when chosen) and extraction.
fJobStart(poJob) {
    oRow := poJob.oRow
    if InStr(oRow.sPassword, '"') {
        fJobFail(poJob, ["errQuotePassword"])
        return
    }
    sError := ""
    iMode := oApp.oRun.oOptions.iTempMode
    if (iMode >= 3) {
        sBase := CVhd.fsMount(iMode = 3 ? A_Temp "\" sAppName "-vhd" : RTrim(fsJobSpaceFolder(poJob), "\") "\" sAppName "-vhd", &sError)
        if (sBase = "") {
            fJobFail(poJob, sError)
            return
        }
        poJob.sDir := sBase "\j" poJob.iId
    } else if (iMode = 2)
        poJob.sDir := oRow.sFolder "\~" sAppName "-" DllCall("GetCurrentProcessId") "-" poJob.iId
    else
        poJob.sDir := A_Temp "\" sAppName "-" DllCall("GetCurrentProcessId") "\j" poJob.iId
    poJob.sExtractDir := poJob.sDir "\x"
    poJob.sLog := poJob.sDir "\7z.log"
    if ((sError := fsCreateFolder(poJob.sExtractDir)) != "") {
        fJobFail(poJob, ["errTempFolder", sError])
        return
    }
    if (iMode = 2)
        DllCall("SetFileAttributesW", "Str", fsLongPath(poJob.sDir), "UInt", 0x2)   ; hidden
    fJobReserve(poJob, 1)
    aArguments := ["x", "-y", "-o" fs7zPath(poJob.sExtractDir)]
    if (oRow.sPassword != "")
        aArguments.Push("-p" oRow.sPassword)
    if (oRow.sKind = "sfx")
        aArguments.Push(fsSfxSwitch(oRow))
    aArguments.Push("--", fs7zPath(oRow.sPath))
    fJobRun(poJob, "extract", aArguments)
}

; Starts 7z.exe for a job step.
fJobRun(poJob, psState, paArguments) {
    ; Errors to stdout (the log, read when the step ends), progress to stderr (its own file, read each tick).
    sCommand := fsQuote7z(C7z.sExePath) " -sccUTF-8 -bse1 -bsp2"
    for sArgument in paArguments
        sCommand .= " " fsQuote7z(sArgument)
    fDebug("JOB " poJob.iId " " psState ": " fsMaskPasswords(sCommand))
    poJob.sProgress := poJob.sDir "\7z-progress.log"
    poJob.oProcess := foStartProcess(sCommand, "", poJob.sLog, 0x4000, poJob.sProgress)   ; BELOW_NORMAL_PRIORITY_CLASS
    if !poJob.oProcess.hProcess {
        sError := poJob.oProcess.sError
        poJob.oProcess := ""
        fJobFail(poJob, ["errStart7z", sError])
        return
    }
    fJobState(poJob, psState)
}

fJobState(poJob, psState) {
    fDebug("JOB " poJob.iId " -> " psState " | " poJob.oRow.sPath)
    poJob.sState := psState
    poJob.oRow.sJob := ["stj" psState]
    fUpdateGridRow(poJob.oRow)
}

; A job's 7z.exe ended: checks its exit code and moves to the next step.
fJobProcessDone(poJob) {
    iExit := fiProcessExit(poJob.oProcess)
    poJob.oProcess := ""
    sOutput := ""
    try sOutput := FileRead(fsLongPath(poJob.sLog), "UTF-8")
    if (iExit != 0 && poJob.sState = "compress" && poJob.iVariant < 1 && InStr(sOutput, "Not implemented")) {
        ; 7z.exe refused a switch for these files: retry with fewer switches (kept for the rest of the run).
        poJob.iVariant++
        if (oApp.oRun.iCompressVariant < poJob.iVariant)
            oApp.oRun.iCompressVariant := poJob.iVariant
        fDebug("job " poJob.iId " compress: 'Not implemented' -> retry with switch variant " poJob.iVariant)
        fsDeleteTree(poJob.sTempArchive)
        fJobRun(poJob, "compress", faCompressArguments(poJob))
        return
    }
    if (iExit != 0) {
        fJobFail(poJob, ["err7zStep", fsLoc("stj" poJob.sState), iExit, fsLastLines(sOutput)])
        return
    }
    switch poJob.sState {
        case "extract": fJobPrepare(poJob)
        case "compress":
            aArguments := ["t"]
            if (oApp.oRun.oOptions.sNewPassword != "")
                aArguments.Push("-p" oApp.oRun.oOptions.sNewPassword)
            aArguments.Push("--", fs7zPath(poJob.sTempArchive))
            fJobRun(poJob, "test", aArguments)
        case "test": fJobFinish(poJob)
    }
}

; Step run in the script after extraction: checks an existing ___checksums file, composes NFD names,
; writes the new ___checksums file, restores dates and attributes, then starts 7z a.
fJobPrepare(poJob) {
    fJobState(poJob, "prepare")
    oRow := poJob.oRow, oOptions := oApp.oRun.oOptions, sRoot := poJob.sExtractDir
    poJob.tNewest := oOptions.lInclFolders ? oRow.tNewestAll : oRow.tNewestFiles
    ; an internal checksum that no longer matches (archive edited by hand) only warns: the file is generated
    ; again from the real content, with the chosen algorithm (or the old one when the option is off)
    sRegenAlgorithm := oOptions.lInternalSum ? oOptions.sAlgorithm : ""
    if (oRow.sInternalPath != "") {
        xNote := fxCheckInternalOnDisk(poJob)
        if oApp.lCancel
            return
        if (xNote != "") {
            poJob.sIntWarning := fsNoteText(xNote)
            fDebug("JOB " poJob.iId " internal checksum mismatch: " poJob.sIntWarning " (generated again)")
            if (sRegenAlgorithm = "")
                sRegenAlgorithm := oAlgorithms.Has(oRow.sInternalAlg) ? oRow.sInternalAlg : oOptions.sAlgorithm
        }
    }
    poJob.iComposed := fiComposeTree(sRoot)
    ; "Inside archives" rules: what does not pass is deleted now, before the ___checksums file is written; the
    ; newest item then only counts what is kept, and an existing ___checksums file is generated again
    if oOptions.lInnerRules {
        xNote := fxApplyInnerRules(poJob)
        if (xNote != "") {
            fJobFail(poJob, xNote)
            return
        }
        if poJob.aInnerOut.Length {
            poJob.tNewest := ftNewestKept(oRow, poJob.oInnerOut, oOptions.lInclFolders)
            if (oRow.sInternalPath != "" && sRegenAlgorithm = "")
                sRegenAlgorithm := oAlgorithms.Has(oRow.sInternalAlg) ? oRow.sInternalAlg : oOptions.sAlgorithm
            fDebug("JOB " poJob.iId " inside rules: " poJob.aInnerOut.Length " item(s) left out")
        }
    }
    if (sRegenAlgorithm != "") {
        xNote := fxReadOriginals(poJob)
        if oApp.lCancel
            return
        if (xNote != "") {
            fJobFail(poJob, xNote)
            return
        }
        if (oRow.sInternalPath != "")
            fsDeleteTree(sRoot "\" CNameRules.fsNfc(oRow.sInternalPath))
        xNote := fxWriteInternalSum(poJob, sRegenAlgorithm)
        if oApp.lCancel
            return
        if (xNote != "") {
            fJobFail(poJob, xNote)
            return
        }
    }
    fRestoreItems(oRow, sRoot)
    sBase := oRow.sNameSuffix != "" ? oRow.sNameSuffix : fsArchiveBaseName(fsFileName(oRow.sPath))
    poJob.sFinal := oRow.sFolder "\" sBase "." oOptions.oProfile.sType
    poJob.sTempArchive := oRow.sFolder "\" sBase ".~" DllCall("GetCurrentProcessId") "-" poJob.iId ".tmp"
    fsDeleteTree(poJob.sTempArchive)
    poJob.iVariant := oApp.oRun.iCompressVariant
    fJobRun(poJob, "compress", faCompressArguments(poJob))
}

; Applies the "Inside archives" rules to the extracted tree (names already composed): every file that does
; not pass is deleted, then every folder (deepest first) that is empty and either lost something or does not
; pass the rules itself (tested as if it held a file named ":", which no real name or plain rule matches).
; Folders that were empty in the archive and pass the rules are kept. A root ___checksums file is left
; alone (the script checks and writes it). Fills poJob.aInnerOut / oInnerOut. Returns "" or a note.
fxApplyInnerRules(poJob) {
    sRoot := poJob.sExtractDir, oRules := oApp.oRun.oOptions.oInnerRules
    poJob.oInnerOut := Map(), poJob.oInnerOut.CaseSense := false
    oTouched := Map(), oTouched.CaseSense := false   ; folders that lost something
    iKept := 0
    for sRelPath in faTreeFiles(sRoot) {
        if (!InStr(sRelPath, "\") && flIsInternalSumName(sRelPath))
            continue
        if flRulesAllowIn(oRules, "", sRelPath) {
            iKept++
            continue
        }
        if ((sError := fsDeleteTree(sRoot "\" sRelPath)) != "")
            return ["errInnerDelete", StrReplace(sRelPath, "\", "/"), sError]
        poJob.oInnerOut[sRelPath] := true, poJob.aInnerOut.Push(StrReplace(sRelPath, "\", "/"))
        fMarkParents(sRelPath)
    }
    if !iKept
        return ["errInnerAllOut"]
    for sFolder in faTreeFolders(sRoot) {   ; deepest first
        if !(oTouched.Has(sFolder) || !flRulesAllowIn(oRules, "", sFolder "\:"))
            continue
        if faListFolder(sRoot "\" sFolder).Length   ; something kept inside
            continue
        if !DllCall("RemoveDirectoryW", "Str", fsLongPath(sRoot "\" sFolder))
            continue
        poJob.oInnerOut[sFolder] := true, poJob.aInnerOut.Push(StrReplace(sFolder, "\", "/") "/")
        fMarkParents(sFolder)
    }
    return ""

    fMarkParents(psRelPath) {
        sParent := psRelPath
        while (iSlash := InStr(sParent, "\", , -1)) {
            sParent := SubStr(sParent, 1, iSlash - 1)
            oTouched[sParent] := true
        }
    }
}

; Newest item date among the items an archive keeps after the "Inside archives" rules (same rules as the
; scan: alternate streams and the root ___checksums file never count; folders only when plInclFolders).
;   poRow - row (aItems); poOut - Map of the composed relative paths left out; plInclFolders - option.
ftNewestKept(poRow, poOut, plInclFolders) {
    tFiles := 0, tAll := 0
    for oItem in poRow.aItems {
        if oItem.lAlt
            continue
        sKey := RTrim(fsComposedPath(oItem.sPath), "\")
        if (poOut.Has(sKey) || (!oItem.lDir && !InStr(sKey, "\") && flIsInternalSumName(sKey)))
            continue
        if !oItem.lDir
            tFiles := Max(tFiles, oItem.tModified)
        tAll := Max(tAll, oItem.tModified)
    }
    return plInclFolders ? tAll : tFiles
}

; 7z a arguments of a job. Variant 0: all switches; 1: without the time switches (used after 7z.exe
; answers "Not implemented"). NTFS alternate streams are never stored.
faCompressArguments(poJob) {
    oOptions := oApp.oRun.oOptions
    if (oOptions.oProfile.sType = "zip") {
        aArguments := ["a", "-tzip", "-mcu=on"]   ; names outside ASCII always in UTF-8
        if !oOptions.oProfile.lStore
            aArguments.Push("-mm=Deflate")
        aArguments.Push("-mx=" oOptions.oProfile.iLevel)
    } else {
        aArguments := ["a", "-t7z", "-mx=" oOptions.oProfile.iLevel]
        if (oOptions.oProfile.iLevel = 9)
            aArguments.Push("-md=256m", "-ms=on")
    }
    if (poJob.iVariant < 1)
        aArguments.Push("-mtc=on", "-mta=off", "-mtm=on")
    if poJob.lParallel
        aArguments.Push("-mmt=" oOptions.iThreads)
    if (oOptions.sNewPassword != "") {
        aArguments.Push("-p" oOptions.sNewPassword)
        if (oOptions.oProfile.sType = "zip")
            aArguments.Push("-mem=AES256")   ; the default, ZipCrypto, is weak
        if oOptions.lEncryptNames
            aArguments.Push("-mhe=on")
    }
    aArguments.Push("--", fs7zPath(poJob.sTempArchive), fs7zPath(poJob.sExtractDir) "\*")
    return aArguments
}

; Checks the extracted files against the archive's existing ___checksums file: listed files missing or
; with another hash, and files not listed. Returns "" or a note (with the first path concerned).
fxCheckInternalOnDisk(poJob) {
    oRow := poJob.oRow
    oParsed := foParseChecksumFile(poJob.sExtractDir "\" oRow.sInternalPath)
    if (oParsed.sError != "" || !oAlgorithms.Has(oRow.sInternalAlg))
        return ["intReadError"]
    poJob.aCarried := oParsed.aOriginals
    iBad := 0, iMissing := 0, iExtra := 0, sExample := ""
    oListed := Map(), oListed.CaseSense := false
    for oEntry in oParsed.aEntries {
        sRelPath := StrReplace(oEntry.sName, "/", "\")
        oListed[sRelPath] := true
        sPath := poJob.sExtractDir "\" sRelPath
        if (DllCall("GetFileAttributesW", "Str", fsLongPath(sPath), "UInt") = 0xFFFFFFFF) {
            iMissing++, sExample := sExample = "" ? sRelPath : sExample
            continue
        }
        sError := ""
        aDigests := faHashFile(sPath, [oRow.sInternalAlg], fsLoc("sbHashing", fsFileName(sPath)), &sError)
        if (sError = "canceled")
            return ""
        if (!IsObject(aDigests) || aDigests[1] != StrLower(oEntry.sHash))
            iBad++, sExample := sExample = "" ? sRelPath : sExample
    }
    for sRelPath in faTreeFiles(poJob.sExtractDir)
        if !oListed.Has(sRelPath) && !(!InStr(sRelPath, "\") && flIsInternalSumName(sRelPath))
            iExtra++, sExample := sExample = "" ? sRelPath : sExample
    if !(iBad || iMissing || iExtra)
        return ""
    return ["intDiskCount", iBad, iMissing, iExtra, sExample = "" ? "" : fsLoc("intDiskExample", StrReplace(sExample, "\", "/"))]
}

; Fills poJob.aOriginals, the references written to the new checksum files: the archive being recompressed
; (each volume: name, size, password, MD5, SHA-1, chosen algorithm), then the ones it already had, from its internal
; ___checksums file and from its own sidecars whose hash matches it. Read once per job, while the original is
; still there. Returns "" or a note (also "" when canceled: the caller checks oApp.lCancel).
fxReadOriginals(poJob) {
    if IsObject(poJob.aOriginals)
        return ""
    oRow := poJob.oRow
    aKeys := [], oSeenKeys := Map()
    fNeedKey(sKey) {
        if !oSeenKeys.Has(sKey)
            oSeenKeys[sKey] := true, aKeys.Push(sKey)
    }
    fNeedKey("MD5"), fNeedKey("SHA1"), fNeedKey(oApp.oRun.oOptions.sAlgorithm)
    for oSum in oRow.aSums
        if (oSum.lSingle && foCachedChecksumFile(oSum.sPath).aOriginals.Length)
            fNeedKey(oSum.sAlgorithm)
    aAll := []
    for sPart in oRow.aParts {
        sError := ""
        aDigests := faHashFile(sPart, aKeys, fsLoc("sbHashing", fsFileName(sPart)), &sError)
        if (sError = "canceled")
            return ""
        if !IsObject(aDigests)
            return ["errHash", fsFileName(sPart), sError]
        oOriginal := {sName: fsFileName(sPart), iSize: foQueryFile(sPart).iSize, sPassword: oRow.sPassword, oHashes: Map()}
        for iKey, sKey in aKeys
            oOriginal.oHashes[oAlgorithms[sKey].sDisplay] := aDigests[iKey]
        aAll.Push(oOriginal)
    }
    oFirst := aAll[1]
    fMerge(poJob.aCarried)
    for oSum in oRow.aSums
        if (oSum.lSingle && oFirst.oHashes.Get(oAlgorithms[oSum.sAlgorithm].sDisplay, "") = oSum.sHash)
            fMerge(foCachedChecksumFile(oSum.sPath).aOriginals)
    poJob.aOriginals := aAll
    return ""

    fMerge(paMore) {   ; adds the references not listed yet (same name, size and SHA-1)
        sSha1 := oAlgorithms["SHA1"].sDisplay
        for oMore in paMore {
            lKnown := false
            for oKnown in aAll
                if (oKnown.sName = oMore.sName && oKnown.iSize = oMore.iSize && oKnown.oHashes.Get(sSha1, "") = oMore.oHashes.Get(sSha1, ""))
                    lKnown := true
            if !lKnown
                aAll.Push(oMore)
        }
    }
}

; Comment line about the original archives ("" when there is none), ending in a line break; read back by
; faParseOriginals. It must be ONE line starting with "; " and the first of the file: 7-Zip opens a checksum
; file with that comment only there.
;   paOriginals - [{sName, iSize, sPassword, oHashes}].
fsOriginalsComment(paOriginals) {
    sText := ""
    for oOriginal in paOriginals {
        sText .= (A_Index > 1 ? " || " : "") oOriginal.sName " | " oOriginal.iSize " bytes"
            . (oOriginal.sPassword != "" ? " | Password " StrReplace(oOriginal.sPassword, "|", "\|") : "")
        for sKey in aAlgorithmOrder
            if oOriginal.oHashes.Has(oAlgorithms[sKey].sDisplay)
                sText .= " | " oAlgorithms[sKey].sDisplay " " oOriginal.oHashes[oAlgorithms[sKey].sDisplay]
    }
    return sText = "" ? "" : sOriginalMark sText "`n"
}

; Whole text of the external sidecar of a recompressed archive: the comment about the originals, the archive's
; line, then one line per original that has a hash of this algorithm and another name.
;   psAlgorithm - oAlgorithms key; psHash - the archive's hash; psName - its file name; paOriginals - references.
fsSidecarText(psAlgorithm, psHash, psName, paOriginals) {
    sText := fsOriginalsComment(paOriginals) fsNewSidecarLine(psAlgorithm, psHash, psName) "`n"
    oNames := Map(), oNames.CaseSense := false
    oNames[psName] := true
    for oOriginal in paOriginals {
        sHash := oOriginal.oHashes.Get(oAlgorithms[psAlgorithm].sDisplay, "")
        if (sHash = "" || oNames.Has(oOriginal.sName))
            continue
        oNames[oOriginal.sName] := true
        sText .= fsNewSidecarLine(psAlgorithm, sHash, oOriginal.sName) "`n"
    }
    return sText
}

; Writes ___checksums.<ext> at the root of the extracted tree (every file, GNU format, "/" paths, UTF-8),
; dated with the newest item, always from the real content; the first line is the comment about the original
; archives (poJob.aOriginals). Returns "" or a note.
;   psAlgorithm - key in oAlgorithms.
fxWriteInternalSum(poJob, psAlgorithm) {
    sAlgorithm := psAlgorithm, sRoot := poJob.sExtractDir
    sText := ""
    for sRelPath in faTreeFiles(sRoot) {
        if (!InStr(sRelPath, "\") && flIsInternalSumName(sRelPath))
            continue
        sError := ""
        aDigests := faHashFile(sRoot "\" sRelPath, [sAlgorithm], fsLoc("sbHashing", sRelPath), &sError)
        if (sError = "canceled")
            return ""
        if !IsObject(aDigests)
            return ["errHash", sRelPath, sError]
        sText .= fsNewSidecarLine(sAlgorithm, aDigests[1], StrReplace(sRelPath, "\", "/")) "`n"
    }
    if (sText = "")
        return ""
    sPath := sRoot "\" sInternalSumBase "." oAlgorithms[sAlgorithm].sExtension
    if ((sError := fsWriteNewTextFile(fsLongPath(sPath), fsOriginalsComment(poJob.aOriginals) sText)) != "")
        return ["errWrite", sPath, sError]
    if poJob.tNewest
        fsSetTimes(sPath, poJob.tNewest, poJob.tNewest)
    poJob.lNewInternal := true
    return ""
}

; Restores creation/modified dates and attributes of the extracted items from the original listing (after
; the renames, which change folder dates). Folders last, deepest first.
fRestoreItems(poRow, psRoot) {
    aFolders := []
    for oItem in poRow.aItems {
        if oItem.lAlt
            continue
        sPath := psRoot "\" fsComposedPath(oItem.sPath)
        if (DllCall("GetFileAttributesW", "Str", fsLongPath(sPath), "UInt") = 0xFFFFFFFF) {
            sPath := psRoot "\" oItem.sPath
            if (DllCall("GetFileAttributesW", "Str", fsLongPath(sPath), "UInt") = 0xFFFFFFFF)
                continue   ; renamed by 7-Zip on extraction (character not allowed on Windows)
        }
        if oItem.lDir {
            aFolders.Push({sPath: sPath, oItem: oItem})
            continue
        }
        fsSetTimes(sPath, oItem.tCreated, oItem.tModified)
        if oItem.iAttr
            DllCall("SetFileAttributesW", "Str", fsLongPath(sPath), "UInt", (oItem.iAttr & 0x2127) || 0x80)
    }
    Loop aFolders.Length - 1 {   ; deepest first (longest path first)
        iPos := A_Index + 1, oCurrent := aFolders[iPos]
        while (iPos > 1 && StrLen(aFolders[iPos - 1].sPath) < StrLen(oCurrent.sPath))
            aFolders[iPos] := aFolders[iPos - 1], iPos--
        aFolders[iPos] := oCurrent
    }
    for oFolder in aFolders {
        fsSetTimes(oFolder.sPath, oFolder.oItem.tCreated, oFolder.oItem.tModified)
        if (oFolder.oItem.iAttr & 0x2107)
            DllCall("SetFileAttributesW", "Str", fsLongPath(oFolder.sPath), "UInt", oFolder.oItem.iAttr & 0x2107)
    }
}

; Lists an archive (the new one; psKind = its format, 7z or zip) through 7z.dll, or 7z.exe with Engine=exe. Returns {sError, aItems}.
foListArchive(psPath, psPassword, psKind) {
    oTemp := {sPath: psPath, sFolder: fsParentPath(psPath), aParts: [psPath], sKind: psKind, lDataEnc: false, sType: ""
        , sMethod: "", lSolid: false, iBlocks: 0, aItems: []}
    if (oApp.sEngine = "exe" || C7z.sDllPath = "") {
        oList := foRun7zList(psPath, psPassword, psPassword != "")
        if (oList.iExit != 0)
            return {sError: fsLastLines(oList.sOutput), aItems: []}
        fParseSltListing(oTemp, oList.sOutput)
        return {sError: "", aItems: oTemp.aItems}
    }
    sError := ""
    oStream := CInStream.foOpen([psPath], &sError)
    if !oStream
        return {sError: sError, aItems: []}
    oArchive := ""
    try {
        oArchive := foOpenArchive(oStream, oTemp, psKind, psPassword, psPassword != "")
        if (oArchive.iResult != 0)
            return {sError: Format("0x{:08X}", oArchive.iResult), aItems: []}
        fReadListing(oTemp, oArchive.pArchive)
    } finally {
        if IsObject(oArchive)
            fCloseArchive(oArchive)
        oStream.fClose()
    }
    return {sError: "", aItems: oTemp.aItems}
}

; Compares the new archive's listing with the original one: every original file must be there (same
; composed path, or same size and CRC when 7-Zip renamed it), with nothing extra; folders and alternate
; streams at least as many. Root ___checksums files are left out, and so are the items the "Inside archives"
; rules left out (poOut). Returns "" or a note.
;   poOut - Map of the composed relative paths left out ("" = none).
fxCompareListings(poRow, paNewItems, poOut := "") {
    oNewByPath := Map(), oNewByPath.CaseSense := false
    aNewFiles := [], iNewAlt := 0, iNewDirs := 0
    for oItem in paNewItems {
        if oItem.lAlt
            iNewAlt++
        else if oItem.lDir
            iNewDirs++
        else if !(!InStr(oItem.sPath, "\") && flIsInternalSumName(oItem.sPath))
            oNewByPath[oItem.sPath] := oItem, aNewFiles.Push(oItem)
    }
    iOldAlt := 0, iOldDirs := 0, aUnmatched := [], oUsed := Map()
    for oItem in poRow.aItems {
        if (IsObject(poOut) && poOut.Count && poOut.Has(RTrim(fsComposedPath(oItem.sPath), "\")))
            continue
        if oItem.lAlt {
            iOldAlt++
            continue
        }
        if oItem.lDir {
            iOldDirs++
            continue
        }
        if (!InStr(oItem.sPath, "\") && flIsInternalSumName(oItem.sPath))
            continue
        sKey := fsComposedPath(oItem.sPath)
        if (oNewByPath.Has(sKey) && !oUsed.Has(oNewByPath[sKey].iIndex) && flSameContent(oItem, oNewByPath[sKey]))
            oUsed[oNewByPath[sKey].iIndex] := true
        else
            aUnmatched.Push(oItem)
    }
    iMissing := 0
    for oItem in aUnmatched {
        lFound := false
        if (oItem.iCrc >= 0)
            for oNewItem in aNewFiles
                if (!oUsed.Has(oNewItem.iIndex) && oNewItem.iCrc = oItem.iCrc && oNewItem.iSize = oItem.iSize) {
                    oUsed[oNewItem.iIndex] := true, lFound := true
                    break
                }
        iMissing += !lFound
    }
    iExtra := aNewFiles.Length - oUsed.Count
    if (iMissing || iExtra || iNewAlt < iOldAlt || iNewDirs < iOldDirs)
        return ["errCompare", iMissing, iExtra, iOldDirs - iNewDirs > 0 ? iOldDirs - iNewDirs : 0, iOldAlt - iNewAlt > 0 ? iOldAlt - iNewAlt : 0]
    return ""
}

flSameContent(poOld, poNew) => poOld.iSize = poNew.iSize && (poOld.iCrc < 0 || poNew.iCrc < 0 || poOld.iCrc = poNew.iCrc)

; Last step: checks the new listing, replaces the original, sidecars, log, row refresh.
fJobFinish(poJob) {
    fJobState(poJob, "finish")
    oRow := poJob.oRow, oOptions := oApp.oRun.oOptions
    oListing := foListArchive(poJob.sTempArchive, oOptions.sNewPassword, oOptions.oProfile.sType)
    if (oListing.sError != "") {
        fJobFail(poJob, ["errListNew", oListing.sError])
        return
    }
    if ((xNote := fxCompareListings(oRow, oListing.aItems, poJob.oInnerOut)) != "") {
        fJobFail(poJob, xNote)
        return
    }
    iNewSize := foQueryFile(poJob.sTempArchive).iSize
    iSidecarSize := oOptions.lSizePacked ? iNewSize : oRow.iUnpacked
    lSidecar := oOptions.lExternalSum && iSidecarSize >= oOptions.iMinBytes && (oOptions.iMaxBytes < 0 || iSidecarSize <= oOptions.iMaxBytes)
    if lSidecar {   ; reference to the original, read before it goes away
        xNote := fxReadOriginals(poJob)
        if oApp.lCancel
            return
        if (xNote != "") {
            fJobFail(poJob, xNote)
            return
        }
    }
    ; the date offset only counts here: ___checksums inside the archive keeps the real date of the newest item
    tDate := oOptions.lDateNewest ? ftWithOffset(poJob.tNewest, oOptions.iDateOffset) : 0
    if !tDate
        tDate := oRow.tModified
    sOldName := fsFileName(oRow.sPath), iOldSize := oRow.iSize, sOldType := oRow.sType, sOldId := oRow.sFileId
    tCreated := foQueryFile(oRow.sPath).tCreatedFiletime   ; kept on the new archive and its sidecar (0 = unknown)
    aNotes := []
    if (poJob.sIntWarning != "") {
        aNotes.Push(fsLoc("noteIntRegen", poJob.sIntWarning))
        oApp.oRun.aWarnings.Push(fsShownPath(oRow.sPath) " — " poJob.sIntWarning)
    }
    if (oRow.sKind = "sfx")
        aNotes.Push(fsLoc("noteSfxGone"))
    if foQueryFile(oRow.sPath).lLink
        aNotes.Push(fsLoc("noteWasLink"))
    ; hard links: the other names of every volume, read while they still exist
    oLinkPlan := foLinkPlan(oRow)
    ; items left out by the "Inside archives" rules: a text file listing them goes along with the original
    ; (same Recycle Bin call or same move, so it gets the same _PASS_ name; none when deleting permanently)
    aOriginals := oRow.aParts.Clone()
    if poJob.aInnerOut.Length {
        aNotes.Push(fsLoc("noteInnerOut", poJob.aInnerOut.Length))
        if (oOptions.sOriginalAction != "delete") {
            sLeftOut := fsUniquePath(oRow.sPath ".left-out.txt")
            sText := fsLoc("innerListHead", sAppVersion, sOldName, fsFileName(poJob.sFinal)) "`n`n"
            for sItem in poJob.aInnerOut
                sText .= sItem "`n"
            if ((sError := fsWriteNewTextFile(fsLongPath(sLeftOut), sText)) = "")
                aOriginals.Push(sLeftOut)
            else
                aNotes.Push(fsFileName(sLeftOut) ": " sError)
        }
    }
    ; originals out (all volumes), then the new archive takes the name
    sPasswordTag := (oRow.sPassword != "" && !InStr(oRow.sPwdSource, "srcName")) ? oRow.sPassword : ""
    sRemoveError := fsDisposeFiles(aOriginals, oOptions.sOriginalAction, sPasswordTag, fsArchiveBaseName(sOldName), true, aNotes)
    lOriginalGone := sRemoveError = ""
    sFinal := fsUniquePath(poJob.sFinal)
    if !DllCall("MoveFileW", "Str", fsLongPath(poJob.sTempArchive), "Str", fsLongPath(sFinal)) {
        poJob.lKeepTemp := true   ; the new archive stays under its temporary name (the original may be gone)
        fJobFail(poJob, ["errRenameNew", fsFileName(poJob.sTempArchive), OSError(A_LastError).Message])
        return
    }
    fsSetTimes(sFinal, tCreated, tDate)
    sFinalName := fsFileName(sFinal)
    if !lOriginalGone
        aNotes.Push(fsLoc("noteOriginalKept", sRemoveError))
    oRelinked := Map()
    if (oLinkPlan.aPrimary.Length && oOptions.sLinkMode = "all")
        oRelinked := foRelinkNew(sFinal, sOldName, oLinkPlan, aNotes)
    else if oLinkPlan.aPrimary.Length
        aNotes.Push(fsLoc("noteLinksKept", oLinkPlan.aPrimary.Length))
    ; hashes of the new archive: new sidecar and lists that named the original
    aAlgorithmKeys := [], oPosition := Map()
    fNeed(sAlgorithm) {
        if !oPosition.Has(sAlgorithm)
            aAlgorithmKeys.Push(sAlgorithm), oPosition[sAlgorithm] := aAlgorithmKeys.Length
    }
    if lSidecar
        fNeed(oOptions.sAlgorithm)
    if lOriginalGone
        for oSum in oRow.aSums
            if !oSum.lSingle
                fNeed(oSum.sAlgorithm)
    aDigests := []
    if aAlgorithmKeys.Length {
        sError := ""
        aDigests := faHashFile(sFinal, aAlgorithmKeys, fsLoc("sbHashing", sFinalName), &sError)
        if !IsObject(aDigests)
            aNotes.Push(fsLoc("noteSidecarSkipped", sError)), aDigests := "", lSidecar := false
    }
    if lOriginalGone {
        aOldSingles := []
        for oSum in oRow.aPartSums   ; single sidecars of the other volumes go with them
            if oSum.lSingle
                aOldSingles.Push(oSum.sPath)
        for oSum in oRow.aSums {
            if oSum.lSingle
                aOldSingles.Push(oSum.sPath)
            else if IsObject(aDigests) && (sError := fsReplaceListLine(oSum.sPath, sOldName, sFinalName, aDigests[oPosition[oSum.sAlgorithm]])) != ""
                aNotes.Push(fsFileName(oSum.sPath) ": " sError)
        }
        if (aOldSingles.Length && (sError := fsDisposeFiles(aOldSingles, oOptions.sOriginalAction, "", "", false, aNotes)) != "")
            aNotes.Push(sError)
    }
    if (oOptions.lRemoveLinkSums && oRelinked.Count) {   ; old sidecars of the re-linked names (asked at start)
        aOldLinkNames := []
        for sOldLink in oRelinked
            aOldLinkNames.Push(sOldLink)
        aOldLinkSums := faSidecarsOf(aOldLinkNames)
        if (aOldLinkSums.Length && (sError := fsDisposeFiles(aOldLinkSums, oOptions.sOriginalAction, "", "", false, aNotes)) != "")
            aNotes.Push(sError)
    }
    if lSidecar {
        sSidecar := sFinal "." oAlgorithms[oOptions.sAlgorithm].sExtension
        sLine := fsSidecarText(oOptions.sAlgorithm, aDigests[oPosition[oOptions.sAlgorithm]], sFinalName, poJob.aOriginals)
        if oApp.oSumCache.Has(sSidecar)   ; an old sidecar of the same name may have been read by the scan
            oApp.oSumCache.Delete(sSidecar)
        if ((sError := fsWriteNewTextFile(fsLongPath(sSidecar), sLine)) != "")
            aNotes.Push(fsFileName(sSidecar) ": " sError)
        else
            fsSetTimes(sSidecar, tCreated, tDate)
        ; a copy next to every other hard link that now points to the new archive
        for sOldLink, sLinkPath in oRelinked {
            sLinkSidecar := sLinkPath "." oAlgorithms[oOptions.sAlgorithm].sExtension
            sLinkLine := fsSidecarText(oOptions.sAlgorithm, aDigests[oPosition[oOptions.sAlgorithm]], fsFileName(sLinkPath), poJob.aOriginals)
            if oApp.oSumCache.Has(sLinkSidecar)
                oApp.oSumCache.Delete(sLinkSidecar)
            if ((sError := fsWriteNewTextFile(fsLongPath(sLinkSidecar), sLinkLine)) != "")
                aNotes.Push(sLinkSidecar ": " sError)
            else
                fsSetTimes(sLinkSidecar, tCreated, tDate)
        }
    }
    fJobReserve(poJob, -1)
    fsDeleteTree(poJob.sDir)
    oRun := oApp.oRun
    oRun.iDone++, oRun.iBytesBefore += iOldSize, oRun.iBytesAfter += iNewSize
    fAppendLog(oRow.sPath, sFinal, sOldType, iOldSize, iNewSize, oRow.iUnpacked, oRow.sPassword != "", oOptions.sNewPassword != ""
        , "ok", fsJoinArray(aNotes, " | "))
    ; the row now shows the new archive (inspected again)
    oRow.sPath := sFinal, oRow.aParts := [sFinal], oRow.sKind := oOptions.oProfile.sType, oRow.sNameSuffix := ""
    oInfo := foQueryFile(sFinal)
    oRow.iSize := oInfo.iSize, oRow.tModified := oInfo.tModifiedFiletime, oRow.iAttr := oInfo.iAttr
    oRow.aChecksumFiles := faFolderChecksumFiles(oRow.sFolder)
    oRow.sRepackPassword := oOptions.sNewPassword
    fResetRow(oRow)
    fInspectRow(oRow, {lInclFolders: oOptions.lInclFolders, lIntegrity: false, lVerifyInternal: false, lVerifyExternal: false})
    fRefreshLinks(oRow)
    fUpdateSiblingRows(sOldId, oRow, oRelinked, oOptions)
    poJob.sState := "done"
    oRow.sJob := ["stjDone", fsFormatBytes(iOldSize), fsFormatBytes(iNewSize)
        , (aNotes.Length ? " — " fsJoinArray(aNotes, " | ") : "")]
    fUpdateGridRow(oRow)
}

; Checksum files (known extensions) of a folder.
faFolderChecksumFiles(psFolder) {
    aPaths := []
    for oEntry in faListFolder(psFolder)
        if (!(oEntry.iAttr & 0x10) && oExtensionAlgorithms.Has(fsExtension(oEntry.sName, 2)))
            aPaths.Push(psFolder "\" oEntry.sName)
    return aPaths
}

; First free name: "x.7z", "x (2).7z", "x (3).7z"...
fsUniquePath(psPath) {
    if (DllCall("GetFileAttributesW", "Str", fsLongPath(psPath), "UInt") = 0xFFFFFFFF)
        return psPath
    sExtension := fsExtension(fsFileName(psPath), 2)
    sStem := sExtension = "" ? psPath : SubStr(psPath, 1, -StrLen(sExtension) - 1)
    Loop 9999 {
        sCandidate := sStem " (" (A_Index + 1) ")" (sExtension = "" ? "" : "." sExtension)
        if (DllCall("GetFileAttributesW", "Str", fsLongPath(sCandidate), "UInt") = 0xFFFFFFFF)
            return sCandidate
    }
    return psPath
}

; Marks a job failed: removes its temporary files (unless the new archive must stay), logs it.
;   xNote - [key, params...] or a message.
fJobFail(poJob, xNote) {
    fDebug("JOB " poJob.iId " FAILED in " poJob.sState ": " fsNoteText(xNote))
    if IsObject(poJob.oProcess)
        fKillProcess(poJob.oProcess), poJob.oProcess := ""
    fJobCleanup(poJob)
    poJob.sState := "failed"
    sText := fsNoteText(xNote)
    oRun := oApp.oRun
    oRun.iFailed++
    oRun.aErrors.Push(fsShownPath(poJob.oRow.sPath) " — " sText)
    poJob.oRow.sJob := ["stjFailed", sText]
    fUpdateGridRow(poJob.oRow)
    fAppendLog(poJob.oRow.sPath, poJob.lKeepTemp ? poJob.sTempArchive : "", poJob.oRow.sType, poJob.oRow.iSize, -1
        , poJob.oRow.iUnpacked, poJob.oRow.sPassword != "", oRun.oOptions.sNewPassword != "", "failed", sText)
}

; Removes a job's temporary folder and unfinished archive, and releases its reservations.
fJobCleanup(poJob) {
    if (poJob.sDir != "")
        fsDeleteTree(poJob.sDir)
    if (poJob.sTempArchive != "" && !poJob.lKeepTemp)
        fsDeleteTree(poJob.sTempArchive)
    fJobReserve(poJob, -1)
}

; End of the run: virtual disks detached, temporary folders removed, summary.
fFinishRun() {
    SetTimer(fRunTick, 0)
    oRun := oApp.oRun
    oApp.oRun := ""
    fRemoveRunTemp()
    fSetBusy(false)
    fApplyColumnLayout()
    fApplyGrouping()
    fSetStatus(fsLoc("sbRepackDone", oRun.iDone, oRun.iFailed, fsFormatBytes(oRun.iBytesBefore), fsFormatBytes(oRun.iBytesAfter)))
    if oRun.aWarnings.Length
        fShowErrors(oRun.aWarnings, "warnsRepack")
    fShowErrors(oRun.aErrors, "errsRepack")
}

; Cancel (button, closing the window or exit): stops the 7z.exe processes, cleans up, ends the run.
fCancelRun() {
    oRun := oApp.oRun
    if !IsObject(oRun)
        return
    SetTimer(fRunTick, 0)
    fDebug("RUN CANCELED | done " oRun.iDone " | failed " oRun.iFailed)
    for oJob in oRun.aJobs {
        if (oJob.sState = "done" || oJob.sState = "failed")
            continue
        if IsObject(oJob.oProcess)
            fKillProcess(oJob.oProcess), oJob.oProcess := ""
        if (oJob.sState != "queued")
            fDebug("JOB " oJob.iId " canceled in " oJob.sState ", temporary files removed"), fJobCleanup(oJob)
        oJob.sState := "failed"
        oJob.oRow.sJob := ["stjCanceled"]
        try fUpdateGridRow(oJob.oRow)
    }
    oApp.oRun := ""
    fRemoveRunTemp()
    try {
        fSetBusy(false)
        fSetStatus(fsLoc("sbRepackCanceled", oRun.iDone, oRun.iFailed))
    }
}

fRemoveRunTemp() {
    CVhd.fDetachAll()
    fsDeleteTree(A_Temp "\" sAppName "-" DllCall("GetCurrentProcessId"))
    DllCall("RemoveDirectoryW", "Str", fsLongPath(A_Temp "\" sAppName "-vhd"))
}

; Appends one line to ArchiveRepacker-log.tsv (UTF-8; header written when the file is new). Passwords
; are never written, only whether there was one.
fAppendLog(psOldPath, psNewPath, psOldType, piOldSize, piNewSize, piUnpacked, plHadPassword, plNewPassword, psResult, psNote) {
    sLine := ""
    if !FileExist(sLogPath)
        sLine .= "Date`tResult`tOriginal`tNew`tType`tOriginal bytes`tNew bytes`tUnpacked bytes`tHad password`tNew password`tNote`r`n"
    aFields := [FormatTime(, "yyyy-MM-dd HH:mm:ss"), psResult, psOldPath, psNewPath, psOldType, piOldSize
        , piNewSize >= 0 ? piNewSize : "", piUnpacked >= 0 ? piUnpacked : "", plHadPassword ? "yes" : "no", plNewPassword ? "yes" : "no", psNote]
    for xField in aFields
        sLine .= (A_Index > 1 ? "`t" : "") StrReplace(StrReplace(StrReplace(xField, "`t", " "), "`r", " "), "`n", " ")
    try FileAppend(sLine "`r`n", sLogPath, "UTF-8")
}

; ----------------------------------------------------------------------------- processes
; Starts a hidden process with stdin = NUL and stdout/stderr written to a log file.
;   psCommand - full command line; psWorkDir - working folder ("" = current); psLogFile - output file
;   (created/replaced); piPriority - priority class (0 = normal); psErrorFile - separate file for stderr
;   ("" = same as stdout).
; Returns {hProcess (0 on failure), iPid, sError}.
foStartProcess(psCommand, psWorkDir, psLogFile, piPriority := 0, psErrorFile := "") {
    oResult := {hProcess: 0, iPid: 0, sError: ""}
    oSecurity := Buffer(24, 0)                    ; SECURITY_ATTRIBUTES, inheritable handles
    NumPut("UInt", 24, oSecurity, 0), NumPut("Int", 1, oSecurity, 16)
    hLog := DllCall("CreateFileW", "Str", fsLongPath(psLogFile), "UInt", 0x40000000, "UInt", 3, "Ptr", oSecurity, "UInt", 2, "UInt", 0x80, "Ptr", 0, "Ptr")
    if (hLog = -1) {
        oResult.sError := OSError(A_LastError).Message
        return oResult
    }
    hError := psErrorFile = "" ? -1
        : DllCall("CreateFileW", "Str", fsLongPath(psErrorFile), "UInt", 0x40000000, "UInt", 3, "Ptr", oSecurity, "UInt", 2, "UInt", 0x80, "Ptr", 0, "Ptr")
    hNul := DllCall("CreateFileW", "Str", "NUL", "UInt", 0x80000000, "UInt", 3, "Ptr", oSecurity, "UInt", 3, "UInt", 0, "Ptr", 0, "Ptr")
    oStartup := Buffer(104, 0)                    ; STARTUPINFOW (x64)
    NumPut("UInt", 104, oStartup, 0)
    NumPut("UInt", 0x101, oStartup, 60)           ; STARTF_USESTDHANDLES | STARTF_USESHOWWINDOW
    NumPut("UShort", 0, oStartup, 64)             ; SW_HIDE
    NumPut("Ptr", hNul = -1 ? 0 : hNul, oStartup, 80)
    NumPut("Ptr", hLog, oStartup, 88), NumPut("Ptr", hError != -1 ? hError : hLog, oStartup, 96)
    oProcessInfo := Buffer(24, 0)
    sCommandLine := psCommand   ; CreateProcessW may modify the buffer
    lStarted := DllCall("CreateProcessW", "Ptr", 0, "Str", sCommandLine, "Ptr", 0, "Ptr", 0, "Int", 1
        , "UInt", 0x08000400 | piPriority      ; CREATE_NO_WINDOW | CREATE_UNICODE_ENVIRONMENT
        , "Ptr", 0, "Ptr", psWorkDir = "" ? 0 : StrPtr(psWorkDir), "Ptr", oStartup, "Ptr", oProcessInfo)
    iLastError := A_LastError
    DllCall("CloseHandle", "Ptr", hLog)
    if (hError != -1)
        DllCall("CloseHandle", "Ptr", hError)
    if (hNul != -1)
        DllCall("CloseHandle", "Ptr", hNul)
    if !lStarted {
        oResult.sError := OSError(iLastError).Message
        return oResult
    }
    DllCall("CloseHandle", "Ptr", NumGet(oProcessInfo, 8, "Ptr"))   ; thread handle
    oResult.hProcess := NumGet(oProcessInfo, 0, "Ptr"), oResult.iPid := NumGet(oProcessInfo, 16, "UInt")
    return oResult
}

; Tells whether a started process is still running.
flProcessRunning(poProcess) => poProcess.hProcess && DllCall("WaitForSingleObject", "Ptr", poProcess.hProcess, "UInt", 0, "UInt") = 0x102

; Exit code of a finished process (-1 when unknown); closes its handle.
fiProcessExit(poProcess) {
    if !poProcess.hProcess
        return -1
    iExitCode := -1
    if !DllCall("GetExitCodeProcess", "Ptr", poProcess.hProcess, "UInt*", &iExitCode)
        iExitCode := -1
    DllCall("CloseHandle", "Ptr", poProcess.hProcess)
    poProcess.hProcess := 0
    return iExitCode
}

; Stops a running process and waits for it (up to 5 s); closes its handle.
fKillProcess(poProcess) {
    if !poProcess.hProcess
        return
    DllCall("TerminateProcess", "Ptr", poProcess.hProcess, "UInt", 1)
    DllCall("WaitForSingleObject", "Ptr", poProcess.hProcess, "UInt", 5000)
    DllCall("CloseHandle", "Ptr", poProcess.hProcess)
    poProcess.hProcess := 0
}

; Quotes one argument for 7z.exe. 7-Zip's own parser only toggles quoting at each " (no backslash
; escapes), so the whole argument is quoted; a " inside cannot be passed (callers refuse it first).
fsQuote7z(psArgument) => '"' psArgument '"'

; Quotes one argument for the C runtime parser (Run): backslashes before a quote are doubled.
fsQuoteArgument(psArgument) {
    if (psArgument != "" && !RegExMatch(Chr(1) psArgument Chr(1), '[ \t"]'))
        return psArgument
    sQuoted := '"', iSlashes := 0
    Loop Parse psArgument {
        if (A_LoopField = "\") {
            iSlashes++
            continue
        }
        if (A_LoopField = '"')
            sQuoted .= fsRepeat("\", iSlashes * 2 + 1) '"'
        else
            sQuoted .= fsRepeat("\", iSlashes) A_LoopField
        iSlashes := 0
    }
    return sQuoted fsRepeat("\", iSlashes * 2) '"'
}

fsRepeat(psText, piCount) {
    sResult := ""
    Loop piCount
        sResult .= psText
    return sResult
}

; Path form given to 7z.exe: long paths get the \\?\ prefix (7-Zip accepts it), short ones stay readable.
fs7zPath(psPath) => StrLen(psPath) > 240 ? fsLongPath(psPath) : psPath

; ----------------------------------------------------------------------------- file operations
; Creates a folder and its missing parents. Returns "" or an error message.
fsCreateFolder(psPath) {
    if (DllCall("GetFileAttributesW", "Str", fsApiPath(psPath), "UInt") != 0xFFFFFFFF)
        return ""
    sParent := fsParentPath(psPath)
    if (sParent != psPath && StrLen(sParent) > 3 && (sError := fsCreateFolder(sParent)) != "")
        return sError
    if !DllCall("CreateDirectoryW", "Str", fsLongPath(psPath), "Ptr", 0) && A_LastError != 183
        return OSError(A_LastError).Message
    return ""
}

; Deletes a folder tree (read-only items included; links and junctions are removed, not followed).
; Returns "" or the first error message.
fsDeleteTree(psPath) {
    iAttributes := DllCall("GetFileAttributesW", "Str", fsLongPath(psPath), "UInt")
    if (iAttributes = 0xFFFFFFFF)
        return ""
    if (iAttributes & 0x1)
        DllCall("SetFileAttributesW", "Str", fsLongPath(psPath), "UInt", iAttributes & ~0x1)
    if !(iAttributes & 0x10)
        return DllCall("DeleteFileW", "Str", fsLongPath(psPath)) ? "" : OSError(A_LastError).Message
    sFirstError := ""
    if !(iAttributes & 0x400) {
        for oEntry in faListFolder(psPath) {
            sError := fsDeleteTree(psPath "\" oEntry.sName)
            if (sFirstError = "")
                sFirstError := sError
        }
    }
    if !DllCall("RemoveDirectoryW", "Str", fsLongPath(psPath)) && sFirstError = ""
        sFirstError := OSError(A_LastError).Message
    return sFirstError
}

; Lists a folder: [{sName, iAttr, iSize}] (no "." / "..").
faListFolder(psPath) {
    aEntries := []
    oData := Buffer(592, 0)
    hFind := DllCall("FindFirstFileExW", "Str", fsLongPath(psPath) "\*", "Int", 1, "Ptr", oData, "Int", 0, "Ptr", 0, "UInt", 2, "Ptr")
    if (hFind = -1)
        return aEntries
    loop {
        sName := StrGet(oData.Ptr + 44, 260, "UTF-16")
        if (sName != "." && sName != "..")
            aEntries.Push({sName: sName, iAttr: NumGet(oData, 0, "UInt")
                , iSize: (NumGet(oData, 28, "UInt") << 32) | NumGet(oData, 32, "UInt")})
        if !DllCall("FindNextFileW", "Ptr", hFind, "Ptr", oData)
            break
    }
    DllCall("FindClose", "Ptr", hFind)
    return aEntries
}

; Files of a tree, relative paths ("\"), sorted. Reparse points are not entered.
;   psRoot - folder; psPrefix - internal (recursion).
faTreeFiles(psRoot, psPrefix := "") {
    aFiles := []
    for oEntry in faListFolder(psPrefix = "" ? psRoot : psRoot "\" psPrefix) {
        sRelPath := psPrefix = "" ? oEntry.sName : psPrefix "\" oEntry.sName
        if !(oEntry.iAttr & 0x10)
            aFiles.Push(sRelPath)
        else if !(oEntry.iAttr & 0x400)
            for sSubPath in faTreeFiles(psRoot, sRelPath)
                aFiles.Push(sSubPath)
    }
    if (psPrefix = "" && aFiles.Length > 1) {
        sText := ""
        for sRelPath in aFiles
            sText .= sRelPath "`n"
        aFiles := StrSplit(Sort(RTrim(sText, "`n"), "C"), "`n")
    }
    return aFiles
}

; Folders of a tree, relative paths ("\"), deepest first (longest path first). Reparse points are listed but
; not entered.
;   psRoot - folder; psPrefix - internal (recursion).
faTreeFolders(psRoot, psPrefix := "") {
    aFolders := []
    for oEntry in faListFolder(psPrefix = "" ? psRoot : psRoot "\" psPrefix) {
        if !(oEntry.iAttr & 0x10)
            continue
        sRelPath := psPrefix = "" ? oEntry.sName : psPrefix "\" oEntry.sName
        if !(oEntry.iAttr & 0x400)
            for sSubPath in faTreeFolders(psRoot, sRelPath)
                aFolders.Push(sSubPath)
        aFolders.Push(sRelPath)
    }
    if (psPrefix = "")
        Loop aFolders.Length - 1 {   ; longest first: a folder always comes before its parent
            iPos := A_Index + 1, sCurrent := aFolders[iPos]
            while (iPos > 1 && StrLen(aFolders[iPos - 1]) < StrLen(sCurrent))
                aFolders[iPos] := aFolders[iPos - 1], iPos--
            aFolders[iPos] := sCurrent
        }
    return aFolders
}

; Composes decomposed names (NFD -> NFC) in a tree, deepest first. Returns the number of renamed items;
; names whose composed form already exists are left as they are.
;   psFolder - folder whose content is checked.
fiComposeTree(psFolder) {
    iRenamed := 0
    for oEntry in faListFolder(psFolder) {
        sPath := psFolder "\" oEntry.sName
        if ((oEntry.iAttr & 0x10) && !(oEntry.iAttr & 0x400))
            iRenamed += fiComposeTree(sPath)
        sComposed := CNameRules.fsNfc(oEntry.sName)
        if (sComposed == oEntry.sName)
            continue
        sNewPath := psFolder "\" sComposed
        if (sComposed != oEntry.sName && DllCall("GetFileAttributesW", "Str", fsLongPath(sNewPath), "UInt") != 0xFFFFFFFF)
            continue   ; another item already has the composed name (compared without case)
        if DllCall("MoveFileW", "Str", fsLongPath(sPath), "Str", fsLongPath(sNewPath))
            iRenamed++
    }
    return iRenamed
}

; Relative path with every component composed (NFC).
fsComposedPath(psRelPath) {
    sResult := ""
    for sComponent in StrSplit(psRelPath, "\")
        sResult .= (A_Index > 1 ? "\" : "") CNameRules.fsNfc(sComponent)
    return sResult
}

; Sets the creation and modified dates of a file or folder (0 = leave that date). Returns "" or a message.
fsSetTimes(psPath, ptCreated, ptModified) {
    hHandle := DllCall("CreateFileW", "Str", fsLongPath(psPath), "UInt", 0x100, "UInt", 7, "Ptr", 0, "UInt", 3, "UInt", 0x02200000, "Ptr", 0, "Ptr")
    if (hHandle = -1)
        return OSError(A_LastError).Message
    oCreated := Buffer(8), oModified := Buffer(8)
    NumPut("Int64", ptCreated, oCreated), NumPut("Int64", ptModified, oModified)
    lOk := DllCall("SetFileTime", "Ptr", hHandle, "Ptr", ptCreated ? oCreated.Ptr : 0, "Ptr", 0, "Ptr", ptModified ? oModified.Ptr : 0)
    iLastError := A_LastError
    DllCall("CloseHandle", "Ptr", hHandle)
    return lOk ? "" : OSError(iLastError).Message
}

; Sends files to the Recycle Bin (one call) or deletes them permanently. Returns "" or an error message.
; Windows deletes permanently, without asking, what its bin cannot take: callers go through
; fsDisposeFiles, which checks the drive's bin first (fsRecycleBinProblem).
;   paPaths - full paths; plRecycle - true for the Recycle Bin.
fsRemoveFiles(paPaths, plRecycle) {
    if !plRecycle {
        for sPath in paPaths {
            sLong := fsLongPath(sPath)
            iAttributes := DllCall("GetFileAttributesW", "Str", sLong, "UInt")
            if (iAttributes = 0xFFFFFFFF)
                continue
            if (iAttributes & 0x1)
                DllCall("SetFileAttributesW", "Str", sLong, "UInt", iAttributes & ~0x1)
            if !DllCall("DeleteFileW", "Str", sLong)
                return fsFileName(sPath) ": " OSError(A_LastError).Message
        }
        return ""
    }
    ; SHFileOperation does not take \\?\ paths: long paths go by their short (8.3) form
    sList := ""
    for sPath in paPaths {
        sShellPath := sPath
        if (StrLen(sPath) > 259) {
            oShort := Buffer(2 * 32768, 0)
            if !DllCall("GetShortPathNameW", "Str", fsLongPath(sPath), "Ptr", oShort, "UInt", 32768)
                return fsLoc("errRecycleLong", fsFileName(sPath))
            sShellPath := StrGet(oShort)
            sShellPath := SubStr(sShellPath, 1, 8) = "\\?\UNC\" ? "\\" SubStr(sShellPath, 9) : SubStr(sShellPath, 1, 4) = "\\?\" ? SubStr(sShellPath, 5) : sShellPath
            if (StrLen(sShellPath) > 259)
                return fsLoc("errRecycleLong", fsFileName(sPath))
        }
        sList .= sShellPath "|"
    }
    if (sList = "")
        return ""
    iChars := StrLen(sList)
    oFrom := Buffer((iChars + 1) * 2, 0)
    StrPut(sList, oFrom, "UTF-16")
    Loop iChars   ; "|" -> NUL: double-NUL-terminated list
        if (NumGet(oFrom, (A_Index - 1) * 2, "UShort") = 0x7C)
            NumPut("UShort", 0, oFrom, (A_Index - 1) * 2)
    oOperation := Buffer(56, 0)                   ; SHFILEOPSTRUCTW (x64)
    NumPut("Ptr", oMainWin.Hwnd, oOperation, 0)
    NumPut("UInt", 3, oOperation, 8)              ; FO_DELETE
    NumPut("Ptr", oFrom.Ptr, oOperation, 16)
    ; FOF_ALLOWUNDO | FOF_NOCONFIRMATION | FOF_WANTNUKEWARNING | FOF_SILENT | FOF_NOERRORUI
    NumPut("UShort", 0x40 | 0x10 | 0x4000 | 0x4 | 0x400, oOperation, 32)
    iResult := DllCall("shell32\SHFileOperationW", "Ptr", oOperation, "Int")
    if (iResult || NumGet(oOperation, 36, "Int"))
        return fsLoc("errRecycle", Format("0x{:X}", iResult))
    for sPath in paPaths
        if (DllCall("GetFileAttributesW", "Str", fsLongPath(sPath), "UInt") != 0xFFFFFFFF)
            return fsLoc("errRecycle", fsFileName(sPath))
    return ""
}

; ----------------------------------------------------------------------------- Windows duplicates
; Flags Windows' duplicate names: "name (N).ext" (N = 1 to 999, as Windows/browsers add for a second
; download) next to "name.ext" in the same folder, with identical content: the same file (hard link) or
; the same size and the same XXH3-128 hash. Single-volume archives only; online-only files are not read.
; Returns how many rows were flagged.
fiDetectDuplicates() {
    iCount := 0
    for oRow in oApp.aRows {
        oRow.sDuplicateOf := "", oRow.lDuplicateSameFile := false
        if (oRow.lRemoved || oRow.aParts.Length != 1 || oApp.lCancel)
            continue
        sOriginal := fsWindowsDuplicateOf(fsFileName(oRow.sPath))
        if (sOriginal = "")
            continue
        sOriginalPath := oRow.sFolder "\" sOriginal
        oInfo := foQueryFile(sOriginalPath)
        ; "name.ext" is a symlink: it may point to this very file, which must not be offered for deletion
        if (!oInfo.lExists || oInfo.lLink || oInfo.iSize != oRow.iSize)
            continue
        if (oRow.sFileId != "" && foLinkInfo(sOriginalPath).sId = oRow.sFileId)
            oRow.sDuplicateOf := sOriginal, oRow.lDuplicateSameFile := true
        else if (!flSkipOnline(oRow.iAttr, oRow.sPath) && !flSkipOnline(oInfo.iAttr, sOriginalPath) && flSameFileContent(oRow.sPath, sOriginalPath))
            oRow.sDuplicateOf := sOriginal
        if (oRow.sDuplicateOf != "")
            iCount++, fUpdateGridRow(oRow)
    }
    return iCount
}

; Marks the archives that are the original of an already recompressed one (downloaded again): same size and
; SHA-1 as a reference kept in a checksum file read by the scan, or inside a scanned archive. The recompressed
; archive must still exist. A marked row is no longer a candidate. Returns how many were marked now.
fiDetectRepacked() {
    if (oApp.iMode != 1 && oApp.iMode != iAnyFileMode)
        return 0
    oBySize := Map()   ; size -> [{oOriginal, sArchive}]
    fAdd(paOriginals, psArchive) {
        for oOriginal in paOriginals {
            if !oBySize.Has(oOriginal.iSize)
                oBySize[oOriginal.iSize] := []
            oBySize[oOriginal.iSize].Push({oOriginal: oOriginal, sArchive: psArchive})
        }
    }
    for sSumPath, oParsed in oApp.oSumCache {
        sArchive := SubStr(sSumPath, 1, InStr(sSumPath, ".", , -1) - 1)
        if (oParsed.aOriginals.Length && foQueryFile(sArchive).lExists)
            fAdd(oParsed.aOriginals, sArchive)
    }
    for oRow in oApp.aRows
        if (!oRow.lRemoved && oRow.aOriginals.Length)
            fAdd(oRow.aOriginals, oRow.sPath)
    iCount := 0
    if !oBySize.Count
        return 0
    for oRow in oApp.aRows {
        if oApp.lCancel
            break
        if (oRow.lRemoved || oRow.lMissing || oRow.sLinkState != "" || oRow.sRepackedAs != "" || flSkipOnline(oRow.iAttr, oRow.sPath))
            continue
        iSize := oRow.aParts.Length > 1 ? foQueryFile(oRow.sPath).iSize : oRow.iSize   ; volume set: its first part
        if !oBySize.Has(iSize)
            continue
        sError := ""
        aDigests := faHashFile(oRow.sPath, ["SHA1"], fsLoc("sbHashing", fsShownPath(oRow.sPath)), &sError)
        if !IsObject(aDigests)
            continue
        for oReference in oBySize[iSize] {
            if (oReference.sArchive = oRow.sPath || oReference.oOriginal.oHashes.Get(oAlgorithms["SHA1"].sDisplay, "") != aDigests[1])
                continue
            oRow.sRepackedAs := oReference.sArchive, oRow.lCandidate := false
            iCount++, fUpdateGridRow(oRow)
            break
        }
    }
    return iCount
}

; "x (12).zip" -> "x.zip"; "" when the name has no Windows duplicate suffix. No RegEx (PCRE -10 safe).
;   psName - file name.
fsWindowsDuplicateOf(psName) {
    iDot := InStr(psName, ".", , -1)
    sStem := iDot > 1 ? SubStr(psName, 1, iDot - 1) : psName
    sExtension := iDot > 1 ? SubStr(psName, iDot) : ""
    if (SubStr(sStem, -1) != ")")
        return ""
    iOpen := InStr(sStem, " (", , -1)
    if (iOpen <= 1)
        return ""
    sNumber := SubStr(sStem, iOpen + 2, StrLen(sStem) - iOpen - 2)
    if (sNumber = "" || StrLen(sNumber) > 3 || !IsDigit(sNumber))
        return ""
    return SubStr(sStem, 1, iOpen - 1) sExtension
}

; True when two files of the same size have the same XXH3-128 hash.
flSameFileContent(psPathA, psPathB) {
    sError := ""
    fShowProgress(fsLoc("sbCheckingDup", fsShownPath(psPathA)))
    aDigestA := faHashFile(psPathA, ["XXH128"], fsLoc("sbCheckingDup", fsFileName(psPathA)), &sError)
    if !IsObject(aDigestA)
        return false
    aDigestB := faHashFile(psPathB, ["XXH128"], fsLoc("sbCheckingDup", fsFileName(psPathB)), &sError)
    return IsObject(aDigestB) && aDigestA[1] = aDigestB[1]
}

; "Delete checked duplicates": the checked rows flagged as duplicates (and their single sidecars) are
; taken away as chosen in "Original:" (Recycle Bin after its checks, move to \ArchiveRepackerTrash, or
; permanent delete), after a confirmation. The file named in "Duplicate of" must still exist.
fDeleteDuplicates(*) {
    aRows := []
    for iIndex in faCheckedIndexes()
        if (oApp.aRows[iIndex].sDuplicateOf != "")
            aRows.Push(oApp.aRows[iIndex])
    if !aRows.Length
        return
    oMainWin.Opt("+OwnDialogs")
    if (MsgBox(fsLoc("askDeleteDup", aRows.Length, oUi.ddlOriginal.Text), fsLoc("appTitle"), "OKCancel Icon? Default2") != "OK")
        return
    sAction := ["recycle", "move", "delete"][oUi.ddlOriginal.Value]
    aErrors := [], aInfo := [], iDone := 0
    oUi.lv.Opt("-Redraw")
    for oRow in aRows {
        sOriginalPath := oRow.sFolder "\" oRow.sDuplicateOf
        if !foQueryFile(sOriginalPath).lExists {
            aErrors.Push(fsShownPath(oRow.sPath) " — " fsLoc("errOpen", oRow.sDuplicateOf))
            continue
        }
        aNotes := []
        sPasswordTag := (oRow.sPassword != "" && !InStr(oRow.sPwdSource, "srcName")) ? oRow.sPassword : ""
        sError := fsDisposeFiles([oRow.sPath], sAction, sPasswordTag, fsArchiveBaseName(fsFileName(oRow.sPath)), true, aNotes)
        if (sError != "") {
            aErrors.Push(fsShownPath(oRow.sPath) " — " sError)
            continue
        }
        aSingles := []
        for oSum in oRow.aSums
            if oSum.lSingle
                aSingles.Push(oSum.sPath)
        if aSingles.Length
            fsDisposeFiles(aSingles, sAction, "", "", false, aNotes)
        for sNote in aNotes
            aInfo.Push(fsFileName(oRow.sPath) " — " sNote)
        fAppendLog(oRow.sPath, "", oRow.sType, oRow.iSize, -1, oRow.iUnpacked, oRow.sPassword != "", false
            , "duplicate removed", "duplicate of " oRow.sDuplicateOf " | " fsJoinArray(aNotes, " | "))
        sOldId := oRow.sFileId
        oRow.lRemoved := true, oRow.sDuplicateOf := "", oRow.lPending := false, oRow.sFileId := ""
        if (iGridRow := fiGridRowOf(oRow))
            oUi.lv.Delete(iGridRow)
        iDone++
        if (sOldId != "")   ; names of the same file now have one link less
            for oOther in oApp.aRows
                if (!oOther.lRemoved && oOther.sFileId = sOldId)
                    fRefreshLinks(oOther), fUpdateGridRow(oOther)
    }
    fComputeStripes()
    fApplyGrouping()   ; the titles count the files
    oUi.lv.Opt("+Redraw")
    fUpdateButtonStates()
    fSetStatus(fsLoc("sbDupDone", iDone, aErrors.Length))
    fShowErrors(aErrors, "errsDup")
    if aInfo.Length
        fShowErrors(aInfo, "infoDup")
}

; ----------------------------------------------------------------------------- Space on several selected rows
; WM_KEYDOWN: Space on the grid with several rows selected cycles: 1) toggles the focused row only,
; 2) checks every selected row, 3) unchecks them. A new selection starts again at 1. With one row
; selected, Space keeps its normal behaviour.
fOnGridKeyDown(pwParam, plParam, piMsg, phWnd) {
    if (phWnd = oUi.lv.Hwnd && pwParam = 0x71) {   ; F2: rename the one selected file (after this message)
        if (!oApp.lBusy && oUi.lv.GetCount("Selected") = 1)
            SetTimer(fRenameSelected, -1)
        return 0
    }
    if (phWnd != oUi.lv.Hwnd || pwParam != 0x20 || oApp.lBusy || oUi.lv.GetCount("Selected") < 2)
        return
    oApp.iSpaceStage := Mod(oApp.iSpaceStage, 3) + 1
    oApp.lBulkCheck := true
    if (oApp.iSpaceStage = 1) {
        if (iFocused := oUi.lv.GetNext(0, "F"))
            oUi.lv.Modify(iFocused, (SendMessage(0x102C, iFocused - 1, 0xF000, oUi.lv) >> 12) = 2 ? "-Check" : "Check")
    } else {
        iGridRow := 0
        while (iGridRow := oUi.lv.GetNext(iGridRow))
            oUi.lv.Modify(iGridRow, oApp.iSpaceStage = 2 ? "Check" : "-Check")
    }
    oApp.lBulkCheck := false
    fUpdateButtonStates()
    return 0
}

; ----------------------------------------------------------------------------- rename (F2 / context menu)
; F2 or "Rename…" in the context menu: renames the one selected file (Rafael, 2026-12-08). Only with a
; single row selected; volume sets are not renamed here. Its single-file sidecars (<name>.<ext>) are
; renamed along, and every checksum file of the folder that names the file is rewritten with the new
; name (hashes kept; sidecars keep their creation and modified dates). When the file has other hard links
; (same name or not), the script asks whether they get the new name too (each in its own folder, with
; their sidecars).
fRenameSelected(*) {
    if (oApp.lBusy || oUi.lv.GetCount("Selected") != 1)
        return
    oRow := foRowAt(oUi.lv.GetNext(0))
    oMainWin.Opt("+OwnDialogs")
    if (oRow.aParts.Length > 1) {
        fRenameVolumeSet(oRow)
        return
    }
    sOldPath := oRow.sPath, sOldName := fsFileName(sOldPath)
    if !foQueryFile(sOldPath).lExists {
        MsgBox(fsLoc("errRenameGone", sOldPath), fsLoc("appTitle"), "Iconx")
        return
    }
    sNewName := fsAskNewName(sOldName)
    if (sNewName == "" || sNewName == sOldName)
        return
    sNewPath := oRow.sFolder "\" sNewName
    ; the other names (hard links) of the same file, whatever their names: asked (Rafael, 2026-12-08)
    aLinks := []
    if (oRow.iLinks > 1)
        for sLink in faHardLinkPaths(sOldPath)
            if (sLink != sOldPath)
                aLinks.Push(sLink)
    if aLinks.Length {
        sList := ""
        for sLink in aLinks
            if (A_Index <= 8)
                sList .= "`n• " sLink
        if (aLinks.Length > 8)
            sList .= "`n• …"
        sAnswer := MsgBox(fsLoc("msgRenameLinks", aLinks.Length, sList, sNewName), fsLoc("appTitle"), "YesNoCancel Icon? Default2")
        if (sAnswer = "Cancel")
            return
        if (sAnswer = "No")
            aLinks := []
    }
    aNotes := []
    if ((sError := fsRenameWithSums(sOldPath, sNewName, aNotes)) != "") {
        MsgBox(fsLoc("errRename", sOldName, sNewName, sError), fsLoc("appTitle"), "Iconx")
        return
    }
    if (oApp.iMode = iAnyFileMode)
        fRenameInFarSums(oRow, sOldName, sNewName, aNotes)
    aRenamedLinks := []
    for sLink in aLinks {
        if ((sError := fsRenameWithSums(sLink, sNewName, aNotes)) != "")
            aNotes.Push(sLink ": " sError)
        else
            aRenamedLinks.Push(sLink)
    }
    fRenamedRow(oRow, sNewPath)
    ; rows of the grid that show a renamed link
    for sLink in aRenamedLinks
        for oOther in oApp.aRows
            if (!oOther.lRemoved && oOther.sPath = sLink)
                fRenamedRow(oOther, fsParentPath(sLink) "\" sNewName)
    fAppendLog(sOldPath, sNewPath, oRow.sType, oRow.iSize, oRow.iSize, oRow.iUnpacked, oRow.sPassword != "", false
        , "renamed", fsJoinArray(aNotes, " | "))
    fSetStatus(fsLoc(aRenamedLinks.Length ? "sbRenamedLinks" : "sbRenamed", sNewName, aRenamedLinks.Length)
        (aNotes.Length ? " — " fsJoinArray(aNotes, " | ") : ""))
    if aNotes.Length
        MsgBox(fsLoc("noteRenameProblems", fsJoinArray(aNotes, "`n")), fsLoc("appTitle"), "Icon!")
}

; Renames a whole volume set (Rafael, 2026-12-08): the new name is typed for the first volume and keeps
; its volume ending (.7z.001, .part1.rar, .rar, .zip); every part gets the new base name, with its own
; sidecars, and the set sidecar (name.7z.000.<ext>, name.rar.<ext>) and the joined name.7z sidecar follow,
; their lines rewritten. When a part cannot be renamed, the parts already renamed go back. Hard links of
; the parts are not renamed.
;   poRow - row of a volume set.
fRenameVolumeSet(poRow) {
    sOldName := fsFileName(poRow.sPath)
    sOldBase := fsArchiveBaseName(sOldName), sEnding := SubStr(sOldName, StrLen(sOldBase) + 1)
    for sPart in poRow.aParts
        if (SubStr(fsFileName(sPart), 1, StrLen(sOldBase)) != sOldBase) {   ; a part that does not share the base name
            MsgBox(fsLoc("errRenameVolumes"), fsLoc("appTitle"), "Icon!")
            return
        }
    loop {
        sNewName := fsAskNewName(sOldName)
        if (sNewName == "" || sNewName == sOldName)
            return
        if (StrLen(sNewName) > StrLen(sEnding) && SubStr(sNewName, -StrLen(sEnding)) = sEnding)
            break
        MsgBox(fsLoc("errRenameEnding", sEnding), fsLoc("appTitle"), "Icon!")
    }
    sNewBase := SubStr(sNewName, 1, StrLen(sNewName) - StrLen(sEnding))
    sOldSetBase := fsFileName(fsVolumeSetSumBase(poRow))
    sOldJoined := poRow.sKind = "7zsplit" ? fsJoinedSplitName(poRow) : ""
    aNotes := [], aDone := [], aNewParts := []
    for sPart in poRow.aParts {
        sNewPartName := sNewBase SubStr(fsFileName(sPart), StrLen(sOldBase) + 1)
        if ((sError := fsRenameWithSums(sPart, sNewPartName, aNotes)) != "") {
            ; back: the parts already renamed get their old names again
            for oDone in aDone
                fsRenameWithSums(oDone.sNew, fsFileName(oDone.sOld), [])
            MsgBox(fsLoc("errRename", fsFileName(sPart), sNewPartName, sError), fsLoc("appTitle"), "Iconx")
            return
        }
        sNewPart := poRow.sFolder "\" sNewPartName
        aDone.Push({sOld: sPart, sNew: sNewPart}), aNewParts.Push(sNewPart)
    }
    ; set sidecar and joined-name sidecar (they belong to no single part)
    aSetNames := [sOldSetBase]
    if (sOldJoined != "")
        aSetNames.Push(sOldJoined)
    for sSetName in aSetNames {
        if (sSetName = sOldName)   ; old .rar/.zip sets: the first part's own sidecar, already renamed
            continue
        sNewSetName := sNewBase SubStr(sSetName, StrLen(sOldBase) + 1)
        for sExtension in oExtensionAlgorithms {
            sOldSidecar := poRow.sFolder "\" sSetName "." sExtension
            if !FileExist(fsLongPath(sOldSidecar))
                continue
            sNewSidecar := poRow.sFolder "\" sNewSetName "." sExtension
            if oApp.oSumCache.Has(sOldSidecar)
                oApp.oSumCache.Delete(sOldSidecar)
            if (DllCall("GetFileAttributesW", "Str", fsLongPath(sNewSidecar), "UInt") != 0xFFFFFFFF && !(sSetName = sNewSetName))
                aNotes.Push(fsLoc("noteSidecarNotRenamed", fsFileName(sOldSidecar), fsLoc("errRenameExists", fsFileName(sNewSidecar))))
            else if !DllCall("MoveFileExW", "Str", fsLongPath(sOldSidecar), "Str", fsLongPath(sNewSidecar), "UInt", 0)
                aNotes.Push(fsLoc("noteSidecarNotRenamed", fsFileName(sOldSidecar), OSError(A_LastError).Message))
        }
    }
    if (sOldJoined != "") {   ; the whole name.7z line inside the checksum files
        sNewJoined := sNewBase SubStr(sOldJoined, StrLen(sOldBase) + 1)
        for sSumPath in faFolderChecksumFiles(poRow.sFolder)
            if ((sError := fsReplaceListLine(sSumPath, sOldJoined, sNewJoined, "")) != "")
                aNotes.Push(fsFileName(sSumPath) ": " sError)
    }
    sOldPath := poRow.sPath
    fRenamedRow(poRow, poRow.sFolder "\" sNewName, aNewParts)   ; the first volume (row path) got the typed name
    fAppendLog(sOldPath, poRow.sPath, poRow.sType, poRow.iSize, poRow.iSize, poRow.iUnpacked, poRow.sPassword != "", false
        , "renamed", fsJoinArray(aNotes, " | "))
    fSetStatus(fsLoc("sbRenamedSet", aNewParts.Length, sNewName) (aNotes.Length ? " — " fsJoinArray(aNotes, " | ") : ""))
    if aNotes.Length
        MsgBox(fsLoc("noteRenameProblems", fsJoinArray(aNotes, "`n")), fsLoc("appTitle"), "Icon!")
}

; Small window asking for the new name (the part before the extension selected, like Explorer).
; Returns the new name, or "" when cancelled.
;   psOldName - current file name.
fsAskNewName(psOldName) {
    oDialog := Gui("+Owner" oMainWin.Hwnd " -DPIScale -MinimizeBox", fsLoc("dlgRenameTitle"))
    oDialog.SetFont("s9", "Segoe UI")
    oDialog.AddText("x12 y12 w560", fsLoc("dlgRenameText"))
    oEdit := oDialog.AddEdit("x12 y+6 w560 r1 -Wrap", psOldName)
    oNote := oDialog.AddText("x12 y+6 w560 cRed", "")
    oOk := oDialog.AddButton("x392 y+6 w88 h26 Default", fsLoc("dlgOk"))
    oCancel := oDialog.AddButton("x+4 yp w88 h26", fsLoc("dlgCancel"))
    oState := {sName: ""}
    oOk.OnEvent("Click", fAccept)
    oCancel.OnEvent("Click", (*) => oDialog.Destroy())
    oDialog.OnEvent("Escape", (*) => oDialog.Destroy())
    hDialog := oDialog.Hwnd
    oMainWin.Opt("+Disabled")
    CUiScale.fShow(oDialog)
    ; select the name without its extension(s) (archive extensions as a whole, e.g. ".part1.rar")
    iSelect := StrLen(fsArchiveBaseName(psOldName))
    if (iSelect = StrLen(psOldName) && (iDot := InStr(psOldName, ".", , -1)) > 1)
        iSelect := iDot - 1
    oEdit.Focus()
    SendMessage(0xB1, 0, iSelect, oEdit)   ; EM_SETSEL
    WinWaitClose("ahk_id " hDialog)
    oMainWin.Opt("-Disabled")
    WinActivate("ahk_id " oMainWin.Hwnd)
    return oState.sName

    fAccept(*) {
        sName := Trim(oEdit.Value, " `t")
        if ((sProblem := fsNameProblem(sName)) != "") {
            oNote.Value := sProblem
            return
        }
        oState.sName := sName
        oDialog.Destroy()
    }
}

; Why a typed file name cannot be used on Windows ("" = it can). No RegEx (PCRE -10 safe).
;   psName - file name.
fsNameProblem(psName) {
    if (psName = "")
        return fsLoc("errNameEmpty")
    Loop Parse psName {
        if (InStr('\/:*?"<>|', A_LoopField) || Ord(A_LoopField) < 32)
            return fsLoc("errNameChar", A_LoopField = "`t" ? "Tab" : A_LoopField)
    }
    if (SubStr(psName, -1) = "." || SubStr(psName, -1) = " ")
        return fsLoc("errNameEnd")
    sStem := (iDot := InStr(psName, ".")) ? SubStr(psName, 1, iDot - 1) : psName
    sStem := RTrim(sStem, " ")
    for sReserved in ["CON", "PRN", "AUX", "NUL", "COM1", "COM2", "COM3", "COM4", "COM5", "COM6", "COM7", "COM8", "COM9"
            , "LPT1", "LPT2", "LPT3", "LPT4", "LPT5", "LPT6", "LPT7", "LPT8", "LPT9"]
        if (sStem = sReserved)
            return fsLoc("errNameReserved", sReserved)
    return ""
}

; Renames one file and its single-file sidecars, then rewrites the name in every checksum file of the
; folder that names it (hash kept, dates kept). Returns "" or the error of the file itself; problems with
; sidecars go to paNotes.
;   psOldPath - full path; psNewName - new file name (same folder); paNotes - output: notes.
fsRenameWithSums(psOldPath, psNewName, paNotes) {
    sFolder := fsParentPath(psOldPath), sOldName := fsFileName(psOldPath)
    sNewPath := sFolder "\" psNewName
    lCaseOnly := sOldName = psNewName   ; same name except letter case: same file, rename allowed
    if (!lCaseOnly && DllCall("GetFileAttributesW", "Str", fsLongPath(sNewPath), "UInt") != 0xFFFFFFFF)
        return fsLoc("errRenameExists", psNewName)
    if !DllCall("MoveFileExW", "Str", fsLongPath(psOldPath), "Str", fsLongPath(sNewPath), "UInt", 0)
        return OSError(A_LastError).Message
    ; single-file sidecars: <old name>.<ext> -> <new name>.<ext>
    for sExtension in oExtensionAlgorithms {
        sOldSidecar := psOldPath "." sExtension, sNewSidecar := sNewPath "." sExtension
        if !FileExist(fsLongPath(sOldSidecar))
            continue
        if oApp.oSumCache.Has(sOldSidecar)
            oApp.oSumCache.Delete(sOldSidecar)
        if (!lCaseOnly && DllCall("GetFileAttributesW", "Str", fsLongPath(sNewSidecar), "UInt") != 0xFFFFFFFF) {
            paNotes.Push(fsLoc("noteSidecarNotRenamed", fsFileName(sOldSidecar), fsLoc("errRenameExists", fsFileName(sNewSidecar))))
            continue
        }
        if !DllCall("MoveFileExW", "Str", fsLongPath(sOldSidecar), "Str", fsLongPath(sNewSidecar), "UInt", 0)
            paNotes.Push(fsLoc("noteSidecarNotRenamed", fsFileName(sOldSidecar), OSError(A_LastError).Message))
    }
    ; the name inside the checksum files of the folder (renamed sidecars and lists)
    for sSumPath in faFolderChecksumFiles(sFolder)
        if ((sError := fsReplaceListLine(sSumPath, sOldName, psNewName, "")) != "")
            paNotes.Push(fsFileName(sSumPath) ": " sError)
    return ""
}

; Updates a row after its file was renamed: path, checksum files (check results kept), the password
; found in the name, the Windows duplicate flags. Then redraws it.
;   poRow - row; psNewPath - new full path; paNewParts - new paths of all the volumes (sets), or "".
fRenamedRow(poRow, psNewPath, paNewParts := "") {
    sOldName := fsFileName(poRow.sPath), sNewName := fsFileName(psNewPath)
    oChecks := Map()
    for oSum in poRow.aSums
        oChecks[oSum.sAlgorithm (oSum.lSingle ? "|1" : "|0")] := oSum.sCheck
    poRow.sPath := psNewPath
    poRow.aParts := IsObject(paNewParts) ? paNewParts : [psNewPath]
    poRow.aChecksumFiles := faFolderChecksumFiles(poRow.sFolder)
    fFindSums(poRow)
    for oSum in poRow.aSums
        oSum.sCheck := oChecks.Get(oSum.sAlgorithm (oSum.lSingle ? "|1" : "|0"), "")
    ; password that came from the name: still in the new name, or kept in the list from now on
    if (poRow.sPassword != "" && InStr(poRow.sPwdSource, "srcName")) {
        poRow.sNameSuffix := ""
        for oCandidate in faNamePasswords(fsArchiveBaseName(sNewName))
            if (oCandidate.sPassword == poRow.sPassword) {
                poRow.sNameSuffix := oCandidate.sStripped
                break
            }
        if (poRow.sNameSuffix = "") {
            flAddPassword(poRow.sPassword)
            poRow.sPwdSource := flIsPresumed(poRow.sPassword) ? "srcPresumed" : "srcList"
        }
    }
    ; Windows duplicates: this name, and the rows that named the old one as their original
    if (poRow.sDuplicateOf != "" && fsWindowsDuplicateOf(sNewName) != poRow.sDuplicateOf)
        poRow.sDuplicateOf := "", poRow.lDuplicateSameFile := false
    for oOther in oApp.aRows
        if (oOther != poRow && oOther.sDuplicateOf = sOldName && oOther.sFolder = poRow.sFolder)
            oOther.sDuplicateOf := "", oOther.lDuplicateSameFile := false, fUpdateGridRow(oOther)
    fUpdateGridRow(poRow)
}

; Tells whether the built-in presumed list holds a password (case-sensitive).
flIsPresumed(psPassword) {
    for sPassword in faPresumedPasswords()
        if (sPassword == psPassword)
            return true
    return false
}

; ----------------------------------------------------------------------------- original: recycle / move / delete
; Takes files out of the way as chosen in "Original:": "recycle" (Recycle Bin), "move" (folder
; sRepackedFolder at the root of the file's volume, same relative path) or "delete" (permanently).
; Windows deletes permanently, without asking, what its bin cannot take, so "recycle" first checks the
; drive (fsRecycleBinProblem) and moves the files instead when the bin would not keep them: a file is
; never deleted permanently unless "delete" was chosen. Returns "" or an error message (files not handled
; stay where they are).
;   paPaths - full paths; psAction - "recycle", "move" or "delete"; psPasswordTag - password put in the
;   moved names ("" = none); psBaseName - archive base name (where _PASS_<password> goes); plArchive -
;   true for the archive's own volumes (notes are added), false for sidecars; paNotes - output: notes.
fsDisposeFiles(paPaths, psAction, psPasswordTag, psBaseName, plArchive, paNotes) {
    aPaths := []   ; real places: the bin and the volume root are those of the drive that holds the file
    for sPath in paPaths
        if (DllCall("GetFileAttributesW", "Str", fsLongPath(sPath), "UInt") != 0xFFFFFFFF)
            aPaths.Push(fsRealPath(sPath))
    if !aPaths.Length
        return ""
    if (psAction = "recycle") {
        iBytes := 0
        for sPath in aPaths
            iBytes += Max(0, foQueryFile(sPath).iSize)
        if ((sProblem := fsRecycleBinProblem(aPaths[1], iBytes)) = "")
            return fsRemoveFiles(aPaths, true)
        fDebug("  Recycle Bin not used: " sProblem)
        if plArchive
            paNotes.Push(sProblem)
        psAction := "move"
    }
    if (psAction = "delete")
        return fsRemoveFiles(aPaths, false)
    sTargetFolder := ""
    for sPath in aPaths {
        sTarget := ""
        if ((sError := fsMoveToRepacked(sPath, psPasswordTag, psBaseName, &sTarget, paNotes)) != "")
            return sError
        sTargetFolder := fsParentPath(sTarget)
    }
    if plArchive
        paNotes.Push(fsLoc("noteMovedTo", sTargetFolder))   ; the folder only: the log never gets passwords
    return ""
}

; Tells why the Recycle Bin of a file's drive would NOT keep piBytes more, or "" when it would:
; policy NoRecycleFiles; not a fixed drive (removable drives, also a VeraCrypt volume mounted as
; removable, network shares, optical and RAM drives have no bin); bin set to "Don't move files to the
; Recycle Bin" (NukeOnDelete); more than the bin's maximum size (Windows would delete permanently); or
; more than its free room (Windows would silently drop older items, or part of what is being recycled).
;   psPath - full path of a file on that drive; piBytes - total size to recycle.
fsRecycleBinProblem(psPath, piBytes) {
    for sHive in ["HKCU", "HKLM"] {
        iPolicy := 0
        try iPolicy := RegRead(sHive "\Software\Microsoft\Windows\CurrentVersion\Policies\Explorer", "NoRecycleFiles")
        if (iPolicy = 1)
            return fsLoc("binPolicy")
    }
    sVolume := fsVolumePath(psPath)
    if (DllCall("GetDriveTypeW", "Str", sVolume, "UInt") != 3)   ; DRIVE_FIXED
        return fsLoc("binNone", sVolume)
    ; per-volume settings: HKCU\...\BitBucket\Volume\{GUID} (NukeOnDelete, MaxCapacity in MB)
    oVolumeName := Buffer(2 * 64, 0), sKey := "", iNuke := 0, iMaxMegabytes := -1
    if DllCall("GetVolumeNameForVolumeMountPointW", "Str", sVolume, "Ptr", oVolumeName, "UInt", 64) {
        sVolumeName := StrGet(oVolumeName)   ; "\\?\Volume{GUID}\"
        iOpen := InStr(sVolumeName, "{"), iClose := InStr(sVolumeName, "}")
        if (iOpen && iClose > iOpen)
            sKey := "HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\BitBucket\Volume\" SubStr(sVolumeName, iOpen, iClose - iOpen + 1)
    }
    if (sKey != "") {
        try iNuke := RegRead(sKey, "NukeOnDelete")
        try iMaxMegabytes := RegRead(sKey, "MaxCapacity")
    }
    if (iNuke = 1)
        return fsLoc("binOff", sVolume)
    if (iMaxMegabytes >= 0)
        iMaxBytes := iMaxMegabytes * 1024 ** 2
    else {   ; never configured: Windows' default, 10 % of the first 40 GB + 5 % of the rest
        iTotal := 0
        DllCall("GetDiskFreeSpaceExW", "Str", sVolume, "Ptr", 0, "Int64*", &iTotal, "Ptr", 0)
        i40Gb := 40 * 1024 ** 3
        iMaxBytes := iTotal <= i40Gb ? iTotal // 10 : i40Gb // 10 + (iTotal - i40Gb) // 20
    }
    if (piBytes > iMaxBytes)
        return fsLoc("binTooSmall", sVolume, fsFormatBytes(piBytes), fsFormatBytes(iMaxBytes))
    oQuery := Buffer(24, 0)   ; SHQUERYRBINFO (x64): cbSize, i64Size, i64NumItems
    NumPut("UInt", 24, oQuery, 0)
    iUsed := DllCall("shell32\SHQueryRecycleBinW", "Str", sVolume, "Ptr", oQuery, "Int") = 0 ? NumGet(oQuery, 8, "Int64") : 0
    if (iUsed + piBytes > iMaxBytes)
        return fsLoc("binFull", sVolume, fsFormatBytes(piBytes), fsFormatBytes(iUsed), fsFormatBytes(iMaxBytes))
    return ""
}

; Moves a file to sRepackedFolder at the root of its volume, keeping its relative path. When a password
; is given, the name gets _PASS_<password> after the archive's base name (Rafael's pattern); a password
; that cannot go into a name (characters not allowed, or name too long) is written to
; "<moved name>.password.txt" instead. Returns "" or an error message.
;   psPath - full path; psPasswordTag - password ("" = none); psBaseName - archive base name;
;   psTarget - output: the new path; paNotes - output: notes.
fsMoveToRepacked(psPath, psPasswordTag, psBaseName, &psTarget, paNotes) {
    psTarget := ""
    sVolume := fsVolumePath(psPath)
    if (SubStr(psPath, 1, StrLen(sVolume)) != sVolume)
        sVolume := SubStr(psPath, 1, 3)
    sRelPath := SubStr(psPath, StrLen(sVolume) + 1)
    sName := fsFileName(psPath)
    lTagged := false
    if (psPasswordTag != "" && psBaseName != "" && flNameSafePassword(psPasswordTag)
            && SubStr(sName, 1, StrLen(psBaseName)) = psBaseName && StrLen(sName) + 6 + StrLen(psPasswordTag) <= 255)
        sName := psBaseName "_PASS_" psPasswordTag SubStr(sName, StrLen(psBaseName) + 1), lTagged := true
    sFolder := RTrim(sVolume, "\") "\" sRepackedFolder (InStr(sRelPath, "\") ? "\" fsParentPath(sRelPath) : "")
    if ((sError := fsCreateFolder(sFolder)) != "")
        return fsLoc("errMove", fsFileName(psPath), sError)
    sTarget := fsUniquePath(sFolder "\" sName)
    if !DllCall("MoveFileExW", "Str", fsLongPath(psPath), "Str", fsLongPath(sTarget), "UInt", 0x2 | 0x8)   ; COPY_ALLOWED | WRITE_THROUGH
        return fsLoc("errMove", fsFileName(psPath), OSError(A_LastError).Message)
    psTarget := sTarget
    if (psPasswordTag != "" && !lTagged) {
        sPasswordFile := sTarget ".password.txt"
        if (fsWriteNewTextFile(fsLongPath(sPasswordFile), psPasswordTag "`n") = "")
            paNotes.Push(fsLoc("notePasswordFile", fsFileName(sPasswordFile)))
    }
    return ""
}

; True when a password can be part of a file name (no control characters, none of \ / : * ? " < > |).
flNameSafePassword(psPassword) {
    Loop Parse psPassword
        if (Ord(A_LoopField) < 32 || InStr('\/:*?"<>|', A_LoopField))
            return false
    return true
}

; ----------------------------------------------------------------------------- hard links
; Option "Hard links:": "all" (every name follows), "skip" (several links: left alone) or "copy" (only
; this name; it becomes independent).
fsLinkMode() => ["all", "skip", "copy"][oUi.ddlHardLinks.Value]

; Reads a file's link count and identity (volume serial + file index) through a handle (links not
; followed, online-only files not downloaded). Returns {lOk, iLinks, sId, lSymlink}; iLinks 1 and sId "" when unreadable.
;   psPath - full path without the \\?\ prefix.
foLinkInfo(psPath) {
    oInfo := {lOk: false, iLinks: 1, sId: "", lSymlink: false}
    ; FILE_READ_ATTRIBUTES, share all, OPEN_EXISTING, BACKUP_SEMANTICS | OPEN_REPARSE_POINT
    hFileHandle := DllCall("CreateFileW", "Str", fsLongPath(psPath), "UInt", 0x80, "UInt", 7, "Ptr", 0, "UInt", 3, "UInt", 0x02200000, "Ptr", 0, "Ptr")
    if (hFileHandle = -1)
        return oInfo
    oFileInfo := Buffer(52, 0)   ; BY_HANDLE_FILE_INFORMATION
    if DllCall("GetFileInformationByHandle", "Ptr", hFileHandle, "Ptr", oFileInfo) {
        oInfo.lOk := true
        oInfo.lSymlink := (NumGet(oFileInfo, 0, "UInt") & 0x400) && flIsLink(psPath)
        oInfo.iLinks := NumGet(oFileInfo, 40, "UInt")
        oInfo.sId := Format("{:08X}-{:08X}{:08X}", NumGet(oFileInfo, 28, "UInt"), NumGet(oFileInfo, 44, "UInt"), NumGet(oFileInfo, 48, "UInt"))
    }
    DllCall("CloseHandle", "Ptr", hFileHandle)
    return oInfo
}

; Refreshes a row's link data: iLinks (largest count among its volumes), sFileId and lSymlink (first volume).
fRefreshLinks(poRow) {
    poRow.iLinks := 1, poRow.sFileId := "", poRow.lSymlink := false
    for sPart in poRow.aParts {
        oInfo := foLinkInfo(sPart)
        poRow.iLinks := Max(poRow.iLinks, oInfo.iLinks)
        if (sPart = poRow.sPath)
            poRow.sFileId := oInfo.sId, poRow.lSymlink := oInfo.lSymlink
    }
}

; Returns every name (full path) of a file, the given one included; [psPath] when they cannot be read
; (FindFirstFileNameW works on local NTFS). The names come relative to the volume, whose root (drive
; letter or mount folder) is put back in front.
;   psPath - full path without the \\?\ prefix.
faHardLinkPaths(psPath) {
    sVolume := RTrim(fsVolumePath(psPath), "\")
    iChars := 32768
    oName := Buffer(iChars * 2, 0), iLength := iChars
    hFind := DllCall("FindFirstFileNameW", "Str", fsLongPath(psPath), "UInt", 0, "UInt*", &iLength, "Ptr", oName, "Ptr")
    if (hFind = -1)
        return [psPath]
    aPaths := []
    sRealPath := fsRealPath(psPath)
    loop {
        sName := sVolume StrGet(oName)
        aPaths.Push(sName = sRealPath ? psPath : fsScannedPath(sName))
        iLength := iChars
        if !DllCall("FindNextFileNameW", "Ptr", hFind, "UInt*", &iLength, "Ptr", oName)
            break
    }
    DllCall("FindClose", "Ptr", hFind)
    return aPaths.Length ? aPaths : [psPath]
}

; ----------------------------------------------------------------------------- symbolic links and junctions
; What a file or folder path leads to, links followed (nothing is downloaded): {lOk, sId, sRealPath, iSize, iAttr}.
; lGone = Windows says that the target does not exist (not merely that it cannot be opened).
; sId = volume serial + file index ("" when the drive gives none); sRealPath "" when it has no drive letter or
; share path.
;   psPath - full path without the \\?\ prefix.
foLinkTarget(psPath) {
    oTarget := {lOk: false, lGone: false, sId: "", sRealPath: "", iSize: 0, iAttr: 0}
    sLongPath := fsLongPath(psPath)
    if (SubStr(sLongPath, -1) = ":")   ; drive root
        sLongPath .= "\"
    ; FILE_READ_ATTRIBUTES, share all, OPEN_EXISTING, BACKUP_SEMANTICS | OPEN_NO_RECALL
    hFileHandle := DllCall("CreateFileW", "Str", sLongPath, "UInt", 0x80, "UInt", 7, "Ptr", 0, "UInt", 3, "UInt", 0x02100000, "Ptr", 0, "Ptr")
    if (hFileHandle = -1) {
        oTarget.lGone := A_LastError = 2 || A_LastError = 3   ; ERROR_FILE_NOT_FOUND, ERROR_PATH_NOT_FOUND
        return oTarget
    }
    oFileInfo := Buffer(52, 0)   ; BY_HANDLE_FILE_INFORMATION
    if DllCall("GetFileInformationByHandle", "Ptr", hFileHandle, "Ptr", oFileInfo) {
        oTarget.lOk := true, oTarget.iAttr := NumGet(oFileInfo, 0, "UInt")
        oTarget.iSize := (NumGet(oFileInfo, 32, "UInt") << 32) | NumGet(oFileInfo, 36, "UInt")
        if (NumGet(oFileInfo, 44, "UInt") || NumGet(oFileInfo, 48, "UInt"))
            oTarget.sId := Format("{:08X}-{:08X}{:08X}", NumGet(oFileInfo, 28, "UInt"), NumGet(oFileInfo, 44, "UInt"), NumGet(oFileInfo, 48, "UInt"))
    }
    oPath := Buffer(2 * 32768, 0)
    iLength := DllCall("GetFinalPathNameByHandleW", "Ptr", hFileHandle, "Ptr", oPath, "UInt", 32768, "UInt", 0, "UInt")
    if (iLength && iLength < 32768) {
        sPath := StrGet(oPath)
        sPath := SubStr(sPath, 1, 8) = "\\?\UNC\" ? "\\" SubStr(sPath, 9) : SubStr(sPath, 1, 4) = "\\?\" ? SubStr(sPath, 5) : sPath
        oTarget.sRealPath := RTrim(sPath, "\")
    }
    DllCall("CloseHandle", "Ptr", hFileHandle)
    return oTarget
}

; Tells whether what a path leads to is out of every scanned folder ("Ignore links outside the base path"). A target
; that cannot be opened (broken link, missing file, no permission) is judged by the place written in the link, or
; by the nearest folder above that can be opened.
;   psPath - full path without the \\?\ prefix; piDepth - steps already taken (links in a loop end as "inside").
flLeadsOutside(psPath, piDepth := 0) {
    if (piDepth > 60)
        return false
    lKnown := false
    for oRoot in oApp.aRoots {
        if (psPath = oRoot.sPath)
            return false
        lKnown := lKnown || oRoot.sRealPath != ""
    }
    if (lKnown && (sRealPath := foLinkTarget(psPath).sRealPath) != "") {
        for oRoot in oApp.aRoots
            if (oRoot.sRealPath != "" && flIsInFolder(sRealPath, oRoot.sRealPath))
                return false
        return true
    }
    if ((sTarget := fsLinkText(psPath)) != "")
        return flLeadsOutside(sTarget, piDepth + 1)
    sParent := fsParentPath(psPath)
    if (sParent = psPath || sParent = "" || sParent = "\" || SubStr(psPath, 1, 11) = "\\?\Volume{")
        return true   ; reached the top without meeting the scanned folder
    return flLeadsOutside(sParent, piDepth + 1)
}

; flLeadsOutside for the folder of a listed file, each folder looked up once (fForgetOutsideFolders starts again).
; A folder that is itself written out of the scanned folder ("..\x" in a list) is not there because of a link: false.
;   psFolder - full path without the \\?\ prefix.
flFolderLeadsOutside(psFolder) {
    if (fsRootOf(psFolder) = "")
        return false
    if !oApp.oOutsideFolders.Has(psFolder)
        oApp.oOutsideFolders[psFolder] := flLeadsOutside(psFolder)
    return oApp.oOutsideFolders[psFolder]
}

fForgetOutsideFolders() {
    oApp.oOutsideFolders := Map(), oApp.oOutsideFolders.CaseSense := false
}

; Place written in a symbolic link or junction, as a full path without the \\?\ prefix (it may not exist); "" when the
; path is not a link or cannot be read (WSL links included). A volume without a letter stays "\\?\Volume{...}\...".
;   psPath - full path without the \\?\ prefix.
fsLinkText(psPath) {
    ; FILE_READ_ATTRIBUTES, share all, OPEN_EXISTING, BACKUP_SEMANTICS | OPEN_REPARSE_POINT
    hLink := DllCall("CreateFileW", "Str", fsLongPath(psPath), "UInt", 0x80, "UInt", 7, "Ptr", 0, "UInt", 3, "UInt", 0x02200000, "Ptr", 0, "Ptr")
    if (hLink = -1)
        return ""
    oData := Buffer(16384, 0)   ; REPARSE_DATA_BUFFER
    lRead := DllCall("DeviceIoControl", "Ptr", hLink, "UInt", 0x900A8, "Ptr", 0, "UInt", 0, "Ptr", oData, "UInt", oData.Size, "UInt*", &iBytes := 0, "Ptr", 0)   ; FSCTL_GET_REPARSE_POINT
    DllCall("CloseHandle", "Ptr", hLink)
    iTag := lRead ? NumGet(oData, 0, "UInt") : 0
    if (iTag != 0xA0000003 && iTag != 0xA000000C)
        return ""
    iNames := iTag = 0xA000000C ? 20 : 16   ; a symlink has a Flags field before its names
    sTarget := StrGet(oData.Ptr + iNames + NumGet(oData, 8, "UShort"), NumGet(oData, 10, "UShort") // 2, "UTF-16")
    if (iTag = 0xA000000C && (NumGet(oData, 16, "UInt") & 1)) {   ; relative: from the real folder of the link
        sFolder := fsParentPath(psPath)
        if ((sRealFolder := foLinkTarget(sFolder).sRealPath) != "")
            sFolder := sRealFolder
        if (SubStr(sTarget, 1, 1) = "\")   ; from the root of the drive or share
            sFolder := (iShareLength := fiShareRootLength(sFolder)) ? SubStr(sFolder, 1, iShareLength) : SubStr(sFolder, 1, 2)
        sTarget := sFolder "\" LTrim(sTarget, "\")
    } else if (SubStr(sTarget, 1, 8) = "\??\UNC\")
        sTarget := "\\" SubStr(sTarget, 9)
    else if (SubStr(sTarget, 1, 11) = "\??\Volume{")
        return "\\?\" SubStr(sTarget, 5)
    else if (SubStr(sTarget, 1, 4) = "\??\")
        sTarget := SubStr(sTarget, 5)
    return RTrim(fsFullPath(sTarget), "\")
}

; Tells whether a path is itself a symbolic link (also a WSL one) or a junction.
;   psPath - full path without the \\?\ prefix.
flIsLink(psPath) {
    oData := Buffer(592, 0)   ; WIN32_FIND_DATAW
    hFind := DllCall("FindFirstFileExW", "Str", fsLongPath(psPath), "Int", 1, "Ptr", oData, "Int", 0, "Ptr", 0, "UInt", 0, "Ptr")
    if (hFind = -1)
        return false
    DllCall("FindClose", "Ptr", hFind)
    iReparseTag := (NumGet(oData, 0, "UInt") & 0x400) ? NumGet(oData, 36, "UInt") : 0
    return iReparseTag = 0xA0000003 || iReparseTag = 0xA000000C || iReparseTag = 0xA000001D
}

; Real place of a path the scan reached through a linked folder (other paths unchanged). Only folders are
; resolved: a file symlink stays the link, so that taking it away never touches its target.
;   psPath - full path without the \\?\ prefix.
fsRealPath(psPath) {
    iBest := 0, sResult := psPath
    for oLink in oApp.aLinkFolders
        if (StrLen(oLink.sPath) > iBest && flIsInFolder(psPath, oLink.sPath))
            iBest := StrLen(oLink.sPath), sResult := oLink.sRealPath SubStr(psPath, iBest + 1)
    return sResult
}

; The opposite of fsRealPath: a real path as the scan shows it (paths inside the scanned folder unchanged).
;   psPath - full path without the \\?\ prefix.
fsScannedPath(psPath) {
    if (fsRootOf(psPath) != "")
        return psPath
    iBest := 0, sResult := psPath
    for oLink in oApp.aLinkFolders
        if (StrLen(oLink.sRealPath) > iBest && flIsInFolder(psPath, oLink.sRealPath))
            iBest := StrLen(oLink.sRealPath), sResult := oLink.sPath SubStr(psPath, iBest + 1)
    return sResult
}

; Root of the volume holding a path, without the \\?\ prefix and with a trailing backslash: "E:\",
; a mount folder "C:\Mount\Disk\", or "\\server\share\".
;   psPath - full path without the \\?\ prefix.
fsVolumePath(psPath) {
    psPath := fsRealPath(psPath)
    oRoot := Buffer(2 * 32768, 0)
    if !DllCall("GetVolumePathNameW", "Str", fsLongPath(psPath), "Ptr", oRoot, "UInt", 32768)
        && !(StrLen(psPath) < 260 && DllCall("GetVolumePathNameW", "Str", psPath, "Ptr", oRoot, "UInt", 32768))
        return SubStr(psPath, 2, 1) = ":" ? SubStr(psPath, 1, 3) : psPath "\"
    sRoot := StrGet(oRoot)
    sRoot := SubStr(sRoot, 1, 8) = "\\?\UNC\" ? "\\" SubStr(sRoot, 9) : SubStr(sRoot, 1, 4) = "\\?\" ? SubStr(sRoot, 5) : sRoot
    return SubStr(sRoot, -1) = "\" ? sRoot : sRoot "\"
}

; The row selected in the grid (else the focused one), or "".
foSelectedRow() {
    iGridRow := oUi.lv.GetNext(0)
    if !iGridRow
        iGridRow := oUi.lv.GetNext(0, "F")
    return iGridRow ? foRowAt(iGridRow) : ""
}

; "Hard links…" button (removed in 1.3.4; the right-click menu lists the links): shows the link count of the selected archive and is enabled when it has several.
fUpdateLinksButton() {
    if !oUi.HasOwnProp("btnLinks")
        return
    oRow := foSelectedRow()
    iLinks := IsObject(oRow) ? oRow.iLinks : 0
    oUi.btnLinks.Text := iLinks > 1 ? fsLoc("btnLinksCount", iLinks) : fsLoc("btnLinks")
    oUi.btnLinks.Enabled := !oApp.lBusy && iLinks > 1
}

; Lists every path of an archive's hard links (each volume of a set) in a message box.
;   poRow - the row ("" = nothing).
fShowHardLinks(poRow) {
    if !IsObject(poRow)
        return
    fRefreshLinks(poRow)
    fUpdateLinksButton()
    lSet := poRow.aParts.Length > 1
    sText := ""
    for iPart, sPart in poRow.aParts {
        iLinks := foLinkInfo(sPart).iLinks
        if lSet
            sText .= (sText = "" ? "" : "`n`n") fsLoc("linksPart", iPart, fsFileName(sPart)) "`n"
        if (iLinks <= 1) {
            sText .= (lSet ? "   " : "") fsLoc("linksSingle")
            continue
        }
        sText .= (lSet ? "   " : "") fsLoc("linksTitle", fsFileName(sPart), iLinks)
        aNames := faHardLinkPaths(sPart)
        if (aNames.Length <= 1) {
            sText .= "`n   " fsLoc("linksUnreadable")
            continue
        }
        for sName in aNames
            sText .= "`n• " sName (sName = sPart ? "   " fsLoc("linksThis") : "")
    }
    oMainWin.Opt("+OwnDialogs")
    MsgBox(sText "`n`n" fsLoc("linksCopyHint"), fsLoc("appTitle"), "Iconi")
}

; Other names (hard links) of an archive's volumes, read before the original goes away.
; Returns {aPrimary: other names of the first volume, aParts: other names of the other volumes}.
foLinkPlan(poRow) {
    oPlan := {aPrimary: [], aParts: []}
    for sPart in poRow.aParts {
        if (foLinkInfo(sPart).iLinks <= 1)
            continue
        for sName in faHardLinkPaths(sPart) {
            if (sName = sPart)
                continue
            if (sPart = poRow.sPath)
                oPlan.aPrimary.Push(sName)
            else
                oPlan.aParts.Push(sName)
        }
    }
    return oPlan
}

; "All links follow" after a recompression: where each other name of the original was, a hard link of
; the new archive takes its place (named like that name, with .7z; same name as the new archive when the
; old names were equal) and the old name is removed. The original's data survives in the Recycle Bin or
; the moved copy (unless it was deleted). Other volumes of a set are removed from the folders that got
; the new archive. Returns Map(old name -> new link).
;   psNewPath - the new archive; psOldName - the original's file name; poPlan - foLinkPlan result;
;   paNotes - output: notes.
foRelinkNew(psNewPath, psOldName, poPlan, paNotes) {
    oDone := Map(), oDone.CaseSense := false
    oFolders := Map(), oFolders.CaseSense := false
    sNewName := fsFileName(psNewPath)
    for sOther in poPlan.aPrimary {
        sFolder := fsParentPath(sOther), sOtherName := fsFileName(sOther)
        sTargetName := sOtherName = psOldName ? sNewName : fsArchiveBaseName(sOtherName) "." fsExtension(sNewName, 2)
        ; the old name is moved aside first (it may equal the new one), put back if the link fails
        sAside := sOther ".repack-" A_TickCount ".old"
        if !DllCall("MoveFileExW", "Str", fsLongPath(sOther), "Str", fsLongPath(sAside), "UInt", 0) {
            paNotes.Push(fsLoc("noteRelinkFailed", sOther, OSError(A_LastError).Message))
            continue
        }
        sTarget := fsUniquePath(sFolder "\" sTargetName)
        if !DllCall("CreateHardLinkW", "Str", fsLongPath(sTarget), "Str", fsLongPath(psNewPath), "Ptr", 0) {
            sError := OSError(A_LastError).Message
            DllCall("MoveFileExW", "Str", fsLongPath(sAside), "Str", fsLongPath(sOther), "UInt", 0)
            paNotes.Push(fsLoc("noteRelinkFailed", sOther, sError))
            continue
        }
        fsDeleteTree(sAside)
        oDone[sOther] := sTarget, oFolders[sFolder] := true
        fDebug("  re-linked " sOther " -> " sTarget)
    }
    for sOther in poPlan.aParts
        if oFolders.Has(fsParentPath(sOther))
            fsDeleteTree(sOther)
    if oDone.Count
        paNotes.Push(fsLoc("noteRelinked", oDone.Count))
    return oDone
}

; After a recompression, updates the other rows that were names of the same original: re-linked ones
; now show the new archive (inspected again); the others get their link count refreshed.
;   psOldId - file identity of the original; poRow - the recompressed row; poRelinked - foRelinkNew
;   result; poOptions - run options.
fUpdateSiblingRows(psOldId, poRow, poRelinked, poOptions) {
    if (psOldId = "")
        return
    for oOther in oApp.aRows {
        if (oOther = poRow || oOther.lRemoved || oOther.sFileId != psOldId)
            continue
        if poRelinked.Has(oOther.sPath) {
            sNewPath := poRelinked[oOther.sPath]
            oOther.sPath := sNewPath, oOther.aParts := [sNewPath], oOther.sKind := poOptions.oProfile.sType, oOther.sNameSuffix := ""
            oOther.sFolder := fsParentPath(sNewPath)
            oInfo := foQueryFile(sNewPath)
            oOther.iSize := oInfo.iSize, oOther.tModified := oInfo.tModifiedFiletime, oOther.iAttr := oInfo.iAttr
            oOther.aChecksumFiles := faFolderChecksumFiles(oOther.sFolder)
            oOther.sRepackPassword := poOptions.sNewPassword
            fResetRow(oOther)
            fInspectRow(oOther, {lInclFolders: poOptions.lInclFolders, lIntegrity: false, lVerifyInternal: false, lVerifyExternal: false})
            oOther.sJob := ["stjRelinked"]
        }
        fRefreshLinks(oOther)
        fUpdateGridRow(oOther)
    }
}

; ----------------------------------------------------------------------------- hard links: independent copy (from TimestampSync)
; Replaces one name of a multi-link file with an identical, independent copy of that same destination
; file (not of the source): data, alternate data streams, extended attributes, permissions, attributes
; and the three dates. The other hardlinks keep pointing to the original file, with their dates
; untouched. Returns "" on success, "noowner" (explicit permissions copied, owner not: needs
; administrator rights), "nosecurity" (the copy kept the folder's inherited permissions) or an error.
;   psPathLong - full long path of the destination file.
fsBreakHardlink(psPathLong) {
    sCopyPath := psPathLong ".repack-" A_TickCount ".tmp"
    if ((sError := fsBackupCopy(psPathLong, sCopyPath)) != "") {
        DllCall("SetFileAttributesW", "Str", sCopyPath, "UInt", 0x80)
        DllCall("DeleteFileW", "Str", sCopyPath)
        return sError
    }
    sResult := fsCopySecurity(psPathLong, sCopyPath)
    sError := fsReplaceName(sCopyPath, psPathLong)
    if (sError != "") {
        DllCall("SetFileAttributesW", "Str", sCopyPath, "UInt", 0x80)   ; clears read-only so it can be deleted
        DllCall("DeleteFileW", "Str", sCopyPath)
        return sError
    }
    return sResult
}

; Copies a file with BackupRead/BackupWrite (data, alternate data streams and extended attributes; the
; permissions are copied separately by fsCopySecurity), then its attributes and its three dates.
; Returns "" or an error message.
;   psSourcePath - full long path of the file to copy; psCopyPath - full long path of the new file
;   (must not exist).
fsBackupCopy(psSourcePath, psCopyPath) {
    ; GENERIC_READ | READ_CONTROL, BACKUP_SEMANTICS
    hSourceHandle := DllCall("CreateFileW", "Str", psSourcePath, "UInt", 0x80000000 | 0x20000, "UInt", 7, "Ptr", 0, "UInt", 3
        , "UInt", 0x02000000, "Ptr", 0, "Ptr")
    if (hSourceHandle = -1)
        return OSError(A_LastError).Message
    ; GENERIC_WRITE | FILE_WRITE_ATTRIBUTES, CREATE_NEW, BACKUP_SEMANTICS
    hCopyHandle := DllCall("CreateFileW", "Str", psCopyPath, "UInt", 0x40000000 | 0x100, "UInt", 0, "Ptr", 0, "UInt", 1
        , "UInt", 0x02000000, "Ptr", 0, "Ptr")
    if (hCopyHandle = -1) {
        iLastError := A_LastError
        DllCall("CloseHandle", "Ptr", hSourceHandle)
        return OSError(iLastError).Message
    }
    oChunk := Buffer(1024 * 1024), hReadContext := 0, hWriteContext := 0, sError := ""
    loop {
        iBytesRead := 0, iBytesWritten := 0
        if !DllCall("BackupRead", "Ptr", hSourceHandle, "Ptr", oChunk, "UInt", oChunk.Size, "UInt*", &iBytesRead, "Int", 0, "Int", 0, "Ptr*", &hReadContext) {
            sError := OSError(A_LastError).Message
            break
        }
        if (iBytesRead = 0)
            break
        if !DllCall("BackupWrite", "Ptr", hCopyHandle, "Ptr", oChunk, "UInt", iBytesRead, "UInt*", &iBytesWritten, "Int", 0, "Int", 0, "Ptr*", &hWriteContext) {
            sError := OSError(A_LastError).Message
            break
        }
    }
    ; releases the backup contexts (bAbort = TRUE)
    DllCall("BackupRead", "Ptr", hSourceHandle, "Ptr", 0, "UInt", 0, "UInt*", &iBytesRead, "Int", 1, "Int", 0, "Ptr*", &hReadContext)
    DllCall("BackupWrite", "Ptr", hCopyHandle, "Ptr", 0, "UInt", 0, "UInt*", &iBytesWritten, "Int", 1, "Int", 0, "Ptr*", &hWriteContext)
    if (sError = "") {   ; same three dates as the original (set after all writes)
        oCreated := Buffer(8), oAccessed := Buffer(8), oModified := Buffer(8)
        if (!DllCall("GetFileTime", "Ptr", hSourceHandle, "Ptr", oCreated, "Ptr", oAccessed, "Ptr", oModified)
            || !DllCall("SetFileTime", "Ptr", hCopyHandle, "Ptr", oCreated, "Ptr", oAccessed, "Ptr", oModified))
            sError := OSError(A_LastError).Message
    }
    DllCall("CloseHandle", "Ptr", hSourceHandle), DllCall("CloseHandle", "Ptr", hCopyHandle)
    if (sError = "") {   ; settable attributes: read-only, hidden, system, archive, temporary, offline, not indexed
        iAttributes := DllCall("GetFileAttributesW", "Str", psSourcePath, "UInt")
        if (iAttributes != 0xFFFFFFFF && !DllCall("SetFileAttributesW", "Str", psCopyPath, "UInt", iAttributes & 0x31A7))
            sError := OSError(A_LastError).Message
    }
    return sError
}

; Copies owner, group and permissions from one file to another with SetNamedSecurityInfo, which keeps
; the explicit ACEs and recomputes the inherited ones from the new file's folder (like Explorer does);
; a protected DACL (inheritance off) stays protected. Returns "" (all copied), "noowner" (permissions
; copied, owner/group not: needs administrator rights) or "nosecurity" (nothing copied: the file keeps
; the permissions inherited from its folder).
;   psSourcePath/psCopyPath - full long paths of the original file and of its copy.
fsCopySecurity(psSourcePath, psCopyPath) {
    hOwnerSid := 0, hGroupSid := 0, hDacl := 0, hDescriptor := 0
    ; SE_FILE_OBJECT = 1; OWNER | GROUP | DACL = 0x7
    if DllCall("advapi32\GetNamedSecurityInfoW", "Str", psSourcePath, "Int", 1, "UInt", 0x7
        , "Ptr*", &hOwnerSid, "Ptr*", &hGroupSid, "Ptr*", &hDacl, "Ptr", 0, "Ptr*", &hDescriptor, "UInt")
        return "nosecurity"
    iControl := 0, iRevision := 0
    DllCall("advapi32\GetSecurityDescriptorControl", "Ptr", hDescriptor, "UShort*", &iControl, "UInt*", &iRevision)
    ; SE_DACL_PROTECTED (0x1000) -> PROTECTED_DACL_SECURITY_INFORMATION, else UNPROTECTED (inherits from folder)
    iDaclMode := (iControl & 0x1000) ? 0x80000000 : 0x20000000
    sResult := ""
    if DllCall("advapi32\SetNamedSecurityInfoW", "Str", psCopyPath, "Int", 1, "UInt", 0x7 | iDaclMode
        , "Ptr", hOwnerSid, "Ptr", hGroupSid, "Ptr", hDacl, "Ptr", 0, "UInt") {
        ; owner/group usually need administrator rights: try the permissions alone
        sResult := DllCall("advapi32\SetNamedSecurityInfoW", "Str", psCopyPath, "Int", 1, "UInt", 0x4 | iDaclMode
            , "Ptr", 0, "Ptr", 0, "Ptr", hDacl, "Ptr", 0, "UInt") ? "nosecurity" : "noowner"
    }
    DllCall("LocalFree", "Ptr", hDescriptor)
    return sResult
}

; Renames psCopyPath over psTargetPath (same folder), replacing that name only: other hardlinks of the
; old file are not affected. A read-only target is replaced without touching its attribute when
; Windows supports it (FileRenameInfoEx, Windows 10 1709+ on NTFS). Returns "" or an error message.
;   psCopyPath/psTargetPath - full long paths (\\?\ form).
fsReplaceName(psCopyPath, psTargetPath) {
    ; DELETE | FILE_READ_ATTRIBUTES | SYNCHRONIZE, BACKUP_SEMANTICS | OPEN_REPARSE_POINT
    hCopyHandle := DllCall("CreateFileW", "Str", psCopyPath, "UInt", 0x10000 | 0x80 | 0x100000, "UInt", 7, "Ptr", 0, "UInt", 3
        , "UInt", 0x02200000, "Ptr", 0, "Ptr")
    if (hCopyHandle = -1)
        return OSError(A_LastError).Message
    sNativeTarget := "\??\" SubStr(psTargetPath, 5)   ; "\\?\C:\x" -> "\??\C:\x" (NT path for the rename)
    iNameBytes := StrLen(sNativeTarget) * 2
    oRenameInfo := Buffer(24 + iNameBytes + 2, 0)   ; FILE_RENAME_INFO: Flags, RootDirectory, FileNameLength, FileName
    NumPut("UInt", 0x1 | 0x2 | 0x40, oRenameInfo, 0)   ; REPLACE_IF_EXISTS | POSIX_SEMANTICS | IGNORE_READONLY_ATTRIBUTE
    NumPut("UInt", iNameBytes, oRenameInfo, 16)
    StrPut(sNativeTarget, oRenameInfo.Ptr + 20, "UTF-16")
    lSucceeded := DllCall("SetFileInformationByHandle", "Ptr", hCopyHandle, "Int", 22, "Ptr", oRenameInfo, "UInt", oRenameInfo.Size)   ; FileRenameInfoEx
    iLastError := A_LastError
    DllCall("CloseHandle", "Ptr", hCopyHandle)
    if (lSucceeded)
        return ""
    ; older Windows/file systems: plain replace, only possible when the target is not read-only
    iTargetAttributes := DllCall("GetFileAttributesW", "Str", psTargetPath, "UInt")
    if (iTargetAttributes != 0xFFFFFFFF && (iTargetAttributes & 0x1))
        return fsLoc("errReadOnlyReplace") " (" OSError(iLastError).Message ")"
    return DllCall("MoveFileExW", "Str", psCopyPath, "Str", psTargetPath, "UInt", 0x1 | 0x8) ? "" : OSError(A_LastError).Message   ; REPLACE_EXISTING | WRITE_THROUGH
}

; Free bytes for the caller on the volume of a path (-1 when unknown).
fiFreeBytes(psPath) {
    iFree := 0
    sFolder := RTrim(psPath, "\")
    while (DllCall("GetFileAttributesW", "Str", fsApiPath(sFolder), "UInt") = 0xFFFFFFFF && fsParentPath(sFolder) != sFolder)
        sFolder := fsParentPath(sFolder)
    sDir := fsApiPath(sFolder)
    if (SubStr(sDir, -1) != "\")
        sDir .= "\"
    return DllCall("GetDiskFreeSpaceExW", "Str", sDir, "Int64*", &iFree, "Ptr", 0, "Ptr", 0) ? iFree : -1
}

; Volume root of a path ("C:\", "\\server\share\", a mount folder...), used to add up reservations.
fsVolumeRoot(psPath) {
    oRoot := Buffer(2 * 1024, 0)
    psPath := fsRealPath(psPath)
    sFolder := RTrim(psPath, "\")
    while (DllCall("GetFileAttributesW", "Str", fsApiPath(sFolder), "UInt") = 0xFFFFFFFF && fsParentPath(sFolder) != sFolder)
        sFolder := fsParentPath(sFolder)
    if DllCall("GetVolumePathNameW", "Str", sFolder, "Ptr", oRoot, "UInt", 1024)
        return StrLower(StrGet(oRoot))
    return StrLower(SubStr(psPath, 1, 3))
}

; Available physical memory in bytes.
fiAvailableMemory() {
    oStatus := Buffer(64, 0)                      ; MEMORYSTATUSEX
    NumPut("UInt", 64, oStatus, 0)
    DllCall("GlobalMemoryStatusEx", "Ptr", oStatus)
    return NumGet(oStatus, 16, "Int64")
}

; =============================================================================
;  Signed files and documents (modes 2-4): signature date and metadata/document date
; =============================================================================
; Reads one file of modes 2-4 into its row: tSigned/sSigKind (signature date: oldest timestamp, else
; oldest signing time), iSignatures, the metadata/document date in tNewestFiles = tNewestAll (newest
; valid one, else the creation-date fallback) with sMetaKind, and lInvalid + sError when the file is not
; what its extension says. Nothing is validated cryptographically.
;   poRow - row (sKind = reader kind, see aModeTypes).
fInspectSigned(poRow) {
    poRow.sType := StrUpper(fsExtension(fsFileName(poRow.sPath), 2))
    oTimes := {aStamps: [], aSigning: [], iSignatures: 0, aMeta: [], aMetaFallback: []}
    if (poRow.sKind = "auto")   ; extra extension: the reader is chosen by the content
        poRow.sKind := fsSniffSignedKind(poRow.sPath)
    switch poRow.sKind {
        case "pe": fReadPeSignature(poRow, oTimes)
        case "ps": fReadScriptSignature(poRow, oTimes)
        case "cat": fReadDerFileSignature(poRow, oTimes)
        case "cab":
            if flReadCabSignature(poRow, oTimes)
                flReadPackage(poRow, "cab", oTimes)
        case "msi", "ole": flReadPackage(poRow, "compound", oTimes)
        case "appx", "apk", "ooxml", "odf": flReadPackage(poRow, "zip", oTimes)
        case "pdf": fReadPdf(poRow, oTimes)
    }
    ; Windows' own extraction (SIP) when the reader found no signature: MSI, CAB/MSU, AppX, PowerShell
    if (!oTimes.iSignatures && !poRow.lInvalid && InStr(",msi,cab,appx,ps,", "," poRow.sKind ","))
        fCryptQuerySignature(poRow, oTimes)
    fPickSignatureDate(poRow, oTimes)
    tMeta := 0, sMetaKind := ""
    for aList in [oTimes.aMeta, oTimes.aMetaFallback] {
        for aTime in aList
            if (flPlausibleTime(aTime[1]) && aTime[1] > tMeta)
                tMeta := aTime[1], sMetaKind := aTime[2]
        if tMeta
            break
    }
    poRow.tNewestFiles := tMeta, poRow.tNewestAll := tMeta, poRow.sMetaKind := sMetaKind
    fDebug("  signed file: kind " poRow.sKind " | signatures " oTimes.iSignatures " | timestamps " oTimes.aStamps.Length
        . " | signing times " oTimes.aSigning.Length " | metadata dates " oTimes.aMeta.Length "+" oTimes.aMetaFallback.Length
        . " | signature date " fsFileTimeToText(poRow.tSigned, false) " " poRow.sSigKind " | metadata date " fsFileTimeToText(tMeta, false) " " sMetaKind
        . (poRow.lInvalid ? " | INVALID" : ""))
}

; Signature date of a row: the oldest timestamp, else the oldest signing time (tSigned, sSigKind, iSignatures).
;   poRow - row; poTimes - dates collected by the signature readers.
fPickSignatureDate(poRow, poTimes) {
    poRow.iSignatures := poTimes.iSignatures
    for aList in [poTimes.aStamps, poTimes.aSigning] {
        for aTime in aList
            if (flPlausibleTime(aTime[1]) && (!poRow.tSigned || aTime[1] < poRow.tSigned))
                poRow.tSigned := aTime[1], poRow.sSigKind := aTime[2]
        if poRow.tSigned
            break
    }
}

; Signature date of a self-extracting archive (mode 1). The reader gets a stand-in row: the size must be the
; .exe's own (a row holds the total of its volumes), and a damaged certificate table is not an archive error.
;   poRow - row with sKind "sfx".
fReadSfxSignature(poRow) {
    oTimes := {aStamps: [], aSigning: [], iSignatures: 0, aMeta: [], aMetaFallback: []}
    fReadPeSignature({sPath: poRow.sPath, iSize: foQueryFile(poRow.sPath).iSize, sType: "", sError: "", lInvalid: false}, oTimes)
    fPickSignatureDate(poRow, oTimes)
    fDebug("  self-extracting: signatures " poRow.iSignatures " | signature date " fsFileTimeToText(poRow.tSigned, false) " " poRow.sSigKind)
}

; Marks a row as an invalid/damaged file (red in the grid; "Hide invalid" hides it).
fMarkInvalid(poRow, xError) {
    poRow.sError := xError, poRow.lInvalid := true
}

; PE (EXE, DLL, SYS, EFI…): checks the MZ/PE headers and walks every PKCS #7 entry of the certificate
; table (security data directory; its "address" is a file offset). Unsigned files simply have no date.
fReadPeSignature(poRow, poTimes) {
    hFile := fhOpenForRead(fsLongPath(poRow.sPath))
    if (hFile = -1) {
        poRow.sError := ["errOpen", OSError(A_LastError).Message]
        return
    }
    try {
        iSize := poRow.iSize
        oDos := Buffer(64, 0)
        if (iSize < 64 || !flReadAt(hFile, 0, oDos, 64) || NumGet(oDos, 0, "UShort") != 0x5A4D) {   ; "MZ"
            fMarkInvalid(poRow, "errNotPe")
            return
        }
        iPe := NumGet(oDos, 0x3C, "UInt")
        iNtSize := Min(264, iSize - iPe)
        oNt := Buffer(264, 0)
        if (iPe < 64 || iNtSize < 26 || !flReadAt(hFile, iPe, oNt, iNtSize) || NumGet(oNt, 0, "UInt") != 0x4550) {   ; "PE\0\0"
            fMarkInvalid(poRow, "errNotPe")
            return
        }
        iMagic := NumGet(oNt, 24, "UShort")   ; optional header
        iDirs := iMagic = 0x20B ? 24 + 112 : iMagic = 0x10B ? 24 + 96 : 0
        if (!iDirs || iNtSize < iDirs + 40) {
            fMarkInvalid(poRow, "errNotPe")
            return
        }
        poRow.sType .= iMagic = 0x20B ? " · PE32+" : " · PE32"
        if (NumGet(oNt, iDirs - 4, "UInt") < 5)   ; NumberOfRvaAndSizes: no security directory
            return
        iCertOffset := NumGet(oNt, iDirs + 32, "UInt"), iCertSize := NumGet(oNt, iDirs + 36, "UInt")
        if (!iCertOffset || !iCertSize)
            return
        if (iCertSize < 8 || iCertSize > 64 * 1024 * 1024 || iCertOffset + iCertSize > iSize) {
            fMarkInvalid(poRow, "errBadCertTable")
            return
        }
        oCerts := Buffer(iCertSize, 0)
        if !flReadAt(hFile, iCertOffset, oCerts, iCertSize) {
            fMarkInvalid(poRow, "errBadCertTable")
            return
        }
        iPos := 0
        while (iPos + 8 <= iCertSize) {   ; WIN_CERTIFICATE entries, 8-byte aligned
            iLength := NumGet(oCerts, iPos, "UInt")
            if (iLength < 8 || iPos + iLength > iCertSize)
                break
            if (NumGet(oCerts, iPos + 6, "UShort") = 2)   ; WIN_CERT_TYPE_PKCS_SIGNED_DATA
                fDerWalkBlob(oCerts, iPos + 8, iPos + iLength, poTimes, "")
            iPos += (iLength + 7) & ~7
        }
    } finally {
        DllCall("CloseHandle", "Ptr", hFile)
    }
}

; PowerShell (ps1, psm1, psd1, ps1xml…): the base64 lines between "SIG # Begin signature block" and
; "SIG # End signature block" (comment marks #, <!-- -->, '' dropped). Scripts are not validated.
fReadScriptSignature(poRow, poTimes) {
    sError := ""
    sText := fsReadTextFile(fsLongPath(poRow.sPath), &sError)
    if (sError != "") {
        poRow.sError := ["errOpen", sError]
        return
    }
    iBegin := InStr(sText, "SIG # Begin signature block")
    iEnd := iBegin ? InStr(sText, "SIG # End signature block", , iBegin) : 0
    iBegin := iBegin ? InStr(sText, "`n", , iBegin) : 0
    if (!iBegin || !iEnd || iBegin > iEnd)
        return
    sBase64 := ""
    Loop Parse SubStr(sText, iBegin, iEnd - iBegin)
        if InStr("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/=", A_LoopField, true)
            sBase64 .= A_LoopField
    if IsObject(oData := foBase64Decode(sBase64))
        fDerWalkBlob(oData, 0, oData.Size, poTimes, "")
}

; Security catalog (.cat): the file itself is the PKCS #7 message.
fReadDerFileSignature(poRow, poTimes) {
    sError := ""
    if (poRow.iSize > 64 * 1024 * 1024 || !IsObject(oData := foReadFileBytes(poRow.sPath, 0, poRow.iSize, &sError))) {
        poRow.sError := sError != "" ? ["errOpen", sError] : ["errOpen", fsFormatBytes(poRow.iSize)]
        return
    }
    if (poRow.iSize < 2 || NumGet(oData, 0, "UChar") != 0x30) {
        fMarkInvalid(poRow, ["errNotFormat", poRow.sType])
        return
    }
    fDerWalkBlob(oData, 0, poRow.iSize, poTimes, "")
}

; CAB / MSU: checks the "MSCF" header; a signed cabinet keeps the offset and size of its PKCS #7 message
; in the header reserve area (bytes 44 and 48). Returns false when the file is not a cabinet.
flReadCabSignature(poRow, poTimes) {
    sError := ""
    oHead := poRow.iSize >= 36 ? foReadFileBytes(poRow.sPath, 0, Min(64, poRow.iSize), &sError) : ""
    if (sError != "") {
        poRow.sError := ["errOpen", sError]
        return false
    }
    if (!IsObject(oHead) || NumGet(oHead, 0, "UInt") != 0x4643534D) {   ; "MSCF"
        fMarkInvalid(poRow, ["errNotFormat", poRow.sType])
        return false
    }
    if ((NumGet(oHead, 30, "UShort") & 0x4) && poRow.iSize >= 52 && NumGet(oHead, 36, "UShort") >= 12) {   ; RESERVE_PRESENT
        iSigPos := NumGet(oHead, 44, "UInt"), iSigLen := NumGet(oHead, 48, "UInt")
        if (iSigLen >= 16 && iSigLen <= 64 * 1024 * 1024 && iSigPos + iSigLen <= poRow.iSize
                && IsObject(oData := foReadFileBytes(poRow.sPath, iSigPos, iSigLen, &sError)))
            fDerWalkBlob(oData, 0, iSigLen, poTimes, "")
    }
    return true
}

; Windows' signature extraction (CryptQueryObject through the installed SIPs: MSI, CAB, AppX, PowerShell).
; Only the embedded PKCS #7 message is taken; nothing is verified.
fCryptQuerySignature(poRow, poTimes) {
    hMessage := 0
    ; CERT_QUERY_OBJECT_FILE, CONTENT_FLAG_PKCS7_SIGNED_EMBED | PKCS7_SIGNED, FORMAT_FLAG_BINARY
    if (!DllCall("crypt32\CryptQueryObject", "UInt", 1, "Str", fsLongPath(poRow.sPath), "UInt", 0x400 | 0x100, "UInt", 2, "UInt", 0
            , "Ptr", 0, "Ptr", 0, "Ptr", 0, "Ptr", 0, "Ptr*", &hMessage, "Ptr", 0) || !hMessage)
        return
    try {
        iSize := 0
        if (!DllCall("crypt32\CryptMsgGetParam", "Ptr", hMessage, "UInt", 29, "UInt", 0, "Ptr", 0, "UInt*", &iSize) || !iSize)   ; CMSG_ENCODED_MESSAGE
            return
        oData := Buffer(iSize, 0)
        if DllCall("crypt32\CryptMsgGetParam", "Ptr", hMessage, "UInt", 29, "UInt", 0, "Ptr", oData, "UInt*", &iSize)
            fDerWalkBlob(oData, 0, iSize, poTimes, "")
    } finally {
        DllCall("crypt32\CryptMsgClose", "Ptr", hMessage)
    }
}

; Packages and documents read through 7z.dll (zip: MSIX/AppX, APK/AAB, OOXML, ODF; compound: MSI/MSP and
; legacy Office; cab: CAB/MSU). Only the items that matter are read: description files (their dates) and
; signature / metadata streams (decoded in memory). A file the handler cannot open is marked invalid.
; Returns true when the package was read.
;   psFormat - C7z.oFormats key.
flReadPackage(poRow, psFormat, poTimes) {
    if !C7z.pCreateObject {
        poRow.sError := "intNeedsDll"
        return false
    }
    sError := ""
    oStream := CInStream.foOpen([poRow.sPath], &sError)
    if !oStream {
        poRow.sError := ["errOpen", sError]
        return false
    }
    oArchive := ""
    try {
        oArchive := foOpenArchive(oStream, poRow, psFormat, "", false)
        if (oArchive.iResult != 0) {
            fMarkInvalid(poRow, ["errNotFormat", poRow.sType])
            return false
        }
        pArchive := oArchive.pArchive
        iCount := 0
        ComCall(5, pArchive, "UInt*", &iCount, "Int")
        aWanted := []   ; [index, content kind]
        Loop iCount {
            iIndex := A_Index - 1
            if (C7z.fxItemProp(pArchive, iIndex, C7z.kpidIsDir) = 1)
                continue
            aRole := faPackageItemRole(poRow.sKind, C7z.fxItemProp(pArchive, iIndex, C7z.kpidPath))
            if !IsObject(aRole)
                continue
            if aRole[1] {   ; description file: its own date counts
                xModified := C7z.fxItemProp(pArchive, iIndex, C7z.kpidMTime)
                if (xModified != "")
                    poTimes.aMeta.Push([xModified, "metaPackage"])
            }
            if (aRole[2] != "")
                aWanted.Push([iIndex, aRole[2]])
        }
        if aWanted.Length {
            oTargets := Map(), aIndices := []
            for aItem in aWanted
                oTargets[aItem[1]] := {oCollect: {oData: Buffer(65536), iSize: 0}}, aIndices.Push(aItem[1])
            oResult := foExtractItems(pArchive, aIndices, "", false, oTargets)
            for aItem in aWanted
                if (oResult.oResults.Get(aItem[1], -1) = 0)
                    fReadPackageItem(aItem[2], oTargets[aItem[1]].oCollect, poTimes)
        }
        return true
    } finally {
        if IsObject(oArchive)
            fCloseArchive(oArchive)
        oStream.fClose()
    }
}

; What an item of a package is for. Returns [lDateCounts, sContent] ("" content = only its date), or ""
; for items that do not matter. 7-Zip paths use "\"; OLE stream names show control characters as "[n]".
;   psKind - reader kind; psPath - item path inside the package.
faPackageItemRole(psKind, psPath) {
    lRoot := !InStr(psPath, "\")
    sExtension := StrLower(fsExtension(fsFileName(psPath), 2))
    switch psKind {
        case "appx":
            if (psPath = "AppxSignature.p7x")
                return [true, "p7x"]
            for sName in ["AppxManifest.xml", "AppxBlockMap.xml", "[Content_Types].xml", "AppxMetadata\AppxBundleManifest.xml"]
                if (psPath = sName)
                    return [true, ""]
        case "apk":
            for sName in ["AndroidManifest.xml", "META-INF\MANIFEST.MF", "BundleConfig.pb", "base\manifest\AndroidManifest.xml"]
                if (psPath = sName)
                    return [true, ""]
            if (!lRoot && fsParentPath(psPath) = "META-INF") {
                if (sExtension = "sf")
                    return [true, ""]
                if (sExtension = "rsa" || sExtension = "dsa" || sExtension = "ec")
                    return [true, "der"]
            }
        case "cab":
            if (lRoot && sExtension != "" && InStr(",xml,txt,inf,cat,mum,manifest,", "," sExtension ","))
                return [true, ""]
        case "msi":
            if (lRoot && flCompoundNameIs(psPath, "DigitalSignature"))
                return [false, "der"]
            if (lRoot && flCompoundNameIs(psPath, "SummaryInformation"))
                return [false, "summary"]
        case "ole":
            if (lRoot && flCompoundNameIs(psPath, "SummaryInformation"))
                return [false, "summary"]
            if (!lRoot && StrLower(SubStr(psPath, 1, 15)) = "_xmlsignatures\")
                return [false, "xmlsig"]
        case "ooxml":
            if (psPath = "docProps\core.xml")
                return [false, "core"]
            if (!lRoot && StrLower(SubStr(psPath, 1, 15)) = "_xmlsignatures\" && sExtension = "xml" && !InStr(psPath, "\_rels\"))
                return [false, "xmlsig"]
        case "odf":
            if (psPath = "meta.xml")
                return [false, "odfmeta"]
            if (psPath = "META-INF\documentsignatures.xml")
                return [false, "xmlsig"]
    }
    return ""
}

; True when an OLE stream name is psBase, with or without the "[5]"-style prefix 7-Zip gives to the
; control character that starts it (\x05SummaryInformation -> "[5]SummaryInformation").
flCompoundNameIs(psName, psBase) {
    iLength := StrLen(psBase)
    return psName = psBase || (StrLen(psName) > iLength && SubStr(psName, -iLength) = psBase && SubStr(psName, -iLength - 1, 1) = "]")
}

; Reads one decoded package item.
;   psContent - "der", "p7x", "summary", "xmlsig", "core", "odfmeta"; poCollect - {oData, iSize}.
fReadPackageItem(psContent, poCollect, poTimes) {
    oData := poCollect.oData, iSize := poCollect.iSize
    switch psContent {
        case "der":
            fDerWalkBlob(oData, 0, iSize, poTimes, "")
        case "p7x":   ; "PKCX" + PKCS #7
            if (iSize > 8 && NumGet(oData, 0, "UInt") = 0x58434B50)
                fDerWalkBlob(oData, 4, iSize, poTimes, "")
        case "summary":
            fReadSummaryInformation(oData, iSize, poTimes)
        case "xmlsig":
            fReadXmlSignature(StrGet(oData, iSize, "UTF-8"), poTimes)
        case "core", "odfmeta":   ; docProps\core.xml (dcterms:modified/created), meta.xml (dc:date, meta:creation-date)
            sXml := StrGet(oData, iSize, "UTF-8")
            for sValue in faXmlValues(sXml, psContent = "core" ? "modified" : "date")
                if (tTime := ftParseIso(sValue))
                    poTimes.aMeta.Push([tTime, "metaDocModified"])
            for sValue in faXmlValues(sXml, psContent = "core" ? "created" : "creation-date")
                if (tTime := ftParseIso(sValue))
                    poTimes.aMetaFallback.Push([tTime, "metaDocCreated"])
    }
}

; OLE property set (\x05SummaryInformation of MSI and legacy Office): PID 13 = last saved, PID 12 =
; created (VT_FILETIME, UTC).
fReadSummaryInformation(poData, piSize, poTimes) {
    if (piSize < 48 || NumGet(poData, 0, "UShort") != 0xFFFE)
        return
    iSection := NumGet(poData, 44, "UInt")
    if (iSection + 8 > piSize)
        return
    Loop Min(NumGet(poData, iSection + 4, "UInt"), 1000) {
        iEntry := iSection + 8 + (A_Index - 1) * 8
        if (iEntry + 8 > piSize)
            break
        iPropertyId := NumGet(poData, iEntry, "UInt"), iOffset := iSection + NumGet(poData, iEntry + 4, "UInt")
        if ((iPropertyId != 12 && iPropertyId != 13) || iOffset + 12 > piSize || NumGet(poData, iOffset, "UShort") != 64)   ; VT_FILETIME
            continue
        tTime := NumGet(poData, iOffset + 4, "Int64")
        if (iPropertyId = 13)
            poTimes.aMeta.Push([tTime, "metaSummary"])
        else
            poTimes.aMetaFallback.Push([tTime, "metaSummaryCreated"])
    }
}

; XML signature (Office _xmlsignatures, ODF documentsignatures.xml): XAdES EncapsulatedTimeStamp (an RFC
; 3161 token), XAdES SigningTime, Office mdssi:SignatureTime/Value, ODF dc:date.
fReadXmlSignature(psXml, poTimes) {
    if !InStr(psXml, "Signature")
        return
    poTimes.iSignatures++
    for sValue in faXmlValues(psXml, "EncapsulatedTimeStamp")
        if IsObject(oToken := foBase64Decode(sValue))
            fDerWalkBlob(oToken, 0, oToken.Size, poTimes, "token")
    for sName in ["SigningTime", "Value", "date"]
        for sValue in faXmlValues(psXml, sName)
            if (tTime := ftParseIso(sValue))
                poTimes.aSigning.Push([tTime, "sigXmlTime"])
}

; Text of every element with a local name (any prefix): <name>text</…>, <p:name attr="…">text</…>.
; Case-sensitive, no RegEx.
faXmlValues(psXml, psLocalName) {
    aValues := [], iLength := StrLen(psLocalName), iPos := 1
    while (iPos := InStr(psXml, psLocalName, true, iPos)) {
        iAfter := iPos + iLength
        sBefore := iPos > 1 ? SubStr(psXml, iPos - 1, 1) : ""
        sNext := SubStr(psXml, iAfter, 1)
        iStart := iPos - 1   ; position of sBefore
        iPos := iAfter
        if !((sBefore = "<" || sBefore = ":") && (sNext = ">" || sNext = " " || sNext = "`t" || sNext = "`r" || sNext = "`n"))
            continue
        while (iStart > 1 && SubStr(psXml, iStart, 1) != "<" && iAfter - iStart < 80)
            iStart--
        if (SubStr(psXml, iStart, 1) != "<" || SubStr(psXml, iStart + 1, 1) = "/")
            continue
        iGreater := InStr(psXml, ">", true, iAfter)
        if !iGreater
            break
        if (SubStr(psXml, iGreater - 1, 1) = "/")   ; empty element
            continue
        iClose := InStr(psXml, "<", true, iGreater + 1)
        if !iClose
            break
        aValues.Push(Trim(SubStr(psXml, iGreater + 1, iClose - iGreater - 1), " `t`r`n"))
        iPos := iClose
    }
    return aValues
}

; PDF: the header must be "%PDF-" near the start. Each signature dictionary (one per /ByteRange): its
; /Contents (PKCS #7 or RFC 3161 token, hex) and its /M date. Document date: every /ModDate and XMP
; ModifyDate (the newest wins: incremental updates append newer ones); /CreationDate and XMP CreateDate
; only as fallback. Large files: first 4 MB + last 20 MB. Searched in a hex copy of the bytes (binary safe).
fReadPdf(poRow, poTimes) {
    iSize := poRow.iSize
    aParts := iSize <= 24 * 1024 * 1024 ? [[0, iSize]] : [[0, 4 * 1024 * 1024], [iSize - 20 * 1024 * 1024, 20 * 1024 * 1024]]
    for aPart in aParts {
        sError := ""
        oData := aPart[2] ? foReadFileBytes(poRow.sPath, aPart[1], aPart[2], &sError) : ""
        if (sError != "") {
            poRow.sError := ["errOpen", sError]
            return
        }
        sHex := IsObject(oData) ? fsBytesToHex(oData, aPart[2]) : ""
        if (A_Index = 1) {
            iMark := sHex = "" ? -1 : fiHexFind(sHex, "%PDF-")
            if (iMark < 0 || iMark > 1024) {
                fMarkInvalid(poRow, ["errNotFormat", "PDF"])
                return
            }
        }
        fScanPdfPart(sHex, poTimes)
    }
    if (aParts.Length > 1)   ; large file: the Info dictionary may sit between the two parts
        fReadPdfInfo(poRow, poTimes)
}

; Large PDF: finds the Info dictionary through the trailer and reads its dates (fScanPdfPart on the object).
; startxref (last 64 KB) -> trailer /Info N G R -> classic xref table entry of N -> "N G obj" … endobj.
; A cross-reference stream (PDF 1.5+, compressed) is not followed: nothing is added then.
fReadPdfInfo(poRow, poTimes) {
    iSize := poRow.iSize
    iTailSize := Min(iSize, 65536)
    sTail := fsPdfTextAt(poRow.sPath, iSize - iTailSize, iTailSize)
    iMark := InStr(sTail, "startxref", true, -1)
    if !iMark
        return
    iXref := fiPdfNumberAt(sTail, iMark + 9)
    if (iXref <= 0 || iXref >= iSize)
        return
    ; /Info of the newest trailer (incremental updates append newer ones at the end)
    iTrailer := InStr(sTail, "trailer", true, -1)
    iInfo := iTrailer ? InStr(sTail, "/Info", true, iTrailer) : 0
    if !iInfo
        return
    iObject := fiPdfNumberAt(sTail, iInfo + 5, &iAfter)
    iGeneration := fiPdfNumberAt(sTail, iAfter)
    if (iObject <= 0 || iGeneration < 0)
        return
    ; classic xref table: "xref", then subsections "first count" + count entries of 20 bytes; an older
    ; section (trailer /Prev) is followed when the newest one does not list the object
    iOffset := -1
    Loop 20 {
        iPos := iXref
        sChunk := fsPdfTextAt(poRow.sPath, iPos, 64)
        if (SubStr(LTrim(sChunk, " `t`r`n"), 1, 4) != "xref")
            return
        iPos += InStr(sChunk, "xref", true) + 3
        lListed := false
        Loop 100000 {
            sChunk := fsPdfTextAt(poRow.sPath, iPos, 64)
            sTrimmed := LTrim(sChunk, " `t`r`n")
            if (sTrimmed = "" || SubStr(sTrimmed, 1, 7) = "trailer")
                break
            iFirst := fiPdfNumberAt(sChunk, 1, &iNext)
            iCount := fiPdfNumberAt(sChunk, iNext, &iNext)
            if (iFirst < 0 || iCount < 0)
                return
            while (iNext <= StrLen(sChunk) && InStr(" `t`r`n", SubStr(sChunk, iNext, 1)))   ; end of the header line
                iNext++
            iEntries := iPos + iNext - 1
            if (iObject >= iFirst && iObject < iFirst + iCount) {
                sEntry := fsPdfTextAt(poRow.sPath, iEntries + (iObject - iFirst) * 20, 20)
                if (SubStr(sEntry, 18, 1) = "n")
                    iOffset := fiPdfNumberAt(sEntry, 1)
                lListed := true
                break
            }
            iPos := iEntries + iCount * 20
            if (iPos >= iSize)
                return
        }
        if lListed
            break
        ; not listed in this section: its trailer's /Prev points at the older one
        sTrailer := fsPdfTextAt(poRow.sPath, iPos, Min(4096, iSize - iPos))
        iEndDict := InStr(sTrailer, "startxref", true)
        iPrev := InStr(sTrailer, "/Prev", true)
        if (!iPrev || (iEndDict && iPrev > iEndDict))
            return
        iXref := fiPdfNumberAt(sTrailer, iPrev + 5)
        if (iXref <= 0 || iXref >= iSize)
            return
    }
    if (iOffset <= 0 || iOffset >= iSize)
        return
    iCount := Min(65536, iSize - iOffset)
    sError := ""
    oData := foReadFileBytes(poRow.sPath, iOffset, iCount, &sError)
    if !IsObject(oData)
        return
    sHex := fsBytesToHex(oData, iCount)
    iObjectMark := fiHexFind(sHex, iObject " " iGeneration " obj")
    if (iObjectMark < 0 || iObjectMark > 4)   ; the entry must point at the object
        return
    iEnd := fiHexFind(sHex, "endobj")
    fScanPdfPart(iEnd > 0 ? SubStr(sHex, 1, iEnd * 2) : sHex, poTimes)
    fDebug("  PDF Info dictionary: object " iObject " at offset " iOffset)
}

; Bytes of a file as text, one character per byte (Latin-1), binary zeros as spaces; "" when unreadable.
fsPdfTextAt(psPath, piOffset, piCount) {
    sError := ""
    oData := piCount > 0 ? foReadFileBytes(psPath, piOffset, piCount, &sError) : ""
    if !IsObject(oData)
        return ""
    sText := ""
    VarSetStrCapacity(&sText, piCount)
    Loop piCount
        sText .= Chr(NumGet(oData, A_Index - 1, "UChar") || 32)
    return sText
}

; Unsigned integer after optional white space, from character position piPos; -1 when none.
;   piNext - position right after the digits.
fiPdfNumberAt(psText, piPos, &piNext := 0) {
    while (piPos <= StrLen(psText) && InStr(" `t`r`n", SubStr(psText, piPos, 1)))
        piPos++
    iDigits := fiLeadingDigits(SubStr(psText, piPos, 20))
    piNext := piPos + iDigits
    return iDigits ? Integer(SubStr(psText, piPos, iDigits)) : -1
}

fScanPdfPart(psHex, poTimes) {
    ; signatures
    iFrom := 0
    while ((iRange := fiHexFind(psHex, "/ByteRange", iFrom)) >= 0) {
        iFrom := iRange + 10
        iContents := fiHexNearest(psHex, "/Contents", iRange, 100000)
        if (iContents >= 0) {
            sAfter := fsHexText(psHex, iContents + 9, 32)
            iLess := InStr(sAfter, "<")
            iStart := iLess ? iContents + 9 + iLess : -1   ; first byte after "<"
            iGreater := iStart >= 0 ? fiHexFind(psHex, ">", iStart) : -1
            if (iGreater > iStart && iGreater - iStart <= 400000)
                if IsObject(oDer := foHexDigitsToBytes(fsHexText(psHex, iStart, iGreater - iStart)))
                    fDerWalkBlob(oDer, 0, oDer.Size, poTimes, "")
        }
        iBestM := -1
        for sKey in ["/M(", "/M ("] {
            iM := fiHexNearest(psHex, sKey, iRange, 100000)
            if (iM >= 0 && (iBestM < 0 || Abs(iM - iRange) < Abs(iBestM - iRange)))
                iBestM := iM
        }
        if (iBestM >= 0 && (tTime := ftParsePdfDate(fsPdfValueAt(psHex, iBestM + 2))))
            poTimes.aSigning.Push([tTime, "sigPdfM"])
    }
    ; document dates: Info dictionary, then XMP (element or attribute form)
    for aKey in [["/ModDate", "aMeta", "metaDocModified"], ["/CreationDate", "aMetaFallback", "metaDocCreated"]] {
        iFrom := 0
        while ((iKey := fiHexFind(psHex, aKey[1], iFrom)) >= 0) {
            iFrom := iKey + StrLen(aKey[1])
            if (tTime := ftParsePdfDate(fsPdfValueAt(psHex, iFrom)))
                poTimes.%aKey[2]%.Push([tTime, aKey[3]])
        }
    }
    for aKey in [["ModifyDate", "aMeta", "metaDocModified"], ["CreateDate", "aMetaFallback", "metaDocCreated"]] {
        iFrom := 0
        while ((iKey := fiHexFind(psHex, aKey[1], iFrom)) >= 0) {
            iFrom := iKey + StrLen(aKey[1])
            sAfter := fsHexText(psHex, iFrom, 64)
            sFirst := SubStr(sAfter, 1, 1)
            if (sFirst = ">")
                sValue := SubStr(sAfter, 2, InStr(sAfter "<", "<") - 2)
            else if (sFirst = "=" && (SubStr(sAfter, 2, 1) = "`"" || SubStr(sAfter, 2, 1) = "'"))
                sValue := SubStr(sAfter, 3, InStr(sAfter SubStr(sAfter, 2, 1), SubStr(sAfter, 2, 1), , 3) - 3)
            else
                continue
            if (tTime := ftParseIso(sValue))
                poTimes.%aKey[2]%.Push([tTime, aKey[3]])
        }
    }
}

; The PDF string right after a key: literal (…) or hex <…>; UTF-16BE (FE FF) and binary zeros dropped.
;   piByte - byte position right after the key.
fsPdfValueAt(psHex, piByte) {
    sText := Trim(fsHexText(psHex, piByte, 160), " `t`r`n")
    sFirst := SubStr(sText, 1, 1)
    if (sFirst = "(")
        return SubStr(sText, 2, InStr(sText ")", ")") - 2)
    if (sFirst = "<" && SubStr(sText, 2, 1) != "<") {
        oBytes := foHexDigitsToBytes(SubStr(sText, 2, InStr(sText ">", ">") - 2))
        sValue := ""
        if IsObject(oBytes)
            Loop oBytes.Size {
                iByte := NumGet(oBytes, A_Index - 1, "UChar")
                if (iByte && iByte < 0x80)
                    sValue .= Chr(iByte)
            }
        return sValue
    }
    return ""
}

; ----------------------------------------------------------------------------- byte helpers (binary safe)
; Reads bytes of a file. Returns a Buffer, or "" with the reason in psError.
;   psPath - full path; piOffset/piCount - range.
foReadFileBytes(psPath, piOffset, piCount, &psError) {
    psError := ""
    hFile := fhOpenForRead(fsLongPath(psPath))
    if (hFile = -1) {
        psError := OSError(A_LastError).Message
        return ""
    }
    try {
        oData := Buffer(Max(piCount, 1), 0)
        if (piCount && !flReadAt(hFile, piOffset, oData, piCount)) {
            psError := OSError(A_LastError).Message
            return ""
        }
        return oData
    } finally {
        DllCall("CloseHandle", "Ptr", hFile)
    }
}

; Bytes -> lowercase hex text without separators (CRYPT_STRING_HEXRAW | NOCRLF), two characters per byte.
fsBytesToHex(poData, piCount) {
    iChars := 0
    if (!piCount || !DllCall("crypt32\CryptBinaryToStringW", "Ptr", poData, "UInt", piCount, "UInt", 0x4000000C, "Ptr", 0, "UInt*", &iChars))
        return ""
    oText := Buffer(iChars * 2, 0)
    if !DllCall("crypt32\CryptBinaryToStringW", "Ptr", poData, "UInt", piCount, "UInt", 0x4000000C, "Ptr", oText, "UInt*", &iChars)
        return ""
    return StrGet(oText, iChars, "UTF-16")
}

; Hex digits (whitespace allowed) -> Buffer, or "" when they are not hex.
foHexDigitsToBytes(psDigits) {
    psDigits := StrReplace(StrReplace(StrReplace(StrReplace(psDigits, " "), "`r"), "`n"), "`t")
    if (psDigits = "")
        return ""
    if Mod(StrLen(psDigits), 2)
        psDigits .= "0"
    iSize := 0
    if !DllCall("crypt32\CryptStringToBinaryW", "Str", psDigits, "UInt", StrLen(psDigits), "UInt", 0xC, "Ptr", 0, "UInt*", &iSize, "Ptr", 0, "Ptr", 0) || !iSize
        return ""
    oData := Buffer(iSize, 0)
    if !DllCall("crypt32\CryptStringToBinaryW", "Str", psDigits, "UInt", StrLen(psDigits), "UInt", 0xC, "Ptr", oData, "UInt*", &iSize, "Ptr", 0, "Ptr", 0)
        return ""
    return oData
}

; Base64 text -> Buffer, or "".
foBase64Decode(psText) {
    psText := Trim(psText, " `t`r`n")
    iSize := 0
    if (psText = "" || !DllCall("crypt32\CryptStringToBinaryW", "Str", psText, "UInt", StrLen(psText), "UInt", 1, "Ptr", 0, "UInt*", &iSize, "Ptr", 0, "Ptr", 0) || !iSize)
        return ""
    oData := Buffer(iSize, 0)
    if !DllCall("crypt32\CryptStringToBinaryW", "Str", psText, "UInt", StrLen(psText), "UInt", 1, "Ptr", oData, "UInt*", &iSize, "Ptr", 0, "Ptr", 0)
        return ""
    oData.Size := iSize
    return oData
}

; ASCII text -> its lowercase hex form (to search a hex copy).
fsAsciiToHex(psText) {
    sHex := ""
    Loop Parse psText
        sHex .= Format("{:02x}", Ord(A_LoopField))
    return sHex
}

; Byte offset (0-based) of an ASCII text in a hex copy, from piFromByte on; -1 when absent. Only matches
; that start on a byte boundary count.
fiHexFind(psHex, psAscii, piFromByte := 0) {
    sNeedle := fsAsciiToHex(psAscii)
    iPos := piFromByte * 2 + 1
    loop {
        if (iPos > StrLen(psHex))
            return -1
        iPos := InStr(psHex, sNeedle, false, iPos)
        if !iPos
            return -1
        if (iPos & 1)
            return (iPos - 1) // 2
        iPos++
    }
}

; Occurrence of an ASCII text nearest to a byte position, within piWindow bytes on each side; -1 when none.
fiHexNearest(psHex, psAscii, piCenter, piWindow) {
    iBest := -1, iFrom := Max(0, piCenter - piWindow)
    while ((iFound := fiHexFind(psHex, psAscii, iFrom)) >= 0 && iFound <= piCenter + piWindow) {
        if (iBest < 0 || Abs(iFound - piCenter) < Abs(iBest - piCenter))
            iBest := iFound
        iFrom := iFound + 1
    }
    return iBest
}

; Bytes of a hex copy as text (one character per byte, Latin-1; binary zeros dropped).
fsHexText(psHex, piByte, piCount) {
    piCount := Min(piCount, StrLen(psHex) // 2 - piByte)
    if (piCount <= 0 || piByte < 0)
        return ""
    oBytes := foHexDigitsToBytes(SubStr(psHex, piByte * 2 + 1, piCount * 2))
    if !IsObject(oBytes)
        return ""
    if (piCount > 512)   ; long runs (signature hex digits) never hold zeros
        return StrGet(oBytes, piCount, "CP28591")
    sText := ""
    Loop piCount
        if (iByte := NumGet(oBytes, A_Index - 1, "UChar"))
            sText .= Chr(iByte)
    return sText
}

; ----------------------------------------------------------------------------- DER / BER (PKCS #7, CMS)
; Walks the first element of a blob (anything after it, such as zero padding, is ignored).
;   psStamp - "" (signature), "counter" (inside a countersignature), "token" (inside an RFC 3161 token).
fDerWalkBlob(poData, piStart, piEnd, poTimes, psStamp) {
    oElement := foDerElement(poData, piStart, piEnd)
    if IsObject(oElement)
        fDerWalk(poData, piStart, oElement.iNext, poTimes, psStamp, 0)
}

; Walks the elements of a range, looking into every constructed one. A constructed element that starts
; with an OID is checked by flDerSpecial (attributes and content types that hold dates).
fDerWalk(poData, piPos, piEnd, poTimes, psStamp, piDepth) {
    if (piDepth > 40)
        return
    while (piPos < piEnd) {
        oElement := foDerElement(poData, piPos, piEnd)
        if !IsObject(oElement)
            return
        piPos := oElement.iNext
        if !(oElement.iTag & 0x20)
            continue
        oFirst := foDerElement(poData, oElement.iStart, oElement.iEnd)
        if (IsObject(oFirst) && oFirst.iTag = 0x06
                && flDerSpecial(poData, fsDerOid(poData, oFirst.iStart, oFirst.iEnd), oFirst.iNext, oElement.iEnd, poTimes, psStamp, piDepth))
            continue
        fDerWalk(poData, oElement.iStart, oElement.iEnd, poTimes, psStamp, piDepth + 1)
    }
}

; Handles a constructed element that starts with a known OID (piPos = right after the OID). Returns
; true when the rest of the element was handled here.
flDerSpecial(poData, psOid, piPos, piEnd, poTimes, psStamp, piDepth) {
    switch psOid {
        case "1.2.840.113549.1.9.5":   ; signingTime attribute: SET { Time }
            oSet := foDerElement(poData, piPos, piEnd)
            if (IsObject(oSet) && oSet.iTag = 0x31 && psStamp != "token") {   ; a token's own signing time repeats its genTime
                iPos := oSet.iStart
                while (iPos < oSet.iEnd && IsObject(oValue := foDerElement(poData, iPos, oSet.iEnd))) {
                    iPos := oValue.iNext
                    if !(tTime := ftDerTime(poData, oValue))
                        continue
                    if (psStamp = "counter")
                        poTimes.aStamps.Push([tTime, "sigCounter"])
                    else
                        poTimes.aSigning.Push([tTime, "sigSigningTime"])
                }
            }
            return true
        case "1.2.840.113549.1.9.6":   ; countersignature (Authenticode timestamp)
            fDerWalk(poData, piPos, piEnd, poTimes, "counter", piDepth + 1)
            return true
        case "1.3.6.1.4.1.311.3.3.1", "1.2.840.113549.1.9.16.2.14":   ; RFC 3161 token (Microsoft attribute, CMS attribute)
            fDerWalk(poData, piPos, piEnd, poTimes, "token", piDepth + 1)
            return true
        case "1.2.840.113549.1.7.2":   ; signedData: one more signature (nested ones included), not inside a timestamp
            if (psStamp = "")
                poTimes.iSignatures++
            return false
        case "1.2.840.113549.1.9.16.1.4":   ; TSTInfo: [0] { OCTET STRING { SEQUENCE { …, genTime } } }
            oWrap := foDerElement(poData, piPos, piEnd)
            oOctets := IsObject(oWrap) && oWrap.iTag = 0xA0 ? foDerElement(poData, oWrap.iStart, oWrap.iEnd) : ""
            oInfo := IsObject(oOctets) && oOctets.iTag = 0x04 ? foDerElement(poData, oOctets.iStart, oOctets.iEnd) : ""
            if (IsObject(oInfo) && oInfo.iTag = 0x30) {
                iPos := oInfo.iStart
                while (iPos < oInfo.iEnd && IsObject(oField := foDerElement(poData, iPos, oInfo.iEnd))) {
                    iPos := oField.iNext
                    if (oField.iTag = 0x18) {   ; the first GeneralizedTime is genTime
                        if (tTime := ftDerTime(poData, oField))
                            poTimes.aStamps.Push([tTime, "sigTimestamp"])
                        break
                    }
                }
            }
            return true
    }
    return false
}

; Reads one DER/BER element header. Returns {iTag, iStart (content), iEnd (content end), iNext (after
; the element)} or "" when malformed. BER indefinite lengths (constructed only) end at a 00 00 mark.
foDerElement(poData, piPos, piEnd, piDepth := 0) {
    if (piPos + 2 > piEnd || piDepth > 60)
        return ""
    iTag := NumGet(poData, piPos, "UChar"), iFirst := NumGet(poData, piPos + 1, "UChar"), iPos := piPos + 2
    if ((iTag & 0x1F) = 0x1F)   ; high tag numbers: not used by these structures
        return ""
    if (iFirst = 0x80) {
        if !(iTag & 0x20)
            return ""
        iScan := iPos
        while (iScan + 2 <= piEnd) {
            if (NumGet(poData, iScan, "UShort") = 0)
                return {iTag: iTag, iStart: iPos, iEnd: iScan, iNext: iScan + 2}
            oChild := foDerElement(poData, iScan, piEnd, piDepth + 1)
            if !IsObject(oChild)
                return ""
            iScan := oChild.iNext
        }
        return ""
    }
    if (iFirst < 0x80)
        iLength := iFirst
    else {
        iCount := iFirst & 0x7F
        if (iCount > 4 || iPos + iCount > piEnd)
            return ""
        iLength := 0
        Loop iCount {
            iLength := (iLength << 8) | NumGet(poData, iPos, "UChar")
            iPos++
        }
    }
    if (iPos + iLength > piEnd)
        return ""
    return {iTag: iTag, iStart: iPos, iEnd: iPos + iLength, iNext: iPos + iLength}
}

; OID content -> dotted text.
fsDerOid(poData, piStart, piEnd) {
    if (piStart >= piEnd || piEnd - piStart > 64)
        return ""
    iFirst := NumGet(poData, piStart, "UChar")
    iArc := Min(iFirst // 40, 2)
    iSecond := iFirst - iArc * 40
    sOid := iArc "." iSecond
    iValue := 0
    Loop piEnd - piStart - 1 {
        iByte := NumGet(poData, piStart + A_Index, "UChar")
        iValue := (iValue << 7) | (iByte & 0x7F)
        if !(iByte & 0x80)
            sOid .= "." iValue, iValue := 0
    }
    return sOid
}

; UTCTime (YYMMDDhhmm[ss]Z) or GeneralizedTime (YYYYMMDDhh[mm[ss[.f]]]Z / ±hhmm) -> FILETIME UTC, 0 when not a time.
ftDerTime(poData, poElement) {
    iLength := poElement.iEnd - poElement.iStart
    if ((poElement.iTag != 0x17 && poElement.iTag != 0x18) || iLength < 10 || iLength > 40)
        return 0
    sText := StrGet(poData.Ptr + poElement.iStart, iLength, "CP28591")
    iDigits := fiLeadingDigits(sText)
    sDigits := SubStr(sText, 1, iDigits)
    if (poElement.iTag = 0x17)
        sDigits := (Integer(SubStr(sDigits, 1, 2)) < 50 ? "20" : "19") sDigits
    if (StrLen(sDigits) < 10)
        return 0
    return ftFromZoned(SubStr(sDigits "0000", 1, 14), SubStr(sText, iDigits + 1))
}

; ----------------------------------------------------------------------------- date texts
; Number of digits at the start of a text.
fiLeadingDigits(psText) {
    iCount := 0
    while (iCount < StrLen(psText) && InStr("0123456789", SubStr(psText, iCount + 1, 1), true))
        iCount++
    return iCount
}

; ISO 8601 / W3CDTF date ("2024-05-01", "2024-05-01T10:20[:30[.f]][Z|±hh:mm]") -> FILETIME UTC; no zone
; = local time (ODF meta.xml). 0 when not a date.
ftParseIso(psText) {
    sText := Trim(psText, " `t`r`n")
    if (StrLen(sText) < 10 || SubStr(sText, 5, 1) != "-" || SubStr(sText, 8, 1) != "-")
        return 0
    sStamp := SubStr(sText, 1, 4) SubStr(sText, 6, 2) SubStr(sText, 9, 2)
    sRest := SubStr(sText, 11)
    sSeparator := SubStr(sRest, 1, 1)
    if ((sSeparator = "T" || sSeparator = " ") && StrLen(sRest) >= 6 && SubStr(sRest, 4, 1) = ":") {
        sStamp .= SubStr(sRest, 2, 2) SubStr(sRest, 5, 2)
        if (SubStr(sRest, 7, 1) = ":")
            sStamp .= SubStr(sRest, 8, 2), sRest := SubStr(sRest, 10)
        else
            sStamp .= "00", sRest := SubStr(sRest, 7)
        return ftFromZoned(sStamp, sRest)
    }
    return ftFromZoned(sStamp "000000", "")
}

; PDF date ("D:YYYYMMDDHHmmSSOHH'mm'", any part after the year optional; may be UTF-16 or have escapes)
; -> FILETIME UTC; no zone = local time. 0 when not a date.
ftParsePdfDate(psText) {
    sText := ""
    Loop Parse psText
        if InStr("0123456789+-Zz'", A_LoopField, true)
            sText .= A_LoopField
    iDigits := fiLeadingDigits(sText)
    if (iDigits < 4)
        return 0
    sDigits := SubStr(sText, 1, Min(iDigits, 14))
    return ftFromZoned(sDigits SubStr("00000101000000", StrLen(sDigits) + 1), SubStr(sText, iDigits + 1))
}

; "YYYYMMDDhhmmss" + zone text (optional fraction ".f", then Z, ±hh[:]mm, ±hh'mm', or nothing = local
; time) -> FILETIME UTC; 0 when invalid.
ftFromZoned(psStamp, psZone) {
    sZone := StrReplace(StrReplace(Trim(psZone, " `t`r`n"), ":"), "'")
    if (SubStr(sZone, 1, 1) = "." || SubStr(sZone, 1, 1) = ",")
        sZone := SubStr(sZone, 2 + fiLeadingDigits(SubStr(sZone, 2)))
    sSign := SubStr(sZone, 1, 1)
    if (sSign = "")
        return ftFromParts(psStamp, 0, true)
    if (sSign = "Z" || sSign = "z")
        return ftFromParts(psStamp, 0, false)
    if (sSign != "+" && sSign != "-")
        return ftFromParts(psStamp, 0, true)
    sDigits := SubStr(sZone, 2, Min(4, fiLeadingDigits(SubStr(sZone, 2))))
    if (StrLen(sDigits) < 2)
        return 0
    iMinutes := Integer(SubStr(sDigits, 1, 2)) * 60 + (StrLen(sDigits) >= 4 ? Integer(SubStr(sDigits, 3, 2)) : 0)
    return ftFromParts(psStamp, sSign = "-" ? -iMinutes : iMinutes, false)
}

; "YYYYMMDDhhmmss" in a zone -> FILETIME UTC (0 when invalid).
;   piOffsetMinutes - zone offset (local = UTC + offset); plLocal - the time is this computer's local time.
ftFromParts(psStamp, piOffsetMinutes, plLocal) {
    if (StrLen(psStamp) != 14 || !IsDigit(psStamp))
        return 0
    oSystemTime := Buffer(16, 0)
    for aField in [[1, 4, 0], [5, 2, 2], [7, 2, 6], [9, 2, 8], [11, 2, 10], [13, 2, 12]]   ; year, month, day, hour, minute, second
        NumPut("UShort", Integer(SubStr(psStamp, aField[1], aField[2])), oSystemTime, aField[3])
    tTime := 0
    if !DllCall("SystemTimeToFileTime", "Ptr", oSystemTime, "Int64*", &tTime)
        return 0
    if plLocal {
        tUtc := 0
        return DllCall("LocalFileTimeToFileTime", "Int64*", &tTime, "Int64*", &tUtc) ? tUtc : 0
    }
    return tTime - piOffsetMinutes * 600000000
}

; True for a usable date: from 1982 on (DOS/zip epochs, Android's fixed 1981-01-01 01:01:02), not later
; than two days from now, and not Android's fixed 2008-01-01 00:00 build date (read as local or UTC).
flPlausibleTime(ptTime) {
    static tMinimum := ftFromParts("19820101000000", 0, false)
    tNow := 0
    DllCall("GetSystemTimeAsFileTime", "Int64*", &tNow)
    if (ptTime < tMinimum || ptTime > tNow + 2 * 864000000000)
        return false
    if (SubStr(fsFileTimeToText(ptTime, false), 1, 13) = "2008-01-01 00")
        return false
    oFileTime := Buffer(8), oSystemTime := Buffer(16, 0)
    NumPut("Int64", ptTime, oFileTime)
    if DllCall("FileTimeToSystemTime", "Ptr", oFileTime, "Ptr", oSystemTime)
        && NumGet(oSystemTime, 0, "UShort") = 2008 && NumGet(oSystemTime, 2, "UShort") = 1 && NumGet(oSystemTime, 6, "UShort") = 1
        && NumGet(oSystemTime, 8, "UShort") = 0
        return false
    return true
}

; ===========================================================================
;  CVhd — temporary virtual disks (VHDX, dynamic, NTFS) mounted in an empty folder, made with diskpart
;  (administrator rights). The extracted files of a recompression live there, so the host drive only
;  sees one growing file (its MFT is not filled with the extracted items).
; ===========================================================================
class CVhd {
    static oDisks := Map(), iNext := 0   ; host folder -> {sFile, sMount}

    ; Returns the mount folder of the virtual disk kept in psHostFolder (created on first use), or "" with
    ; the reason in psError.
    static fsMount(psHostFolder, &psError) {
        psError := ""
        if CVhd.oDisks.Has(psHostFolder)
            return CVhd.oDisks[psHostFolder].sMount
        if !A_IsAdmin {
            psError := fsLoc("sbVhdNeedsAdmin")
            return ""
        }
        CVhd.iNext++
        sTag := sAppName "-" DllCall("GetCurrentProcessId") "-" CVhd.iNext
        sFile := psHostFolder "\" sTag ".vhdx"
        sMount := A_Temp "\" sTag "-mount"
        if ((psError := fsCreateFolder(psHostFolder)) != "" || (psError := fsCreateFolder(sMount)) != "")
            return ""
        iFree := fiFreeBytes(psHostFolder)
        iMaxMb := Min(2000000, (iFree - 1024 ** 3) // 1024 ** 2)   ; MBR partition: up to ~2 TB
        if (iMaxMb < 1024) {
            psError := fsLoc("errNoSpace", fsFormatBytes(Max(iFree, 0)))
            return ""
        }
        sScript := 'create vdisk file="' sFile '" maximum=' iMaxMb ' type=expandable`r`n'
            . 'select vdisk file="' sFile '"`r`nattach vdisk`r`ncreate partition primary`r`n'
            . 'format fs=ntfs quick label=REPACKTMP`r`nassign mount="' sMount '"`r`n'
        if !CVhd.flDiskpart(sScript, &psError) {
            CVhd.fRemove({sFile: sFile, sMount: sMount, sHost: psHostFolder})
            return ""
        }
        oVolume := Buffer(100 * 2, 0)
        if !DllCall("GetVolumeNameForVolumeMountPointW", "Str", sMount "\", "Ptr", oVolume, "UInt", 100) {
            psError := fsLoc("errVhd", OSError(A_LastError).Message)
            CVhd.fRemove({sFile: sFile, sMount: sMount, sHost: psHostFolder})
            return ""
        }
        CVhd.oDisks[psHostFolder] := {sFile: sFile, sMount: sMount, sHost: psHostFolder}
        return sMount
    }

    ; Runs a diskpart script (hidden, waits). Returns true on success, else false with psError.
    static flDiskpart(psScript, &psError) {
        psError := ""
        sBase := A_Temp "\" sAppName "-" DllCall("GetCurrentProcessId") "-diskpart"
        try FileDelete(sBase ".txt")
        FileAppend(psScript, sBase ".txt", "CP0")
        oProcess := foStartProcess(A_WinDir '\System32\diskpart.exe /s "' sBase '.txt"', "", sBase ".log")
        if !oProcess.hProcess {
            psError := fsLoc("errVhd", oProcess.sError)
            return false
        }
        DllCall("WaitForSingleObject", "Ptr", oProcess.hProcess, "UInt", 180000)
        iExit := fiProcessExit(oProcess)
        sOutput := ""
        try sOutput := FileRead(sBase ".log")
        try FileDelete(sBase ".txt")
        try FileDelete(sBase ".log")
        if (iExit != 0)
            psError := fsLoc("errVhd", fsLastLines(sOutput, 2))
        return iExit = 0
    }

    ; Detaches a virtual disk and deletes its file, its mount folder and its host folder (the last one only
    ; when empty: RemoveDirectory never deletes a folder with something in it).
    static fRemove(poDisk) {
        sIgnored := ""
        CVhd.flDiskpart('select vdisk file="' poDisk.sFile '"`r`ndetach vdisk`r`n', &sIgnored)
        Loop 10 {   ; just after the detach Windows may still hold the file for a moment
            if !FileExist(poDisk.sFile) || DllCall("DeleteFileW", "Str", fsLongPath(poDisk.sFile))
                break
            Sleep(500)
        }
        DllCall("RemoveDirectoryW", "Str", fsLongPath(poDisk.sMount))
        if poDisk.HasOwnProp("sHost")
            DllCall("RemoveDirectoryW", "Str", fsLongPath(poDisk.sHost))
    }

    static fDetachAll() {
        for sHost, oDisk in CVhd.oDisks
            CVhd.fRemove(oDisk)
        CVhd.oDisks := Map()
    }
}
; =============================================================================
;  Helpers shared with ChecksumSidecars 1.1.1 (copied; adapted where noted)
; =============================================================================
; ----------------------------------------------------------------------------- checksum file parsing
; Reads and parses a checksum file. Returns {sError ("" = read), aEntries (foParseChecksumLine objects),
; iInvalid (lines not understood), sNewline (`r`n or `n, as used by the file), aOriginals (faParseOriginals
; objects)}. Each entry also gets lOriginal (flIsOriginalEntry).
;   psPath - full path of the checksum file.
foParseChecksumFile(psPath) {
    oInfo := foQueryFile(psPath)
    ; "Use cloud MD5": the small checksum files of Google Drive are needed, so they are downloaded
    if (flSkipOnline(oInfo.iAttr, psPath)
            && !(oUi.chkCloudSum.Value && oInfo.iSize <= iMaxCloudSumFileBytes && flDriveOnlineOnly(psPath, oInfo.iAttr))) {
        oApp.iSumsOnline++
        return {sError: "online", aEntries: [], iInvalid: 0, sNewline: "`r`n", aOriginals: []}
    }
    sError := ""
    sText := fsReadTextFile(fsLongPath(psPath), &sError)
    if (sError != "")
        return {sError: sError, aEntries: [], iInvalid: 0, sNewline: "`r`n", aOriginals: []}
    return foParseChecksumText(sText, SubStr(psPath, -4) = ".sfv", fsShownPath(psPath))
}

; Parses the text of a checksum file (adapted from ChecksumSidecars' foParseChecksumFile so the internal
; ___checksums file can be parsed from memory). A bare hash is only accepted as the single entry.
;   psText - file text; plSfvFirst - true for .sfv files (the SFV form is tried first); psShown - name for the
;   progress in the status bar ("" = none).
foParseChecksumText(psText, plSfvFirst, psShown := "") {
    oResult := {sError: "", aEntries: [], iInvalid: 0, sNewline: "`r`n", aOriginals: []}
    if (SubStr(psText, 1, 1) = Chr(0xFEFF))
        psText := SubStr(psText, 2)
    oResult.sNewline := InStr(psText, "`r`n") || !InStr(psText, "`n") ? "`r`n" : "`n"
    iBareCount := 0, iLines := 0
    if (psShown != "" && StrLen(psText) > 200000)
        StrReplace(psText, "`n", , , &iLines)
    Loop Parse psText, "`n", "`r" {
        if (iLines && !(A_Index & 255))
            fShowProgress(fsLoc("sbReadingList", psShown, A_Index, iLines))
        sTrimmed := Trim(A_LoopField)
        if (sTrimmed = "" || InStr(";#", SubStr(sTrimmed, 1, 1))) {
            for oOriginal in faParseOriginals(sTrimmed)
                oResult.aOriginals.Push(oOriginal)
            continue
        }
        oEntry := foParseChecksumLine(LTrim(A_LoopField), sTrimmed, plSfvFirst)
        if !oEntry {
            oResult.iInvalid++
            continue
        }
        iBareCount += oEntry.sStyle = "bare"
        oResult.aEntries.Push(oEntry)
    }
    if (iBareCount && oResult.aEntries.Length > 1) {   ; bare hashes only make sense alone
        aNamed := []
        for oEntry in oResult.aEntries
            if (oEntry.sStyle != "bare")
                aNamed.Push(oEntry)
        oResult.aEntries := aNamed, oResult.iInvalid += iBareCount
    }
    for oEntry in oResult.aEntries
        oEntry.lOriginal := flIsOriginalEntry(oEntry, oResult.aOriginals)
    return oResult
}

; Reads the comment line written by ArchiveRepacker about the original archives:
;   ; Original before ArchiveRepacker: name.zip | 123 bytes | Password … | MD5 … | SHA-1 … | SHA-256 … || older.rar | …
; ("|" cannot be part of a Windows file name; in a password it is written "\|", as in the password box; no
; Password field when there was none). Returns [{sName, iSize, sPassword, oHashes: Map(algorithm as displayed
; -> lowercase hash)}], empty for any other comment. No RegEx (PCRE -10 safe).
;   psLine - comment line without leading/trailing spaces.
faParseOriginals(psLine) {
    aFound := []
    if (SubStr(psLine, 1, StrLen(sOriginalMark)) != sOriginalMark)
        return aFound
    for sOriginal in StrSplit(SubStr(psLine, StrLen(sOriginalMark) + 1), " || ") {
        aFields := StrSplit(sOriginal, " | ")
        if (aFields.Length < 3 || aFields[1] = "")
            continue
        sSize := StrReplace(aFields[2], " bytes", "")
        oOriginal := {sName: aFields[1], iSize: IsDigit(sSize) && sSize != "" ? Integer(sSize) : -1, sPassword: "", oHashes: Map()}
        for iField, sField in aFields
            if (iField > 2 && SubStr(sField, 1, 9) == "Password ")
                oOriginal.sPassword := StrReplace(SubStr(sField, 10), "\|", "|")
            else if (iField > 2 && (iSpace := InStr(sField, " ")))
                oOriginal.oHashes[SubStr(sField, 1, iSpace - 1)] := StrLower(Trim(SubStr(sField, iSpace + 1)))
        aFound.Push(oOriginal)
    }
    return aFound
}

; Tells whether a checksum entry is the line of an original archive (same name and one of its hashes), kept
; for reference: that file is normally no longer in the folder.
;   poEntry - parsed entry; paOriginals - faParseOriginals objects.
flIsOriginalEntry(poEntry, paOriginals) {
    for oOriginal in paOriginals
        if (oOriginal.sName = poEntry.sName)
            for sDisplay, sHash in oOriginal.oHashes
                if (sHash = poEntry.sHash)
                    return true
    return false
}

; Parses one checksum line and returns {sName, sHash, sTag, sStyle, sSeparator}, or "" when it is not
; understood. Styles: "sfv" (name crc32), "bsd" (TAG (name) = hash), "gnu" (hash, separator, name; a leading
; "\" marks escaped names; xxhsum's "XXH3_" prefix is removed and becomes the tag) and "bare" (hash only).
;   psLine - line without leading spaces; psTrimmed - line without leading/trailing spaces;
;   plSfvFirst - true for .sfv files (the SFV form is tried first).
; Both lines are wrapped in Chr(1) marks (\x01 in the patterns) before RegEx: a name may start or end with a
; character that AutoHotkey's PCRE refuses at the edges of a subject (see flRegExSafe).
foParseChecksumLine(psLine, psTrimmed, plSfvFirst) {
    psLine := Chr(1) psLine Chr(1), psTrimmed := Chr(1) psTrimmed Chr(1)
    if (plSfvFirst && RegExMatch(psTrimmed, "^\x01(.+?)\s+([0-9A-Fa-f]{8})\x01$", &oMatch))
        return {sName: oMatch[1], sHash: oMatch[2], sTag: "", sStyle: "sfv", sSeparator: " "}
    if RegExMatch(psTrimmed, "^\x01([A-Za-z][A-Za-z0-9_/-]*) ?\((.*)\) ?= ?([0-9A-Fa-f]+)\x01$", &oMatch)
        return flValidHexLength(StrLen(oMatch[3])) ? {sName: oMatch[2], sHash: oMatch[3], sTag: oMatch[1], sStyle: "bsd", sSeparator: ""} : ""
    if RegExMatch(psLine, "^\x01(\\?)(XXH3_)?([0-9A-Fa-f]+)(  | \*| |\t)(.+)\x01$", &oMatch) && flValidHexLength(StrLen(oMatch[3])) {
        sName := RTrim(oMatch[5], " `t")
        if (oMatch[1] = "\")   ; GNU escaping: \\ -> \, \n -> new line, \r -> carriage return
            sName := StrReplace(StrReplace(StrReplace(StrReplace(sName, "\\", Chr(1)), "\n", "`n"), "\r", "`r"), Chr(1), "\")
        return {sName: sName, sHash: oMatch[3], sTag: oMatch[2] != "" ? "XXH3" : "", sStyle: "gnu", sSeparator: oMatch[4]}
    }
    if (RegExMatch(psTrimmed, "^\x01(XXH3_)?([0-9A-Fa-f]+)\x01$", &oMatch) && flValidHexLength(StrLen(oMatch[2])))
        return {sName: "", sHash: oMatch[2], sTag: oMatch[1] != "" ? "XXH3" : "", sStyle: "bare", sSeparator: "  "}
    if (!plSfvFirst && RegExMatch(psTrimmed, "^\x01(.+?)\s+([0-9A-Fa-f]{8})\x01$", &oMatch))
        return {sName: oMatch[1], sHash: oMatch[2], sTag: "", sStyle: "sfv", sSeparator: " "}
    return ""
}

; Tells whether a number of hex digits is the length of a supported digest (8, 16, 32, 40, 64 or 128).
;   piLength - number of hex digits.
flValidHexLength(piLength) => InStr(",8,16,32,40,64,128,", "," piLength ",") > 0

; Reads a whole text file (UTF-16 LE with BOM, UTF-8 with or without BOM, else ANSI) and returns its text;
; on failure returns "" and sets psError.
;   psPathLong - full long path; psError - output: error message ("" on success).
fsReadTextFile(psPathLong, &psError) {
    psError := ""
    hFileHandle := fhOpenForRead(psPathLong)
    if (hFileHandle = -1) {
        psError := OSError(A_LastError).Message
        return ""
    }
    try {
        iSize := 0
        DllCall("GetFileSizeEx", "Ptr", hFileHandle, "Int64*", &iSize)
        if (iSize > iMaxChecksumFileBytes) {
            psError := fsLoc("errTooLarge", fsFormatBytes(iSize))
            return ""
        }
        oData := Buffer(iSize + 2, 0)   ; two zero bytes terminate the text in any encoding
        if (iSize && !flReadAt(hFileHandle, 0, oData, iSize)) {
            psError := OSError(A_LastError).Message
            return ""
        }
    } finally {
        DllCall("CloseHandle", "Ptr", hFileHandle)
    }
    if (iSize >= 2 && NumGet(oData, 0, "UShort") = 0xFEFF)
        return StrGet(oData.Ptr + 2, "UTF-16")
    if (iSize >= 3 && NumGet(oData, 0, "UShort") = 0xBBEF && NumGet(oData, 2, "UChar") = 0xBF)
        return StrGet(oData.Ptr + 3, "UTF-8")
    ; MB_ERR_INVALID_CHARS: 0 when the bytes are not valid UTF-8 (then the ANSI code page is used)
    lValidUtf8 := !iSize || DllCall("MultiByteToWideChar", "UInt", 65001, "UInt", 8, "Ptr", oData, "Int", iSize, "Ptr", 0, "Int", 0)
    return StrGet(oData, lValidUtf8 ? "UTF-8" : "CP0")
}

; Creates a new text file (never replaces an existing one) holding psText, in UTF-8 without BOM by default.
; Returns "" or an error message.
;   psPathLong - full long path of the new file; psText - its content; psEncoding - see fsReadExactText.
fsWriteNewTextFile(psPathLong, psText, psEncoding := "UTF-8-RAW") {
    oData := foEncodeText(psText, psEncoding)
    iByteCount := oData.Size
    ; GENERIC_WRITE, no sharing, CREATE_NEW, FILE_ATTRIBUTE_NORMAL
    hFileHandle := DllCall("CreateFileW", "Str", psPathLong, "UInt", 0x40000000, "UInt", 0, "Ptr", 0, "UInt", 1, "UInt", 0x80, "Ptr", 0, "Ptr")
    if (hFileHandle = -1)
        return OSError(A_LastError).Message
    iWritten := 0
    lSucceeded := DllCall("WriteFile", "Ptr", hFileHandle, "Ptr", oData, "UInt", iByteCount, "UInt*", &iWritten, "Ptr", 0) && iWritten = iByteCount
    iLastError := A_LastError
    DllCall("CloseHandle", "Ptr", hFileHandle)
    if lSucceeded
        return ""
    DllCall("DeleteFileW", "Str", psPathLong)   ; no half-written sidecar
    return OSError(iLastError).Message
}

; ----------------------------------------------------------------------------- filters
; Syntax defined by Rafael on 2026-12-26 (the "?" button explains it to the user):
;   sign      none = include, ! = exclude (always wins), !! = checksum file not read, although still checked when another
;             list names it, + = include the files named in a list, !+ or +! = exclude them, ; = comment. ^ is the same
;             as !, as in a class (^^ = !!, ^+ or +^ = !+); the program itself writes !.
;   path      counts at any level, unless it starts with \ (searched folder); ending in \ = folder, else file.
;   wildcards * ? ** **\, # = one digit, and the classes [a-z0-9] [^0-9] [!0-9], with an optional count right after:
;             {4} {1,3} {2,} {,3}; {0} = no character of the class at that point. [[] is a real [ and [#] a real #.
; "/" is read as "\". A [ without its ], or with a \ before it, is plain text, and so are braces anywhere else.

; Splits a filter text into its items. Returns [{sSign: "", "!", "!!", "+" or "!+", sBody: rest without the spaces,
; sItem: as typed, iStart, iBody: 1-based positions of sItem and sBody in the text}].
;   psText - filter box text (`n line breaks); plNoRead - see foParseFilterRules.
faFilterItems(psText, plNoRead) {
    aItems := [], iNextLine := 1
    for sLine in StrSplit(psText, "`n") {
        iNext := iNextLine, iNextLine += StrLen(sLine) + 1
        for sPiece in StrSplit(sLine, "|") {   ; several items in one line (Rafael, 2026-12-25)
            iStart := iNext + StrLen(sPiece) - StrLen(LTrim(sPiece, " `t`r")), iNext += StrLen(sPiece) + 1
            sItem := Trim(sPiece, " `t`r")
            if (sItem = "")
                continue
            if (SubStr(sItem, 1, 1) = ";")   ; comment to the end of the line
                break
            sTwo := SubStr(sItem, 1, 2), sOne := SubStr(sItem, 1, 1)
            if InStr("|!+|+!|^+|+^|", "|" sTwo "|")
                sSign := "!+"
            else if ((sTwo = "!!" || sTwo = "^^") && plNoRead)
                sSign := "!!"
            else
                sSign := sOne = "!" || sOne = "^" ? "!" : sOne = "+" ? "+" : ""
            sRest := SubStr(sItem, StrLen(sSign) + 1), sBody := LTrim(sRest, " `t")
            aItems.Push({sSign: sSign, sBody: sBody, sItem: sItem, iStart: iStart, iBody: iStart + StrLen(sItem) - StrLen(sBody)})
        }
    }
    return aItems
}

; An item as the program writes it: with a space after the sign, so that the sign is easy to see (Rafael, 2026-12-26).
fsItemText(psSign, psBody) => psSign (psSign = "" ? "" : " ") psBody

; Adds an item to a filter text, at the end, when it is not there yet; the opposite one (! or no !) is taken out.
;   psSign, psBody - see faFilterItems.
fsAddItem(psText, psSign, psBody) {
    sOpposite := psSign = "" ? "!" : psSign = "!" ? "" : psSign = "+" ? "!+" : psSign = "!+" ? "+" : "none", lPresent := false
    for oItem in faFilterItems(psText, true)
        lPresent := lPresent || (oItem.sSign = psSign && oItem.sBody = psBody)
    sText := RTrim(fsRebuildItems(psText, true, (poItem) => poItem.sSign = sOpposite && poItem.sBody = psBody ? "drop" : ""), " `t`r`n")
    return lPresent ? sText : sText (sText = "" ? "" : "`n") fsItemText(psSign, psBody)
}

; Filter text with some items taken out or commented out; the other items and lines stay as typed.
;   psText, plNoRead - see faFilterItems; pfWhat - gets each item, returns "drop", "comment" or "" (leave it).
fsRebuildItems(psText, plNoRead, pfWhat) {
    oWhat := Map(), aLines := [], iNextLine := 1
    for oItem in faFilterItems(psText, plNoRead)
        if ((sWhat := pfWhat(oItem)) != "")
            oWhat[oItem.iStart] := {sWhat: sWhat, sItem: oItem.sItem}
    for sLine in StrSplit(psText, "`n") {
        iNext := iNextLine, iNextLine += StrLen(sLine) + 1, aKept := [], aComments := [], lChanged := false
        for sPiece in StrSplit(sLine, "|") {
            iStart := iNext + StrLen(sPiece) - StrLen(LTrim(sPiece, " `t`r")), iNext += StrLen(sPiece) + 1
            if !oWhat.Has(iStart) {
                aKept.Push(sPiece)
                continue
            }
            lChanged := true
            if (oWhat[iStart].sWhat = "comment")   ; in a line of its own: `;` goes to the end of the line
                aComments.Push("`; " oWhat[iStart].sItem)
        }
        if (!lChanged || Trim(sKept := fsJoinArray(aKept, "|")) != "")
            aLines.Push(lChanged ? Trim(sKept) : sLine)
        aLines.Push(aComments*)
    }
    return fsJoinArray(aLines, "`n")
}

; Parses a filter box. Returns {aInclude, aExclude, aNoRead: foMakeRule objects; aListIn, aListOut: foMakeList objects;
; lIncludes: something is included, so the rest is left out; oInclude, oExclude, oNoRead: foRuleIndex objects;
; oSumFiles: see foSumFileRules}. The lists are read by fLoadFilterLists.
;   psText - filter box text; plNoRead - false for the box "Inside archives", which has no "!!" items (nor lists: fStartRepack refuses them).
foParseFilterRules(psText, plNoRead := true) {
    oRules := {aInclude: [], aExclude: [], aNoRead: [], aListIn: [], aListOut: [], oSumFiles: Map()}
    for oItem in faFilterItems(psText, plNoRead) {
        if (oItem.sSign = "+" || oItem.sSign = "!+") {
            if (oItem.sBody != "")
                (oItem.sSign = "+" ? oRules.aListIn : oRules.aListOut).Push(foMakeList(oItem))
        } else if (oRule := foMakeRule(oItem.sBody))
            (oItem.sSign = "!!" ? oRules.aNoRead : oItem.sSign = "!" ? oRules.aExclude : oRules.aInclude).Push(oRule)
    }
    oRules.lIncludes := oRules.aInclude.Length + oRules.aListIn.Length > 0
    oRules.oInclude := foRuleIndex(oRules.aInclude), oRules.oExclude := foRuleIndex(oRules.aExclude), oRules.oNoRead := foRuleIndex(oRules.aNoRead)
    return oRules
}

; ----------------------------------------------------------------------------- filters: patterns
; Splits a pattern into its parts. Returns [{iPos: 1-based position, sRaw: as typed, sRegex, sLiteral: the character it
; stands for ("" for wildcards), oClass: foReadClass object or ""}]. A run of # is one part.
;   psPattern - item without its sign, with "\" only.
faPatternTokens(psPattern) {
    aTokens := [], iPos := 1, iLength := StrLen(psPattern)
    while (iPos <= iLength) {
        sChar := SubStr(psPattern, iPos, 1), oClass := ""
        if (SubStr(psPattern, iPos, 3) = "**\")
            oToken := {sRaw: "**\", sRegex: "(?:.*\\)?", sLiteral: ""}   ; zero or more folders
        else if (SubStr(psPattern, iPos, 2) = "**")
            oToken := {sRaw: "**", sRegex: ".*", sLiteral: ""}
        else if (sChar = "*")
            oToken := {sRaw: "*", sRegex: "[^\\]*", sLiteral: ""}
        else if (sChar = "?")
            oToken := {sRaw: "?", sRegex: "[^\\]", sLiteral: ""}
        else if (sChar = "#")
            oClass := foDigits(psPattern, iPos), oToken := {sRaw: oClass.sRaw, sRegex: oClass.sRegex, sLiteral: ""}
        else if (sChar = "[" && (oClass := foReadClass(psPattern, iPos)))
            oToken := {sRaw: oClass.sRaw, sRegex: oClass.sRegex, sLiteral: oClass.sLiteral}
        else
            oToken := {sRaw: sChar, sRegex: (InStr("\.^$+()[]{}|", sChar) ? "\" : "") sChar, sLiteral: sChar}
        oToken.iPos := iPos, oToken.oClass := oClass
        aTokens.Push(oToken), iPos += StrLen(oToken.sRaw)
    }
    return aTokens
}

; The # that follow one another at a position, one digit each, as a foReadClass object.
foDigits(psPattern, piPos) {
    iCount := 1
    while (SubStr(psPattern, piPos + iCount, 1) = "#")
        iCount++
    return {sRaw: SubStr(psPattern, piPos, iCount), sRegex: "[0-9]" (iCount = 1 ? "" : "{" iCount "}"), sLiteral: "", lNegated: false
        , aMembers: [["0", "9"]], iMin: iCount, iMax: iCount}
}

; Characters of a real name as the parts of a pattern, see faPatternTokens.
faPlainTokens(psText) {
    aTokens := []
    Loop Parse psText
        aTokens.Push({iPos: A_Index, sRaw: A_LoopField, sRegex: (InStr("\.^$*+?()[]{}|", A_LoopField) ? "\" : "") A_LoopField, sLiteral: A_LoopField, oClass: ""})
    return aTokens
}

; Reads the character class that starts at a [, with its count. Returns {sRaw, sRegex, sLiteral: the character when the
; class is only one, lNegated, aMembers: [[first, last]], iMin, iMax (-1 = no limit)}, or "" when it is plain text.
; As in .gitignore, a ] right after [ or [^ and a - at an end are members, and ! negates as ^ does.
;   psPattern - see faPatternTokens; piPos - position of the [.
foReadClass(psPattern, piPos) {
    lNegated := InStr("^!", SubStr(psPattern, piPos + 1, 1)) && piPos < StrLen(psPattern)
    iFirst := piPos + 1 + lNegated
    iEnd := iFirst < StrLen(psPattern) ? InStr(psPattern, "]", , iFirst + 1) : 0
    if (!iEnd || InStr(sMembers := SubStr(psPattern, iFirst, iEnd - iFirst), "\"))
        return ""
    aMembers := [], sSet := "", iPos := 1
    while (iPos <= StrLen(sMembers)) {
        sFrom := sTo := fsCharAt(sMembers, iPos), iPos += StrLen(sFrom)
        if (SubStr(sMembers, iPos, 1) = "-" && iPos < StrLen(sMembers))
            sTo := fsCharAt(sMembers, iPos + 1), iPos += 1 + StrLen(sTo)
        if (Ord(sFrom) > Ord(sTo))   ; written backwards
            sSwap := sFrom, sFrom := sTo, sTo := sSwap
        aMembers.Push([sFrom, sTo])
        if (Ord(sFrom) < 0x5C && Ord(sTo) > 0x5C)   ; never the \
            sSet .= fsInClass(sFrom) "-\[\]-" fsInClass(sTo)
        else
            sSet .= fsInClass(sFrom) (sFrom == sTo ? "" : "-" fsInClass(sTo))
    }
    oClass := {lNegated: lNegated, aMembers: aMembers, iMin: 1, iMax: 1, sLiteral: ""}
    sCount := foReadCount(psPattern, iEnd + 1, oClass)
    oClass.sRaw := SubStr(psPattern, piPos, iEnd - piPos + 1) sCount
    sSet := (lNegated ? "[^\\\x01" : "[") sSet "]"   ; \x01: see flMatchesAny
    oClass.sRegex := oClass.iMax = 0 ? "(?!" sSet ")" : sSet (sCount = "" ? "" : "{" oClass.iMin "," (oClass.iMax < 0 ? "" : oClass.iMax) "}")
    if (sCount = "" && !lNegated && aMembers.Length = 1 && aMembers[1][1] == aMembers[1][2])
        oClass.sLiteral := aMembers[1][1]
    return oClass

    fsInClass(psChar) => (InStr("\]^-[", psChar) ? "\" : "") psChar
    fsCharAt(psText, piAt) => SubStr(psText, piAt, (NumGet(StrPtr(psText), (piAt - 1) * 2, "UShort") & 0xFC00) = 0xD800 ? 2 : 1)   ; surrogate pair
}

; Reads the count after a class ({4}, {1,3}, {2,} or {,3}, as in regular expressions) into iMin and iMax. Returns its
; text, or "" when there is none (then the braces are plain text).
;   psPattern - see faPatternTokens; piPos - position after the ]; poClass - class to fill.
foReadCount(psPattern, piPos, poClass) {
    if (SubStr(psPattern, piPos, 1) != "{" || !(iEnd := InStr(psPattern, "}", , piPos)))
        return ""
    sCount := SubStr(psPattern, piPos + 1, iEnd - piPos - 1), aLimits := StrSplit(sCount, ",")
    if (aLimits.Length > 2 || sCount = "" || sCount = ",")
        return ""
    for sLimit in aLimits
        if (sLimit != "" && !(StrLen(sLimit) <= 4 && RegExMatch(sLimit, "^[0-9]+$")))
            return ""
    iMin := aLimits[1] = "" ? 0 : Integer(aLimits[1])
    iMax := aLimits.Length = 1 ? iMin : aLimits[2] = "" ? -1 : Integer(aLimits[2])
    if (iMax >= 0 && iMax < iMin)
        return ""
    poClass.iMin := iMin, poClass.iMax := iMax
    return "{" sCount "}"
}

; Converts the text of one item into a rule {sRegex, sLiteral: the text it stands for ("" when it has wildcards),
; lDirOnly: folder rule, lAnchored: counts from the searched folder, lByName: only the name matters, aTokens}, or ""
; when it is empty.
;   psPattern - item without its sign, e.g. "*.mkv", "\2024\", "docs\*.iso".
foMakeRule(psPattern) {
    sPattern := StrReplace(psPattern, "/", "\")
    lDirOnly := SubStr(sPattern, -1) = "\", lAnchored := SubStr(sPattern, 1, 1) = "\"
    sPattern := Trim(sPattern, "\")
    if (SubStr(sPattern, 1, 3) = "**\")   ; any level: what an item without the first \ already means
        lAnchored := false, sPattern := LTrim(SubStr(sPattern, 4), "\")
    if (sPattern = "")
        return ""
    return foTokenRule(faPatternTokens(sPattern), lDirOnly, lAnchored)
}

; Rule made of the parts of a pattern, see foMakeRule.
foTokenRule(paTokens, plDirOnly, plAnchored) {
    oRule := {sRegex: "", sLiteral: "", lDirOnly: plDirOnly, lAnchored: plAnchored, lByName: !plAnchored, aTokens: paTokens}
    lWildcards := false
    for oToken in oRule.aTokens {
        oRule.sRegex .= oToken.sRegex, oRule.sLiteral .= oToken.sLiteral
        lWildcards := lWildcards || oToken.sLiteral = ""
        if (oToken.sRaw = "\" || SubStr(oToken.sRaw, 1, 2) = "**")
            oRule.lByName := false
    }
    if lWildcards
        oRule.sLiteral := ""
    return oRule
}

; Rules arranged to be tested all at once (flAnyRuleMatches): the ones without wildcards are looked up by path, or by
; the end of the path, so hundreds of them cost the same as one; the others are joined in one regular expression.
; Also what flFolderMayHoldIncluded needs: lHoldAnywhere and aHoldRegexes.
;   paRules - foMakeRule objects.
foRuleIndex(paRules) {
    oIndex := {oFiles: foRuleSet(), oFolders: foRuleSet(), oFolderResults: Map(), aLists: [], lHoldAnywhere: false, aHoldRegexes: []}
    aHold := []
    for oRule in paRules {
        oSet := oRule.lDirOnly ? oIndex.oFolders : oIndex.oFiles
        if (oRule.sLiteral != "") {
            if oRule.lAnchored
                oSet.oPaths[StrUpper(oRule.sLiteral)] := true
            else {
                StrReplace(oRule.sLiteral, "\", , , &iSlashes)
                oSet.oEnds[StrUpper(oRule.sLiteral)] := true, oSet.oEndParts[iSlashes + 1] := true
            }
        } else if oRule.lByName
            oSet.aNameRegexes.Push(oRule.sRegex)
        else
            oSet.aPathRegexes.Push((oRule.lAnchored ? "" : "(?:.*\\)?") oRule.sRegex)
        if ((sHold := fsHoldRegex(oRule)) = "*")
            oIndex.lHoldAnywhere := true
        else if (sHold != "")
            aHold.Push(sHold)
    }
    for oSet in [oIndex.oFiles, oIndex.oFolders] {
        oSet.lAny := oSet.oPaths.Count + oSet.oEnds.Count + oSet.aNameRegexes.Length + oSet.aPathRegexes.Length > 0
        oSet.aNameRegexes := faJoinRegexes(oSet.aNameRegexes), oSet.aPathRegexes := faJoinRegexes(oSet.aPathRegexes)
    }
    oIndex.aHoldRegexes := faJoinRegexes(aHold)
    return oIndex
}

; Empty set of rules for files or for folders, see foRuleIndex. oEndParts: how many names the texts of oEnds have.
foRuleSet() => {oPaths: Map(), oEnds: Map(), oEndParts: Map(), aNameRegexes: [], aPathRegexes: [], lAny: false}

; Joins patterns as alternatives of a few regular expressions (PCRE limits the size of one).
faJoinRegexes(paPatterns) {
    aJoined := [], sJoined := ""
    for iIndex, sPattern in paPatterns {
        sJoined .= (sJoined = "" ? "" : "|") sPattern
        if (StrLen(sJoined) > 6000 || iIndex = paPatterns.Length)
            aJoined.Push("iS)^\x01(?:" sJoined ")\x01$"), sJoined := ""
    }
    return aJoined
}

; Tells whether one of the regular expressions of faJoinRegexes matches a text. The text goes between two Chr(1): no name
; has it, and AutoHotkey's PCRE refuses some characters at the ends of a subject (see flRegExSafe).
flMatchesAny(paRegexes, psText) {
    for sRegex in paRegexes
        if RegExMatch(Chr(1) psText Chr(1), sRegex)
            return true
    return false
}

; Tells whether a path (of a file, or of one folder) matches a set of rules.
;   poSet - foRuleSet object; psRelPath - path relative to the searched folder (or full path when outside).
flSetMatches(poSet, psRelPath) {
    if !poSet.lAny
        return false
    if (poSet.oPaths.Count || poSet.oEnds.Count) {
        sUpper := StrUpper(psRelPath)
        if poSet.oPaths.Has(sUpper)
            return true
        for iParts in poSet.oEndParts   ; its last name, its last two names…
            if poSet.oEnds.Has(SubStr(sUpper, InStr(sUpper, "\", , -1, -iParts) + 1))
                return true
    }
    return (poSet.aNameRegexes.Length && flMatchesAny(poSet.aNameRegexes, SubStr(psRelPath, InStr(psRelPath, "\", , -1) + 1)))
        || (poSet.aPathRegexes.Length && flMatchesAny(poSet.aPathRegexes, psRelPath))
}

; Tells whether any of the rules matches a file: a file rule, a folder rule for one of the folders it is in, or a list
; that names it.
;   poIndex - foRuleIndex output; psPath - full path ("" = the lists do not count); psRelPath - path relative to the
;   searched folder (or full path when outside).
flAnyRuleMatches(poIndex, psPath, psRelPath) {
    if (psRelPath = "")
        return false
    if (psPath != "" && poIndex.aLists.Length) {
        sUpper := StrUpper(psPath)
        for oList in poIndex.aLists
            if (oList.oFiles.Has(sUpper) || flAnyRuleMatches(oList.oIndex, "", psPath) || flBelowMatches(oList))
                return true
    }
    if flSetMatches(poIndex.oFiles, psRelPath)
        return true
    iSlash := InStr(psRelPath, "\", , -1)
    return iSlash > 0 && poIndex.oFolders.lAny && flFolderRuleMatches(poIndex, SubStr(psRelPath, 1, iSlash - 1))

    flBelowMatches(poList) {
        for sBase in poList.aBases
            if ((sBelow := fsBelowFolder(psPath, sBase)) != "" && flAnyRuleMatches(poList.aBelow[A_Index], "", sBelow))
                return true
        return false
    }
}

; Path of a file or folder counted from a folder it is in, or "" when it is not below that folder.
;   psPath - full path; psFolder - full path of the folder.
fsBelowFolder(psPath, psFolder) {
    sStart := RTrim(psFolder, "\") "\"
    return SubStr(psPath, 1, StrLen(sStart)) = sStart ? SubStr(psPath, StrLen(sStart) + 1) : ""
}

; Tells whether a folder rule matches a folder or one of the folders it is in; each folder is tested once.
;   poIndex - foRuleIndex output; psFolder - folder path as in flAnyRuleMatches, not empty.
flFolderRuleMatches(poIndex, psFolder) {
    if poIndex.oFolderResults.Has(psFolder)
        return poIndex.oFolderResults[psFolder]
    iSlash := InStr(psFolder, "\", , -1)
    return poIndex.oFolderResults[psFolder] := (iSlash > 0 && flFolderRuleMatches(poIndex, SubStr(psFolder, 1, iSlash - 1)))
        || flSetMatches(poIndex.oFolders, psFolder)
}

; Tells whether a folder found while searching matches a folder exclusion (it is then not entered).
;   psRelPath - folder path relative to the root; psPath - its full path; poRules - foParseFilterRules output.
flFolderExcluded(psRelPath, psPath, poRules) {
    for oList in poRules.oExclude.aLists {
        if (oList.oIndex.oFolders.lAny && flFolderRuleMatches(oList.oIndex, psPath))
            return true
        for sBase in oList.aBases
            if (oList.aBelow[A_Index].oFolders.lAny && (sBelow := fsBelowFolder(psPath, sBase)) != "" && flFolderRuleMatches(oList.aBelow[A_Index], sBelow))
                return true
    }
    return poRules.oExclude.oFolders.lAny && flFolderRuleMatches(poRules.oExclude, psRelPath)
}

; Regular expression of the folders worth entering for an include rule: "*" = all of them (the rule counts at any level,
; or starts with "**"), "" = none (only files of the searched folder itself), else the folders on the way to what the
; rule names and, for a folder rule or after a "**", everything below.
fsHoldRegex(poRule) {
    if !poRule.lAnchored
        return "*"
    aParts := [], sPart := "", lBelow := poRule.lDirOnly
    for oToken in poRule.aTokens {
        if (SubStr(oToken.sRaw, 1, 2) = "**") {
            lBelow := true, sPart := ""
            break
        }
        if (oToken.sRaw = "\")
            aParts.Push(sPart), sPart := ""
        else
            sPart .= oToken.sRegex
    }
    if (poRule.lDirOnly && sPart != "")
        aParts.Push(sPart)
    if !aParts.Length
        return lBelow ? "*" : ""
    sRegex := lBelow ? "(?:\\.*)?" : ""
    Loop iPart := aParts.Length {
        sRegex := aParts[iPart] sRegex
        if (--iPart)
            sRegex := "(?:\\" sRegex ")?"
    }
    return sRegex
}

; Tells whether a folder found while searching can still hold files that the includes accept, so it is worth entering.
;   psRelPath - folder path relative to the root; psPath - its full path; poRules - foParseFilterRules output.
flFolderMayHoldIncluded(psRelPath, psPath, poRules) {
    if (!poRules.lIncludes || poRules.oInclude.lHoldAnywhere)
        return true
    for oList in poRules.oInclude.aLists {
        if (oList.oFolders.Has(StrUpper(psPath)) || flMatchesAny(oList.oIndex.aHoldRegexes, psPath))
            return true
        for sBase in oList.aBases
            if ((sBelow := fsBelowFolder(psPath, sBase)) != "" && (oList.aBelow[A_Index].lHoldAnywhere || flMatchesAny(oList.aBelow[A_Index].aHoldRegexes, sBelow)))
                return true
    }
    return flMatchesAny(poRules.oInclude.aHoldRegexes, psRelPath)
}

; ----------------------------------------------------------------------------- filters: lists (+ and !+)
; Reads the item of a list. Returns {sItem: as typed, sPath: its path, lAbsolute: the path is a whole one}. The path has
; no wildcards, only [[] and [#] for a real [ and #.
;   poItem - faFilterItems object.
foMakeList(poItem) {
    sBody := StrReplace(poItem.sBody, "/", "\"), sPath := ""
    for oToken in faPatternTokens(sBody)
        sPath .= oToken.sLiteral != "" ? oToken.sLiteral : oToken.sRaw
    lAbsolute := (flHasDrivePrefix(StrUpper(sPath)) && SubStr(sPath, 3, 1) = "\") || SubStr(sPath, 1, 2) = "\\"
    return {sItem: poItem.sItem, sPath: lAbsolute ? sPath : LTrim(sPath, "\"), lAbsolute: lAbsolute}
}

; Folders that the paths written in a list count from: the folder of the list when it is inside a base folder, as in any
; checksum file; otherwise the base folders, as if the list were in each of them.
;   psListPath - full path of the list; paBases - base folders.
faListBases(psListPath, paBases) {
    for sBase in paBases
        if flIsInFolder(psListPath, sBase)
            return [fsParentPath(psListPath)]
    return paBases
}

; Places where a list may be: its whole path, or its path from each of the base folders (never at any level: Rafael,
; 2026-12-26).
;   poList - foMakeList object; paBases - base folders.
faListPaths(poList, paBases) {
    if poList.lAbsolute
        return [fsFullPath(poList.sPath)]
    aPaths := []
    for sBase in paBases
        aPaths.Push(fsFullPath(RTrim(sBase, "\") "\" poList.sPath))
    return aPaths
}

; Items of a filter text whose list does not exist in any of its places. Returns faFilterItems objects.
;   psText, plNoRead - see faFilterItems; paBases - see faListPaths (none: only whole paths are checked).
faMissingLists(psText, plNoRead, paBases) {
    aMissing := []
    for oItem in faFilterItems(psText, plNoRead) {
        if ((oItem.sSign != "+" && oItem.sSign != "!+") || oItem.sBody = "")
            continue
        aPaths := faListPaths(foMakeList(oItem), paBases), lFound := !aPaths.Length
        for sPath in aPaths
            lFound := lFound || foQueryFile(sPath).lExists
        if !lFound
            aMissing.Push(oItem)
    }
    return aMissing
}

; Reads the lists of both kinds into the rules, from their places (faListPaths).
;   poRules - foParseFilterRules output; paBases - scanned folders; paErrors - receives the lists not found or not read.
fLoadFilterLists(poRules, paBases, paErrors) {
    for aSide in [[poRules.aListIn, poRules.oInclude], [poRules.aListOut, poRules.oExclude]]
        for oEntry in aSide[1] {
            lFound := false
            for sPath in faListPaths(oEntry, paBases) {
                if !foQueryFile(sPath).lExists
                    continue
                lFound := true
                oList := foReadFilterList(sPath, paBases)
                if (oList.sError != "")
                    paErrors.Push(fsLoc("errListRead", oEntry.sItem, sPath, oList.sError))
                else
                    aSide[2].aLists.Push(oList)
            }
            if !lFound
                paErrors.Push(fsLoc("errListMissing", oEntry.sItem))
        }
}

; Files that a list names. Returns {sError, oFiles: Map(full path in uppercase -> true), oFolders: the same for the
; folders on the way to them and for the folder of the list, oIndex: foRuleIndex, for full paths, of the lines of a text
; file with wildcards or a folder that name one place (foListRule), aBases: the folders its other lines count from,
; aBelow: their foRuleIndex, one for each of aBases, for paths counted from it}. Lists of the scan are read once
; (oApp.oListCache).
;   psPath - full path of the list; paBases - see fLoadFilterLists.
foReadFilterList(psPath, paBases) {
    if (oApp.oListCache.Has(psPath))
        return oApp.oListCache[psPath]
    oList := {sError: "", oFiles: Map(), oFolders: Map()}, aRules := []
    aNames := faListedNames(psPath, &aPatterns, &aBelowRules, &sError)
    oList.sError := sError, oList.aBases := aBelowRules.Length ? faListBases(psPath, paBases) : [], oList.aBelow := []
    for sBase in oList.aBases
        oList.aBelow.Push(foRuleIndex(aBelowRules))   ; one for each: the index remembers the folders it has tested
    for sBase in faListBases(psPath, paBases) {
        for sPattern in aPatterns
            if (oRule := foListRule(sBase, sPattern))
                aRules.Push(oRule)
        for sName in aNames {
            if !(A_Index & 255)
                fShowProgress(fsLoc("sbMatchingList", fsFileName(psPath), A_Index, aNames.Length))
            sFile := fsResolveReference(psPath, sBase, sName)
            if (sFile = "")
                continue
            sFile := StrUpper(sFile)
            oList.oFiles[sFile] := true
            fAddFolders(sFile)
        }
    }
    oList.oIndex := foRuleIndex(aRules)
    fAddFolders(StrUpper(psPath))   ; a checksum file that is also the list of a + has to be found by the scan
    oApp.oListCache[psPath] := oList
    fDebug("filter list " psPath ": " oList.oFiles.Count " file(s), " aRules.Length + aBelowRules.Length " pattern(s)" (sError = "" ? "" : ", " sError))
    return oList

    fAddFolders(psFile) {
        while (iSlash := InStr(psFile, "\", , -1)) {
            psFile := SubStr(psFile, 1, iSlash - 1)
            if oList.oFolders.Has(psFile)
                return
            oList.oFolders[psFile] := true
        }
    }
}

; Rule for a line of a text list that has wildcards or is a folder and names one place ("D:\…", "..\…"), made to be
; tested with full paths. Returns a foMakeRule object or "".
;   psBase - folder the list counts from; psPattern - the line.
foListRule(psBase, psPattern) {
    sPattern := StrReplace(psPattern, "/", "\"), lDirOnly := SubStr(sPattern, -1) = "\"
    if (Trim(sPattern, "\") = "")
        return ""
    lAbsolute := (flHasDrivePrefix(sPattern) && SubStr(sPattern, 3, 1) = "\") || SubStr(sPattern, 1, 2) = "\\"
    sFolder := "", aRest := []   ; whole folders before the first wildcard, and what comes after them
    for oToken in faPatternTokens(RTrim(sPattern, "\")) {
        aRest.Push(oToken)
        if (aRest.Length && oToken.sRaw = "\" && sFolder != "|") {
            for oPart in aRest
                if (oPart.sLiteral = "") {
                    sHeld := sFolder, sFolder := "|"   ; from here on everything is a pattern
                    break
                }
            if (sFolder != "|") {
                for oPart in aRest
                    sFolder .= oPart.sLiteral
                aRest := []
            }
        }
    }
    sFolder := sFolder = "|" ? sHeld : sFolder
    if (lDirOnly && aRest.Length <= 2 && fsPlain(aRest) ~= "^\.\.?$")   ; "..\" itself
        sFolder .= fsPlain(aRest), aRest := []
    sFolder := RTrim(fsFullPath(lAbsolute ? sFolder : RTrim(psBase, "\") "\" LTrim(sFolder, "\")), "\")
    if (sFolder = "")
        return ""
    aTokens := faPlainTokens(aRest.Length ? sFolder "\" : sFolder)
    aTokens.Push(aRest*)
    return foTokenRule(aTokens, lDirOnly, true)

    fsPlain(paTokens) {
        sText := ""
        for oToken in paTokens
            sText .= oToken.sLiteral = "" ? "*" : oToken.sLiteral
        return sText
    }
}

; Names written in a list: the ones of a checksum file, or the lines of a text file, which may be paths (quotes around
; them are dropped) or lines of checksums (SHA256SUMS.txt). The names of checksums are always real names (Rafael,
; 2026-12-26); the other lines follow the syntax of the filter box, without its signs: at any level below the folder the
; list counts from, unless they start with "\" (Rafael, 2026-12-26).
;   psPath - full path of the list; paPatterns - output: the lines with a whole path or a "..\" that have wildcards or are
;   folders; paBelow - output: foMakeRule objects of the lines that count from the folder of the list;
;   psError - output: error message ("" on success).
faListedNames(psPath, &paPatterns, &paBelow, &psError) {
    aNames := [], paPatterns := [], paBelow := [], psError := ""
    if flIsSumList(psPath) {
        oParsed := foCachedChecksumFile(psPath)
        psError := oParsed.sError = "online" ? fsLoc("errOnlineOnly") : oParsed.sError
        for oEntry in oParsed.aEntries
            aNames.Push(oEntry.sName)
        return aNames
    }
    if flSkipOnline(foQueryFile(psPath).iAttr, psPath) {
        psError := fsLoc("errOnlineOnly")
        return aNames
    }
    sText := fsReadTextFile(fsLongPath(psPath), &psError)
    oPlain := oApp.oPlainLines.Get(StrUpper(psPath), "")   ; lines corrected only for the program, see flConfirmFilters
    Loop Parse sText, "`n", "`r" {
        oLine := foListLine(oPlain ? oPlain.Get(Trim(A_LoopField), A_LoopField) : A_LoopField)
        if !oLine
            continue
        if oLine.lChecksum {
            aNames.Push(oLine.sName)
            continue
        }
        sName := StrReplace(oLine.sName, "/", "\"), lWildcards := RegExMatch(sName, "[*?\[#]")
        if RegExMatch(sName, "i)^(?:[a-z]:\\|\\\\)|(?:^|\\)\.\.?(?:\\|$)") {   ; one place
            oRule := lWildcards || SubStr(sName, -1) = "\" ? foTokenRule(faPatternTokens(sName), false, true) : ""
            if (oRule && (oRule.sLiteral = "" || SubStr(oRule.sLiteral, -1) = "\"))
                paPatterns.Push(sName)
            else
                aNames.Push(oRule ? oRule.sLiteral : sName)
        } else if (!lWildcards && SubStr(sName, 1, 1) != "\" && SubStr(sName, -1) != "\")   ; as foMakeRule, but fast: there may be many
            paBelow.Push({sRegex: "", sLiteral: sName, lDirOnly: false, lAnchored: false, lByName: !InStr(sName, "\"), aTokens: []})
        else if (oRule := foMakeRule(sName)) {
            if (oRule.lAnchored && !oRule.lDirOnly && oRule.sLiteral != "")
                aNames.Push(oRule.sLiteral)
            else
                paBelow.Push(oRule)
        }
    }
    return aNames
}

; Tells whether a list is a checksum file, by its extension; the others are text files.
flIsSumList(psPath) => oExtensionAlgorithms.Has(fsExtension(fsFileName(psPath), 2))

; Reads a line of a text list. Returns {sName, lChecksum: it is the line of a checksum}, or "" for an empty line or a
; comment.
foListLine(psLine) {
    sLine := Trim(psLine, " `t`r")
    if (sLine = "" || SubStr(sLine, 1, 1) = ";")
        return ""
    ; a hash of 32 digits or more: a shorter one may be part of a name (20240101 party.jpg)
    oEntry := foParseChecksumLine(LTrim(psLine), sLine, false)
    lChecksum := oEntry && StrLen(oEntry.sHash) >= 32
    sName := lChecksum ? oEntry.sName : Trim(sLine, '"')
    return sName = "" ? "" : {sName: sName, lChecksum: lChecksum}
}

; Paths of the scanned folders.
faRootPaths() {
    aPaths := []
    for oRoot in oApp.aRoots
        aPaths.Push(oRoot.sPath)
    return aPaths
}

; ----------------------------------------------------------------------------- size filter
; Parses a size field: a plain byte count or a number with a multiple suffix (k, m, g, t, p, any case;
; forms like "KiB" or "MB" are accepted too). The number is read first with the separators of the selected
; number format (thousands groups of exactly 3 digits); otherwise, without thousands separators, with ","
; or "." as the decimal mark. The multiples follow the "Size units" selector (binary 1024 or SI 1000).
; Returns {lOk, lEmpty, fNumber (the typed number), iUnit (0 = bytes, 1 = k ... 5 = P), iBytes}.
;   psText - field text.
foParseSize(psText) {
    psText := Trim(psText)
    if (psText = "")
        return {lOk: true, lEmpty: true, fNumber: 0, iUnit: 0, iBytes: -1}
    lUseUS := oApp.sNumberStyle = "us"
    sThousandsRegex := lUseUS ? "," : "\.", sDecimalRegex := lUseUS ? "\." : ","
    ; group 1: grouped number in the selected format; group 2: plain number; group 3: multiple
    if !flRegExSafe(psText) || !RegExMatch(psText, "i)^(?:(\d{1,3}(?:" sThousandsRegex "\d{3})+(?:" sDecimalRegex "\d+)?)|(\d+(?:[.,]\d+)?|[.,]\d+))"
        . "\s*(?:([kmgtp])i?b?|b?)$", &oMatch)
        return {lOk: false, lEmpty: false, fNumber: 0, iUnit: 0, iBytes: -1}
    if (oMatch[1] != "")
        sNumber := StrReplace(StrReplace(oMatch[1], lUseUS ? "," : "."), ",", ".")   ; drops the thousands separators
    else
        sNumber := StrReplace(oMatch[2], ",", ".")
    fNumber := Number(sNumber)
    iUnit := oMatch[3] = "" ? 0 : InStr("kmgtp", oMatch[3])
    iBase := oApp.sUnitStyle = "si" ? 1000 : 1024
    fByteCount := fNumber * (iBase ** iUnit)
    iBytes := fByteCount >= 9.2e18 ? 0x7FFFFFFFFFFFFFFF : Round(fByteCount)   ; beyond any real file size
    return {lOk: true, lEmpty: false, fNumber: fNumber, iUnit: iUnit, iBytes: iBytes}
}

; Returns a size-field text for a number and a multiple, in the selected number format (foParseSize reads
; it back), with no trailing zeros and the multiple in lowercase, e.g. "1.331,2m", "1,5g", "256".
;   pfNumber - value in the multiple; piUnit - 0 = bytes, 1 = k, 2 = m, 3 = g, 4 = t, 5 = p;
;   plGrouped - true to include thousands separators (field without focus), false while it is edited.
fsSizeFieldText(pfNumber, piUnit, plGrouped := true) {
    sPlain := RTrim(RTrim(Format("{:.10f}", pfNumber), "0"), ".")   ; keeps any typed decimals
    iPointPosition := InStr(sPlain, ".")
    iDecimals := iPointPosition ? StrLen(sPlain) - iPointPosition : 0
    aSuffixes := ["", "k", "m", "g", "t", "p"]
    sNumber := fsFormatNumber(pfNumber, iDecimals)
    if !plGrouped   ; only the decimal mark: removes the thousands separators
        sNumber := oApp.sNumberStyle = "us" ? StrReplace(sNumber, ",") : StrReplace(sNumber, ".")
    return sNumber aSuffixes[piUnit + 1]
}

; Size field "Focus"/"LoseFocus" events: removes the thousands separators while the field is edited and
; puts them back (with the multiple normalized to lowercase) when it loses the focus; an empty or invalid
; text is left as typed. On focus the whole text is selected.
;   poSizeEdit - edMinSize or edMaxSize; plFocused - true on "Focus", false on "LoseFocus".
fOnSizeFieldFocus(poSizeEdit, plFocused, *) {   ; * = the event's own parameters (bound handler)
    oParsed := foParseSize(poSizeEdit.Value)
    if (!oParsed.lOk || oParsed.lEmpty)
        return
    sNewText := fsSizeFieldText(oParsed.fNumber, oParsed.iUnit, !plFocused)
    if (sNewText != poSizeEdit.Value)
        poSizeEdit.Value := sNewText
    if (plFocused)
        SendMessage(0xB1, 0, -1, poSizeEdit)   ; EM_SETSEL: selects all
}

; "▲"/"▼" buttons of a size field: moves the value one multiple up (bytes → k → m → g → t → p) or down,
; keeping exactly the same size. It only acts when the new number is an exact whole number, tenth or
; quarter (whole bytes when going down to bytes), with no rounding; otherwise nothing happens.
;   poSizeEdit - edMinSize or edMaxSize; piDirection - +1 (▲, larger multiple) or -1 (▼, smaller multiple).
fStepSizeField(poSizeEdit, piDirection) {
    oParsed := foParseSize(poSizeEdit.Value)
    if (!oParsed.lOk || oParsed.lEmpty)
        return
    iNewUnit := oParsed.iUnit + piDirection
    if (iNewUnit < 0 || iNewUnit > 5)
        return
    ; works in hundredths (integers) so the tests are exact
    iHundredths := Round(oParsed.fNumber * 100)
    if (Abs(oParsed.fNumber * 100 - iHundredths) > 1e-6)
        return
    iBase := oApp.sUnitStyle = "si" ? 1000 : 1024
    if (piDirection > 0) {
        if Mod(iHundredths, iBase)   ; the larger multiple would need more than 2 decimals
            return
        iNewHundredths := iHundredths // iBase
    } else {
        iNewHundredths := iHundredths * iBase
        if (iNewUnit = 0 && Mod(iNewHundredths, 100))   ; bytes must be whole
            return
    }
    if (Mod(iNewHundredths, 10) && Mod(iNewHundredths, 25))   ; neither a tenth nor a quarter
        return
    poSizeEdit.Value := fsSizeFieldText(iNewHundredths / 100, iNewUnit)
    fUpdateButtonStates()
}

; Size "⇄" button: moves the value of the only filled size field of a range to the other one.
;   poMinEdit/poMaxEdit - the two fields of the range (sidecar range or scan filter).
fSwapSizeFields(poMinEdit, poMaxEdit) {
    sMinText := poMinEdit.Value
    poMinEdit.Value := poMaxEdit.Value
    poMaxEdit.Value := sMinText
    fUpdateButtonStates()
}

; ----------------------------------------------------------------------------- hashing
; Hash progress in the status bar.
fVerifyProgress(psLabel, pfFilePercent) => fShowProgress(psLabel " — " fsFormatNumber(pfFilePercent) " %")

; Computes one or more hashes of a file in a single read and returns them in lowercase hex, as an array in
; the order of paAlgorithms, or "" with the reason in psError ("canceled", "unsupported" or a system message).
;   psPath - full path; paAlgorithms - keys of oAlgorithms; psLabel - progress text; psError - output.
faHashFile(psPath, paAlgorithms, psLabel, &psError) {
    psError := ""
    fWorkOn(psPath)
    if flSkipOnline(foQueryFile(psPath).iAttr, psPath) {
        psError := fsLoc("errOnlineOnly")
        return ""
    }
    hFileHandle := fhOpenForRead(fsLongPath(psPath))
    if (hFileHandle = -1) {
        psError := OSError(A_LastError).Message
        return ""
    }
    try {
        iSize := 0
        DllCall("GetFileSizeEx", "Ptr", hFileHandle, "Int64*", &iSize)
        aAlgorithmObjects := []
        for sAlgorithm in paAlgorithms
            aAlgorithmObjects.Push(oAlgorithms[sAlgorithm])
        return faHashHandle(hFileHandle, aAlgorithmObjects, psLabel, iSize, &psError)
    } finally {
        DllCall("CloseHandle", "Ptr", hFileHandle)
    }
}

; Hashes of a file as faHashFile gives them or, when they come from the cloud, the MD5 that it has: the file is not
; read, and without such an MD5 it is an error.
;   piSource - see fiAskHashSource.
faHashOf(psPath, paAlgorithms, piSource, &psError) {
    if !flFromCloud(psPath, piSource)
        return faHashFile(psPath, paAlgorithms, fsLoc("sbHashing", fsShownPath(psPath)), &psError)
    psError := ""
    if ((sMd5 := fsDriveMd5(psPath, foQueryFile(psPath).iAttr)) != "")
        return [sMd5]   ; the callers ask for MD5 only
    psError := fsLoc("errNoCloudMd5")
    return ""
}

; Tells whether the hash of a file is the MD5 of the cloud, for an answer of fiAskHashSource.
flFromCloud(psPath, piSource) {
    if (piSource != 3)
        return piSource = 2
    iAttributes := foQueryFile(psPath).iAttr
    return flIsOnlineOnly(iAttributes) || flDriveOnlineOnly(psPath, iAttributes)
}

; Files whose content will be read, for the progress (fBeginWork).
faToRead(paFiles, piSource) {
    aFiles := []
    for sFile in paFiles
        if !flFromCloud(sFile, piSource)
            aFiles.Push(sFile)
    return aFiles
}

; Hashes the volumes of a split 7z in one read: the parts joined (the whole name.7z) and each part on its
; own. Returns [whole digest, part 1 digest, part 2 digest…] in lowercase hex, or "" with the reason in psError.
;   paParts - full paths in order; psAlgorithm - oAlgorithms key; psLabel - progress text; psError - output.
faHashVolumes(paParts, psAlgorithm, psLabel, &psError) {
    static oChunk := Buffer(1024 * 1024)
    psError := ""
    fWorkOn(paParts[1])
    iTotal := 0
    for sPart in paParts
        iTotal += Max(0, foQueryFile(sPart).iSize)
    oWhole := foHasherStart(oAlgorithms[psAlgorithm]), oPart := ""
    if !oWhole {
        psError := "unsupported"
        return ""
    }
    aDigests := [""], iBytesDone := 0
    try {
        for sPart in paParts {
            hFileHandle := fhOpenForRead(fsLongPath(sPart))
            if (hFileHandle = -1) {
                psError := fsFileName(sPart) ": " OSError(A_LastError).Message
                return ""
            }
            try {
                if !(oPart := foHasherStart(oAlgorithms[psAlgorithm])) {
                    psError := "unsupported"
                    return ""
                }
                loop {
                    if oApp.lCancel {
                        psError := "canceled"
                        return ""
                    }
                    iBytesRead := 0
                    if !DllCall("ReadFile", "Ptr", hFileHandle, "Ptr", oChunk, "UInt", oChunk.Size, "UInt*", &iBytesRead, "Ptr", 0) {
                        psError := fsFileName(sPart) ": " OSError(A_LastError).Message
                        return ""
                    }
                    if (iBytesRead = 0)
                        break
                    if !(flHasherUpdate(oWhole, oChunk, iBytesRead) && flHasherUpdate(oPart, oChunk, iBytesRead))
                        return ""
                    iBytesDone += iBytesRead
                    fAddWork(iBytesRead)
                    fVerifyProgress(psLabel, iTotal ? iBytesDone * 100 / iTotal : 100)
                }
                if ((sDigest := fsHasherFinish(oPart)) = "")
                    return ""
                aDigests.Push(sDigest)
            } finally {
                DllCall("CloseHandle", "Ptr", hFileHandle)
                if (IsObject(oPart) && oPart.hHashObject)
                    DllCall("bcrypt\BCryptDestroyHash", "Ptr", oPart.hHashObject)
                oPart := ""
            }
        }
        if ((aDigests[1] := fsHasherFinish(oWhole)) = "")
            return ""
        return aDigests
    } finally {
        if oWhole.hHashObject
            DllCall("bcrypt\BCryptDestroyHash", "Ptr", oWhole.hHashObject)
    }
}

; Hashes a whole open file with one or more algorithms at once (each block read is fed to every hasher),
; with progress and cancel support; returns the array of hex digests or "" with the reason in psError.
;   phFileHandle - handle from fhOpenForRead; paAlgorithmObjects - oAlgorithms entries; psLabel - progress
;   text; piTotalBytes - file size (for the percentage); psError - output: "canceled", "unsupported" or a message.
faHashHandle(phFileHandle, paAlgorithmObjects, psLabel, piTotalBytes, &psError) {
    static oChunk := Buffer(1024 * 1024)
    aHashers := []
    try {
        for oAlgorithm in paAlgorithmObjects {
            if !(oHasher := foHasherStart(oAlgorithm)) {
                psError := "unsupported"
                return ""
            }
            aHashers.Push(oHasher)
        }
        iBytesDone := 0
        loop {
            if (oApp.lCancel) {
                psError := "canceled"
                return ""
            }
            iBytesRead := 0
            if !DllCall("ReadFile", "Ptr", phFileHandle, "Ptr", oChunk, "UInt", oChunk.Size, "UInt*", &iBytesRead, "Ptr", 0) {
                psError := OSError(A_LastError).Message
                return ""
            }
            if (iBytesRead = 0)
                break
            for oHasher in aHashers
                if !flHasherUpdate(oHasher, oChunk, iBytesRead)
                    return ""
            iBytesDone += iBytesRead
            fAddWork(iBytesRead)
            fVerifyProgress(psLabel, piTotalBytes ? iBytesDone * 100 / piTotalBytes : 100)
        }
        aDigests := []
        for oHasher in aHashers {
            if ((sDigest := fsHasherFinish(oHasher)) = "")
                return ""
            aDigests.Push(sDigest)
        }
        return aDigests
    } finally {
        for oHasher in aHashers
            if (oHasher.hHashObject)
                DllCall("bcrypt\BCryptDestroyHash", "Ptr", oHasher.hHashObject)
    }
}

; Starts a hash computation and returns the hasher object {sEngine, hHashObject, iCrc, oState, iUpdateOp,
; iFinalOp, iDigestBytes}, or "" when the algorithm is not available on this computer.
;   poAlgorithm - oAlgorithms entry.
foHasherStart(poAlgorithm) {
    static oProviders := Map()
    oHasher := {sEngine: poAlgorithm.sEngine, hHashObject: 0, iCrc: 0, oState: "", iUpdateOp: 0, iFinalOp: 0, iDigestBytes: 0}
    if (poAlgorithm.sEngine = "crc32")
        return oHasher
    if (poAlgorithm.sEngine = "cng") {
        if !oProviders.Has(poAlgorithm.sCngId) {
            hProviderHandle := 0
            if DllCall("bcrypt\BCryptOpenAlgorithmProvider", "Ptr*", &hProviderHandle, "Str", poAlgorithm.sCngId, "Ptr", 0, "UInt", 0, "UInt")
                return ""
            oProviders[poAlgorithm.sCngId] := hProviderHandle
        }
        hHashObject := 0
        if DllCall("bcrypt\BCryptCreateHash", "Ptr", oProviders[poAlgorithm.sCngId], "Ptr*", &hHashObject, "Ptr", 0, "UInt", 0, "Ptr", 0, "UInt", 0, "UInt", 0, "UInt")
            return ""
        oHasher.hHashObject := hHashObject, oHasher.iDigestBytes := poAlgorithm.iHexLength // 2
        return oHasher
    }
    hCodeAddress := fhHashCode()
    if !hCodeAddress
        return ""
    oHasher.oState := Buffer(DllCall(hCodeAddress, "Int", 10, "Ptr", 0, "Ptr", 0, "Int64", 0, "Int64"), 0)
    iInitOp := poAlgorithm.iCodeOp
    oHasher.iUpdateOp := iInitOp + 1
    oHasher.iFinalOp := poAlgorithm.sExtension = "xxh128" ? iInitOp + 3 : iInitOp + 2
    oHasher.iDigestBytes := poAlgorithm.iHexLength // 2
    DllCall(hCodeAddress, "Int", iInitOp, "Ptr", oHasher.oState, "Ptr", 0, "Int64", poAlgorithm.iRate, "Int64")
    return oHasher
}

; Feeds a block of data to a hasher; returns false on a CNG failure.
;   poHasher - foHasherStart output; poData - Buffer; piByteCount - bytes to hash from its start.
flHasherUpdate(poHasher, poData, piByteCount) {
    if (poHasher.sEngine = "crc32") {
        poHasher.iCrc := DllCall("ntdll\RtlComputeCrc32", "UInt", poHasher.iCrc, "Ptr", poData, "Int", piByteCount, "UInt")
        return true
    }
    if (poHasher.sEngine = "cng")
        return !DllCall("bcrypt\BCryptHashData", "Ptr", poHasher.hHashObject, "Ptr", poData, "UInt", piByteCount, "UInt", 0, "UInt")
    DllCall(fhHashCode(), "Int", poHasher.iUpdateOp, "Ptr", poHasher.oState, "Ptr", poData, "Int64", piByteCount, "Int64")
    return true
}

; Finishes a hasher and returns the digest in lowercase hex ("" on a CNG failure).
;   poHasher - foHasherStart output.
fsHasherFinish(poHasher) {
    if (poHasher.sEngine = "crc32")
        return Format("{:08x}", poHasher.iCrc)
    oDigest := Buffer(poHasher.iDigestBytes, 0)
    if (poHasher.sEngine = "cng") {
        if DllCall("bcrypt\BCryptFinishHash", "Ptr", poHasher.hHashObject, "Ptr", oDigest, "UInt", oDigest.Size, "UInt", 0, "UInt")
            return ""
    } else
        DllCall(fhHashCode(), "Int", poHasher.iFinalOp, "Ptr", poHasher.oState, "Ptr", oDigest, "Int64", 0, "Int64")
    sHexDigest := ""
    loop oDigest.Size
        sHexDigest .= Format("{:02x}", NumGet(oDigest, A_Index - 1, "UChar"))
    return sHexDigest
}

; Releases a hasher's CNG object (embedded-code and CRC hashers hold no handle).
fHasherFree(poHasher) {
    if (poHasher.hHashObject)
        DllCall("bcrypt\BCryptDestroyHash", "Ptr", poHasher.hHashObject), poHasher.hHashObject := 0
}

; Returns the address of the embedded hash code (BLAKE3, XXH3-64/128, SHA3-256/512), loading it into
; executable memory on first use; 0 when that fails. Built from src\hashcore.c (see src\build.sh); entry
; point at offset 0: long long entry(int op, void *state, void *data, unsigned long long len).
fhHashCode() {
    static hCodeAddress := -1
    if (hCodeAddress != -1)
        return hCodeAddress
    hCodeAddress := 0
    sBase64 := fsHashCodeBase64()
    iByteCount := 0
    if !DllCall("crypt32\CryptStringToBinaryW", "Str", sBase64, "UInt", 0, "UInt", 1, "Ptr", 0, "UInt*", &iByteCount, "Ptr", 0, "Ptr", 0)
        return 0
    ; MEM_COMMIT | MEM_RESERVE, PAGE_READWRITE; made executable (and read-only) after the copy
    hMemory := DllCall("VirtualAlloc", "Ptr", 0, "UPtr", iByteCount, "UInt", 0x3000, "UInt", 0x04, "Ptr")
    if !hMemory
        return 0
    iOldProtection := 0
    if (!DllCall("crypt32\CryptStringToBinaryW", "Str", sBase64, "UInt", 0, "UInt", 1, "Ptr", hMemory, "UInt*", &iByteCount, "Ptr", 0, "Ptr", 0)
        || !DllCall("VirtualProtect", "Ptr", hMemory, "UPtr", iByteCount, "UInt", 0x20, "UInt*", &iOldProtection)) {   ; PAGE_EXECUTE_READ
        DllCall("VirtualFree", "Ptr", hMemory, "UPtr", 0, "UInt", 0x8000)
        return 0
    }
    DllCall("FlushInstructionCache", "Ptr", DllCall("GetCurrentProcess", "Ptr"), "Ptr", hMemory, "UPtr", iByteCount)
    hCodeAddress := hMemory
    return hCodeAddress
}

; Returns the embedded hash code as Base64 text (hashcore.bin, built by src\build.sh; SHA-256 of the binary:
; 84fe3af4e6047768c5a9eeae6186847d3156a1dacdaa95da66100f5c4124a96a).
fsHashCodeBase64() {
    sBase64 := ""
    sBase64 .= "g/kKD4fJFQAAQVeJyUFWQVVNicVMjQUFPgAAQVRVV1ZTSInTSIHseAEAAEljFIgPKbQk0AAAAEwBwg8pvCTgAAAARA8phCTwAAAARA8pjCQAAQAARA8plCQQ"
    sBase64 .= "AQAARA8pnCQgAQAARA8ppCQwAQAARA8prCRAAQAARA8ptCRQAQAARA8pvCRgAQAA/+IPH0AASMeDwAAAAAAAAABmRQ/vwESJi8gAAADHg8wAAAAAAAAARA8R"
    sBase64 .= "A0QPEUMQRA8RQyBEDxFDMEQPEUNARA8RQ1BEDxFDYEQPEUNwRA8Rg4AAAABEDxGDkAAAAEQPEYOgAAAARA8Rg7AAAAC4AQAAAA8otCTQAAAADyi8JOAAAABE"
    sBase64 .= "DyiEJPAAAABEDyiMJAABAABEDyiUJBABAABEDyicJCABAABEDyikJDABAABEDyisJEABAABEDyi0JFABAABEDyi8JGABAABIgcR4AQAAW15fXUFcQV1BXkFf"
    sBase64 .= "ww8fgAAAAAC4OAcAAOuGZg8fhAAAAAAAZkQPbx23PgAAZkUP7+1mRA9vJbk+AADHQ3AAAAAASMdDIAAAAABIx0NoAAAAAEQPERtEDxFjEEQPEWsoRA8RazhE"
    sBase64 .= "DxFrSEQPEWtY6Sj///9MicpMie5Iid/o8h8AAOkV////Dx9EAACLa2xFMcnzD28r8w9vSxDzD29jKIXt8w9vUzhEi3NwDylsJDBBD5TBi0toSItTIA8pTCRA"
    sBase64 .= "8w9vc0jzD297WEWJyA8pZCRQQYPIAg8pVCRgDyl0JHAPKbwkgAAAAEWF9g+OVBMAAESJ8EyNfCRQTI1kJDBmD28t3j0AAEjB4AVmD28l4j0AAEiNLANIjUQD"
    sBase64 .= "4EGNXv9IicdJietIweMFTI20JJAAAABIKd9JKftBg+MgD4TTCwAASIk8JE2J8UyJ50yJ/ujRGQAA8w9vRVRIizwkMdLzD29dZEiD7SAPKWwkMGYPb4wkkAAA"
    sBase64 .= "AA8pRCRQuUAAAABBuAQAAABmD2+UJKAAAAAPKVwkYA8pTCRwDymUJIAAAAAPKWQkQEg57w+FZgsAAEG4DAAAAE2J8UyJ/kyJ5+hiGQAA8w9+hCSQAAAA8w9+"
    sBase64 .= "rCSYAAAA8w9+lCSgAAAA8w9+pCSoAAAA8w9+PWY9AABmD2/YZg9h3WYPb/JmD3DLTmYPb9hmD2H0Zg9h3WYPcPZOZkQPb8dmD2HZZg9vymYPYcxmD2HOZg9v"
    sBase64 .= "92ZED9vBZg9x0QhmD9vzZg9x0whmD9vPZkEPZ/BmD9vfZg9w9ghmD2fZZg9vyGYPctEQZg9y0BhmRA9wwwhmD2/dZg9y1RhmRA9vyWYPctMQZkQPYctmD2HL"
    sBase64 .= "Zg9v2mYPctMQZg9y0hhmRQ9wyU5mQQ9hyWZED2/MZkQPb9NmQQ9y0RBmD3LUGGYP289mRQ9h0WZBD2HZZkUPcNJOZkEPYdpmD9vfZg9ny2YPb9hmD2HFZg9h"
    sBase64 .= "3WYPb+pmD2HUZg9h7GZED3DLTmYPcMkIZkQPcNVOZkEPYcFmD2/mZkEPYdJmD9vHZg9g8WYP29dmQQ9v+GYPYOFmD2fCZg9w1k5mD2/MZg9wwAhmRA9vymZE"
    sBase64 .= "D2DAZg9g+GZFD3DATmYPYOdmD2DPZkEPYNBmD3DcTmZFD2DIZkEP1k0AZg9w6k5mQQ/WXQhmRQ/WTRBmQQ/WbRjpIPz//w8fhAAAAAAAZg9vHYg7AABmRA9v"
    sBase64 .= "LY87AABIx0NAAAAAAGZED281jjsAAEjHQ0gAAAAAZkQPbz2NOwAADxEbRA8RaxBEDxFzIEQPEXsw6c77//9mDx9EAABMAUtATYXJD4S7+///i0tITI2zkAAA"
    sBase64 .= "AL2xeTee8w9+HWQ7AACB+QAEAAAPhGABAAC4AAQAAEGJzynIS40MPkw5yEkPR8FMjVD/SYP6Bg+GDQMAAEmBx5AAAABNjWUBTo0EO02Jw00p40Ux5EmD+w4P"
    sBase64 .= "h6sJAABIicKD4gcPhIsAAABIg/oBdHJIg/oCdF5Ig/oDdEpIg/oEdDZIg/oFdCJIg/oGdA5BD7Z1AEG8AQAAAECIMUcPtkQlAEaIBCFJg8QBRw+2XCUARogc"
    sBase64 .= "IUmDxAFDD7Z8JQBCiDwhSYPEAUcPtnwlAEaIPCFJg8QBRw+2VCUARogUIUmDxAFDD7ZUJQBCiBQhSYPEAUw54HRkQw+2dCUAQog0IUcPtkQlAUaIRCEBRw+2"
    sBase64 .= "XCUCRohcIQJDD7Z8JQNCiHwhA0cPtnwlBEaIfCEERw+2VCUFRohUIQVDD7ZUJQZCiFQhBkMPtnQlB0KIdCEHSYPECEw54HWgDx9AAItLSEkBxQHBiUtISSnB"
    sBase64 .= "D4RE+v//gfkABAAAD4Wg/v//TImMJNgBAABMjSWROAAATI27kAQAAEyJrCTQAQAATYn1Dx+AAAAAAEyJ4kyJ7kiJ30mDxUDoRiEAAEmDxAhNOe915UyLA0iL"
    sBase64 .= "cwhIv+rFrIM00+vDSbrFgaD/+hNj60iLQxBMi2MYSb8XDd1Rt/DaSWYP1ltITInCSYnzTIuMJNgBAADzRA9vi1AEAABIweovScHrL0iJwfNED2+TYAQAAEkx"
    sBase64 .= "0Ewx3kjB6S9EDxFLUEkx+Ewx1kiLeyBIMchMD6/FTDH4TItTKEyLezBID6/1TIusJNABAABEDxFTYEi60xZVJinUaJ5JuysWvlh9R6H8SA+vxUi5j/i40XrQ"
    sBase64 .= "Mc7zRA9vm3AEAADzRA9vo4AEAABMiQNNieBIiXMISIn+ScHoL0jB7i9NMcRIiUMQTInQSDH3STHUSItTOEjB6C9MMd9MD6/lSTHCuAAEAABID6/9STHKRA8R"
    sBase64 .= "W3BJuEXLOo+VFgQoTA+v1UQPEaOAAAAATInxSL6v1/vKu0tAfkyJYxhNifxIiXsgSInXScHsL0jB7y9NMedMiVMoSDH6TTHHSDHyTA+v/UgPr9VJOcFJD0bB"
    sBase64 .= "TIl7MEUx/0yNUP9IiVM4SYP6Bg+H+vz//w8fgAAAAABFMeTpDf3//w8fhAAAAAAASI20JJAAAABIid/oACEAAEiLhCSQAAAASA/ISYlFAOk0+P//Dx9AAEiJ"
    sBase64 .= "30iNtCSQAAAA6NggAABIi4QkmAAAAEiLnCSgAAAAD7bID7bUSYnGSYnASMHhCEnB7hBJicRIicVICdFFD7b+ScHoGA+200jB4QhFD7bAScHsIEiJ30wJ+UUP"
    sBase64 .= "tuRIwe0oSYnDSMHhCEAPtu1IweIISIneTAnBSMHvEEmJ2kmJ2UjB4QhAD7b/ScHrMEjB7hhMCeFMiRwkSYnbSMHhCEAPtvZJwesgRA+2NCRJweooSAnpD7bv"
    sBase64 .= "RQ+220jB4QhICepFD7bSScHpMEjB4ghMCfFFD7bJSAn6SMHiCEgJ8kjB4ghMCdpIweIITAnSSA+kwQhIweIISIkMJEwJykgPpNoISIlUJAhmD28EJEEPEUUA"
    sBase64 .= "6Rv3//8PHwCLq8gAAABJie9NhckPhM0LAABEi7PMAAAARIn399+D5wMPhFkDAABEifFFD7ZVAEWJ80GDxgGD4QdBwesDSYPFAcHhA0nT4k4xFNtEibPMAAAA"
    sBase64 .= "QTnuD4QVBwAASYPpAQ+EhQAAAIP/AQ+EEgMAAIP/AnQ6RInxRQ+2RQBFifRBg8YBg+EHQcHsA0mDxQHB4QNJ0+BOMQTjRImzzAAAAEE57g+EyQYAAEmD6QF0"
    sBase64 .= "PUSJ8UEPtkUARInyQYPGAYPhB8HqA0mDxQHB4QNI0+BIMQTTRImzzAAAAEU5/g+EkAYAAEmD6QEPhZYCAABFMclIhe0PhK8GAADpHfb//w8fRAAAi4PIAAAA"
    sBase64 .= "i4vMAAAAvcgAAABBuQYAAABBuoAAAAApxYnOg+gBg+EHweEDiceD4AfB7gNJ0+HB7wONDMUAAAAATDEM80nT4kwxFPvR7UiJ3+isCgAAhe0PhLz1//9BietF"
    sBase64 .= "MfaD5QcPhP8AAABIg/0BD4TMAAAASIP9Ag+EowAAAEiD/QN0fkiD/QR0WUiD/QV0NEiD/QZ0Dk6LJPNBvgEAAABFiGUARYn3RInxQcHvA4PhB06LBPvB4QNJ"
    sBase64 .= "0+hHiEQ1AEmDxgFEifJEifHB6gOD4QdIiwTTweEDSNPoQ4hENQBJg8YBRIn2RInxwe4Dg+EHTIsM88HhA0nT6UeITDUASYPGAUSJ90SJ8cHvA4PhB0yLFPvB"
    sBase64 .= "4QNJ0+pHiFQ1AEmDxgFEifVEifHB7QOD4QdMiyTrweEDSdPsR4hkNQBJg8YBRYn3RInxQcHvA4PhB06LBPvB4QNJ0+hHiEQ1AEmDxgFNOfMPhK70//9EifJJ"
    sBase64 .= "jXYBTY1WAkSJ8cHqA4PhB0GJ8YPmB0iLBNPB4QNBwekDRInVwe0DTY1+A0GD4gdI0+iNDPUAAAAARYn4QYPnB0OIRDUASos8y0HB6ANJjUYEicaD4AdI0+9C"
    sBase64 .= "jQzVAAAAAMHuA0OIfDUBTIsk60mNfgVBifqD5wdJ0+xCjQz9AAAAAEHB6gNHiGQ1AkqLFMNNjWYGRYnnQYPkB0jT6o0MxQAAAABBwe8DQ4hUNQNMiwzzSY1W"
    sBase64 .= "B4nQg+IHSdPpjQz9AAAAAMHoA0eITDUESoss00jT7UKNDOUAAAAAQ4hsNQVOiwT7SdPojQzVAAAAAEeIRDUGSIs0w0jT7kOIdDUHSYPGCE058w+F8P7//+mZ"
    sBase64 .= "8///kEWF9g+EEwQAAESJ8UUPtl0ARIn2SY19AYPhB8HuA0mJ/cHhA0nT40GNTgFMMRzziYvMAAAARDn5D4SyAwAATY1R/02J0U2F0g+EHP3//0UPtkUAQYnM"
    sBase64 .= "g+EHQY1WAkHB7APB4QNJg8UBSdPgTjEE44mTzAAAAEQ5+g+EcgMAAEmD6QEPhOL8//8PtncBidCD4gdFjWYDwegDjQzVAAAAAEyNbwJI0+ZIMTTDRImjzAAA"
    sBase64 .= "AEU5/A+ENgMAAE2J0UmD6QIPhKP8//9FieNMjW8DQYPkBw+2fwJBwesDQo0M5QAAAABBg8YESNPnSjE820SJs8wAAABFOf4PhPMCAABNidFJg+kDD4X2/v//"
    sBase64 .= "6Vv8//+QTImsJNABAABIiftNifFMif5MiedIg+1A6PMNAABBuAQAAAAx0k2J8fMPb7WUAAAATIn+8w9vvaQAAAC5QAAAAGYPb4QkkAAAAEyJ5w8pbCQwZg9v"
    sBase64 .= "nCSgAAAADyl0JFAPKXwkYA8pRCRwDymcJIAAAAAPKWQkQOiVDQAA8w9vjYQAAADzD29VdDHSDylsJDC5QAAAAEG4BAAAAGYPb7QkkAAAAGYPb7wkoAAAAA8p"
    sBase64 .= "VCRQDylMJGAPKXQkcA8pvCSAAAAADylkJEBIOesPhTr///9Mi6wk0AEAAOm88///ZpBJg/oOD4Y9BgAASInGSIPm8EiNfvBIwe8ESIPHAYPnBw+EjQAAAEiD"
    sBase64 .= "/wF0ckiD/wJ0XEiD/wN0RkiD/wR0MEiD/wV0GkiD/wYPheQFAADzRw9vdCUARw8RNCBJg8QQ80cPb3wlAEcPETwgSYPEEPNDD29sJQBDDxEsIEmDxBDzQw9v"
    sBase64 .= "TCUAQw8RDCBJg8QQ80MPb2QlAEMPESQgSYPEEPNDD29UJQBDDxEUIEmDxBBJOfR0cPNDD290JQBDDxE0IPNDD298JRBDDxF8IBDzRw9vRCUgRw8RRCAg80MP"
    sBase64 .= "b0QlMEMPEUQgMPNHD29MJUBHDxFMIEDzRw9vVCVQRw8RVCBQ80cPb1wlYEcPEVwgYPNHD29kJXBHDxFkIHBJg+yASTn0dZBJjVQ1AEgB8Ukp8kg58A+EGfb/"
    sBase64 .= "/0mJwEkp8E2NWP9Jg/sGdiZJi3w1AEgB3kqJPD5NicdJg+f4TAH6TAH5TSn6QYPgBw+E4/X//w+2MkCIMU2F0g+E1PX//0QPtmIBRIhhAUmD+gEPhMH1//9E"
    sBase64 .= "D7ZCAkSIQQJJg/oCD4Su9f//RA+2WgNEiFkDSYP6Aw+Em/X//w+2egRAiHkESYP6BA+EifX//0QPtnoFRIh5BUmD+gUPhHb1//9ED7ZSBkkBxUSIUQaLS0gB"
    sBase64 .= "wYlLSEkpwQ+FbfX//+ms7///Dx9AAEiJ30yJjCTYAQAA6IAEAABMi4wk2AEAAMeDzAAAAAAAAABJg+kBD4RO+f//STnpD4LOAQAARYn6SYnoQcHqA0SJ0kWJ"
    sBase64 .= "00SJ0ESJVCQc0epBg+MBg+D+RIl8JCyJVCQkRY1y/02Jx0aNJNUAAAAARIlcJCiNNMUAAAAARIl0JCBNic5MiSQkTYnsQYnFSIlsJBBIid1IifNmDx+EAAAA"
    sBase64 .= "AABEi0wkHEWFyQ+EIgEAAIN8JCABD4ZHAwAATInnSPfXSI0MLzH/SIP5Dg+HgQEAAEiLNCRMjV74ScHrA0mDwwFBg+MHD4SFAAAASYP7AXRsSYP7AnRZSYP7"
    sBase64 .= "A3RGSYP7BHQzSYP7BXQgSYP7BnQNTYsMJEwxTQC/CAAAAEmLDDxIMUw9AEiDxwhNixQ8TDFUPQBIg8cITYsEPEwxRD0ASIPHCEmLFDxIMVQ9AEiDxwhJiwQ8"
    sBase64 .= "SDFEPQBIg8cISYs0PEgxdD0ASIPHCEg5PCR0Yk2LHDxMMVw9AE2LTDwITDFMPQhJi0w8EEgxTD0QTYtUPBhMMVQ9GE2LRDwgTDFEPSBJi1Q8KEgxVD0oSYtE"
    sBase64 .= "PDBIMUQ9MEmLdDw4SDF0PThIg8dASDk8JHWnZg8fhAAAAAAASInvTQH8TSn+6LICAABMi3wkEE05/g+DtP7//0SLfCQsSInrTYnlTYnxTYX2D4Sl7f//i7vM"
    sBase64 .= "AAAAS41sDQBmkIn5RQ+2dQBBifyDxwGD4QdBwewDSYPFAcHhA0nT5k4xNOOJu8wAAABEOf8PhM8BAABMOe11yuld7f//Dx9EAADzQQ9vBCTzD29tAESLVCQk"
    sBase64 .= "Zg/vxQ8RRQBBg/oBD4ZuAQAA80EPb0wkEPMPb2UQZg/vzA8RTRBBg/oCD4RQAQAA80EPb1QkIPMPb10gZg/v0w8RVSBBg/oDD4QyAQAA80EPb3QkMPMPb30w"
    sBase64 .= "Zg/v9w8RdTBBg/oED4QUAQAA80UPb0QkQPNED29NQGZFD+/BRA8RRUBBg/oFD4TzAAAA80UPb1QkUPNED29dUGZFD+/TRA8RVVBBg/oGD4TSAAAA80UPb2Qk"
    sBase64 .= "YPNED29tYGZFD+/lRA8RZWBBg/oHD4SxAAAA80UPb3QkcPNED299cGZFD+/3RA8RdXBBg/oID4SQAAAA80EPb4QkgAAAAPMPb62AAAAAZg/vxQ8RhYAAAABB"
    sBase64 .= "g/oJdG3zQQ9vjCSQAAAA8w9vpZAAAABmD+/MDxGNkAAAAEGD+gp0SvNBD2+UJKAAAADzD2+doAAAAGYP79MPEZWgAAAAQYP6C3Qn8w9vtbAAAADzQQ9vvCSw"
    sBase64 .= "AAAAZg/v9w8RtbAAAABmLg8fhAAAAAAARItEJChFhcAPhOL9//9EiepJiwQcSDFE1QDp0f3//5Ax/+nI/P//Zg8fhAAAAAAASInf6HgAAADHg8wAAAAAAAAA"
    sBase64 .= "TDntD4R96///Mf/p3v3///NFD29tAEG8EAAAAEUPESjpB/r//0yJ6jH26eb6//9Bg8kKTI18JFBMjWQkMEWJyEyNtCSQAAAA6VHt//9FMdJFMcCF7Q+Ewvv/"
    sBase64 .= "/+km6///McDDZi4PH4QAAAAAAJBBV0iJ+EFWQVVBVFVTSIHsoAAAAEiLdyhMi2dQSItXCEiLT3hIi1hYTIuAgAAAAEiJdCQgTItIEEyLH0iJFCRIi6+gAAAA"
    sBase64 .= "TItoOEiJXCRISIt/MEyJRCRoTIlMJAhMi5CoAAAASIl8JChMiWwkMEyLcGBIi3AYTItAIEyJpCSIAAAASYnMSIuYkAAAAEyLaEhMiXQkUEyLcHBMi7iIAAAA"
    sBase64 .= "SIl0JBBIi1BASIt4aEiJXCR4SIuwmAAAAEyJRCQYTIlsJEBMi4iwAAAATIl0JGBMiXwkcEyLuLgAAABIiVQkOEiLkMAAAABIiXwkWEiNPc0nAABIibQkgAAA"
    sBase64 .= "AEiNNY4nAABIibwkmAAAAEiNPV8nAAAPH4AAAAAASItMJCBIi5wkiAAAAEyLRCQoTIs0JEyLbCRITDHZSDHZTTHGSItcJGhMi0QkME0x7kyLbCQITDHhSTHe"
    sBase64 .= "SItcJFBIMelNMcVMi0QkcE0x1kkx3UiLXCQ4TTHFTItEJBBNMc1JMdhIi1wkWEkx2EiLXCR4STHYSItcJBhNMfhMiYQkkAAAAEyLRCRATDHDSYnYSItcJGBJ"
    sBase64 .= "MdhIi5wkgAAAAEkx2EyJ80kx0EjRw0wxw0kx20kx3EyJGEyLXCQgTIlgeEyLJCRJMdtMiVgoTIucJIgAAABJMdtIMetIi2wkKEiJmKAAAABMietMiVhQSNHD"
    sBase64 .= "TItcJEhIMctIMd1JMdtJMdxMiVhYTIlgCEiJaDBIi2wkaEyLnCSQAAAASDHdTDHTSdHATYnaSImogAAAAE0x6EjRwUnRwkiLbCRQTItsJDhMMdlNMfJMi3Qk"
    sBase64 .= "CEiJmKgAAABIi1wkMEwx1U0xxUyLXCRgTTHWSIloYEiLrCSAAAAATIlwEEyLdCRwTDHTSTHLSIlYOEiLXCR4SDHNTTHWTTHKTItMJBBMiWhATImQsAAAAEyL"
    sBase64 .= "VCRYTDHDTTHBTImwiAAAAE0xwk0x+EyLfCQYTIlIGEyJgLgAAABMi0QkQEkxz0yJUGhJMchIMdFMiXggMdJIiZiQAAAATIlASEyJWHBIiaiYAAAASImIwAAA"
    sBase64 .= "AA+2DBcPtlwXAkQPtlwXA0yNNMgPtgwWTI082E2LLkqNLNhJ08QPtkwWAU2JJkQPtmQXAUnTxQ+2TBYCTo0U4E2LCk2JKk2LB0QPtmwXBEnTwQ+2TBYDRA+2"
    sBase64 .= "VBcFTYkPTIt1AE6NJOhJ08APtkwWBE6NPNBMiUUASYscJEnTxg+2TBYFRA+2RBcGTYk0JE2LD0jTww+2TBYGTo0cwEQPtnQXB0mJH0mLK0nTwQ+2TBYHTo0s"
    sBase64 .= "8EiDwghNiQtNi2UASNPFSYltAEiD+hgPhTD///9Mi2AYTIsITItAEEiLUCBIi0gITYniSffRTItoMEyJw0mJ10n30kyLWEBJIclJIdJI99NJ99dJMdFMIzhI"
    sBase64 .= "i1BITCHjTTHnTIntTItgOEyLcChIMctNMcJMiXwkEEj31UyJeBhJiddMIeVI99FIiRwkSffXTDH1SIlYCEyJ400h90n31kyJVCQISPfTTSHuTTHfTIlQEE2J"
    sBase64 .= "2kwh20kx1kn30kwx60yLaFhMiUwkGEkh0kyJSCBNMeJIiWgoTItgYEyJ6kiJbCQgSPfSSIlcJChMIeJMieVIiVgwSPfVTIlUJDBMiVA4TIl8JDhMiXhATIl0"
    sBase64 .= "JEBMiXBITItwUEyLWGhMi0hwTDHyTIt4eE2Jykwh3UyJ20iJUFBJ99JMMe1I99NIiZQkiAAAAE0h8kn31kwhy0iJbCRITSHuTIuoiAAAAE0x2kwx400xzkyL"
    sBase64 .= "mJAAAABIiWhYTIl0JGBMi4iYAAAATInqTIlwcEyLsIAAAABMid1I99JIiVwkUEwh2kj31U2J9EiJWGBMictMMfJJ99RI99NMiVQkWE0h7EyJUGhNMfxMIc1M"
    sBase64 .= "IftJ99dMMdtNIfdMi7C4AAAATDHtTTHPSIlcJHhMIcFMi6jAAAAASImYkAAAAEiLmKgAAABNifFMibwkgAAAAEn30UyJuJgAAABMi7iwAAAATSHpSIlsJHBI"
    sBase64 .= "iaiIAAAASIndTYn6TTH5SPfVSIlUJGhJ99JIiZCAAAAATCH9TYnvTSHySIuQoAAAAEn310kx2kyJYHhIMdVJIddI99JIiaigAAAASCHaTTH3TImQqAAAAEwx"
    sBase64 .= "6kgzCEyLhCSYAAAASYnLTImIsAAAAEiNDSMjAABMibi4AAAASImQwAAAAEmDwAhNM1j4TIkYTImEJJgAAABJOcgPhZH6//9IgcSgAAAAW11BXEFdQV5BX8MP"
    sBase64 .= "H4AAAAAAQVdJifNIidCJykFWQVVBVEmJ/FVMic1TSI1fEEiB7MgAAABEi28cRIt3GItPDESLfxRIiVwkeEGLWwhEi08IRIlsJDxFi2sMi3cERIl0JEBFizNE"
    sBase64 .= "ixeJTCQ4icFEiXwkRIt/EEjB6CCJXCQIRIlsJChEiXQkUEWLewRFi2scQYtbGMdEJGQHAAAARYtzEESJfCRMRIlsJAxFi3sURYtrLIlcJBBEiXQkJEGLWyhF"
    sBase64 .= "i3MgRIl8JCxEiWwkFEWLeyRFi2s8iVwkWESJdCRUQYtbOEWLczBFi1s0SIlsJHBEiUQkSESJfCQwQb869U+lRIlsJDREi2wkUIlcJCC7Z+YJakSJdCQcQb5y"
    sBase64 .= "8248RIlcJBhBu4WuZ7tMiWQkaEWJ/EWNRD0Ai2wkTEUBwkSLRCQsRDHRQQHqi2wkEMHBEAHLMd/BzwxBAfpEMdHByQhEjSwLi1wkCEQx78HPB4l8JGCLfCRE"
    sBase64 .= "AfsB84t0JCgx2MHAEAHzi3QkQEaNPBhEMf9BiftBwcsMRAHbMdjByAhBAceJRCRci0QkJEUx+wHwQcHLB0EBwYtEJDhEMcrBwhBBAdZEMfbBzgxFAcFEi0Qk"
    sBase64 .= "PEEB8UKNfAUAi2wkSEQxygHHi0QkDMHKCDH9QQHWwcUQAceLRCRURDH2QQHswc4HRTHgQQHCi0QkMEHByAxFAdpEAccx/cHNCEEB7EQx1UEBwotEJFzBxRBF"
    sBase64 .= "MeBBAe5BwcgHRTHzQcHLDEUB2kQx1cHNCIlsJEhBAe6LbCRYRTHzAetBwcsHiWwkXAHzRIlcJEQx2cHBEEEBzEQx5kGJ84t0JBRBwcsMAfNCjTQbi1wkHDHx"
    sBase64 .= "QQHZwckIRQHBQQHMRDHIRTHjwcAQQcHLB0KNHChEi2wkGESJXCRAQTHYQcHIDEUB6USLbCRgRQHBRDHIwcgIAcNBMdhBwcgHRIlEJDxEi0QkIEQBx0aNBC9E"
    sBase64 .= "ie9EMcLBwhBGjRw6RIt8JDREMd/BzwxFAfhEi3wkEEWNLDhEMepEiWwkOESLbCQIi2wkKESLRCQMwcoIQQHTiWwkCItsJBhEMd9EiUQkKESLRCQkwc8HiWwk"
    sBase64 .= "DItsJCxEiUQkEESLRCQUiWwkFItsJByDbCRkAYlsJFiLbCQgiWwkGItsJDCJbCQci2wkNIlsJCB0QotsJFREiUQkMESLRCQoiWwkNItsJExEiUQkJESLRCRc"
    sBase64 .= "iWwkVItsJFBEiUQkKIlsJCxEiWwkUESJfCRM6YD9//9mkESLRCRESItsJHBFieVEiZQkgAAAAESLfCRITItkJGhEibQkqAAAAESJhCSUAAAARItEJEBEibwk"
    sBase64 .= "vAAAAESJhCSYAAAARItEJDyJtCSEAAAARImEJJwAAABEi0QkOImMJLAAAABEiYQkjAAAAEyNRTBEiawkrAAAAESJjCSIAAAAiYQktAAAAImcJKAAAACJlCS4"
    sBase64 .= "AAAARImcJKQAAACJvCSQAAAATTnEcwpMi0QkeEw5xXJlZg9vhCSgAAAAZg/vhCSAAAAAZg9vlCSwAAAAZg/vlCSQAAAADxFFAPNBD28MJGYP74wkoAAAAA8R"
    sBase64 .= "VRAPEU0g80EPb1wkEGYP75wksAAAAA8RXTBIgcTIAAAAW11BXEFdQV5BX8NBMdpEMd5FMfExz0SJVQBBMxwkiV0giXUERTNcJAREiU0IRItMJDhEiV0kRTN0"
    sBase64 .= "JAhFMelEiXUoRIt0JEBEiU0MRYtUJAyJfRBBMdZFMepEiVUsQTNMJBCJTTCLTCREMcGJTRRBM0QkFIlFNESJdRhBM1QkGIlVOItUJDxEMfqJVRxBi3QkHEQx"
    sBase64 .= "/ol1POld////Dx+AAAAAAEiF0g+ERwYAAEFXTI1fKEFWSYn+QVVBVFVIidVTSInzSIHsOAEAAItPaGYPH0QAAEWLZmxEieLB4gYByoH6AAQAAA+EBgQAAIP5"
    sBase64 .= "QA+ERwMAAL9AAAAAQYnIKc9LjQwDSDnvSA9H/UiNd/9Ig/4GD4YcAwAAS41UBihMjVMBRTHtSYnRTSnRSYP5Dg+HIAEAAEiJ+IPgBw+EggAAAEiD+AF0akiD"
    sBase64 .= "+AJ0V0iD+AN0REiD+AR0MUiD+AV0HkiD+AZ0Cw+2E0G9AQAAAIgRRg+2BCtGiAQpSYPFAUYPtiQrRogkKUmDxQFGD7Y8K0aIPClJg8UBRg+2FCtGiBQpSYPF"
    sBase64 .= "AUYPtgwrRogMKUmDxQFCD7Y0K0KINClJg8UBTDnvdGJCD7YEK0KIBClCD7ZUKwFCiFQpAUYPtkQrAkaIRCkCRg+2ZCsDRohkKQNGD7Z8KwRGiHwpBEYPtlQr"
    sBase64 .= "BUaIVCkFRg+2TCsGRohMKQZCD7Z0KwdCiHQpB0mDxQhMOe91oQ8fAEGLTmhIAfsB+UGJTmhIKf0PhZr+//9IgcQ4AQAAW11BXEFdQV5BX8MPH4QAAAAAAEiD"
    sBase64 .= "/g4PhosEAABJifhJg+DwTY1g8EnB7ARJg8QBQYPkBw+EhwAAAEmD/AF0bUmD/AJ0WEmD/AN0Q0mD/AR0LkmD/AV0GUmD/AYPhTQEAADzQg9vHCtCDxEcKkmD"
    sBase64 .= "xRDzQg9vJCtCDxEkKkmDxRDzQg9vBCtCDxEEKkmDxRDzQg9vDCtCDxEMKkmDxRDzQg9vNCtCDxE0KkmDxRDzRg9vBCtGDxEEKkmDxRBNOcV0b/NGD28MK0YP"
    sBase64 .= "EQwq80YPb1QrEEUPEVQVEPNGD29cKyBFDxFcFSDzRg9vZCswRQ8RZBUw80YPb2wrQEUPEWwVQPNGD290K1BFDxF0FVDzRg9vfCtgRQ8RfBVg80IPb2wrcEmD"
    sBase64 .= "7YBBDxFsFfBNOcV1kUqNBANMAcFMKcZMOccPhKD+//9Jif9NKcdNjVf/SYP6BnYiTosMA06JDAJMifpIg+L4SAHQSAHRSCnWQYPnBw+Ebv7//0QPtgBEiAFI"
    sBase64 .= "hfYPhF7+//9ED7ZgAUSIYQFIg/4BD4RL/v//RA+2aAJEiGkCSIP+Ag+EOP7//0QPtngDRIh5A0iD/gMPhCX+//9ED7ZQBESIUQRIg/4ED4QS/v//RA+2SAVE"
    sBase64 .= "iEkFSIP+BQ+E//3//w+2cAZAiHEG6fL9//9mkEUx7en4/P//80EPb24oRTHASYtWIEWF5PNBD29+OEEPlMBIjXQkMEyJ9/NBD29WSPNBD29eWLlAAAAATI1M"
    sBase64 .= "JHBMiVwkCEGDxAEPKWwkMA8pfCRADylUJFAPKVwkYOi+9v//v0AAAABmD29kJHBmD2+EJIAAAABIOf1Mi1wkCGYP78lFiWZsSA9G/UHHRmgAAAAARTHAQQ8R"
    sBase64 .= "JkyJ2UEPEUYQSI13/0EPEU4oQQ8RTjhBDxFOSEEPEU5Y6Rz8//9Ni24gRTHARYXk80EPb3YoQQ+UwPNFD29GOEyNTCRw80UPb05I80UPb1ZYQYPIAkyJ6kyJ"
    sBase64 .= "90iNdCQwuUAAAABMiVwkCA8pdCQwRA8pRCRARA8pTCRQRA8pVCRg6AL2//9NjU0BQYPlAUyLXCQID4SQAQAASI2EJPAAAABFi2ZwTIlMJBBMjawksAAAAEiJ"
    sBase64 .= "RCQIZkQPb1wkcGZED2+kJIAAAABIiVwkGEyJXCQoSIlsJCBEieVNifRNic4PH4QAAAAAAESNff9Mi0wkCLlAAAAAMdJNiftFiXwkcEG4BAAAAInrScHjBUyJ"
    sBase64 .= "7knR7kyJ/UQPKZwk0AAAAEuNfBx080QPb28Q80QPbzdIjT3zGAAARA8ppCTgAAAARA8ptCSwAAAARA8prCTAAAAA6DP1//9mRA9vnCTwAAAAZkQPb6QkAAEA"
    sBase64 .= "AEQPKVwkcEQPKaQkgAAAAEH2xgEPhGb///+J2kyLTCQQSItcJBhNieZIi2wkIEyLXCQov0AAAABJwecFZg/v/2ZED289lxgAAEg5/WYPby2cGAAAS41MPnBI"
    sBase64 .= "D0b9RA8RWQRFMcBEDxFhFEyJ2UGJVnBIjXf/TYlOIEnHRmgAAAAARQ8RPkEPEW4QQQ8RfihBDxF+OEEPEX5IQQ8RfljpN/r///MPbxNBvRAAAAAPERLpuvv/"
    sBase64 .= "/0iJ2EUxwOmQ/P//w0WLfnBmRA9vXCRwZkQPb6QkgAAAAEGNVwHpVP///5BIifhIiz5IMzpIidGJ+kjB7yDzD28ISA+v12ZID27CDxYGZg/UwQ8RAEyLRghM"
    sBase64 .= "i0kIDxLQZkkPfsJmSA9+100xwU0BwkWJy0nB6SBMiRBND6/LTAHPSIl4CEyLVhBMi0EQTTHQTANQGEyJwkWJwUyJUBhIweogSQ+v0UgDUBBIiVAQTIteGEiL"
    sBase64 .= "eRhMMd9JAdNIifpBifhMiVgQSMHqIEkPr9BMAdJIiVAYTItWIEyLSSBNMdFMA1AoTYnLRInPTIlQKEnB6yBMD6/fTANYIEyJWCBIi1YoTItBKEkx0EwB2k2J"
    sBase64 .= "wUWJw0iJUCBJwekgTQ+vy00B0UyJSChIi34wTItRMEkx+kgDeDhMidJFidBIiXg4SMHqIEkPr9BIA1AwSIlQMEiLdjhIi0k4SDHxSAHWQYnJSMHpIEiJcDBM"
    sBase64 .= "D6/JSQH5TIlIOMNmDx+EAAAAAABIi0YISIsWSDNHCEgzF0j34kgx0MNmZi4PH4QAAAAAAEFXSInxQVZJif5BVUFUVVNIgexYAQAASItHQEiJRCQYSD3wAAAA"
    sBase64 .= "D4bpBgAARItvSPMPbx/zD29XEPMPb08gSY11//MPb0cwRIlsJFBIifcPKZwk0AAAAEjB7wYPKZQk4AAAAA8pjCTwAAAADymEJAABAAAPhFwCAABMiWwkIA8S"
    sBase64 .= "4w8S6g8S8UiNBSIVAABIiXQkQA8S+GZJD37kTI08+EyJdCQwSY2WkAAAAGZJD37aTIk8JGZID37tZkkPftFmSA9+80iJTCRIZkkPfshmSQ9++2ZID37HZg8f"
    sBase64 .= "hAAAAAAATIsyTIsoTIt6CEiLcAhNMfVEielJwe0gTDH+SQ+vzUmJ9UnB7SBMAflBifdIi3AYTQ+v70yLehhJAcpMMf5NAfVMi3IQTQHsTItoEE0x9USJ6UnB"
    sBase64 .= "7SBJD6/NQYn1SMHuIEwPr+5Ii3AoTAH5TIt6KE0B9UyLciBJAclMAe1Mi2ggTDH+TTH1TInpRYntSMHpIEkPr81Mi2gwTAH5SYn3ifZJwe8gSQHITA+v/kiL"
    sBase64 .= "cDhNAfdMi3IwTAH7TIt6OE0x9UyJ6Uwx/kWJ7UjB6SBIg8JASIPACEkPr81MAflBifdIwe4gTA+v/kgBz00B900B+0g5BCQPhQX///9Mi2wkIEyJlCTQAAAA"
    sBase64 .= "TImkJNgAAABIi3QkQEyJjCTgAAAATIt0JDBIiawk6AAAAEiLTCRITImEJPAAAABIiZwk+AAAAEiJvCQAAQAATImcJAgBAABJg/0/D4emAAAASY1uUEG7PwAA"
    sBase64 .= "AEG5QAAAAEuNVC5QTInI80QPbwJIwegERA8phCQQAQAASIP4AQ+E1QIAAPNED29KEEQPKYwkIAEAAEiD+AIPhLwCAADzRA9vUiBEDymUJDABAABIg/gED4Wj"
    sBase64 .= "AgAA80QPb1owTI2EJBABAABEDymcJEABAABNhe10aUmNrpAAAABBuUAAAABMjbwkUAEAAOkuAwAASYP9QA+FZw4AAE+NRC5Q80UPbzjzQQ9vWBDzQQ9vUCDz"
    sBase64 .= "QQ9vSDBMjYQkEAEAAEQPKbwkEAEAAA8pnCQgAQAADymUJDABAAAPKYwkQAEAAEyJxkiNvCTQAAAASIlMJCBIjRXuEgAA6FD7//9Mi5wk2AAAAEyLjCTQAAAA"
    sBase64 .= "SL4s9yGtHN7UbUi46YOQl9tyQKRIi1wkGEyLlCToAAAATDHOTDHYTIuEJOAAAABIi6wk+AAAAEj35kiLTCQgSInGSInXSLikt7NnH8t55ki6TszA5XiCWtBM"
    sBase64 .= "McBMMdJI9+JIMcJIifhIi7wk8AAAAEgx8EiNNAJIuIfK64WxeTeeSLp090MkjuA1kEgPr9hIMepIuH3M/3IhuAhGSDH4SPfiSAHeSIucJAgBAABJidRIuruR"
    sBase64 .= "wwDLiNBlSTHESDHaSLjmgTomTDwoUkkB9EiLtCQAAQAASDHwSPfiSIkEJEiLBCRIiVQkCEgxwkqNBCJJvPl5N56RZ1YWSInCSMHqJUgxwkkPr9RIidBIwegg"
    sBase64 .= "SDHCSLi0WTHIn37J2UkxwUiJEUi4eHNk6sWsgzRJMcNMichIiVEQSffjSYnRSTHBSLhP69QnPa6ywkkPr0ZASSnBSLjT68PFgaD/+kkxwEi4E2PrFw3dUbdJ"
    sBase64 .= "McJMicBJ9+JIMcJIuPDaSdMWVSYpTY1EEf9IMfhIutRonisWvlh9SDHVSPflSInXSLrQMc5FyzqPlUgxx0gx00i4R6H8j/i40XpIMcZMAcdIifBI9+NIMcJI"
    sBase64 .= "AfpIidBIweglSDHQSQ+vxEiJwkjB6iBIMdBIiUEISIHEWAEAAFtdQVxBXUFeQV/DTInPTI2EJBABAABNidpIg+fwSAH9SY0UOEkp+kH2wQ8PhJAAAABJKftN"
    sBase64 .= "jWMBSYP7BnYnS40cLkyLXB9QTImcPBABAABMiedIg+f4SAH9SAH6SSn6QYPkB3RcRA+2fQBEiDpNhdJ0Tw+2RQGIQgFJg/oBdEJED7ZlAkSIYgJJg/oCdDMP"
    sBase64 .= "tl0DiFoDSYP6A3QmRA+2XQREiFoESYP6BHQXD7Z9BUCIegVJg/oFdAlED7ZVBkSIUgZJja6QAAAAT408CEiD/g4PhqwMAADzRA9vZQBMiehIwegERQ8RJ0iD"
    sBase64 .= "+AF0HPNED29tEEUPEW8QSIP4A3UL80QPb3UgRQ8RdyBMiepIg+LwSAHVSQHXSCnW9kQkUA8PhMn8//9JKdVNjWX/SYP8BnYyTYucFpAAAABIjZpQAQAASI08"
    sBase64 .= "HE2JXDnATYnpSYPh+EwBzU0Bz0wpzkGD5QcPhIr8//9ED7ZtAEWIL0iF9g+Eefz//0QPtlUBRYhXAUiD/gEPhGb8//8PtlUCQYhXAkiD/gIPhFT8//8PtkUD"
    sBase64 .= "QYhHA0iD/gMPhEL8//9ED7ZlBEWIZwRIg/4ED4Qv/P//RA+2XQVFiF8FSIP+BQ+EHPz//w+2dQZBiHcG6Q/8//9MjZeQAAAASIP4EA+GVAoAAEm4h8rrhbF5"
    sBase64 .= "N55MjXjwTA+vwEyJPCRIPYAAAAAPhzsCAABIjWj/TYn5SI0dWg4AAEjB7QWJ6EGJ78HgBEHB5wWJRCQgSJhNY+9NjRwCSSnBSY10HQBEiXwkQE0B0UyJ3+hV"
    sBase64 .= "+P//TInPSo10KxBOjSQA6ET4//9Ni0EITQMBTYsLTQNLCE2NPARNMeBJMcGF7Q+EKQEAAItEJCCLfCRASIs0JIPoEI1X4EiYTGPaTY0kAkgpxk2NLDJMiedJ"
    sBase64 .= "jTQb6Pb3//9KjXQbEEyJ70iJRCQw6OT3//9Ii3QkMEiNPDBJAfBMAchNi00ITQNNAEkB/00xyE2LDCRNA0wkCEkxwYP9AQ+EtwAAAItEJCCLVCRATIskJIPo"
    sBase64 .= "IIPqQEiYTGPaTY0sAkkpxEmNNBtNAdRMie/ohff//0qNdBsQTInnSIlEJCDoc/f//0iLdCQgSI08MEkB8EwByE2LDCRNA0wkCEkB/00xyE2LTQBNA00ISTHB"
    sBase64 .= "g/0CdEpIiywkSIneTInX6Db3//9Ig8YQTAHVSYnCSInv6CT3//9JjRwCTQHCTAHITItFAE2LjpAAAABMA0UISQHfTQOOmAAAAE0x0EkxwU+NLAhNif5Ju4fK"
    sBase64 .= "64WxeTeeSL5P69QnPa6ywk2J7EnB7iVND6/YSbhjrrLCd8rrhUnB7CVND6/ITTH+Sb/5eTeekWdWFk0x7E0Pr/dND6/nTQHLTInwTIniSMHoIEjB6iBJMcZJ"
    sBase64 .= "MdRIi1QkGEyJMUyJYRBID6/WSQHTTInfSMHvJUkx+00Pr99NidlJwekgTTHLSffbTIlZCOmt+///TIuvmAAAAEyLn5AAAABIicZIunwBgSz3Ia0cSInXSYue"
    sBase64 .= "qAAAAEjB7gRIuLj+bDkjpEu+TDHvTDHYSYuuoAAAAEj350gxwkmNhqAAAABKjTwCSImEJJgAAABIunJApKS3s2cfSLje1G3pg5CX20gx6Egx2kj34kiJRCQg"
    sBase64 .= "SItEJCBIMcJJjYawAAAATI0MOkmLlrAAAABJi764AAAASImEJIAAAABIuMt55k7MwOV4SDHQSImUJJAAAABIuoJa0H3M/3IhSIm8JIgAAABIMddI9+dIiUQk"
    sBase64 .= "IEiLRCQgSDHCSY2GwAAAAEqNPApJi5bAAAAASIlEJGhIuLgIRnT3QySOTYuOyAAAAEgx0EiJVCRgSLrgNZDmgTomTEyJTCRYSTHRSffhSIlEJCBIi0QkIEgx"
    sBase64 .= "wkmNhtAAAABMjQw6SYuW0AAAAEiJRCRASLg8KFK7kcMAy0mLvtgAAABIMdBIiVQkeEi6iNBlixtTLqNIiXwkcEgx10j350iJRCQgSItEJCBIMcJJjYbgAAAA"
    sBase64 .= "So08Ck2LjugAAABJi5bgAAAASImEJLgAAABIuHFkSJeiDflOSDHQTImMJMAAAABIiZQkyAAAAEi6OBnvRqnerNhJMdFJ9+FIiUQkIEiLRCQgSDHCSY2G8AAA"
    sBase64 .= "AEyNDDpJi5bwAAAASYu++AAAAEiJhCSgAAAASLio+nY/45w0P0gx0EiJlCSwAAAASLr53LvHxwtPHUiJvCSoAAAASDHXSPfnSIlEJCBIi0QkIEiJVCQoSDHC"
    sBase64 .= "SY2GAAEAAEqNPApJi5YAAQAASIlEJCBIuIpR4EvNtFkxTYuOCAEAAEgx0EiJVCRISLrIn37J2XhzZEyJTCRQSTHRSffhSIlEJDBIi0QkMEiJVCQ4SDHQSAH4"
    sBase64 .= "SYnEScHsJUkxxEi4+Xk3npFnVhZMD6/gTIngSMHoIEkxxEiD/ggPhLsBAABIuDkjpEu+fAGBSLos9yGtHN7UbUkzhhABAABJM5YYAQAASPfiSIlEJDBIi0Qk"
    sBase64 .= "MEiJVCQ4SDHCSQHUSIP+CQ+EdwEAAEi46YOQl9tyQKRIuqS3s2cfy3nmSTOGIAEAAEkzligBAABI9+JIiUQkMEiLRCQwSIlUJDhIMcJJAdRIg/4KD4QzAQAA"
    sBase64 .= "SLhOzMDleIJa0Ei6fcz/ciG4CEZJM4YwAQAASTOWOAEAAEj34kiJRCQwSItEJDBIiVQkOEgxwkkB1EiD/gsPhO8AAABIuHT3QySO4DWQSLrmgTomTDwoUkkz"
    sBase64 .= "hkABAABJM5ZIAQAASPfiSIlEJDBIi0QkMEiJVCQ4SDHCSQHUSIP+DA+EqwAAAEi4u5HDAMuI0GVIuosbUy6jcWRISTOGUAEAAEkzllgBAABI9+JIiUQkMEiL"
    sBase64 .= "RCQwSIlUJDhIMcJJAdRIg/4NdGtIuJeiDflOOBnvSLpGqd6s2Kj6dkkzhmABAABJM5ZoAQAASPfiSIlEJDBIi0QkMEiJVCQ4SDHCSQHUSIP+D3UrSLg/45w0"
    sBase64 .= "P/ncu0i6x8cLTx2KUeBJM4ZwAQAASTOWeAEAAEj34kgxwkkB1EyLDCRIjTUbCAAATQHrSAHrTQHRTInP6MPx//9Ig+53TInXTo08IEyLZCQY6K7x//9Ii7wk"
    sBase64 .= "mAAAAEiDxhBJAcBJwewF6Jbx//9Ii7wkgAAAAEiDxhBJMdhJMcPof/H//0iLfCRoSIPGEEkBwOhu8f//SItcJGBIi2wkWEiDxhBMi6wkkAAAAEiLvCSIAAAA"
    sBase64 .= "SQHDSAHdTAHvSTHoSTH7SIt8JEDoN/H//0iLvCS4AAAASIPGEEkBwOgj8f//SItcJHhIi5QkwAAAAEkBw0iLbCRwSIuEJMgAAABIi7wkoAAAAEgB3UgBwkwx"
    sBase64 .= "wkkx60iDxhBJidDo5vD//0iLfCQgSIPGEEkBwOjV8P//SIt0JEhIi3wkUEyLrCSoAAAASIuUJLAAAABOjRwYSLj5eTeekWdWFkgB/kkB1Uwxxk0x3UmJ8E2J"
    sBase64 .= "60nB6CVJweslSTHwTTHrTA+vwEwPr9hMicVMidtIwe0gSMHrIEkx6Ekx20mD/AQPhIMBAABJi54YAQAASYuuEAEAAEi4OSOkS758AYFIuiz3Ia0c3tRtSYu2"
    sBase64 .= "KAEAAEgx2kgx6EgB60j34kgxwki46YOQl9tyQKRKjTwCTYuGIAEAAEi6pLezZx/LeeZIMfJMMcBMAcZI9+JIMf5JifBIiQQkSIsEJEiJVCQISDHQTAHYSDHD"
    sBase64 .= "SYnbSYP8BQ+E9wAAAEmLvjgBAABJi64wAQAASLhOzMDleIJa0Ei6fcz/ciG4CEZJi55IAQAATYuGQAEAAEgx+kgx6EgB70j34kgxwki45oE6Jkw8KFJIjTQy"
    sBase64 .= "SDHYSLp090MkjuA1kEwxwkkB2Ej34kkx8EiJBCRIiwQkSIlUJAhIMdBMAdhIMcdJiftJg/wHdXJJi55YAQAASYu+UAEAAEi4u5HDAMuI0GVIuosbUy6jcWRI"
    sBase64 .= "SYuuaAEAAEgx+Egx2kgB30j34kgxwki4l6IN+U44Ge9KjTQCTYuGYAEAAEi6RqnerNio+nZIMepMMcBJAehI9+JJMfBIMdBMAdhIMcdJiftMi3QkGEyJz0iN"
    sBase64 .= "NQwFAADo0O7//0iDxhBPjWQy4E6NFABMiefou+7//02LBCRNA0QkCEwB2E2LGU0DWQhNMdBNidlJMcHpn/f//0G7PwAAAEG5QAAAAEuNbC5QTSnrTSnpSYP7"
    sBase64 .= "Dg+H4vD//0yNhCQQAQAATYnaTInC6e7z//9IhcAPhNcBAABIg3wkGAMPtq+QAAAAD4YqAQAASIN8JBgIRIu/kAAAAA+GzwEAAEiLXCQYTIuHkAAAAEi/uTlC"
    sBase64 .= "6ntzgmdJuTpSlgk7vFavSbuHyuuFsXk3nkmLdBr4TDHHSIn4SA/PSTHxSffhSQHZSDHCTAHKSblYPdaSdnkCwkgB+kkx8Ui/+Xk3npFnVhZIidBIweglSDHQ"
    sBase64 .= "SA+vx0iJwkjB6iBIMdBIukkjNjMAP5dZSIkBSInwSI1z/0wxwEjB5jZIMdBJ9+NMjQQGRInOuHbK64VID6/wTAHOSblP69QnPa6ywkgB1kiJ8EkPr/FID8hM"
    sBase64 .= "McBJ9+FJicBIidBMicJIAfBIweolTDHCSA+v10iJ1kjB7iBIMfJIiVEQSInCSMHqJUgx0EgPr8dIicJIweogSDHQSIlBCOl38v//MdLpm/P//0iJwkGJwEUP"
    sBase64 .= "tlwC/8HlEEjR6kHB4AgPtrQXkAAAAEQJxUi/T+vUJz2ussJBCetIvfl5N56xZ1YWweYYQQnzRInYQYHzm1onhw/IwcANTA+v3zWLICwwSA+vx02J2UnB6R1J"
    sBase64 .= "icZNMctJwe4dTA+v3Uwx8EgPr8VNid9Jwe8gSInDTTH7SMHrIEyJWRBIMdhMiRlIiUEI6dbx//9mD28FTgMAAEm6f0mNRiTDAWBMiVYQDxEG6bjx//9Ii1wk"
    sBase64 .= "GEWJ/knB5yBJuyXfmB5lHLKfSLqslMlNNCPwxEi/h8rrhbF5N55Bi0Qa/Em6otXsxXSxOsdJCcdIweAgTTHXTAnwTYn9TYn8SDHQScHEGEnBzQ9IjRSfTTHl"
    sBase64 .= "SPfiTTHvSb35eTeekWdWFk0Pr/tNifhJwegjSQHYTTHHTQ+v+0yJ/kjB7hxJMfdMiTlMjTxCTYn+TYn6ScHuA0nB6iVJMcZNMfpMifNND6/VSMHrI0kx3k0P"
    sBase64 .= "r/NNidRJwewgTTHiTInwTIlRCEjB6BxJMcZMiXEQ6d3w//9mLg8fhAAAAAAAZi4PH4QAAAAAAGYPH4QAAAAAAGDD//+ww///yMP//8DG//8Qx///gMr//6jK"
    sBase64 .= "//9wwv//wMv//8DM//9Qw///AAAAAAoHCxESAwUQCBUYBA8XEw0MAhQOFgkGAQAAAAAAAAAAAQMGCg8VHCQtNwIOGyk4CBkrPhInPRQsAAAAAAAAAAAAAAAA"
    sBase64 .= "AAAAAAAAAAAAAAAAAQAAAAAAAACCgAAAAAAAAIqAAAAAAACAAIAAgAAAAICLgAAAAAAAAAEAAIAAAAAAgYAAgAAAAIAJgAAAAAAAgIoAAAAAAAAAiAAAAAAA"
    sBase64 .= "AAAJgACAAAAAAAoAAIAAAAAAi4AAgAAAAACLAAAAAAAAgImAAAAAAACAA4AAAAAAAIACgAAAAAAAgIAAAAAAAACACoAAAAAAAAAKAACAAAAAgIGAAIAAAACA"
    sBase64 .= "gIAAAAAAAIABAACAAAAAAAiAAIAAAACAuP5sOSOkS758AYEs9yGtHN7UbemDkJfbckCkpLezZx/LeeZOzMDleIJa0H3M/3IhuAhGdPdDJI7gNZDmgTomTDwo"
    sBase64 .= "UruRwwDLiNBlixtTLqNxZEiXog35TjgZ70ap3qzYqPp2P+OcND/53LvHxwtPHYpR4EvNtFkxyJ9+ydl4c2TqxayDNNPrw8WBoP/6E2PrFw3dUbfw2knTFlUm"
    sBase64 .= "KdRonisWvlh9R6H8j/i40XrQMc5FyzqPlRYEKK/X+8q7S0B+Z+YJaoWuZ7ty8248OvVPpX9SDlGMaAWbq9mDHxnN4Ftn5glqha5nu3Lzbjw69U+lf1IOUYxo"
    sBase64 .= "BZur2YMfGc3gW8KU0zgFgAYt2JhHAdMGqpk9rrLCAAAAAIfK64WxeTeeT+vUJz2ussL5eTeesWdWFmOussJ3yuuFd8rrhQAAAADFZ1YWL+vUJ7F5N54AAAAA"
    sBase64 .= "/wD/AP8A/wAAAAAAAQAAAA=="
    return sBase64
}

; Sets only the modified date of a file or link (not its target). Returns "" or an error message.
;   psPathLong - full long path; ptModifiedFiletime - new modified date (FILETIME integer, UTC).
fsSetModifiedTime(psPathLong, ptModifiedFiletime) {
    ; FILE_WRITE_ATTRIBUTES, share all, OPEN_EXISTING, BACKUP_SEMANTICS | OPEN_REPARSE_POINT
    hFileHandle := DllCall("CreateFileW", "Str", psPathLong, "UInt", 0x100, "UInt", 7, "Ptr", 0, "UInt", 3, "UInt", 0x02200000, "Ptr", 0, "Ptr")
    if (hFileHandle = -1)
        return OSError(A_LastError).Message
    oModifiedTime := Buffer(8)
    NumPut("Int64", ptModifiedFiletime, oModifiedTime)
    lSucceeded := DllCall("SetFileTime", "Ptr", hFileHandle, "Ptr", 0, "Ptr", 0, "Ptr", oModifiedTime)
    iLastError := A_LastError
    DllCall("CloseHandle", "Ptr", hFileHandle)
    return lSucceeded ? "" : OSError(iLastError).Message
}


; Returns the line of a sidecar with a newly computed hash: SFV "name HASH" for CRC-32, xxhsum's
; "XXH3_hash  name" for XXH3-64, GNU "hash  name" for the other algorithms.
;   psAlgorithm - oAlgorithms key; psHash - lowercase hex digest; psName - file name written in the line.
fsNewSidecarLine(psAlgorithm, psHash, psName) {
    if (psAlgorithm = "CRC32")
        return psName " " StrUpper(psHash)
    return (psAlgorithm = "XXH3" ? "XXH3_" : "") psHash "  " psName
}

; ----------------------------------------------------------------------------- file system utilities
; Reads a file's attributes, size and dates. Returns {lExists, iSize, tModifiedFiletime, tCreatedFiletime, iAttr};
; lExists is false for missing items and for folders. lLink: a file symlink, with the size and online-only state
; of its target and the dates of the link; lBrokenLink: one whose target does not exist (iSize -1).
;   psPath - full path without the \\?\ prefix ("" = none).
foQueryFile(psPath) {
    oInfo := {lExists: false, iSize: -1, tModifiedFiletime: 0, tCreatedFiletime: 0, iAttr: 0, lLink: false, lBrokenLink: false}
    if (psPath = "")
        return oInfo
    oData := Buffer(36, 0)   ; WIN32_FILE_ATTRIBUTE_DATA
    if !DllCall("GetFileAttributesExW", "Str", fsLongPath(psPath), "Int", 0, "Ptr", oData)
        return oInfo
    iAttributes := NumGet(oData, 0, "UInt")
    if (iAttributes & 0x10)
        return oInfo
    oInfo.lExists := true, oInfo.iAttr := iAttributes
    oInfo.tModifiedFiletime := NumGet(oData, 20, "Int64")
    oInfo.tCreatedFiletime := NumGet(oData, 4, "Int64")
    oInfo.iSize := (NumGet(oData, 28, "UInt") << 32) | NumGet(oData, 32, "UInt")
    if ((iAttributes & 0x400) && flIsLink(psPath)) {
        oTarget := foLinkTarget(psPath)
        oInfo.lLink := true, oInfo.iSize := oTarget.iSize, oInfo.iAttr |= oTarget.iAttr & iOnlineMask
        if oTarget.lGone
            oInfo.lBrokenLink := true, oInfo.iSize := -1
    }
    return oInfo
}

; Tells whether file attributes mark an online-only file (OneDrive/Dropbox placeholder; for Google Drive see
; flDriveOnlineOnly).
;   piAttributes - Win32 file attribute bits.
flIsOnlineOnly(piAttributes) => !!(piAttributes & iOnlineMask)

; Tells whether a file must not be read because it is online-only and "Include online-only files" is not checked
; (reading it would download it).
;   piAttributes - Win32 file attribute bits; psPath - full path without the \\?\ prefix.
flSkipOnline(piAttributes, psPath) => !oUi.chkIncludeOnline.Value && (flIsOnlineOnly(piAttributes) || flDriveOnlineOnly(psPath, piAttributes))

; ----------------------------------------------------------------------------- Google Drive for desktop
; Its volume (a drive letter or a mount folder) poses as FAT32, and its files show no attribute, reparse tag or
; allocated size that tells the online-only ones. Drive answers in hidden streams of each file instead, without
; downloading it (not documented by Google; seen in version 135): user.drive.available_offline ("1" or "0"),
; user.drive.md5, user.drive.uncommitted ("1" = changes not uploaded yet). No answer = an ordinary file.

; Tells whether the content of a file of Google Drive is only in the cloud.
flDriveOnlineOnly(psPath, piAttributes) => fsDriveStream(psPath, piAttributes, "available_offline") = "0"

; MD5 that Google Drive has for an online-only file (lowercase hex); "" with "Use cloud MD5" off, for a file whose
; content is on this PC, with changes not uploaded yet, or without an MD5 (Google Docs).
fsCloudMd5(psPath, piAttributes) => oUi.chkCloudSum.Value && flDriveOnlineOnly(psPath, piAttributes) ? fsDriveMd5(psPath, piAttributes) : ""

; MD5 that Google Drive has for a file, also when its content is on this PC (lowercase hex); "" with changes not
; uploaded yet, without an MD5 (Google Docs) or outside Drive.
fsDriveMd5(psPath, piAttributes) {
    if (fsDriveStream(psPath, piAttributes, "uncommitted") != "0")
        return ""
    sMd5 := StrLower(fsDriveStream(psPath, piAttributes, "md5"))
    return sMd5 ~= "^[0-9a-f]{32}$" ? sMd5 : ""
}

; Texts of the columns "Cloud MD5" (the MD5, or for a volume set how many of its parts have one) and "Content" of
; a row, with "Use cloud MD5" on.
fReadCloudState(poRow) {
    poRow.sCloudMd5 := "", poRow.sPlace := ""
    if (!oUi.chkCloudSum.Value || poRow.lMissing)
        return
    iCount := 0, lOnline := false, lCached := false
    for sPart in poRow.aParts {
        iAttributes := sPart = poRow.sPath ? poRow.iAttr : foQueryFile(sPart).iAttr
        sState := fsDriveStream(sPart, iAttributes, "available_offline")
        lOnline := lOnline || sState = "0" || flIsOnlineOnly(iAttributes), lCached := lCached || sState = "1"
        if (sState != "" && (sMd5 := fsDriveMd5(sPart, iAttributes)) != "")
            iCount++, poRow.sCloudMd5 := sMd5
    }
    if (iCount && poRow.aParts.Length > 1)
        poRow.sCloudMd5 := "MD5 " fsLoc("sumParts", iCount, poRow.aParts.Length)
    poRow.sPlace := lOnline ? "placeOnline" : lCached ? "placeCached" : ""
}

; "Use cloud MD5" clicked: shows or hides its columns, filled for the rows already in the list.
fOnCloudSumChanged(*) {
    lOn := oUi.chkCloudSum.Value
    if (lOn && oApp.aRows.Length) {
        fForgetDriveFolders()
        fSetBusy(true)
        try
            for iIndex, oRow in oApp.aRows {
                if oApp.lCancel
                    break
                if !Mod(iIndex, 50)
                    fShowProgress(fsLoc("sbCloudReading", iIndex, oApp.aRows.Length))
                if !oRow.lRemoved
                    fReadCloudState(oRow)
            }
        finally
            fSetBusy(false)
    }
    if oApp.aRows.Length
        fRebuildGrid()
    else
        fApplyColumnLayout()
    fUpdateButtonStates()
    if lOn
        fSetStatus(fsLoc("sbCloudColumn") (oApp.iMode = iAnyFileMode && !oUi.chkListNoSums.Value ? fsLoc("sbCloudListHint") : ""))
}

; Text of a stream user.drive.<psName> of a file; "" when it has none. A file symlink answers for its target.
fsDriveStream(psPath, piAttributes, psName) {
    if !flOnGoogleDrive(fsParentPath(psPath)) {
        if !((piAttributes & 0x400) && flIsLink(psPath))
            return ""
        psPath := foLinkTarget(psPath).sRealPath
        if (psPath = "" || !flOnGoogleDrive(fsParentPath(psPath)))
            return ""
    }
    hStream := fhOpenForRead(fsLongPath(psPath) ":user.drive." psName)
    if (hStream = -1)
        return ""
    oText := Buffer(256, 0), iRead := 0
    lOk := DllCall("ReadFile", "Ptr", hStream, "Ptr", oText, "UInt", 255, "UInt*", &iRead, "Ptr", 0)
    DllCall("CloseHandle", "Ptr", hStream)
    return lOk && iRead ? RTrim(StrGet(oText, iRead, "UTF-8"), "`r`n") : ""
}

; Tells whether a folder is on a volume of Google Drive: FAT32 with a label that a real FAT32 cannot have (more than
; 11 characters: "Google Drive", or the account when there are several). Asked once per folder and scan.
;   psFolder - full path without the \\?\ prefix; links and mount folders are followed.
flOnGoogleDrive(psFolder) {
    if oApp.oDriveFolders.Has(psFolder)
        return oApp.oDriveFolders[psFolder]
    lDrive := false
    ; FILE_READ_ATTRIBUTES, share all, OPEN_EXISTING, BACKUP_SEMANTICS
    hFolder := DllCall("CreateFileW", "Str", fsLongPath(psFolder) (SubStr(psFolder, -1) = ":" ? "\" : ""), "UInt", 0x80, "UInt", 7, "Ptr", 0
        , "UInt", 3, "UInt", 0x02000000, "Ptr", 0, "Ptr")
    if (hFolder != -1) {
        oLabel := Buffer(522, 0), oSystem := Buffer(522, 0)
        if DllCall("GetVolumeInformationByHandleW", "Ptr", hFolder, "Ptr", oLabel, "UInt", 261, "Ptr", 0, "Ptr", 0, "Ptr", 0, "Ptr", oSystem, "UInt", 261)
            lDrive := StrGet(oSystem) = "FAT32" && (StrLen(StrGet(oLabel)) > 11 || InStr(StrGet(oLabel), "Google"))
        DllCall("CloseHandle", "Ptr", hFolder)
    }
    return oApp.oDriveFolders[psFolder] := !!lDrive
}

; Drive may have been started, ended or mounted elsewhere since the last operation.
fForgetDriveFolders() {
    oApp.oDriveFolders := Map(), oApp.oDriveFolders.CaseSense := false
}

; Opens a file for sequential reading and returns the handle (-1 on failure).
;   psPathLong - full long path.
fhOpenForRead(psPathLong) => DllCall("CreateFileW", "Str", psPathLong, "UInt", 0x80000000, "UInt", 7, "Ptr", 0, "UInt", 3
    , "UInt", 0x0A000000, "Ptr", 0, "Ptr")   ; SEQUENTIAL_SCAN | BACKUP_SEMANTICS

; Reads a block of bytes at a file position; returns true only if the whole block was read.
;   phFileHandle - handle from fhOpenForRead; piOffset - byte position; poTarget - Buffer that receives the
;   data; piByteCount - number of bytes to read.
flReadAt(phFileHandle, piOffset, poTarget, piByteCount) {
    iBytesRead := 0
    if !DllCall("SetFilePointerEx", "Ptr", phFileHandle, "Int64", piOffset, "Ptr", 0, "UInt", 0)
        return false
    return DllCall("ReadFile", "Ptr", phFileHandle, "Ptr", poTarget, "UInt", piByteCount, "UInt*", &iBytesRead, "Ptr", 0) && iBytesRead = piByteCount
}

; Normalizes and validates a root folder: full path, no trailing backslash, existing folder, within the
; ~32,767-character limit. Returns the path, or "" with the reason in psErrorText.
;   psPath - folder as typed (relative, \\?\ and / forms accepted); psErrorText - output: error message.
fsNormalizeRoot(psPath, &psErrorText) {
    psErrorText := ""
    psPath := Trim(psPath, " `t`"")
    if (psPath = "") {
        psErrorText := fsLoc("errEnterFolder")
        return ""
    }
    if (SubStr(psPath, 1, 8) = "\\?\UNC\")
        psPath := "\\" SubStr(psPath, 9)
    else if (SubStr(psPath, 1, 4) = "\\?\")
        psPath := SubStr(psPath, 5)
    sFullPath := fsFullPath(StrReplace(psPath, "/", "\"))
    if (sFullPath = "") {
        psErrorText := fsLoc("errInvalidPath", psPath, OSError(A_LastError).Message)
        return ""
    }
    sFullPath := RTrim(sFullPath, "\")
    if (StrLen(sFullPath) > 32000) {
        psErrorText := fsLoc("errPathLimit")
        return ""
    }
    iAttributes := DllCall("GetFileAttributesW", "Str", fsApiPath(sFullPath), "UInt")
    if (iAttributes = 0xFFFFFFFF) {
        psErrorText := fsLoc("errFolderNotFound", sFullPath, OSError(A_LastError).Message)
        return ""
    }
    if !(iAttributes & 0x10) {
        psErrorText := fsLoc("errNotFolder", sFullPath)
        return ""
    }
    return sFullPath
}

; Returns the absolute form of a path (".", ".." and relative parts resolved), or "" when invalid.
;   psPath - path without the \\?\ prefix.
fsFullPath(psPath) {
    iRequired := DllCall("GetFullPathNameW", "Str", psPath, "UInt", 0, "Ptr", 0, "Ptr", 0, "UInt")
    if !iRequired
        return ""
    oFullBuffer := Buffer(iRequired * 2 + 2, 0)
    DllCall("GetFullPathNameW", "Str", psPath, "UInt", iRequired + 1, "Ptr", oFullBuffer, "Ptr", 0, "UInt")
    return StrGet(oFullBuffer)
}

; Converts a path to its long form: "C:\x" -> "\\?\C:\x", "\\server\share\x" -> "\\?\UNC\server\share\x".
;   psPath - full path without the \\?\ prefix.
fsLongPath(psPath) => SubStr(psPath, 1, 2) = "\\" ? "\\?\UNC\" SubStr(psPath, 3) : "\\?\" psPath

; Long form for calls on the item itself (drive/share roots need a trailing backslash).
;   psPath - full path without the \\?\ prefix.
fsApiPath(psPath) {
    sLongForm := fsLongPath(psPath)
    if ((StrLen(psPath) = 2 && flHasDrivePrefix(psPath)) || ((iShareLength := fiShareRootLength(psPath)) && iShareLength = StrLen(psPath)))
        sLongForm .= "\"
    return sLongForm
}

; Returns the folder part of a path ("C:\a\b.txt" -> "C:\a"; a path without "\" is returned as-is).
;   psPath - path.
fsParentPath(psPath) => (iSlash := InStr(psPath, "\", , -1)) ? SubStr(psPath, 1, iSlash - 1) : psPath

; Returns the last component of a path ("C:\a\b.txt" -> "b.txt").
;   psPath - path.
fsFileName(psPath) => SubStr(psPath, InStr(psPath, "\", , -1) + 1)

; Returns the extension of a name: the text after its last "." ("" when there is none, when the name ends
; with "." or when the "." is before position piMinDot).
;   psName - file name; piMinDot - 2 to ignore a name that only starts with "." (".hidden").
fsExtension(psName, piMinDot := 1) => ((iDot := InStr(psName, ".", , -1)) && iDot >= piMinDot) ? SubStr(psName, iDot + 1) : ""

; Tells whether a path starts with a drive letter and a colon ("C:...").
;   psPath - path.
flHasDrivePrefix(psPath) => SubStr(psPath, 2, 1) = ":" && InStr("ABCDEFGHIJKLMNOPQRSTUVWXYZ", SubStr(psPath, 1, 1))

; Returns the length of the "\\server\share" part at the start of a path, 0 when there is none.
;   psPath - path.
fiShareRootLength(psPath) {
    if (SubStr(psPath, 1, 2) != "\\")
        return 0
    iSlash := InStr(psPath, "\", , 3)
    if (iSlash <= 3 || SubStr(psPath, iSlash + 1, 1) = "" || SubStr(psPath, iSlash + 1, 1) = "\")
        return 0
    iEnd := InStr(psPath, "\", , iSlash + 1)
    return iEnd ? iEnd - 1 : StrLen(psPath)
}

; Tells whether RegExMatch/RegExReplace accept a text as subject. AutoHotkey's PCRE replaces UTF-16
; validation with a quick check of the first and last character that uses the wrong mask, so it throws
; "execution error -10" on valid text that starts with U+DC00-U+DFFF or U+FC00-U+FFFF (e.g. the fullwidth
; "＜" U+FF1C, even U+FFFD) or ends with U+D800-U+DBFF or U+F800-U+FBFF.
;   psText - subject.
flRegExSafe(psText) {
    iLength := StrLen(psText)
    return !iLength || ((NumGet(StrPtr(psText), 0, "UShort") & 0xDC00) != 0xDC00
        && (NumGet(StrPtr(psText), (iLength - 1) * 2, "UShort") & 0xDC00) != 0xD800)
}

; Returns a path relative to the scanned folder it is in, or the path itself when it is outside them (filters, grid).
;   psPath - full path.
fsRelativeToRoot(psPath) {
    sRoot := fsRootOf(psPath)
    return sRoot != "" && StrLen(psPath) > StrLen(sRoot) + 1 ? SubStr(psPath, StrLen(sRoot) + 2) : psPath
}

; A path for messages: relative to the scanned folder, or whole when there are several.
fsShownPath(psPath) => oApp.aRoots.Length > 1 ? psPath : fsRelativeToRoot(psPath)

; ----------------------------------------------------------------------------- formatting
; Formats a byte count in multiples: binary (KiB, MiB, GiB... base 1024) or SI (kB, MB, GB... base 1000)
; depending on the selector, with about 3 significant digits.
;   piByteCount - integer number of bytes (>= 0).
fsFormatBytes(piByteCount) {
    lUseSI := oApp.sUnitStyle = "si"
    iBase := lUseSI ? 1000 : 1024
    aUnitNames := lUseSI ? ["B", "kB", "MB", "GB", "TB", "PB", "EB"] : ["B", "KiB", "MiB", "GiB", "TiB", "PiB", "EiB"]
    if (piByteCount < iBase)
        return fsFormatNumber(piByteCount) " B"
    fScaled := piByteCount, iUnitIndex := 1
    while (fScaled >= iBase && iUnitIndex < aUnitNames.Length)
        fScaled /= iBase, iUnitIndex++
    iDecimals := fScaled < 10 ? 2 : fScaled < 100 ? 1 : 0   ; about 3 significant digits
    return fsFormatNumber(fScaled, iDecimals) " " aUnitNames[iUnitIndex]
}

; Formats a number with the given decimals and the selected separators (EU: 1.234.567,89 - US: 1,234,567.89).
;   pfValue - number; piDecimals - digits after the decimal mark (default 0).
fsFormatNumber(pfValue, piDecimals := 0) {
    sPlainText := Format("{:." piDecimals "f}", pfValue)
    sSignText := ""
    if (SubStr(sPlainText, 1, 1) = "-")
        sSignText := "-", sPlainText := SubStr(sPlainText, 2)
    iPointPosition := InStr(sPlainText, ".")
    sIntegerDigits := iPointPosition ? SubStr(sPlainText, 1, iPointPosition - 1) : sPlainText
    sFractionDigits := iPointPosition ? SubStr(sPlainText, iPointPosition + 1) : ""
    lUseUS := oApp.sNumberStyle = "us"
    sIntegerDigits := RegExReplace(sIntegerDigits, "\d(?=(\d{3})+$)", "$0" (lUseUS ? "," : "."))
    return sSignText sIntegerDigits (sFractionDigits != "" ? (lUseUS ? "." : ",") sFractionDigits : "")
}

; The readings of a zone-less package date: {tUtc (the stored clock taken as UTC), lZone, iZone (probable
; zone of the building machine, local = UTC + iZone, in 100 ns units), tZone (the clock in that zone)}.
; The probable zone needs a signature: stored clock minus signature time, rounded to 15 minutes, at most ±14 h.
;   poRow - row; ptMeta - metadata date as read (stored clock taken as this computer's local time).
foMetaZoneOptions(poRow, ptMeta) {
    tUtc := ftWallClockAsUtc(ptMeta)
    oZone := {tUtc: tUtc, lZone: false, iZone: 0, tZone: 0}
    if poRow.tSigned {
        iQuarter := 15 * 60 * 10000000
        iZone := Round((tUtc - poRow.tSigned) / iQuarter) * iQuarter
        if (Abs(iZone) <= 14 * 4 * iQuarter)
            oZone.lZone := true, oZone.iZone := iZone, oZone.tZone := tUtc - iZone
    }
    return oZone
}

; "UTC-08:00" style text of a zone offset in 100 ns units.
fsZoneText(piZone) {
    iMinutes := Abs(piZone) // 600000000
    return "UTC" (piZone < 0 ? "−" : "+") Format("{:02}:{:02}", iMinutes // 60, Mod(iMinutes, 60))
}

; Window that asks how to read the zone-less metadata date of one package. Returns {sChoice ("stored", "utc",
; "zone", "skip" or "stop"), lAll (same choice for the remaining items)}.
;   poRow - row; ptMeta - metadata date as read; poZone - foMetaZoneOptions; piLeft - zone-less items after this one.
foAskMetaZone(poRow, ptMeta, poZone, piLeft) {
    oAnswer := {sChoice: "stop", lAll: false}
    oDialog := Gui("+Owner" oMainWin.Hwnd " -DPIScale -MinimizeBox", fsLoc("dlgMetaZoneTitle"))
    oDialog.SetFont("s9", "Segoe UI")
    oDialog.AddText("x12 y12 w560", fsLoc("dlgMetaZoneIntro", fsShownPath(poRow.sPath)))
    aLines := []
    if poRow.tSigned
        aLines.Push([fsLoc("dlgMetaZoneSig", fsLoc(poRow.sSigKind)), fsFileTimeToText(poRow.tSigned, false), ""])
    aLines.Push([fsLoc("dlgMetaZoneStored"), fsFileTimeToText(ptMeta, false), ""])
    aLines.Push([fsLoc("dlgMetaZoneUtc"), fsFileTimeToText(poZone.tUtc, false), ""])
    if poZone.lZone
        aLines.Push([fsLoc("dlgMetaZoneGuess", fsZoneText(poZone.iZone)), fsFileTimeToText(poZone.tZone, false)
            , fsLoc("dlgMetaZoneGap", (poZone.tZone - poRow.tSigned) // 10000000)])
    else if !poRow.tSigned
        aLines.Push([fsLoc("dlgMetaZoneNoSig"), "", ""])
    if oApp.iDateOffset   ; added to the chosen date
        aLines.Push([fsLoc("lblDateOffset"), fsFormatDelta(oApp.iDateOffset), ""])
    for aLine in aLines {
        oDialog.AddText("x12 y+" (A_Index = 1 ? 12 : 4) " w300", aLine[1])
        oDialog.SetFont("s9", "Consolas")
        oDialog.AddText("x+6 yp w140", aLine[2])
        oDialog.SetFont("s9", "Segoe UI")
        oDialog.AddText("x+6 yp w120 cGray", aLine[3])
    }
    ; plain-language hint + the button it suggests (clear only when the corrected date is within 2 minutes)
    sDefault := "stored"
    if !poRow.tSigned
        sHint := fsLoc("hintZoneNoSig")
    else if (poZone.lZone && Abs(poZone.tZone - poRow.tSigned) <= 120 * 10000000) {
        iGap := (poZone.tZone - poRow.tSigned) // 10000000
        if (Abs(poZone.tZone - ptMeta) < 10000000)
            sHint := fsLoc("hintZoneLocal", iGap)
        else if (poZone.iZone = 0)
            sHint := fsLoc("hintZoneUtc", iGap), sDefault := "utc"
        else
            sHint := fsLoc("hintZoneOther", fsZoneText(poZone.iZone), iGap), sDefault := "zone"
    } else
        sHint := fsLoc("hintZoneUnclear", poZone.lZone ? Round(Abs(poZone.tZone - poRow.tSigned) / 600000000) : "?")
    oDialog.SetFont("s9 Bold", "Segoe UI")
    oDialog.AddText("x12 y+12 w560", sHint)
    oDialog.SetFont("s9 Norm", "Segoe UI")
    oAllBox := oDialog.AddCheckbox("x12 y+12 w560" (piLeft ? "" : " Hidden"), fsLoc("chkZoneAll", piLeft))
    aButtons := [["btnZoneStored", "stored"], ["btnZoneUtc", "utc"], ["btnZoneGuess", "zone"], ["btnZoneSkip", "skip"], ["btnZoneStop", "stop"]]
    for aButton in aButtons {
        oButton := oDialog.AddButton((A_Index = 1 ? "x12 y+12" : "x+6 yp") " w105 h26" (aButton[2] = sDefault ? " Default" : ""), fsLoc(aButton[1]))
        oButton.OnEvent("Click", fChoose.Bind(aButton[2]))
        if (aButton[2] = "zone" && !poZone.lZone)
            oButton.Enabled := false
    }
    oDialog.OnEvent("Close", (*) => fChoose("stop"))
    oDialog.OnEvent("Escape", (*) => fChoose("stop"))
    hDialog := oDialog.Hwnd
    oMainWin.Opt("+Disabled")
    CUiScale.fShow(oDialog)
    WinWaitClose("ahk_id " hDialog)
    oMainWin.Opt("-Disabled")
    WinActivate("ahk_id " oMainWin.Hwnd)
    return oAnswer

    fChoose(psChoice, *) {
        oAnswer.sChoice := psChoice
        oAnswer.lAll := psChoice != "stop" && oAllBox.Value
        oDialog.Destroy()
    }
}

; A time whose clock was read as this computer's local time, read again as UTC: the local clock of
; ptFileTime (daylight saving rules of that date) taken as a UTC time. 0 stays 0.
;   ptFileTime - 64-bit FILETIME (UTC).
ftWallClockAsUtc(ptFileTime) {
    if (ptFileTime <= 0)
        return 0
    oFileTimeBuffer := Buffer(8), oSystemTime := Buffer(16), oLocalTime := Buffer(16)
    NumPut("Int64", ptFileTime, oFileTimeBuffer)
    if !DllCall("FileTimeToSystemTime", "Ptr", oFileTimeBuffer, "Ptr", oSystemTime)
        return ptFileTime
    if !DllCall("SystemTimeToTzSpecificLocalTime", "Ptr", 0, "Ptr", oSystemTime, "Ptr", oLocalTime)
        return ptFileTime
    tWallClock := 0
    if !DllCall("SystemTimeToFileTime", "Ptr", oLocalTime, "Int64*", &tWallClock)
        return ptFileTime
    return tWallClock - Mod(tWallClock, 10000000) + Mod(ptFileTime, 10000000)   ; keep the fraction of a second
}

; Converts a FILETIME (UTC) to local time text "yyyy-mm-dd hh:mm:ss[.fffffff]", using the daylight saving
; rules of that date.
;   ptFileTime - 64-bit integer (100 ns units since 1601-01-01 UTC); <= 0 returns "".
;   plFraction - true to append the fraction of a second (7 digits), false for whole seconds.
fsFileTimeToText(ptFileTime, plFraction := true) {
    if (ptFileTime <= 0)
        return ""
    oFileTimeBuffer := Buffer(8), oSystemTime := Buffer(16), oLocalTime := Buffer(16)
    NumPut("Int64", ptFileTime, oFileTimeBuffer)
    if !DllCall("FileTimeToSystemTime", "Ptr", oFileTimeBuffer, "Ptr", oSystemTime)
        return "?"
    if !DllCall("SystemTimeToTzSpecificLocalTime", "Ptr", 0, "Ptr", oSystemTime, "Ptr", oLocalTime)
        oLocalTime := oSystemTime
    sWholeSeconds := Format("{:04}-{:02}-{:02} {:02}:{:02}:{:02}"
        , NumGet(oLocalTime, 0, "UShort"), NumGet(oLocalTime, 2, "UShort"), NumGet(oLocalTime, 6, "UShort")
        , NumGet(oLocalTime, 8, "UShort"), NumGet(oLocalTime, 10, "UShort"), NumGet(oLocalTime, 12, "UShort"))
    return plFraction ? sWholeSeconds Format(".{:07}", Mod(ptFileTime, 10000000)) : sWholeSeconds
}

; Difference between two FILETIMEs in 100 ns units (second - first). With plSubSecond false, both times are
; truncated to whole seconds first, so fractions of a second never count.
;   ptFirstTime/ptSecondTime - 64-bit FILETIME integers; plSubSecond - true to keep the fractions.
fiTimeDelta(ptFirstTime, ptSecondTime, plSubSecond) => plSubSecond ? ptSecondTime - ptFirstTime
    : (ptSecondTime // 10000000 - ptFirstTime // 10000000) * 10000000

; Formats a time difference as signed "Xd Xh Xm Xs", leaving out the parts that are zero (e.g. "+3h",
; "-1d 2h 5s"); "0s" when there is no difference. Days use the thousands separator of the number format.
;   piDelta100ns - difference in 100 ns units; plFraction - true to keep the fraction of a second.
fsFormatDelta(piDelta100ns, plFraction := true) {
    sSignText := piDelta100ns < 0 ? "-" : "+"
    iTotal100ns := Abs(piDelta100ns)
    iWholeSeconds := iTotal100ns // 10000000
    iFraction100ns := plFraction ? Mod(iTotal100ns, 10000000) : 0
    iDays := iWholeSeconds // 86400
    iHours := Mod(iWholeSeconds, 86400) // 3600
    iMinutes := Mod(iWholeSeconds, 3600) // 60
    iSeconds := Mod(iWholeSeconds, 60)
    aParts := []
    if (iDays)
        aParts.Push(fsFormatNumber(iDays) "d")
    if (iHours)
        aParts.Push(iHours "h")
    if (iMinutes)
        aParts.Push(iMinutes "m")
    if (iFraction100ns)   ; seconds with their fraction (up to 7 digits, trailing zeros dropped)
        aParts.Push(iSeconds (oApp.sNumberStyle = "us" ? "." : ",") RTrim(Format("{:07}", iFraction100ns), "0") "s")
    else if (iSeconds)
        aParts.Push(iSeconds "s")
    return aParts.Length ? sSignText fsJoinArray(aParts, " ") : "0s"
}

; Joins the items of an array with a separator and returns the text.
;   paItems - array of values; psSeparator - text placed between items.
fsJoinArray(paItems, psSeparator) {
    sJoined := ""
    for xItem in paItems
        sJoined .= (A_Index > 1 ? psSeparator : "") xItem
    return sJoined
}

; ===========================================================================
;  C7z — locating 7-Zip and using 7z.dll through its COM-like interfaces
; ===========================================================================
class C7z {
    static sDllPath := "", sExePath := "", hModule := 0, pCreateObject := 0, sTempFolder := ""
    ; format handler class ids: {23170F69-40C1-278A-1000-000110xx0000}
    static oFormats := Map("7z", "{23170F69-40C1-278A-1000-000110070000}", "zip", "{23170F69-40C1-278A-1000-000110010000}"
        , "rar", "{23170F69-40C1-278A-1000-000110030000}", "rar5", "{23170F69-40C1-278A-1000-000110CC0000}"
        , "cab", "{23170F69-40C1-278A-1000-000110080000}", "compound", "{23170F69-40C1-278A-1000-000110E50000}"
        , "udf", "{23170F69-40C1-278A-1000-000110E00000}", "iso", "{23170F69-40C1-278A-1000-000110E70000}"
        , "fat", "{23170F69-40C1-278A-1000-000110DA0000}", "tar", "{23170F69-40C1-278A-1000-000110EE0000}"
        , "gzip", "{23170F69-40C1-278A-1000-000110EF0000}", "bzip2", "{23170F69-40C1-278A-1000-000110020000}"
        , "xz", "{23170F69-40C1-278A-1000-0001100C0000}")
    static sIidInArchive := "{23170F69-40C1-278A-0000-000600600000}"
    static sIidSetProperties := "{23170F69-40C1-278A-0000-000600030000}"
    static sIidSequentialIn := "{23170F69-40C1-278A-0000-000300010000}"
    static sIidSequentialOut := "{23170F69-40C1-278A-0000-000300020000}"
    static sIidInStream := "{23170F69-40C1-278A-0000-000300030000}"
    static sIidStreamGetSize := "{23170F69-40C1-278A-0000-000300060000}"
    static sIidProgress := "{23170F69-40C1-278A-0000-000000050000}"
    static sIidOpenCallback := "{23170F69-40C1-278A-0000-000600100000}"
    static sIidExtractCallback := "{23170F69-40C1-278A-0000-000600200000}"
    static sIidOpenVolumeCallback := "{23170F69-40C1-278A-0000-000600300000}"
    static sIidPassword := "{23170F69-40C1-278A-0000-000500100000}"
    ; PROPIDs
    static kpidPath := 3, kpidIsDir := 6, kpidSize := 7, kpidPackSize := 8, kpidAttrib := 9, kpidCTime := 10
    static kpidMTime := 12, kpidSolid := 13, kpidEncrypted := 15, kpidSplitBefore := 16, kpidCRC := 19
    static kpidMethod := 22, kpidBlock := 27, kpidNumBlocks := 38, kpidIsAltStream := 63

    ; Finds 7z.dll and 7z.exe, always as a pair from one folder (7z.exe loads the 7z.dll of its folder).
    ; Compiled: embedded copies (extracted to %TEMP%), the .exe folder, the installed 7-Zip. Script: the
    ; script folder, the installed 7-Zip.
    static fLocate() {
        aInstalled := C7z.faInstalledFolders()
        aFolders := []
        if (A_IsCompiled && (sTemp := C7z.fsExtractEmbedded()) != "")
            aFolders.Push(sTemp)
        aFolders.Push(A_ScriptDir)
        for sFolder in aInstalled
            aFolders.Push(sFolder)
        for sFolder in aFolders
            if C7z.flUseFolder(sFolder)
                return
        ; no complete pair: take each one where it is (the window shows what is missing)
        for sFolder in aFolders {
            if (C7z.sExePath = "" && flUsableFile(sFolder "\7z.exe"))
                C7z.sExePath := sFolder "\7z.exe"
            if (C7z.hModule = 0 && flUsableFile(sFolder "\7z.dll"))
                C7z.flLoadDll(sFolder "\7z.dll")
        }
    }

    ; Installed 7-Zip folders (registry, Program Files), without duplicates.
    static faInstalledFolders() {
        aFolders := [], oSeen := Map()
        oSeen.CaseSense := "Off"
        aCandidates := []
        for sRoot in ["HKLM", "HKCU"]
            for sValue in ["Path64", "Path"]
                try aCandidates.Push(RTrim(RegRead(sRoot "\SOFTWARE\7-Zip", sValue), "\"))
        aCandidates.Push(A_ProgramFiles "\7-Zip", EnvGet("ProgramW6432") "\7-Zip")
        for sFolder in aCandidates
            if (sFolder != "" && sFolder != "\7-Zip" && !oSeen.Has(sFolder) && DirExist(sFolder))
                oSeen[sFolder] := true, aFolders.Push(sFolder)
        return aFolders
    }

    ; Uses the 7z.dll + 7z.exe pair of a folder when both are there and the DLL loads (64-bit).
    static flUseFolder(psFolder) {
        if !(flUsableFile(psFolder "\7z.exe") && flUsableFile(psFolder "\7z.dll"))
            return false
        if !C7z.flLoadDll(psFolder "\7z.dll")
            return false
        C7z.sExePath := psFolder "\7z.exe"
        return true
    }

    static flLoadDll(psPath) {
        hModule := DllCall("LoadLibraryW", "Str", psPath, "Ptr")   ; fails for a 32-bit DLL
        pCreate := hModule ? DllCall("GetProcAddress", "Ptr", hModule, "AStr", "CreateObject", "Ptr") : 0
        if !pCreate {
            if hModule
                DllCall("FreeLibrary", "Ptr", hModule)
            return false
        }
        C7z.hModule := hModule, C7z.pCreateObject := pCreate, C7z.sDllPath := psPath
        return true
    }

    ; Compiled only: extracts the embedded 7z.dll and 7z.exe to %TEMP%\ArchiveRepacker-7z-<pid> (removed at
    ; exit by fRemoveTemp). Returns the folder, or "" when the .exe carries no usable copies.
    static fsExtractEmbedded() {
        C7z.fRemoveStaleTemp()
        sFolder := A_Temp "\" sAppName "-7z-" DllCall("GetCurrentProcessId")
        if !(DllCall("FindResourceW", "Ptr", 0, "Str", "SEVENZIP_DLL", "Ptr", 10, "Ptr")
                && DllCall("FindResourceW", "Ptr", 0, "Str", "SEVENZIP_EXE", "Ptr", 10, "Ptr"))
            return ""   ; compiled without them
        try {
            DirCreate(sFolder)
            C7z.fSaveResource("SEVENZIP_DLL", sFolder "\7z.dll")
            C7z.fSaveResource("SEVENZIP_EXE", sFolder "\7z.exe")
        } catch as oError {
            fDebug("7-Zip extraction to " sFolder " failed: " oError.Message)
            try DirDelete(sFolder, true)
            return ""
        }
        C7z.sTempFolder := sFolder
        return sFolder
    }

    ; Writes an RCDATA resource of the .exe to a file (throws on failure).
    static fSaveResource(psName, psPath) {
        hResource := DllCall("FindResourceW", "Ptr", 0, "Str", psName, "Ptr", 10, "Ptr")   ; RT_RCDATA
        iSize := hResource ? DllCall("SizeofResource", "Ptr", 0, "Ptr", hResource, "UInt") : 0
        hData := hResource ? DllCall("LoadResource", "Ptr", 0, "Ptr", hResource, "Ptr") : 0
        pData := hData ? DllCall("LockResource", "Ptr", hData, "Ptr") : 0
        if (!pData || !iSize)
            throw Error("resource " psName " not found")
        oFile := FileOpen(psPath, "w")
        iWritten := oFile.RawWrite(pData, iSize)
        oFile.Close()
        if (iWritten != iSize)
            throw Error("resource " psName ": " iWritten " of " iSize " bytes written")
    }

    ; Removes the extracted copies of earlier runs whose process has ended (a crash skips the exit cleanup).
    static fRemoveStaleTemp() {
        Loop Files, A_Temp "\" sAppName "-7z-*", "D" {
            iPid := SubStr(A_LoopFileName, StrLen(sAppName) + 5)
            if (IsInteger(iPid) && !ProcessExist(Integer(iPid)))
                try DirDelete(A_LoopFileFullPath, true)
        }
    }

    ; At exit: unloads 7z.dll and deletes the extracted copies (running 7z.exe processes were stopped).
    static fRemoveTemp() {
        if (C7z.sTempFolder = "")
            return
        if C7z.hModule
            DllCall("FreeLibrary", "Ptr", C7z.hModule), C7z.hModule := 0, C7z.pCreateObject := 0
        Loop 10 {
            try {
                DirDelete(C7z.sTempFolder, true)
                break
            }
            Sleep(100)
        }
        C7z.sTempFolder := ""
    }

    ; Returns a GUID buffer from its text form.
    static foGuid(psGuid) {
        static oCache := Map()
        if !oCache.Has(psGuid) {
            oGuid := Buffer(16, 0)
            DllCall("ole32\CLSIDFromString", "Str", psGuid, "Ptr", oGuid)
            oCache[psGuid] := oGuid
        }
        return oCache[psGuid]
    }

    ; Creates an archive handler (IInArchive) for a format key, single-threaded decoding (callbacks must run
    ; on this thread). Returns the interface pointer or 0.
    static fpNewArchive(psFormat) {
        pArchive := 0
        if DllCall(C7z.pCreateObject, "Ptr", C7z.foGuid(C7z.oFormats[psFormat]), "Ptr", C7z.foGuid(C7z.sIidInArchive), "Ptr*", &pArchive, "Int") || !pArchive
            return 0
        pSetProperties := 0
        if (!ComCall(0, pArchive, "Ptr", C7z.foGuid(C7z.sIidSetProperties), "Ptr*", &pSetProperties, "Int") && pSetProperties) {
            ; "mt" = 1 (no decoder threads) and "mtf" = off (no multi-thread coder mixer); each set alone so an
            ; unknown name only fails its own call
            ; ONE call: SetProperties replaces the whole property set, so separate calls would undo "mt".
            ; Older handlers that do not know "mtf" refuse the pair; then "mt" alone is set.
            static sMt := "mt", sMtf := "mtf"
            oNames := Buffer(16), NumPut("Ptr", StrPtr(sMt), oNames, 0), NumPut("Ptr", StrPtr(sMtf), oNames, 8)
            oValues := Buffer(48, 0)
            NumPut("UShort", 19, oValues, 0), NumPut("UInt", 1, oValues, 8)      ; VT_UI4 1
            NumPut("UShort", 11, oValues, 24), NumPut("Short", 0, oValues, 32)  ; VT_BOOL false
            iResult := -1
            try iResult := ComCall(3, pSetProperties, "Ptr", oNames, "Ptr", oValues, "UInt", 2, "Int")
            if (iResult != 0)
                try iResult := ComCall(3, pSetProperties, "Ptr", oNames, "Ptr", oValues, "UInt", 1, "Int")
            fDebug("  " psFormat " handler: single-thread properties -> " Format("0x{:08X}", iResult & 0xFFFFFFFF))
            ObjRelease(pSetProperties)
        }
        return pArchive
    }

    ; Reads a PROPVARIANT and clears it. Returns the value ("" when empty): strings, integers (bool -> 0/1,
    ; FILETIME -> 64-bit integer).
    static fxReadProp(poVariant) {
        iType := NumGet(poVariant, 0, "UShort")
        switch iType {
            case 8: xValue := (pString := NumGet(poVariant, 8, "Ptr")) ? StrGet(pString, "UTF-16") : ""
            case 11: xValue := NumGet(poVariant, 8, "Short") != 0
            case 16, 17: xValue := NumGet(poVariant, 8, "UChar")
            case 2, 18: xValue := NumGet(poVariant, 8, "UShort")
            case 3, 19, 22, 23: xValue := NumGet(poVariant, 8, "UInt")
            case 20, 21, 64: xValue := NumGet(poVariant, 8, "Int64")
            default: xValue := ""
        }
        DllCall("ole32\PropVariantClear", "Ptr", poVariant)
        return xValue
    }

    static fxItemProp(ppArchive, piIndex, piPropId) {
        static oVariant := Buffer(24, 0)
        NumPut("UShort", 0, oVariant, 0)
        if ComCall(6, ppArchive, "UInt", piIndex, "UInt", piPropId, "Ptr", oVariant, "Int")
            return ""
        return C7z.fxReadProp(oVariant)
    }

    static fxArchiveProp(ppArchive, piPropId) {
        static oVariant := Buffer(24, 0)
        NumPut("UShort", 0, oVariant, 0)
        if ComCall(8, ppArchive, "UInt", piPropId, "Ptr", oVariant, "Int")
            return ""
        return C7z.fxReadProp(oVariant)
    }
}

; ===========================================================================
;  CCom — minimal COM objects built from AutoHotkey callbacks (x64 only)
;  Each interface is a 16-byte block {vtable pointer, owner id}; QueryInterface answers the IIDs the owner
;  registered. Reference counting is not used: owners live until CCom.fFree after the operation.
; ===========================================================================
class CCom {
    static oOwners := Map(), iNextId := 0
    static sIidUnknown := "{00000000-0000-0000-C000-000000000046}"

    ; Builds the interfaces of an owner. paInterfaces: [{aIids: [iid text...], aMethods: [callback names...]}]
    ; (methods after the 3 IUnknown ones). Returns the pointer of the first interface (also poOwner.pCom).
    static fpCreate(poOwner, paInterfaces) {
        iId := ++CCom.iNextId
        CCom.oOwners[iId] := poOwner
        poOwner.iComId := iId, poOwner.oComIids := Map(), poOwner.aComBuffers := []
        for oInterface in paInterfaces {
            oVtable := Buffer((3 + oInterface.aMethods.Length) * 8)
            NumPut("Ptr", CCom.fpCallback("QI"), oVtable, 0)
            NumPut("Ptr", CCom.fpCallback("Ref"), oVtable, 8)
            NumPut("Ptr", CCom.fpCallback("Ref"), oVtable, 16)
            for sMethod in oInterface.aMethods
                NumPut("Ptr", CCom.fpCallback(sMethod), oVtable, (2 + A_Index) * 8)
            oBlock := Buffer(16)
            NumPut("Ptr", oVtable.Ptr, oBlock, 0), NumPut("Ptr", iId, oBlock, 8)
            poOwner.aComBuffers.Push(oVtable, oBlock)
            for sIid in oInterface.aIids
                poOwner.oComIids[StrUpper(sIid)] := oBlock.Ptr
            if (A_Index = 1)
                poOwner.pCom := oBlock.Ptr
        }
        return poOwner.pCom
    }

    static fFree(poOwner) {
        if poOwner.HasOwnProp("iComId")
            CCom.oOwners.Delete(poOwner.iComId)
    }

    ; Returns (creating once) the callback pointer for a method name. Names map to fiCom<Name> functions.
    static fpCallback(psName) {
        static oCallbacks := Map()
        static oParamCounts := Map("QI", 3, "Ref", 1, "Read", 4, "Seek", 4, "GetSize", 2, "OpenSetTotal", 3, "OpenSetCompleted", 3
            , "VolProp", 3, "VolStream", 3, "Password", 2, "ExSetTotal", 2, "ExSetCompleted", 2, "ExGetStream", 4
            , "ExPrepare", 2, "ExResult", 2, "Write", 4)
        if !oCallbacks.Has(psName)
            oCallbacks[psName] := CallbackCreate(%"fiCom" psName%, "F", oParamCounts[psName])
        return oCallbacks[psName]
    }

    static foOwner(ppThis) => CCom.oOwners.Get(NumGet(ppThis, 8, "Ptr"), "")
}

; Text form of a GUID at an address.
fsGuidAt(ppGuid) {
    oText := Buffer(80, 0)
    DllCall("ole32\StringFromGUID2", "Ptr", ppGuid, "Ptr", oText, "Int", 40)
    return StrUpper(StrGet(oText, "UTF-16"))
}

; Runs an owner method from a callback; any AutoHotkey error becomes E_FAIL (no error dialog mid-call).
fiComDispatch(ppThis, psMethod, paArgs*) {
    if oApp.lDebug
        fDebugCallback(psMethod, paArgs)
    try {
        oOwner := CCom.foOwner(ppThis)
        return oOwner ? oOwner.%psMethod%(paArgs*) : 0x80004005
    } catch
        return 0x80004005
}

; Low 32 bits of a callback argument as unsigned / signed.
fiU32(piValue) => piValue & 0xFFFFFFFF
fiS32(piValue) => (piValue & 0x80000000) ? (piValue & 0xFFFFFFFF) - 0x100000000 : piValue & 0xFFFFFFFF

fiComQI(ppThis, ppIid, ppOut) {
    try {
        oOwner := CCom.foOwner(ppThis)
        sIid := fsGuidAt(ppIid)
        if (oOwner && sIid = CCom.sIidUnknown) {
            NumPut("Ptr", ppThis, ppOut)
            return 0
        }
        if (oOwner && oOwner.oComIids.Has(sIid)) {
            NumPut("Ptr", oOwner.oComIids[sIid], ppOut)
            return 0
        }
    }
    NumPut("Ptr", 0, ppOut)
    return 0x80004002   ; E_NOINTERFACE
}
fiComRef(ppThis) => 1
fiComRead(ppThis, ppData, piSize, ppDone) => fiComDispatch(ppThis, "fiRead", ppData, fiU32(piSize), ppDone)
fiComSeek(ppThis, piOffset, piOrigin, ppNewPos) => fiComDispatch(ppThis, "fiSeek", piOffset, fiU32(piOrigin), ppNewPos)
fiComGetSize(ppThis, ppSize) => fiComDispatch(ppThis, "fiGetSize", ppSize)
fiComOpenSetTotal(ppThis, ppFiles, ppBytes) => 0
fiComOpenSetCompleted(ppThis, ppFiles, ppBytes) => 0
fiComVolProp(ppThis, piPropId, ppVariant) => fiComDispatch(ppThis, "fiVolumeProp", fiU32(piPropId), ppVariant)
fiComVolStream(ppThis, ppName, ppStream) => fiComDispatch(ppThis, "fiVolumeStream", ppName, ppStream)
fiComPassword(ppThis, ppPassword) => fiComDispatch(ppThis, "fiPassword", ppPassword)
fiComExSetTotal(ppThis, piTotal) => 0
fiComExSetCompleted(ppThis, ppDone) => oApp.lCancel ? 0x80004004 : 0   ; E_ABORT stops the extraction
fiComExGetStream(ppThis, piIndex, ppStream, piMode) => fiComDispatch(ppThis, "fiGetStream", fiU32(piIndex), ppStream, fiS32(piMode))
fiComExPrepare(ppThis, piMode) => 0
fiComExResult(ppThis, piResult) => fiComDispatch(ppThis, "fiSetResult", fiS32(piResult))
fiComWrite(ppThis, ppData, piSize, ppDone) => fiComDispatch(ppThis, "fiWrite", ppData, fiU32(piSize), ppDone)

; ---------------------------------------------------------------------------
; CInStream — IInStream over one file or several files read as one (volume set .7z.001, .002...).
class CInStream {
    ; Opens the files; returns the stream object, or "" with the system message in psError.
    static foOpen(paPaths, &psError) {
        oStream := CInStream()
        oStream.aParts := [], oStream.iPos := 0, oStream.iTotal := 0
        for sPath in paPaths {
            hFile := DllCall("CreateFileW", "Str", fsLongPath(sPath), "UInt", 0x80000000, "UInt", 7, "Ptr", 0, "UInt", 3, "UInt", 0x08000000, "Ptr", 0, "Ptr")
            if (hFile = -1) {
                psError := OSError(A_LastError).Message
                oStream.fClose()
                return ""
            }
            iSize := 0
            DllCall("GetFileSizeEx", "Ptr", hFile, "Int64*", &iSize)
            oStream.aParts.Push({hFile: hFile, iStart: oStream.iTotal, iSize: iSize})
            oStream.iTotal += iSize
        }
        CCom.fpCreate(oStream, [{aIids: [C7z.sIidInStream, C7z.sIidSequentialIn], aMethods: ["Read", "Seek"]}
            , {aIids: [C7z.sIidStreamGetSize], aMethods: ["GetSize"]}])
        return oStream
    }

    fiRead(ppData, piSize, ppDone) {
        iDone := 0
        while (piSize > 0 && this.iPos < this.iTotal) {
            oPart := ""
            for oCandidate in this.aParts
                if (this.iPos >= oCandidate.iStart && this.iPos < oCandidate.iStart + oCandidate.iSize) {
                    oPart := oCandidate
                    break
                }
            if !oPart
                break
            iOffset := this.iPos - oPart.iStart
            iWanted := Min(piSize, oPart.iSize - iOffset)
            iRead := 0
            if !DllCall("SetFilePointerEx", "Ptr", oPart.hFile, "Int64", iOffset, "Ptr", 0, "UInt", 0)
                || !DllCall("ReadFile", "Ptr", oPart.hFile, "Ptr", ppData + iDone, "UInt", iWanted, "UInt*", &iRead, "Ptr", 0) {
                if ppDone
                    NumPut("UInt", iDone, ppDone)
                return 0x80004005
            }
            if !iRead
                break
            iDone += iRead, piSize -= iRead, this.iPos += iRead
            if (iDone > 0)   ; one part per call is enough (a short read is allowed)
                break
        }
        if ppDone
            NumPut("UInt", iDone, ppDone)
        return 0
    }

    fiSeek(piOffset, piOrigin, ppNewPos) {
        iBase := piOrigin = 0 ? 0 : piOrigin = 1 ? this.iPos : this.iTotal
        iNew := iBase + piOffset
        if (iNew < 0)
            return 0x80070083   ; HRESULT_FROM_WIN32(ERROR_NEGATIVE_SEEK)
        this.iPos := iNew
        if ppNewPos
            NumPut("Int64", iNew, ppNewPos)
        return 0
    }

    fiGetSize(ppSize) {
        NumPut("Int64", this.iTotal, ppSize)
        return 0
    }

    fClose() {
        for oPart in this.aParts
            DllCall("CloseHandle", "Ptr", oPart.hFile)
        this.aParts := []
        CCom.fFree(this)
    }
}

; ---------------------------------------------------------------------------
; COpenCallback — IArchiveOpenCallback + IArchiveOpenVolumeCallback + ICryptoGetTextPassword.
class COpenCallback {
    static foNew(psFolder, psFirstName, psPassword, plHasPassword) {
        oCallback := COpenCallback()
        oCallback.sFolder := psFolder, oCallback.sFirstName := psFirstName
        oCallback.sPassword := psPassword, oCallback.lHasPassword := plHasPassword
        oCallback.lAsked := false, oCallback.aStreams := []
        CCom.fpCreate(oCallback, [{aIids: [C7z.sIidOpenCallback], aMethods: ["OpenSetTotal", "OpenSetCompleted"]}
            , {aIids: [C7z.sIidOpenVolumeCallback], aMethods: ["VolProp", "VolStream"]}
            , {aIids: [C7z.sIidPassword], aMethods: ["Password"]}])
        return oCallback
    }

    fiVolumeProp(piPropId, ppVariant) {
        NumPut("UShort", 0, ppVariant, 0)
        if (piPropId = 4) {   ; kpidName: name of the volume being opened
            NumPut("UShort", 8, ppVariant, 0)
            NumPut("Ptr", DllCall("oleaut32\SysAllocString", "Str", this.sFirstName, "Ptr"), ppVariant, 8)
        }
        return 0
    }

    fiVolumeStream(ppName, ppStream) {
        NumPut("Ptr", 0, ppStream)
        sName := StrGet(ppName, "UTF-16")
        sPath := InStr(sName, ":") || SubStr(sName, 1, 2) = "\\" ? sName : this.sFolder "\" sName
        if (DllCall("GetFileAttributesW", "Str", fsLongPath(sPath), "UInt") = 0xFFFFFFFF)
            return 1   ; S_FALSE: no such volume
        sError := ""
        oStream := CInStream.foOpen([sPath], &sError)
        if !oStream
            return 1
        this.aStreams.Push(oStream)
        NumPut("Ptr", oStream.pCom, ppStream)
        return 0
    }

    fiPassword(ppPassword) {
        this.lAsked := true
        if !this.lHasPassword
            return 0x80004004   ; E_ABORT: no password to offer
        NumPut("Ptr", DllCall("oleaut32\SysAllocString", "Str", this.sPassword, "Ptr"), ppPassword)
        return 0
    }

    fClose() {
        for oStream in this.aStreams
            oStream.fClose()
        this.aStreams := []
        CCom.fFree(this)
    }
}

; ---------------------------------------------------------------------------
; CExtractCallback — IArchiveExtractCallback + ICryptoGetTextPassword. Test mode records the result of each
; item; hash mode feeds the chosen items to hashers (or collects one item's bytes) through COutStream.
class CExtractCallback {
    static foNew(psPassword, plHasPassword) {
        oCallback := CExtractCallback()
        oCallback.sPassword := psPassword, oCallback.lHasPassword := plHasPassword, oCallback.lAsked := false
        oCallback.oResults := Map(), oCallback.iCurrent := -1, oCallback.oTargets := Map(), oCallback.aOutStreams := []
        CCom.fpCreate(oCallback, [{aIids: [C7z.sIidExtractCallback, C7z.sIidProgress], aMethods: ["ExSetTotal", "ExSetCompleted", "ExGetStream", "ExPrepare", "ExResult"]}
            , {aIids: [C7z.sIidPassword], aMethods: ["Password"]}])
        return oCallback
    }

    ; piMode: 0 = extract, 1 = test, 2 = skip.
    fiGetStream(piIndex, ppStream, piMode) {
        this.iCurrent := piIndex
        NumPut("Ptr", 0, ppStream)
        if (piMode = 0 && this.oTargets.Has(piIndex)) {
            oOut := COutStream.foNew(this.oTargets[piIndex])
            this.aOutStreams.Push(oOut)
            NumPut("Ptr", oOut.pCom, ppStream)
        }
        return 0
    }

    ; piResult: 0 OK, 1 unsupported method, 2 data error, 3 CRC error, 4 unavailable, 5 unexpected end,
    ; 6 data after end, 7 not an archive, 8 headers error, 9 wrong password.
    fiSetResult(piResult) {
        this.oResults[this.iCurrent] := piResult
        return 0
    }

    fiPassword(ppPassword) {
        this.lAsked := true
        if !this.lHasPassword
            return 0x80004004
        NumPut("Ptr", DllCall("oleaut32\SysAllocString", "Str", this.sPassword, "Ptr"), ppPassword)
        return 0
    }

    fClose() {
        for oOut in this.aOutStreams
            CCom.fFree(oOut)
        this.aOutStreams := []
        CCom.fFree(this)
    }
}

; COutStream — ISequentialOutStream that feeds a target {aHashers} or collects bytes {oCollect: {oData, iSize}}.
class COutStream {
    static foNew(poTarget) {
        oOut := COutStream()
        oOut.oTarget := poTarget
        CCom.fpCreate(oOut, [{aIids: [C7z.sIidSequentialOut], aMethods: ["Write"]}])
        return oOut
    }

    fiWrite(ppData, piSize, ppDone) {
        oTarget := this.oTarget
        if ppDone
            NumPut("UInt", piSize, ppDone)
        if oTarget.HasOwnProp("oTar")   ; tar headers read on the fly (compressed tar)
            return oTarget.oTar.fiFeed(ppData, piSize)
        if oTarget.HasOwnProp("aHashers") {
            for oHasher in oTarget.aHashers
                flHasherUpdate(oHasher, ppData, piSize)
            oTarget.iBytes += piSize
        } else {
            oCollect := oTarget.oCollect
            if (oCollect.iSize + piSize <= iMaxChecksumFileBytes) {
                if (oCollect.oData.Size < oCollect.iSize + piSize)
                    oCollect.oData.Size := Max(oCollect.iSize + piSize, oCollect.oData.Size * 2)
                DllCall("RtlMoveMemory", "Ptr", oCollect.oData.Ptr + oCollect.iSize, "Ptr", ppData, "UPtr", piSize)
                oCollect.iSize += piSize
            }
        }
        return 0
    }
}

; ---------------------------------------------------------------------------
; CTarScan — reads the headers of a tar stream as it is decompressed (7z.dll gives a .tar.gz/.tar.bz2/
; .tar.xz as one inner .tar item): name, size, type and modified date of every entry, the data skipped.
; ustar prefix, GNU long names (L) and pax headers (x: path, mtime) understood. Used only to date the
; archive by its newest item (Rafael, 2026-12-08). aItems follow fReadListing's item fields.
class CTarScan {
    __New() {
        this.aItems := [], this.iSkip := 0, this.oHeader := Buffer(512, 0), this.iHeaderFill := 0
        this.iMetaLeft := 0, this.iMetaPad := 0, this.iMetaType := 0, this.oMeta := Buffer(0), this.iMetaFill := 0
        this.sLongName := "", this.oPax := Map(), this.lBad := false, this.lEnd := false, this.iZeroBlocks := 0
    }

    ; Takes the next bytes of the tar stream. Returns 0, or E_ABORT once nothing more is needed.
    fiFeed(ppData, piSize) {
        iPos := 0
        while (iPos < piSize && !this.lBad && !this.lEnd) {
            if (this.iSkip > 0) {
                iTake := Min(this.iSkip, piSize - iPos)
                this.iSkip -= iTake, iPos += iTake
                continue
            }
            if (this.iMetaLeft > 0) {
                iTake := Min(this.iMetaLeft, piSize - iPos)
                DllCall("RtlMoveMemory", "Ptr", this.oMeta.Ptr + this.iMetaFill, "Ptr", ppData + iPos, "UPtr", iTake)
                this.iMetaFill += iTake, this.iMetaLeft -= iTake, iPos += iTake
                if !this.iMetaLeft
                    this.fEndMeta()
                continue
            }
            iTake := Min(512 - this.iHeaderFill, piSize - iPos)
            DllCall("RtlMoveMemory", "Ptr", this.oHeader.Ptr + this.iHeaderFill, "Ptr", ppData + iPos, "UPtr", iTake)
            this.iHeaderFill += iTake, iPos += iTake
            if (this.iHeaderFill = 512)
                this.iHeaderFill := 0, this.fHeader()
        }
        return (this.lBad || this.lEnd || oApp.lCancel) ? 0x80004004 : 0
    }

    fHeader() {
        oHeader := this.oHeader
        iSum := 0, lZero := true
        Loop 512 {
            iByte := NumGet(oHeader, A_Index - 1, "UChar")
            if iByte
                lZero := false
            iSum += (A_Index > 148 && A_Index <= 156) ? 32 : iByte   ; the checksum field counts as spaces
        }
        if lZero {   ; two zero blocks end the archive
            if (++this.iZeroBlocks >= 2)
                this.lEnd := true
            return
        }
        this.iZeroBlocks := 0
        if (iSum != CTarScan.fiNumber(oHeader, 148, 8)) {
            this.lBad := true
            return
        }
        iSize := CTarScan.fiNumber(oHeader, 124, 12)
        iType := NumGet(oHeader, 156, "UChar")   ; type flag, compared as a byte (case matters)
        iPad := Mod(512 - Mod(iSize, 512), 512)
        if (iType = 0x4C || iType = 0x78) {   ; "L" GNU long name / "x" pax header of the next entry
            this.iMetaType := iType, this.iMetaLeft := iSize, this.iMetaPad := iPad, this.iMetaFill := 0
            this.oMeta := Buffer(Max(1, Min(iSize, 0x100000)))
            if (iSize > 0x100000)   ; absurd: do not keep it
                this.iMetaLeft := 0, this.iSkip := iSize + iPad
            else if !iSize
                this.fEndMeta()
            return
        }
        if (iType = 0x67 || iType = 0x4B || iType = 0x56 || iType = 0x4D) {   ; "g" global pax, "K" long link name, "V" volume label, "M" continuation
            this.iSkip := iSize + iPad
            return
        }
        sName := CTarScan.fsText(oHeader, 0, 100)
        if (StrGet(oHeader.Ptr + 257, 5, "CP0") = "ustar" && (sPrefix := CTarScan.fsText(oHeader, 345, 155)) != "")
            sName := sPrefix "/" sName
        if (this.sLongName != "")
            sName := this.sLongName
        tUnix := CTarScan.fiNumber(oHeader, 136, 12), iFraction := 0
        if this.oPax.Has("path")
            sName := this.oPax["path"]
        if this.oPax.Has("mtime")
            CTarScan.fParsePaxTime(this.oPax["mtime"], &tUnix, &iFraction)
        if this.oPax.Has("size") && IsInteger(this.oPax["size"])
            iSize := Integer(this.oPax["size"]), iPad := Mod(512 - Mod(iSize, 512), 512)
        this.sLongName := "", this.oPax := Map()
        lDir := iType = 0x35 || SubStr(sName, -1) = "/"
        sPath := RTrim(StrReplace(sName, "/", "\"), "\")
        if (SubStr(sPath, 1, 2) = ".\")
            sPath := SubStr(sPath, 3)
        lData := iType = 0 || iType = 0x30 || iType = 0x37 || iType < 0x30 || iType > 0x37   ; "1"-"6" (links, devices, folders, fifos): no data
        if (sPath != "" && sPath != ".")
            this.aItems.Push({iIndex: this.aItems.Length, sPath: sPath, lDir: lDir, iSize: lData && !lDir ? iSize : 0
                , iCrc: -1, iBlock: -1, tModified: tUnix > 0 ? (tUnix + 11644473600) * 10000000 + iFraction : 0, tCreated: 0
                , iAttr: lDir ? 0x10 : 0, lEnc: false, lAlt: false, lSplitBefore: false})
        this.iSkip := lData ? iSize + iPad : 0
    }

    fEndMeta() {
        sText := StrGet(this.oMeta.Ptr, this.iMetaFill, "UTF-8")
        if (this.iMetaType = 0x4C)
            this.sLongName := RTrim(sText, "`n" Chr(0))
        else {   ; pax records: "<length> <key>=<value>`n"
            Loop Parse sText, "`n" {
                if !(iSpace := InStr(A_LoopField, " ")) || !(iEqual := InStr(A_LoopField, "=", , iSpace))
                    continue
                this.oPax[SubStr(A_LoopField, iSpace + 1, iEqual - iSpace - 1)] := SubStr(A_LoopField, iEqual + 1)
            }
        }
        this.iSkip := this.iMetaPad
    }

    ; Octal number of a header field (spaces/NULs around), or GNU base-256 when the first byte has 0x80.
    static fiNumber(poHeader, piOffset, piLength) {
        iFirst := NumGet(poHeader, piOffset, "UChar")
        iValue := 0
        if (iFirst & 0x80) {
            iValue := iFirst & 0x7F
            Loop piLength - 1
                iValue := (iValue << 8) | NumGet(poHeader, piOffset + A_Index, "UChar")
            return iValue
        }
        Loop piLength {
            iByte := NumGet(poHeader, piOffset + A_Index - 1, "UChar")
            if (iByte >= 0x30 && iByte <= 0x37)
                iValue := iValue * 8 + iByte - 0x30
            else if (iValue || (iByte != 0x20 && iByte != 0))
                break
        }
        return iValue
    }

    ; Text of a NUL-padded header field (UTF-8).
    static fsText(poHeader, piOffset, piLength) {
        iLength := 0
        while (iLength < piLength && NumGet(poHeader, piOffset + iLength, "UChar"))
            iLength++
        return iLength ? StrGet(poHeader.Ptr + piOffset, iLength, "UTF-8") : ""
    }

    ; pax mtime "1700000000.123456789" -> whole seconds and the fraction in 100-ns units.
    static fParsePaxTime(psValue, &ptUnix, &piFraction) {
        aParts := StrSplit(Trim(psValue), ".")
        if !IsInteger(aParts[1])
            return
        ptUnix := Integer(aParts[1]), piFraction := 0
        if (aParts.Length > 1 && IsDigit(aParts[2]) && aParts[2] != "")
            piFraction := Integer(SubStr(aParts[2] "0000000", 1, 7))
    }
}

; ===========================================================================
;  CNameRules — name helpers (subset of FileNameNormalizer 1.0.2)
; ===========================================================================
class CNameRules {
    static oReservedBases := ""

    ; Unicode normalization form C (composed). Returns psText unchanged when
    ; Windows cannot normalize it (e.g. invalid UTF-16).
    static fsNfc(psText) {
        iSize := DllCall("Normaliz\NormalizeString", "Int", 1, "WStr", psText, "Int", -1, "Ptr", 0, "Int", 0, "Int")
        loop 4 {
            if iSize <= 0
                return psText
            oBuf := Buffer(iSize * 2, 0)
            iResult := DllCall("Normaliz\NormalizeString", "Int", 1, "WStr", psText, "Int", -1, "Ptr", oBuf, "Int", iSize, "Int")
            if iResult > 0
                return StrGet(oBuf, "UTF-16")
            if A_LastError != 122   ; ERROR_INSUFFICIENT_BUFFER
                return psText
            iSize := -iResult + 16  ; a negative result is the estimated size
        }
        return psText
    }

    ; The part of the name Windows compares with the reserved device names:
    ; before the first dot, without trailing spaces.
    static fsReservedBase(psName) {
        iDot := InStr(psName, ".")
        return RTrim(iDot ? SubStr(psName, 1, iDot - 1) : psName, " ")
    }

    static flIsReservedBase(psBase) {
        if StrLen(psBase) < 3 || StrLen(psBase) > 7
            return false
        if !IsObject(CNameRules.oReservedBases) {
            oSet := Map()
            for sBase in ["CON", "PRN", "AUX", "NUL", "CONIN$", "CONOUT$", "COM¹", "COM²", "COM³", "LPT¹", "LPT²", "LPT³"]
                oSet[sBase] := true
            loop 10
                oSet["COM" (A_Index - 1)] := true, oSet["LPT" (A_Index - 1)] := true
            CNameRules.oReservedBases := oSet
        }
        return CNameRules.oReservedBases.Has(StrUpper(psBase))
    }

}

; ===========================================================================
;  CFolderPicker — folder picker: the field's folder selected, or "This PC"
; ===========================================================================
class CFolderPicker {
    static sThisPcClsid := "::{20D04FE0-3AEA-1069-A2D8-08002B30309D}"   ; "This PC" shell folder
    static iTries := 0, iShown := 0, sMode := "", oTarget := "", sThisPcName := ""

    ; Shows the folder picker, modal to poOwner.
    ;   psStart  - the folder in the field. When it exists, the picker opens with it
    ;              selected (visible inside its parent, not expanded); when it no longer
    ;              exists, with the nearest parent that still exists selected. When the
    ;              field is empty (or nothing of the path exists) it opens at "This PC",
    ;              expanded to show the drives.
    ;   psPrompt - text shown in the picker.
    ; Returns the chosen folder, or "" when cancelled.
    static fsPick(poOwner, psStart, psPrompt) {
        poOwner.Opt("+OwnDialogs")
        sStart := CFolderPicker.fsStartFolder(psStart)
        CFolderPicker.iTries := 0, CFolderPicker.iShown := 0
        if sStart = "" {
            CFolderPicker.sMode := "thispc"
            sStart := CFolderPicker.sThisPcClsid
        } else {
            CFolderPicker.sMode := "select"
            CFolderPicker.oTarget := Buffer(StrLen(sStart) * 2 + 2, 0)   ; kept alive for BFFM_SETSELECTIONW
            StrPut(sStart, CFolderPicker.oTarget, "UTF-16")
        }
        SetTimer(CFolderPicker.foTimer(), 100)   ; runs while the picker is open
        ; "*" = initial selection only: the tree root stays the Desktop
        sChosen := DirSelect("*" sStart, 3, psPrompt)
        CFolderPicker.fStopTimer()
        return sChosen
    }

    ; The folder the picker starts at: the one typed in the field or, when it does not
    ; exist (any more), its nearest parent that does. "\\?\" is removed and a path of
    ; 260 characters or more is shortened to the nearest parent below that, because the
    ; Windows folder picker cannot select such paths. Returns "" when nothing exists.
    static fsStartFolder(psPath) {
        sPath := Trim(psPath, " `t`"")
        if sPath = ""
            return ""
        if SubStr(sPath, 1, 8) = "\\?\UNC\"
            sPath := "\\" SubStr(sPath, 9)
        else if SubStr(sPath, 1, 4) = "\\?\"
            sPath := SubStr(sPath, 5)
        oBuf := Buffer(65536 * 2, 0)
        if DllCall("GetFullPathNameW", "WStr", sPath, "UInt", 65536, "Ptr", oBuf, "Ptr", 0, "UInt")
            sPath := StrGet(oBuf, "UTF-16")
        sPath := CFolderPicker.fsTidy(sPath)
        loop 1000 {
            if sPath = ""
                return ""
            if StrLen(sPath) < 260 && InStr(FileExist(fsLongPath(sPath)), "D")
                return sPath
            SplitPath(sPath, , &sParent)
            sParent := CFolderPicker.fsTidy(sParent)
            if sParent = sPath || StrLen(sParent) >= StrLen(sPath)
                return ""   ; reached the root and it does not exist either
            sPath := sParent
        }
        return ""
    }

    ; No backslash at the end, except for a drive root ("C:\").
    static fsTidy(psPath) {
        sPath := RTrim(psPath, "\")
        if StrLen(sPath) = 2 && SubStr(sPath, 2, 1) = ":"
            sPath .= "\"
        return sPath
    }

    ; Timer while the picker is open (gives up after about 3 s).
    ;   "thispc": once "This PC" is the selected tree item, expands it so the drives
    ;             show at once.
    ;   "select": the Windows folder picker selects the start folder but leaves the tree
    ;             scrolled to the top (the Desktop), so the folder seems not to be
    ;             selected. Here the selected folder is collapsed and scrolled into view
    ;             with its parent at the top of the tree. While the selection has not
    ;             reached the folder yet (still on the Desktop), it is asked for again.
    static fOnTimer() {
        if CFolderPicker.sMode = "thispc" && CFolderPicker.sThisPcName = ""
            try CFolderPicker.sThisPcName := ComObject("Shell.Application").NameSpace(17).Title   ; 17 = ssfDRIVES (localized name)
        if ++CFolderPicker.iTries > 30 {
            CFolderPicker.fStopTimer()
            return
        }
        hDialog := WinExist("ahk_class #32770 ahk_pid " DllCall("GetCurrentProcessId"))
        if !hDialog
            return
        try hTree := ControlGetHwnd("SysTreeView321", hDialog)
        catch
            return
        hItem := SendMessage(0x110A, 9, 0, hTree)   ; TVM_GETNEXTITEM, TVGN_CARET (selected item)
        if !hItem
            return
        if CFolderPicker.sMode = "thispc" {
            if CFolderPicker.sThisPcName != "" && CFolderPicker.fsTreeItemText(hTree, hItem) != CFolderPicker.sThisPcName
                return   ; the picker has not selected "This PC" yet
            SendMessage(0x1102, 2, hItem, hTree)   ; TVM_EXPAND, TVE_EXPAND
            SendMessage(0x1114, 0, hItem, hTree)   ; TVM_ENSUREVISIBLE
            CFolderPicker.fStopTimer()
            return
        }
        if hItem = SendMessage(0x110A, 0, 0, hTree) {   ; TVGN_ROOT: still on the Desktop
            if Mod(CFolderPicker.iTries, 5) = 0
                SendMessage(0x467, 1, CFolderPicker.oTarget.Ptr, hDialog)   ; BFFM_SETSELECTIONW, by path
            return
        }
        SendMessage(0x1102, 1, hItem, hTree)   ; TVM_EXPAND, TVE_COLLAPSE: selected, not expanded
        hParent := SendMessage(0x110A, 3, hItem, hTree)   ; TVGN_PARENT
        if hParent
            SendMessage(0x110B, 5, hParent, hTree)   ; TVM_SELECTITEM, TVGN_FIRSTVISIBLE: parent at the top
        SendMessage(0x1114, 0, hItem, hTree)   ; TVM_ENSUREVISIBLE (parent with many subfolders)
        ; the tree may still be filling in: repeat on three ticks, then stop
        if ++CFolderPicker.iShown >= 3
            CFolderPicker.fStopTimer()
    }

    ; SetTimer needs the same function object to stop it: ObjBindMethod makes a
    ; new one each time, so the timer is kept in a static variable.
    static fStopTimer() => SetTimer(CFolderPicker.foTimer(), 0)

    static foTimer() {
        static oTimer := ObjBindMethod(CFolderPicker, "fOnTimer")
        return oTimer
    }

    ; Text of a tree view item (the tree belongs to this process).
    static fsTreeItemText(phTree, phItem) {
        oItem := Buffer(16 + 6 * A_PtrSize, 0), oText := Buffer(2 * 260, 0)
        NumPut("UInt", 0x11, oItem, 0)                          ; TVIF_TEXT | TVIF_HANDLE
        NumPut("Ptr", phItem, oItem, A_PtrSize)                 ; hItem
        NumPut("Ptr", oText.Ptr, oItem, 8 + 2 * A_PtrSize)      ; pszText
        NumPut("Int", 260, oItem, 8 + 3 * A_PtrSize)            ; cchTextMax
        if !SendMessage(0x113E, 0, oItem, phTree)               ; TVM_GETITEMW
            return ""
        return StrGet(NumGet(oItem, 8 + 2 * A_PtrSize, "Ptr"))
    }
}

; ===========================================================================

; ===========================================================================
;  CLatestVersion — is there a newer version in the public repository?
; ===========================================================================
; Latest version of a script, read once from its folder in the public repository: __latest-version.txt holds the suffix
; of the newest file name, "1.4.55-20261230". The request is asynchronous (the window never waits) and every failure is
; silent. The request carries only the address of the file. GitHub may answer with a copy up to 5 minutes old.
; Same class in every script: copy it as it is.
class CLatestVersion {
    static sBaseUrl := "https://raw.githubusercontent.com/rnbrito/AHK_scripts/main/"
    static sVersion := "", sDate := ""   ; the latest version, once known (never older than the running one)
    static lNewer := false               ; it is newer than the running one
    static oRequest := 0, sRunning := "", fDone := 0, iDeadline := 0

    ; Starts the request.
    ;   psFolder - folder of the script in the repository; psRunning - running version; pfDone - called when the latest is known.
    static fStart(psFolder, psRunning, pfDone) {
        this.sRunning := psRunning, this.fDone := pfDone
        this.fPollBound := ObjBindMethod(this, "fPoll")
        try {
            this.oRequest := ComObject("WinHttp.WinHttpRequest.5.1")
            this.oRequest.Open("GET", this.sBaseUrl psFolder "/__latest-version.txt", true)
            this.oRequest.SetTimeouts(10000, 10000, 10000, 10000)
            this.oRequest.Send()
        } catch {
            this.oRequest := 0
            return
        }
        this.iDeadline := A_TickCount + 30000
        SetTimer(this.fPollBound, 250)
    }

    ; Timer: looks for the answer, gives up after 30 s.
    static fPoll() {
        sAnswer := ""
        try {
            this.oRequest.WaitForResponse(0)   ; an error here = the request failed
            try
                sAnswer := this.oRequest.Status = 200 ? this.oRequest.ResponseText : ""
            catch {   ; no complete answer yet
                if (A_TickCount < this.iDeadline)
                    return
                this.oRequest.Abort()
            }
        }
        SetTimer(this.fPollBound, 0)
        this.oRequest := 0
        if (!RegExMatch(sAnswer, "^\s*(\d+\.\d+\.\d+)-(\d{4})(\d\d)(\d\d)\s*$", &oMatch) || VerCompare(oMatch[1], this.sRunning) < 0)
            return
        this.sVersion := oMatch[1], this.sDate := oMatch[2] "-" oMatch[3] "-" oMatch[4]
        this.lNewer := VerCompare(oMatch[1], this.sRunning) > 0
        this.fDone.Call()
    }
}

; ===========================================================================
;  CTaskbarProgress — progress on the taskbar button
; ===========================================================================
class CTaskbarProgress {
    ; Progress shown on the window's taskbar button through ITaskbarList3 (Windows 7 and later).
    ; Any failure (no taskbar, Explorer restarting) is ignored: the status bar still shows the progress.
    static oList := ""

    static foList() {
        if !IsObject(CTaskbarProgress.oList) {
            try {
                oList := ComObject("{56FDF344-FD6D-11d0-958A-006097C9A090}", "{ea1afb91-9e28-4b86-90e9-9e9f8a5eefaf}")
                ComCall(3, oList)   ; HrInit
                CTaskbarProgress.oList := oList
            }
        }
        return CTaskbarProgress.oList
    }

    static fSet(phWnd, piDone, piTotal) {
        if !IsObject(oList := CTaskbarProgress.foList())
            return
        try {
            ComCall(10, oList, "Ptr", phWnd, "UInt", 2)   ; SetProgressState TBPF_NORMAL
            ComCall(9, oList, "Ptr", phWnd, "UInt64", Max(0, Min(piDone, piTotal)), "UInt64", Max(1, piTotal))   ; SetProgressValue
        }
    }

    static fBusy(phWnd) {
        if IsObject(oList := CTaskbarProgress.foList())
            try ComCall(10, oList, "Ptr", phWnd, "UInt", 1)   ; TBPF_INDETERMINATE
    }

    static fClear(phWnd) {
        if IsObject(oList := CTaskbarProgress.foList())
            try ComCall(10, oList, "Ptr", phWnd, "UInt", 0)   ; TBPF_NOPROGRESS
    }
}

; ===========================================================================
;  CScanPool — files read at the same time by the scan
; ===========================================================================
; Hashes run in Windows threads made of a small block of machine code (src\hashthread.c) that never calls back into
; AutoHotkey, which only runs safely on its own thread; integrity tests run in 7z.exe processes. The script starts
; them, polls them and applies the results, always on its own thread. The queue follows the "Order" list. The progress is measured in bytes: each row is worth its iPlan (fiPlanRow).
; Task: {sKind: "hash" or "test", oRow, sPath, iBytes}; "hash" also has aKeys (algorithms) and aSums (entries that
; get the result in sCheck), oStamp (CHashCache.foStampOf) and aSharers, the other hard links of the file that wait for
; the same reading: [{oRow, sPath, aKeys, aSums, iBytes}].
class CScanPool {
    static iBufferSize := 1024 * 1024

    ; piLimit - tasks at the same time; piPlanned - sum of iPlan; piRows - number of rows; plOnlyCheck - "Verify
    ; hashes": the sidecars are not touched afterwards.
    __New(piLimit, piPlanned, piRows, plOnlyCheck := false) {
        this.iLimit := piLimit, this.iPlanned := Max(1, piPlanned), this.iRows := piRows, this.lOnlyCheck := plOnlyCheck
        this.aQueue := [], this.aActive := [], this.aBuffers := []
        this.iDone := 0, this.iRowsDone := 0, this.iBytesRead := 0, this.iSerial := 0, this.iReused := 0, this.iReusedBytes := 0, this.iShared := 0, this.iSharedBytes := 0
        this.iFirstTick := 0, this.iLastTick := 0, this.iProgressTick := 0
        this.iParallelMax := foParseSize(oUi.edScanParallel.Value).iBytes   ; -1 = no limit
        this.lSmallFirst := oUi.ddlScanOrder.Value = 1, this.lStopped := false
    }

    ; Files over the "up to" size run alone: they wait for the running tasks, and nothing starts beside them.
    flAlone(poTask) => this.iLimit = 1 || (this.iParallelMax >= 0 && poTask.iBytes > this.iParallelMax)

    fAdd(poTask) {
        poTask.oRow.iTasks++, poTask.aSharers := [], poTask.lStarted := false
        if (poTask.sKind = "hash" && poTask.oStamp.lById)
            oApp.oReads[poTask.oStamp.sKey] := {oTask: poTask}
        iPos := this.aQueue.Length + 1   ; the rows already come in the chosen order; the volumes of a set may not
        while (this.lSmallFirst && iPos > 1 && this.aQueue[iPos - 1].iBytes > poTask.iBytes)
            iPos--
        this.aQueue.InsertAt(iPos, poTask)
    }

    ; Another name (hard link) of a file that this scan or check read, reads or is going to read: its entries take the
    ; result of that reading, also a different hash. Returns false when there is none that serves: the file must be read.
    ;   poStamp - CHashCache.foStamp of the file; the others as in the task.
    flShareRead(poRow, psPath, paKeys, paSums, piBytes, poStamp) {
        if (!poStamp.lById || !(oRead := oApp.oReads.Get(poStamp.sKey, "")))
            return false
        if oRead.HasOwnProp("oHashes") {   ; already read
            if (oRead.sStamp != poStamp.sStamp)
                return false
            for sKey in paKeys
                if !oRead.oHashes.Has(sKey)
                    return false
            for oSum in paSums
                oSum.sCheck := oRead.oHashes[oSum.sAlgorithm] = oSum.sHash ? "ok" : "bad"
        } else {
            oTask := oRead.oTask, oHave := Map(), aNew := []
            for sKey in oTask.aKeys
                oHave[sKey] := true
            for sKey in paKeys
                if !oHave.Has(sKey)
                    aNew.Push(sKey)
            if (oTask.lStarted && (aNew.Length || oTask.oStamp.sStamp != poStamp.sStamp))
                return false
            oTask.aKeys.Push(aNew*)
            oTask.aSharers.Push({oRow: poRow, sPath: psPath, aKeys: paKeys, aSums: paSums, iBytes: piBytes}), poRow.iTasks++
        }
        this.iShared++, this.iSharedBytes += piBytes
        return true
    }

    ; Keeps the hashes of a task that was just read, for later scans (CHashCache) and for the other hard links of the file.
    ;   poAfter - foStampOf after the reading; paDigests - hashes, in the order of aKeys.
    fNoteRead(poTask, poAfter, paDigests) {
        CHashCache.fRemember(poTask.oStamp, poAfter.sStamp, poTask.iStarted, poTask.aKeys, paDigests)
        if (!poAfter.lById || poAfter.iLinks < 2 || poAfter.sStamp != poTask.oStamp.sStamp)
            return
        oHashes := Map()
        for iPos, sKey in poTask.aKeys
            if (paDigests[iPos] != "")
                oHashes[sKey] := paDigests[iPos]
        oApp.oReads[poAfter.sKey] := {sStamp: poAfter.sStamp, oHashes: oHashes}
    }

    ; The task is over: nobody else can wait for it.
    static fForgetRead(poTask) {
        if (poTask.sKind = "hash" && (oRead := oApp.oReads.Get(poTask.oStamp.sKey, "")) && oRead.HasOwnProp("oTask") && oRead.oTask = poTask)
            oApp.oReads.Delete(poTask.oStamp.sKey)
    }

    ; Rows that wait for a task: its own and the ones of the other hard links.
    static faTaskRows(poTask) {
        aRows := [poTask.oRow]
        for oSharer in poTask.aSharers
            aRows.Push(oSharer.oRow)
        return aRows
    }

    ; Collects the finished tasks, starts others while there is room, shows the progress. Never waits.
    fPump() {
        iPos := this.aActive.Length
        while (iPos > 0) {
            oTask := this.aActive[iPos]
            if (DllCall("WaitForSingleObject", "Ptr", CScanPool.fhWait(oTask), "UInt", 0, "UInt") != 0x102) {
                this.aActive.RemoveAt(iPos)
                this.fEnd(oTask)
            }
            iPos--
        }
        while (this.aActive.Length < this.iLimit && !oApp.lCancel && (iNext := this.fiNext())) {
            oTask := this.aQueue.RemoveAt(iNext)
            if !this.iFirstTick
                this.iFirstTick := A_TickCount
            if (oTask.sKind = "hash" ? this.flStartHash(oTask) : this.flStartTest(oTask)) {
                this.aActive.Push(oTask)
                if (oTask.iBytes >= 8 * 1024 * 1024)   ; the others end before anyone reads it
                    for oRow in CScanPool.faTaskRows(oTask)
                        oRow.sJob := ["stChecking"], fUpdateGridRow(oRow)
            } else
                this.fTaskDone(oTask)
        }
        this.fShow()
    }

    ; Waits for every task. Cancel leaves the loop (fStop ends the tasks).
    fDrain() {
        while (this.aQueue.Length || this.aActive.Length) {
            if oApp.lCancel
                return
            this.fPump()
            iCount := Min(this.aActive.Length, 63)
            if iCount {
                oHandles := Buffer(8 * iCount)
                Loop iCount
                    NumPut("Ptr", CScanPool.fhWait(this.aActive[A_Index]), oHandles, 8 * (A_Index - 1))
                ; back as soon as a task ends or the window gets a message (QS_ALLINPUT)
                DllCall("MsgWaitForMultipleObjects", "UInt", iCount, "Ptr", oHandles, "Int", false, "UInt", 100, "UInt", 0x4FF, "UInt")
            }
            Sleep(-1)
        }
    }

    ; Ends the pool: running tasks are stopped and rows left without result lose their "waiting" status.
    fStop() {
        if this.lStopped
            return
        this.lStopped := true, this.iLastTick := A_TickCount
        for oTask in this.aActive
            if (oTask.sKind = "hash")
                NumPut("Int64", 1, oTask.oContext, 48)
        oRows := Map()
        for oTask in this.aActive {
            for oRow in CScanPool.faTaskRows(oTask)
                oRows[oRow.iIndex] := oRow
            if (oTask.sKind = "test") {
                fKillProcess(oTask.oProcess)
                CScanPool.fDeleteLogs(oTask)
            } else if (DllCall("WaitForSingleObject", "Ptr", oTask.hThread, "UInt", 5000, "UInt") = 0x102) {
                ; stuck in a read (lost network drive?): it still uses its memory, which must not be freed
                static aStuck := []
                aStuck.Push(oTask)
                fDebug("  hash thread still reading, left alone: " oTask.sPath)
            } else
                this.fFreeHash(oTask)
        }
        for oTask in this.aQueue
            for oRow in CScanPool.faTaskRows(oTask)
                oRows[oRow.iIndex] := oRow
        this.aActive := [], this.aQueue := [], this.aBuffers := []
        for iIndex, oRow in oRows {
            oRow.sJob := "", oRow.iTasks := 0
            try fUpdateGridRow(oRow)
        }
    }

    ; Queue position of the next task that may start (0 = none now). A test that runs beside others needs free
    ; memory for its dictionary; hashes can pass ahead of it.
    fiNext() {
        iReserved := 0
        if (this.aActive.Length && this.flAlone(this.aActive[1]))
            return 0
        for oTask in this.aActive
            if (oTask.sKind = "test")
                iReserved += oTask.iMemory
        for iPos, oTask in this.aQueue {
            if this.flAlone(oTask)   ; nothing passes ahead of it, so the running tasks end and it gets its turn
                return this.aActive.Length ? 0 : iPos
            if (oTask.sKind = "hash")
                return iPos
            oTask.iMemory := Max(oTask.oRow.iDict, 64 * 1024 ** 2) + 32 * 1024 ** 2
            if (!iReserved || fiAvailableMemory() - iReserved > oTask.iMemory)
                return iPos
        }
        return 0
    }

    static fhWait(poTask) => poTask.sKind = "hash" ? poTask.hThread : poTask.oProcess.hProcess

    ; Opens the file and starts its hash thread. False: the task is already over (its sums have their result).
    flStartHash(poTask) {
        poTask.lStarted := true, poTask.hFile := -1, poTask.hThread := 0, poTask.aHashers := [], poTask.oBuffer := ""
        lReady := !flSkipOnline(foQueryFile(poTask.sPath).iAttr, poTask.sPath)
        if lReady
            poTask.hFile := fhOpenForRead(fsLongPath(poTask.sPath)), lReady := poTask.hFile != -1
        iNow := 0
        if lReady
            this.fRestamp(poTask), DllCall("GetSystemTimeAsFileTime", "Int64*", &iNow), poTask.iStarted := iNow
        for sKey in poTask.aKeys
            if (lReady && (oHasher := foHasherStart(oAlgorithms[sKey])))
                poTask.aHashers.Push(oHasher)
            else
                lReady := false
        if !lReady {
            this.fApplyDigests(poTask, "")
            this.fFreeHash(poTask)
            return false
        }
        if (hCode := CScanPool.fhThreadCode()) {
            static hKernel := DllCall("GetModuleHandleW", "Str", "kernel32", "Ptr")
            static pReadFile := DllCall("GetProcAddress", "Ptr", hKernel, "AStr", "ReadFile", "Ptr")
            static pLastError := DllCall("GetProcAddress", "Ptr", hKernel, "AStr", "GetLastError", "Ptr")
            static pHashData := DllCall("GetProcAddress", "Ptr", DllCall("LoadLibraryW", "Str", "bcrypt", "Ptr"), "AStr", "BCryptHashData", "Ptr")
            static pCrc := DllCall("GetProcAddress", "Ptr", DllCall("GetModuleHandleW", "Str", "ntdll", "Ptr"), "AStr", "RtlComputeCrc32", "Ptr")
            poTask.oBuffer := this.aBuffers.Length ? this.aBuffers.Pop() : Buffer(CScanPool.iBufferSize)
            oContext := poTask.oContext := Buffer(80 + 40 * poTask.aHashers.Length, 0)   ; CTX of src\hashthread.c
            NumPut("Ptr", poTask.hFile, "Ptr", pReadFile, "Ptr", pLastError, "Ptr", poTask.oBuffer.Ptr, "Int64", poTask.oBuffer.Size, oContext)
            NumPut("Int64", poTask.aHashers.Length, oContext, 72)
            for iPos, oHasher in poTask.aHashers {
                iOffset := 80 + 40 * (iPos - 1)
                if (oHasher.sEngine = "crc32")
                    NumPut("Int64", 0, "Ptr", pCrc, oContext, iOffset)
                else if (oHasher.sEngine = "cng")
                    NumPut("Int64", 1, "Ptr", pHashData, "Ptr", oHasher.hHashObject, oContext, iOffset)
                else
                    NumPut("Int64", 2, "Ptr", fhHashCode(), "Ptr", oHasher.oState.Ptr, "Int64", oHasher.iUpdateOp, oContext, iOffset)
            }
            poTask.hThread := DllCall("CreateThread", "Ptr", 0, "UPtr", 0, "Ptr", hCode, "Ptr", oContext, "UInt", 0, "Ptr", 0, "Ptr")
            if poTask.hThread
                return true
        }
        ; no thread (never seen): hashed here, one file at a time
        fDebug("  hash thread not started: " poTask.sPath)
        this.fFreeHash(poTask)
        sError := ""
        aDigests := faHashFile(poTask.sPath, poTask.aKeys, fsLoc("sbHashing", fsShownPath(poTask.sPath)), &sError)
        if (sError != "canceled")
            this.fApplyDigests(poTask, aDigests), this.iBytesRead += poTask.iBytes
        return false
    }

    ; Stamp of the file as it was opened. When its path now leads to another file, the hard links that waited for it are
    ; read on their own.
    fRestamp(poTask) {
        CScanPool.fForgetRead(poTask)
        sOldKey := poTask.oStamp.sKey, poTask.oStamp := CHashCache.foStampOf(poTask.hFile, poTask.sPath)
        if (poTask.oStamp.sKey != sOldKey) {
            aSharers := poTask.aSharers, poTask.aSharers := []
            for oSharer in aSharers {
                oSharer.oRow.iTasks--, this.iShared--, this.iSharedBytes -= oSharer.iBytes
                this.fAdd({sKind: "hash", oRow: oSharer.oRow, sPath: oSharer.sPath, aKeys: oSharer.aKeys, aSums: oSharer.aSums, iBytes: oSharer.iBytes
                    , oStamp: CHashCache.foStamp(oSharer.sPath)})
            }
        }
        if poTask.oStamp.lById
            oApp.oReads[poTask.oStamp.sKey] := {oTask: poTask}
    }

    ; Starts "7z t" on the archive of the task. False: it could not start.
    flStartTest(poTask) {
        oRow := poTask.oRow
        sBase := A_Temp "\" sAppName "-" DllCall("GetCurrentProcessId") "-test" (++this.iSerial)
        poTask.sLog := sBase ".log", poTask.sProgress := sBase "-progress.log"
        sCommand := fsQuote7z(C7z.sExePath) " -sccUTF-8 -bse1 -bsp2 t" (this.flAlone(poTask) ? "" : " -mmt=1")   ; alone: every processor
        if (oRow.sPassword != "")
            sCommand .= " " fsQuote7z("-p" oRow.sPassword)
        if (oRow.sKind = "sfx")
            sCommand .= " " fsSfxSwitch(oRow)
        sCommand .= " -- " fsQuote7z(fs7zPath(oRow.sPath))
        fDebug("  test: " fsMaskPasswords(sCommand))
        poTask.oProcess := foStartProcess(sCommand, "", poTask.sLog, 0, poTask.sProgress)
        if poTask.oProcess.hProcess
            return true
        oRow.sIntegrity := ["err7z", poTask.oProcess.sError]
        CScanPool.fDeleteLogs(poTask)
        return false
    }

    ; A task ended by itself: its result goes to the row.
    fEnd(poTask) {
        this.iBytesRead += poTask.iBytes
        if (poTask.sKind = "hash") {
            iStatus := NumGet(poTask.oContext, 56, "Int64"), aDigests := ""
            if (iStatus = 1) {
                aDigests := []
                for iPos, oHasher in poTask.aHashers {
                    if (oHasher.sEngine = "crc32")
                        oHasher.iCrc := NumGet(poTask.oContext, 80 + 40 * (iPos - 1) + 32, "UInt")
                    aDigests.Push(fsHasherFinish(oHasher))
                }
                this.fNoteRead(poTask, CHashCache.foStampOf(poTask.hFile, poTask.sPath), aDigests)
            } else
                fDebug("  not hashed (status " iStatus ", error " NumGet(poTask.oContext, 64, "Int64") "): " poTask.sPath)
            this.fFreeHash(poTask)
            this.fApplyDigests(poTask, aDigests)
        } else {
            iExit := fiProcessExit(poTask.oProcess), sOutput := ""
            try sOutput := FileRead(fsLongPath(poTask.sLog), "UTF-8")
            CScanPool.fDeleteLogs(poTask)
            fDebug("  test exit " iExit ": " poTask.sPath)
            poTask.oRow.sIntegrity := iExit = 0 ? "intOk" : ["intBad", CScanPool.fiErrorCount(sOutput)]
        }
        this.fTaskDone(poTask)
    }

    ; Items with errors in the output of "7z t": its own count ("Sub items Errors: 3"), at least 1.
    static fiErrorCount(psOutput) {
        if (iPos := InStr(psOutput, "Sub items Errors: ")) {
            sCount := Trim(StrSplit(SubStr(psOutput, iPos + 18, 20), "`n", "`r")[1])
            if (IsInteger(sCount) && sCount > 0)
                return Integer(sCount)
        }
        return 1
    }

    ; Results of a file in the entries that list it, the ones of its other hard links too ("" = it could not be hashed).
    fApplyDigests(poTask, paDigests) {
        aSums := poTask.aSums.Clone()
        for oSharer in poTask.aSharers
            aSums.Push(oSharer.aSums*)
        for oSum in aSums {
            oSum.sCheck := "err"
            if IsObject(paDigests)
                for iPos, sKey in poTask.aKeys
                    if (sKey = oSum.sAlgorithm && paDigests[iPos] != "")
                        oSum.sCheck := paDigests[iPos] = oSum.sHash ? "ok" : "bad"
        }
    }

    ; Frees what a hash task holds (its thread must be over).
    fFreeHash(poTask) {
        for oHasher in poTask.aHashers
            fHasherFree(oHasher)
        if (poTask.hFile != -1)
            DllCall("CloseHandle", "Ptr", poTask.hFile), poTask.hFile := -1
        if poTask.hThread
            DllCall("CloseHandle", "Ptr", poTask.hThread), poTask.hThread := 0
        if IsObject(poTask.oBuffer)
            this.aBuffers.Push(poTask.oBuffer), poTask.oBuffer := ""
    }

    static fDeleteLogs(poTask) {
        for sPath in [poTask.sLog, poTask.sProgress]
            DllCall("DeleteFileW", "Str", fsLongPath(sPath))
    }

    ; Counts a task as done, in every row that waits for it.
    fTaskDone(poTask) {
        CScanPool.fForgetRead(poTask)
        this.fRowTaskDone(poTask.oRow, poTask.iBytes)
        for oSharer in poTask.aSharers
            this.fRowTaskDone(oSharer.oRow, oSharer.iBytes)
    }

    ; One task less for a row; with the last one, the row is finished.
    fRowTaskDone(poRow, piBytes) {
        this.fCredit(poRow, piBytes)
        if --poRow.iTasks
            return
        poRow.sJob := ""
        if !this.lOnlyCheck
            fFinishRowContent(poRow, oUi.chkVerifyExternal.Value)
        this.fRowDone(poRow)
        fUpdateGridRow(poRow)
    }

    fCredit(poRow, piBytes) {
        iCredit := Min(piBytes, poRow.iPlan - poRow.iCredited)
        poRow.iCredited += iCredit, this.iDone += iCredit
    }

    ; Nothing else to read for a row.
    fRowDone(poRow) {
        this.fCredit(poRow, poRow.iPlan), this.iRowsDone++
    }

    ; Taskbar and status bar, at most five times a second.
    fShow() {
        if (A_TickCount - this.iProgressTick < 200)
            return
        this.iProgressTick := A_TickCount
        iDone := this.iDone, iRead := this.iBytesRead
        for oTask in this.aActive {
            iBytes := oTask.sKind = "hash" ? NumGet(oTask.oContext, 40, "Int64") : oTask.iBytes * foJobProgress(oTask).iPercent // 100
            iRead += iBytes, iDone += Min(iBytes, oTask.oRow.iPlan - oTask.oRow.iCredited)
        }
        CTaskbarProgress.fSet(oMainWin.Hwnd, iDone, this.iPlanned)
        if this.aActive.Length
            fShowProgress(fsLoc("sbChecking", this.iRowsDone, this.iRows, this.aActive.Length, Min(100, iDone * 100 // this.iPlanned)
                , fsFormatBytes(iRead * 1000 // Max(1, A_TickCount - this.iFirstTick))))
    }

    ; Address of the hash thread's code in executable memory (0 when that fails). SHA-256 of the binary:
    ; 9d4a398083dd5edf293c2c9cdfedc7f1e5ecf6c20ede9232033f99e6a77cbac9.
    static fhThreadCode() {
        static hCode := -1
        if (hCode != -1)
            return hCode
        sBase64 := "VVdIic9WU0iD7EhIi0Ewx0QkPAAAAABIjWwkPEiFwA+F0wAAAEiLVxhIiw9JielIx0QkIAAAAABEi0cg/1cIhcAPhMQAAABEi0QkPEWFwA+E0gAAADH2SIN/"
        . "SABIjV9QdSXrdA8fQACLSyBB/9KJwEiJQyBEi0QkPEiDxgFIg8MoSDt3SHNRSIsDTItTCEiLVxhIhcB00UiLSxBIg/gBdBdFicFJidBIicqLSxhB/9LrwmYP"
        . "H0QAAEUxyUH/0oXAdLJIx0c4AwAAAEiDxEgxwFteX13DDx8ASItHKMdEJDwAAAAASQHATIlHKEiLRzBIhcAPhC3///9Ix0c4BAAAAEiDxEgxwFteX13D/1cQ"
        . "icBIiUdAMcBIx0c4AgAAAEiDxEhbXl9dw0jHRzgBAAAASIPESDHAW15fXcOQkJCQkJA="
        hCode := 0, iByteCount := 0
        if !DllCall("crypt32\CryptStringToBinaryW", "Str", sBase64, "UInt", 0, "UInt", 1, "Ptr", 0, "UInt*", &iByteCount, "Ptr", 0, "Ptr", 0)
            return 0
        hMemory := DllCall("VirtualAlloc", "Ptr", 0, "UPtr", iByteCount, "UInt", 0x3000, "UInt", 0x04, "Ptr")
        iOldProtection := 0
        if (!hMemory || !DllCall("crypt32\CryptStringToBinaryW", "Str", sBase64, "UInt", 0, "UInt", 1, "Ptr", hMemory, "UInt*", &iByteCount, "Ptr", 0, "Ptr", 0)
            || !DllCall("VirtualProtect", "Ptr", hMemory, "UPtr", iByteCount, "UInt", 0x20, "UInt*", &iOldProtection))
            return 0
        DllCall("FlushInstructionCache", "Ptr", DllCall("GetCurrentProcess", "Ptr"), "Ptr", hMemory, "UPtr", iByteCount)
        return hCode := hMemory
    }
}

; =============================================================================
;  CHashCache — hashes of files read since the program was opened, so that a scan does not read them again
; =============================================================================
; In memory only (Rafael, 2026-12-30): a program just opened reads everything. The folders of the scan do not matter:
; what is known of a file holds while the file is the same.
; A file is known by its volume serial number and File ID (Rafael, 2026-12-31), which all its hard links share. Only
; NTFS keeps that number for good; elsewhere (FAT, exFAT, ReFS, Google Drive) the path takes its place.
; The stamp is what tells that a file did not change: volume serial number, size, modified date and "change time", all
; exact. Windows sets the change time at every write or change of dates, and programs do not put it back as they do
; with the modified date (FAT and exFAT have none). Any failure here only means that the file is read again.
class CHashCache {
    static oFiles := CHashCache.foNoCase()   ; File ID (as sId of foLinkInfo) or full path -> {sStamp, oHashes: Map(algorithm -> lowercase hex)}

    static foNoCase() {
        oMap := Map(), oMap.CaseSense := false
        return oMap
    }

    ; What identifies an open file: {sKey (File ID or path), lById, sStamp ("" when it cannot be known), iNewest (its
    ; newest date, FILETIME), iLinks (hard links)}.
    static foStampOf(phFile, psPath) {
        static oInfo := Buffer(52), oBasic := Buffer(40)
        oStamp := {sKey: psPath, lById: false, sStamp: "", iNewest: 0, iLinks: 1}
        if (!DllCall("GetFileInformationByHandle", "Ptr", phFile, "Ptr", oInfo)
            || !DllCall("GetFileInformationByHandleEx", "Ptr", phFile, "Int", 0, "Ptr", oBasic, "UInt", 40))
            return oStamp
        iSerial := NumGet(oInfo, 28, "UInt"), iHigh := NumGet(oInfo, 44, "UInt"), iLow := NumGet(oInfo, 48, "UInt")
        iModified := NumGet(oBasic, 16, "Int64"), iChanged := NumGet(oBasic, 24, "Int64")
        oStamp.iNewest := Max(iModified, iChanged), oStamp.iLinks := NumGet(oInfo, 40, "UInt")
        oStamp.sStamp := iSerial "|" ((NumGet(oInfo, 32, "UInt") << 32) | NumGet(oInfo, 36, "UInt")) "|" iModified "|" iChanged
        if ((iHigh || iLow) && this.flLastingIds(phFile, iSerial))
            oStamp.lById := true, oStamp.sKey := Format("{:08X}-{:08X}{:08X}", iSerial, iHigh, iLow)
        return oStamp
    }

    ; Tells whether the File IDs of a volume identify a file for good (NTFS). Asked once for each volume.
    static flLastingIds(phFile, piSerial) {
        static oVolumes := Map()
        if !oVolumes.Has(piSerial) {
            oName := Buffer(2 * 261, 0)
            oVolumes[piSerial] := DllCall("GetVolumeInformationByHandleW", "Ptr", phFile, "Ptr", 0, "UInt", 0, "Ptr", 0, "Ptr", 0, "Ptr", 0, "Ptr", oName, "UInt", 261)
                && StrGet(oName) = "NTFS"
        }
        return oVolumes[piSerial]
    }

    ; foStampOf of a file (links followed), opened for its properties only: nothing is read or downloaded.
    static foStamp(psPath) {
        hFile := DllCall("CreateFileW", "Str", fsLongPath(psPath), "UInt", 0x80, "UInt", 7, "Ptr", 0, "UInt", 3, "UInt", 0x02000000, "Ptr", 0, "Ptr")
        if (hFile = -1)
            return {sKey: psPath, lById: false, sStamp: "", iNewest: 0, iLinks: 1}
        oStamp := this.foStampOf(hFile, psPath)
        DllCall("CloseHandle", "Ptr", hFile)
        return oStamp
    }

    ; Tells whether the known hashes of a file answer all its checksum entries, and all of them match. A difference is
    ; never taken from here: the file is read again.
    ;   poStamp - foStamp of the file now; paSums - its entries.
    static flAllMatch(poStamp, paSums) => poStamp.sStamp != "" && (oKnown := this.oFiles.Get(poStamp.sKey, ""))
        && oKnown.sStamp = poStamp.sStamp && this.flSameHashes(oKnown, paSums)

    ; The same without looking whether the file changed since (an estimate).
    static flAllKnown(psFileId, psPath, paSums) => (oKnown := this.oFiles.Get(psFileId, "") || this.oFiles.Get(psPath, "")) && this.flSameHashes(oKnown, paSums)

    static flSameHashes(poKnown, paSums) {
        for oSum in paSums
            if (poKnown.oHashes.Get(oSum.sAlgorithm, "") != oSum.sHash)
                return false
        return paSums.Length > 0
    }

    ; Notes the hashes of a file that was just read whole.
    ;   poStamp - foStampOf when it was opened; psStampAfter - its stamp after the reading: another one means that it
    ;   changed meanwhile; piStarted - FILETIME of the opening. A file changed in the last 3 seconds before it is not
    ;   noted: one more change could leave the same date (FAT counts the seconds two by two).
    static fRemember(poStamp, psStampAfter, piStarted, paKeys, paHashes) {
        oKnown := this.oFiles.Get(poStamp.sKey, "")
        lSame := oKnown && oKnown.sStamp = poStamp.sStamp
        for iPos, sKey in paKeys   ; same dates, other content: nothing known before holds
            lSame := lSame && oKnown.oHashes.Get(sKey, paHashes[iPos]) = paHashes[iPos]
        if (oKnown && !lSame)
            this.oFiles.Delete(poStamp.sKey)
        if (poStamp.sStamp = "" || poStamp.sStamp != psStampAfter || Abs(piStarted - poStamp.iNewest) < 30000000)
            return
        if !lSame
            this.oFiles[poStamp.sKey] := oKnown := {sStamp: poStamp.sStamp, oHashes: Map()}
        for iPos, sKey in paKeys
            if (paHashes[iPos] != "")
                oKnown.oHashes[sKey] := paHashes[iPos]
    }
}

; ----------------------------------------------------------------------------- scan jobs and drive type
; Files read at the same time by the scan. "Auto": 4 on an SSD (never more than the processors), 1 on anything
; else, because a hard disk gets slower when it jumps between files.
;   psRoot - scanned folder.
fiScanJobs(psRoot) => oUi.ddlScanJobs.Value > 1 ? Integer(oUi.ddlScanJobs.Text) : fiAutoJobs(foDisk(psRoot))

fiAutoJobs(poDisk) => poDisk.sKind = "diskSsd" ? Max(1, Min(4, Integer(EnvGet("NUMBER_OF_PROCESSORS") || 1))) : 1

; Drives of the folders of the field, each one once: [{oDisk: foDisk object, sRoot: folder on it}].
faFolderDisks() {
    aDisks := [], oSeen := Map(), sError := ""
    for sFolder in faFolders()
        if ((sRoot := fsNormalizeRoot(sFolder, &sError)) != "" && !oSeen.Has(ObjPtr(oDisk := foDisk(sRoot))))
            oSeen[ObjPtr(oDisk)] := true, aDisks.Push({oDisk: oDisk, sRoot: sRoot})
    return aDisks
}

; Reading of a drive as text ("0,10 ms · 3.200 MiB/s"), "" without one.
fsDiskSpeed(poDisk) {
    aParts := [], iUnit := oApp.sUnitStyle = "si" ? 1000 : 1024
    if (poDisk.fAccess >= 0)
        aParts.Push(fsFormatNumber(poDisk.fAccess, poDisk.fAccess < 1 ? 2 : 1) " ms")
    if poDisk.iSpeed
        aParts.Push(fsFormatNumber(Round(poDisk.iSpeed / iUnit ** 2)) (iUnit = 1000 ? " MB/s" : " MiB/s"))
    return fsJoinArray(aParts, " · ")
}

; Text at the end of the "Jobs" line: what the drive of the folder looks like. The first item of the list tells
; what "Auto" means there. Under it, the access time and the sequential speed of a short read test (CDiskTest),
; done once per drive and kept in the INI. With folders on several drives: the first one (while busy, the one of the
; folder being processed) and "+N"; the tooltip has them all. When Windows does not tell the kind, the test guesses it ("SSD?").
fShowDisk() {
    static sShown := "Auto"
    sText := "", sSpeed := "", sAuto := "Auto", oDisk := "", lTestable := false
    aDisks := faFolderDisks()
    if aDisks.Length {
        oDisk := aDisks[1].oDisk, iLow := 999, iHigh := 0
        if (oApp.lBusy && oApp.sStageRoot != "")
            oDisk := foDisk(oApp.sStageRoot)
        for oEntry in aDisks {
            if (!oEntry.oDisk.lTested && flDiskTestable(oEntry.oDisk) && !oApp.lBusy && !IsObject(CDiskTest.oDisk))
                CDiskTest.fStart(oEntry.sRoot, oEntry.oDisk)   ; one drive at a time; the end of a test calls this function again
            lTestable := lTestable || flDiskTestable(oEntry.oDisk)
            iLow := Min(iLow, fiAutoJobs(oEntry.oDisk)), iHigh := Max(iHigh, fiAutoJobs(oEntry.oDisk))
        }
        sText := fsLoc(oDisk.sKind) (oDisk.lGuess ? "?" : "") (aDisks.Length > 1 ? " +" aDisks.Length - 1 : "")
        sSpeed := CDiskTest.oDisk = oDisk ? fsLoc("diskTesting") : fsDiskSpeed(oDisk)
        sAuto := "Auto: " (iLow = iHigh ? iLow : iLow "–" iHigh)
    }
    ; dark green: measured now; brownish red: remembered from the INI; gray: no reading
    ; (the kind of the drive has the colour of the reading, or the normal one without a reading)
    static sColorShown := ""
    sColor := sSpeed = "" || CDiskTest.oDisk = oDisk || oDisk.sWhen = "" ? "Gray" : oDisk.lSaved ? "9A3412" : "2E7D32"
    if (oUi.lblDisk.Text != sText || sColor != sColorShown) {
        oUi.lblDisk.SetFont("c" (sColor = "Gray" ? "Default" : sColor))
        oUi.lblDisk.Text := sText
        fPlaceDiskButton()
    }
    if (oUi.lblDiskSpeed.Text != sSpeed || sColor != sColorShown) {
        oUi.lblDiskSpeed.SetFont("c" sColor), oUi.btnDiskTest.SetFont("c" sColor)
        oUi.btnDiskTest.Text := Chr(sColor = "2E7D32" ? 0x2714 : 0x21BB)   ; check mark = just measured, else the loop arrow
        oUi.lblDiskSpeed.Text := sSpeed, sColorShown := sColor
    }
    oUi.btnDiskTest.Enabled := !oApp.lBusy && lTestable
    if (sAuto != sShown) {
        sShown := sAuto, iSelected := oUi.ddlScanJobs.Value
        aScanJobs[1] := sAuto
        oUi.ddlScanJobs.Delete(), oUi.ddlScanJobs.Add(aScanJobs), oUi.ddlScanJobs.Value := iSelected
    }
}

; Puts the button that tests the drive again right after the kind of the drive, whose text control gets the width
; of its text (it must not cover the button).
fPlaceDiskButton() {
    oUi.lblDisk.GetPos(&iX)
    iWidth := Min(78, Ceil(fiTextPixels(oUi.lblDisk, oUi.lblDisk.Text) / CUiScale.nFactor))
    oUi.lblDisk.Move(, , iWidth)
    oUi.btnDiskTest.Move(iX + iWidth + 6)
    oUi.btnDiskTest.Redraw()
}

; Button beside the kind of the drive: tests the drives of the folders again; the new readings replace the ones in the INI.
fRetestDisk(*) {
    if oApp.lBusy
        return
    for oEntry in faFolderDisks()
        oEntry.oDisk.lTested := false
    fShowDisk()
}

; Tooltip of the disk reading: when it was measured ("" = no reading); with several drives, the readings of all.
fsDiskTip() {
    aDisks := faFolderDisks(), sTip := ""
    for oEntry in aDisks {
        oDisk := oEntry.oDisk
        sWhen := oDisk.sWhen = "" || CDiskTest.oDisk = oDisk ? "" : fsLoc(oDisk.lSaved ? "tipDiskSaved" : "tipDiskNow", oDisk.sWhen)
        if (aDisks.Length = 1)
            return sWhen
        sTip .= (A_Index > 1 ? "`n" : "") StrUpper(RTrim(oDisk.sVolume, "\")) " " fsLoc(oDisk.sKind) (oDisk.lGuess ? "?" : "") " " fsDiskSpeed(oDisk)
            . (oDisk.sWhen = "" ? "" : " (" oDisk.sWhen ")")
    }
    return sTip
}

; The drive that holds a folder: {sKind: "diskSsd", "diskHdd", "diskNet", "diskCloud" or "diskUnknown" (oStrings keys), iSpeed:
; bytes per second and fAccess: ms per scattered read, both of the read test (0 and -1 = none), lGuess: kind told by
; the test, sWhen: date of the test, lSaved: read from the INI, sKey: name in the INI,
; lTested, sVolume: root of the volume}. Links are followed. One object per volume.
;   psFolder - existing folder, full path.
foDisk(psFolder) {
    static sLastFolder := "", oLast := "", oVolumes := Map()
    if (psFolder = sLastFolder)
        return oLast
    sReal := foLinkTarget(psFolder).sRealPath
    if (sReal = "")
        sReal := psFolder
    sVolume := StrLower(fsVolumePath(sReal))
    if !oVolumes.Has(sVolume) {
        oDisk := oVolumes[sVolume] := {sKind: fsDiskKind(sVolume), iSpeed: 0, fAccess: -1, lGuess: false, sWhen: "", lSaved: false
            , sKey: "", lTested: false, sVolume: sVolume}
        if flDiskTestable(oDisk)
            oDisk.sKey := fsDiskKey(sVolume), fLoadDiskReading(oDisk)
    }
    sLastFolder := psFolder
    return oLast := oVolumes[sVolume]
}

; The read test makes no sense on a network drive, and on Google Drive it would download the files it reads.
flDiskTestable(poDisk) => poDisk.sKind != "diskNet" && poDisk.sKind != "diskCloud"

; Identity of a drive in the INI: volume GUID, serial number and size of the disk (a drive letter can change hands).
fsDiskKey(psVolume) {
    sDevice := fsVolumeDevice(psVolume), sSerial := "", iBytes := 0
    hDevice := DllCall("CreateFileW", "Str", sDevice, "UInt", 0, "UInt", 3, "Ptr", 0, "UInt", 3, "UInt", 0, "Ptr", 0, "Ptr")
    if (hDevice != -1) {
        if ((oInfo := foDeviceProperty(hDevice, 0, 32)) && (iOffset := NumGet(oInfo, 24, "UInt")) && iOffset < oInfo.Size)
            sSerial := Trim(StrGet(oInfo.Ptr + iOffset, oInfo.Size - iOffset, "CP0"))
        oGeometry := Buffer(256, 0), iReturned := 0   ; IOCTL_DISK_GET_DRIVE_GEOMETRY_EX: DiskSize
        if DllCall("DeviceIoControl", "Ptr", hDevice, "UInt", 0x700A0, "Ptr", 0, "UInt", 0, "Ptr", oGeometry, "UInt", 256, "UInt*", &iReturned, "Ptr", 0)
            iBytes := NumGet(oGeometry, 24, "Int64")
        DllCall("CloseHandle", "Ptr", hDevice)
    }
    return StrReplace(StrReplace(sDevice "|" sSerial "|" iBytes, "=", "_"), "`n", "_")
}

; Reading of a drive kept in the INI, section DriveSpeed: <drive> = access ms;bytes per second;kind guessed;date.
fLoadDiskReading(poDisk) {
    aParts := StrSplit(IniRead(sIniPath, "DriveSpeed", poDisk.sKey, ""), ";")
    if (aParts.Length != 4 || !IsNumber(aParts[1]) || !IsInteger(aParts[2]))
        return
    poDisk.fAccess := Number(aParts[1]), poDisk.iSpeed := Integer(aParts[2]), poDisk.sWhen := aParts[4]
    poDisk.lSaved := true, poDisk.lTested := true
    if (poDisk.sKind = "diskUnknown" && (aParts[3] = "diskSsd" || aParts[3] = "diskHdd"))
        poDisk.sKind := aParts[3], poDisk.lGuess := true
}

fSaveDiskReading(poDisk) {
    try IniWrite(Format("{:.3f}", poDisk.fAccess) ";" poDisk.iSpeed ";" (poDisk.lGuess ? poDisk.sKind : "") ";" poDisk.sWhen, sIniPath, "DriveSpeed", poDisk.sKey)
}

; Name that opens a volume as a device: \\?\Volume{GUID} (also for a drive mounted in a folder), else \\.\X:.
fsVolumeDevice(psVolume) {
    oName := Buffer(128, 0)
    return DllCall("GetVolumeNameForVolumeMountPointW", "Str", psVolume, "Ptr", oName, "UInt", 64)
        ? RTrim(StrGet(oName), "\") : "\\.\" SubStr(psVolume, 1, 2)
}

; Kind of drive of a volume. Asks Windows whether the drive has a seek penalty (no administrator rights needed);
; some USB cases do not answer, then the bus (NVMe, SD, MMC, UFS), TRIM and at last WMI (MSFT_PhysicalDisk) tell.
;   psVolume - volume root with a trailing backslash.
fsDiskKind(psVolume) {
    if (SubStr(psVolume, 1, 2) = "\\" || DllCall("GetDriveTypeW", "Str", psVolume, "UInt") = 4)   ; DRIVE_REMOTE
        return "diskNet"
    if flOnGoogleDrive(RTrim(psVolume, "\"))
        return "diskCloud"
    hDevice := DllCall("CreateFileW", "Str", fsVolumeDevice(psVolume), "UInt", 0, "UInt", 3, "Ptr", 0, "UInt", 3, "UInt", 0, "Ptr", 0, "Ptr")
    if (hDevice = -1)
        return "diskUnknown"
    try {
        if (oSeek := foDeviceProperty(hDevice, 7, 9))      ; StorageDeviceSeekPenaltyProperty
            return NumGet(oSeek, 8, "UChar") ? "diskHdd" : "diskSsd"
        if (oBus := foDeviceProperty(hDevice, 0, 32)) {    ; StorageDeviceProperty: BusType
            iBus := NumGet(oBus, 28, "UInt")
            if (iBus = 12 || iBus = 13 || iBus = 17 || iBus = 19)   ; SD, MMC, NVMe, UFS
                return "diskSsd"
        }
        if ((oTrim := foDeviceProperty(hDevice, 8, 9)) && NumGet(oTrim, 8, "UChar"))   ; StorageDeviceTrimProperty
            return "diskSsd"
        oNumber := Buffer(12, 0), iReturned := 0
        if DllCall("DeviceIoControl", "Ptr", hDevice, "UInt", 0x2D1080, "Ptr", 0, "UInt", 0   ; IOCTL_STORAGE_GET_DEVICE_NUMBER
            , "Ptr", oNumber, "UInt", 12, "UInt*", &iReturned, "Ptr", 0)
            try {
                oWmi := ComObjGet("winmgmts:\\.\root\Microsoft\Windows\Storage")
                for oItem in oWmi.ExecQuery("SELECT MediaType FROM MSFT_PhysicalDisk WHERE DeviceId='" NumGet(oNumber, 4, "UInt") "'")
                    if (oItem.MediaType = 3 || oItem.MediaType = 4)
                        return oItem.MediaType = 4 ? "diskSsd" : "diskHdd"
            }
        return "diskUnknown"
    } finally {
        DllCall("CloseHandle", "Ptr", hDevice)
    }
}

; Reads a storage property of a drive (IOCTL_STORAGE_QUERY_PROPERTY); "" when the drive does not tell.
;   piProperty - STORAGE_PROPERTY_ID; piMinimum - bytes needed in the answer.
foDeviceProperty(phDevice, piProperty, piMinimum) {
    oQuery := Buffer(12, 0), oAnswer := Buffer(1024, 0), iReturned := 0
    NumPut("UInt", piProperty, oQuery)
    lOk := DllCall("DeviceIoControl", "Ptr", phDevice, "UInt", 0x2D1400, "Ptr", oQuery, "UInt", 12
        , "Ptr", oAnswer, "UInt", oAnswer.Size, "UInt*", &iReturned, "Ptr", 0)
    return lOk && iReturned >= piMinimum ? oAnswer : ""
}

; ===========================================================================
;  CDiskTest — short read test of a drive: access time, sequential speed
; ===========================================================================
; As administrator it reads the volume itself; without the rights, existing files of the folder (else of its drive),
; whatever the filters say. The reads go past the Windows cache (FILE_FLAG_NO_BUFFERING): first small
; scattered reads, whose time tells an HD (several ms to move the heads) from an SSD (well under 1 ms), then a
; sequential read for the speed. Runs in small steps on a timer with overlapped reads, so the window stays free
; even while a sleeping disk spins up; 8 s at most. Nothing is written.
class CDiskTest {
    static oDisk := "", iBlock := 1024 * 1024, pBuffer := 0, iRandomReads := 24

    ;   psFolder - folder chosen; poDisk - foDisk object that gets the result.
    static fStart(psFolder, poDisk) {
        if (CDiskTest.oDisk = poDisk)
            return
        CDiskTest.fStop()
        if !CDiskTest.pBuffer   ; page-aligned, as unbuffered reads need
            CDiskTest.pBuffer := DllCall("VirtualAlloc", "Ptr", 0, "UPtr", CDiskTest.iBlock, "UInt", 0x3000, "UInt", 0x04, "Ptr")
        aFiles := CDiskTest.faVolume(psFolder)
        if !aFiles.Length
            aFiles := CDiskTest.faFiles(psFolder)
        if (!aFiles.Length)
            aFiles := CDiskTest.faFiles(RTrim(fsVolumePath(psFolder), "\"))
        poDisk.lTested := true
        if (!aFiles.Length || !CDiskTest.pBuffer)
            return
        iTotal := 0
        for oFile in aFiles
            iTotal += oFile.iSize
        CDiskTest.oDisk := poDisk, CDiskTest.aFiles := aFiles, CDiskTest.iTotal := iTotal, CDiskTest.iStart := A_TickCount
        CDiskTest.aTimes := [], CDiskTest.iReads := 0, CDiskTest.iFile := 0, CDiskTest.iOffset := 0
        CDiskTest.iSeqBytes := 0, CDiskTest.fSeqMs := 0.0
        CDiskTest.hFile := -1, CDiskTest.lPending := false, CDiskTest.sOpen := ""
        CDiskTest.hEvent := DllCall("CreateEventW", "Ptr", 0, "Int", true, "Int", false, "Ptr", 0, "Ptr")
        CDiskTest.oOverlapped := Buffer(32, 0)
        SetTimer(CDiskTest.foTimer(), 15)
    }

    static foTimer() {
        static oTimer := ObjBindMethod(CDiskTest, "fTick")
        return oTimer
    }

    ; Ends the test (also when a scan starts); a test cut short gives no result and may run again later.
    static fStop(plFinished := false) {
        if !IsObject(CDiskTest.oDisk)
            return
        SetTimer(CDiskTest.foTimer(), 0)
        if CDiskTest.lPending {
            DllCall("CancelIoEx", "Ptr", CDiskTest.hFile, "Ptr", 0)
            if (DllCall("WaitForSingleObject", "Ptr", CDiskTest.hEvent, "UInt", 2000, "UInt") = 0x102) {
                static aStuck := []   ; Windows still writes there: never reused
                aStuck.Push(CDiskTest.oOverlapped), CDiskTest.pBuffer := 0
            }
        }
        if (CDiskTest.hFile != -1)
            DllCall("CloseHandle", "Ptr", CDiskTest.hFile)
        DllCall("CloseHandle", "Ptr", CDiskTest.hEvent)
        oDisk := CDiskTest.oDisk, CDiskTest.oDisk := ""
        if plFinished
            CDiskTest.fConclude(oDisk)
        else
            oDisk.lTested := false
        SetTimer(fShowDisk, -10)
    }

    ; Access time: the middle value of the scattered reads, when they had enough to jump over (32 MiB). It guesses the
    ; kind that Windows did not tell: below 1.5 ms an SSD, above 3 ms an HD (the speed alone cannot: USB limits both).
    static fConclude(poDisk) {
        poDisk.iSpeed := 0, poDisk.fAccess := -1
        if poDisk.lGuess
            poDisk.sKind := "diskUnknown", poDisk.lGuess := false
        if (CDiskTest.fSeqMs > 0)
            poDisk.iSpeed := Round(CDiskTest.iSeqBytes * 1000 / CDiskTest.fSeqMs)
        aTimes := CDiskTest.aTimes
        if (aTimes.Length >= 8 && CDiskTest.iTotal >= 32 * 1024 ** 2) {
            sTimes := ""
            for fTime in aTimes
                sTimes .= Round(fTime * 1000) "`n"
            poDisk.fAccess := StrSplit(Sort(RTrim(sTimes, "`n"), "N"), "`n")[aTimes.Length // 2 + 1] / 1000
            if (poDisk.sKind = "diskUnknown" && (poDisk.fAccess < 1.5 || poDisk.fAccess > 3))
                poDisk.sKind := poDisk.fAccess < 1.5 ? "diskSsd" : "diskHdd", poDisk.lGuess := true
        }
        if (poDisk.iSpeed || poDisk.fAccess >= 0) {
            poDisk.sWhen := FormatTime(, "yyyy-MM-dd HH:mm"), poDisk.lSaved := false
            fSaveDiskReading(poDisk)
        }
        fDebug("DISK TEST " aTimes.Length " scattered reads, middle " poDisk.fAccess " ms | " poDisk.iSpeed " bytes/s | " poDisk.sKind)
    }

    static fTick() {
        iStepEnd := A_TickCount + 60
        while (A_TickCount < iStepEnd) {
            if (!CDiskTest.lPending && !CDiskTest.flNextRead())
                || (A_TickCount - CDiskTest.iStart > 8000) {
                CDiskTest.fStop(true)
                return
            }
            if (DllCall("WaitForSingleObject", "Ptr", CDiskTest.hEvent, "UInt", 60, "UInt") = 0x102)
                return   ; slow (disk waking up?): looked at again in the next step
            CDiskTest.fReadDone()
        }
    }

    ; Starts the next read; false when the test is over.
    static flNextRead() {
        lRandom := CDiskTest.iReads < CDiskTest.iRandomReads
        if lRandom {
            iTarget := Random(0, CDiskTest.iTotal - 1), iPick := 1   ; larger files get more of the reads
            while (iTarget >= CDiskTest.aFiles[iPick].iSize)
                iTarget -= CDiskTest.aFiles[iPick++].iSize
            oFile := CDiskTest.aFiles[iPick]
            iOffset := Min(iTarget, oFile.iSize - 4096) // 4096 * 4096, iBytes := 4096
        } else {
            if (CDiskTest.fSeqMs > 2000 || CDiskTest.iSeqBytes >= 4 * 1024 ** 3)
                return false
            if (!CDiskTest.iFile || CDiskTest.iOffset + CDiskTest.iBlock > CDiskTest.aFiles[CDiskTest.iFile].iSize) {
                if (++CDiskTest.iFile > CDiskTest.aFiles.Length)
                    return false
                CDiskTest.iOffset := 0
            }
            oFile := CDiskTest.aFiles[CDiskTest.iFile], iOffset := CDiskTest.iOffset, iBytes := CDiskTest.iBlock
            CDiskTest.iOffset += iBytes
        }
        CDiskTest.iReads++
        if (CDiskTest.sOpen != oFile.sPath) {
            if (CDiskTest.hFile != -1)
                DllCall("CloseHandle", "Ptr", CDiskTest.hFile)
            ; GENERIC_READ, share all, OPEN_EXISTING, NO_BUFFERING | OVERLAPPED
            CDiskTest.hFile := DllCall("CreateFileW", "Str", oFile.lVolume ? oFile.sPath : fsLongPath(oFile.sPath), "UInt", 0x80000000, "UInt", 7
                , "Ptr", 0, "UInt", 3, "UInt", 0x60000000, "Ptr", 0, "Ptr")
            CDiskTest.sOpen := oFile.sPath
        }
        CDiskTest.lPending := true, CDiskTest.lRandom := lRandom, CDiskTest.lFailed := false
        DllCall("ResetEvent", "Ptr", CDiskTest.hEvent)
        NumPut("Ptr", 0, "Ptr", 0, "Int64", iOffset, "Ptr", CDiskTest.hEvent, CDiskTest.oOverlapped)
        CDiskTest.fBegin := CDiskTest.ffNow()
        if (CDiskTest.hFile = -1 || (!DllCall("ReadFile", "Ptr", CDiskTest.hFile, "Ptr", CDiskTest.pBuffer, "UInt", iBytes, "Ptr", 0
                , "Ptr", CDiskTest.oOverlapped) && A_LastError != 997))   ; ERROR_IO_PENDING
            CDiskTest.lFailed := true, DllCall("SetEvent", "Ptr", CDiskTest.hEvent)
        return true
    }

    static fReadDone() {
        fTime := CDiskTest.ffNow() - CDiskTest.fBegin
        CDiskTest.lPending := false
        iRead := 0
        if (CDiskTest.lFailed || !DllCall("GetOverlappedResult", "Ptr", CDiskTest.hFile, "Ptr", CDiskTest.oOverlapped, "UInt*", &iRead, "Int", false))
            return
        if !CDiskTest.lRandom
            CDiskTest.iSeqBytes += iRead, CDiskTest.fSeqMs += fTime
        else if (CDiskTest.iReads > 3)   ; the first ones may include the wake-up of the disk
            CDiskTest.aTimes.Push(fTime)
    }

    static ffNow() {
        static iFrequency := 0
        iCounter := 0
        if !iFrequency
            DllCall("QueryPerformanceFrequency", "Int64*", &iFrequency)
        DllCall("QueryPerformanceCounter", "Int64*", &iCounter)
        return iCounter * 1000 / iFrequency
    }

    ; The volume of a folder as one "file" to read, from its first byte; empty without administrator rights.
    static faVolume(psFolder) {
        if !A_IsAdmin
            return []
        sReal := foLinkTarget(psFolder).sRealPath
        sDevice := fsVolumeDevice(fsVolumePath(sReal != "" ? sReal : psFolder))
        hVolume := DllCall("CreateFileW", "Str", sDevice, "UInt", 0x80000000, "UInt", 3, "Ptr", 0, "UInt", 3, "UInt", 0, "Ptr", 0, "Ptr")   ; read only
        if (hVolume = -1)
            return []
        iLength := 0, iReturned := 0   ; IOCTL_DISK_GET_LENGTH_INFO
        lOk := DllCall("DeviceIoControl", "Ptr", hVolume, "UInt", 0x7405C, "Ptr", 0, "UInt", 0, "Int64*", &iLength, "UInt", 8, "UInt*", &iReturned, "Ptr", 0)
        DllCall("CloseHandle", "Ptr", hVolume)
        return lOk && iLength >= CDiskTest.iBlock ? [{sPath: sDevice, iSize: iLength, lVolume: true}] : []
    }

    ; Files of 1 MiB or more under a folder, largest first: at most 0.4 s of search or 300 files. Links, online-only,
    ; compressed, encrypted and sparse files are left out.
    static faFiles(psFolder) {
        fForgetDriveFolders()
        if flOnGoogleDrive(psFolder)   ; mounted after the kind of the drive was looked up: reading would download
            return []
        aFolders := [psFolder], aFound := [], iEnd := A_TickCount + 400
        oData := Buffer(592, 0)   ; WIN32_FIND_DATAW
        while (aFolders.Length && aFound.Length < 300 && A_TickCount < iEnd) {
            sFolder := aFolders.RemoveAt(1)
            hFind := DllCall("FindFirstFileExW", "Str", fsLongPath(sFolder) "\*", "Int", 1, "Ptr", oData, "Int", 0, "Ptr", 0, "UInt", 2, "Ptr")
            if (hFind = -1)
                continue
            Loop {
                iAttributes := NumGet(oData, 0, "UInt"), sName := StrGet(oData.Ptr + 44, 260, "UTF-16")
                iSize := (NumGet(oData, 28, "UInt") << 32) | NumGet(oData, 32, "UInt")
                if (sName = "." || sName = ".." || (iAttributes & (0x400 | iOnlineMask)))
                    continue
                if (iAttributes & 0x10)
                    aFolders.Push(sFolder "\" sName)
                else if (iSize >= 1024 * 1024 && !(iAttributes & (0x4 | 0x800 | 0x4000 | 0x200)))   ; not pagefile.sys and the like (locked)
                    aFound.Push({sPath: sFolder "\" sName, iSize: iSize, lVolume: false})
            } until (A_TickCount > iEnd || !DllCall("FindNextFileW", "Ptr", hFind, "Ptr", oData))
            DllCall("FindClose", "Ptr", hFind)
        }
        return faInOrder(aFound, 2)
    }
}

; ----------------------------------------------------------------------------- detailed log
; "Detailed log": every step goes to ArchiveRepacker-debug.log, one FileAppend per line (nothing is lost
; when the script crashes or freezes). Passwords are never written, only their length.
fSetDebug(plOn) {
    oApp.lDebug := !!plOn
    if !oApp.lDebug
        return
    sDll := C7z.sDllPath != "" ? C7z.sDllPath " " fsFileVersion(C7z.sDllPath) : "-"
    sExe := C7z.sExePath != "" ? C7z.sExePath " " fsFileVersion(C7z.sExePath) : "-"
    fDebug("===== " sAppName " " fsScriptVersion() " | AutoHotkey " A_AhkVersion (A_PtrSize = 8 ? " 64-bit" : " 32-bit")
        . " | Windows " A_OSVersion " | admin " A_IsAdmin " | main thread " oApp.iMainThread)
    fDebug("7z.dll " sDll " | 7z.exe " sExe " | engine " oApp.sEngine)
}

; 7-Zip versions in the detailed log (at each scan and repack: the paths may be found after startup).
fDebugVersions() {
    if !oApp.lDebug
        return
    fDebug("7z.dll " (C7z.sDllPath != "" ? C7z.sDllPath " " fsFileVersion(C7z.sDllPath) : "-")
        . " | 7z.exe " (C7z.sExePath != "" ? C7z.sExePath " " fsFileVersion(C7z.sExePath) : "-")
        . " | script " fsScriptVersion())
}

; Detailed log: a step of a long operation ended.
;   psText - step and its figures; piTick - A_TickCount when it started. Returns the A_TickCount of now, for the next one.
fiDebugStep(psText, piTick) {
    fDebug("STEP " psText " | " (A_TickCount - piTick) " ms")
    return A_TickCount
}

fDebug(psText) {
    if !oApp.lDebug
        return
    try FileAppend(FormatTime(, "HH:mm:ss") "." Format("{:03}", A_MSec) " [" DllCall("GetCurrentThreadId") "] " psText "`n", sDebugPath, "UTF-8")
}

; Callback trace: reads/writes are only counted; other calls are logged; any call from another thread
; than the script's is logged (it is unsafe: that is the crash/freeze cause to look for).
fDebugCallback(psMethod, paArgs) {
    iThread := DllCall("GetCurrentThreadId")
    if (iThread != oApp.iMainThread) {
        oApp.iDebugForeign++
        if (oApp.iDebugForeign <= 20)
            fDebug("  !! callback " psMethod " from FOREIGN thread " iThread " (main " oApp.iMainThread ")")
    }
    if (psMethod = "fiRead" || psMethod = "fiWrite" || psMethod = "fiSeek") {
        oApp.iDebugReads++
        return
    }
    sArgs := ""
    if (psMethod = "fiGetStream" || psMethod = "fiSetResult")
        sArgs := " " paArgs[1] (paArgs.Length >= 3 ? " mode " paArgs[3] : "")
    else if (psMethod = "fiVolumeStream") {
        try sArgs := " " StrGet(paArgs[1], "UTF-16")
    } else if (psMethod = "fiVolumeProp")
        sArgs := " prop " paArgs[1]
    fDebug("  callback " psMethod sArgs)
}

; Removes passwords from a 7z.exe command line for the log.
fsMaskPasswords(psCommand) {
    sMasked := ""
    for sPart in StrSplit(psCommand, '" "')
        sMasked .= (A_Index > 1 ? '" "' : "") (SubStr(sPart, 1, 2) = "-p" && sPart != "-p" ? "-p***" : sPart)
    return sMasked
}

fsFileVersion(psPath) {
    try return FileGetVersion(psPath)
    return "?"
}

; Version from this file's header ("Version x.y.z").
fsScriptVersion() => sAppVersion
