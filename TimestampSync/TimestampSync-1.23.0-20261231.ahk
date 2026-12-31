#Requires AutoHotkey v2.0
#SingleInstance Off
#NoTrayIcon   ; no tray icon: the script only works through its main window
; =============================================================================
;  TimestampSync — copies modified/created dates from one folder tree (source)
;  to another tree with an equivalent structure (destination).
;
;  Version 1.23.0 — 2026-12-31
;    1.23.0: with "Group by", the title of each group tells how many files and
;            folders it has and the total size of its files (the size in the
;            source; in the destination for items that are only there).
;            Icon of the file or folder at the left of the path, the one Windows
;            gives to its extension. Only the rows on the screen are drawn and
;            each extension is asked for once, without reading the files.
;            A click on a column title while the rows were being grouped (or
;            while checks were being changed in a long list) could put rows
;            under the wrong group, or change the check of the wrong rows. The
;            list now holds still until these are done.
;            The grid is painted again as a whole as soon as a column changes its
;            width while rows arrive: paths and differences could stay drawn at
;            the old place too until the end of the operation.
;            The height of the grid is always a whole number of rows, whatever
;            the size of the window, with or without the horizontal scroll bar:
;            the last row is not cut when scrolling. With "Group by"
;            Windows scrolls the list by pixels and the rows got out of
;            place a little more at each step: a group title now takes the same
;            height as a row and, once the scrolling stops, the list moves a few
;            pixels to start on a whole row or title.
;    1.22.3: a click on a column title does nothing while an operation runs.
;            While dates were being applied, most columns still sorted the
;            list, and the results could be written on the wrong rows.
;    1.22.2: the size filter is applied only 2 s after the focus leaves BOTH size
;            fields, never while one of them is being edited (it was applied 1.5 s
;            after the last key, or at once when a field lost the focus, and the
;            update of the list took the field away in the middle of the typing).
;            Going from one field to the other does not count as leaving. "▲",
;            "▼", "⇄" and "Size units" wait the same 2 s. "1. Scan source" and
;            "2. Compare with destination" still use the typed sizes right away.
;            An invalid size no longer disables "2. Compare with destination":
;            the click tells what is wrong in the status bar.
;    1.22.1: new column "Symlink", beside "Type": tells which items are links
;            (symlink or junction) and, when only one side is, which one. It
;            does not depend on the options that follow links. It only shows
;            when some item of the list is a link, and never while "Ignore file
;            symlinks" is ticked.
;    1.22.0: the hashes of the content check are kept while the program is open,
;            apart from the listing, for the source and for the destinations: a
;            new scan, "⇅", or other folders do not make it read the same files
;            again. A file is the same one when its volume, File ID, size and
;            modified date are the same; if any of them changed, it is read
;            again. The hard links of one file are read once. After applying
;            dates, the hashes follow the files whose date was changed. The
;            status bar tells how many hashes were reused.
;            "Content check" is between the modified and the created dates, and
;            only shows when some file has a different modified date (without
;            it, what the check found is in the notes).
;            New option "Ignore file symlinks": they are not listed at all, in
;            the source or in the destinations.
;            New button "↔" above the grid, on the right: fits all the columns
;            again, as when the grid is filled.
;    1.21.8: tells when there is a newer version. At start it reads one small
;           file of its public GitHub repository (__latest-version.txt, with
;           something like 1.21.8-20261230), without holding the window. When
;           that version is newer, the number in the status bar turns red.
;           The tooltip of the number gets a second line with the latest
;           version and its date. No connection, no answer or an answer that is
;           not a version: nothing changes and nothing is said. Only the
;           address of the file is asked for; nothing about the user or the
;           computer is added. Nothing is downloaded or installed.
;    1.21.7: the settings are also saved in the INI when the source or a
;            destination field loses the focus, besides a moment after typing,
;            when a scan or a comparison starts and on exit.
;    1.21.6: the folders typed or chosen are saved in the INI at once, and all
;            the settings when a scan or a comparison starts, not only after it
;            or on exit: they are no longer lost when the program freezes or is
;            ended in the meantime. Also remembered between runs: "If dates
;            differ, check the content", the hard links choice, both "Follow
;            symlinks" options, "Ignore links outside the base path" and
;            "Include online-only files". The status bar tells when the INI
;            cannot be written. "Include folders", "Modified date", "Created
;            date" and "Attributes" are one under the other, and the options
;            that were beside and below them moved to the right. "Notify at
;            each destination" is under "2. Compare with destination".
;            Everything is compared at once: an item that differs in a date or
;            in the attributes is always listed, and "Modified date", "Created
;            date" and "Attributes" only choose what is applied; clicking one
;            checks or unchecks the rows it matters to. Folders are always
;            compared too; "Include folders" shows or hides them at once.
;            None of the four needs a new comparison. The content is read only
;            where a checked date differs.
;            Much faster with many differences: the columns are fitted to a
;            sample of the rows (it measured every row, several times, and the
;            window did not answer meanwhile), and the grid is painted twice a
;            second while it is filled, not at every row.
;    1.21.5: the window opens as it was last closed: maximized or not, and its
;            last normal size and position, as in ArchiveRepacker (INI section
;            [window]). A position that is no longer on any monitor is ignored,
;            and a window larger than the screen is reduced to fit it. A second
;            window opens a little below and to the right of the first one
;            (not when maximized).
;    1.21.4: the columns of the attributes are centered, title and content, and
;            so are the titles of the difference columns (Δsize, Δmod, Δcre,
;            Δattr). The columns of the dates and of the attributes are always
;            shown: while its option is off, a group is only information, it
;            does not count in the comparison, in the status or when applying.
;            Shorter titles: "Attribs", "(src)", "(dest)" and "(src = dest)".
;    1.21.3: the .exe has its properties filled in (Details tab): description
;            with the languages and the date and time of the version, product,
;            version, internal and original names, language. Its modified date is
;            the one of the .ahk it was compiled from. Nothing else changes.
;    1.21.2: "Cancel" is at the top, under "1. Scan source" and above
;            "2. Compare with destination", instead of below the grid. "Load"
;            and "Export" are narrower to make room for it in their line.
;    1.21.1: short titles for the difference columns: Δsize, Δmod, Δcre, Δattr
;            (Δ = source - destination), as the notes used to call them.
;            "Type" and "Destination" come before the path. The destination has
;            no number any more and is aligned to the right, next to the path.
;            New "Show volume name" box above the grid: with more than one
;            destination, the label of its volume, to the left of the folder.
;            A path that does not fit its column is cut right before the file
;            name, not at the end: "first folder\sec…\file name.txt".
;            Messages and the status bar name each destination by its folder.
;    1.21.0: new results grid. Size, modified date, created date and attributes
;            have three columns each: source | difference | destination. While
;            nothing differs in one of them it is a single column, titled
;            "(source = dest.)". Only the ones whose option is on are shown.
;            The difference is now SOURCE MINUS DESTINATION (the notes used to
;            show the opposite): negative when the destination is newer or
;            larger; empty when equal; sorted by its real value, with the empty
;            ones at the end. The hours in the status follow the same sign.
;            Attributes: + only in the source, - only in the destination.
;            Content check and hard links have their own columns, out of Notes.
;            "Group by" any visible column but the path, as in ArchiveRepacker.
;            "Export results..." writes the visible columns, and the exact
;            bytes of both sides.
;            New layout, as in ArchiveRepacker: filters, size, jobs and order
;            in a column on the right, links beside it, and what is listed,
;            "Group by" and "Export results..." right above the grid. The
;            window fits a screen of 1366x768.
;            Filter box: several rules in one line, separated by |, and the
;            text comes back exactly as typed. A # or ; starts a comment, to
;            the end of the line. Items that start with !! (checksum files not
;            to be read, in ArchiveRepacker) are ignored. Its "+" button has
;            "Exclude files...", "Exclude a folder..." and "Review as tree...".
;            "Offset" is now "Time offset". The Tolerance field, its "1 h"
;            buttons and "FAT (+2 s)" are gone: any difference of one second or
;            more counts. FAT drives (not exFAT, not NTFS) only keep even
;            seconds, so files with an odd second always differ there by 1 s.
;    1.20.3: filter box in Consolas 8, so that the ! is easy to see.
;    1.20.2: rules saved by earlier versions are no longer converted: a line
;            saved as -x, in the INI or in a listing, is read as the plain
;            name "-x" (an include) until it is edited by hand to !x.
;    1.20.1: in the filter box only ! excludes. The hyphen is no longer an
;            operator: a line that starts with - is an ordinary name. The
;            default exclusions, "+ Files...", "+ Folder...", "Review as
;            tree..." and the context menu write ! lines.
;            Rules saved by earlier versions are converted (-x becomes !x), so
;            they keep excluding: once from the INI, where the rules are now
;            kept under another name ("filters"), and whenever a listing
;            exported by an earlier version is loaded.
;    1.20.0: new option "Ignore links outside the base path", as in
;            ArchiveRepacker: symbolic links and junctions that lead out of the
;            scanned folder are neither listed nor entered, and what a
;            destination has in their place is not listed as "only in
;            destination". Broken links are judged by the place written in them.
;            New "Time offset" field, added to the source dates when comparing and
;            when applying (applying in reverse subtracts it): "days
;            hours:minutes:seconds", all optional. One number is hours; days
;            take a "d" or just a space after them. A sign holds until the
;            next one, and an empty place is zero: -3 | 3:30 | 2d | 1 -3 |
;            +1d -3:+20:15 | 3::15. The offset is not remembered for the next
;            time, and loading an undo listing clears it. After changing it,
;            compare again before applying. The "?" button explains the format.
;            New "Attributes" option: compares read-only, hidden, system,
;            archive and "not content indexed" as well, and makes them the same
;            as in the source when applying (or the opposite, in reverse).
;            Attributes that belong to Windows or to a cloud service
;            (compressed, encrypted, offline, links...) are never touched. Undo
;            listings bring the attributes back too.
;            The options are in another order to make room (links and what to
;            scan in the first line, what to list and check in the third) and
;            the smallest window is 1200 pixels wide.
;    1.19.0: fixed the error 'This value of type "String" has no property named
;            "sSrcRoot"': a new size filter started to be applied to the last
;            comparison and, before that ended, a click on "1. Scan source" (or
;            "2. Compare") threw that comparison away. Now only one operation
;            runs at a time: such a click ends the refresh and runs right
;            after it, and leaving a size field with a click waits for the
;            mouse button to be released, so the click is never lost.
;            Several windows at the same time: each running TimestampSync has
;            its own temporary files (the first one keeps the usual name of
;            the temporary listing, the others get _2, _3...).
;            Several DESTINATION folders: Enter in the destination field adds a
;            line; the field and the window grow with it, as in FastCopy (10
;            lines at most, then it scrolls); "+" picks one more folder. The
;            grid gets a "Destination" column with the number and the folder,
;            only when there is more than one. One destination is
;            finished before the next one starts, and a Windows
;            notification can tell when that happens ("Notify at each
;            destination"). The source hash of a file is calculated once and
;            used for the next destinations.
;            Folder history, as in ArchiveRepacker: list of the source field,
;            "▼" beside the destination field (a set of several destinations
;            is one entry, and choosing it brings all its lines back).
;            Shift+Delete or Ctrl+Delete removes an entry; "Last N paths" at
;            the bottom sets how many are kept.
;            Content check in parallel jobs, as in ArchiveRepacker: Jobs, "up
;            to" size, Order, and kind and speed of every drive in use. Source
;            and destination are read at the same time when they are on
;            different disks (or on an SSD).
;            Undo listings also keep the size filter, the filter rules and the
;            hardlink option in force, for reference (loading one does not
;            change them); one undo file for each destination changed.
;            Size units and number format moved to the bottom strip, and
;            Hardlinks to the line of the dates; the window title is only the
;            name of the script. Progress on the taskbar, 0 to 100
;            % for each destination, by the bytes to read.
;    1.18.6: the default exclusion of volume roots is sync.ffs_* (was
;            sync.ffs_db).
;    1.18.5: the "Consider fractions of a second" option is gone. Dates are
;            always compared and shown in whole seconds, so items that differ
;            only in the fraction are no longer listed. Copying a date still
;            writes the full value (100 ns), and listings and undo files keep
;            it too; files saved by earlier versions load as before.
;    1.18.4: the window repaints itself (frame and every control) a moment
;            after each resize, maximize or restore, and once after it first
;            shows: buttons and labels no longer keep leftover fragments of
;            what was there before (seen mostly over Remote Desktop). Only
;            this window is repainted, never the whole screen.
;    1.18.3: changing the size filter after a comparison only updates the
;            listing: files that enter the range are compared by date, but
;            their CONTENT is never checked then, even with "if dates differ,
;            check content" on (it used to start hashing while the size was
;            still being typed). Their notes say "content not checked" and
;            the status bar asks to click "2. Compare with destination" again
;            to check dates and content; content is checked only by that
;            button. Typed sizes apply 1.5 s after the last key (was 0.5 s),
;            or at once when the field loses focus.
;            Folder pickers ("..."): a folder in the field is shown SELECTED
;            inside its parent, scrolled into view and NOT expanded (the
;            picker selected it but kept the tree scrolled to the top, so
;            folders deep in the tree, such as Downloads, looked like a start
;            at the Desktop). A folder that no longer exists starts at its
;            nearest existing parent; an empty field still starts at "This
;            PC", expanded to show the drives.
;    1.18.2: always compiled on the AutoHotkey v2 Unicode 64-bit base:
;            ;@Ahk2Exe-Base ..\v2\AutoHotkey64.exe (path relative to Ahk2Exe's
;            own folder, i.e. <AutoHotkey>\Compiler\). The compiler's saved
;            default base can stay on a v1 base for v1 scripts; no need to
;            change it in the Ahk2Exe window before compiling this one.
;    1.18.1: a rule anchored to the root (starting with \ or /, or with \ in
;            the middle) is now applied while scanning too: with includes, a
;            folder is entered only when an include can match inside it, so
;            \_2026*\ lists the root folders starting with _2026 (and all
;            their contents) without walking the other root folders looking
;            for _2026* deeper down. The result was already right (the rule
;            never matched deeper levels), but the scan visited the whole
;            tree. Includes that match names at any level (*.mkv, cache\) or
;            use ** still walk everything. The destination-extras scan
;            follows the same rule. Because the skipped folders are not in
;            the listing, widening an anchored include now needs a new scan
;            (like removing an exclusion).
;    1.18.0: the exclusion box became a filter box with the same syntax as
;            ChecksumSidecars and ArchiveRepacker: plain lines INCLUDE, lines
;            starting with - or ! EXCLUDE (exclusions win). When there is at
;            least one include, only matching items are compared/exported
;            (a folder include also brings the folder itself and everything
;            under it). Includes are applied when comparing, exporting and in
;            the listing summary, without a new scan; exclusions are still
;            applied while scanning too. "+ Files...", "+ Folder...", "Review
;            as tree..." and the volume-root defaults now add "-" lines.
;            Migration: listings exported by older versions (key "exclude",
;            one pattern per line) and older restart states load their rules
;            as "-" lines, so they keep excluding; new listings store the
;            typed lines under "rules" and still write "exclude" (exclusions
;            only, no prefix) for older versions.
;            Grid context menu: "Include in filters" / "Exclude in filters",
;            each with "Item name" (name, or name\ for a folder: any level),
;            "Item with path" (\path or \path\ from the root) and "Path only"
;            (\its folder\), for every SELECTED row (checked or not); the
;            same pattern with the opposite meaning is replaced. The new rules
;            apply at the next comparison.
;            New "Apply in reverse (→ source)" button: writes the
;            destination's dates of the checked items onto the SOURCE items
;            (same options: chosen dates, hardlink mode, links changed on the
;            link itself), after a confirmation that names the source folder;
;            enabled only while the source folder is reachable. "Export
;            results..." moved to the bottom strip (left) to make room.
;            Undo listing: before every apply (either direction) the current
;            dates of the checked items are read again and saved as a listing
;            in TimestampSync_undo\ next to the script (fallback %TEMP%),
;            TimestampSync_undo_<date>.tsv, marked "#undo". Loading it (button,
;            drag and drop, command line) fills the destination with the tree
;            that was changed and sets "Include folders", "Modified date" and
;            "Created date" as they were, then explains how to restore and
;            what to check (filters, size filter, fractions of a second).
;            Comparing an undo listing with its own folder does not ask the
;            "same folder" question.
;            New TimestampSync.ini next to the script: remembers the last
;            source, destination and filter box (only these; every other
;            option still starts at its default). Read at start, before the
;            command line (which wins); written after each scan/comparison
;            and when the script exits.
;    1.17.2: the version in the status bar showed only "1.": the size grip
;            covered the end of the right-aligned text. The status bar now has
;            three parts: messages, the version (whole, right-aligned) and an
;            empty part under the size grip.
;    1.17.1: script version (number only) right-aligned in the status bar:
;            over it, a tooltip with name, version and date; a click on it
;            copies that text (only over the text, never over the size grip).
;            "Restart as administrator" (red text) and the language selector
;            (no label) moved together to the bottom-right corner, above the
;            status bar.
;
;  Command line:
;    TimestampSync.ahk [source_folder] [destination_folder...] [listing.tsv|.tsv.zip|.tsv.gz|.tsv.z]
;    TimestampSync.ahk /src <folder> /dst <folder> [/dst <folder>...] [/restore <state.ini>]
;    Without switches, the 1st folder is the source and the others destinations;
;    a file is loaded as a listing. Folders given here win over the last ones
;    remembered in TimestampSync.ini (next to the script: last source,
;    destinations and filter rules, folder history, link and content options, jobs options, drive speeds). Dropping folders onto the script icon in
;    Explorer works the same way (the "⇅" button swaps them if needed).
;
;  Workflow:
;    1. Scan source  -> builds the listing (relative path, size, dates)
;                       and writes a temporary copy to %TEMP%.
;       (or) Load a previously exported listing (the source does not need
;            to be reachable); .tsv or compressed .tsv.zip/.tsv.gz/.tsv.z.
;    2. Compare with the destination -> grid of differences, filled live
;       (optionally only files within a size range).
;    3. Apply timestamps to the checked items.
;
;  Features:
;    Interface
;    * English or Portuguese oUi (selector at the bottom-right corner); always starts
;      in English. All oUi texts live in the oStrings table.
;    * Alternating row background in the grid (slightly darker every other row,
;      derived from the Windows window color) for easier reading.
;    * Compact grid: the "Type" column only shows when folders are included, and
;      the status, size and date columns fit their content (status
;      refitted after comparing and after applying).
;    * Grid filled live during the comparison: status, relative path, type;
;      size, dates and attributes as source | difference | destination (one
;      column while they are equal); content check beside the modified date,
;      only when some file has a different one; hard links and notes;
;      sortable by column, and grouped by any visible one ("Group by").
;    * Difference = source − destination.
;    * Sizes shown in multiples, binary (KiB, MiB, GiB… base 1024, default) or
;      SI (kB, MB, GB… base 1000); the size columns sort by the exact byte count
;      (files over 2 GiB included), and exports include the exact bytes.
;    * Number format selector for every number in the oUi: EU/global (1.234,56,
;      default) or US (1,234.56). Dates stay in ISO format.
;    * Status bar progress (items, differences, file X of Y while checking
;      content, hash %) and a Cancel button.
;    * Drag and drop onto the window: one folder (source, or destination when
;      dropped on its field), two folders (source + destination) or a listing
;      file. "⇅" button swaps source and destination (swap buttons use a larger
;      bold font so the arrows are easy to read).
;    * Source/destination fields autocomplete folder paths while typing (the
;      same Windows autocomplete as the Run dialog).
;    * The "..." folder pickers start with the folder in the field selected (in
;      view, not expanded); a folder that no longer exists starts at its
;      nearest existing parent; an empty field starts at "This PC", already
;      expanded to show the drives (the tree root stays the Desktop).
;    * Every control, path fields included, is disabled while a scan,
;      comparison or apply is running (only Cancel stays active).
;    * No "missing requirement" message boxes: each action button is enabled only
;      when it can run — Scan (valid source folder), Export (a listing), Compare
;      (a listing and a valid destination folder), Apply (a comparison, at least
;      one checked row and one date kind), "Exclude files..."/"Exclude a folder..."
;      (valid source), "Review as tree..." (a listing), "Export results..." (rows).
;    * Folder/file pickers and message boxes are modal: the main window cannot be
;      used while one of them is open.
;    * "Toggle selected" button: flips the check box of every selected grid row
;      (checked rows become unchecked and vice versa); enabled while rows are
;      selected.
;    * Grid context menu: copy paths, show in Explorer, and include/exclude
;      the selected rows in the filters by item name, item with path or path
;      only (only over a result row; a right-click on the column header or an
;      empty area does nothing).
;    * Export the grid results as TSV.
;    * Own icon (TimestampSync.ico) on the windows, also used when compiling with
;      Ahk2Exe. No tray icon: the script only works through its main window.
;
;    Listing
;    * Recursive scan of the source; dates stored as FILETIME (UTC, 100 ns
;      precision); temporary listing in %TEMP% and TSV export/load to compare
;      later without access to the source.
;
;    Comparison
;    * Detects differences in dates (modified and/or created), size, attributes
;      and type, items missing
;      from the destination and items that exist only in the destination.
;      All of it is always compared and listed; the options "Modified date"
;      (the only one on by default), "Created date" and "Attributes" choose what
;      is applied, and "Include folders" shows the folders. Off by default:
;      folders, missing items, destination-only items and online-only files.
;    * Dates are compared and shown in whole seconds. The listing (temporary or
;      exported) keeps the full 100 ns precision, and so do the dates applied.
;    * Whole-hour differences (1 to 14 h, within 2 s) are flagged in the status,
;      e.g. "Modified ≠ (+3 h)", with a note pointing to a likely time zone or
;      daylight saving offset; the status bar counts them.
;    * Hardlinks: for destination files whose dates differ, the number of hardlinks
;      is read and shown (all names of a file share one set of dates). Option
;      "Hardlinks:" decides what applying does with them: apply anyway (changes
;      every name), do not apply (default), or replace that name with an
;      identical independent copy of the destination file (data, ADS, extended
;      attributes, permissions when allowed, attributes, dates) and apply to it,
;      leaving the other names and their dates untouched.
;    * Time offset: the date expected in the destination is the source date +
;      offset, and the difference counts from there (foParseDateOffset has the syntax).
;    * Optional content check when dates differ: first, last and middle 512
;      bytes and, if all equal, a full hash (SHA-256/SHA-512 via CNG). Several
;      files at the same time ("Jobs"; Auto = 4 between SSDs, 1 when a hard disk
;      is involved), smallest first by default (the grid keeps its order). Files
;      above the "up to" size are read one at a time. The hashes are kept in
;      memory while the program is open (CHashCache).
;    * Several destination folders, one per line: compared one after the other,
;      listed with the folder of each row, applied to each one.
;    * Size filter: only files between two inclusive limits, minimum and maximum
;      fields (empty = no limit), like FastCopy's MinSize/MaxSize: plain bytes or
;      a number with a multiple suffix (k, m, g, t, p, any case; "KiB"/"MB" forms
;      accepted; "," or "." as decimal mark, thousands separators of the selected
;      number format accepted), read in the multiples chosen in "Size units"
;      (binary 1024 or SI 1000). The "▲"/"▼" buttons of each field move the value
;      one multiple up/down keeping the exact size, only when the new number is
;      a whole number, an exact tenth or an exact quarter (,1 ,2 ,25 ,3 ... ,75
;      ... ,9; whole bytes), never rounded; otherwise the button has no effect.
;      The value is shown with a lowercase multiple and, while the field does
;      not have the focus, with thousands separators (removed when it gets the
;      focus, for easy editing), e.g. binary 1,3g ▼ 1.331,2m, SI 1,3g ▼ 1.300m,
;      1536m ▲ 1,5g, while 1g ▲ does nothing. A "⇄" button between the fields
;      moves the value to the other field, enabled only while exactly one of
;      them is filled (e.g. a minimum becomes a maximum). Folders are never
;      filtered. Only
;      files within the range are compared; changing the filter after a
;      comparison updates the grid without scanning again: rows outside the new
;      range are hidden (keeping their check state), rows back in range return,
;      and only files never compared before are read from the destination.
;
;    Filters (includes and exclusions)
;    * Text box with rules, one per line or separated by |, same syntax as
;      ChecksumSidecars and
;      ArchiveRepacker: plain lines include, lines starting with !
;      exclude (exclusions win); folders end with \ or /; wildcards * ? **;
;      name rules or rules anchored to the root. With at least one include,
;      only files matching a file include, and folders (with everything in
;      them) matching a folder include, are compared and exported; other
;      folders are still scanned, only not listed for comparison.
;    * Exclusions are applied while scanning (excluded folders are not
;      entered) and again when comparing/exporting; includes only when
;      comparing/exporting, so editing them needs no new scan.
;    * Visual selection of exclusions before the scan ("Exclude
;      files...", "Exclude a folder...") and after it ("Review as tree...": unchecking items creates
;      "!" rules; the tree shows every item not excluded).
;    * Volume root (C:\, D:\, volume mounted in a folder) as source: the
;      exclusions !\System Volume Information\, !\$RECYCLE.BIN\ and !sync.ffs_*
;      (FreeFileSync database, any folder) are pre-filled.
;    * Older listings/restart states (exclusions only, no prefix) load their
;      rules as "!" lines.
;    * Listing export/load also compressed: .tsv.zip (ZIP), .tsv.gz (gzip) or
;      .tsv.z (zlib). After the file name is chosen, export asks the format
;      (preselected from the typed extension); load (button, drag and drop,
;      command line) picks the format from the extension. Compression runs in
;      the .NET already in Windows (PowerShell; ZipFile, GZipStream, and
;      DeflateStream + zlib header/Adler-32), no external tools.
;    * Filter rules are matched with RegEx and, if PCRE refuses a name
;      (execution error -10 seen on valid names), with an equivalent built-in
;      wildcard matcher, so the scan never stops on a strange name.
;    * "Include online-only files" (unchecked by default): OneDrive/Dropbox/
;      Google Drive placeholders (RECALL_ON_DATA_ACCESS/RECALL_ON_OPEN/OFFLINE).
;      Reading/changing dates does not download the file; the content check
;      never reads online-only files.
;
;    Paths and links
;    * Every file system access uses the \\?\ (or \\?\UNC\) prefix — paths up
;      to ~32,767 characters, regardless of the LongPathsEnabled setting.
;    * File symlinks, folder symlinks and junctions are ALWAYS changed on the
;      link itself (FILE_FLAG_OPEN_REPARSE_POINT); the target is never touched,
;      whether it is valid or not.
;    * "Follow folder symlinks/junctions": descends into the linked folders
;      (with cycle protection). Off: the link is listed as an item.
;    * "Follow file symlinks": the compared size is the target file's size
;      (the dates are still the link's own).
;    * "Ignore file symlinks": they are left out of the scan of the source and
;      of the items that exist only in the destination.
;
;    Permissions
;    * As administrator, enables SeBackupPrivilege/SeRestorePrivilege (changes
;      items without explicit write permission). The "Restart as
;      administrator..." button reopens the script through UAC, keeping the
;      window state (paths are passed on the command line).
;
;  Naming convention (type-prefixed camelCase):
;    variables  <type><Name>        e.g. sFilePath, iCount, aEntries, oResult, hFileHandle
;    functions  f<returnType><Name>  e.g. fsFormatBytes(), faScanTree(); f<Name>() returns nothing
;    parameters p<type><Name>        e.g. fsNormalizeRoot(psPath, &psErrorText), keeps them apart
;                                    from global/local variables with the same name
;    types: s string, i integer, f float, l logical/boolean, a array, h handle/pointer,
;           o object (Map/Buffer/GUI included), w window handle, x mixed type,
;           t timestamp in a primitive type (here FILETIME integers, hence names like
;           tModifiedFiletime); d is reserved for native date types, which AHK lacks
;    Object properties follow the same prefixes (oEntry.sRel, oResult.sCat...), except GUI
;    control names (edSrc, btnScan...) and keys persisted in files (listing metadata, state INI).
;
;  Listing format (UTF-8, TAB-separated):
;    "#key<TAB>value" lines = metadata
;    type  relative_path  size  ctime  mtime  attributes  reparse_tag
;    type: F=file D=folder LF=file symlink LD=folder symlink J=junction
; =============================================================================

;@Ahk2Exe-Base ..\v2\AutoHotkey64.exe   ; v2 Unicode 64-bit base, relative to Ahk2Exe's folder
;@Ahk2Exe-SetMainIcon TimestampSync.ico
sAppName := "TimestampSync"
sAppVersion := "1.23.0"       ; keep in step with the "Version" line of the header
;@Ahk2Exe-Let U_Version = %A_PriorLine~U)^.*"(.*)".*$~$1%
sAppDate := "2026-12-31"
;  Properties of the .exe (its "Details" tab). Version and date come from the two lines above; only the time is typed.
;  A comma inside a value is written `, — hence U_File, U_From and U_To: names and paths with their commas escaped.
;@Ahk2Exe-Let U_DateTime = %A_PriorLine~U)^.*"(.*)".*$~$1% 11:00:00-03:00   ; date of the version, ISO 8601 with offset
;@Ahk2Exe-Let U_File = %A_ScriptName~,~``````,%
;@Ahk2Exe-SetProductName TimestampSync
;@Ahk2Exe-SetDescription Copies file dates between two folder trees [EN`, PT-BR] %U_DateTime%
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

; Icon (tray + windows): TimestampSync.ico in the same folder as the script
if (!A_IsCompiled && FileExist(A_ScriptDir "\TimestampSync.ico"))
    TraySetIcon(A_ScriptDir "\TimestampSync.ico")

; ----------------------------------------------------------------------------- oUi texts [English, Portuguese]
oStrings := Map(
    "appTitle", ["TimestampSync", "TimestampSync"],
    "adminTitle", ["   [Administrator]", "   [Administrador]"],
    "lblSource", ["Source folder:", "Pasta de origem:"],
    "lblListing", ["Listing:", "Listagem:"],
    "lblDest", ["Destination folder(s):", "Pasta(s) de destino:"],
    "btnScan", ["1. Scan source", "1. Escanear origem"],
    "listingNone", ["(none — scan the source or load a listing)", "(nenhuma — escaneie a origem ou carregue uma listagem)"],
    "btnLoad", ["Load...", "Carregar..."],
    "btnExport", ["Export...", "Exportar..."],
    "btnCompare", ["2. Compare with destination", "2. Comparar com destino"],
    "chkFollowDir", ["Follow folder symlinks/junctions", "Seguir symlinks/junctions de pastas"],
    "chkFollowFile", ["Follow file symlinks (target size)", "Seguir symlinks de arquivo (tam. do alvo)"],
    "chkIgnoreOutside", ["Ignore links outside the base path", "Ignorar links para fora da pasta base"],
    "chkIgnoreFileLinks", ["Ignore file symlinks", "Ignorar symlinks de arquivos"],
    "scanFileLinksSkipped", [", {} file symlink(s) ignored", ", {} symlink(s) de arquivo ignorado(s)"],
    "tipFitColumns", ["Fit the width of all columns", "Ajustar a largura de todas as colunas"],
    "sbHashesReused", [" {} hash(es) reused, not read again.", " {} hash(es) reaproveitado(s), sem ler de novo."],
    "scanOutsideSkipped", [", {} link(s) outside the base path ignored", ", {} link(s) para fora da pasta base ignorado(s)"],
    "lblShift", ["Time offset:", "Offset de tempo:"],
    "cueShift", ["e.g. -3:30", "ex.: -3:30"],
    "sbShift", ["Offset {}: expected date in the destination = source date {}. Compare again to use it.", "Offset {}: data esperada no destino = data da origem {}. Compare de novo para usá-lo."],
    "sbShiftNone", ["No offset: the destination must have the same dates as the source.", "Sem offset: o destino deve ter as mesmas datas da origem."],
    "errShift", ["Invalid offset: `"{}`" (examples: -3 | 3:30 | 2d | 1 -3 | +1d -3:+20:15).", "Offset inválido: `"{}`" (exemplos: -3 | 3:30 | 2d | 1 -3 | +1d -3:+20:15)."],
    "tipShift", ["Time added to the source dates when comparing and applying (subtracted when applying in reverse).`nNow: {}",
        "Tempo somado às datas da origem ao comparar e ao aplicar (subtraído ao aplicar no inverso).`nAgora: {}"],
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
    "shiftNone", ["no offset", "sem offset"],
    "shiftInvalid", ["invalid", "inválido"],
    "compareShift", [" — offset {}", " — offset {}"],
    "confirmShift", ["`n`nOffset added to the source dates: {}", "`n`nOffset somado às datas da origem: {}"],
    "confirmShiftRev", ["`n`nOffset subtracted from the destination dates: {}", "`n`nOffset subtraído das datas do destino: {}"],
    "chkDirs", ["Include folders", "Incluir pastas"],
    "chkExtras", ["List items only in destination", "Listar itens só no destino"],
    "chkMissing", ["List items missing from destination", "Listar itens inexistentes no destino"],
    "chkMod", ["Modified date", "Data de modificação"],
    "chkCre", ["Created date", "Data de criação"],
    "chkAttr", ["Attributes", "Atributos"],
    "stAttr", ["Attributes ≠", "Atributos ≠"],
    "attrNone", ["none", "nenhum"],
    "compareAttr", [" — attributes ≠: {}", " — atributos ≠: {}"],
    "confirmAttr", ["`n`nThe attributes are applied too (read-only, hidden, system, archive, not indexed).", "`n`nOs atributos também são aplicados (somente leitura, oculto, sistema, arquivamento, não indexado)."],
    "stHours", [" ({} h)", " ({} h)"],
    "noteTimeZone", ["time zone or daylight saving?", "fuso horário ou horário de verão?"],
    "compareWholeHours", [" — {} with whole-hour differences (time zone?)", " — {} com diferença em horas inteiras (fuso horário?)"],
    "btnCancel", ["Cancel", "Cancelar"],
    "chkOnline", ["Include online-only files", "Incluir arquivos somente online"],
    "chkContent", ["If dates differ, check the content:", "Se as datas diferirem, verificar o conteúdo:"],
    "btnAdmin", ["Restart as administrator...", "Reexecutar como administrador..."],
    "versionCopied", ["copied", "copiado"],
    "versionLatest", ["Latest version: {1} — {2}", "Última versão: {1} — {2}"],
    "lblExcl", ["Filters (one per line or |; ! excludes):", "Filtros (um por linha ou |; ! exclui):"],
    "btnExclFiles", ["Exclude files...", "Excluir arquivos..."],
    "btnExclDir", ["Exclude a folder...", "Excluir uma pasta..."],
    "btnExclTree", ["Review as tree...", "Revisar em árvore..."],
    "colStatus", ["Status", "Status"],
    "colPath", ["Relative path", "Caminho relativo"],
    "colKind", ["Type", "Tipo"],
    "colSymlink", ["Symlink", "Symlink"],
    "colSize", ["Size", "Tamanho"],
    "colMod", ["Modified", "Modificação"],
    "colCre", ["Created", "Criação"],
    "colAttr", ["Attribs", "Atribs"],
    "partSource", ["(src)", "(orig)"],
    "delta_size", ["Δsize", "Δtam"],
    "delta_mod", ["Δmod", "Δmod"],
    "delta_cre", ["Δcre", "Δcri"],
    "delta_attr", ["Δattr", "Δatr"],
    "deltaShift", ["(with offset)", "(com offset)"],
    "partDest", ["(dest)", "(dest)"],
    "partSame", ["(src = dest)", "(orig = dest)"],
    "tipDiffTime", ["Source minus destination: negative when the destination is newer.`nEmpty = no difference.", "Origem menos destino: negativo quando o destino é mais novo.`nVazio = sem diferença."],
    "tipDiffShift", ["Source plus the time offset, minus destination: negative when the destination is newer than expected.`nEmpty = no difference.", "Origem mais o offset de tempo, menos destino: negativo quando o destino é mais novo que o esperado.`nVazio = sem diferença."],
    "tipDiffSize", ["Source minus destination: negative when the destination is larger.`nEmpty = no difference.", "Origem menos destino: negativo quando o destino é maior.`nVazio = sem diferença."],
    "tipDiffAttr", ["+ only in the source (missing from the destination)`n- only in the destination (extra)`nR read-only · H hidden · S system · A archive · I not content indexed", "+ só na origem (falta no destino)`n- só no destino (sobra)`nR somente leitura · H oculto · S sistema · A arquivamento · I conteúdo não indexado"],
    "colContent", ["Content check", "Verificação do conteúdo"],
    "colLinks", ["Hard links", "Hard links"],
    "colNotes", ["Notes", "Observações"],
    "colBytesSrc", ["Size in the source (bytes)", "Tamanho na origem (bytes)"],
    "colBytesDst", ["Size in the destination (bytes)", "Tamanho no destino (bytes)"],
    "lblGroup", ["Group by:", "Agrupar por:"],
    "groupNone", ["(none)", "(nenhum)"],
    "groupBlank", ["(empty)", "(vazio)"],
    "groupSame", ["(no difference)", "(sem diferença)"],
    "groupFile", ["1 file", "1 arquivo"],
    "groupFiles", ["{1} files", "{1} arquivos"],
    "groupFolder", ["1 folder", "1 pasta"],
    "groupFolders", ["{1} folders", "{1} pastas"],
    "btnAll", ["Check all", "Marcar todos"],
    "btnNone", ["Uncheck all", "Desmarcar todos"],
    "btnDates", ["Check dates ≠ only", "Marcar só datas ≠"],
    "btnApply", ["3. Apply to checked (→ destination)", "3. Aplicar aos marcados (→ destino)"],
    "btnApplyRev", ["Apply in reverse (→ source)", "Aplicar inverso (→ origem)"],
    "confirmApplyRev", ["REVERSE: apply the destination's {} dates to {} item(s) of the SOURCE:`n`n{}`n`nSymlinks and junctions are changed on the link itself (the target is not touched).`n`nContinue?", "INVERSO: aplicar as datas de {} do destino em {} item(ns) da ORIGEM:`n`n{}`n`nSymlinks e junctions são alterados no próprio link (o alvo não é tocado).`n`nContinuar?"],
    "undoSaved", ["`n`nUndo listing (original dates, load it to restore): {}", "`n`nListagem de undo (datas originais; carregue-a para restaurar): {}"],
    "undoFailed", ["The undo listing could not be written ({}).`n`nApply anyway, without undo?", "Não foi possível gravar a listagem de undo ({}).`n`nAplicar mesmo assim, sem undo?"],
    "undoLoaded", ["This is an UNDO listing, written on {} before applying dates: it holds the ORIGINAL dates of {} item(s) of:`n`n{}`n`n"
        . "Set as they were when applying:`n• Destination: that same folder`n• Include folders: {}`n• Modified date: {}`n• Created date: {}`n• Attributes: {}`n`n"
        . "To restore: 2. Compare, check the rows (`"Check dates ≠ only`") and 3. Apply.`n`n"
        . "Check before comparing:`n• the filter box ({} rule(s) now) and the size filter still apply: clear them so no item is left out;`n"
        . "• `"List items only in destination`" is not needed for a restore.",
        "Esta é uma listagem de UNDO, gravada em {} antes de aplicar datas: ela guarda as datas ORIGINAIS de {} item(ns) de:`n`n{}`n`n"
        . "Ajustado como estava ao aplicar:`n• Destino: essa mesma pasta`n• Incluir pastas: {}`n• Data de modificação: {}`n• Data de criação: {}`n• Atributos: {}`n`n"
        . "Para restaurar: 2. Comparar, marcar as linhas (`"Marcar só datas ≠`") e 3. Aplicar.`n`n"
        . "Confira antes de comparar:`n• a caixa de filtros ({} regra(s) agora) e o filtro de tamanho continuam valendo: limpe-os para nenhum item ficar de fora;`n"
        . "• `"Listar itens só no destino`" não é necessário para restaurar."],
    "optYes", ["yes", "sim"],
    "optNo", ["no", "não"],
    "errSrcUnreachable", ["The source folder is not reachable: {}", "A pasta de origem não está acessível: {}"],
    "btnExportRes", ["Export results...", "Exportar resultado..."],
    "sbAdminPriv", ["Administrator: backup/restore privileges enabled.", "Administrador: privilégios de backup/restauração ativos."],
    "sbAdminNoPriv", ["Administrator, but the backup/restore privileges could not be enabled.", "Administrador, mas não foi possível ativar os privilégios de backup/restauração."],
    "sbNotAdmin", ["Not elevated: items without write permission cannot be changed (use `"Restart as administrator...`").", "Sem privilégios de administrador: itens sem permissão de escrita não poderão ser alterados (use `"Reexecutar como administrador...`")."],
    "sbLanguage", ["Interface language: English", "Idioma da interface: português"],
    "pickSource", ["Select the SOURCE folder", "Selecione a pasta de ORIGEM"],
    "pickDest", ["Select the DESTINATION folder", "Selecione a pasta de DESTINO"],
    "progressItems", ["{}: {} items — {}", "{}: {} itens — {}"],
    "scanning", ["Scanning source", "Escaneando origem"],
    "scanningExtras", ["Scanning destination (extras)", "Escaneando destino (extras)"],
    "comparing", ["Comparing ({} difference(s) so far)", "Comparando ({} divergência(s) até agora)"],
    "applying", ["Applying", "Aplicando"],
    "errScan", ["Scan error:`n{}`n`n{} (line {}){}", "Erro ao escanear:`n{}`n`n{} (linha {}){}"],
    "scanCanceled", ["Scan canceled — previous listing kept.", "Escaneamento cancelado — listagem anterior mantida."],
    "tempSaved", [" Temporary listing: {}", " Listagem temporária: {}"],
    "tempFailed", [" (failed to write the temporary listing: {})", " (falha ao gravar listagem temporária: {})"],
    "scanDone", ["{} items scanned in {} s ({} excluded by rules{}).", "{} itens escaneados em {} s ({} excluído(s) pelas regras{})."],
    "scanOnlineSkipped", [", {} online-only skipped", ", {} somente online ignorado(s)"],
    "errsSource", ["Source items/folders that could not be read", "Itens/pastas da origem que não puderam ser lidos"],
    "errsDest", ["Destination folders that could not be read", "Pastas do destino que não puderam ser lidas"],
    "andMore", ["… and {} more", "… e mais {}"],
    "rootLabel", ["(root)", "(raiz)"],
    "listingInfo", ["{} items: {} files, {} folders, {} file symlinks, {} folder links/junctions{} — source: {} ({})", "{} itens: {} arquivos, {} pastas, {} symlinks de arquivo, {} links de pasta/junctions{} — origem: {} ({})"],
    "listingExcl", [" — {} left out by the current filters", " — {} fora pelos filtros atuais"],
    "errLinkTarget", ["{} — link target unreachable", "{} — alvo do link inacessível"],
    "noteLinkNotFollowed", ["link target unreachable — not followed", "alvo do link inacessível — não seguido"],
    "noteCycle", ["cycle detected — not followed", "ciclo detectado — não seguido"],
    "noteSymlinkTarget", ["symlink target unreachable", "alvo do symlink inacessível"],
    "exportListingTitle", ["Export listing", "Exportar listagem"],
    "listingFilter", ["Listing (*.tsv; *.tsv.zip; *.tsv.gz; *.tsv.z)", "Listagem (*.tsv; *.tsv.zip; *.tsv.gz; *.tsv.z)"],
    "listingFilterOpen", ["Listing (*.tsv; *.tsv.zip; *.tsv.gz; *.tsv.z; *.zip; *.gz; *.z; *.txt)", "Listagem (*.tsv; *.tsv.zip; *.tsv.gz; *.tsv.z; *.zip; *.gz; *.z; *.txt)"],
    "compressTitle", ["Listing format", "Formato da listagem"],
    "compressPrompt", ["Save the listing as:", "Salvar a listagem como:"],
    "compressNone", ["Plain text (.tsv)", "Texto simples (.tsv)"],
    "compressZip", ["ZIP (.tsv.zip)", "ZIP (.tsv.zip)"],
    "compressGz", ["gzip (.tsv.gz)", "gzip (.tsv.gz)"],
    "compressZlib", ["zlib (.tsv.z)", "zlib (.tsv.z)"],
    "btnOk", ["OK", "OK"],
    "compressingListing", ["Compressing the listing…", "Compactando a listagem…"],
    "errCompress", ["Compression failed (PowerShell exit code {}).", "Falha ao compactar (código de saída do PowerShell {})."],
    "errDecompress", ["Decompression failed (PowerShell exit code {}); the file must be a compressed .tsv listing.", "Falha ao descompactar (código de saída do PowerShell {}); o arquivo precisa ser uma listagem .tsv compactada."],
    "askOverwrite", ["The file already exists:`n{}`n`nReplace it?", "O arquivo já existe:`n{}`n`nSubstituí-lo?"],
    "unzippingListing", ["Decompressing the listing…", "Descompactando a listagem…"],
    "listingFileName", ["timestamp_listing_", "listagem_timestamps_"],
    "listingExported", ["Listing exported: {} — {} items{}", "Listagem exportada: {} — {} itens{}"],
    "excludedByRules", [" ({} excluded by rules)", " ({} excluído(s) pelas regras)"],
    "errExport", ["Export failed:`n{}", "Falha ao exportar:`n{}"],
    "loadListingTitle", ["Load listing", "Carregar listagem"],
    "errRead", ["Could not read the file:`n{}", "Não foi possível ler o arquivo:`n{}"],
    "notListing", ["The file does not look like a TimestampSync listing.", "O arquivo não parece ser uma listagem do TimestampSync."],
    "listingLoaded", ["Listing loaded: {} — {} items{}", "Listagem carregada: {} — {} itens{}"],
    "invalidLines", [", {} invalid line(s) ignored", ", {} linha(s) inválida(s) ignorada(s)"],
    "pickExclFiles", ["Select files to EXCLUDE (inside the source)", "Selecione arquivos a EXCLUIR (dentro da origem)"],
    "filesOutside", ["{} file(s) outside the source folder were ignored.", "{} arquivo(s) fora da pasta de origem foram ignorados."],
    "filesAdded", ["{} file(s) added to the exclusions.", "{} arquivo(s) adicionados às exclusões."],
    "pickExclDir", ["Select a folder to EXCLUDE (inside the source)", "Selecione uma pasta a EXCLUIR (dentro da origem)"],
    "dirMustBeInside", ["The folder must be INSIDE the source folder (and not the root itself).", "A pasta precisa estar DENTRO da pasta de origem (e não ser a própria raiz)."],
    "dirAdded", ["Folder added to the exclusions: {}", "Pasta adicionada às exclusões: {}"],
    "helpTitle", [" — filter syntax", " — sintaxe dos filtros"],
    "helpText", ["One rule per line, or several separated by | (case-insensitive). # or `; starts a comment, to the end of the line.`n`n"
        . "• Plain rule  →  INCLUDE: when there is at least one, only matching items are compared and exported.`n"
        . "• Starting with !  →  EXCLUDE (exclusions win over includes). For a name that starts with !, put **\ before it.`n"
        . "• Starting with !!  →  ignored here (in ArchiveRepacker: checksum file not to be read).`n`n"
        . "• Ends with \ or /  →  FOLDER rule (the folder and all its contents).`n"
        . "   No trailing slash  →  FILE rule (includes file symlinks).`n`n"
        . "• No \ in the middle  →  matches the NAME at any level:`n"
        . "      *.mkv      !*.tmp      !Thumbs.db      !~$*      !node_modules\      !.git\`n`n"
        . "• With \ (or starting with \)  →  path relative to the source root:`n"
        . "      \2024\      !\backup\      !\a.txt      docs\*.bak      !photos\2020\`n`n"
        . "• Wildcards:  *  anything except \     ?  one character     **  anything, including \`n"
        . "      !**\cache\   (cache folder at any depth — same as  !cache\ )`n"
        . "      \proj\**\*.obj   (only *.obj at any level below \proj)`n`n"
        . "With only file includes (e.g. *.mkv), folders are not compared; a folder include (e.g. \2024\) "
        . "also takes the folder itself and everything under it.`n`n"
        . "Exclusions apply when scanning the source (excluded folders are not entered) and again when comparing and exporting "
        . "(and when scanning destination extras); removing one only brings items back after a new scan. "
        . "Includes apply when comparing and exporting; an include anchored to the root (\_2026*\, docs\*.bak) also limits "
        . "the scan to the folders where it can match, so widening one needs a new scan.`n"
        . "The `"+`" button picks files or a folder to exclude, and `"Review as tree...`" lets you uncheck items after the scan.",
        "Uma regra por linha, ou várias separadas por | (maiúsculas/minúsculas são indiferentes). # ou `; inicia comentário, até o fim da linha.`n`n"
        . "• Regra comum  →  INCLUIR: havendo ao menos uma, só os itens que combinam são comparados e exportados.`n"
        . "• Iniciada por !  →  EXCLUIR (exclusões prevalecem sobre inclusões). Para um nome que começa com !, ponha **\ antes dele.`n"
        . "• Iniciada por !!  →  ignorada aqui (no ArchiveRepacker: arquivo de checksum a não ler).`n`n"
        . "• Termina com \ ou /  →  regra de PASTA (a pasta e todo o conteúdo).`n"
        . "   Sem barra no final  →  regra de ARQUIVO (inclui symlinks de arquivo).`n`n"
        . "• Sem \ no meio  →  vale para o NOME em qualquer nível:`n"
        . "      *.mkv      !*.tmp      !Thumbs.db      !~$*      !node_modules\      !.git\`n`n"
        . "• Com \ (ou começando com \)  →  caminho relativo à raiz da origem:`n"
        . "      \2024\      !\backup\      !\a.txt      docs\*.bak      !fotos\2020\`n`n"
        . "• Curingas:  *  qualquer coisa exceto \     ?  um caractere     **  qualquer coisa, inclusive \`n"
        . "      !**\cache\   (pasta cache em qualquer profundidade — igual a  !cache\ )`n"
        . "      \proj\**\*.obj   (só *.obj em qualquer nível abaixo de \proj)`n`n"
        . "Só com inclusões de arquivo (ex.: *.mkv), pastas não são comparadas; uma inclusão de pasta (ex.: \2024\) "
        . "leva a própria pasta e tudo o que há dentro dela.`n`n"
        . "As exclusões valem na varredura da origem (pastas excluídas não são percorridas) e de novo ao comparar e ao exportar "
        . "(e na varredura de extras do destino); remover uma só traz itens de volta após nova varredura. "
        . "As inclusões valem ao comparar e ao exportar; uma inclusão ancorada na raiz (\_2026*\, docs\*.bak) também limita "
        . "a varredura às pastas onde ela pode combinar, então ampliá-la exige nova varredura.`n"
        . "O botão `"+`" escolhe arquivos ou uma pasta a excluir, e `"Revisar em árvore...`" permite desmarcar itens depois da varredura."],
    "treeTitle", ["Review listing — UNCHECK what should be excluded", "Revisar listagem — DESMARQUE o que deve ser excluído"],
    "treeHint", ["Unchecking a folder excludes all of its contents. Folders load when expanded.", "Desmarcar uma pasta exclui todo o seu conteúdo. Pastas são carregadas ao expandir."],
    "treeCheckAll", ["Check all", "Marcar tudo"],
    "treeUncheckAll", ["Uncheck all", "Desmarcar tudo"],
    "treeApply", ["Apply exclusions", "Aplicar exclusões"],
    "treeApplied", ["{} exclusion rule(s) added from the tree review.", "{} regra(s) de exclusão adicionada(s) pela revisão em árvore."],
    "sameAsSource", ["The destination is the same folder as the listing's source. Continue?", "O destino é a mesma pasta de origem da listagem. Continuar?"],
    "compareDone", ["{}{} difference(s) in {} items checked ({} excluded) — dates: {}, content ≠: {}, size: {}, type: {}, missing: {}, only in destination: {}, errors: {}{} ({} s)", "{}{} divergência(s) em {} itens verificados ({} excluídos) — datas: {}, conteúdo ≠: {}, tamanho: {}, tipo: {}, inexistentes: {}, só no destino: {}, erros: {}{} ({} s)"],
    "canceledTag", ["[CANCELED] ", "[CANCELADO] "],
    "notListed", ["{} (not listed)", "{} (não listados)"],
    "contentChecked", [" — content checked in {} file(s){}", " — conteúdo verificado em {} arquivo(s){}"],
    "sourceUnreachableTag", [" (source unreachable!)", " (origem inacessível!)"],
    "stOnlyDest", ["Only in destination", "Só existe no destino"],
    "stDestError", ["Error reading destination", "Erro ao ler destino"],
    "stMissing", ["Missing from destination", "Inexistente no destino"],
    "stType", ["Type ≠", "Tipo ≠"],
    "stSize", ["Size ≠", "Tamanho ≠"],
    "stMod", ["Modified ≠", "Modificação ≠"],
    "stCre", ["Created ≠", "Criação ≠"],
    "stContent", ["Content ≠", "Conteúdo ≠"],
    "stEqual", ["Equal", "Igual"],
    "stApplied", ["✔ Applied", "✔ Aplicado"],
    "stStill", [" — still: {}", " — ainda: {}"],
    "stAppliedDiffers", ["⚠ Applied, but differs: {}", "⚠ Aplicado, mas difere: {}"],
    "stApplyFailed", ["✖ ERROR applying", "✖ ERRO ao aplicar"],
    "noteFsResolution", ["FAT drive? it only keeps even seconds", "unidade FAT? ela só guarda segundos pares"],
    "stChecking", ["⏳ Checking content…", "⏳ Verificando conteúdo…"],
    "noteLongSrc", ["long path in source ({})", "caminho longo na origem ({})"],
    "noteLongDst", ["long path in destination ({})", "caminho longo no destino ({})"],
    "noteSrc", ["source: {}", "origem: {}"],
    "noteDst", ["destination: {}", "destino: {}"],
    "noteSrcOnline", ["source is online-only", "origem somente online"],
    "noteDstOnline", ["destination is online-only", "destino somente online"],
    "ctSrcUnreachable", ["not checked: source unreachable", "não verificado: origem inacessível"],
    "ctOnline", ["not checked: online-only (avoids download)", "não verificado: somente online (evita download)"],
    "ctOpenSrc", ["not checked (source): {}", "não verificado (origem): {}"],
    "ctOpenDst", ["not checked (destination): {}", "não verificado (destino): {}"],
    "ctSizeNow", ["≠ (current size differs)", "≠ (tamanho atual difere)"],
    "ctEmpty", ["equal (empty)", "igual (vazio)"],
    "ctReadFail", ["not checked: read failure", "não verificado: falha de leitura"],
    "ctHead", ["≠ (first 512 bytes)", "≠ (512 bytes iniciais)"],
    "ctTail", ["≠ (last 512 bytes)", "≠ (512 bytes finais)"],
    "ctMiddle", ["≠ (middle 512 bytes)", "≠ (512 bytes do meio)"],
    "ctBytes", ["equal (byte by byte)", "igual (byte a byte)"],
    "ctHashFail", ["not checked: hash failure", "não verificado: falha no hash"],
    "ctCanceled", ["not checked (canceled)", "não verificado (cancelado)"],
    "ctEqualHash", ["equal ({})", "igual ({})"],
    "ctDiffHash", ["≠ ({})", "≠ ({})"],
    "ctPending", ["not checked yet: compare again", "ainda não verificado: compare de novo"],
    "volumeDefaults", ["Volume root: default exclusions added (System Volume Information, $RECYCLE.BIN, sync.ffs_*). Remove them from the box to include them.", "Raiz de volume: exclusões padrão adicionadas (System Volume Information, $RECYCLE.BIN, sync.ffs_*). Remova-as da caixa se quiser incluí-las."],
    "errSaveState", ["Could not save the current state:`n{}", "Não foi possível salvar o estado atual:`n{}"],
    "elevationCanceled", ["Elevation canceled — continuing without administrator privileges.", "Elevação cancelada — continuando sem privilégios de administrador."],
    "whatBoth", ["modified and created", "modificação e criação"],
    "whatMod", ["modified", "modificação"],
    "whatCre", ["created", "criação"],
    "confirmApply", ["Apply the listing's {} dates to {} item(s) in:`n`n{}`n`nSymlinks and junctions are changed on the link itself (the target is not touched).`n`nContinue?", "Aplicar as datas de {} da listagem em {} item(ns) de:`n`n{}`n`nSymlinks e junctions são alterados no próprio link (o alvo não é tocado).`n`nContinuar?"],
    "confirmApplyAttr", ["Apply the listing's ATTRIBUTES (read-only, hidden, system, archive, not indexed) to {} item(s) in:`n`n{}`n`nNo dates are changed.`n`nContinue?", "Aplicar os ATRIBUTOS da listagem (somente leitura, oculto, sistema, arquivamento, não indexado) em {} item(ns) de:`n`n{}`n`nNenhuma data é alterada.`n`nContinuar?"],
    "confirmApplyRevAttr", ["REVERSE: apply the destination's ATTRIBUTES (read-only, hidden, system, archive, not indexed) to {} item(s) of the SOURCE:`n`n{}`n`nNo dates are changed.`n`nContinue?", "INVERSO: aplicar os ATRIBUTOS do destino (somente leitura, oculto, sistema, arquivamento, não indexado) em {} item(ns) da ORIGEM:`n`n{}`n`nNenhuma data é alterada.`n`nContinuar?"],
    "applySummary", ["{}Applied: {}   Applied but still different: {}   Failures: {}   Skipped (no source/destination): {}", "{}Aplicados: {}   Aplicados mas ainda diferentes: {}   Falhas: {}   Ignorados (sem origem/destino): {}"],
    "exportResultsTitle", ["Export results", "Exportar resultado"],
    "resultsFileName", ["comparison_results_", "resultado_comparacao_"],
    "resultsExported", ["Results exported: {}", "Resultado exportado: {}"],
    "menuCopyRel", ["Copy relative path", "Copiar caminho relativo"],
    "menuCopyDst", ["Copy full destination path", "Copiar caminho completo no destino"],
    "menuShowDst", ["Show in Explorer (destination)", "Mostrar no Explorer (destino)"],
    "menuShowSrc", ["Show in Explorer (source)", "Mostrar no Explorer (origem)"],
    "menuInclude", ["Include in filters", "Incluir nos filtros"],
    "menuExclude", ["Exclude in filters", "Excluir nos filtros"],
    "menuRuleName", ["Item name: {}", "Nome do item: {}"],
    "menuRulePath", ["Item with path: {}", "Item com caminho: {}"],
    "menuRuleParent", ["Path only: {}", "Só o caminho: {}"],
    "menuRuleMany", ["{} selected items", "{} itens selecionados"],
    "sbRulesAdded", ["{} filter line(s) added ({}); they apply at the next comparison.", "{} linha(s) de filtro adicionada(s) ({}); valem na próxima comparação."],
    "pathTooLongExplorer", ["Path too long for Explorer ({} characters). Copied to the clipboard.", "Caminho longo demais para o Explorer ({} caracteres). Copiado para a área de transferência."],
    "errEnterFolder", ["Enter a folder.", "Informe uma pasta."],
    "errInvalidPath", ["Invalid path:`n{}`n{}", "Caminho inválido:`n{}`n{}"],
    "errPathLimit", ["The path exceeds the Windows limit (~32,767 characters).", "Caminho excede o limite do Windows (~32.767 caracteres)."],
    "errFolderNotFound", ["Folder not found or inaccessible:`n{}`n{}", "Pasta não encontrada ou inacessível:`n{}`n{}"],
    "errNotFolder", ["Not a folder:`n{}", "Não é uma pasta:`n{}"],
    "kindFile", ["file", "arquivo"],
    "kindDir", ["folder", "pasta"],
    "kindFileLink", ["file symlink", "symlink arq."],
    "kindDirLink", ["folder symlink", "symlink pasta"],
    "kindJunction", ["junction", "junction"],
    "linkSymlink", ["symlink", "symlink"],
    "unitsBinary", ["Binary: KiB, MiB, GiB", "Binário: KiB, MiB, GiB"],
    "unitsSI", ["SI: kB, MB, GB", "SI: kB, MB, GB"],
    "numbersEU", ["1.234,56 (EU)", "1.234,56 (UE)"],
    "numbersUS", ["1,234.56 (US)", "1,234.56 (EUA)"],
    "lblHardlinks", ["Hard links:", "Hard links:"],
    "hlApply", ["Apply anyway (changes every link)", "Aplicar mesmo assim (altera todos os links)"],
    "hlSkip", ["Do not apply to files with several links", "Não aplicar em arquivos com vários links"],
    "hlCopy", ["Make an identical copy and apply to it", "Criar cópia idêntica e aplicar nela"],
    "compareHardlinks", [" — {} with multiple hardlinks", " — {} com múltiplos hardlinks"],
    "stSkippedHardlinks", ["⏭ Not applied: {} hardlinks", "⏭ Não aplicado: {} hardlinks"],
    "noteHardlinkAll", ["applied to all {} links of the file", "aplicado em todos os {} links do arquivo"],
    "noteHardlinkCopied", ["independent copy made; the other links kept their dates", "cópia independente criada; os outros links mantiveram as datas"],
    "noteCopyNoSecurity", ["the copy has the folder's inherited permissions (original ones need administrator rights)", "a cópia ficou com as permissões herdadas da pasta (as originais exigem administrador)"],
    "noteCopyNoOwner", ["the copy has the original permissions, but its owner is the current user (the original owner needs administrator rights)", "a cópia tem as permissões originais, mas o dono é o usuário atual (o dono original exige administrador)"],
    "errCopy", ["identical copy failed: {}", "falha na cópia idêntica: {}"],
    "errReadOnlyReplace", ["the file is read-only and this Windows/file system cannot replace it keeping the attribute", "o arquivo é somente leitura e este Windows/sistema de arquivos não permite substituí-lo mantendo o atributo"],
    "confirmHardlinks", ["`n`n{} of them have multiple hardlinks — option: {}", "`n`n{} deles têm múltiplos hardlinks — opção: {}"],
    "applyHardlinkSkipped", ["   Not applied (multiple hardlinks): {}", "   Não aplicados (múltiplos hardlinks): {}"],
    "sbFormat", ["Display format — example: {} / {}", "Formato de exibição — exemplo: {} / {}"],
    "lblSize", ["Size:", "Tamanho:"],
    "tipSize", ["Compare only the files between the two sizes (inclusive; empty = no limit).`nBytes or k, m, g, t; ▲▼ change the multiple; folders are not filtered.", "Comparar só os arquivos entre os dois tamanhos (inclusive; vazio = sem limite).`nBytes ou k, m, g, t; ▲▼ trocam o múltiplo; pastas não são filtradas."],
    "tipJobs", ["Files whose content is checked at the same time; files above the `"up to`" size are read one at a time.", "Arquivos com o conteúdo verificado ao mesmo tempo; os maiores que o `"até`" são lidos um de cada vez."],
    "tipExclMenu", ["Choose what to exclude", "Escolher o que excluir"],
    "sizeCueNone", ["no limit", "sem limite"],
    "errMinSize", ["Invalid minimum size: `"{}`" (examples: 1536, 100k, 1,5g).", "Tamanho mínimo inválido: `"{}`" (exemplos: 1536, 100k, 1,5g)."],
    "errMaxSize", ["Invalid maximum size: `"{}`" (examples: 1536, 100k, 1,5g).", "Tamanho máximo inválido: `"{}`" (exemplos: 1536, 100k, 1,5g)."],
    "errSizeRange", ["The minimum size is larger than the maximum size.", "O tamanho mínimo é maior que o máximo."],
    "sizeRangeNone", ["no limits", "sem limites"],
    "sbSizeFilterBusy", ["Applying the size filter ({})…", "Aplicando o filtro de tamanho ({})…"],
    "sbSizeFilterSet", ["Size filter: {} (used by the next comparison).", "Filtro de tamanho: {} (vale na próxima comparação)."],
    "sbDirs", ["{} row(s) shown, {} hidden.", "{} linha(s) exibida(s), {} oculta(s)."],
    "sbSizeFilter", ["{}Size filter: {} — {} row(s) shown, {} hidden{}.", "{}Filtro de tamanho: {} — {} linha(s) exibida(s), {} oculta(s){}."],
    "sbSizeFilterNew", ["; {} file(s) compared now", "; {} arquivo(s) comparado(s) agora"],
    "sbSizeFilterContent", [" — content of {} file(s) NOT checked: click `"2. Compare with destination`" to check dates and content", " — conteúdo de {} arquivo(s) NÃO verificado: clique em `"2. Comparar com destino`" para verificar datas e conteúdo"],
    "compareSizeFilter", [" — size filter {}: {} file(s) outside it not compared", " — filtro de tamanho {}: {} arquivo(s) fora dele não comparado(s)"],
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
    "diskSsd", ["SSD", "SSD"],
    "diskHdd", ["HD", "HD"],
    "diskNet", ["Network", "Rede"],
    "diskCloud", ["Cloud", "Nuvem"],
    "diskUnknown", ["SSD or HD?", "SSD ou HD?"],
    "diskTesting", ["Testing the drive…", "Medindo a unidade…"],
    "tipDiskNow", ["Measured now ({}): access time (scattered 4 KiB reads) and sequential read speed.", "Medido agora ({}): tempo de acesso (leituras de 4 KiB espalhadas) e velocidade de leitura sequencial."],
    "tipDiskSaved", ["Remembered from the INI, measured on {}: access time (scattered 4 KiB reads) and sequential read speed. The button beside it measures again.", "Lembrado do INI, medido em {}: tempo de acesso (leituras de 4 KiB espalhadas) e velocidade de leitura sequencial. O botão ao lado mede de novo."],
    "orderSmall", ["Smallest first", "Menores primeiro"],
    "orderLarge", ["Largest first", "Maiores primeiro"],
    "orderNatural", ["Natural order", "Ordem natural"],
    "lblScanParallel", ["up to", "até"],
    "sbContentRead", [" Read {} in {} s ({}/s, {} job(s)).", " Lidos {} em {} s ({}/s, {} tarefa(s))."],
    "tipDiskTest", ["Test the speed of these drives again", "Medir de novo a velocidade destas unidades"],
    "tipDiskMore", ["More drives in use:", "Outras unidades em uso:"],
    "lblJobs", ["Jobs:", "Tarefas:"],
    "lblOrder", ["Order:", "Ordem:"],
    "cueDst", ["Enter adds another folder", "Enter acrescenta outra pasta"],
    "pickDestMore", ["Select one more DESTINATION folder", "Selecione mais uma pasta de DESTINO"],
    "tipDstAdd", ["Add one more destination folder", "Acrescentar mais uma pasta de destino"],
    "tipDstHistory", ["Destination history", "Histórico de destinos"],
    "historySet", ["{} folders:   ", "{} pastas:   "],
    "historyEmpty", ["The destination history is empty (it is filled by each comparison).", "O histórico de destinos está vazio (cada comparação o alimenta)."],
    "colDest", ["Destination", "Destino"],
    "askMissingDst", ["These destination folders were not found:`n`n{}`n`nCompare with the others?", "Estas pastas de destino não foram encontradas:`n`n{}`n`nComparar com as outras?"],
    "perDestination", [" — by destination: {}", " — por destino: {}"],
    "sbChecking", ["Checking content{}: {}/{} files · {} running · {} % · {}/s — {}", "Verificando conteúdo{}: {}/{} arquivos · {} em andamento · {} % · {}/s — {}"],
    "chkVolume", ["Show volume name", "Mostrar nome do volume"],
    "colVolume", ["Volume", "Volume"],
    "saveFailed", ["  ⚠ Settings not saved: {}", "  ⚠ Configurações não salvas: {}"],
    "chkNotify", ["Notify at each destination", "Avisar a cada destino"],
    "notifyTitle", ["Destination {} of {} done", "Destino {} de {} concluído"],
    "notifyRows", ["{} difference(s), {} s.", "{} divergência(s), {} s."],
    "notifyNext", ["Next: {}", "Próximo: {}"],
    "notifyAll", ["Comparison finished.", "Comparação concluída."],
    "destLabel", [" [destination {}/{}]", " [destino {}/{}]"],
    "revConflict", ["{} source item(s) are checked for more than one destination, with different dates. Leave each of them checked for only one destination, e.g.:`n`n{}", "{} item(ns) da origem estão marcados em mais de um destino, com datas diferentes. Deixe cada um marcado em um destino só, ex.:`n`n{}"],
    "undoFiles", ["`n`nUndo listings (original dates, load one to restore its destination):{}", "`n`nListagens de undo (datas originais; carregue uma para restaurar o destino dela):{}"],
    "undoFilters", ["`n`nIn force when applying (for reference only): size filter {}; filter rules: {}", "`n`nEm vigor ao aplicar (só referência): filtro de tamanho {}; regras de filtro: {}"],
    "errJobsSize", ["Invalid `"up to`" size of the jobs: `"{}`" (examples: 100m, 1,5g).", "Tamanho `"até`" das tarefas inválido: `"{}`" (exemplos: 100m, 1,5g)."],
    "btnToggle", ["Toggle selected", "Alternar selecionadas"]
)
aColumnKeys := ["colStatus", "colKind", "colSymlink", "colVolume", "colDest", "colPath", "colSize", "colSize", "colSize", "colMod", "colMod", "colMod"
    , "colContent", "colCre", "colCre", "colCre", "colAttr", "colAttr", "colAttr", "colLinks", "colNotes"]
iKindColumn := 2
iSymlinkColumn := 3       ; which items are links; right next to the type (faVisibleColumns)
iVolumeColumn := 4        ; label of the volume of the destination ("Show volume name")
iDestColumn := 5          ; destination folder, visible with more than one destination; right next to the path
iPathColumn := 6
; what is compared: three columns each, source | difference | destination (fsColumnTitle, fApplyColumnLayout)
aDiffGroups := [{sKey: "size", iFirst: 7, sTip: "tipDiffSize"}, {sKey: "mod", iFirst: 10, sTip: "tipDiffTime"}
    , {sKey: "cre", iFirst: 14, sTip: "tipDiffTime"}, {sKey: "attr", iFirst: 17, sTip: "tipDiffAttr"}]
iContentColumn := 13      ; between the modified and the created dates (faVisibleColumns)
iLinksColumn := 20
iNotesColumn := 21
iColumnIndex := 22        ; hidden column with the result index (survives grid sorting)
iSortColumn := 23         ; hidden column with the sort key of the size and difference columns (fOnGridColumnClick)

iInstance := fiInstanceNumber()   ; 1 for the first TimestampSync running, 2 for the second...
sTempList := A_Temp "\TimestampSync_listagem" (iInstance > 1 ? "_" iInstance : "") ".tsv"
sSettingsFile := A_ScriptDir "\" sAppName ".ini"   ; last folders and filter rules, history, jobs options, drive speeds, window
sThisPcClsid := "::{20D04FE0-3AEA-1069-A2D8-08002B30309D}"   ; "This PC" (My Computer) shell folder
iPickerExpandTries := 0   ; fExpandPickerThisPc attempts while the folder picker opens
iPickerReachedAt := 0      ; fExpandPickerThisPc try at which the field's folder was reached (0 = not yet)
sPickerTargetName := ""    ; tree text of the folder the picker should show ("" = "This PC" mode)
; default exclusions (patterns without the "!" prefix) when the chosen root is a volume root (C:\, D:\, mount folder...)
aVolumeExcludes := ["\System Volume Information\", "\$RECYCLE.BIN\", "sync.ffs_*"]
; "online-only" files (Files On-Demand): RECALL_ON_DATA_ACCESS | RECALL_ON_OPEN | OFFLINE
iOnlineMask := 0x400000 | 0x40000 | 0x1000
; check boxes remembered in the INI (section [options], under their own names)
aSavedCheckboxes := ["chkContent", "chkFollowDir", "chkFollowFile", "chkIgnoreOutside", "chkIgnoreFileLinks", "chkOnline"]
; attributes the "Attributes" option copies: READONLY | HIDDEN | SYSTEM | ARCHIVE | NOT_CONTENT_INDEXED
iAttrMask := 0x1 | 0x2 | 0x4 | 0x20 | 0x2000
; check boxes saved/restored when restarting as administrator
aStateCheckboxes := ["chkFollowDir", "chkFollowFile", "chkIgnoreOutside", "chkIgnoreFileLinks", "chkDirs", "chkExtras", "chkMissing", "chkMod", "chkCre", "chkAttr", "chkOnline", "chkContent"]

oApp := {sLang: "en", aList: [], oMeta: Map(), aResults: [], oOpts: "", lCancel: false, iLastTick: 0
    , aScanRules: [], aScanIncludes: [], iScanExcluded: 0, iLastExcluded: 0, lScanOnline: false, iScanOnlineExcluded: 0
    , aLocalized: [], aLocalizedLists: [], lBusy: false
    , sUnitStyle: "binary", sNumberStyle: "eu"   ; defaults: binary multiples (KiB, MiB...) and EU separators (1.234,56)
    , iMinBytes: 0, iMaxBytes: -1                 ; size filter in force (inclusive; -1 = no maximum)
    , aCompareCandidates: [], oComparedKeys: "", oResultByRel: "", oCompareContext: "", lBulkCheck: false
    , lRefreshing: false, xPendingAction: ""       ; size filter being applied; button clicked meanwhile (flBusyFor)
    , aSrcHistory: [], aDstHistory: [], sSrcTyped: "", lSrcListOpen: false, lSrcListCanceled: false   ; folder history
    , oGroupMode: Map("size", "one", "mod", "one", "cre", "one", "attr", "one"), lShowLinks: false, lShowContent: false, lShowSymlinks: false, sModesShown: ""   ; columns (fCountGroupModes)
    , lLayoutChanged: false, iGridRoom: 0, aGroupIds: [], oGroupRows: Map(), iGroupPitch: 0, iGroupColumn: 0, sGroupItems: "", oStripes: Map(), lFilling: false   ; "Group by"; lFilling: rows arriving, no groups
    , lDstMulti: false, iDstLines: 1, iDstGrown: 0, oDstPopup: "", iPopupClosed: 0   ; destination field (fShowDstField)
    , iPlacedShift: 0, iPlacedLeft: 0, iPlacedTop: 0   ; window opened aside from another one (fRestoreWindowPlacement)
    , oDriveFolders: Map(), oDiskByFolder: Map(), iClientWidth: 1210, hTip: 0
    , lScanIgnoreOutside: false, sScanRoot: "", sScanRealRoot: "", aScanOutside: []   ; links that lead out of the scanned folder
    , lScanIgnoreFileLinks: false, aScanFileLinks: []   ; file symlinks left out of the scan
    , sSaveError: ""}   ; why the INI could not be written (fSaveSettings), "" = saved
oApp.lPrivileges := flEnablePrivilege("SeBackupPrivilege") && flEnablePrivilege("SeRestorePrivilege")

; ----------------------------------------------------------------------------- GUI
oMainWin := Gui("+Resize +MinSize1280x600")
oMainWin.SetFont("s9", "Segoe UI")
oUi := {}

foAddLocalized("Text", "x10 y14 w115", "lblSource")
oUi.cbSrc := oMainWin.AddComboBox("x130 y10 w500 r15")   ; list = folders already scanned
oUi.btnSrc := oMainWin.AddButton("x635 y10 w58 h23", "...")
oUi.btnScan := foAddLocalized("Button", "x670 y10 w180 h23", "btnScan")

foAddLocalized("Text", "x10 y46 w80", "lblListing")
oUi.btnSwap := oMainWin.AddButton("x95 y42 w30 h23", "⇅")   ; swaps source and destination
oUi.btnSwap.SetFont("s12 bold")   ; larger, bold arrows are easier to read
oUi.edList := oMainWin.AddEdit("x130 y42 w500 h23 ReadOnly")
oUi.btnLoad := foAddLocalized("Button", "x635 y42 w105 h23", "btnLoad")
oUi.btnExport := foAddLocalized("Button", "x745 y42 w105 h23", "btnExport")
oUi.btnCancel := foAddLocalized("Button", "x789 y42 w89 h23 Disabled", "btnCancel")   ; under "Scan source" (fOnSize)

foAddLocalized("Text", "x10 y78 w119", "lblDest")
; one folder: single-line field (Windows suggests folders while typing, only possible in a single line);
; several: multi-line field in the same place, one folder per line (fShowDstField)
oUi.edDstOne := oMainWin.AddEdit("x130 y74 w480 h23")
oUi.edDst := oMainWin.AddEdit("x130 y74 w480 h23 Multi WantReturn -Wrap Hidden")
oUi.btnDstHistory := oMainWin.AddButton("x610 y73 w20 h25", "▼")
oUi.btnDstHistory.SetFont("s7")
oUi.btnDst := oMainWin.AddButton("x635 y74 w30 h23", "...")
oUi.btnDstAdd := oMainWin.AddButton("x667 y74 w26 h23", "+")   ; picks one more destination
oUi.btnCompare := foAddLocalized("Button", "x670 y74 w180 h23 Default", "btnCompare")

; under the destination field, left: what is compared and applied, one under the other
oUi.chkDirs := foAddLocalized("Checkbox", "x10 y110", "chkDirs")
oUi.chkMod := foAddLocalized("Checkbox", "x10 y128 Checked", "chkMod")
oUi.chkCre := foAddLocalized("Checkbox", "x10 y146", "chkCre")
oUi.chkAttr := foAddLocalized("Checkbox", "x10 y164", "chkAttr")
iBesideX := 0   ; the other options start to the right of the widest one
for oControl in [oUi.chkDirs, oUi.chkMod, oUi.chkCre, oUi.chkAttr] {
    oControl.GetPos(&iControlX, , &iControlWidth)
    iBesideX := Max(iBesideX, iControlX + iControlWidth + 24)
}

foAddLocalized("Text", "x" iBesideX " y112", "lblShift")
oUi.edShift := oMainWin.AddEdit("x+5 y109 w108 h21")   ; time added to the source dates (foParseDateOffset)
oUi.btnShiftHelp := oMainWin.AddButton("x+2 y108 w22 h23", "?")

oUi.chkContent := foAddLocalized("Checkbox", "x" iBesideX " y138", "chkContent")
oUi.ddlHash := oMainWin.AddDropDownList("x+4 y134 w76 Choose1", ["SHA-256", "SHA-512"])
foAddLocalized("Text", "x" iBesideX " y164", "lblHardlinks")
oUi.ddlHardlinks := foAddLocalizedList("x+5 y160 w262", ["hlApply", "hlSkip", "hlCopy"])
oUi.ddlHardlinks.Value := 2   ; default: do not apply to files with several links (no side effects)

; the drives in use (fShowDisks)
; tests the drives again: a bordered text, because a button cannot have a text colour (SS_CENTERIMAGE | SS_NOTIFY)
oUi.btnDiskTest := oMainWin.AddText("x10 y186 w24 h23 Border Center 0x300", Chr(0x21BB))
oUi.btnDiskTest.SetFont("s11", "Segoe UI Symbol")
oUi.aDiskLabels := []   ; one text per drive
Loop 8
    oUi.aDiskLabels.Push(oMainWin.AddText("x600 y190 w10 h16 0x180 Hidden", ""))   ; SS_NOTIFY (tooltip) | SS_NOPREFIX

; under "2. Compare with destination" (fOnSize): Windows notification (fNotifyDestination)
oUi.chkNotify := foAddLocalized("Checkbox", "x670 y102 Checked", "chkNotify")
; links and cloud, one under the other, left of the right-hand column (fOnSize places both)
oUi.chkFollowDir := foAddLocalized("Checkbox", "x700 y120", "chkFollowDir")
oUi.chkFollowFile := foAddLocalized("Checkbox", "x700 y137", "chkFollowFile")
oUi.chkIgnoreOutside := foAddLocalized("Checkbox", "x700 y154", "chkIgnoreOutside")
oUi.chkIgnoreFileLinks := foAddLocalized("Checkbox", "x700 y171", "chkIgnoreFileLinks")
oUi.chkOnline := foAddLocalized("Checkbox", "x700 y188", "chkOnline")

; right-hand column, as in ArchiveRepacker: filters (the box grows with the destination field), size, jobs, order
oUi.lblExcl := foAddLocalized("Text", "x940 y10 w300", "lblExcl")
iExclHeight := 100
oUi.edExcl := oMainWin.AddEdit("x940 y28 w300 h" iExclHeight " Multi WantReturn -Wrap HScroll")
oUi.edExcl.SetFont("s8", "Consolas")   ; fixed-width: the ! is hard to see in Segoe UI (Rafael, 2026-12-25)
oUi.btnExclHelp := oMainWin.AddButton("x1244 y27 w26 h22", "?")
oUi.btnExclMenu := oMainWin.AddButton("x1244 y51 w26 h22", "+")   ; pick what to exclude, review as tree (fExclMenu)
; size filter: inclusive min/max fields with "▲"/"▼" buttons that move the value one multiple up/down
oUi.lblSize := foAddLocalized("Text", "x940 y139 w52", "lblSize")
oUi.edMinSize := oMainWin.AddEdit("x994 y136 w70 h21")
oUi.btnMinUp := oMainWin.AddButton("x1065 y135 w20 h22", "▲")
oUi.btnMinDown := oMainWin.AddButton("x1086 y135 w20 h22", "▼")
oUi.btnSizeSwap := oMainWin.AddButton("x1110 y135 w24 h22 Disabled", "⇄")   ; moves the only filled value to the other field
oUi.edMaxSize := oMainWin.AddEdit("x1138 y136 w70 h21")
oUi.btnMaxUp := oMainWin.AddButton("x1209 y135 w20 h22", "▲")
oUi.btnMaxDown := oMainWin.AddButton("x1230 y135 w20 h22", "▼")
for oButton in [oUi.btnMinUp, oUi.btnMinDown, oUi.btnSizeSwap, oUi.btnMaxUp, oUi.btnMaxDown]
    oButton.SetFont("s10 bold")
; content check: files read at the same time, and their order
oUi.lblJobs := foAddLocalized("Text", "x940 y164 w52", "lblJobs")
aJobsItems := ["Auto", "1", "2", "4", "8", "16", "32", "64"]
oUi.ddlJobs := oMainWin.AddDropDownList("x994 y160 w82 Choose1", aJobsItems)
oUi.lblUpTo := foAddLocalized("Text", "x1082 y164 w32", "lblScanParallel")
oUi.edJobsMax := oMainWin.AddEdit("x1116 y161 w56 h21", "100m")   ; larger files are read one at a time
oUi.lblOrder := foAddLocalized("Text", "x940 y188 w52", "lblOrder")
oUi.ddlOrder := foAddLocalizedList("x994 y184 w122", ["orderSmall", "orderLarge", "orderNatural"])
oUi.aRightColumn := []   ; its controls, with their place in it (it is 340 wide, flush with the window)
for oControl in [oUi.lblExcl, oUi.edExcl, oUi.btnExclHelp, oUi.btnExclMenu, oUi.lblSize, oUi.edMinSize, oUi.btnMinUp, oUi.btnMinDown
    , oUi.btnSizeSwap, oUi.edMaxSize, oUi.btnMaxUp, oUi.btnMaxDown, oUi.lblJobs, oUi.ddlJobs, oUi.lblUpTo, oUi.edJobsMax, oUi.lblOrder, oUi.ddlOrder] {
    oControl.GetPos(&iControlX)
    oUi.aRightColumn.Push([oControl, iControlX - 940])
}

; right above the grid: how the list is shown, what is listed, export
foAddLocalized("Text", "x10 y217", "lblGroup")
oUi.ddlGroup := oMainWin.AddDropDownList("x+6 y213 w190 r20", [])
oUi.chkExtras := foAddLocalized("Checkbox", "x+16 y217", "chkExtras")
oUi.chkMissing := foAddLocalized("Checkbox", "x+16 y217", "chkMissing")
oUi.chkVolume := foAddLocalized("Checkbox", "x+16 y217 Checked", "chkVolume")   ; column with the volume label
oUi.btnExportRes := foAddLocalized("Button", "x+16 y212 w130 h25", "btnExportRes")
oUi.btnFit := oMainWin.AddButton("x1210 y212 w30 h25", "↔")   ; flush with the right side of the grid (fOnSize)
oUi.btnFit.SetFont("s12 bold")

iGridTopBase := 243, iGridTop := iGridTopBase   ; iGridTop follows the height of the destination field
aColumnTitles := []
for sColumnKey in aColumnKeys
    aColumnTitles.Push(fsLoc(sColumnKey))
aColumnTitles.Push("#", "sort")
oUi.lv := oMainWin.AddListView("x10 y" iGridTop " w900 h300 Checked Grid +LV0x10000", aColumnTitles)   ; double-buffered
; sizes and differences are sorted through a hidden column (fOnGridColumnClick); "Float" sorts 64-bit
; values correctly ("Integer" only handles 32-bit numbers, so files over 2 GiB would sort wrong)
for iColumnNumber, sColumnWidth in [170, 100, 0, "0 Right", "0 Right", 330, "95 Right NoSort", "0 Right NoSort", "0 Right NoSort", 130, "0 Right NoSort", 0, 0, 130, "0 Right NoSort", 0
    , "0 Center", "0 Center", "0 Center", "0 Integer", 260, "0 Integer", "0 Float"]
    oUi.lv.ModifyCol(iColumnNumber, sColumnWidth)

oUi.btnAll := foAddLocalized("Button", "x10 y470 w110 h28", "btnAll")
oUi.btnNone := foAddLocalized("Button", "x+5 yp w120 h28", "btnNone")
oUi.btnDates := foAddLocalized("Button", "x+5 yp w130 h28", "btnDates")
oUi.btnToggle := foAddLocalized("Button", "x+5 yp w140 h28 Disabled", "btnToggle")   ; flips the checks of the selected rows
oUi.btnApply := foAddLocalized("Button", "x+15 yp w230 h28", "btnApply")
oUi.btnApplyRev := foAddLocalized("Button", "x+5 yp w195 h28 Disabled", "btnApplyRev")   ; destination dates onto the source
; bottom-right corner strip: "Restart as administrator" (red text: a button cannot have a text colour),
; then the language selector in the corner
oMainWin.SetFont("s9 Bold cRed")
oUi.btnAdmin := foAddLocalized("Text", "x684 y504 w230 h23 Border Center 0x200", "btnAdmin")   ; SS_CENTERIMAGE
oMainWin.SetFont("s9 Norm cDefault")
if (A_IsAdmin)
    oUi.btnAdmin.Visible := false
aHistoryKeys := []   ; path history limits, 0 to 100 (the item number - 1, times 10, is the limit)
Loop 11
    aHistoryKeys.Push("history" (A_Index - 1) * 10)
oUi.ddlHistory := foAddLocalizedList("x500 y505 w136", aHistoryKeys)
oUi.ddlHistory.Value := 2   ; last 10 paths
oUi.ddlUnits := foAddLocalizedList("x642 y505 w150", ["unitsBinary", "unitsSI"])
oUi.ddlNumbers := foAddLocalizedList("x798 y505 w110", ["numbersEU", "numbersUS"])
oUi.ddlLang := oMainWin.AddDropDownList("x920 y505 w95 Choose1", ["English", "Português"])
oUi.statusBar := oMainWin.AddStatusBar()
flEnablePathAutoComplete(fhSrcEdit()), flEnablePathAutoComplete(oUi.edDstOne.Hwnd)
; controls under the destination field: they move down as it grows (fLayoutDst)
aBelowDst := []
for hControl, oControl in oMainWin {
    oControl.GetPos(, &iControlY)
    if (iControlY > 100 && iControlY < iGridTopBase)
        aBelowDst.Push([oControl, iControlY])
}

oUi.btnSrc.OnEvent("Click", (*) => (fBrowseSource(), fEnsureVolumeDefaults(oUi.cbSrc.Text)))
oUi.btnDst.OnEvent("Click", (*) => fBrowseDst(false))
oUi.btnDstAdd.OnEvent("Click", (*) => fBrowseDst(true))
oUi.btnDstHistory.OnEvent("Click", fOpenDstHistory)
oUi.btnSwap.OnEvent("Click", fSwapPaths)
oUi.btnScan.OnEvent("Click", fDoScan)
oUi.btnLoad.OnEvent("Click", fDoLoad)
oUi.btnExport.OnEvent("Click", fDoExport)
oUi.btnCompare.OnEvent("Click", fDoCompare)
oUi.btnCancel.OnEvent("Click", (*) => oApp.lCancel := true)
oUi.btnAll.OnEvent("Click", (*) => (oUi.lv.Modify(0, "Check"), fUpdateButtonStates()))
oUi.btnNone.OnEvent("Click", (*) => (oUi.lv.Modify(0, "-Check"), fUpdateButtonStates()))
oUi.btnDates.OnEvent("Click", (*) => (fHoldGrid(fMarkDates), fUpdateButtonStates()))
oUi.btnToggle.OnEvent("Click", (*) => (fHoldGrid(fToggleSelectedChecks), fUpdateButtonStates()))
oUi.btnApply.OnEvent("Click", (*) => fDoApply(false))
oUi.btnApplyRev.OnEvent("Click", (*) => fDoApply(true))
oUi.btnExportRes.OnEvent("Click", fDoExportResults)
oUi.btnFit.OnEvent("Click", fFitAllColumns)
oUi.chkIgnoreFileLinks.OnEvent("Click", fUpdateButtonStates)
oUi.chkIgnoreFileLinks.OnEvent("Click", (*) => fApplyColumnLayout())   ; the "Symlink" column depends on it
oUi.chkVolume.OnEvent("Click", (*) => fApplyColumnLayout())
oUi.lv.OnEvent("ContextMenu", fResultContextMenu)
oUi.lv.OnEvent("ColClick", fOnGridColumnClick)
oUi.lv.OnEvent("ItemCheck", fUpdateButtonStates)
oUi.lv.OnEvent("ItemSelect", fOnGridSelect)
oUi.lv.OnNotify(-12, fOnGridCustomDraw)   ; NM_CUSTOMDRAW: alternating row background
oUi.cbSrc.OnEvent("Change", (*) => SetTimer(fSourceChanged, -1))   ; after the box has the new text
oUi.cbSrc.OnCommand(7, fOnSrcListOpen)      ; CBN_DROPDOWN
oUi.cbSrc.OnCommand(10, fOnSrcListCancel)   ; CBN_SELENDCANCEL
oUi.cbSrc.OnCommand(8, fOnSrcListClosed)    ; CBN_CLOSEUP
oUi.edDstOne.OnEvent("Change", fOnPathTyped)
oUi.edDst.OnEvent("Change", (*) => (fLayoutDst(), fOnPathTyped()))
oUi.edDst.OnEvent("LoseFocus", (*) => SetTimer(fTidyDst, -50))
oUi.ddlHistory.OnEvent("Change", (*) => fFillSrcHistory())
oUi.btnDiskTest.OnEvent("Click", fRetestDisks)
oUi.ddlJobs.OnEvent("Change", (*) => fShowDisks())
oUi.edJobsMax.OnEvent("Focus", (*) => fOnSizeFieldFocus(oUi.edJobsMax, true))
oUi.edJobsMax.OnEvent("LoseFocus", (*) => fOnSizeFieldFocus(oUi.edJobsMax, false))
oUi.chkMod.OnEvent("Click", (*) => fOnApplyOption("mod"))
oUi.chkCre.OnEvent("Click", (*) => fOnApplyOption("cre"))
oUi.chkAttr.OnEvent("Click", (*) => fOnApplyOption("attr"))
oUi.chkContent.OnEvent("Click", (*) => fApplyColumnLayout())
oUi.ddlGroup.OnEvent("Change", fOnGroupChanged)
oUi.ddlUnits.OnEvent("Change", (*) => (fSetDisplayFormat(), fScheduleSizeFilter()))   ; k/M/G change meaning
oUi.edMinSize.OnEvent("Change", (*) => fUpdateSizeSwapButton())   ; typing never applies the filter: leaving the fields does
oUi.edMaxSize.OnEvent("Change", (*) => fUpdateSizeSwapButton())
oUi.btnSizeSwap.OnEvent("Click", fSwapSizeFields)
for oSizeEdit in [oUi.edMinSize, oUi.edMaxSize] {   ; thousands separators only while not being edited
    oSizeEdit.OnEvent("Focus", (poControl, *) => fOnSizeFieldFocus(poControl, true))
    oSizeEdit.OnEvent("LoseFocus", (poControl, *) => (fOnSizeFieldFocus(poControl, false), fScheduleSizeFilter()))
}
oUi.btnMinUp.OnEvent("Click", (*) => fStepSizeField(oUi.edMinSize, 1))
oUi.btnMinDown.OnEvent("Click", (*) => fStepSizeField(oUi.edMinSize, -1))
oUi.btnMaxUp.OnEvent("Click", (*) => fStepSizeField(oUi.edMaxSize, 1))
oUi.btnMaxDown.OnEvent("Click", (*) => fStepSizeField(oUi.edMaxSize, -1))
oUi.chkDirs.OnEvent("Click", fOnShowDirs)
oUi.edShift.OnEvent("Change", fOnShiftChanged)
oUi.btnShiftHelp.OnEvent("Click", (*) => fShiftHelp())
oUi.ddlNumbers.OnEvent("Change", (*) => fSetDisplayFormat())
oUi.btnExclMenu.OnEvent("Click", fExclMenu)
oUi.btnExclHelp.OnEvent("Click", fExclHelp)
oUi.btnAdmin.OnEvent("Click", fRelaunchAdmin)
oUi.ddlLang.OnEvent("Change", (*) => fSetLanguage(oUi.ddlLang.Value = 2 ? "pt" : "en"))
oUi.cbSrc.OnEvent("LoseFocus", (*) => fEnsureVolumeDefaults(oUi.cbSrc.Text))
for oControl in [oUi.cbSrc, oUi.edDstOne, oUi.edDst]
    oControl.OnEvent("LoseFocus", (*) => SetTimer(fSaveSettings, -1))   ; by timer: never while the window is destroyed
oMainWin.OnEvent("Size", fOnSize)
oMainWin.OnEvent("DropFiles", fOnDrop)
oMainWin.OnEvent("Close", (*) => ExitApp())

fApplyLanguage()
fSetStatus(fsLoc(A_IsAdmin ? (oApp.lPrivileges ? "sbAdminPriv" : "sbAdminNoPriv") : "sbNotAdmin"))
fLoadSettings()          ; last paths and filter rules; the command line below wins
; default size: as large as fits, up to 1580 x 800; laid out hidden, then placed as last time
MonitorGetWorkArea(, &iWorkLeft, &iWorkTop, &iWorkRight, &iWorkBottom)
oMainWin.Show("Hide w" Max(1280, Min(1580, (iWorkRight - iWorkLeft) * 96 // A_ScreenDPI - 16)) " h" Max(600, Min(800, (iWorkBottom - iWorkTop) * 96 // A_ScreenDPI - 40)))
fRestoreWindowPlacement()
fScheduleRepaint(oMainWin.Hwnd)   ; first paint after the window shows
fSetupStatusVersion()
OnMessage(0x100, fOnKeyDown)    ; WM_KEYDOWN: Enter in the destination field, Delete in the history lists
OnMessage(0x202, fOnPopupClick) ; WM_LBUTTONUP in the destination history
OnMessage(0x6, fOnActivate)     ; WM_ACTIVATE: the destination history closes when it loses the focus

fParseCommandLine()
fUpdateButtonStates()
OnExit(fOnExitCleanup)
CLatestVersion.fStart(sAppName, sAppVersion, fPaintVersion)

; ----------------------------------------------------------------------------- language
; Returns the oUi text for a key in the current language, filling its {} placeholders.
;   psKey    - oStrings key, e.g. "btnScan" (unknown keys are returned as-is).
;   paParams - values for the placeholders; integers (counts, totals) get the thousands separator
;            of the selected number format, everything else is inserted as-is.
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

; Creates a drop-down list whose items are translatable; the first item starts selected.
;   psOptions  - AHK GUI options for the control (position/size), e.g. "x+5 y190 w190".
;   paItemKeys - array of oStrings keys, one per item, in display order.
foAddLocalizedList(psOptions, paItemKeys) {
    aItemTexts := []
    for sItemKey in paItemKeys
        aItemTexts.Push(fsLoc(sItemKey))
    oDropDown := oMainWin.AddDropDownList(psOptions " Choose1", aItemTexts)
    oApp.aLocalizedLists.Push([oDropDown, paItemKeys])
    return oDropDown
}

; Reads the size-unit (binary/SI) and number-format (EU/US) selectors, stores them in oApp
; and redraws every number in the window with the new format.
fSetDisplayFormat() {
    oApp.sUnitStyle := oUi.ddlUnits.Value = 2 ? "si" : "binary"
    oApp.sNumberStyle := oUi.ddlNumbers.Value = 2 ? "us" : "eu"
    fApplyLanguage()
    fSetStatus(fsLoc("sbFormat", fsFormatNumber(1234567.89, 2), fsFormatBytes(1536000000)))
}

; Creates a main-window control with a translatable text and registers it for language switches.
; The control is created with the longer of the two translations, so its automatic size fits both.
;   psControlType - AHK control type: "Text", "Button", "Checkbox"...
;   psOptions     - AHK GUI options (position/size/state), e.g. "x10 y14 w115".
;   psKey         - oStrings key of the control's text.
foAddLocalized(psControlType, psOptions, psKey) {
    sLongest := StrLen(oStrings[psKey][1]) >= StrLen(oStrings[psKey][2]) ? oStrings[psKey][1] : oStrings[psKey][2]
    oControl := oMainWin.Add(psControlType, psOptions, sLongest)
    oControl.Text := fsLoc(psKey)
    oApp.aLocalized.Push([oControl, psKey])
    return oControl
}

; Renders a stored note in the current language.
;   paNote - array [key, param1, param2, ...]; params that are oStrings keys are translated too,
;          which lets the grid be re-translated after a language switch.
fsNoteText(paNote) {
    aParams := []
    for iIndex, xParam in paNote
        if (iIndex > 1)
            aParams.Push(xParam is String && oStrings.Has(xParam) ? fsLoc(xParam) : xParam)
    return fsLoc(paNote[1], aParams*)
}

; Switches the oUi language and re-applies every text.
;   psLang - "en" or "pt".
fSetLanguage(psLang) {
    oApp.sLang := psLang
    fApplyLanguage()
    fSetStatus(fsLoc("sbLanguage"))
}

; Re-applies all texts (controls, drop-down items, grid headers, title, listing summary) and
; re-renders the rows already in the grid, using the current language and number format.
fApplyLanguage() {
    if (!oApp.lBusy && oUi.lv.GetCount()) {
        fHoldGrid(fApplyLanguage)
        return
    }
    for aPair in oApp.aLocalized
        aPair[1].Text := fsLoc(aPair[2])
    sCueText := fsLoc("sizeCueNone")
    for oSizeEdit in [oUi.edMinSize, oUi.edMaxSize]
        SendMessage(0x1501, 1, StrPtr(sCueText), oSizeEdit)   ; EM_SETCUEBANNER: grey "no limit" while empty
    sCueText := fsLoc("cueDst")
    SendMessage(0x1501, 1, StrPtr(sCueText), oUi.edDstOne)
    sCueText := fsLoc("cueShift")
    SendMessage(0x1501, 1, StrPtr(sCueText), oUi.edShift)
    for aPair in oApp.aLocalizedLists {   ; rebuilds the items keeping the selection
        oDropDown := aPair[1], iSelectedIndex := oDropDown.Value
        aItemTexts := []
        for sItemKey in aPair[2]
            aItemTexts.Push(fsLoc(sItemKey))
        oDropDown.Delete(), oDropDown.Add(aItemTexts), oDropDown.Value := iSelectedIndex
    }
    oMainWin.Title := fsLoc("appTitle") (A_IsAdmin ? fsLoc("adminTitle") : "")
    if oApp.aList.Length
        fUpdateListingInfo()
    else
        oUi.edList.Value := fsLoc("listingNone")
    if (oApp.aResults.Length && oApp.oOpts) {   ; re-translates statuses/notes already shown
        oUi.lv.Opt("-Redraw")
        Loop oUi.lv.GetCount() {
            oResult := oApp.aResults[Integer(oUi.lv.GetText(A_Index, iColumnIndex))]
            fEvaluate(oResult, oApp.oOpts)
            oUi.lv.Modify(A_Index, "", faRowFields(oResult)*)
        }
        oUi.lv.Opt("+Redraw")
    }
    fApplyColumnLayout()   ; header texts and date formats may have changed size
    fShowDisks()
}

; Title of a grid column in the current language. The columns of aDiffGroups depend on what the grid holds
; (oApp.oGroupMode): "Size (src)", "Δsize", "Size (dest)"; one column "Size (src = dest)" when
; nothing differs; only "Size" when there is nothing to compare (empty grid, or items of one side only).
;   piColumn - 1-based column number.
fsColumnTitle(piColumn) {
    sTitle := fsLoc(aColumnKeys[piColumn])
    if !(oGroup := foDiffGroupOf(piColumn))
        return sTitle
    sMode := oApp.oGroupMode[oGroup.sKey], iPart := piColumn - oGroup.iFirst + 1
    if (sMode = "diff")
        return (iPart = 2) ? fsLoc("delta_" oGroup.sKey) (flDateShifted(oGroup) ? " " fsLoc("deltaShift") : "")
            : sTitle " " fsLoc(iPart = 1 ? "partSource" : "partDest")
    return sTitle (sMode = "same" ? " " fsLoc("partSame") : "")
}

; The aDiffGroups entry a column belongs to, or "".
foDiffGroupOf(piColumn) {
    for oGroup in aDiffGroups
        if (piColumn >= oGroup.iFirst && piColumn <= oGroup.iFirst + 2)
            return oGroup
    return ""
}

; True for the date groups while the comparison in the grid was made with a time offset.
flDateShifted(poGroup) => (poGroup.sKey = "mod" || poGroup.sKey = "cre") && oApp.oOpts && oApp.oOpts.iShift

; Numbers of the visible columns, from left to right: "Type" when folders are included (without them the rows are
; files), "Symlink" when some item is a link (flSymlinksShown), "Volume" (its option) and "Destination" with more than one folder, the path, each group of aDiffGroups, compared or not (three
; columns when something differs, else one), "Content check" after the modified date while its option is on and some file
; has a different modified date, "Hard links" when a file has several.
faVisibleColumns() {
    aColumns := [1]
    if oUi.chkDirs.Value
        aColumns.Push(iKindColumn)
    if flSymlinksShown()
        aColumns.Push(iSymlinkColumn)
    if (oApp.oCompareContext && oApp.oCompareContext.aDst.Length > 1) {
        if oUi.chkVolume.Value
            aColumns.Push(iVolumeColumn)
        aColumns.Push(iDestColumn)
    }
    aColumns.Push(iPathColumn)
    for oGroup in aDiffGroups {
        aColumns.Push(oGroup.iFirst)
        if (oApp.oGroupMode[oGroup.sKey] = "diff")
            aColumns.Push(oGroup.iFirst + 1, oGroup.iFirst + 2)
        if (oGroup.sKey = "mod" && flContentShown())
            aColumns.Push(iContentColumn)
    }
    if oApp.lShowLinks
        aColumns.Push(iLinksColumn)
    aColumns.Push(iNotesColumn)
    return aColumns
}

; Tells whether the grid has the "Content check" column.
flContentShown() => oUi.chkContent.Value && oApp.lShowContent

; Tells whether the grid has the "Symlink" column.
flSymlinksShown() => !oUi.chkIgnoreFileLinks.Value && oApp.lShowSymlinks

; Takes one result into account in the modes of the groups: "one" (nothing compared yet) -> "same" -> "diff".
; Returns true when a mode, or the need of the "Symlink", "Hard links" or "Content check" column, changed.
;   poResult - evaluated record.
flAddToGroupModes(poResult) {
    lChanged := false
    for oGroup in aDiffGroups {
        xDelta := poResult.oDelta[oGroup.sKey]
        if (xDelta = "" || oApp.oGroupMode[oGroup.sKey] = "diff")
            continue
        sMode := xDelta != 0 || flDateShifted(oGroup) ? "diff" : "same"   ; with an offset, equal means different dates
        if (sMode != oApp.oGroupMode[oGroup.sKey])
            oApp.oGroupMode[oGroup.sKey] := sMode, lChanged := true
    }
    if (!oApp.lShowLinks && fiLinksOf(poResult) > 1)
        oApp.lShowLinks := true, lChanged := true
    if (!oApp.lShowContent && poResult.oDelta["mod"] && poResult.oSrc && !flIsDirType(poResult.oSrc.sKind))
        oApp.lShowContent := true, lChanged := true
    if (!oApp.lShowSymlinks && fsSymlinkText(poResult) != "")
        oApp.lShowSymlinks := true, lChanged := true
    return lChanged
}

; Hard links of the destination file of a result (0 = not counted: only files with different dates or attributes).
fiLinksOf(poResult) => poResult.oDst && poResult.oDst.HasOwnProp("iLinks") ? poResult.oDst.iLinks : 0

; Finds the modes of the groups again from the results shown.
fCountGroupModes() {
    for oGroup in aDiffGroups
        oApp.oGroupMode[oGroup.sKey] := "one"
    oApp.lShowLinks := false, oApp.lShowContent := false, oApp.lShowSymlinks := false
    for oResult in oApp.aResults
        if oResult.HasOwnProp("iRow")
            flAddToGroupModes(oResult)
}

; Shows, titles and fits the grid columns (faVisibleColumns); hidden ones have no width. The widths come from the
; content, the title and the usual text (fFitColumn), so the rows that arrive while the grid is filled live are not
; cut. Also refreshes "Group by" and, unless rows are arriving, the groups.
;   plCount - false when the modes of the groups are already right (live filling).
fApplyColumnLayout(plCount := true) {
    if (!oApp.lBusy && oUi.lv.GetCount()) {
        fHoldGrid(fApplyColumnLayout.Bind(plCount))
        return
    }
    if plCount
        fCountGroupModes()
    sModes := ""
    for sKey, sMode in oApp.oGroupMode
        sModes .= (sMode = "diff") " "
    sModes .= oUi.chkContent.Value flContentShown()
    if (sModes != oApp.sModesShown) {   ; items only in the destination: their values are in the first column of a single
        ; one; content check: in the notes while it has no column
        oApp.sModesShown := sModes, lRewrite := false
        for oResult in oApp.aResults
            if (lRewrite := !oResult.oSrc || oResult.sContent != "")
                break
        if lRewrite
            Loop oUi.lv.GetCount()
                if (!(oResult := oApp.aResults[Integer(oUi.lv.GetText(A_Index, iColumnIndex))]).oSrc || oResult.sContent != "")
                    oUi.lv.Modify(A_Index, "", faRowFields(oResult)*)
    }
    sDateSample := fsFileTimeToText(133000000000000000)   ; full date in the current format
    oSamples := Map(1, fsLoc("stMod") fsLoc("stHours", "+1"), iLinksColumn, "", iNotesColumn, "", iDestColumn, "", iVolumeColumn, "", iContentColumn, fsLoc("ctEqualHash", "SHA256")
        , iSymlinkColumn, fsLoc("linkSymlink") " " fsLoc("partDest")
        , 7, fsFormatBytes(1047552), 8, "+" fsFormatBytes(1047552), 9, fsFormatBytes(1047552), 10, sDateSample, 11, "+365d 22h 58m", 12, sDateSample
        , 14, sDateSample, 15, "+365d 22h 58m", 16, sDateSample, 17, "A H", 18, "+A -H", 19, "A H")
    oLimits := Map(iVolumeColumn, 200, iDestColumn, 420, iContentColumn, 300, iNotesColumn, 600)
    oVisible := Map()
    for iColumn in faVisibleColumns()
        oVisible[iColumn] := true
    Loop aColumnKeys.Length {
        iColumn := A_Index, iWidth := SendMessage(0x101D, iColumn - 1, 0, oUi.lv)   ; LVM_GETCOLUMNWIDTH
        if !oVisible.Has(iColumn) {
            if iWidth
                SendMessage(0x101E, iColumn - 1, 0, oUi.lv)   ; LVM_SETCOLUMNWIDTH
            continue
        }
        if (oUi.lv.GetText(0, iColumn) != (sTitle := fsColumnTitle(iColumn)))
            oUi.lv.ModifyCol(iColumn, , sTitle)
        if (iColumn = iPathColumn)   ; keeps the width given by the user
            continue
        if (iColumn = iKindColumn) {
            if !iWidth
                oUi.lv.ModifyCol(iColumn, 100)
            continue
        }
        fFitColumn(iColumn, oSamples[iColumn])
        if (oLimits.Has(iColumn) && SendMessage(0x101D, iColumn - 1, 0, oUi.lv) > (iLimit := oLimits[iColumn] * A_ScreenDPI // 96))
            SendMessage(0x101E, iColumn - 1, iLimit, oUi.lv)
    }
    fCenterDeltaTitles()
    oApp.lLayoutChanged := true, DllCall("InvalidateRect", "Ptr", oUi.lv.Hwnd, "Ptr", 0, "Int", 1)   ; or in fPaintGrid, while rows arrive
    fFillGroupList()
    if !oApp.lFilling
        fApplyGrouping()
}

; "↔" button: fits every column again, with the same widths and the same hidden columns as when the grid is filled. The
; path, which otherwise keeps the width given by the user, takes what its texts need, within the room left by the
; others (never less than its first width).
fFitAllColumns(*) {
    if oApp.lBusy
        return
    oUi.lv.Opt("-Redraw")
    try {
        fApplyColumnLayout()
        iOthers := 0
        for iColumn in faVisibleColumns() {
            if (iColumn = iPathColumn)
                continue
            if (iColumn = iKindColumn)
                fFitColumn(iColumn, "")
            iOthers += SendMessage(0x101D, iColumn - 1, 0, oUi.lv)   ; LVM_GETCOLUMNWIDTH
        }
        oRect := Buffer(16, 0), DllCall("GetClientRect", "Ptr", oUi.lv.Hwnd, "Ptr", oRect)
        fFitColumn(iPathColumn, "")
        iWidth := Max(330 * A_ScreenDPI // 96, Min(NumGet(oRect, 8, "Int") - iOthers, SendMessage(0x101D, iPathColumn - 1, 0, oUi.lv)))
        SendMessage(0x101E, iPathColumn - 1, iWidth, oUi.lv)   ; LVM_SETCOLUMNWIDTH
    } finally
        oUi.lv.Opt("+Redraw")
}

; Centers the titles of the difference columns in the header. Done after each layout, as ModifyCol aligns title and
; content together. Windows then centers the values too, whatever the alignment of the column: fDrawCell puts them back
; to the right, except in the attributes, whose columns are centered as a whole.
fCenterDeltaTitles() {
    oItem := Buffer(72, 0), NumPut("UInt", 0x4, oItem)   ; HDITEMW, HDI_FORMAT
    for oGroup in aDiffGroups {
        if !SendMessage(0x120B, oGroup.iFirst, oItem.Ptr, fhGridHeader())   ; HDM_GETITEMW (0-based: the second column of the group)
            continue
        iFormat := NumGet(oItem, 28, "Int")
        if ((iFormat & 0x3) != 0x2)   ; HDF_JUSTIFYMASK, HDF_CENTER
            NumPut("Int", iFormat & ~0x3 | 0x2, oItem, 28), SendMessage(0x120C, oGroup.iFirst, oItem.Ptr, fhGridHeader())   ; HDM_SETITEMW
    }
}

; Sets a grid column to the largest of: its content, its header and a sample of the text it will show.
; The sample keeps the column wide enough while the grid is empty or still being filled live (otherwise
; it would shrink to the header and cut the rows that arrive later).
;   piColumn - 1-based column number; psSample - typical (widest) cell text for that column.
; With many rows only some of them, evenly spread, are measured: Windows measures all of them at every call, which
; froze the window for a long time when most files of several destinations were different.
fFitColumn(piColumn, psSample) {
    iHeaderWidth := SendMessage(0x1057, 0, StrPtr(oUi.lv.GetText(0, piColumn)), oUi.lv) + 24 * A_ScreenDPI // 96   ; never cut with "..."
    if ((iRows := oUi.lv.GetCount()) > 300) {
        iContentWidth := 0
        Loop 300
            iContentWidth := Max(iContentWidth, SendMessage(0x1057, 0, StrPtr(oUi.lv.GetText((A_Index - 1) * (iRows - 1) // 299 + 1, piColumn)), oUi.lv))
        iContentWidth += (piColumn = 1 ? 34 : 14) * A_ScreenDPI // 96   ; cell padding; the first column has the check box
        if (piColumn = iPathColumn)
            iContentWidth += foSmallIcons().iRoom
    } else {
        oUi.lv.ModifyCol(piColumn, "Auto")      ; fits the content
        iContentWidth := SendMessage(0x101D, piColumn - 1, 0, oUi.lv) + (piColumn = iPathColumn ? foSmallIcons().iRoom : 0)   ; LVM_GETCOLUMNWIDTH
        oUi.lv.ModifyCol(piColumn, "AutoHdr")   ; fits the header
        iHeaderWidth := Max(iHeaderWidth, SendMessage(0x101D, piColumn - 1, 0, oUi.lv))
    }
    iSampleWidth := SendMessage(0x1057, 0, StrPtr(psSample), oUi.lv) + 12   ; LVM_GETSTRINGWIDTHW + cell padding
    ; LVM_SETCOLUMNWIDTH takes real pixels (ModifyCol would rescale a number by the screen DPI)
    SendMessage(0x101E, piColumn - 1, Max(iContentWidth, iHeaderWidth, iSampleWidth), oUi.lv)
}

; ----------------------------------------------------------------------------- layout / GUI events
; Main window "Size" event: repositions/resizes the controls to the new client size.
;   poGuiObj - the window; piMinMax - -1 when minimized (nothing to do); piWidth/piHeight - client size in px.
fOnSize(poGuiObj, piMinMax, piWidth, piHeight) {
    if (piMinMax = -1)
        return
    oApp.iClientWidth := piWidth, oApp.iClientHeight := piHeight
    iEditWidth := piWidth - 388 - 340   ; 340: right-hand column
    iButtonX := 130 + iEditWidth + 5
    for oEditControl in [oUi.cbSrc, oUi.edList]
        oEditControl.Move(, , iEditWidth)
    for oEditControl in [oUi.edDstOne, oUi.edDst]
        oEditControl.Move(, , iEditWidth - 20)
    oUi.btnDstHistory.Move(130 + iEditWidth - 20)
    oUi.btnSrc.Move(iButtonX), oUi.btnScan.Move(iButtonX + 63)
    oUi.btnLoad.Move(iButtonX, , 72), oUi.btnExport.Move(iButtonX + 77, , 72), oUi.btnCancel.Move(iButtonX + 154, , 89)
    oUi.btnDst.Move(iButtonX), oUi.btnDstAdd.Move(iButtonX + 32), oUi.btnCompare.Move(iButtonX + 63), oUi.chkNotify.Move(iButtonX + 63)
    for aPlace in oUi.aRightColumn
        aPlace[1].Move(piWidth - 340 + aPlace[2])
    oUi.edExcl.Move(, , , iExclHeight + iGridTop - iGridTopBase)
    for oControl in [oUi.chkFollowDir, oUi.chkFollowFile, oUi.chkIgnoreOutside, oUi.chkIgnoreFileLinks, oUi.chkOnline]
        oControl.Move(piWidth - 340 - 245)
    oUi.btnFit.Move(piWidth - 10 - 30)
    iFootY := piHeight - 23 - 30               ; bottom strip, above the status bar
    iButtonY := iFootY - 36
    oUi.lv.Move(, iGridTop, piWidth - 20), oApp.iGridRoom := iButtonY - iGridTop - 6
    fSnapGridHeight(true)
    for oButton in [oUi.btnAll, oUi.btnNone, oUi.btnDates, oUi.btnToggle, oUi.btnApply, oUi.btnApplyRev]
        oButton.Move(, iButtonY)
    ; from the corner to the left: language, number format, size units, history limit, administrator
    iRight := piWidth - 10
    for aPart in [[oUi.ddlLang, 95], [oUi.ddlNumbers, 110], [oUi.ddlUnits, 150], [oUi.ddlHistory, 136], [oUi.btnAdmin, 230]]
        aPart[1].Move(iRight - aPart[2], iFootY), iRight -= aPart[2] + 6
    SetTimer(fShowDisks, -50)   ; the drives shown depend on the room
    fLayoutStatusParts(piWidth)
    fScheduleRepaint(poGuiObj.Hwnd)   ; clear leftover fragments of moved controls
}

; Gives the grid the largest height, within its room in the window (oApp.iGridRoom), that shows a whole number of rows:
; the scrolling goes row by row and none is cut at the bottom. The title row and the horizontal scroll bar, when shown,
; are left out of the count. Called on each resize and when the horizontal scroll bar comes or goes. With groups the
; height depends on what is in view: fAlignGrid finds it, as well as the start of the list after any scrolling.
;   plResized - the window changed its size.
fSnapGridHeight(plResized := false) {
    if !oApp.oStripes.Count {
        if (iHeight := fiSnappedGridHeight())
            fSetGridHeight(iHeight)
    } else if plResized   ; the grid follows the window at once and is adjusted when it stops
        fSetGridHeight(Round(oApp.iGridRoom * A_ScreenDPI / 96))
    SetTimer(fAlignGrid, -80)
}

; Changes the height of the grid, in real pixels, when it is another one.
fSetGridHeight(piHeight) {
    oSize := foWindowSize(oUi.lv.Hwnd)
    if (piHeight != oSize.iHeight)   ; NOMOVE | NOZORDER | NOACTIVATE
        DllCall("SetWindowPos", "Ptr", oUi.lv.Hwnd, "Ptr", 0, "Int", 0, "Int", 0, "Int", oSize.iWidth, "Int", piHeight, "UInt", 0x16)
}

; Height for the grid, in real pixels (0 = not known yet).
fiSnappedGridHeight() {
    ; height of a row: of the first one, or the difference that one more row makes while the grid is empty
    oRect := Buffer(16, 0)
    if (oUi.lv.GetCount() && SendMessage(0x100E, 0, oRect.Ptr, oUi.lv))   ; LVM_GETITEMRECT, LVIR_BOUNDS
        iRow := NumGet(oRect, 12, "Int") - NumGet(oRect, 4, "Int")
    else   ; LVM_APPROXIMATEVIEWRECT
        iRow := (SendMessage(0x1040, 2, -1, oUi.lv) >> 16 & 0xFFFF) - (SendMessage(0x1040, 1, -1, oUi.lv) >> 16 & 0xFFFF)
    iRoom := Round(oApp.iGridRoom * A_ScreenDPI / 96)
    if (iRow < 1 || iRoom < 1)
        return 0
    DllCall("GetClientRect", "Ptr", oUi.lv.Hwnd, "Ptr", oRect)   ; borders, scroll bar and titles: not for rows
    iTitles := foWindowSize(fhGridHeader()).iHeight
    iFixed := foWindowSize(oUi.lv.Hwnd).iHeight - NumGet(oRect, 12, "Int") + iTitles
    if (iRoom - iFixed < iRow)
        return iRoom
    return iFixed + (iRoom - iFixed) // iRow * iRow
}

; The grid once it stopped moving: scrolls the few pixels that put a whole row, or a group title, right under the titles
; of the columns, always in the direction of the last movement, and moves the bottom of the grid to the end of the last
; whole row. It is for groups: Windows then scrolls by pixels, not by rows. Otherwise it finds everything in place. Waits
; while an operation runs and while the mouse is held (scroll bar being dragged): another height would move the scroll bar under the pointer.
fAlignGrid() {
    static iLastPosition := 0, sLastState := ""
    if (!oUi.lv.GetCount() || DllCall("IsIconic", "Ptr", oMainWin.Hwnd))
        return
    if (oApp.lBusy || DllCall("GetCapture", "Ptr")) {   ; busy: the rows may be changing groups
        SetTimer(fAlignGrid, -200)
        return
    }
    if !oApp.oStripes.Count
        oApp.iGroupPitch := oUi.lv.GetCount() > 1 ? fiRowTop(1) - fiRowTop(0) : 0
    if (oApp.iGroupPitch < 1)
        return
    hGrid := oUi.lv.Hwnd, oRect := Buffer(16, 0), DllCall("GetClientRect", "Ptr", hGrid, "Ptr", oRect)
    iBottom := NumGet(oRect, 12, "Int"), iFixed := foWindowSize(hGrid).iHeight - iBottom   ; borders and scroll bar
    iTitles := foWindowSize(fhGridHeader()).iHeight, iRoom := Round(oApp.iGridRoom * A_ScreenDPI / 96) - iFixed   ; as a client height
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
        SendMessage(0xB, 1, 0, hGrid), DllCall("RedrawWindow", "Ptr", hGrid, "Ptr", 0, "Ptr", 0, "UInt", 0x105)
    }
    if !lDone {
        DllCall("GetClientRect", "Ptr", hGrid, "Ptr", oRect), iPosition := DllCall("GetScrollPos", "Ptr", hGrid, "Int", 1)
        sLastState := iPosition " " NumGet(oRect, 12, "Int") " " iRoom " " fiGroupedEnd() " " (iPosition ? fiGroupedEdge(iTitles, lUp ? -1 : 1) - iTitles : 0)
    }
    iLastPosition := iPosition
}

; Top of a row in client pixels of the grid, also out of view.
;   piRow - 0-based row.
fiRowTop(piRow) {
    oRect := Buffer(16, 0), SendMessage(0x100E, piRow, oRect.Ptr, oUi.lv)   ; LVM_GETITEMRECT, LVIR_BOUNDS
    return NumGet(oRect, 4, "Int")
}

; Groups from top to bottom; a list without groups counts as one, with no title.
faGridAreas() => oApp.oStripes.Count ? oApp.aGroupIds : [""]

; Where the list ends, in client pixels of the grid (groups).
fiGroupedEnd() {
    oArea := foGroupArea(faGridAreas()[-1])
    return oArea.iRows ? oArea.iFirst + oArea.iRows * oApp.iGroupPitch : oArea.iBottom
}

; The edge nearest to a height of the grid, in client pixels: the start of a row or of a group title, or, with plEnds,
; the end of a row or of a collapsed group.
;   piY - the height; piDirection - 1 = at it or below, -1 = at it or above.
fiGroupedEdge(piY, piDirection, plEnds := false) {
    aIds := faGridAreas(), iLow := 1, iHigh := aIds.Length   ; last group that starts at piY or above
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
;   piGroup - group id, "" = the list without groups.
foGroupArea(piGroup) {
    if (piGroup = "") {
        iFirst := fiRowTop(0), iRows := oUi.lv.GetCount()
        return {iTop: iFirst, iBottom: iFirst + iRows * oApp.iGroupPitch, iFirst: iFirst, iRows: iRows}
    }
    oRect := Buffer(16, 0), SendMessage(0x1062, piGroup, oRect.Ptr, oUi.lv)   ; LVM_GETGROUPRECT, LVGGR_GROUP: title and rows
    oArea := {iTop: NumGet(oRect, 4, "Int"), iBottom: NumGet(oRect, 12, "Int"), iFirst: 0, iRows: 0}
    if !(SendMessage(0x105C, piGroup, 0x1, oUi.lv) & 0x1)   ; LVM_GETGROUPSTATE, LVGS_COLLAPSED
        oArea.iFirst := fiRowTop(oApp.oGroupRows[piGroup].iFirst), oArea.iRows := oApp.oGroupRows[piGroup].iRows
    return oArea
}

; Size of a window or control in real pixels: {iWidth, iHeight}.
foWindowSize(phWindow) {
    oRect := Buffer(16, 0), DllCall("GetWindowRect", "Ptr", phWindow, "Ptr", oRect)
    return {iWidth: NumGet(oRect, 8, "Int") - NumGet(oRect, 0, "Int"), iHeight: NumGet(oRect, 12, "Int") - NumGet(oRect, 4, "Int")}
}

; ----------------------------------------------------------------------------- repaint after resize
; Repaints a whole window (frame and every child control) a moment after its last size change, so moved
; buttons and labels leave no stale fragments behind (seen after maximize/restore, mostly over RDP).
; Debounced per window: each call restarts a 60 ms one-shot timer, so a drag-resize repaints once when it
; pauses. Only that window is repainted, never the whole screen.
;   piHwnd - the window's handle (Gui.Hwnd).
fScheduleRepaint(piHwnd) {
    static mTimers := Map()
    if !mTimers.Has(piHwnd)
        mTimers[piHwnd] := fRepaintWindow.Bind(piHwnd)
    SetTimer(mTimers[piHwnd], -60)
}

; Timer target of fScheduleRepaint: RedrawWindow with RDW_INVALIDATE|RDW_ERASE|RDW_ALLCHILDREN|
; RDW_UPDATENOW|RDW_FRAME (0x585). Skipped when the window is gone, hidden or minimized.
;   piHwnd - the window's handle.
fRepaintWindow(piHwnd) {
    if !DllCall("IsWindow", "Ptr", piHwnd) || !DllCall("IsWindowVisible", "Ptr", piHwnd) || DllCall("IsIconic", "Ptr", piHwnd)
        return
    DllCall("RedrawWindow", "Ptr", piHwnd, "Ptr", 0, "Ptr", 0, "UInt", 0x585)
}

; Main window "DropFiles" event. On the destination field: all the folders become destinations (they are added
; when it already has several). Elsewhere: 1st folder = source, the others = destinations (the "⇅" button swaps
; them). A file: loaded as a listing.
;   poGuiObj - the window; poDroppedOn - control under the mouse ("" if none);
;   paFileList - array of full paths; piPosX/piPosY - drop position (unused).
fOnDrop(poGuiObj, poDroppedOn, paFileList, piPosX, piPosY) {
    if oApp.lBusy
        return
    aDroppedFolders := [], aDroppedFiles := []
    for sDroppedPath in paFileList {
        if InStr(FileExist(sDroppedPath), "D")
            aDroppedFolders.Push(sDroppedPath)
        else
            aDroppedFiles.Push(sDroppedPath)
    }
    wTargetHwnd := IsObject(poDroppedOn) ? poDroppedOn.Hwnd : 0
    if (aDroppedFolders.Length && (wTargetHwnd = oUi.edDst.Hwnd || wTargetHwnd = oUi.edDstOne.Hwnd)) {
        aFolders := oApp.lDstMulti ? faDstFolders() : []
        aFolders.Push(aDroppedFolders*)
        fSetDstFolders(aFolders)
    } else if aDroppedFolders.Length
        fSetPaths(aDroppedFolders.RemoveAt(1), aDroppedFolders)
    if (aDroppedFiles.Length)
        fLoadListingFile(aDroppedFiles[1])
}

; Enables the Windows folder autocomplete (same as the Run dialog) on a path field.
;   phEdit - handle of a single-line edit field. Returns true on success.
flEnablePathAutoComplete(phEdit) {
    static iComReady := DllCall("ole32\CoInitialize", "Ptr", 0)   ; requires COM on the oUi thread
    return DllCall("shlwapi\SHAutoComplete", "Ptr", phEdit, "UInt", 0x20 | 0x10000000, "Int") = 0
}

; Fills the source and/or destination fields; an empty value leaves that field unchanged.
;   psSrcPath - folder as typed by the user (any form accepted by fsNormalizeRoot); paDstPaths - array of folders.
fSetPaths(psSrcPath, paDstPaths) {
    if (psSrcPath != "")
        fSetSrcText(psSrcPath), fEnsureVolumeDefaults(psSrcPath)
    if paDstPaths.Length
        fSetDstFolders(paDstPaths)
    fUpdateButtonStates()
}

; "⇅" button: swaps the source and destination fields (useful when drag and drop or the
; command line delivered them in the opposite order). Disabled with several destinations.
fSwapPaths(*) {
    aFolders := faDstFolders()
    if (aFolders.Length > 1)
        return
    sPreviousSrc := Trim(oUi.cbSrc.Text)
    fSetSrcText(aFolders.Length ? aFolders[1] : "")
    fSetDstFolders(sPreviousSrc = "" ? [] : [sPreviousSrc])
    fEnsureVolumeDefaults(oUi.cbSrc.Text)
    fUpdateButtonStates()
}

; Reads the command line (A_Args): "/src <folder>", "/dst <folder>" (once per destination), "/restore <state.ini>";
; without switches the 1st folder is the source, the others destinations and a file is loaded as a
; listing. This is also what happens when folders are dropped onto the script icon in Explorer.
fParseCommandLine() {
    sStateFile := "", sSrcPath := "", aDstPaths := [], aPositionalFolders := [], sListingFile := ""
    iArgumentIndex := 1
    while (iArgumentIndex <= A_Args.Length) {
        sArgument := A_Args[iArgumentIndex]
        lHasValue := iArgumentIndex < A_Args.Length
        if (sArgument = "/restore" && lHasValue)
            sStateFile := A_Args[++iArgumentIndex]
        else if (sArgument = "/src" && lHasValue)
            sSrcPath := fsCleanArgumentPath(A_Args[++iArgumentIndex])
        else if (sArgument = "/dst" && lHasValue)
            aDstPaths.Push(fsCleanArgumentPath(A_Args[++iArgumentIndex]))
        else if InStr(FileExist(fsCleanArgumentPath(sArgument)), "D")
            aPositionalFolders.Push(fsCleanArgumentPath(sArgument))
        else if FileExist(sArgument)
            sListingFile := sArgument
        iArgumentIndex++
    }
    if (sStateFile != "")
        fRestoreState(sStateFile)
    if (sListingFile != "")
        fLoadListingFile(sListingFile)
    if (sSrcPath = "" && aPositionalFolders.Length >= 1)
        sSrcPath := aPositionalFolders[1]
    if !aDstPaths.Length
        for sFolder in aPositionalFolders
            if (A_Index > 1)
                aDstPaths.Push(sFolder)
    fSetPaths(sSrcPath, aDstPaths)
}

; Cleans a path received on the command line and returns it.
; Undoes the "\." added by fsQuoteArgument ("C:\." -> "C:\") and fixes drive roots received as D:"
; (a trailing backslash that escaped the closing quote).
;   psPath - one command-line argument.
fsCleanArgumentPath(psPath) {
    if (SubStr(psPath, -2) = "\.")
        return SubStr(psPath, 1, -1)
    if (SubStr(psPath, -1) = '"') {
        psPath := RTrim(psPath, '"')
        return SubStr(psPath, -1) = "\" ? psPath : psPath "\"
    }
    return psPath
}

; Opens the folder picker and returns the chosen folder ("" = canceled).
;   psCurrent - folder in the field. It is shown selected (scrolled into view, not expanded); a folder that no
;               longer exists starts at its nearest existing parent; an empty field (or no existing parent)
;               starts at "This PC", expanded to show the drives.
;   psPrompt  - text shown in the picker.
fsPickFolder(psCurrent, psPrompt) {
    global iPickerExpandTries, iPickerReachedAt, sPickerTargetName
    oMainWin.Opt("+OwnDialogs")   ; dialogs opened here are modal to the main window
    sStartPath := fsNearestExistingFolder(psCurrent)
    iPickerExpandTries := 0, iPickerReachedAt := 0
    if (sStartPath = "") {
        sStartPath := sThisPcClsid
        sPickerTargetName := ""   ; "" = "This PC" mode (expand it)
    } else {
        sPickerTargetName := fsShellDisplayName(sStartPath)   ; tree text of the folder to show
        if (sPickerTargetName = "")
            sPickerTargetName := "?"   ; unknown name: just bring the selection into view
    }
    SetTimer(fExpandPickerThisPc, 100)   ; runs while the picker is open
    ; "*" = initial selection only: the tree root stays the Desktop
    sChosen := DirSelect("*" sStartPath, 3, psPrompt)
    SetTimer(fExpandPickerThisPc, 0)
    return sChosen
}

; "..." button of the source.
fBrowseSource() {
    sChosen := fsPickFolder(oUi.cbSrc.Text, fsLoc("pickSource"))
    if (sChosen != "")
        fSetSrcText(sChosen)
    fUpdateButtonStates()
}

; "..." button of the destination: replaces the folder of the line with the caret. "+": adds one more folder.
fBrowseDst(plAdd) {
    aLines := StrSplit(fsDstText(), "`n", "`r")
    iLine := !oApp.lDstMulti ? 1 : SendMessage(0xC9, -1, 0, oUi.edDst) + 1   ; EM_LINEFROMCHAR: line of the caret
    if !aLines.Length
        aLines.Push("")
    iLine := Min(iLine, aLines.Length)
    sChosen := fsPickFolder(aLines[iLine], fsLoc(plAdd ? "pickDestMore" : "pickDest"))
    if (sChosen = "")
        return
    if plAdd
        aLines.Push(sChosen)
    else
        aLines[iLine] := sChosen
    fSetDstFolders(aLines)
    fUpdateButtonStates()
}

; ----------------------------------------------------------------------------- destination field
; One folder: single-line field (edDstOne), where Windows suggests folders while typing. Enter there turns it into
; the multi-line field (edDst) in the same place, one folder per line, which grows with its lines.

; Text of the destination field, as typed.
fsDstText() => oApp.lDstMulti ? oUi.edDst.Value : oUi.edDstOne.Value

; Destination folders typed, without empty and repeated lines.
faDstFolders() => faFolderList(StrSplit(fsDstText(), ["`n", "|"], " `t`r`""))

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

; Fills the destination field.
;   paFolders - array of folders; more than one brings up the multi-line field.
fSetDstFolders(paFolders) {
    aFolders := faFolderList(paFolders)
    lMulti := aFolders.Length > 1
    if lMulti
        oUi.edDst.Value := fsJoinArray(aFolders, "`r`n")
    else
        oUi.edDstOne.Value := aFolders.Length ? aFolders[1] : ""
    fShowDstField(lMulti)
    fOnPathTyped()
}

; Shows the single-line or the multi-line destination field.
fShowDstField(plMulti) {
    oApp.lDstMulti := plMulti
    oUi.edDst.Visible := plMulti, oUi.edDstOne.Visible := !plMulti
    fLayoutDst()
}

; Gives the destination field the height of its lines (10 at most, then it scrolls), moves everything under it and
; makes the window taller by the same amount, as FastCopy does (never beyond the screen; a maximized window keeps
; its size and the grid gives the room). With fewer lines the window goes back.
fLayoutDst() {
    iLines := oApp.lDstMulti ? Max(2, Min(10, SendMessage(0xBA, 0, 0, oUi.edDst))) : 1   ; EM_GETLINECOUNT
    if (iLines = oApp.iDstLines)
        return
    oApp.iDstLines := iLines
    iHeight := iLines = 1 ? 23 : 8 + Ceil(iLines * foTextSize(oUi.edDst, "Ag").iHeight * 96 / A_ScreenDPI)
    oUi.edDst.Move(, , , iHeight)
    for aEntry in aBelowDst
        aEntry[1].Move(, aEntry[2] + iHeight - 23)
    global iGridTop
    iOldTop := iGridTop, iGridTop := iGridTopBase + iHeight - 23
    if !oApp.HasOwnProp("iClientHeight")
        return
    if !WinGetMinMax(oMainWin) {
        iChange := Round((iGridTop - iOldTop) * A_ScreenDPI / 96)
        WinGetPos(, &iTop, , &iWindowHeight, oMainWin)
        oInfo := Buffer(40, 0), NumPut("UInt", 40, oInfo)   ; MONITORINFO: rcWork
        DllCall("GetMonitorInfoW", "Ptr", DllCall("MonitorFromWindow", "Ptr", oMainWin.Hwnd, "UInt", 2, "Ptr"), "Ptr", oInfo)
        iWorkTop := NumGet(oInfo, 24, "Int"), iWorkBottom := NumGet(oInfo, 32, "Int")
        if (iChange > 0)
            iChange := Max(0, Min(iChange, iWorkBottom - iWorkTop - iWindowHeight))
        else
            iChange := Max(iChange, -oApp.iDstGrown)   ; only what was added
        oApp.iDstGrown += iChange
        if (iChange > 0 && iTop + iWindowHeight + iChange > iWorkBottom)
            iTop := iWorkBottom - iWindowHeight - iChange
        if iChange
            WinMove(, iTop, , iWindowHeight + iChange, oMainWin)
    }
    oMainWin.GetClientPos(, , &iClientWidth, &iClientHeight)
    fOnSize(oMainWin, 0, iClientWidth, iClientHeight)
}

; Enter (or a paste with several lines) in the single-line field: continues in the multi-line one.
;   psInsert - text to put in the place of the selection.
fExpandDst(psInsert) {
    iStart := 0, iEnd := 0
    DllCall("SendMessageW", "Ptr", oUi.edDstOne.Hwnd, "UInt", 0xB0, "UInt*", &iStart, "UInt*", &iEnd)   ; EM_GETSEL
    sText := oUi.edDstOne.Value
    sBefore := SubStr(sText, 1, iStart) psInsert
    oUi.edDst.Value := sBefore SubStr(sText, iEnd + 1)
    fShowDstField(true)
    oUi.edDst.Focus()
    SendMessage(0xB1, StrLen(sBefore), StrLen(sBefore), oUi.edDst)   ; EM_SETSEL: caret
    fOnPathTyped()
}

; A moment after the multi-line field loses the focus: drops empty and repeated lines, and goes back to one line
; when one folder is left. Not while a mouse button is down (the controls would move under the click) nor on the
; way to the buttons of the field, which use its lines as they are.
fTidyDst() {
    if (!oApp.lDstMulti || oApp.lBusy)
        return
    if GetKeyState("LButton", "P") {
        SetTimer(fTidyDst, -250)
        return
    }
    hFocus := DllCall("GetFocus", "Ptr")
    for oControl in [oUi.edDst, oUi.btnDst, oUi.btnDstAdd, oUi.btnDstHistory]
        if (hFocus = oControl.Hwnd)
            return
    aFolders := faDstFolders()
    if (aFolders.Length < 2 || fsJoinArray(aFolders, "`r`n") != RegExReplace(oUi.edDst.Value, "\r?\n", "`r`n"))
        fSetDstFolders(aFolders)
}

; ----------------------------------------------------------------------------- folder history
; As in ArchiveRepacker. Source: the list of the field holds the last folders scanned, newest first. Destination:
; "▼" opens the last sets of destination folders compared; one entry holds one or more folders, separated by "|"
; (which no path can have). Kept in the INI, sections SourceHistory and DestinationHistory; read again before
; each change, because several windows may be running. The limit is the "Last N paths" list of the bottom strip.

; Handle of the edit field inside the source combo box.
fhSrcEdit() {
    static hEdit := DllCall("FindWindowExW", "Ptr", oUi.cbSrc.Hwnd, "Ptr", 0, "Str", "Edit", "Ptr", 0, "Ptr")
    return hEdit
}

; Writes a path in the source field (it does not have to be in the list).
fSetSrcText(psPath) {
    SendMessage(0x14E, -1, 0, oUi.cbSrc)   ; CB_SETCURSEL: nothing selected
    DllCall("SetWindowTextW", "Ptr", oUi.cbSrc.Hwnd, "Str", psPath)
    SetTimer(fShowDisks, -350), SetTimer(fSaveSettings, -250)
    oApp.sSrcTyped := psPath   ; text to go back to when the list is closed without choosing
}

flSrcListOpen() => SendMessage(0x157, 0, 0, oUi.cbSrc) != 0   ; CB_GETDROPPEDSTATE

; The text of the source changed. While the list is open nothing is checked: walking through it would touch the
; disk (or an absent network share) at every path.
fSourceChanged() {
    if flSrcListOpen()
        return
    oApp.sSrcTyped := oUi.cbSrc.Text
    fOnPathTyped()
}

; Highest number of entries kept in each history, as chosen in the bottom strip.
fiHistoryLimit() => (oUi.ddlHistory.Value - 1) * 10

; Reads both histories from the INI.
fLoadHistory() {
    for aPart in [["aSrcHistory", "SourceHistory"], ["aDstHistory", "DestinationHistory"]] {
        aEntries := []
        try sSection := IniRead(sSettingsFile, aPart[2])
        catch
            sSection := ""
        Loop Parse sSection, "`n", "`r"
            if ((iEqual := InStr(A_LoopField, "=")) && (sEntry := Trim(SubStr(A_LoopField, iEqual + 1))) != "")
                aEntries.Push(sEntry)
        oApp.%aPart[1]% := aEntries
    }
}

; Changes a history: reads it again, applies the change and writes it, one window at a time (mutex).
;   psWhich - "src" or "dst"; psEntry - entry to put on top, or to remove when plRemove is true.
fChangeHistory(psWhich, psEntry, plRemove) {
    hMutex := DllCall("CreateMutexW", "Ptr", 0, "Int", false, "Str", "TimestampSync_history", "Ptr")
    if hMutex
        DllCall("WaitForSingleObject", "Ptr", hMutex, "UInt", 2000)
    try {
        fLoadHistory()
        aNew := plRemove ? [] : [psEntry]
        for sEntry in (psWhich = "src" ? oApp.aSrcHistory : oApp.aDstHistory)
            if (sEntry != psEntry)   ; case-insensitive, like Windows
                aNew.Push(sEntry)
        while (!plRemove && aNew.Length > fiHistoryLimit())   ; entries over the limit are only hidden until the next one is added
            aNew.Pop()
        oApp.%psWhich = "src" ? "aSrcHistory" : "aDstHistory"% := aNew
        sSection := psWhich = "src" ? "SourceHistory" : "DestinationHistory", sPairs := ""
        for sEntry in aNew
            sPairs .= (A_Index > 1 ? "`n" : "") A_Index "=" sEntry
        if (sPairs = "")
            IniDelete(sSettingsFile, sSection)
        else
            IniWrite(sPairs, sSettingsFile, sSection)
    } catch OSError {
        ; read-only folder: the history lasts as long as the window
    } finally {
        if hMutex
            DllCall("ReleaseMutex", "Ptr", hMutex), DllCall("CloseHandle", "Ptr", hMutex)
    }
}

; Puts a scanned folder, or the destination folders compared, on top of its history.
;   psEntry - normalized folder(s), separated by "|" (a drive comes without its backslash).
fAddToHistory(psWhich, psEntry) {
    aFolders := StrSplit(psEntry, "|")
    for iPosition, sFolder in aFolders
        if (SubStr(sFolder, -1) = ":")
            aFolders[iPosition] := sFolder "\"
    fChangeHistory(psWhich, fsJoinArray(aFolders, "|"), false)
    if (psWhich = "src")
        fFillSrcHistory()
}

; Fills the list of the source field with the newest folders, keeping the text of the field.
fFillSrcHistory() {
    sText := oUi.cbSrc.Text
    aShown := []
    for sPath in oApp.aSrcHistory
        if (A_Index <= fiHistoryLimit())
            aShown.Push(sPath)
    oUi.cbSrc.Delete()
    oUi.cbSrc.Add(aShown)
    fSetSrcText(sText)
}

; The source list opened: entries of the other windows included, as wide as its longest path (up to the right
; edge of the window), hint in the status bar.
fOnSrcListOpen(*) {
    oApp.lSrcListOpen := true, oApp.lSrcListCanceled := false
    fLoadHistory()
    fFillSrcHistory()
    iWidest := 0
    for sPath in oApp.aSrcHistory
        iWidest := Max(iWidest, fiTextPixels(oUi.cbSrc, sPath))
    oBox := Buffer(16, 0), oWindow := Buffer(16, 0)
    DllCall("GetWindowRect", "Ptr", oUi.cbSrc.Hwnd, "Ptr", oBox), DllCall("GetWindowRect", "Ptr", oMainWin.Hwnd, "Ptr", oWindow)
    SendMessage(0x160, Min(iWidest + 30, NumGet(oWindow, 8, "Int") - NumGet(oBox, 0, "Int") - 12), 0, oUi.cbSrc)   ; CB_SETDROPPEDWIDTH
    if oApp.aSrcHistory.Length
        fSetStatus(fsLoc("sbHistory"))
    SetTimer(fKeepTypedSource, -1)
}

; Windows completes the text with the first path of the list that starts like it when the list opens: puts back
; what was typed.
fKeepTypedSource() {
    if (oUi.cbSrc.Text !== oApp.sSrcTyped)
        fSetSrcText(oApp.sSrcTyped)
}

; List closed without choosing (Esc, click elsewhere): the field gets back the text it had when it opened.
; Windows also sends this without an open list, e.g. when the field loses the focus: ignored then.
fOnSrcListCancel(*) {
    if oApp.lSrcListOpen
        oApp.lSrcListCanceled := true
}

fOnSrcListClosed(*) {
    oApp.lSrcListOpen := false
    if oApp.lSrcListCanceled
        fKeepTypedSource()
    SetTimer(fSourceChanged, -1)
}

; "▼" button of the destination field: list of the last sets of destination folders, under the field.
fOpenDstHistory(*) {
    if (A_TickCount - oApp.iPopupClosed < 250)   ; this click has just closed it
        return
    fLoadHistory()
    aEntries := []
    for sEntry in oApp.aDstHistory
        if (A_Index <= fiHistoryLimit())
            aEntries.Push(sEntry)
    if !aEntries.Length {
        fSetStatus(fsLoc("historyEmpty"))
        return
    }
    fCloseDstPopup()
    aTexts := [], iWidest := 0
    for sEntry in aEntries {
        aFolders := StrSplit(sEntry, "|")
        aTexts.Push((aFolders.Length > 1 ? fsLoc("historySet", aFolders.Length) : "") fsJoinArray(aFolders, "   |   "))
        iWidest := Max(iWidest, fiTextPixels(oUi.edDstOne, aTexts[A_Index]))
    }
    oField := Buffer(16, 0), oWindow := Buffer(16, 0)
    DllCall("GetWindowRect", "Ptr", (oApp.lDstMulti ? oUi.edDst : oUi.edDstOne).Hwnd, "Ptr", oField)
    DllCall("GetWindowRect", "Ptr", oMainWin.Hwnd, "Ptr", oWindow)
    iLeft := NumGet(oField, 0, "Int"), fScale := A_ScreenDPI / 96
    iFieldWidth := NumGet(oField, 8, "Int") - iLeft + Round(20 * fScale)
    iWidth := Max(iFieldWidth, Min(iWidest + Round(30 * fScale), NumGet(oWindow, 8, "Int") - iLeft - 12))
    oPopup := Gui("-Caption +Border +ToolWindow -DPIScale +Owner" oMainWin.Hwnd)
    oPopup.MarginX := 0, oPopup.MarginY := 0
    oPopup.SetFont("s9", "Segoe UI")
    oPopup.oList := oPopup.AddListBox("x0 y0 w" iWidth " r" Min(15, aTexts.Length) " -E0x200 +0x100 Choose1", aTexts)   ; LBS_NOINTEGRALHEIGHT
    oPopup.aEntries := aEntries
    oPopup.OnEvent("Escape", (*) => fCloseDstPopup())
    oApp.oDstPopup := oPopup
    oPopup.Show("AutoSize x" iLeft " y" NumGet(oField, 12, "Int"))
    fSetStatus(fsLoc("sbHistory"))
}

fCloseDstPopup() {
    if !oApp.oDstPopup
        return
    oPopup := oApp.oDstPopup, oApp.oDstPopup := "", oApp.iPopupClosed := A_TickCount
    oPopup.Destroy()
}

; Puts the highlighted entry of the destination history in the field, one folder per line.
fChooseDst() {
    if (!oApp.oDstPopup || !(iItem := oApp.oDstPopup.oList.Value))
        return
    aFolders := StrSplit(oApp.oDstPopup.aEntries[iItem], "|")
    fCloseDstPopup()
    fSetDstFolders(aFolders)
    fUpdateButtonStates()
}

; WM_ACTIVATE: the destination history closes when another window becomes active.
fOnActivate(pwParam, plParam, piMsg, phWnd) {
    if (oApp.oDstPopup && phWnd = oApp.oDstPopup.Hwnd && !(pwParam & 0xFFFF))
        SetTimer(fCloseDstPopup, -1)
}

; WM_LBUTTONUP: a click on an entry of the destination history chooses it.
fOnPopupClick(pwParam, plParam, piMsg, phWnd) {
    if (oApp.oDstPopup && phWnd = oApp.oDstPopup.oList.Hwnd
        && !(SendMessage(0x1A9, 0, plParam, oApp.oDstPopup.oList) >> 16))   ; LB_ITEMFROMPOINT: high word 1 = outside the items
        SetTimer(fChooseDst, -1)
}

; WM_KEYDOWN: Enter in the destination field and in its history; Shift+Delete or Ctrl+Delete in the lists.
fOnKeyDown(pwParam, plParam, piMsg, phWnd) {
    if (phWnd = oUi.edDstOne.Hwnd) {
        if (pwParam = 0x0D) {   ; Enter: one more line
            if (Trim(oUi.edDstOne.Value) != "")
                SetTimer(fExpandDst.Bind("`r`n"), -1)
            return 0
        }
        if (pwParam = 0x56 && GetKeyState("Ctrl") && !GetKeyState("Alt")) {   ; Ctrl+V: a list of folders
            sPasted := RegExReplace(Trim(A_Clipboard, " `t`r`n"), "\R", "`r`n")
            if InStr(sPasted, "`n") {
                SetTimer(fExpandDst.Bind(sPasted), -1)
                return 0
            }
        }
        return
    }
    if (oApp.oDstPopup && phWnd = oApp.oDstPopup.oList.Hwnd) {
        if (pwParam = 0x0D)
            SetTimer(fChooseDst, -1)
        else if (pwParam = 0x2E && (GetKeyState("Shift") || GetKeyState("Ctrl")))
            SetTimer(fRemoveDstEntry, -1)
        else
            return
        return 0
    }
    if (pwParam = 0x2E && phWnd = fhSrcEdit() && flSrcListOpen() && (GetKeyState("Shift") || GetKeyState("Ctrl"))) {
        SetTimer(fRemoveSrcEntry, -1)
        return 0
    }
}

; Removes the highlighted path of the open source list and highlights the next one.
fRemoveSrcEntry() {
    iItem := SendMessage(0x147, 0, 0, oUi.cbSrc) << 32 >> 32   ; CB_GETCURSEL (0-based, -1 = none)
    if (iItem < 0 || iItem >= oApp.aSrcHistory.Length)
        return
    sRemoved := oApp.aSrcHistory[iItem + 1]
    fChangeHistory("src", sRemoved, true)
    iLeft := SendMessage(0x144, iItem, 0, oUi.cbSrc) << 32 >> 32   ; CB_DELETESTRING: items left
    if (iLeft > 0)
        SendMessage(0x14E, Min(iItem, iLeft - 1), 0, oUi.cbSrc)   ; CB_SETCURSEL
    fSetStatus(fsLoc("sbHistoryRemoved", sRemoved))
}

; Removes the highlighted entry of the destination history.
fRemoveDstEntry() {
    if (!(oPopup := oApp.oDstPopup) || !(iItem := oPopup.oList.Value))
        return
    sRemoved := oPopup.aEntries.RemoveAt(iItem)
    fChangeHistory("dst", sRemoved, true)
    oPopup.oList.Delete(iItem)
    if oPopup.aEntries.Length
        oPopup.oList.Choose(Min(iItem, oPopup.aEntries.Length))
    else
        fCloseDstPopup()
    fSetStatus(fsLoc("sbHistoryRemoved", StrReplace(sRemoved, "|", " | ")))
}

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

fiTextPixels(poControl, psText) => foTextSize(poControl, psText).iWidth

; Tooltips of the drives and of the buttons of the destination field; they go away when the pointer leaves.
;   phWnd - control under the pointer.
fUpdateControlTip(phWnd) {
    if (phWnd = oApp.hTip)
        return
    sTip := phWnd = oUi.btnDiskTest.Hwnd ? fsLoc("tipDiskTest") : phWnd = oUi.btnDstAdd.Hwnd ? fsLoc("tipDstAdd")
        : phWnd = oUi.btnDstHistory.Hwnd ? fsLoc("tipDstHistory") : phWnd = oUi.edShift.Hwnd ? fsLoc("tipShift", fsShiftNow())
        : phWnd = oUi.edMinSize.Hwnd || phWnd = oUi.edMaxSize.Hwnd ? fsLoc("tipSize") : phWnd = oUi.edJobsMax.Hwnd ? fsLoc("tipJobs")
        : phWnd = oUi.btnFit.Hwnd ? fsLoc("tipFitColumns") : phWnd = oUi.btnExclMenu.Hwnd ? fsLoc("tipExclMenu") : phWnd = fhGridHeader() ? fsHeaderTip() : ""
    for oLabel in oUi.aDiskLabels
        if (phWnd = oLabel.Hwnd && oLabel.HasOwnProp("sTip"))
            sTip := oLabel.sTip
    if (sTip = "")
        return
    oApp.hTip := phWnd
    ToolTip(sTip, , , 18)
    SetTimer(fHideControlTip, 250)
}

fHideControlTip() {
    oPoint := Buffer(8, 0), DllCall("GetCursorPos", "Ptr", oPoint)
    if (DllCall("WindowFromPoint", "Int64", NumGet(oPoint, "Int64"), "Ptr") = oApp.hTip && (oApp.hTip != fhGridHeader() || fsHeaderTip() != ""))
        return
    ToolTip(, , , 18)
    oApp.hTip := 0
    SetTimer(fHideControlTip, 0)
}

fhGridHeader() => SendMessage(0x101F, 0, 0, oUi.lv)   ; LVM_GETHEADER

; Explanation of the difference column whose title is under the pointer ("" = another one).
fsHeaderTip() {
    oHit := Buffer(16, 0), DllCall("GetCursorPos", "Ptr", oHit), DllCall("ScreenToClient", "Ptr", fhGridHeader(), "Ptr", oHit)
    iColumn := SendMessage(0x1206, 0, oHit.Ptr, fhGridHeader()) << 32 >> 32   ; HDM_HITTEST: item, or -1
    if !(oGroup := foDiffGroupOf(iColumn + 1)) || iColumn != oGroup.iFirst
        return ""
    return fsLoc(flDateShifted(oGroup) ? "tipDiffShift" : oGroup.sTip)
}


; Returns the folder of a path when it exists, otherwise its nearest existing parent folder ("" when the
; text is empty or nothing on its way up exists). Long paths are checked with the \\?\ prefix.
;   psPath - path typed or picked in a field.
fsNearestExistingFolder(psPath) {
    sPath := RTrim(Trim(psPath), "\/")
    if (sPath = "")
        return ""
    if (SubStr(sPath, 2) = ":")
        sPath .= "\"   ; drive root
    Loop {
        if (DirExist(sPath) || (StrLen(sPath) > 240 && SubStr(sPath, 1, 4) != "\\?\" && DirExist(fsLongPath(sPath))))
            return sPath
        SplitPath(sPath, , &sParent)
        sParent := RTrim(sParent, "\")
        if (SubStr(sParent, 2) = ":")
            sParent .= "\"
        if (sParent = "" || sParent = sPath || sParent = RTrim(sPath, "\"))
            return ""
        sPath := sParent
    }
}

; Returns the name the shell shows for a folder (e.g. "Downloads", "Data (D:)"), or "".
;   psPath - existing folder.
fsShellDisplayName(psPath) {
    oInfo := Buffer(A_PtrSize + 8 + 2 * 260 + 2 * 80, 0)   ; SHFILEINFOW
    if !DllCall("Shell32\SHGetFileInfoW", "Str", psPath, "UInt", 0, "Ptr", oInfo, "UInt", oInfo.Size, "UInt", 0x200, "UPtr")   ; SHGFI_DISPLAYNAME
        return ""
    return StrGet(oInfo.Ptr + A_PtrSize + 8, 260)
}

; Timer while the folder picker is open (about 3 s at most).
;   "This PC" mode (sPickerTargetName = ""): once "This PC" is the selected tree item, expands it so the
;   drives show at once.
;   Folder mode: once the folder from the field is the selected item, collapses it (shown inside its
;   parent, not expanded) and scrolls it into view, for a few ticks (the picker may still expand it). The picker selects it but leaves the tree scrolled
;   to the top, so a folder deep in the tree (e.g. Downloads) looked like a start at the Desktop. On the
;   last try the current selection is scrolled into view anyway.
fExpandPickerThisPc() {
    global iPickerExpandTries, iPickerReachedAt
    static sThisPcName := ""
    if (sThisPcName = "")
        try sThisPcName := ComObject("Shell.Application").NameSpace(17).Title   ; 17 = ssfDRIVES (localized name)
    lLastTry := ++iPickerExpandTries >= 30
    if (iPickerExpandTries > 30) {
        SetTimer(, 0)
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
    sItemText := fsTreeItemText(hTree, hItem)
    if (sPickerTargetName = "") {
        if (sThisPcName != "" && sItemText != sThisPcName)
            return   ; the picker has not selected "This PC" yet
        SendMessage(0x1102, 2, hItem, hTree)   ; TVM_EXPAND, TVE_EXPAND
    } else {
        lReached := sPickerTargetName = "?" ? SendMessage(0x110A, 3, hItem, hTree) != 0   ; TVGN_PARENT: past the root
            : sItemText = sPickerTargetName
        if (iPickerReachedAt && !lReached) {   ; the user moved to another folder: leave the tree alone
            SetTimer(, 0)
            return
        }
        if (!lLastTry && !lReached)
            return   ; the picker has not reached the folder yet
        if (lReached) {
            SendMessage(0x1102, 1, hItem, hTree)   ; TVM_EXPAND, TVE_COLLAPSE: shown inside its parent
            SendMessage(0x1114, 0, hItem, hTree)   ; TVM_ENSUREVISIBLE
            ; the picker may still expand the item while it fills the tree: repeat for a few ticks
            if !iPickerReachedAt
                iPickerReachedAt := iPickerExpandTries
            if (!lLastTry && iPickerExpandTries - iPickerReachedAt < 4)
                return
            SetTimer(, 0)
            return
        }
    }
    SendMessage(0x1114, 0, hItem, hTree)   ; TVM_ENSUREVISIBLE
    SetTimer(, 0)
}

; Returns the text of a tree view item (the tree belongs to this process).
;   phTree - SysTreeView32 handle; phItem - item handle.
fsTreeItemText(phTree, phItem) {
    oItem := Buffer(16 + 6 * A_PtrSize, 0), oText := Buffer(2 * 260, 0)
    NumPut("UInt", 0x11, oItem, 0)                          ; TVIF_TEXT | TVIF_HANDLE
    NumPut("Ptr", phItem, oItem, A_PtrSize)                 ; hItem
    NumPut("Ptr", oText.Ptr, oItem, 8 + 2 * A_PtrSize)      ; pszText
    NumPut("Int", 260, oItem, 8 + 3 * A_PtrSize)            ; cchTextMax
    if !SendMessage(0x113E, 0, oItem, phTree)               ; TVM_GETITEMW
        return ""
    return StrGet(NumGet(oItem, 8 + 2 * A_PtrSize, "Ptr"))
}

; Shows a message in the status bar.
fSetStatus(psMessage) => oUi.statusBar.SetText(" " psMessage, 1)

; ----------------------------------------------------------------------------- status bar: version
; The last part of the status bar holds the version number, right-aligned. Over its text: tooltip "name
; version — date"; a click there copies the same text. The size grip (bottom-right corner) never counts.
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
; grip (right-aligned text in the last part would end under the grip and show only "1.").
;   piWidth - client width in GUI units (as the Size event gives it).
fLayoutStatusParts(piWidth) {
    fScale := A_ScreenDPI / 96
    iVersion := Round((fiStatusTextWidth(sAppVersion) + 16) / fScale)
    iGrip := Round((DllCall("GetSystemMetrics", "Int", 2) + 4) / fScale)   ; SM_CXVSCROLL: the size grip
    oUi.statusBar.SetParts(Max(50, piWidth - iVersion - iGrip), iVersion)   ; 3rd part: empty, under the size grip
    fPaintVersion()
}

; Width in pixels of a text in the status bar's font.
fiStatusTextWidth(psText) {
    hWnd := oUi.statusBar.Hwnd
    hFont := SendMessage(0x31, 0, 0, hWnd)   ; WM_GETFONT
    hDC := DllCall("GetDC", "Ptr", hWnd, "Ptr")
    hOld := DllCall("SelectObject", "Ptr", hDC, "Ptr", hFont, "Ptr")
    oSize := Buffer(8, 0)
    DllCall("GetTextExtentPoint32W", "Ptr", hDC, "Str", psText, "Int", StrLen(psText), "Ptr", oSize)
    DllCall("SelectObject", "Ptr", hDC, "Ptr", hOld)
    DllCall("ReleaseDC", "Ptr", hWnd, "Ptr", hDC)
    return NumGet(oSize, 0, "Int")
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
    else
        fUpdateControlTip(phWnd)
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

; Enables/disables every input control around long operations (only Cancel stays active).
;   plBusy - true while scanning/comparing/applying, false afterwards.
fSetBusy(plBusy) {
    oApp.lBusy := plBusy
    oUi.lv.Opt(plBusy ? "+NoSort" : "-NoSort")   ; the operations keep row numbers: no row may move
    if plBusy
        CDiskTest.fStop()   ; a drive test would disturb the operation (and the other way round)
    for oControl in [oUi.cbSrc, oUi.edDst, oUi.edDstOne, oUi.btnDstHistory, oUi.btnDstAdd, oUi.btnSrc, oUi.btnSwap, oUi.btnScan, oUi.btnLoad, oUi.btnExport, oUi.btnDst, oUi.btnCompare, oUi.btnAll, oUi.btnNone
                  , oUi.btnDates, oUi.btnApply, oUi.btnApplyRev, oUi.btnExportRes, oUi.btnFit, oUi.chkFollowDir, oUi.chkFollowFile, oUi.chkIgnoreOutside, oUi.chkIgnoreFileLinks, oUi.chkDirs
                  , oUi.chkExtras, oUi.chkMissing, oUi.chkVolume, oUi.chkMod, oUi.chkCre, oUi.chkAttr, oUi.edShift, oUi.btnShiftHelp, oUi.edExcl, oUi.btnExclMenu, oUi.ddlGroup
                  , oUi.btnExclHelp, oUi.chkOnline, oUi.chkContent, oUi.ddlHash, oUi.btnAdmin, oUi.ddlLang, oUi.ddlUnits, oUi.ddlNumbers, oUi.ddlHardlinks
                  , oUi.edMinSize, oUi.edMaxSize, oUi.btnMinUp, oUi.btnMinDown, oUi.btnMaxUp, oUi.btnMaxDown, oUi.btnToggle, oUi.btnSizeSwap
                  , oUi.ddlHistory, oUi.ddlJobs, oUi.edJobsMax, oUi.ddlOrder, oUi.btnDiskTest, oUi.chkNotify]
        oControl.Enabled := !plBusy
    oUi.btnCancel.Enabled := plBusy
    if !plBusy {
        CTaskbarProgress.fClear(oMainWin.Hwnd)
        fUpdateButtonStates()   ; action buttons only where their requirements are met
        SetTimer(fShowDisks, -300)
        if (oApp.xPendingAction && !oApp.lRefreshing) {   ; button clicked while the size filter was being applied
            xAction := oApp.xPendingAction, oApp.xPendingAction := ""
            SetTimer(xAction, -1)
        }
    }
}

; Runs a function that goes through the rows of the grid by their position, with the grid held still: a click on a
; column title in the middle of it would sort the rows, and groups or checks would land on the wrong ones. Short lists:
; nothing else runs until it ends. Long ones: the window is busy meanwhile, as in the other operations (fSetBusy).
; Inside an operation it is already so.
;   pfAction - the function, called without parameters.
fHoldGrid(pfAction) {
    if oApp.lBusy {
        pfAction()
        return
    }
    if (oApp.aResults.Length <= 2000) {
        xCritical := A_IsCritical, oApp.lBusy := true
        Critical(-1)   ; not even the messages of the window are read
        try pfAction()
        finally
            oApp.lBusy := false, Critical(xCritical)
        return
    }
    hFocus := DllCall("GetFocus", "Ptr")   ; a disabled control loses the focus
    fSetBusy(true)
    try pfAction()
    finally {
        fSetBusy(false)
        if (hFocus && !DllCall("GetFocus", "Ptr") && WinActive("ahk_id " oMainWin.Hwnd) && DllCall("IsWindowEnabled", "Ptr", hFocus))
            DllCall("SetFocus", "Ptr", hFocus, "Ptr")
    }
}

; First line of every operation: true when it must not start because another one is running. Only one runs at a
; time: they share the grid, the results and the comparison, and AutoHotkey lets a click interrupt the function
; that is running (1.18.x: a scan cleared the comparison that the size filter was still using). The size filter
; is applied by itself (timer), so a button clicked meanwhile is not lost: it stops the filter and runs next.
;   pfAction - the function of the button.
flBusyFor(pfAction) {
    if !oApp.lBusy
        return false
    if oApp.lRefreshing
        oApp.xPendingAction := pfAction, oApp.lCancel := true
    return true
}

; Enables each action button only when its requirements are met, instead of showing a message box:
;   Scan    - the source field holds an existing folder;
;   Export  - there is a listing (scanned or loaded);
;   Compare - there is a listing, the destination field holds an existing folder, and the offset is valid
;             (an invalid size is reported by the click: the fields are not checked while being typed);
;   Apply   - there is a comparison made with the offset now in the field, at least one row is checked and at
;             least one date kind, or "Attributes", is checked;
;   Apply in reverse - same, and the source folder was reachable at the comparison;
;   also "Export results..." (rows),
;   "Toggle selected" (selected rows), size "⇄" (exactly one size field filled).
; Does nothing while an operation runs (fSetBusy keeps everything disabled then) or while many rows are being
; checked at once (lBulkCheck: one ItemCheck event per row would probe the folders every time).
fUpdateButtonStates(*) {
    if (oApp.lBusy || oApp.lBulkCheck)
        return
    lHasListing := oApp.aList.Length > 0
    lSourceIsFolder := flIsExistingFolder(oUi.cbSrc.Text)
    oUi.btnScan.Enabled := lSourceIsFolder
    oUi.btnExport.Enabled := lHasListing
    aFolders := faDstFolders(), lDestination := false
    for sFolder in aFolders
        if (lDestination := flIsExistingFolder(sFolder))
            break   ; one is enough: comparing asks about the missing ones
    oUi.btnCompare.Enabled := lHasListing && lDestination && fiShiftSeconds() != ""
    oUi.btnSwap.Enabled := aFolders.Length <= 1
    oUi.chkFollowFile.Enabled := !oUi.chkIgnoreFileLinks.Value   ; nothing to follow
    oUi.chkNotify.Enabled := oUi.chkVolume.Enabled := aFolders.Length > 1
    oUi.btnApply.Enabled := oApp.aResults.Length > 0 && fiShiftSeconds() == oApp.oOpts.iShift && oUi.lv.GetNext(0, "C") > 0 && (oUi.chkMod.Value || oUi.chkCre.Value || oUi.chkAttr.Value)
    oUi.btnApplyRev.Enabled := oUi.btnApply.Enabled && oApp.oCompareContext && oApp.oCompareContext.lSrcReachable
    oUi.btnExportRes.Enabled := oUi.lv.GetCount() > 0
    oUi.btnToggle.Enabled := oUi.lv.GetNext(0) > 0
    fUpdateSizeSwapButton()
}

; Tells whether a path typed in a field is an existing folder (same rules as fsNormalizeRoot).
;   psPath - path as typed.
flIsExistingFolder(psPath) {
    sIgnoredError := ""
    return fsNormalizeRoot(psPath, &sIgnoredError) != ""
}

; Path fields: re-checks the buttons 300 ms after the last keystroke, so a slow (e.g. network) path is
; not probed on every key. The settings are saved before that: a drive that does not answer can freeze the window.
fOnPathTyped(*) => (SetTimer(fSaveSettings, -250), SetTimer(fUpdateButtonStates, -300), SetTimer(fShowDisks, -350))

; Shows progress in the status bar, at most every 150 ms so it does not slow the work down.
;   psLabel - operation name (already translated); piCount - items processed so far;
;   psRelPath - relative path of the current item (shortened from the left when long);
;   piTotal - number of items, for the progress on the taskbar (0 = unknown).
fShowProgress(psLabel, piCount, psRelPath, piTotal := 0) {
    if (A_TickCount - oApp.iLastTick < 150)
        return
    oApp.iLastTick := A_TickCount
    if piTotal
        CTaskbarProgress.fSet(oMainWin.Hwnd, piCount, piTotal)
    fSetStatus(fsLoc("progressItems", psLabel, piCount, StrLen(psRelPath) > 140 ? "…" SubStr(psRelPath, -139) : psRelPath))
}

; Empties the grid and the result list, and forgets the comparison kept for size-filter changes.
fClearResults() {
    oApp.aResults := []
    oApp.aCompareCandidates := [], oApp.oCompareContext := ""
    oApp.oComparedKeys := Map(), oApp.oComparedKeys.CaseSense := false   ; items already compared (fsResultKey)
    oApp.oResultByRel := Map(), oApp.oResultByRel.CaseSense := false     ; listed result of each item (fsResultKey)
    oUi.lv.Delete()
    fApplyColumnLayout()
    fUpdateButtonStates()
}

; ----------------------------------------------------------------------------- 1. scan source
; "1. Scan source" button: scans the source folder with the current exclusions and options, keeps
; the listing in memory (oApp.aList/oApp.oMeta) and writes the temporary listing to %TEMP%.
fDoScan(*) {
    if flBusyFor(fDoScan)
        return
    oMainWin.Opt("+OwnDialogs")   ; dialogs opened here are modal to the main window
    fSaveSettings()   ; before touching the drive: not lost if it freezes
    sSrcRoot := fsNormalizeRoot(oUi.cbSrc.Text, &sErrorText)
    if (sSrcRoot = "")
        return
    fSetBusy(true)
    SetTimer(fOnSizeFilterChanged, 0)   ; the new size is read below
    aErrors := []
    try {
        fEnsureVolumeDefaults(sSrcRoot)
        fAddToHistory("src", sSrcRoot)
        lFollowDir := oUi.chkFollowDir.Value, lFollowFile := oUi.chkFollowFile.Value, lIncludeOnline := oUi.chkOnline.Value
        lIgnoreOutside := oUi.chkIgnoreOutside.Value, lIgnoreFileLinks := oUi.chkIgnoreFileLinks.Value
        oApp.lCancel := false
        iStartTick := A_TickCount
        CTaskbarProgress.fBusy(oMainWin.Hwnd)   ; no total yet
        try {
            aRuleLines := faRuleLines()
            aScanned := faScanTree(sSrcRoot, lFollowDir, lFollowFile, aErrors, fsLoc("scanning"), (oScanRules := foParseRules(aRuleLines)).aExclude, lIncludeOnline, oScanRules.aInclude, lIgnoreOutside, lIgnoreFileLinks)
        } catch as oCaught {
            CTaskbarProgress.fClear(oMainWin.Hwnd)
            MsgBox(fsLoc("errScan", oCaught.Message, oCaught.What, String(oCaught.Line), oCaught.Extra != "" ? "`n" oCaught.Extra : ""), fsLoc("appTitle"), "Iconx")
            return
        }
        if (oApp.lCancel) {
            fSetStatus(fsLoc("scanCanceled"))
            return
        }
        oApp.aList := aScanned
        oApp.oMeta := Map("TimestampSync", 1, "root", sSrcRoot, "date", FormatTime(, "yyyy-MM-dd HH:mm:ss")
            , "computer", A_ComputerName, "followDirLinks", lFollowDir, "followFileLinks", lFollowFile
            , "rules", fsJoinArray(aRuleLines, "|"), "exclude", fsJoinArray(faExclusionPatterns(aRuleLines), "|")
            , "includeOnline", lIncludeOnline, "ignoreOutsideLinks", lIgnoreOutside, "outsideLinks", fsJoinArray(oApp.aScanOutside, "|")
            , "ignoreFileLinks", lIgnoreFileLinks, "fileLinks", fsJoinArray(oApp.aScanFileLinks, "|"))
        fClearResults()
        oFilter := foReadSizeFilter()   ; a size typed just before the click: in force from now on
        if oFilter.lOk
            oApp.iMinBytes := oFilter.iMinBytes, oApp.iMaxBytes := oFilter.iMaxBytes
        fUpdateListingInfo()
        sTempMessage := ""
        try fSaveListing(sTempList, oApp.aList, oApp.oMeta)
        catch as oCaught
            sTempMessage := fsLoc("tempFailed", oCaught.Message)
        else
            sTempMessage := fsLoc("tempSaved", sTempList)
        fSaveSettings()
        fSetStatus(fsLoc("scanDone", aScanned.Length, fsFormatNumber((A_TickCount - iStartTick) / 1000, 1), oApp.iScanExcluded
            , (oApp.iScanOnlineExcluded ? fsLoc("scanOnlineSkipped", oApp.iScanOnlineExcluded) : "")
            . (oApp.aScanOutside.Length ? fsLoc("scanOutsideSkipped", oApp.aScanOutside.Length) : "")
            . (oApp.aScanFileLinks.Length ? fsLoc("scanFileLinksSkipped", oApp.aScanFileLinks.Length) : "")) sTempMessage fsSaveWarning())
    } finally {
        fSetBusy(false)
        SetTimer(fOnSizeFilterChanged, -100)   ; scan canceled: a new size still applies to the previous comparison
    }
    fShowErrors(aErrors, fsLoc("errsSource"))
}

; Shows up to 20 read errors collected during a scan in a message box.
;   paErrors - array of strings ("relative path — system message"); psTitle - first line of the box.
fShowErrors(paErrors, psTitle) {
    oMainWin.Opt("+OwnDialogs")   ; dialogs opened here are modal to the main window
    if !paErrors.Length
        return
    sMessage := ""
    for sErrorLine in paErrors {
        if (A_Index > 20) {
            sMessage .= "`n" fsLoc("andMore", paErrors.Length - 20)
            break
        }
        sMessage .= "`n• " sErrorLine
    }
    MsgBox(psTitle " (" paErrors.Length "):" sMessage, fsLoc("appTitle"), "Icon!")
}

; Refreshes the listing summary field (counts per type, items excluded by the current rules,
; source root and scan date).
fUpdateListingInfo() {
    oKindCounts := Map()
    for oEntry in oApp.aList
        oKindCounts[oEntry.sKind] := oKindCounts.Get(oEntry.sKind, 0) + 1
    faFilterList(oApp.aList, foParseRules(faRuleLines()), oUi.chkOnline.Value)
    oUi.edList.Value := fsLoc("listingInfo", oApp.aList.Length, oKindCounts.Get("F", 0), oKindCounts.Get("D", 0)
        , oKindCounts.Get("LF", 0), oKindCounts.Get("LD", 0) + oKindCounts.Get("J", 0)
        , oApp.iLastExcluded ? fsLoc("listingExcl", oApp.iLastExcluded) : ""
        , oApp.oMeta.Get("root", "?"), oApp.oMeta.Get("date", "?"))
}

; Scans a root folder recursively and returns the array of entries (see foEntryFromFindData).
;   psRoot          - normalized root folder (fsNormalizeRoot output, no \\?\ prefix).
;   plFollowDir     - true to descend into folder symlinks/junctions (with cycle detection).
;   plFollowFile    - true to store the target size for file symlinks.
;   paErrors        - array that receives read errors (strings).
;   psLabel         - progress label shown in the status bar.
;   paRules         - exclusion rules (aExclude of foParseRules); includes are applied later by faFilterList.
;   plIncludeOnline - false to skip online-only (cloud placeholder) files.
;   paIncludes      - include rules (aInclude of foParseRules): folders where none of them can match are
;                     neither listed nor entered (see flFolderMayHoldIncludes).
;   plIgnoreOutside - true to leave out the links that lead out of psRoot; their relative paths go to
;                     oApp.aScanOutside.
;   plIgnoreFileLinks - true to leave out the file symlinks; their relative paths go to oApp.aScanFileLinks.
faScanTree(psRoot, plFollowDir, plFollowFile, paErrors, psLabel, paRules, plIncludeOnline := true, paIncludes := "", plIgnoreOutside := false, plIgnoreFileLinks := false) {
    aCollected := []
    oAncestors := Map()
    oApp.aScanRules := paRules, oApp.iScanExcluded := 0, oApp.lScanOnline := plIncludeOnline, oApp.iScanOnlineExcluded := 0
    oApp.aScanIncludes := IsObject(paIncludes) ? paIncludes : []
    oApp.lScanIgnoreOutside := plIgnoreOutside, oApp.aScanOutside := []
    oApp.lScanIgnoreFileLinks := plIgnoreFileLinks, oApp.aScanFileLinks := []
    oApp.sScanRoot := psRoot, oApp.sScanRealRoot := plIgnoreOutside ? foLinkTarget(psRoot).sRealPath : ""
    if (plFollowDir) {
        sRootId := fsGetObjectId(fsApiPath(psRoot))
        if (sRootId != "")
            oAncestors[sRootId] := true
    }
    oApp.iLastTick := 0
    fScanDir(fsLongPath(psRoot), "", aCollected, oAncestors, plFollowDir, plFollowFile, paErrors, psLabel)
    return aCollected
}

; Lists one folder (FindFirstFileExW on the \\?\ path), applies the exclusions and the online-only
; filter, appends the entries and recurses into subfolders (and folder links when followDir is on,
; skipping cycles).
;   psDirLong   - folder path in long form (fsLongPath output); psRelDir - its path relative to the root ("" = root).
;   paCollected - array that receives the entries; poAncestors - Map of object ids of the folders being
;               scanned (cycle detection); other parameters as in faScanTree.
fScanDir(psDirLong, psRelDir, paCollected, poAncestors, plFollowDir, plFollowFile, paErrors, psLabel) {
    oFindData := Buffer(592, 0)  ; WIN32_FIND_DATAW
    hFindHandle := DllCall("FindFirstFileExW", "Str", psDirLong "\*", "Int", 1, "Ptr", oFindData, "Int", 0, "Ptr", 0, "UInt", 2, "Ptr")
    if (hFindHandle = -1) {
        iLastError := A_LastError
        if (iLastError != 2 && iLastError != 18)
            paErrors.Push((psRelDir = "" ? fsLoc("rootLabel") : psRelDir) " — " OSError(iLastError).Message)
        return
    }
    aSubdirs := []
    try {
        loop {
            if (oApp.lCancel)
                break
            sName := StrGet(oFindData.Ptr + 44, 260, "UTF-16")
            if (sName != "." && sName != "..") {
                sRelPath := psRelDir = "" ? sName : psRelDir "\" sName
                iAttributes := NumGet(oFindData, 0, "UInt")
                if (oApp.aScanRules.Length && flMatchesAnyRule(sRelPath, sName, iAttributes & 0x10, oApp.aScanRules)) {
                    oApp.iScanExcluded++   ; excluded: not listed and (if a folder) not entered
                } else if ((iAttributes & 0x10) && !flFolderMayHoldIncludes(sRelPath, oApp.aScanIncludes)) {
                    oApp.iScanExcluded++   ; no include can match in it (anchored includes): not listed, not entered
                } else if (!oApp.lScanOnline && !(iAttributes & 0x10) && flIsOnlineOnly(iAttributes)) {
                    oApp.iScanOnlineExcluded++
                } else if (oApp.lScanIgnoreFileLinks && !(iAttributes & 0x10) && flIsLinkData(oFindData)) {
                    oApp.aScanFileLinks.Push(sRelPath)
                } else if (oApp.lScanIgnoreOutside && flIsLinkData(oFindData) && flLeadsOutside(oApp.sScanRoot "\" sRelPath)) {
                    oApp.aScanOutside.Push(sRelPath)
                } else {
                    sFullLong := psDirLong "\" sName
                    oEntry := foEntryFromFindData(oFindData, sRelPath, sFullLong, plFollowFile)
                    paCollected.Push(oEntry)
                    if (oEntry.sKind = "D" || (plFollowDir && flIsDirType(oEntry.sKind)))
                        aSubdirs.Push([oEntry, sFullLong])
                    fShowProgress(psLabel, paCollected.Length, sRelPath)
                }
            }
        } until !DllCall("FindNextFileW", "Ptr", hFindHandle, "Ptr", oFindData)
    } finally {
        DllCall("FindClose", "Ptr", hFindHandle)
    }
    for aPending in aSubdirs {
        if (oApp.lCancel)
            return
        oEntry := aPending[1], sFullLong := aPending[2], sObjectId := ""
        if (plFollowDir) {
            sObjectId := fsGetObjectId(sFullLong)   ; follows the link: identifies the real target
            if (sObjectId = "") {
                if (oEntry.sKind != "D") {
                    oEntry.aNote := ["noteLinkNotFollowed"]
                    paErrors.Push(fsLoc("errLinkTarget", oEntry.sRel))
                    continue
                }
            } else if (poAncestors.Has(sObjectId)) {
                oEntry.aNote := ["noteCycle"]
                continue
            } else
                poAncestors[sObjectId] := true
        }
        fScanDir(sFullLong, oEntry.sRel, paCollected, poAncestors, plFollowDir, plFollowFile, paErrors, psLabel)
        if (sObjectId != "")
            poAncestors.Delete(sObjectId)
    }
}

; Tells whether a WIN32_FIND_DATAW buffer holds a symbolic link (also a WSL one) or a junction.
flIsLinkData(poFindData) {
    iReparseTag := (NumGet(poFindData, 0, "UInt") & 0x400) ? NumGet(poFindData, 36, "UInt") : 0
    return iReparseTag = 0xA0000003 || iReparseTag = 0xA000000C || iReparseTag = 0xA000001D
}

; Converts a WIN32_FIND_DATAW buffer into a listing entry and returns it:
; {sKind: "F"/"D"/"LF"/"LD"/"J", sRel, iSize, tCreatedFiletime, tModifiedFiletime (FILETIME integers), iAttr, iTag, aNote}.
;   poFindData   - Buffer(592) filled by FindFirstFileExW/FindNextFileW.
;   psRelPath    - path relative to the root; psFullLong - full long path (used to read the target size).
;   plFollowFile - true to replace a file symlink's size by its target's size.
foEntryFromFindData(poFindData, psRelPath, psFullLong, plFollowFile) {
    iAttributes := NumGet(poFindData, 0, "UInt")
    iReparseTag := (iAttributes & 0x400) ? NumGet(poFindData, 36, "UInt") : 0
    lIsDir := !!(iAttributes & 0x10)
    ; MOUNT_POINT (junction), SYMLINK, LX_SYMLINK (WSL)
    lIsLink := (iReparseTag = 0xA0000003 || iReparseTag = 0xA000000C || iReparseTag = 0xA000001D)
    sKind := lIsDir ? (iReparseTag = 0xA0000003 ? "J" : lIsLink ? "LD" : "D") : (lIsLink ? "LF" : "F")
    iSize := lIsDir ? 0 : (NumGet(poFindData, 28, "UInt") << 32) | NumGet(poFindData, 32, "UInt")
    oEntry := {sKind: sKind, sRel: psRelPath, iSize: iSize, tCreatedFiletime: NumGet(poFindData, 4, "Int64"), tModifiedFiletime: NumGet(poFindData, 20, "Int64")
        , iAttr: iAttributes, iTag: iReparseTag, aNote: ""}
    if (sKind = "LF" && plFollowFile) {
        iTargetBytes := fiTargetSize(psFullLong)
        if (iTargetBytes < 0)
            oEntry.iSize := -1, oEntry.aNote := ["noteSymlinkTarget"]
        else
            oEntry.iSize := iTargetBytes
    }
    return oEntry
}

; ----------------------------------------------------------------------------- listing: save / load
; Writes a listing to a UTF-8 TSV file: "#key<TAB>value" metadata lines, a "#cols" line and one
; line per entry (kind, rel, size, ctime, mtime, attr, tag).
;   psPath - output file; paEntries - array of entries; poMeta - Map of metadata (root, date, options...).
fSaveListing(psPath, paEntries, poMeta) {
    hOutFile := FileOpen(psPath, "w`n", "UTF-8")
    for sMetaKey, xMetaValue in poMeta
        hOutFile.WriteLine("#" sMetaKey "`t" xMetaValue)
    hOutFile.WriteLine("#cols`ttype`trel`tsize`tctime`tmtime`tattr`ttag")
    for oEntry in paEntries
        hOutFile.WriteLine(oEntry.sKind "`t" oEntry.sRel "`t" oEntry.iSize "`t" oEntry.tCreatedFiletime "`t" oEntry.tModifiedFiletime "`t" oEntry.iAttr "`t" oEntry.iTag)
    hOutFile.Close()
}

; "Export..." button: saves the current listing (already filtered by the current filter rules and
; online-only option) to a file chosen by the user.
fDoExport(*) {
    oMainWin.Opt("+OwnDialogs")   ; dialogs opened here are modal to the main window
    if !oApp.aList.Length {
        return
    }
    sTargetFile := FileSelect("S16", fsLoc("listingFileName") FormatTime(, "yyyyMMdd_HHmmss") ".tsv", fsLoc("exportListingTitle"), fsLoc("listingFilter"))
    if (sTargetFile = "")
        return
    ; after the name is chosen: plain .tsv or compressed? The choice starts on the typed extension.
    sPlainFile := fsListingPlainName(sTargetFile)
    sFormat := fsAskListingFormat(fsCompressedFormat(sTargetFile))
    if (sFormat = "")
        return
    lCompressed := sFormat != "tsv"
    sFinalFile := sPlainFile (lCompressed ? "." sFormat : "")
    ; the save dialog only confirmed the name typed there
    if (sFinalFile != sTargetFile && FileExist(sFinalFile)
        && MsgBox(fsLoc("askOverwrite", sFinalFile), fsLoc("appTitle"), "YesNo Icon! Default2") != "Yes")
        return
    ; exports with the current filter rules applied (including rules added after the scan)
    aRuleLines := faRuleLines()
    aFiltered := faFilterList(oApp.aList, foParseRules(aRuleLines), oUi.chkOnline.Value)
    oMeta := oApp.oMeta.Clone()
    oMeta["rules"] := fsJoinArray(aRuleLines, "|")                              ; typed lines, with the ! prefixes
    oMeta["exclude"] := fsJoinArray(faExclusionPatterns(aRuleLines), "|")       ; older versions (exclusions only)
    oMeta["includeOnline"] := oUi.chkOnline.Value
    iExcludedCount := oApp.iLastExcluded
    try {
        if lCompressed {
            ; the .tsv goes to %TEMP% under its final name (the name of the entry inside a zip)
            SplitPath(sPlainFile, &sPlainName)
            sTempDir := A_Temp "\TimestampSync_pack_" DllCall("GetCurrentProcessId") "_" A_TickCount
            DirCreate(sTempDir)
            try {
                fSaveListing(sTempDir "\" sPlainName, aFiltered, oMeta)
                fSetStatus(fsLoc("compressingListing"))
                fCompressFile(sTempDir "\" sPlainName, sFinalFile, sFormat)
            } finally
                try DirDelete(sTempDir, true)
        } else
            fSaveListing(sPlainFile, aFiltered, oMeta)
        fSetStatus(fsLoc("listingExported", sFinalFile, aFiltered.Length, iExcludedCount ? fsLoc("excludedByRules", iExcludedCount) : ""))
    } catch as oCaught
        MsgBox(fsLoc("errExport", oCaught.Message), fsLoc("appTitle"), "Iconx")
}

; Compression format of a listing name, from its last extension: "zip", "gz", "z" or "" (plain).
;   psPath - file path or name.
fsCompressedFormat(psPath) {
    SplitPath(psPath, , , &sExtension)
    return (sExtension = "zip" || sExtension = "gz" || sExtension = "z") ? StrLower(sExtension) : ""
}

; Plain listing name for a name typed in the export dialog: drops a trailing .zip/.gz/.z and makes sure
; the name ends in an extension (.tsv when it has none).
;   psPath - path chosen in the save dialog.
fsListingPlainName(psPath) {
    if ((sFormat := fsCompressedFormat(psPath)) != "")
        psPath := SubStr(psPath, 1, -(StrLen(sFormat) + 1))
    SplitPath(psPath, , , &sExtension)
    return sExtension = "" ? psPath ".tsv" : psPath
}

; Small modal window asking the listing format: plain .tsv, ZIP, gzip or zlib.
;   psInitial - preselected format ("" = plain, "zip", "gz", "z").
; Returns "tsv", "zip", "gz" or "z", or "" when cancelled.
fsAskListingFormat(psInitial) {
    aFormats := ["tsv", "zip", "gz", "z"], aLabels := ["compressNone", "compressZip", "compressGz", "compressZlib"]
    oAnswer := {sFormat: ""}
    oAskWin := Gui("+Owner" oMainWin.Hwnd " -MinimizeBox -MaximizeBox", fsLoc("compressTitle"))
    oAskWin.SetFont("s9", "Segoe UI")
    oAskWin.AddText("x12 y12", fsLoc("compressPrompt"))
    aRadios := []
    for iIndex, sKey in aLabels
        aRadios.Push(oAskWin.AddRadio((iIndex = 1 ? "x24 y+8 Group" : "x24 y+6")
            . (aFormats[iIndex] = (psInitial = "" ? "tsv" : psInitial) ? " Checked" : ""), fsLoc(sKey)))
    oBtnOk := oAskWin.AddButton("x24 y+14 w90 h26 Default", fsLoc("btnOk"))
    oBtnCancelAsk := oAskWin.AddButton("x+8 yp w90 h26", fsLoc("btnCancel"))
    fCloseAsk(plAccept, *) {
        if plAccept
            for iIndex, oRadio in aRadios
                if oRadio.Value
                    oAnswer.sFormat := aFormats[iIndex]
        oMainWin.Opt("-Disabled")
        oAskWin.Destroy()
    }
    oBtnOk.OnEvent("Click", fCloseAsk.Bind(true))
    oBtnCancelAsk.OnEvent("Click", fCloseAsk.Bind(false))
    oAskWin.OnEvent("Close", fCloseAsk.Bind(false))
    oAskWin.OnEvent("Escape", fCloseAsk.Bind(false))
    oMainWin.Opt("+Disabled")
    oAskWin.Show("AutoSize")
    WinWaitClose(oAskWin.Hwnd)
    return oAnswer.sFormat
}

; Compresses one file into a new file, replacing it: ZIP (entry named after the source file), gzip, or
; zlib (RFC 1950: header 78 DA + raw deflate + Adler-32). Runs in .NET through PowerShell.
;   psSourceFile - file to compress; psTargetFile - file to create; psFormat - "zip", "gz" or "z".
; Throws on failure.
fCompressFile(psSourceFile, psTargetFile, psFormat) {
    if FileExist(psTargetFile)
        FileDelete(psTargetFile)
    iExitCode := fiRunPowerShell(fsCompressionPsScript("Compress", psSourceFile, psTargetFile, psFormat))
    if (iExitCode != 0 || !FileExist(psTargetFile))
        throw Error(fsLoc("errCompress", iExitCode))
}

; Decompresses a listing (ZIP: the first .tsv entry, or else the first file; gzip; zlib) to a file.
;   psSourceFile - compressed file; psTargetFile - file to write (replaced); psFormat - "zip", "gz" or "z".
; Throws on failure.
fDecompressFile(psSourceFile, psTargetFile, psFormat) {
    if FileExist(psTargetFile)
        FileDelete(psTargetFile)
    iExitCode := fiRunPowerShell(fsCompressionPsScript("Decompress", psSourceFile, psTargetFile, psFormat))
    if (iExitCode != 0 || !FileExist(psTargetFile))
        throw Error(fsLoc("errDecompress", iExitCode))
}

; Builds the PowerShell script for fCompressFile/fDecompressFile: compiles a small C# class (Add-Type,
; .NET Framework already in Windows) and calls it, so even large listings are fast.
;   psMethod - "Compress" or "Decompress"; psSourceFile/psTargetFile - paths; psFormat - "zip", "gz" or "z".
fsCompressionPsScript(psMethod, psSourceFile, psTargetFile, psFormat) {
    sCSharp := '
    (
using System;
using System.IO;
using System.IO.Compression;
public static class TimestampSyncPack {
    public static void Compress(string src, string dst, string fmt) {
        if (fmt == "zip") {
            using (ZipArchive zip = ZipFile.Open(dst, ZipArchiveMode.Create))
                zip.CreateEntryFromFile(src, Path.GetFileName(src), CompressionLevel.Optimal);
            return;
        }
        using (FileStream input = File.OpenRead(src))
        using (FileStream output = File.Create(dst)) {
            if (fmt == "gz") {
                using (GZipStream gz = new GZipStream(output, CompressionLevel.Optimal))
                    input.CopyTo(gz, 1 << 20);
                return;
            }
            output.WriteByte(0x78); output.WriteByte(0xDA);
            uint a = 1, b = 0;
            byte[] buf = new byte[1 << 20];
            int n;
            using (DeflateStream df = new DeflateStream(output, CompressionLevel.Optimal, true)) {
                while ((n = input.Read(buf, 0, buf.Length)) > 0) {
                    for (int i = 0; i < n; i++) { a += buf[i]; if (a >= 65521) a -= 65521; b += a; if (b >= 65521) b -= 65521; }
                    df.Write(buf, 0, n);
                }
            }
            output.WriteByte((byte)(b >> 8)); output.WriteByte((byte)b);
            output.WriteByte((byte)(a >> 8)); output.WriteByte((byte)a);
        }
    }
    public static void Decompress(string src, string dst, string fmt) {
        if (fmt == "zip") {
            using (ZipArchive zip = ZipFile.OpenRead(src)) {
                ZipArchiveEntry found = null;
                foreach (ZipArchiveEntry e in zip.Entries)
                    if (e.Name.EndsWith(".tsv", StringComparison.OrdinalIgnoreCase)) { found = e; break; }
                if (found == null)
                    foreach (ZipArchiveEntry e in zip.Entries)
                        if (e.Name.Length > 0) { found = e; break; }
                if (found == null) throw new InvalidDataException("empty zip");
                found.ExtractToFile(dst, true);
            }
            return;
        }
        using (FileStream input = File.OpenRead(src))
        using (FileStream output = File.Create(dst)) {
            if (fmt == "gz") {
                using (GZipStream gz = new GZipStream(input, CompressionMode.Decompress))
                    gz.CopyTo(output, 1 << 20);
                return;
            }
            int cmf = input.ReadByte(), flg = input.ReadByte();
            if (cmf < 0 || flg < 0 || (cmf & 0x0F) != 8 || ((cmf << 8) | flg) % 31 != 0 || (flg & 0x20) != 0)
                throw new InvalidDataException("not a zlib stream");
            using (DeflateStream df = new DeflateStream(input, CompressionMode.Decompress))
                df.CopyTo(output, 1 << 20);
        }
    }
}
    )'
    return "$ErrorActionPreference='Stop'`n"
        . "Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem`n"
        . "if (-not ('TimestampSyncPack' -as [type])) { Add-Type -ReferencedAssemblies System.IO.Compression, System.IO.Compression.FileSystem -TypeDefinition " fsPsQuote(sCSharp) " }`n"
        . "[TimestampSyncPack]::" psMethod "(" fsPsQuote(psSourceFile) ", " fsPsQuote(psTargetFile) ", " fsPsQuote(psFormat) ")"
}

; Runs a PowerShell script hidden and waits for it; the script goes Base64-encoded (-EncodedCommand),
; so paths with any character (quotes, Unicode) pass intact.
;   psScript - PowerShell code. Returns the exit code.
fiRunPowerShell(psScript) {
    oScriptBytes := Buffer(StrLen(psScript) * 2)
    StrPut(psScript, oScriptBytes, StrLen(psScript), "UTF-16")
    iChars := 0
    DllCall("crypt32\CryptBinaryToStringW", "Ptr", oScriptBytes, "UInt", oScriptBytes.Size, "UInt", 0x40000001, "Ptr", 0, "UInt*", &iChars)   ; BASE64 | NOCRLF
    oBase64 := Buffer(iChars * 2)
    DllCall("crypt32\CryptBinaryToStringW", "Ptr", oScriptBytes, "UInt", oScriptBytes.Size, "UInt", 0x40000001, "Ptr", oBase64, "UInt*", &iChars)
    return RunWait("powershell.exe -NoProfile -NonInteractive -ExecutionPolicy Bypass -EncodedCommand " StrGet(oBase64, iChars), , "Hide")
}

; Quotes a text as a PowerShell single-quoted string literal.
;   psText - any text.
fsPsQuote(psText) => "'" StrReplace(psText, "'", "''") "'"

; "Load..." button: picks a listing file and loads it.
fDoLoad(*) {
    oMainWin.Opt("+OwnDialogs")   ; dialogs opened here are modal to the main window
    sChosenFile := FileSelect(1, , fsLoc("loadListingTitle"), fsLoc("listingFilterOpen"))
    if (sChosenFile != "")
        fLoadListingFile(sChosenFile)
}

; Reads a listing file, validates its format and restores the listing, the options it was made
; with and its filter rules.
;   psPath - listing file (TSV written by fSaveListing).
fLoadListingFile(psPath) {
    if flBusyFor(fLoadListingFile.Bind(psPath))
        return
    fSetBusy(true)
    try sMessage := fsReadListingFile(psPath)
    finally
        fSetBusy(false)
    if (sMessage != "")
        MsgBox(sMessage, fsLoc("appTitle"), "Iconi")
}

; Does the work of fLoadListingFile. Returns the text to show afterwards (undo listings), or "".
fsReadListingFile(psPath) {
    oMainWin.Opt("+OwnDialogs")   ; dialogs opened here are modal to the main window
    try {
        if ((sFormat := fsCompressedFormat(psPath)) != "") {   ; compressed listing: unpack to %TEMP% and read it
            sUnzippedFile := A_Temp "\TimestampSync_unpacked_" DllCall("GetCurrentProcessId") "_" A_TickCount ".tsv"
            fSetStatus(fsLoc("unzippingListing"))
            try {
                fDecompressFile(psPath, sUnzippedFile, sFormat)
                sContent := FileRead(sUnzippedFile, "UTF-8")
            } finally
                try FileDelete(sUnzippedFile)
        } else
            sContent := FileRead(psPath, "UTF-8")
    } catch as oCaught {
        fSetStatus("")
        MsgBox(fsLoc("errRead", oCaught.Message), fsLoc("appTitle"), "Iconx")
        return ""
    }
    aEntries := [], oMeta := Map(), iInvalidCount := 0
    Loop Parse sContent, "`n", "`r" {
        sLine := A_LoopField
        if (sLine = "")
            continue
        if (SubStr(sLine, 1, 1) = "#") {
            aKeyValue := StrSplit(sLine, "`t", , 2)
            oMeta[SubStr(aKeyValue[1], 2)] := aKeyValue.Length > 1 ? aKeyValue[2] : ""
            continue
        }
        aFields := StrSplit(sLine, "`t")
        try {
            if (aFields.Length < 7 || !RegExMatch(aFields[1], "^(F|D|LF|LD|J)$"))
                throw Error()
            aEntries.Push({sKind: aFields[1], sRel: aFields[2], iSize: Integer(aFields[3]), tCreatedFiletime: Integer(aFields[4]), tModifiedFiletime: Integer(aFields[5])
                , iAttr: Integer(aFields[6]), iTag: Integer(aFields[7]), aNote: ""})
        } catch
            iInvalidCount++
    }
    if !oMeta.Has("TimestampSync") {
        MsgBox(fsLoc("notListing"), fsLoc("appTitle"), "Icon!")
        return ""
    }
    oApp.aList := aEntries, oApp.oMeta := oMeta
    oUi.chkFollowDir.Value := Integer(oMeta.Get("followDirLinks", 0))
    oUi.chkFollowFile.Value := Integer(oMeta.Get("followFileLinks", 0))
    oUi.chkIgnoreOutside.Value := Integer(oMeta.Get("ignoreOutsideLinks", 0))
    oUi.chkIgnoreFileLinks.Value := Integer(oMeta.Get("ignoreFileLinks", 0))
    oUi.chkOnline.Value := Integer(oMeta.Get("includeOnline", 1))   ; older listings included everything
    ; brings back the rules used for the listing: "rules" holds the typed lines (1.18.0+); older
    ; listings only have "exclude" (exclusions without prefix), which come back as "!" lines
    if oMeta.Has("rules") {
        for sRuleLine in StrSplit(oMeta["rules"], "|")
            if (Trim(sRuleLine) != "")
                fAddRuleLine(Trim(sRuleLine))
    } else
        for sExclusionLine in StrSplit(oMeta.Get("exclude", ""), "|")
            if (Trim(sExclusionLine) != "")
                fAddExclusionLine(Trim(sExclusionLine))
    lUndo := oMeta.Get("undo", "") = "1"
    if lUndo {   ; undo listing: destination = the tree that was changed; options as they were when applying
        fSetDstFolders([oMeta.Get("root", "")])
        oUi.edShift.Value := ""   ; the dates of the listing are the ones to bring back
        oUi.chkDirs.Value := Integer(oMeta.Get("undoDirs", 0))
        oUi.chkMod.Value := Integer(oMeta.Get("undoModified", 1))
        oUi.chkCre.Value := Integer(oMeta.Get("undoCreated", 0))
        oUi.chkAttr.Value := Integer(oMeta.Get("undoAttributes", 0))
    }
    fClearResults()
    fUpdateListingInfo()
    fUpdateButtonStates()
    fSetStatus(fsLoc("listingLoaded", psPath, aEntries.Length, iInvalidCount ? fsLoc("invalidLines", iInvalidCount) : ""))
    if lUndo
        return fsLoc("undoLoaded", oMeta.Get("date", "?"), aEntries.Length, oMeta.Get("root", "?")
            , fsLoc(oUi.chkDirs.Value ? "optYes" : "optNo"), fsLoc(oUi.chkMod.Value ? "optYes" : "optNo"), fsLoc(oUi.chkCre.Value ? "optYes" : "optNo"), fsLoc(oUi.chkAttr.Value ? "optYes" : "optNo")
            , faRuleLines().Length)
            . (oMeta.Has("undoSizeFilter") ? fsLoc("undoFilters", oMeta["undoSizeFilter"]   ; 1.19.0 and later
                , oMeta.Get("undoRules", "") = "" ? "—" : fsRulesText(oMeta["undoRules"])) : "")
    return ""
}

; Filter rules joined by "|", as text for a message box (shortened when long).
fsRulesText(psRules) => StrLen(psRules) > 400 ? SubStr(psRules, 1, 400) "…" : StrReplace(psRules, "|", "   ")

; ----------------------------------------------------------------------------- filters
; Returns the rules typed in the filter box, one per line or separated by "|" (comments removed), with their !
; prefixes.
; Rule syntax (case-insensitive, same as ChecksumSidecars/ArchiveRepacker): plain lines include, lines
; starting with ! exclude (a leading hyphen is part of the name); a trailing \ or / makes a FOLDER rule,
; otherwise a FILE rule; no \ in the middle matches the NAME at any level (*.tmp, node_modules\); with \ it is a path relative to the root
; (\backup\, docs\*.bak); * = anything but \, ? = one character, ** = anything including \;
; # or ; starts a comment, to the end of the line; items starting with !! are ignored.
faRuleLines() {
    aLines := []
    Loop Parse oUi.edExcl.Value, "`n", "`r"
        for sItem in StrSplit(A_LoopField, "|", " `t") {
            if (sItem = "")
                continue
            if InStr("#;", SubStr(sItem, 1, 1))   ; comment to the end of the line
                break
            if (SubStr(sItem, 1, 2) != "!!")   ; ArchiveRepacker: checksum file not to be read; nothing here
                aLines.Push(sItem)
        }
    return aLines
}

; Tells whether a rule line is an exclusion (starts with !).
;   psLine - trimmed rule line.
flIsExclusionLine(psLine) {
    return SubStr(psLine, 1, 1) = "!"
}

; Returns the pattern of a rule line without its ! prefix.
;   psLine - trimmed rule line.
fsRulePattern(psLine) {
    return flIsExclusionLine(psLine) ? Trim(SubStr(psLine, 2)) : psLine
}

; Returns the patterns of the exclusion lines, without prefix (the "exclude" key that older versions read).
;   paLines - faRuleLines output.
faExclusionPatterns(paLines) {
    aPatterns := []
    for sLine in paLines
        if (flIsExclusionLine(sLine) && (sPattern := fsRulePattern(sLine)) != "")
            aPatterns.Push(sPattern)
    return aPatterns
}

; Parses rule lines. Returns {aInclude, aExclude}, arrays of rules {sRegex, sPattern, lDirOnly, lAnchored}.
; Plain lines include, lines starting with ! exclude.
;   paLines - faRuleLines output.
foParseRules(paLines) {
    oRules := {aInclude: [], aExclude: []}
    for sLine in paLines {
        lExclude := flIsExclusionLine(sLine)
        if (oRule := foMakeRule(fsRulePattern(sLine)))
            (lExclude ? oRules.aExclude : oRules.aInclude).Push(oRule)
    }
    return oRules
}

; Converts one rule text into {sRegex, sPattern, lDirOnly, lAnchored}, or "" when it is empty.
; A trailing \ or / makes a FOLDER rule; a \ in the middle (or at the start) anchors it to the root,
; otherwise it matches names at any level.
;   psPattern - rule text without the ! prefix, e.g. "*.tmp", "\backup\", "docs\*.bak".
foMakeRule(psPattern) {
    sPattern := StrReplace(psPattern, "/", "\")
    lDirOnly := SubStr(sPattern, -1) = "\"
    sPattern := RTrim(sPattern, "\")
    lAnchored := InStr(sPattern, "\") > 0
    sPattern := LTrim(sPattern, "\")
    return sPattern = "" ? "" : {sRegex: "i)^" fsPatternToRegex(sPattern) "$", sPattern: sPattern, lDirOnly: lDirOnly, lAnchored: lAnchored}
}

; Converts a wildcard pattern (*, ?, **) into an equivalent regular expression (without anchors).
;   psPattern - rule text without leading/trailing backslashes, e.g. "docs\*.bak".
fsPatternToRegex(psPattern) {
    sRegex := "", iPosition := 1, iLength := StrLen(psPattern)
    while (iPosition <= iLength) {
        sCharacter := SubStr(psPattern, iPosition, 1)
        if (sCharacter = "*") {
            if (SubStr(psPattern, iPosition + 1, 1) = "*") {
                if (SubStr(psPattern, iPosition + 2, 1) = "\")
                    sRegex .= "(?:.*\\)?", iPosition += 3   ; **\ = zero or more folders
                else
                    sRegex .= ".*", iPosition += 2
                continue
            }
            sRegex .= "[^\\]*"
        } else if (sCharacter = "?")
            sRegex .= "[^\\]"
        else if InStr("\.^$+()[]{}|", sCharacter)
            sRegex .= "\" sCharacter
        else
            sRegex .= sCharacter
        iPosition++
    }
    return sRegex
}

; Tells whether an item itself matches any of the rules (file rules test files, folder rules test folders;
; the folders it is in are handled by the callers).
;   psRelPath - path relative to the root; psName - last path component; plIsDir - true for folders;
;   paRules   - aInclude or aExclude of foParseRules.
flMatchesAnyRule(psRelPath, psName, plIsDir, paRules) {
    for oRule in paRules
        if (oRule.lDirOnly = !!plIsDir && flRuleMatches(oRule, oRule.lAnchored ? psRelPath : psName))
            return true
    return false
}

; Tells whether a folder can hold something the includes keep, so a scan can skip the folders that cannot.
; True when there are no includes, when one is not anchored (it matches names at any level), when the folder
; matches a folder include or is inside one, or when the folder path matches the leading parts of an
; anchored include (a part with ** spans any number of folders, so it always counts as a match).
; E.g. with only \_2026*\ : "_2026a" and "_2026a\sub" -> true, "Other" -> false (its subfolders are not walked).
;   psRelPath - folder path relative to the root; paIncludes - aInclude of foParseRules.
flFolderMayHoldIncludes(psRelPath, paIncludes) {
    if !paIncludes.Length
        return true
    aFolderParts := StrSplit(psRelPath, "\")
    for oRule in paIncludes {
        if !oRule.lAnchored
            return true
        aRuleParts := StrSplit(oRule.sPattern, "\")
        for sFolderPart in aFolderParts {
            if (A_Index > aRuleParts.Length)
                break   ; every part of the rule matched a folder above: inside an included folder
            if InStr(aRuleParts[A_Index], "**")
                return true
            if !flWildcardMatch(sFolderPart, aRuleParts[A_Index], 1, 1)
                continue 2   ; this rule cannot match in this folder
        }
        if (oRule.lDirOnly || aFolderParts.Length < aRuleParts.Length)
            return true   ; folder rule: this folder or one above it matches; file rule: the file can be deeper
    }
    return false
}

; Tells whether a name or relative path matches one exclusion rule. Uses the rule's RegEx; when PCRE
; refuses the subject, falls back to flWildcardMatch, which gives the same answer without PCRE.
; Cause: AutoHotkey's PCRE replaces UTF-16 validation with a first/last character check that uses the
; wrong mask, so it throws error -10 on any subject that starts with U+DC00-U+DFFF or U+FC00-U+FFFF
; (e.g. a name starting with the fullwidth "＜" U+FF1C) or ends with U+D800-U+DBFF or U+F800-U+FBFF.
;   poRule - one foMakeRule output; psSubject - name or relative path.
flRuleMatches(poRule, psSubject) {
    try
        return RegExMatch(psSubject, poRule.sRegex) > 0
    return flWildcardMatch(psSubject, poRule.sPattern, 1, 1)
}

; Built-in wildcard matcher, equivalent to fsPatternToRegex: * = any text without "", ? = one
; character other than "", **\ = zero or more folders, ** = any text; the whole subject must match;
; letters compare case-insensitively.
;   psText - subject; psPattern - rule text; piText/piPattern - 1-based positions (recursion).
flWildcardMatch(psText, psPattern, piText, piPattern) {
    iTextLength := StrLen(psText), iPatternLength := StrLen(psPattern)
    while (piPattern <= iPatternLength) {
        sCharacter := SubStr(psPattern, piPattern, 1)
        if (sCharacter = "*") {
            if (SubStr(psPattern, piPattern + 1, 1) = "*") {
                if (SubStr(psPattern, piPattern + 2, 1) = "\") {   ; **\ = zero or more folders
                    if flWildcardMatch(psText, psPattern, piText, piPattern + 3)
                        return true
                    iSlash := piText
                    while (iSlash := InStr(psText, "\", , iSlash)) {
                        if flWildcardMatch(psText, psPattern, iSlash + 1, piPattern + 3)
                            return true
                        iSlash++
                    }
                    return false
                }
                Loop iTextLength - piText + 2   ; ** = any text, "\" included
                    if flWildcardMatch(psText, psPattern, piText + A_Index - 1, piPattern + 2)
                        return true
                return false
            }
            iNext := piText   ; * = any text without "\"
            loop {
                if flWildcardMatch(psText, psPattern, iNext, piPattern + 1)
                    return true
                if (iNext > iTextLength || SubStr(psText, iNext, 1) = "\")
                    return false
                iNext++
            }
        }
        if (piText > iTextLength)
            return false
        sTextCharacter := SubStr(psText, piText, 1)
        if (sCharacter = "?" ? sTextCharacter = "\" : StrCompare(sTextCharacter, sCharacter, "Locale") != 0)
            return false
        piText++, piPattern++
    }
    return piText > iTextLength
}

; Applies the filter rules (and the online-only filter) to an existing listing and returns the kept
; entries: an entry is dropped when it, or a folder it is in, matches an exclusion; when there are includes,
; it is kept only when it matches one (file include for files, folder include for folders) or is inside a
; folder that does. Parents always precede their children in a listing. The number of dropped items is
; left in oApp.iLastExcluded.
;   paEntries - listing entries; poRules - foParseRules output; plIncludeOnline - false to drop online-only files.
faFilterList(paEntries, poRules, plIncludeOnline := true) {
    oApp.iLastExcluded := 0
    lHasIncludes := poRules.aInclude.Length > 0
    if (!poRules.aExclude.Length && !lHasIncludes && plIncludeOnline)
        return paEntries
    aKept := [], oExcludedDirs := Map(), oIncludedDirs := Map()
    oExcludedDirs.CaseSense := false, oIncludedDirs.CaseSense := false
    for oEntry in paEntries {
        iSlashPos := InStr(oEntry.sRel, "\", , -1)
        sParentRel := iSlashPos ? SubStr(oEntry.sRel, 1, iSlashPos - 1) : ""
        sName := iSlashPos ? SubStr(oEntry.sRel, iSlashPos + 1) : oEntry.sRel
        lIsDir := flIsDirType(oEntry.sKind)
        if ((iSlashPos && oExcludedDirs.Has(sParentRel))
            || (!plIncludeOnline && !lIsDir && flIsOnlineOnly(oEntry.iAttr))
            || flMatchesAnyRule(oEntry.sRel, sName, lIsDir, poRules.aExclude)) {
            if (lIsDir)
                oExcludedDirs[oEntry.sRel] := true
            oApp.iLastExcluded++
            continue
        }
        if lHasIncludes {
            if !((iSlashPos && oIncludedDirs.Has(sParentRel)) || flMatchesAnyRule(oEntry.sRel, sName, lIsDir, poRules.aInclude)) {
                oApp.iLastExcluded++   ; not included (its folder is still walked: items below it may be)
                continue
            }
            if (lIsDir)
                oIncludedDirs[oEntry.sRel] := true   ; everything under an included folder is included
        }
        aKept.Push(oEntry)
    }
    return aKept
}

; Appends a rule line to the filter box unless the same line is already there. When the same pattern is
; there with the opposite meaning (include vs. exclude), that line is removed first, so a new choice
; replaces an earlier one. Returns true when the box changed.
;   psNewLine - rule line, e.g. "!\backup\" or "*.mkv".
flAddRuleLine(psNewLine) {
    lNewExclude := flIsExclusionLine(psNewLine), sNewPattern := fsRulePattern(psNewLine)
    aKept := [], lPresent := false, lRemoved := false
    for sLine in StrSplit(RTrim(oUi.edExcl.Value, " `t`r`n"), "`n", "`r") {
        aPieces := StrSplit(sLine, "|"), aLeft := []   ; other items and lines stay as typed
        for iPiece, sPiece in aPieces {
            sItem := Trim(sPiece)
            if (sItem != "" && InStr("#;", SubStr(sItem, 1, 1))) {   ; comment to the end of the line
                Loop aPieces.Length - iPiece + 1
                    aLeft.Push(aPieces[iPiece + A_Index - 1])
                break
            }
            if (sItem != "" && SubStr(sItem, 1, 2) != "!!" && fsRulePattern(sItem) = sNewPattern) {
                if (flIsExclusionLine(sItem) != lNewExclude) {
                    lRemoved := true
                    continue
                }
                lPresent := true
            }
            aLeft.Push(sPiece)
        }
        if (aLeft.Length = aPieces.Length)
            aKept.Push(sLine)
        else if (Trim(sLine := fsJoinArray(aLeft, "|")) != "")
            aKept.Push(Trim(sLine))
    }
    if (lPresent && !lRemoved)
        return false
    if (aKept.Length = 1 && aKept[1] = "")
        aKept := []
    if !lPresent
        aKept.Push(psNewLine)
    oUi.edExcl.Value := fsJoinArray(aKept, "`r`n")
    return true
}

; Same as flAddRuleLine, for callers that do not need the result (listing load).
;   psNewLine - rule line.
fAddRuleLine(psNewLine) {
    flAddRuleLine(psNewLine)
}

; Adds an exclusion ("!" + pattern) to the filter box (see flAddRuleLine). Returns true when the box changed.
;   psPattern - pattern without prefix, e.g. "\backup\".
flAddExclusionLine(psPattern) {
    return flAddRuleLine("!" psPattern)
}

; Same as flAddExclusionLine, for callers that do not need the result.
;   psPattern - pattern without prefix.
fAddExclusionLine(psPattern) {
    flAddExclusionLine(psPattern)
}

; Validates the source folder for the exclusion pickers (picked items must be inside it).
; Returns the normalized root, or "" when it is invalid (the picker buttons are disabled in that case).
fsExclusionRoot() {
    sRoot := fsNormalizeRoot(oUi.cbSrc.Text, &sErrorText)
    return sRoot
}

; Returns a path relative to a root, or "" when the path is outside it (or is the root itself).
;   psRoot - normalized root (no trailing backslash); psPath - full path.
fsRelativeTo(psRoot, psPath) {
    psPath := RTrim(psPath, "\")
    return SubStr(psPath, 1, StrLen(psRoot) + 1) = psRoot "\" ? SubStr(psPath, StrLen(psRoot) + 2) : ""
}

; "+" button beside the filter box: menu to choose what to exclude. The first two need the source folder, the tree
; a listing.
fExclMenu(*) {
    oMenu := Menu()
    oMenu.Add(fsLoc("btnExclFiles"), fExclAddFiles)
    oMenu.Add(fsLoc("btnExclDir"), fExclAddDir)
    oMenu.Add(fsLoc("btnExclTree"), fReviewTree)
    if !flIsExistingFolder(oUi.cbSrc.Text)
        oMenu.Disable(fsLoc("btnExclFiles")), oMenu.Disable(fsLoc("btnExclDir"))
    if !oApp.aList.Length
        oMenu.Disable(fsLoc("btnExclTree"))
    oUi.btnExclMenu.GetPos(&iX, &iY, , &iHeight)
    oMenu.Show(iX * A_ScreenDPI // 96, (iY + iHeight) * A_ScreenDPI // 96)
}

; "Exclude files...": picks files inside the source and adds them as root-anchored exclusions.
fExclAddFiles(*) {
    oMainWin.Opt("+OwnDialogs")   ; dialogs opened here are modal to the main window
    if ((sRoot := fsExclusionRoot()) = "")
        return
    aChosenFiles := FileSelect("M3", sRoot "\", fsLoc("pickExclFiles"))
    iAddedCount := 0, iOutsideCount := 0
    for sChosenFile in aChosenFiles {
        if ((sRelPath := fsRelativeTo(sRoot, sChosenFile)) != "") {
            if flAddExclusionLine("\" sRelPath)
                iAddedCount++
        }
        else
            iOutsideCount++
    }
    if (iOutsideCount)
        MsgBox(fsLoc("filesOutside", iOutsideCount), fsLoc("appTitle"), "Icon!")
    if (iAddedCount)
        fSetStatus(fsLoc("filesAdded", iAddedCount))
}

; "Exclude a folder...": picks a folder inside the source and adds it as a root-anchored exclusion.
fExclAddDir(*) {
    oMainWin.Opt("+OwnDialogs")   ; dialogs opened here are modal to the main window
    if ((sRoot := fsExclusionRoot()) = "")
        return
    sChosenDir := DirSelect("*" sRoot, 0, fsLoc("pickExclDir"))
    if (sChosenDir = "")
        return
    if ((sRelPath := fsRelativeTo(sRoot, sChosenDir)) = "") {
        MsgBox(fsLoc("dirMustBeInside"), fsLoc("appTitle"), "Icon!")
        return
    }
    fAddExclusionLine("\" sRelPath "\")
    fSetStatus(fsLoc("dirAdded", "!\" sRelPath "\"))
}

; "?" button beside the filter box: shows the syntax of the rules.
fExclHelp(*) {
    oMainWin.Opt("+OwnDialogs")   ; dialogs opened here are modal to the main window
    MsgBox(fsLoc("helpText"), fsLoc("appTitle") fsLoc("helpTitle"), "Iconi")
}

; "Review as tree...": opens a window with the listing as a tree (folders load when
; expanded) with check boxes; unchecked items become root-anchored exclusions (!\path or !\folder\) in the
; filter box. The tree shows every item not excluded (includes are not applied here, so the folders that
; lead to included items are always there). The main window stays disabled while the tree is open.
fReviewTree(*) {
    if !oApp.aList.Length {
        return
    }
    aVisible := faFilterList(oApp.aList, {aInclude: [], aExclude: foParseRules(faRuleLines()).aExclude}, oUi.chkOnline.Value)
    oChildrenByParent := Map()
    oChildrenByParent.CaseSense := false
    for oEntry in aVisible {
        iSlashPos := InStr(oEntry.sRel, "\", , -1)
        sParentRel := iSlashPos ? SubStr(oEntry.sRel, 1, iSlashPos - 1) : ""
        if !oChildrenByParent.Has(sParentRel)
            oChildrenByParent[sParentRel] := []
        oChildrenByParent[sParentRel].Push(oEntry)
    }
    oEntryByItem := Map(), oPlaceholderByItem := Map(), oFlags := {lPropagating: false}

    oTreeWin := Gui("+Owner" oMainWin.Hwnd " +Resize +MinSize520x320", fsLoc("treeTitle"))
    oTreeWin.SetFont("s9", "Segoe UI")
    oTreeWin.AddText("x10 y10", fsLoc("treeHint"))
    oTreeView := oTreeWin.AddTreeView("x10 y32 w760 h480 Checked")
    oBtnCheckAll := oTreeWin.AddButton("x10 y520 w110 h26", fsLoc("treeCheckAll"))
    oBtnUncheckAll := oTreeWin.AddButton("x+5 yp w110 h26", fsLoc("treeUncheckAll"))
    oBtnApplyTree := oTreeWin.AddButton("x+30 yp w170 h26 Default", fsLoc("treeApply"))
    oBtnCancelTree := oTreeWin.AddButton("x+5 yp w100 h26", fsLoc("btnCancel"))

    ; Adds the children of a folder to the tree (folders first, then files); folders with children get a
    ; "…" placeholder so they can be expanded later.
    ;   piParentItem - tree item id (0 = top level); psParentRel - folder path relative to the root ("" = root);
    ;   plChecked    - initial check state of the new items (inherited from the parent).
    fAddChildren(piParentItem, psParentRel, plChecked) {
        if !oChildrenByParent.Has(psParentRel)
            return
        for iPass in [1, 2] {   ; folders first, then files
            for oEntry in oChildrenByParent[psParentRel] {
                lIsDir := flIsDirType(oEntry.sKind)
                if (iPass = 1 ? !lIsDir : lIsDir)
                    continue
                iItemId := oTreeView.Add(fsTreeLabel(oEntry), piParentItem, plChecked ? "Check" : "")
                oEntryByItem[iItemId] := oEntry
                if (lIsDir && oChildrenByParent.Has(oEntry.sRel))
                    oPlaceholderByItem[iItemId] := oTreeView.Add("…", iItemId, plChecked ? "Check" : "")
            }
        }
    }

    ; Checks or unchecks every loaded descendant of a tree item.
    ;   piItem - tree item id; plChecked - true/false.
    fSetSubtree(piItem, plChecked) {
        iChild := oTreeView.GetChild(piItem)
        while (iChild) {
            oTreeView.Modify(iChild, plChecked ? "Check" : "-Check")
            fSetSubtree(iChild, plChecked)
            iChild := oTreeView.GetNext(iChild)
        }
    }

    ; "Check all"/"Uncheck all" buttons: applies a check state to the whole tree.
    ;   plChecked - true/false.
    fSetAllItems(plChecked) {
        oFlags.lPropagating := true
        iItem := oTreeView.GetNext()
        while (iItem) {
            oTreeView.Modify(iItem, plChecked ? "Check" : "-Check")
            fSetSubtree(iItem, plChecked)
            iItem := oTreeView.GetNext(iItem)
        }
        oFlags.lPropagating := false
    }

    ; Tree "ItemExpand" event: loads a folder's children the first time it is expanded.
    ;   poControl - the tree; piItem - expanded item id; plExpanded - true when expanding.
    fOnItemExpand(poControl, piItem, plExpanded) {
        if (!plExpanded || !oPlaceholderByItem.Has(piItem))
            return
        oTreeView.Opt("-Redraw")
        oTreeView.Delete(oPlaceholderByItem.Delete(piItem))
        fAddChildren(piItem, oEntryByItem[piItem].sRel, oTreeView.Get(piItem, "Checked"))
        oTreeView.Opt("+Redraw")
        oTreeView.Modify(piItem, "Expand")
    }

    ; Tree "ItemCheck" event: propagates the new state to the subtree; checking an item also re-checks
    ; its parent folders.
    ;   poControl - the tree; piItem - item id; plChecked - new state.
    fOnItemCheck(poControl, piItem, plChecked) {
        if (oFlags.lPropagating)
            return
        oFlags.lPropagating := true
        fSetSubtree(piItem, plChecked)
        if (plChecked) {   ; checking an item re-includes the folders above it
            iParent := oTreeView.GetParent(piItem)
            while (iParent) {
                oTreeView.Modify(iParent, "Check")
                iParent := oTreeView.GetParent(iParent)
            }
        }
        oFlags.lPropagating := false
    }

    ; "Apply exclusions" button: turns every unchecked item into an exclusion rule, closes the tree and
    ; refreshes the listing summary.
    fApplyTreeExclusions(*) {
        aNewLines := []

        ; Walks sibling items starting at "item" and collects unchecked ones as rules (descends only into
        ; checked, already loaded folders).
        ;   piItem - first tree item id of the level to walk.
        fCollectUnchecked(piItem) {
            while (piItem) {
                if (oEntry := oEntryByItem.Get(piItem, "")) {
                    if !oTreeView.Get(piItem, "Checked")
                        aNewLines.Push("\" oEntry.sRel (flIsDirType(oEntry.sKind) ? "\" : ""))
                    else if (flIsDirType(oEntry.sKind) && !oPlaceholderByItem.Has(piItem))
                        fCollectUnchecked(oTreeView.GetChild(piItem))
                }
                piItem := oTreeView.GetNext(piItem)
            }
        }
        fCollectUnchecked(oTreeView.GetNext())
        fCloseTree()
        for sNewLine in aNewLines
            fAddExclusionLine(sNewLine)
        fUpdateListingInfo()
        fClearResults()
        fSetStatus(fsLoc("treeApplied", aNewLines.Length))
    }

    ; Closes the tree window and re-enables the main window.
    fCloseTree(*) {
        oMainWin.Opt("-Disabled")
        oTreeWin.Destroy()
        try WinActivate("ahk_id " oMainWin.Hwnd)
    }

    ; Tree window "Size" event: resizes the tree and moves the buttons.
    ;   poGuiObj - the window; piMinMax - -1 when minimized; piWidth/piHeight - client size in px.
    fOnTreeSize(poGuiObj, piMinMax, piWidth, piHeight) {
        if (piMinMax = -1)
            return
        oTreeView.Move(, , piWidth - 20, piHeight - 80)
        for oButton in [oBtnCheckAll, oBtnUncheckAll, oBtnApplyTree, oBtnCancelTree]
            oButton.Move(, piHeight - 38)
        fScheduleRepaint(poGuiObj.Hwnd)
    }

    oTreeView.OnEvent("ItemExpand", fOnItemExpand)
    oTreeView.OnEvent("ItemCheck", fOnItemCheck)
    oBtnCheckAll.OnEvent("Click", (*) => fSetAllItems(true))
    oBtnUncheckAll.OnEvent("Click", (*) => fSetAllItems(false))
    oBtnApplyTree.OnEvent("Click", fApplyTreeExclusions)
    oBtnCancelTree.OnEvent("Click", fCloseTree)
    oTreeWin.OnEvent("Close", fCloseTree)
    oTreeWin.OnEvent("Escape", fCloseTree)
    oTreeWin.OnEvent("Size", fOnTreeSize)

    oTreeView.Opt("-Redraw")
    fAddChildren(0, "", true)
    oTreeView.Opt("+Redraw")
    oMainWin.Opt("+Disabled")
    oTreeWin.Show("w780 h560")
    fScheduleRepaint(oTreeWin.Hwnd)
}

; Returns the text shown for an entry in the review tree (name, trailing \ for folders, link tag).
;   poEntry - listing entry.
fsTreeLabel(poEntry) {
    iSlashPos := InStr(poEntry.sRel, "\", , -1)
    sKind := poEntry.sKind
    return (iSlashPos ? SubStr(poEntry.sRel, iSlashPos + 1) : poEntry.sRel) (flIsDirType(sKind) ? "\" : "")
        . (sKind = "J" ? "    [junction]" : (sKind = "LD" || sKind = "LF") ? "    [symlink]" : "")
}

; ----------------------------------------------------------------------------- 2. compare
; Reads the oUi options used by the comparison and the apply step and returns them as an object.
foGetOptions() {
    return {lFollowDir: oUi.chkFollowDir.Value
        , lFollowFile: Integer(oApp.oMeta.Get("followFileLinks", 0))  ; same rule the listing was made with
        , lIgnoreOutside: Integer(oApp.oMeta.Get("ignoreOutsideLinks", 0))
        , lIgnoreFileLinks: Integer(oApp.oMeta.Get("ignoreFileLinks", 0))
        , iShift: fiShiftSeconds()   ; seconds added to the source dates ("" = invalid)
        , lExtras: oUi.chkExtras.Value, lMissing: oUi.chkMissing.Value
        , lIncludeOnline: oUi.chkOnline.Value
        , lCheckContent: oUi.chkContent.Value, sAlgorithm: StrReplace(oUi.ddlHash.Text, "-")}   ; "SHA256" / "SHA512" (CNG algorithm ids)
}

; Creates a comparison result record and returns it.
;   poSrcEntry - listing entry ("" for destination-only items); poDstEntry - entry read from the destination
;   ("" when missing); piDstError - Win32 error code reading the destination (0 = none);
;   paNotes - array of notes, each [key, params...] (see fsNoteText); poDest - destination (oCompareContext.aDst).
foNewResult(poSrcEntry, poDstEntry, piDstError, paNotes, poDest) => ({oSrc: poSrcEntry, oDst: poDstEntry, iDstErr: piDstError, aNotes: paNotes
    , oDest: poDest, oContent: "", sApplyState: "", sApplyError: "", lCheck: false})

; "2. Compare with destination" button: compares the listing entries within the size filter with every
; destination folder, one after the other: first the dates (the grid is filled live), then the destination-only
; items and the content of the files whose only difference is the dates (CContentPool), when enabled. The candidates and what was compared are kept, so a later change
; of the size filter only has to compare the files it brings in (fRefreshSizeFilter).
fDoCompare(*) {
    if flBusyFor(fDoCompare)
        return
    oMainWin.Opt("+OwnDialogs")   ; dialogs opened here are modal to the main window
    if !oApp.aList.Length
        return
    fSaveSettings()   ; before touching the drives: not lost if one freezes
    aRoots := [], sMissing := "", oSeen := Map()
    oSeen.CaseSense := false
    for sFolder in faDstFolders() {
        if ((sDstRoot := fsNormalizeRoot(sFolder, &sErrorText)) = "")
            sMissing .= "`n" sFolder
        else if !oSeen.Has(sDstRoot)
            oSeen[sDstRoot] := true, aRoots.Push(sDstRoot)
    }
    if !aRoots.Length
        return
    oFilter := foReadSizeFilter()
    oOpts := foGetOptions()
    if (!oFilter.lOk || (oOpts.lCheckContent && !foParseSize(oUi.edJobsMax.Value).lOk)) {
        fSetStatus(oFilter.lOk ? fsLoc("errJobsSize", oUi.edJobsMax.Value) : oFilter.sError)
        return
    }
    if (oOpts.iShift = "") {
        fSetStatus(fsLoc("errShift", oUi.edShift.Value))
        return
    }
    if (sMissing != "" && MsgBox(fsLoc("askMissingDst", LTrim(sMissing, "`n")), fsLoc("appTitle"), "YesNo Icon?") != "Yes")
        return
    sSrcRoot := oApp.oMeta.Get("root", "")
    ; an undo listing is compared with its own folder: no question then
    if (oSeen.Has(sSrcRoot) && oApp.oMeta.Get("undo", "") != "1"
        && MsgBox(fsLoc("sameAsSource"), fsLoc("appTitle"), "YesNo Icon?") != "Yes")
        return
    if flBusyFor(fDoCompare)   ; something may have started while a question was open
        return
    fSetBusy(true)
    SetTimer(fOnSizeFilterChanged, 0)   ; the new size was read above
    aErrors := []
    try {
        oApp.lFilling := true   ; no groups while the rows arrive
        fClearResults()
        oApp.iMinBytes := oFilter.iMinBytes, oApp.iMaxBytes := oFilter.iMaxBytes
        oApp.oOpts := oOpts, oApp.lCancel := false, oApp.oDiskByFolder := Map()
        fForgetDriveFolders()
        fAddToHistory("dst", fsJoinArray(aRoots, "|"))
        aResults := oApp.aResults          ; the grid is filled live and can be used right away
        oUi.lv.Opt("+NoSort")            ; no re-sorting during the analysis (row indexes)
        iStartTick := A_TickCount, oApp.iLastTick := 0
        aRuleLines := faRuleLines(), oRules := foParseRules(aRuleLines)
        aFiltered := faFilterList(oApp.aList, oRules, oOpts.lIncludeOnline)   ; rules edited after the scan apply too
        iExcludedCount := oApp.iLastExcluded
        ; every entry that could be compared is kept; the size filter decides which ones are compared now
        aCandidates := [], aToCompare := [], iSizeSkipped := 0
        for oSrcEntry in aFiltered {
            aCandidates.Push(oSrcEntry)
            if flInSizeRange(oSrcEntry)
                aToCompare.Push(oSrcEntry)
            else
                iSizeSkipped++
        }
        lSrcReachable := sSrcRoot != "" && DllCall("GetFileAttributesW", "Str", fsApiPath(sSrcRoot), "UInt") != 0xFFFFFFFF
        aDst := [], iSrcAttrMask := lSrcReachable ? fiAttrMaskOf(sSrcRoot) : iAttrMask
        for sDstRoot in aRoots
            aDst.Push({iIndex: A_Index, sRoot: sDstRoot, sLong: fsLongPath(sDstRoot), iAttrMask: iSrcAttrMask & fiAttrMaskOf(sDstRoot), sVolume: fsVolumeLabel(sDstRoot)
                , sLabel: aRoots.Length > 1 ? fsLoc("destLabel", A_Index, aRoots.Length) : ""})
        oContext := {sSrcRoot: sSrcRoot, lSrcReachable: lSrcReachable, aDst: aDst, iHiddenMissing: 0, aRuleLines: aRuleLines}
        oApp.aCompareCandidates := aCandidates, oApp.oCompareContext := oContext
        fApplyColumnLayout()   ; the "Destination" column depends on the number of folders
        iCheckedCount := 0, oPool := "", oListedKeys := ""
        if oOpts.lExtras {
            oListedKeys := Map()
            oListedKeys.CaseSense := false
            for oSrcEntry in oApp.aList
                oListedKeys[oSrcEntry.sRel] := true
        }
        if (aDst.Length > 1 && oUi.chkNotify.Value)
            fNotifyStart()
        for oDest in aDst {   ; one destination is finished before the next one starts
            if oApp.lCancel
                break
            iDestTick := A_TickCount, sRead := ""
            CTaskbarProgress.fBusy(oMainWin.Hwnd)
            oBatch := foCompareBatch(aToCompare, oContext, oDest, oOpts, 0, oOpts.lCheckContent ? 0 : aToCompare.Length)
            iCheckedCount += oBatch.iCheckedCount
            if (oOpts.lExtras && !oApp.lCancel)
                fListExtras(oDest, oListedKeys, oRules, oOpts, aErrors, aResults, aDst.Length > 1)
            if (oBatch.aPendingContent.Length && !oApp.lCancel) {
                if !oPool
                    oPool := CContentPool(oOpts.sAlgorithm)
                try sRead := oPool.fRunGroup(faContentOrder(oBatch.aPendingContent), oDest, sSrcRoot, lSrcReachable, oOpts)
                finally
                    oPool.fStop()   ; after an error too: no thread is left running
            }
            if (aDst.Length > 1 && oUi.chkNotify.Value && !oApp.lCancel)
                fNotifyDestination(aDst, oDest, fiRowsOf(oDest), sRead, A_TickCount - iDestTick)
        }
        iContentCount := oPool ? oPool.iAllFiles : 0, sContentText := oPool ? oPool.fsTotal() : ""
        oCategoryCounts := Map(), iWholeHourCount := 0, iHardlinkCount := 0, iShownCount := 0, iAttrCount := 0
        for oResult in aResults {
            if !flResultShown(oResult)   ; destination-only items outside the filter, and folders while hidden
                continue
            iShownCount++
            oCategoryCounts[oResult.sCat] := oCategoryCounts.Get(oResult.sCat, 0) + 1
            if (oResult.HasOwnProp("lWholeHours") && oResult.lWholeHours)
                iWholeHourCount++
            iAttrCount += oResult.lAttrDiffers
            if (oResult.oDst && oResult.oDst.HasOwnProp("iLinks") && oResult.oDst.iLinks > 1)
                iHardlinkCount++
        }
        sPerDest := ""
        if (aDst.Length > 1) {
            for oDest in aDst
                sPerDest .= (A_Index > 1 ? " · " : "") oDest.sRoot " = " fsFormatNumber(fiRowsOf(oDest))
            sPerDest := fsLoc("perDestination", sPerDest)
        }
        fSetStatus(fsLoc("compareDone", oApp.lCancel ? fsLoc("canceledTag") : "", iShownCount, iCheckedCount, iExcludedCount
            , oCategoryCounts.Get("dates", 0), oCategoryCounts.Get("content", 0), oCategoryCounts.Get("size", 0), oCategoryCounts.Get("type", 0)
            , oOpts.lMissing ? oCategoryCounts.Get("missing", 0) : fsLoc("notListed", oContext.iHiddenMissing)
            , oCategoryCounts.Get("extra", 0), oCategoryCounts.Get("error", 0)
            , iContentCount ? fsLoc("contentChecked", iContentCount, lSrcReachable ? "" : fsLoc("sourceUnreachableTag")) : ""
            , fsFormatNumber((A_TickCount - iStartTick) / 1000, 1)) sPerDest
            . (iWholeHourCount ? fsLoc("compareWholeHours", iWholeHourCount) : "")
            . (iHardlinkCount ? fsLoc("compareHardlinks", iHardlinkCount) : "")
            . (flSizeFilterActive() ? fsLoc("compareSizeFilter", fsSizeRangeText(), iSizeSkipped) : "")
            . (iAttrCount ? fsLoc("compareAttr", iAttrCount) : "")
            . (oOpts.iShift ? fsLoc("compareShift", fsShiftText(oOpts.iShift)) : "") sContentText fsSaveWarning())
    } finally {
        if !A_IconHidden
            SetTimer(fNotifyEnd, -20000)   ; hiding the icon would take its notification away
        oApp.lFilling := false
        fApplyColumnLayout()   ; still busy: no title click may sort the rows while they are grouped
        fSetBusy(false)
    }
    fShowErrors(aErrors, fsLoc("errsDest"))
}

; Differences listed for a destination, within the size filter and "Include folders".
fiRowsOf(poDest) {
    iCount := 0
    for oResult in oApp.aResults
        if (oResult.oDest = poDest && flResultShown(oResult))
            iCount++
    return iCount
}

; "Notify at each destination": a Windows notification when a destination is finished, with what comes next. It
; needs an icon in the notification area, shown only for this. A destination that took less than 3 s is not
; announced, except the last one.
;   paDst - all destinations; poDest - the finished one; piRows - differences listed; psRead - text about the
;   content read ("" = none); piMs - time it took.
fNotifyDestination(paDst, poDest, piRows, psRead, piMs) {
    lLast := poDest.iIndex = paDst.Length
    if (piMs < 3000 && !lLast)
        return
    sText := poDest.sRoot "`n" fsLoc("notifyRows", piRows, fsFormatNumber(piMs / 1000, 1)) psRead "`n"
        . (lLast ? fsLoc("notifyAll") : fsLoc("notifyNext", paDst[poDest.iIndex + 1].sRoot))
    TrayTip(sText, fsLoc("notifyTitle", poDest.iIndex, paDst.Length), 0x10 * !lLast)   ; sound only at the end
    if lLast
        SetTimer(fNotifyEnd, -20000)
}

fNotifyStart() {
    SetTimer(fNotifyEnd, 0)
    A_IconTip := sAppName
    A_IconHidden := false
}

fNotifyEnd() => A_IconHidden := true

; Lists the items that exist only in a destination.
;   poDest - destination (oCompareContext.aDst); poListedKeys - Map of the relative paths of the listing;
;   poRules - foParseRules output; poOpts - foGetOptions output; paErrors - receives the read errors (with the
;   folder of the destination when plSeveral is true); paResults - oApp.aResults.
fListExtras(poDest, poListedKeys, poRules, poOpts, paErrors, paResults, plSeveral) {
    aDstRules := poRules.aExclude.Clone(), aScanErrors := []
    if flIsVolumeRoot(poDest.sRoot)   ; volume root as destination: skip system folders
        for sVolumePattern in aVolumeExcludes
            aDstRules.Push(foMakeRule(sVolumePattern))
    aDstScanned := faScanTree(poDest.sRoot, poOpts.lFollowDir, poOpts.lFollowFile, aScanErrors, fsLoc("scanningExtras") poDest.sLabel, aDstRules, poOpts.lIncludeOnline, poRules.aInclude, poOpts.lIgnoreOutside, poOpts.lIgnoreFileLinks)
    for sError in aScanErrors
        paErrors.Push((plSeveral ? poDest.sRoot ": " : "") sError)
    if poRules.aInclude.Length   ; includes apply to destination extras too (exclusions already did)
        aDstScanned := faFilterList(aDstScanned, {aInclude: poRules.aInclude, aExclude: []}, true)
    oOutside := Map(), oOutside.CaseSense := false   ; links ignored in the source, and all under them
    if (poOpts.lIgnoreOutside && oApp.oMeta.Get("outsideLinks", "") != "")
        for sRelPath in StrSplit(oApp.oMeta["outsideLinks"], "|")
            oOutside[sRelPath] := true
    if (poOpts.lIgnoreFileLinks && oApp.oMeta.Get("fileLinks", "") != "")   ; a file there is not "only in the destination"
        for sRelPath in StrSplit(oApp.oMeta["fileLinks"], "|")
            oOutside[sRelPath] := true
    fPaintGrid("start")
    try for oDstEntry in aDstScanned {
        if (oOutside.Count && flUnderAny(oDstEntry.sRel, oOutside))
            continue
        if poListedKeys.Has(oDstEntry.sRel)
            continue
        oResult := foNewResult("", oDstEntry, 0, faPathNotes("", poDest.sRoot, oDstEntry.sRel), poDest)
        fEvaluate(oResult, poOpts)
        fAddResult(paResults, oResult)   ; kept even outside the size filter (shown if the filter changes)
        fPaintGrid("row")
    } finally
        fPaintGrid("end")
}

; Tells whether a relative path, or one of the folders above it, is a key of a Map.
flUnderAny(psRelPath, poPaths) {
    while (!poPaths.Has(psRelPath)) {
        if !(iSlash := InStr(psRelPath, "\", , -1))
            return false
        psRelPath := SubStr(psRelPath, 1, iSlash - 1)
    }
    return true
}

; Compares listing entries with one destination: each one is queried, evaluated and (unless equal, or
; missing while missing items are not listed) added to oApp.aResults and to the grid. Every entry processed is
; recorded in oApp.oComparedKeys. Stops on Cancel. When the content check is on, the files whose only difference
; is the dates are returned in aPendingContent; with poOpts.lDeferContent (size filter changed after a
; comparison) content is never checked: their "Content check" column says that instead.
; Returns {iCheckedCount, aPendingContent}.
;   paEntries - listing entries to compare (already filtered by rules, folders option and size filter);
;   poContext - oApp.oCompareContext {sSrcRoot, lSrcReachable, aDst, iHiddenMissing (updated), aRuleLines};
;   poDest    - destination, one of poContext.aDst {iIndex, sRoot, sLong, sLabel};
;   poOpts    - foGetOptions output used by the comparison;
;   piDone/piTotal - items compared before this call, and in all calls (taskbar progress; 0 = not shown).
foCompareBatch(paEntries, poContext, poDest, poOpts, piDone, piTotal) {
    aResults := oApp.aResults, aPendingContent := [], iCheckedCount := 0
    lDeferContent := poOpts.HasOwnProp("lDeferContent") && poOpts.lDeferContent
    fPaintGrid("start")
    try {
        for oSrcEntry in paEntries {
            if (oApp.lCancel)
                break
            iCheckedCount++
            oApp.oComparedKeys[fsResultKey(poDest, oSrcEntry)] := true
            oQuery := foQueryEntry(poDest.sLong "\" oSrcEntry.sRel, poOpts.lFollowFile)
            oResult := foNewResult(oSrcEntry, oQuery.lExists ? oQuery : "", oQuery.iErr, faPathNotes(poContext.sSrcRoot, poDest.sRoot, oSrcEntry.sRel), poDest)
            if (oSrcEntry.aNote != "")
                oResult.aNotes.Push(["noteSrc", oSrcEntry.aNote[1]])
            if (!flIsDirType(oSrcEntry.sKind) && flIsOnlineOnly(oSrcEntry.iAttr))
                oResult.aNotes.Push(["noteSrcOnline"])
            if (oQuery.lExists && oQuery.aNote != "")
                oResult.aNotes.Push(["noteDst", oQuery.aNote[1]])
            if (oQuery.lExists && !flIsDirType(oQuery.sKind) && flIsOnlineOnly(oQuery.iAttr))
                oResult.aNotes.Push(["noteDstOnline"])
            fEvaluate(oResult, poOpts)
            ; hardlinks are counted only where dates differ (the only files that can receive dates);
            ; for multi-link files the real dates come from the file record, not the listing cache
            if ((oResult.lDatesDiffer || oResult.lAttrDiffers) && oResult.oDst.sKind = "F") {
                oFileInfo := foReadFileInfo(poDest.sLong "\" oSrcEntry.sRel)
                oResult.oDst.iLinks := oFileInfo.iLinks
                if (oFileInfo.iLinks > 1) {
                    oResult.oDst.tCreatedFiletime := oFileInfo.tCreatedFiletime
                    oResult.oDst.tModifiedFiletime := oFileInfo.tModifiedFiletime
                    oResult.oDst.iAttr := oFileInfo.iAttr
                    fEvaluate(oResult, poOpts)   ; real dates + hardlink note
                }
            }
            oResult.lCheck := flSomethingToApply(oResult)
            ; different dates on same-size files: content is checked in the 2nd phase
            if (poOpts.lCheckContent && oResult.sCat = "dates" && oSrcEntry.sKind = "F" && oResult.oDst.sKind = "F") {
                if (lDeferContent || !flDatesToApply(oResult)) {   ; only "2. Compare with destination" checks content, and only for dates to be applied
                    oResult.lContentPending := true
                    fEvaluate(oResult, poOpts)
                } else
                    aPendingContent.Push(oResult)
            }
            if (oResult.sCat = "missing" && !poOpts.lMissing)
                poContext.iHiddenMissing += flResultShown(oResult) ? 1 : 0   ; counted, but not listed
            else if (oResult.sCat != "ok")
                fAddResult(aResults, oResult)
            fPaintGrid("row")
            fShowProgress(fsLoc("comparing", aResults.Length) poDest.sLabel, piDone + iCheckedCount, oSrcEntry.sRel, piTotal)
        }
    } finally
        fPaintGrid("end")
    return {iCheckedCount: iCheckedCount, aPendingContent: aPendingContent}
}

; Painting of the grid while rows arrive: twice a second instead of at every row, which took most of the time, and
; right after a change of the columns (fApplyColumnLayout). Always the whole grid: what is drawn over the cells
; (fDrawCell) would otherwise also stay at the old place.
;   psWhen - "start", "row" (after each item) or "end".
fPaintGrid(psWhen) {
    static iLast := 0
    if (psWhen = "row" && A_TickCount - iLast < 500 && !oApp.lLayoutChanged)
        return
    if (psWhen != "start")
        oUi.lv.Opt("+Redraw")
    if (psWhen = "row")   ; RDW_INVALIDATE | RDW_ERASE | RDW_UPDATENOW
        DllCall("RedrawWindow", "Ptr", oUi.lv.Hwnd, "Ptr", 0, "Ptr", 0, "UInt", 0x105), oApp.lLayoutChanged := false
    if (psWhen != "end")
        oUi.lv.Opt("-Redraw")
    iLast := A_TickCount
}

; Key of an item of a destination in oComparedKeys and oResultByRel.
fsResultKey(poDest, poSrcEntry) => poDest.iIndex "|" poSrcEntry.sRel

; Returns the results whose content will be checked in the order of the "Order" list: smallest first, largest
; first, or as listed (equal sizes keep the listing order).
;   paResults - results with an oSrc entry (files).
faContentOrder(paResults) {
    if (oUi.ddlOrder.Value = 3 || paResults.Length < 2)
        return paResults
    sLines := ""
    for iPosition, oResult in paResults {
        iKey := oUi.ddlOrder.Value = 2 ? 0x7FFFFFFFFFFFFFFF - oResult.oSrc.iSize : oResult.oSrc.iSize
        sLines .= Format("{:019}{:010}`n", iKey, iPosition)
    }
    aSorted := []
    Loop Parse Sort(RTrim(sLines, "`n")), "`n"
        aSorted.Push(paResults[Integer(SubStr(A_LoopField, 20))])
    return aSorted
}

; ----------------------------------------------------------------------------- size filter
; Parses a size field: a plain byte count or a number with a multiple suffix (k, m, g, t, p, any case;
; forms like "KiB" or "MB" are accepted too). The number is read first with the separators of the selected
; number format (EU 1.331,2 / US 1,331.2: thousands groups of exactly 3 digits); otherwise, without
; thousands separators, with "," or "." as the decimal mark (so EU "1.5" is 1,5 but "1.500" is 1500).
; The multiples follow the "Size units" selector (binary 1024 or SI 1000).
; Returns {lOk, lEmpty, fNumber (the typed number), iUnit (0 = bytes, 1 = k ... 5 = P), iBytes}.
;   psText - field text.
foParseSize(psText) {
    psText := Trim(psText)
    if (psText = "")
        return {lOk: true, lEmpty: true, fNumber: 0, iUnit: 0, iBytes: -1}
    lUseUS := oApp.sNumberStyle = "us"
    sThousandsRegex := lUseUS ? "," : "\.", sDecimalRegex := lUseUS ? "\." : ","
    ; group 1: grouped number in the selected format; group 2: plain number; group 3: multiple
    if !RegExMatch(psText, "i)^(?:(\d{1,3}(?:" sThousandsRegex "\d{3})+(?:" sDecimalRegex "\d+)?)|(\d+(?:[.,]\d+)?|[.,]\d+))"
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

; Reads both size fields. Returns {lOk, sError, iMinBytes (0 = no minimum), iMaxBytes (-1 = no maximum)};
; lOk is false (with the reason in sError) when a field is invalid or the minimum exceeds the maximum.
foReadSizeFilter() {
    oMinSize := foParseSize(oUi.edMinSize.Value), oMaxSize := foParseSize(oUi.edMaxSize.Value)
    sError := !oMinSize.lOk ? fsLoc("errMinSize", Trim(oUi.edMinSize.Value))
            : !oMaxSize.lOk ? fsLoc("errMaxSize", Trim(oUi.edMaxSize.Value)) : ""
    iMinBytes := (oMinSize.lOk && !oMinSize.lEmpty) ? oMinSize.iBytes : 0
    iMaxBytes := (oMaxSize.lOk && !oMaxSize.lEmpty) ? oMaxSize.iBytes : -1
    if (sError = "" && iMaxBytes >= 0 && iMinBytes > iMaxBytes)
        sError := fsLoc("errSizeRange")
    return {lOk: sError = "", sError: sError, iMinBytes: iMinBytes, iMaxBytes: iMaxBytes}
}

; Returns a size-field text for a number and a multiple, in the selected number format (foParseSize reads
; it back), with no trailing zeros and the multiple in lowercase so the number stays easy to read, e.g.
; "1.331,2m" (grouped) or "1331,2m" (not grouped), "1,5g", "0,25k", "256".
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
; text is left as typed. On focus the whole text is selected, ready to be replaced.
;   poSizeEdit - edMinSize or edMaxSize; plFocused - true on "Focus", false on "LoseFocus".
fOnSizeFieldFocus(poSizeEdit, plFocused) {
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
; quarter (,1 ,2 ,25 ,3 ... ,75 ... ,9; whole bytes when going down to bytes), with no rounding: e.g.
; binary 1,3g ▼ 1.331,2m, SI 1,3g ▼ 1.300m, 1536m ▲ 1,5g, but 1g ▲ would give 0,0009765625t, so nothing
; happens. Also does nothing on an empty or invalid field, on a typed number with more than 2 decimals,
; or past the smallest/largest multiple. The filter is then applied (fScheduleSizeFilter).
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
    fScheduleSizeFilter()
}

; Enables the size "⇄" button only while exactly one of the two size fields is filled (with both or
; none filled, swapping would mean nothing or an inverted range).
fUpdateSizeSwapButton() {
    if !oApp.lBusy
        oUi.btnSizeSwap.Enabled := (Trim(oUi.edMinSize.Value) = "") != (Trim(oUi.edMaxSize.Value) = "")
}

; Size "⇄" button: moves the value of the only filled size field to the other one (a minimum becomes a
; maximum and vice versa) and applies the filter.
fSwapSizeFields(*) {
    sMinText := oUi.edMinSize.Value
    oUi.edMinSize.Value := oUi.edMaxSize.Value
    oUi.edMaxSize.Value := sMinText
    fUpdateSizeSwapButton()
    fScheduleSizeFilter()
}

; Tells whether a size filter is in force (a minimum above 0 or a maximum).
flSizeFilterActive() => oApp.iMinBytes > 0 || oApp.iMaxBytes >= 0

; Tells whether an entry passes the size filter (inclusive limits); folders, absent entries and unknown
; sizes (unreachable symlink targets) always pass.
;   poEntry - listing/destination entry or "".
flInSizeRange(poEntry) {
    if (!poEntry || flIsDirType(poEntry.sKind) || poEntry.iSize < 0)
        return true
    return poEntry.iSize >= oApp.iMinBytes && (oApp.iMaxBytes < 0 || poEntry.iSize <= oApp.iMaxBytes)
}

; Tells whether a result passes the size filter, by its source size (or the destination's for items that
; only exist there, the same size the grid shows).
;   poResult - record from foNewResult.
flResultInSizeRange(poResult) => flInSizeRange(poResult.oSrc ? poResult.oSrc : poResult.oDst)

; Tells whether a result is listed: within the size filter and, for a folder, while "Include folders" is on.
flResultShown(poResult) => flResultInSizeRange(poResult)
    && (oUi.chkDirs.Value || !flIsDirType((poResult.oSrc ? poResult.oSrc : poResult.oDst).sKind))

; Returns the size filter as text, e.g. "≥ 1,00 MiB", "≤ 1,50 GiB", "1,00 MiB – 1,50 GiB" or "no limits".
fsSizeRangeText() {
    if !flSizeFilterActive()
        return fsLoc("sizeRangeNone")
    if (oApp.iMaxBytes < 0)
        return "≥ " fsFormatBytes(oApp.iMinBytes)
    if (oApp.iMinBytes <= 0)
        return "≤ " fsFormatBytes(oApp.iMaxBytes)
    return fsFormatBytes(oApp.iMinBytes) " – " fsFormatBytes(oApp.iMaxBytes)
}

; Applies the size filter 2 s from now; called again before that, the 2 s start over.
fScheduleSizeFilter() => SetTimer(fOnSizeFilterChanged, -2000)

; Tells whether the keyboard focus is in one of the two size fields.
flSizeFieldFocused() {
    hFocus := DllCall("GetFocus", "Ptr")
    return hFocus && (hFocus = oUi.edMinSize.Hwnd || hFocus = oUi.edMaxSize.Hwnd)
}

; 2 s after the focus left the size fields (or after "▲"/"▼", "⇄" or "Size units"): does nothing while one of
; the two fields has the focus, because the update disables them; leaving it schedules this again. Stores the
; new filter and, when there is a comparison, updates the grid (fRefreshSizeFilter). An invalid field is
; reported in the status bar and keeps the filter in force unchanged. Waits while another operation runs, while
; a dialog is open and while the mouse button is down: leaving the field by a click on another button must not
; disable that button before the click ends.
fOnSizeFilterChanged(*) {
    if flSizeFieldFocused()
        return
    if (oApp.lBusy || !DllCall("IsWindowEnabled", "Ptr", oMainWin.Hwnd)) {
        SetTimer(fOnSizeFilterChanged, -300)
        return
    }
    if GetKeyState("LButton", "P") {
        SetTimer(fOnSizeFilterChanged, -50)
        return
    }
    oFilter := foReadSizeFilter()
    if !oFilter.lOk {
        fSetStatus(oFilter.sError)
        return
    }
    if (oFilter.iMinBytes = oApp.iMinBytes && oFilter.iMaxBytes = oApp.iMaxBytes)
        return
    if !oApp.oCompareContext {
        oApp.iMinBytes := oFilter.iMinBytes, oApp.iMaxBytes := oFilter.iMaxBytes
        fSetStatus(fsLoc("sbSizeFilterSet", fsSizeRangeText()))
        return
    }
    fRefreshSizeFilter(oFilter)
}

; Applies a new size filter to the last comparison without scanning again: keeps the check state of the
; rows shown, compares only the candidates that entered the range and were never compared (same options as
; the comparison, but NEVER the content check: those files get a "content not checked" note and the status
; bar asks for "2. Compare with destination"), then refills the grid with the results within the range.
; Scan, Compare and the other buttons are disabled from the first line to the last.
;   poFilter - foReadSizeFilter output.
fRefreshSizeFilter(poFilter) {
    oApp.lRefreshing := true
    fSetBusy(true)
    try {
        oApp.lCancel := false, oApp.iLastTick := 0
        oContext := oApp.oCompareContext
        if !oContext   ; thrown away just before this function made the window busy
            return
        oApp.iMinBytes := poFilter.iMinBytes, oApp.iMaxBytes := poFilter.iMaxBytes
        fSetStatus(fsLoc("sbSizeFilterBusy", fsSizeRangeText()))
        fSnapshotChecks()
        oApp.lFilling := true, fRemoveGroups()
        oUi.lv.Opt("+NoSort")   ; new rows are appended live; row indexes must not move
        aNewEntries := [], iNewTotal := 0, iCheckedCount := 0
        for oDest in oContext.aDst {
            aNew := []
            for oSrcEntry in oApp.aCompareCandidates
                if (flInSizeRange(oSrcEntry) && !oApp.oComparedKeys.Has(fsResultKey(oDest, oSrcEntry)))
                    aNew.Push(oSrcEntry)
            aNewEntries.Push(aNew), iNewTotal += aNew.Length
        }
        oBatchOpts := oApp.oOpts.Clone(), oBatchOpts.lDeferContent := true
        for oDest in oContext.aDst
            if aNewEntries[A_Index].Length
                iCheckedCount += foCompareBatch(aNewEntries[A_Index], oContext, oDest, oBatchOpts, iCheckedCount, iNewTotal).iCheckedCount
        oApp.lFilling := false
        iShownCount := fRebuildGrid()
        iPendingShown := 0   ; rows shown whose content was left for the next "2. Compare with destination"
        for oResult in oApp.aResults
            if (oResult.HasOwnProp("lContentPending") && oResult.HasOwnProp("iRow") && oResult.sCat = "dates")
                iPendingShown++
        fSetStatus(fsLoc("sbSizeFilter", oApp.lCancel ? fsLoc("canceledTag") : "", fsSizeRangeText(), iShownCount
            , oApp.aResults.Length - iShownCount, iCheckedCount ? fsLoc("sbSizeFilterNew", iCheckedCount) : "")
            . (iPendingShown ? fsLoc("sbSizeFilterContent", iPendingShown) : ""))
    } finally {
        oUi.lv.Opt("-NoSort")
        oApp.lFilling := false
        oApp.lRefreshing := false   ; before the next line, which runs a button clicked meanwhile
        fSetBusy(false)
    }
}

; Stores the check state of every row shown in the grid in its result (lCheck), so rows hidden by the size
; filter come back with the same state.
fSnapshotChecks() {
    Loop oUi.lv.GetCount()
        oApp.aResults[Integer(oUi.lv.GetText(A_Index, iColumnIndex))].lCheck := false
    iRow := 0
    while (iRow := oUi.lv.GetNext(iRow, "C"))
        oApp.aResults[Integer(oUi.lv.GetText(iRow, iColumnIndex))].lCheck := true
}

; Refills the grid with the results that pass the size filter, destination by destination, in the listing order
; (destination-only items last), re-evaluated with the current options and with their stored check state. Returns
; the number of rows shown.
fRebuildGrid() {
    oApp.lBulkCheck := true, oApp.lFilling := true
    fRemoveGroups()
    oUi.lv.Opt("-Redraw")
    try {
        oUi.lv.Delete()
        aExtras := []   ; per destination
        for oDest in oApp.oCompareContext.aDst
            aExtras.Push([])
        for oResult in oApp.aResults
            if !oResult.oSrc
                aExtras[oResult.oDest.iIndex].Push(oResult)
        for oDest in oApp.oCompareContext.aDst {
            for oSrcEntry in oApp.aCompareCandidates
                if (oResult := oApp.oResultByRel.Get(fsResultKey(oDest, oSrcEntry), ""))
                    fShowResultIfInRange(oResult, true)
            for oResult in aExtras[oDest.iIndex]
                fShowResultIfInRange(oResult, true)
        }
    } finally {
        oUi.lv.Opt("+Redraw")
        oApp.lBulkCheck := false, oApp.lFilling := false
    }
    fApplyColumnLayout()
    return oUi.lv.GetCount()
}

; Adds a grid row for a result when it passes the size filter; otherwise forgets its row number.
;   poResult   - evaluated record; plEvaluate - true to re-evaluate it first (options or language may have
;                changed while it was hidden); a result that became equal is left unchecked.
fShowResultIfInRange(poResult, plEvaluate := false) {
    if !flResultShown(poResult) {
        if poResult.HasOwnProp("iRow")
            poResult.DeleteProp("iRow")
        return
    }
    if (plEvaluate) {
        fEvaluate(poResult, oApp.oOpts)
        if (poResult.sCat = "ok")
            poResult.lCheck := false
    }
    lNewColumns := flAddToGroupModes(poResult)
    poResult.iRow := oUi.lv.Add(poResult.lCheck ? "Check" : "", faRowFields(poResult)*)
    if lNewColumns
        fApplyColumnLayout(false)
}

; Returns the number of whole hours (signed, 1 to 14) when a time difference is a whole number of hours
; within 2 seconds (FAT stores times in 2-second steps), otherwise 0. Differences like these usually
; come from a time stored in the wrong time zone or with/without daylight saving.
;   piDelta100ns - time difference in 100 ns units.
fiWholeHourOffset(piDelta100ns) {
    fSeconds := piDelta100ns / 10000000
    iHours := Round(fSeconds / 3600)
    if (iHours = 0 || Abs(iHours) > 14)
        return 0
    return Abs(fSeconds - iHours * 3600) <= 2 ? iHours : 0
}

; Returns a whole-hour offset as signed text, e.g. "+3" or "-1".
;   piHours - non-zero number of hours.
fsSignedHours(piHours) => (piHours > 0 ? "+" : "-") Abs(piHours)

; Reads an item's own data from the destination (the last path component is not followed if it is a
; link) and returns an entry plus {lExists, iErr}; iErr is a Win32 code (0 = none or simply missing).
;   psPathLong - full long path (fsLongPath form); plFollowFile - as in faScanTree.
foQueryEntry(psPathLong, plFollowFile) {
    oFindData := Buffer(592, 0)
    hFindHandle := DllCall("FindFirstFileExW", "Str", psPathLong, "Int", 1, "Ptr", oFindData, "Int", 0, "Ptr", 0, "UInt", 0, "Ptr")
    if (hFindHandle = -1) {
        iLastError := A_LastError
        return {lExists: false, iErr: (iLastError = 2 || iLastError = 3) ? 0 : iLastError}
    }
    DllCall("FindClose", "Ptr", hFindHandle)
    oEntry := foEntryFromFindData(oFindData, "", psPathLong, plFollowFile)
    oEntry.lExists := true, oEntry.iErr := 0
    return oEntry
}

; Attributes that can be made the same on a volume: "not content indexed" only exists on NTFS and ReFS.
;   psRoot - folder on the volume, without the \\?\ prefix.
fiAttrMaskOf(psRoot) {
    oName := Buffer(2 * 64, 0)
    lOk := DllCall("GetVolumeInformationW", "Str", fsVolumePath(psRoot), "Ptr", 0, "UInt", 0, "Ptr", 0, "Ptr", 0, "Ptr", 0, "Ptr", oName, "UInt", 64)
    return lOk && !(StrGet(oName) ~= "i)^(NTFS|ReFS)$") ? iAttrMask & ~0x2000 : iAttrMask
}

; Label of the volume a folder is on; "" when it has none or cannot be read.
;   psRoot - folder on the volume, without the \\?\ prefix.
fsVolumeLabel(psRoot) {
    oLabel := Buffer(2 * 261, 0)
    lOk := DllCall("GetVolumeInformationW", "Str", fsVolumePath(psRoot), "Ptr", oLabel, "UInt", 261, "Ptr", 0, "Ptr", 0, "Ptr", 0, "Ptr", 0, "UInt", 0)
    return lOk ? StrGet(oLabel) : ""
}

; The attributes that the "Attributes" option copies, as letters (as in the "attrib" command): "R H", "A"...
fsAttrText(piAttributes) {
    sLetters := ""
    for sLetter, iBit in Map("A", 0x20, "H", 0x2, "I", 0x2000, "R", 0x1, "S", 0x4)
        if (piAttributes & iBit)
            sLetters .= (sLetters = "" ? "" : " ") sLetter
    return sLetters = "" ? fsLoc("attrNone") : sLetters
}

; Attributes that differ: "+" the ones only in the source (missing from the destination), "-" the ones only in the
; destination (extra), e.g. "+I -A".
fsAttrDiffText(piSrcAttributes, piDstAttributes) {
    sMissing := piSrcAttributes & ~piDstAttributes ? "+" StrReplace(fsAttrText(piSrcAttributes & ~piDstAttributes), " ", " +") : ""
    sExtra := piDstAttributes & ~piSrcAttributes ? "-" StrReplace(fsAttrText(piDstAttributes & ~piSrcAttributes), " ", " -") : ""
    return Trim(sMissing " " sExtra)
}

; Gives an item the attributes of another one, only those of a mask; the others stay as they are. A link is changed
; on the link itself. Returns "" or the system error message.
;   psPathLong - full long path; piAttributes - attributes to copy; piMask - which ones (fiAttrMaskOf).
fsSetAttributes(psPathLong, piAttributes, piMask) {
    iNow := DllCall("GetFileAttributesW", "Str", psPathLong, "UInt")
    if (iNow = 0xFFFFFFFF)
        return OSError(A_LastError).Message
    if !((iNow ^ piAttributes) & piMask)
        return ""
    iNew := (iNow & ~piMask | piAttributes & piMask) & 0x1831A7 & ~0x80   ; those Windows accepts here (cloud pin state kept)
    return DllCall("SetFileAttributesW", "Str", psPathLong, "UInt", iNew ? iNew : 0x80) ? "" : OSError(A_LastError).Message
}

; Tells whether a date that differs is one of those to be applied ("Modified date", "Created date").
;   poResult - evaluated record.
flDatesToApply(poResult) => (oUi.chkMod.Value && poResult.oDelta["mod"]) || (oUi.chkCre.Value && poResult.oDelta["cre"]) ? true : false

; Tells whether applying with the options as they are would change something in an item whose only differences are
; the dates or the attributes: these rows are checked by themselves.
;   poResult - evaluated record.
flSomethingToApply(poResult) => (poResult.sCat = "dates" || poResult.sCat = "attr")
    && (flDatesToApply(poResult) || (oUi.chkAttr.Value && poResult.oDelta["attr"])) ? true : false

; "Modified date", "Created date" and "Attributes": they only choose what is applied. The rows for which the option
; clicked makes the difference are checked (except files whose content is still to be checked) or unchecked; the
; others keep their check state.
;   psDelta - key of the option in oDelta.
fOnApplyOption(psDelta) {
    if (!oApp.lBusy && oApp.aResults.Length)
        fHoldGrid(fCheckForOption.Bind(psDelta))
    fUpdateButtonStates()
}

; The rows of fOnApplyOption.
fCheckForOption(psDelta) {
    lOn := (psDelta = "mod" ? oUi.chkMod : psDelta = "cre" ? oUi.chkCre : oUi.chkAttr).Value
    fSnapshotChecks()
    oChanged := Map()
    for oResult in oApp.aResults {
        if (!oResult.oDelta[psDelta] || (oResult.sCat != "dates" && oResult.sCat != "attr"))
            continue
        lOthers := (psDelta != "mod" && oUi.chkMod.Value && oResult.oDelta["mod"]) || (psDelta != "cre" && oUi.chkCre.Value && oResult.oDelta["cre"])
            || (psDelta != "attr" && oUi.chkAttr.Value && oResult.oDelta["attr"])
        if lOthers   ; already there because of another option: as the user left it
            continue
        lCheck := lOn && !(oResult.HasOwnProp("lContentPending") && !oResult.oContent)
        if (lCheck != oResult.lCheck)
            oResult.lCheck := lCheck, oChanged[oResult.iIndex] := true
    }
    if oChanged.Count {
        oApp.lBulkCheck := true
        oUi.lv.Opt("-Redraw")
        Loop oUi.lv.GetCount()
            if oChanged.Has(iIndex := Integer(oUi.lv.GetText(A_Index, iColumnIndex)))
                oUi.lv.Modify(A_Index, oApp.aResults[iIndex].lCheck ? "Check" : "-Check")
        oUi.lv.Opt("+Redraw")
        oApp.lBulkCheck := false
    }
}

; "Include folders": shows or hides the folders of the comparison, with the check state they had.
fOnShowDirs(*) {
    if (oApp.lBusy || !oApp.oCompareContext) {
        fApplyColumnLayout()
        return
    }
    fHoldGrid(() => (fSnapshotChecks(), fRebuildGrid()))
    iShownCount := oUi.lv.GetCount()
    fUpdateButtonStates()
    fSetStatus(fsLoc("sbDirs", iShownCount, oApp.aResults.Length - iShownCount))
}

; Classifies a result (ok, dates, attr, content, size, type, missing, extra, error) and builds its status
; and notes texts in the current language; it can run again later (after apply, on language/format
; change).
;   poResult - record from foNewResult; poOpts - foGetOptions output.
fEvaluate(poResult, poOpts) {
    oSrcEntry := poResult.oSrc, oDstEntry := poResult.oDst
    poResult.lWholeHours := false, poResult.lDatesDiffer := false, poResult.lAttrDiffers := false
    poResult.oDelta := oDelta := Map("size", "", "mod", "", "cre", "", "attr", "")   ; source - destination: bytes, 100 ns units, attributes
        ; that differ; 0 = equal, "" = nothing to compare, "?" = different, but by how much is unknown
    aNotes := []
    for aNote in poResult.aNotes
        aNotes.Push(fsNoteText(aNote))
    aParts := []
    if !oSrcEntry {
        poResult.sCat := "extra", aParts.Push(fsLoc("stOnlyDest"))
    } else if (poResult.iDstErr) {
        poResult.sCat := "error", aParts.Push(fsLoc("stDestError")), aNotes.Push(OSError(poResult.iDstErr).Message)
    } else if !oDstEntry {
        poResult.sCat := "missing", aParts.Push(fsLoc("stMissing"))
    } else {
        lTypeDiffers := fsCompareClass(oSrcEntry.sKind) != fsCompareClass(oDstEntry.sKind)
        lSizeDiffers := !lTypeDiffers && !flIsDirType(oSrcEntry.sKind) && oSrcEntry.iSize != oDstEntry.iSize
        iDeltaModified := fiTimeDelta(oSrcEntry.tModifiedFiletime + poOpts.iShift * 10000000, oDstEntry.tModifiedFiletime)
        iDeltaCreated := fiTimeDelta(oSrcEntry.tCreatedFiletime + poOpts.iShift * 10000000, oDstEntry.tCreatedFiletime)
        oDelta["mod"] := iDeltaModified, oDelta["cre"] := iDeltaCreated
        if !lTypeDiffers {
            if !flIsDirType(oSrcEntry.sKind)
                oDelta["size"] := lSizeDiffers && (oSrcEntry.iSize < 0 || oDstEntry.iSize < 0) ? "?" : oSrcEntry.iSize - oDstEntry.iSize
            oDelta["attr"] := (oSrcEntry.iAttr ^ oDstEntry.iAttr) & poResult.oDest.iAttrMask
        }
        lModifiedDiffers := iDeltaModified != 0
        lCreatedDiffers := iDeltaCreated != 0
        if (lTypeDiffers)
            aParts.Push(fsLoc("stType"))
        if (lSizeDiffers)
            aParts.Push(fsLoc("stSize"))
        ; whole-hour offsets (1 to 14 h) usually mean a time stored with the wrong time zone/DST
        iModifiedHours := lModifiedDiffers ? fiWholeHourOffset(iDeltaModified) : 0
        iCreatedHours := lCreatedDiffers ? fiWholeHourOffset(iDeltaCreated) : 0
        if (lModifiedDiffers)
            aParts.Push(fsLoc("stMod") (iModifiedHours ? fsLoc("stHours", fsSignedHours(iModifiedHours)) : ""))
        if (lCreatedDiffers)
            aParts.Push(fsLoc("stCre") (iCreatedHours ? fsLoc("stHours", fsSignedHours(iCreatedHours)) : ""))
        poResult.lWholeHours := (iModifiedHours || iCreatedHours) ? true : false
        if (poResult.lWholeHours)
            aNotes.Push(fsLoc("noteTimeZone"))
        poResult.lDatesDiffer := (lModifiedDiffers || lCreatedDiffers) ? true : false
        poResult.lAttrDiffers := !lTypeDiffers && oDelta["attr"] ? true : false
        if poResult.lAttrDiffers
            aParts.Push(fsLoc("stAttr"))
        poResult.sCat := lTypeDiffers ? "type" : lSizeDiffers ? "size" : (lModifiedDiffers || lCreatedDiffers) ? "dates" : poResult.lAttrDiffers ? "attr" : "ok"
        if (poResult.oContent) {
            if (poResult.oContent.lDiffers && poResult.sCat = "dates")   ; dates alone are not enough: the content differs
                poResult.sCat := "content", aParts.InsertAt(1, fsLoc("stContent"))
        }
        if !aParts.Length
            aParts.Push(fsLoc("stEqual"))
    }
    sStatusText := fsJoinArray(aParts, ", ")
    switch poResult.sApplyState {
        case "ok":
            sStatusText := fsLoc("stApplied") (poResult.sCat = "ok" ? "" : fsLoc("stStill", sStatusText))
        case "diff":
            sStatusText := fsLoc("stAppliedDiffers", sStatusText), aNotes.Push(fsLoc("noteFsResolution"))
        case "fail":
            sStatusText := fsLoc("stApplyFailed"), aNotes.Push(poResult.sApplyError)
        case "skipHardlink":
            sStatusText := fsLoc("stSkippedHardlinks", poResult.iLinksAtApply)
    }
    ; how a file with several hardlinks was handled when applying
    if (poResult.HasOwnProp("sHardlinkAction")) {
        if (poResult.sHardlinkAction = "all")
            aNotes.Push(fsLoc("noteHardlinkAll", poResult.iLinksAtApply))
        else if (poResult.sHardlinkAction = "copy")
            aNotes.Push(fsLoc("noteHardlinkCopied"))
        else if (poResult.sHardlinkAction = "copyNoSecurity")
            aNotes.Push(fsLoc("noteHardlinkCopied")), aNotes.Push(fsLoc("noteCopyNoSecurity"))
        else if (poResult.sHardlinkAction = "copyNoOwner")
            aNotes.Push(fsLoc("noteHardlinkCopied")), aNotes.Push(fsLoc("noteCopyNoOwner"))
    }
    poResult.sContent := poResult.oContent ? fsNoteText(poResult.oContent.aNote)
        : poResult.HasOwnProp("lContentPending") && poResult.sCat = "dates" ? fsLoc("ctPending") : ""
    poResult.sStatus := sStatusText
    poResult.sObs := fsJoinArray(aNotes, "; ")
}

; Returns notes about long paths (over 259 characters) in the source and in the destination.
;   psSrcRoot - source root ("" to skip); psDstRoot - destination root; psRelPath - relative path.
faPathNotes(psSrcRoot, psDstRoot, psRelPath) {
    aNotes := []
    if (psSrcRoot != "" && (iSrcLength := StrLen(psSrcRoot) + 1 + StrLen(psRelPath)) > 259)
        aNotes.Push(["noteLongSrc", iSrcLength])
    if ((iDstLength := StrLen(psDstRoot) + 1 + StrLen(psRelPath)) > 259)
        aNotes.Push(["noteLongDst", iDstLength])
    return aNotes
}

; Appends a result to the list and, when it passes the size filter, to the grid right away (live filling).
;   paResults - oApp.aResults array; poResult - record from foNewResult (already evaluated).
fAddResult(paResults, poResult) {
    paResults.Push(poResult)
    poResult.iIndex := paResults.Length
    if poResult.oSrc
        oApp.oResultByRel[fsResultKey(poResult.oDest, poResult.oSrc)] := poResult
    fShowResultIfInRange(poResult)
}

; Rewrites the grid row of a result that is already shown (used during the analysis).
;   poResult - record with an "iRow" property (set by fAddResult).
fUpdateResultRow(poResult) {
    if poResult.HasOwnProp("iRow")
        oUi.lv.Modify(poResult.iRow, poResult.lCheck ? "Check" : "-Check", faRowFields(poResult)*)
}

; Returns the column values of a grid row for a result: the visible columns (aColumnKeys), then the hidden result
; index and an empty sort key.
;   poResult - evaluated record.
faRowFields(poResult) {
    oSrcEntry := poResult.oSrc, oDstEntry := poResult.oDst, oDelta := poResult.oDelta, iMask := poResult.oDest.iAttrMask
    sRelPath := oSrcEntry ? oSrcEntry.sRel : oDstEntry.sRel
    if (oSrcEntry && oDstEntry && fsCompareClass(oSrcEntry.sKind) != fsCompareClass(oDstEntry.sKind))
        sKindText := fsKindName(oSrcEntry.sKind) " → " fsKindName(oDstEntry.sKind)
    else
        sKindText := fsKindName(oSrcEntry ? oSrcEntry.sKind : oDstEntry.sKind)
    sNotes := poResult.sObs
    if (poResult.sContent != "" && oUi.chkContent.Value && !oApp.lShowContent)   ; only created dates differ: no column for it
        sNotes := fsLoc("colContent") ": " poResult.sContent (sNotes = "" ? "" : "; " sNotes)
    aFields := [poResult.sStatus, sKindText, fsSymlinkText(poResult), poResult.oDest.sVolume, poResult.oDest.sRoot, sRelPath
        , fsSizeText(oSrcEntry), fsSizeDeltaText(oDelta["size"]), fsSizeText(oDstEntry)
        , oSrcEntry ? fsFileTimeToText(oSrcEntry.tModifiedFiletime) : "", fsDeltaText(oDelta["mod"]), oDstEntry ? fsFileTimeToText(oDstEntry.tModifiedFiletime) : ""
        , poResult.sContent
        , oSrcEntry ? fsFileTimeToText(oSrcEntry.tCreatedFiletime) : "", fsDeltaText(oDelta["cre"]), oDstEntry ? fsFileTimeToText(oDstEntry.tCreatedFiletime) : ""
        , oSrcEntry ? fsAttrText(oSrcEntry.iAttr & iMask) : "", oDelta["attr"] ? fsAttrDiffText(oSrcEntry.iAttr & iMask, oDstEntry.iAttr & iMask) : ""
        , oDstEntry ? fsAttrText(oDstEntry.iAttr & iMask) : ""
        , fiLinksOf(poResult) > 1 ? fiLinksOf(poResult) : "", sNotes, poResult.iIndex, ""]
    if !oSrcEntry   ; one column for both sides: it shows the only value there is
        for oGroup in aDiffGroups
            if (oApp.oGroupMode[oGroup.sKey] != "diff")
                aFields[oGroup.iFirst] := aFields[oGroup.iFirst + 2]
    return aFields
}

; Grid custom draw (NM_CUSTOMDRAW): draws again the cells that the grid cannot draw as wanted (fDrawCell: paths that do
; not fit, with the icon of the item; values of the differences), and paints every other row with a background slightly darker than the system
; window color, making long lists easier to read. Rows are striped by their position on screen,
; so sorting keeps the alternation; selected rows keep the normal system highlight.
;   poListView - the grid; piParam - pointer to an NMLVCUSTOMDRAW structure.
; Returns the custom-draw flags expected by the ListView for each drawing stage.
fOnGridCustomDraw(poListView, piParam) {
    static iStripeColor := fiStripeColor()
    iDrawStage := NumGet(piParam, 24, "UInt")              ; NMCUSTOMDRAW.dwDrawStage (after the 24-byte NMHDR)
    if (iDrawStage = 0x1) {                                 ; CDDS_PREPAINT: ask for one notification per row
        SetTimer(fAlignGrid, -80)   ; scrolled, or a group collapsed or expanded: once it stops
        if (!oApp.oStripes.Count && fiSnappedGridHeight() != foWindowSize(poListView.Hwnd).iHeight)   ; the horizontal scroll bar came or went
            SetTimer(fSnapGridHeight, -10)
        return 0x20                                         ; CDRF_NOTIFYITEMDRAW
    }
    if (iDrawStage = 0x10001 || iDrawStage = 0x10002) {     ; CDDS_ITEMPREPAINT, CDDS_ITEMPOSTPAINT
        iRow := NumGet(piParam, 56, "UPtr")                 ; NMCUSTOMDRAW.dwItemSpec = row index (0-based, on screen)
        lSelected := SendMessage(0x102C, iRow, 0x2, poListView)   ; LVM_GETITEMSTATE, LVIS_SELECTED
        ; position on screen: the item index, or its position inside its group in group view
        lStriped := (oApp.oStripes.Count ? oApp.oStripes.Get(iRow, false) : Mod(iRow, 2) = 1) && !lSelected
        if (iDrawStage = 0x10002) {
            iBackColor := lStriped ? iStripeColor : DllCall("GetSysColor", "Int", 5, "UInt"), iTextColor := 8   ; COLOR_WINDOW, COLOR_WINDOWTEXT
            if lSelected {   ; as the grid paints it: COLOR_HIGHLIGHT, or COLOR_BTNFACE while the focus is elsewhere
                lFocused := DllCall("GetFocus", "Ptr") = poListView.Hwnd
                iBackColor := DllCall("GetSysColor", "Int", lFocused ? 13 : 15, "UInt"), iTextColor := lFocused ? 14 : 18
            }
            iTextColor := DllCall("GetSysColor", "Int", iTextColor, "UInt")
            hDc := NumGet(piParam, 32, "Ptr")   ; NMCUSTOMDRAW.hdc
            fDrawCell(poListView, hDc, iRow, iDestColumn, iBackColor, iTextColor)
            fDrawCell(poListView, hDc, iRow, iPathColumn, iBackColor, iTextColor, , fiIconOfRow(poListView, iRow))
            for oGroup in aDiffGroups
                if (oGroup.sKey != "attr")   ; centered as a whole: the grid does it
                    fDrawCell(poListView, hDc, iRow, oGroup.iFirst + 1, iBackColor, iTextColor, true)
            return 0
        }
        if lStriped
            NumPut("UInt", iStripeColor, piParam, 84)       ; NMLVCUSTOMDRAW.clrTextBk
        return 0x2 | 0x10                                   ; CDRF_NEWFONT: use the changed colors; CDRF_NOTIFYPOSTPAINT
    }
    return 0                                                ; CDRF_DODEFAULT
}

; Draws a cell again, over what the grid has just drawn: a path that does not fit, cut in the middle (the grid cuts it
; at the end), one with an icon at its left, or a value aligned to the right under a centered title (the grid aligns both alike).
;   poListView - the grid; phDc - its device context; piRow - 0-based row; piColumn - 1-based column;
;   piBackColor/piTextColor - colors of the row; plRight - a value to the right, instead of a path;
;   piIcon - icon at the left of the text, index in the list of foSmallIcons (-1 = none).
fDrawCell(poListView, phDc, piRow, piColumn, piBackColor, piTextColor, plRight := false, piIcon := -1) {
    static oWidths := Map()   ; width of each column when it was last drawn
    oRect := Buffer(16, 0), NumPut("Int", 0, "Int", piColumn - 1, oRect)   ; in: LVIR_BOUNDS, column
    if !SendMessage(0x1038, piRow, oRect, poListView)                      ; LVM_GETSUBITEMRECT
        return
    iLeft := NumGet(oRect, 0, "Int"), iTop := NumGet(oRect, 4, "Int"), iRight := NumGet(oRect, 8, "Int"), iBottom := NumGet(oRect, 12, "Int")
    if (iRight - iLeft < 16 || iRight <= 0 || (sText := poListView.GetText(piRow + 1, piColumn)) = "")   ; hidden, or scrolled out
        return
    if (oWidths.Get(piColumn, 0) != iRight - iLeft)   ; column resized: the grid repaints only a part of it, the cut may move
        oWidths[piColumn] := iRight - iLeft, DllCall("InvalidateRect", "Ptr", poListView.Hwnd, "Ptr", 0, "Int", 0)
    hOldFont := DllCall("SelectObject", "Ptr", phDc, "Ptr", SendMessage(0x31, 0, 0, poListView), "Ptr")   ; WM_GETFONT
    iRoom := piIcon >= 0 ? foSmallIcons().iRoom : 0
    sShown := plRight ? sText : fsEllipsisMiddle(phDc, sText, iRight - iLeft - 12 - iRoom)   ; 6 px on each side, as the grid leaves
    if (plRight || iRoom || sShown != sText) {
        NumPut("Int", iLeft + 1, "Int", iTop + 1, "Int", iRight - 1, "Int", iBottom - 1, oRect)   ; inside the lines
        hBrush := DllCall("CreateSolidBrush", "UInt", piBackColor, "Ptr")
        DllCall("FillRect", "Ptr", phDc, "Ptr", oRect, "Ptr", hBrush), DllCall("DeleteObject", "Ptr", hBrush)
        iOldColor := DllCall("SetTextColor", "Ptr", phDc, "UInt", piTextColor, "UInt"), iOldMode := DllCall("SetBkMode", "Ptr", phDc, "Int", 1)
        if (iRoom && iRight - iLeft > iRoom + 6)   ; ILD_TRANSPARENT
            DllCall("comctl32\ImageList_Draw", "Ptr", foSmallIcons().hList, "Int", piIcon, "Ptr", phDc, "Int", iLeft + 4, "Int", iTop + (iBottom - iTop - foSmallIcons().iHeight) // 2, "UInt", 0x1)
        NumPut("Int", iLeft + 6 + iRoom, "Int", iTop, "Int", iRight - (plRight ? 6 : 4), "Int", iBottom, oRect)
        ; SINGLELINE | VCENTER | NOPREFIX; and RIGHT | END_ELLIPSIS
        DllCall("DrawTextW", "Ptr", phDc, "Str", sShown, "Int", -1, "Ptr", oRect, "UInt", plRight ? 0x8826 : 0x824)
        DllCall("SetTextColor", "Ptr", phDc, "UInt", iOldColor), DllCall("SetBkMode", "Ptr", phDc, "Int", iOldMode)
    }
    DllCall("SelectObject", "Ptr", phDc, "Ptr", hOldFont, "Ptr")
}

; Icon of the item in a row of the grid: that of a folder, or the one Windows gives to files with its extension.
; Returns its index in the list of foSmallIcons, -1 when there is none.
;   poListView - the grid; piRow - 0-based row.
fiIconOfRow(poListView, piRow) {
    static oIcons := Map()   ; already asked for, by extension ("\" = folder: no extension has it)
    if !(sIndex := poListView.GetText(piRow + 1, iColumnIndex))
        return -1
    oResult := oApp.aResults[Integer(sIndex)], oEntry := oResult.oSrc ? oResult.oSrc : oResult.oDst
    if flIsDirType(oEntry.sKind)
        sExtension := "\"
    else
        SplitPath(oEntry.sRel, , , &sExtension), sExtension := StrLower(sExtension)
    if !oIcons.Has(sExtension) {
        oInfo := Buffer(696, 0)   ; SHFILEINFOW (x64)
        ; SYSICONINDEX | USEFILEATTRIBUTES | SMALLICON: only the name counts, no file or drive is read
        lFound := DllCall("shell32\SHGetFileInfoW", "Str", sExtension = "\" ? "folder" : "file" (sExtension = "" ? "" : "." sExtension)
            , "UInt", sExtension = "\" ? 0x10 : 0x80, "Ptr", oInfo, "UInt", 696, "UInt", 0x4011, "Ptr")
        oIcons[sExtension] := lFound ? NumGet(oInfo, 8, "Int") : -1
    }
    return oIcons[sExtension]
}

; Small icons of the system: {hList (image list, owned by Windows), iHeight, iRoom (width taken in a cell, with the gap)}.
foSmallIcons() {
    static oIcons := ""
    if !oIcons {
        oInfo := Buffer(696, 0), iWidth := 16, iHeight := 16
        hList := DllCall("shell32\SHGetFileInfoW", "Str", "file", "UInt", 0x80, "Ptr", oInfo, "UInt", 696, "UInt", 0x4011, "Ptr")
        if hList
            DllCall("comctl32\ImageList_GetIconSize", "Ptr", hList, "Int*", &iWidth, "Int*", &iHeight)
        oIcons := {hList: hList, iHeight: iHeight, iRoom: hList ? iWidth + 2 : 0}
    }
    return oIcons
}

; A path cut right before its last part ("folder\sub…\file.txt") to fit a width, like the "path_ellipsis" of Everything:
; the file name stays whole and the start of the path gets the rest of the room. When not even the name fits (or
; there is no folder), the cut is in the middle. Returns the text as it is when it fits.
;   phDc - device context with the font selected; psText - the path; piWidth - room, in pixels.
fsEllipsisMiddle(phDc, psText, piWidth) {
    iLength := StrLen(psText), oWidths := Buffer(4 * iLength, 0), oSize := Buffer(8, 0)
    ; oWidths: width of the first 1, 2, 3... characters
    if !DllCall("GetTextExtentExPointW", "Ptr", phDc, "Str", psText, "Int", iLength, "Int", 0, "Ptr", 0, "Ptr", oWidths, "Ptr", oSize)
        return psText
    iTotal := NumGet(oSize, 0, "Int")
    if (iTotal <= piWidth)
        return psText
    DllCall("GetTextExtentPoint32W", "Ptr", phDc, "Str", "…", "Int", 1, "Ptr", oSize)
    iRoom := Max(piWidth - NumGet(oSize, 0, "Int"), 0), iTail := iRoom // 2
    if (iSlash := InStr(psText, "\", , -1)) {
        iName := iTotal - (iSlash > 1 ? NumGet(oWidths, 4 * (iSlash - 2), "Int") : 0)   ; with its "\"
        if (iName <= iRoom)
            iTail := iName
    }
    iHead := 0   ; characters kept at the start
    while (iHead < iLength && NumGet(oWidths, 4 * iHead, "Int") <= iRoom - iTail)
        iHead++
    iSkip := iHead   ; characters left out, counted from the start
    while (iSkip < iLength && iTotal - (iSkip ? NumGet(oWidths, 4 * (iSkip - 1), "Int") : 0) > iTail)
        iSkip++
    ; never half of a character made of two (surrogate pair)
    if (iHead && Ord(SubStr(psText, iHead, 1)) >> 10 = 0x36)
        iHead--
    if (iSkip < iLength && (NumGet(StrPtr(psText), 2 * iSkip, "UShort") >> 10) = 0x37)
        iSkip++
    return SubStr(psText, 1, iHead) "…" SubStr(psText, iSkip + 1)
}

; Returns the stripe color: the system window background (COLOR_WINDOW) about 5% darker, as a COLORREF
; (0x00BBGGRR), so it follows the Windows color scheme instead of a fixed color.
fiStripeColor() {
    iWindowColor := DllCall("GetSysColor", "Int", 5, "UInt")   ; COLOR_WINDOW
    iRed := iWindowColor & 0xFF, iGreen := (iWindowColor >> 8) & 0xFF, iBlue := (iWindowColor >> 16) & 0xFF
    return Round(iRed * 0.95) | (Round(iGreen * 0.95) << 8) | (Round(iBlue * 0.95) << 16)
}

; Grid "ColClick" event, toggling ascending/descending (first click: ascending). The size and difference columns sort
; by their real values (bytes, time with its sign), written to a hidden "Float" column (64-bit safe); rows without a
; difference go last in both directions, and those with nothing to compare after them. The other columns use the
; grid's built-in sorting. Nothing is sorted while an operation runs (fSetBusy).
;   poListView - the grid; piColumnNumber - clicked column (1-based).
fOnGridColumnClick(poListView, piColumnNumber) {
    static oDescendingByColumn := Map()
    if oApp.lBusy
        return
    SetTimer(fRestripe, -30)   ; after the sort (the built-in one runs around this event)
    oGroup := foDiffGroupOf(piColumnNumber)
    if (!oGroup || oGroup.sKey = "attr")
        return
    iPart := piColumnNumber - oGroup.iFirst + 1
    if (oGroup.sKey != "size" && iPart != 2)
        return
    lDescending := !oDescendingByColumn.Get(piColumnNumber, true)
    oDescendingByColumn[piColumnNumber] := lDescending
    fHoldGrid(fSortByValue.Bind(poListView, oGroup, iPart, lDescending))
}

; The sort of fOnGridColumnClick by the real values.
;   poListView - the grid; poGroup - entry of aDiffGroups; piPart - 1 source, 2 difference, 3 destination;
;   plDescending - largest first.
fSortByValue(poListView, poGroup, piPart, plDescending) {
    sLastKey := plDescending ? "-99999999999999999999" : "99999999999999999999"   ; both beyond any real value
    sSameKey := plDescending ? "-88888888888888888888" : "88888888888888888888"
    poListView.Opt("-Redraw")
    Loop poListView.GetCount() {
        oResult := oApp.aResults[Integer(poListView.GetText(A_Index, iColumnIndex))]
        xKey := piPart = 2 ? oResult.oDelta[poGroup.sKey] : fiSizeOfPart(oResult, piPart)
        if !IsNumber(xKey)
            xKey := sLastKey
        else if (piPart = 2 && xKey = 0)
            xKey := sSameKey
        poListView.Modify(A_Index, "Col" iSortColumn, xKey)
    }
    poListView.ModifyCol(iSortColumn, plDescending ? "SortDesc" : "Sort")
    poListView.Opt("+Redraw")
}

; Exact size shown in the "Size" column of the source (1) or of the destination (3); "" for folders, absent items and
; unknown sizes. In a single column, an item only in the destination has its size in the first one.
fiSizeOfPart(poResult, piPart) {
    oEntry := piPart = 3 || (!poResult.oSrc && oApp.oGroupMode["size"] != "diff") ? poResult.oDst : poResult.oSrc
    return oEntry ? fiSizeOfEntry(oEntry) : ""
}

; Exact size of a listing/destination entry ("" for folders and unknown sizes).
fiSizeOfEntry(poEntry) => flIsDirType(poEntry.sKind) || poEntry.iSize < 0 ? "" : poEntry.iSize

; ----------------------------------------------------------------------------- group by (as in ArchiveRepacker)
; Columns offered in "Group by": the visible ones but the path.
faGroupableColumns() {
    aColumns := []
    for iColumn in faVisibleColumns()
        if (iColumn != iPathColumn)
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
    fHoldGrid(fApplyGrouping)
}

fRemoveGroups() {
    oApp.oStripes := Map()
    SendMessage(0x10A0, 0, 0, oUi.lv)   ; LVM_REMOVEALLGROUPS
    SendMessage(0x109D, 0, 0, oUi.lv)   ; LVM_ENABLEGROUPVIEW off
}

; Groups the grid by the column chosen in "Group by" (native ListView groups). Ranges and days come in order,
; other values in the order they appear in the grid. Works by row position: only inside fHoldGrid or an operation.
fApplyGrouping() {
    fRemoveGroups()
    if (oUi.ddlGroup.Value <= 1 || !oUi.lv.GetCount())
        return
    iColumn := faGroupableColumns()[oUi.ddlGroup.Value - 1]
    oGroups := Map(), aGroups := [], aRowGroups := []
    Loop oUi.lv.GetCount() {
        oResult := oApp.aResults[Integer(oUi.lv.GetText(A_Index, iColumnIndex))]
        oValue := foGroupValue(iColumn, oResult, Trim(oUi.lv.GetText(A_Index, iColumn)))
        if !oGroups.Has(oValue.sText) {
            oGroups[oValue.sText] := oValue, oValue.iGroup := oGroups.Count
            oValue.iFiles := 0, oValue.iFolders := 0, oValue.iBytes := 0, oValue.lSized := false
            iLow := 1, iHigh := aGroups.Length + 1   ; insertion by rank, equal ranks as they come
            while (iLow < iHigh) {
                iMiddle := (iLow + iHigh) // 2
                if (aGroups[iMiddle].iRank > oValue.iRank)
                    iHigh := iMiddle
                else
                    iLow := iMiddle + 1
            }
            aGroups.InsertAt(iLow, oValue)
        }
        oGroup := oGroups[oValue.sText], oEntry := oResult.oSrc ? oResult.oSrc : oResult.oDst
        if flIsDirType(oEntry.sKind)
            oGroup.iFolders++
        else {
            oGroup.iFiles++
            if (oEntry.iSize >= 0)
                oGroup.iBytes += oEntry.iSize, oGroup.lSized := true
        }
        aRowGroups.Push(oGroup.iGroup)
    }
    SendMessage(0x109D, 1, 0, oUi.lv)   ; LVM_ENABLEGROUPVIEW
    oUi.lv.Opt("-Redraw")
    oApp.aGroupIds := []
    for oValue in aGroups {
        oApp.aGroupIds.Push(oValue.iGroup)
        sTitle := fsGroupTitle(oValue)
        oGroup := Buffer(152, 0)                         ; LVGROUP (x64)
        NumPut("UInt", 152, oGroup, 0)
        NumPut("UInt", 0x15, oGroup, 4)                  ; LVGF_HEADER | LVGF_STATE | LVGF_GROUPID
        NumPut("Ptr", StrPtr(sTitle), oGroup, 8)   ; pszHeader
        NumPut("Int", oValue.iGroup, oGroup, 36)         ; iGroupId
        NumPut("UInt", 0x8, oGroup, 40)                  ; stateMask: LVGS_COLLAPSIBLE
        NumPut("UInt", 0x8, oGroup, 44)                  ; state
        SendMessage(0x1091, -1, oGroup.Ptr, oUi.lv)      ; LVM_INSERTGROUP
    }
    for iGridRow, iGroup in aRowGroups {
        oItem := Buffer(88, 0)                           ; LVITEMW (x64)
        NumPut("UInt", 0x100, oItem, 0)                  ; LVIF_GROUPID
        NumPut("Int", iGridRow - 1, oItem, 4)
        NumPut("Int", iGroup, oItem, 52)
        SendMessage(0x104C, 0, oItem.Ptr, oUi.lv)        ; LVM_SETITEMW
    }
    fComputeStripes()
    oUi.lv.Opt("+Redraw")
    fLevelGroupTitles()   ; Windows only places the groups while the grid is not held
}

; Title of a group: its value, how many files and folders it has and the size of the files, e.g.
; "Modified date  —  1,234 files, 5 folders, 56.7 MiB" (the same format as in ArchiveRepacker). Folders only when there
; are some, the size only when it is known.
;   poGroup - from fApplyGrouping: {sText, iFiles, iFolders, iBytes, lSized}.
fsGroupTitle(poGroup) {
    aParts := []
    if poGroup.iFiles
        aParts.Push(poGroup.iFiles = 1 ? fsLoc("groupFile") : fsLoc("groupFiles", poGroup.iFiles))
    if poGroup.iFolders
        aParts.Push(poGroup.iFolders = 1 ? fsLoc("groupFolder") : fsLoc("groupFolders", poGroup.iFolders))
    if poGroup.lSized
        aParts.Push(fsFormatBytes(poGroup.iBytes))
    return poGroup.sText "  —  " fsJoinArray(aParts, ", ")
}

; Rows with the darker background in group view, where they alternate inside each group; also what fAlignGrid needs:
; first row (0-based) and number of rows of each group (oApp.oGroupRows), distance between two rows (oApp.iGroupPitch).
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
            if (++oRows.iRows = 2 && !iPitch)
                iPitch := fiRowTop(A_Index - 1) - fiRowTop(oRows.iFirst)
        }
        if !iPitch {   ; no group with two rows: the height of one and the line under it
            SendMessage(0x100E, 0, (oRect := Buffer(16, 0)).Ptr, oUi.lv)   ; LVM_GETITEMRECT, LVIR_BOUNDS
            iPitch := NumGet(oRect, 12, "Int") - NumGet(oRect, 4, "Int") + 1
        }
    }
    oApp.oGroupRows := oGroupRows, oApp.iGroupPitch := iPitch, oApp.oStripes := oStripes   ; all at once: painting and fAlignGrid use them
}

; Makes a group title take the height of a row (it is a little higher), so that the grid always holds a whole number of
; both: the space between the groups gives the difference. Measured between the first two groups, for any font and scale.
fLevelGroupTitles() {
    static iMargin := 0
    if (oApp.aGroupIds.Length < 2)
        return
    oUpper := foGroupArea(oApp.aGroupIds[1]), oLower := foGroupArea(oApp.aGroupIds[2])
    iTitle := oLower.iFirst - oUpper.iFirst - oUpper.iRows * oApp.iGroupPitch
    if (iTitle = oApp.iGroupPitch || iTitle < 1 || iTitle > 3 * oApp.iGroupPitch)   ; done, or not placed yet
        return
    iMargin += oApp.iGroupPitch - iTitle
    oMetrics := Buffer(48, 0), NumPut("UInt", 48, "UInt", 0x1, "UInt", 0, "Int", iMargin, "UInt", 0, "Int", iMargin, oMetrics)   ; LVGROUPMETRICS, LVGMF_BORDERSIZE
    SendMessage(0x109B, 0, oMetrics.Ptr, oUi.lv)   ; LVM_SETGROUPMETRICS
}

; Sorting moved the rows of the groups: alternates them again.
fRestripe() {
    if oApp.oStripes.Count
        fComputeStripes(), oUi.lv.Redraw()
}

; Group of a row for a column: {sText (group title), iRank (order; 0 = as it comes)}. Sizes and differences go by
; range, dates by day, destinations in their order, any other column by its text.
;   piColumn - column number; poResult - result of the row; psText - text of the cell.
foGroupValue(piColumn, poResult, psText) {
    iLast := 0x7FFFFFFFFFFFFFFF
    if (oGroup := foDiffGroupOf(piColumn)) {
        iPart := piColumn - oGroup.iFirst + 1, xDelta := poResult.oDelta[oGroup.sKey]
        if (iPart = 2 && xDelta = 0 && xDelta != "")   ; empty cell, but there are two values and they are the same
            return {sText: fsLoc("groupSame"), iRank: iLast - 1}
        if (iPart = 2 && psText != "" && IsNumber(xDelta) && oGroup.sKey != "attr") {
            oRange := oGroup.sKey = "size" ? foSizeRange(Abs(xDelta)) : foRangeOf(Abs(xDelta) // 10000000, [60, 3600, 86400, 30 * 86400, 365 * 86400], fsGroupTime)
            return xDelta > 0 ? {sText: "+ (" oRange.sText ")", iRank: oRange.iRank} : {sText: "- (" oRange.sText ")", iRank: -oRange.iRank}
        }
        if (iPart != 2 && oGroup.sKey = "size" && (iBytes := fiSizeOfPart(poResult, iPart)) != "")
            return foSizeRange(iBytes)
        if RegExMatch(psText, "^(\d{4})-(\d\d)-(\d\d)", &oDate)
            return {sText: oDate[0], iRank: Integer(oDate[1] oDate[2] oDate[3])}
    }
    if (psText = "")
        return {sText: fsLoc("groupBlank"), iRank: iLast}
    return {sText: psText, iRank: piColumn = iDestColumn ? poResult.oDest.iIndex : piColumn = iLinksColumn ? Integer(psText) : 0}
}

; Range of a size: below 1 KiB, up to 1 MiB, 10 MiB... (or the SI multiples).
foSizeRange(piBytes) {
    iKilo := oApp.sUnitStyle = "si" ? 1000 : 1024, iMega := iKilo ** 2
    return foRangeOf(piBytes, [iKilo, iMega, 10 * iMega, 100 * iMega, iKilo * iMega, 10 * iKilo * iMega], fsGroupBytes)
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
fsGroupTime(piSeconds) => SubStr(fsFormatDelta(piSeconds * 10000000), 2)

; "Toggle selected" button: flips the check box of every selected row (checked rows become unchecked and
; unchecked rows become checked).
fToggleSelectedChecks(*) {
    oApp.lBulkCheck := true
    oUi.lv.Opt("-Redraw")
    iRow := 0
    while (iRow := oUi.lv.GetNext(iRow))
        oUi.lv.Modify(iRow, flIsRowChecked(iRow) ? "-Check" : "Check")
    oUi.lv.Opt("+Redraw")
    oApp.lBulkCheck := false
    fUpdateButtonStates()
}

; Tells whether a grid row is checked (state image 2 of LVIS_STATEIMAGEMASK).
;   piRow - 1-based row number.
flIsRowChecked(piRow) => (SendMessage(0x102C, piRow - 1, 0xF000, oUi.lv) >> 12) = 2   ; LVM_GETITEMSTATE

; Grid "ItemSelect" event: "Toggle selected" is enabled only while some row is selected (lighter than
; fUpdateButtonStates, as selecting many rows raises one event per row).
fOnGridSelect(*) {
    if !(oApp.lBusy || oApp.lBulkCheck)
        oUi.btnToggle.Enabled := oUi.lv.GetNext(0) > 0
}

; "Check dates ≠ only" button: checks only the rows whose only difference is the dates or the attributes, among those
; that the options would change.
fMarkDates(*) {
    oApp.lBulkCheck := true
    oUi.lv.Opt("-Redraw")
    Loop oUi.lv.GetCount()
        oUi.lv.Modify(A_Index, flSomethingToApply(oApp.aResults[Integer(oUi.lv.GetText(A_Index, iColumnIndex))]) ? "Check" : "-Check")
    oUi.lv.Opt("+Redraw")
    oApp.lBulkCheck := false
}

; ----------------------------------------------------------------------------- content check
; Content check for one file: returns {lDiffers, aNote} without reading anything when the source is
; unreachable or either side is online-only (avoids downloads); otherwise calls foContentCompare, which may
; also return {aHandles} when the files have to be hashed.
;   poSrcEntry/poDstEntry - listing/destination entries; psSrcRoot - source root; plSrcReachable - true when
;   the source root exists; psDstLong - destination root in long form; poOpts - foGetOptions output.
foCheckContent(poSrcEntry, poDstEntry, psSrcRoot, plSrcReachable, psDstLong, poOpts) {
    if !plSrcReachable
        return {lDiffers: false, aNote: ["ctSrcUnreachable"]}
    if (flIsOnlineOnly(poSrcEntry.iAttr) || flIsOnlineOnly(poDstEntry.iAttr))
        return {lDiffers: false, aNote: ["ctOnline"]}
    return foContentCompare(fsLongPath(psSrcRoot) "\" poSrcEntry.sRel, psDstLong "\" poSrcEntry.sRel, poOpts.sAlgorithm)
}

; Compares the content of two same-size files, cheapest checks first: first 512 bytes, last 512 bytes and
; middle 512 bytes. Returns {lDiffers, aNote} where aNote is [key, params...], or, when all are equal and the file
; is over 1,536 bytes (not fully covered by the three blocks), {aHandles: [source, destination], aKeys: their CHashCache.fsKeyOf}: the open files,
; for a full hash (CContentPool, which closes them).
; When the hashes of both files are already known (CHashCache), nothing is read: the open files are returned at once.
;   psSrcPath/psDstPath - full long paths; psAlgorithm - "SHA256" or "SHA512".
foContentCompare(psSrcPath, psDstPath, psAlgorithm) {
    hSrcHandle := fhOpenForRead(psSrcPath)
    if (hSrcHandle = -1)
        return {lDiffers: false, aNote: ["ctOpenSrc", OSError(A_LastError).Message]}
    hDstHandle := fhOpenForRead(psDstPath)
    if (hDstHandle = -1) {
        iLastError := A_LastError
        DllCall("CloseHandle", "Ptr", hSrcHandle)
        return {lDiffers: false, aNote: ["ctOpenDst", OSError(iLastError).Message]}
    }
    lKeepOpen := false
    try {
        iSrcSize := 0, iDstSize := 0
        DllCall("GetFileSizeEx", "Ptr", hSrcHandle, "Int64*", &iSrcSize), DllCall("GetFileSizeEx", "Ptr", hDstHandle, "Int64*", &iDstSize)
        if (iSrcSize != iDstSize)
            return {lDiffers: true, aNote: ["ctSizeNow"]}
        if (iSrcSize = 0)
            return {lDiffers: false, aNote: ["ctEmpty"]}
        aKeys := [CHashCache.fsKeyOf(hSrcHandle), CHashCache.fsKeyOf(hDstHandle)]
        if (CHashCache.fsHash(aKeys[1], psAlgorithm) != "" && CHashCache.fsHash(aKeys[2], psAlgorithm) != "") {
            lKeepOpen := true
            return {aHandles: [hSrcHandle, hDstHandle], aKeys: aKeys}
        }
        iSampleSize := Min(512, iSrcSize)
        oSrcSample := Buffer(512), oDstSample := Buffer(512)
        ; start, end and middle of the file, as far as its size needs them
        for aBlock in [["ctHead", 0, 0], ["ctTail", iSrcSize - iSampleSize, 512], ["ctMiddle", iSrcSize // 2 - 256, 1024]] {
            if (iSrcSize <= aBlock[3])
                return {lDiffers: false, aNote: ["ctBytes"]}   ; the previous blocks covered the whole file
            if (!flReadAt(hSrcHandle, aBlock[2], oSrcSample, iSampleSize) || !flReadAt(hDstHandle, aBlock[2], oDstSample, iSampleSize))
                return {lDiffers: false, aNote: ["ctReadFail"]}
            if !flMemoryEqual(oSrcSample, oDstSample, iSampleSize)
                return {lDiffers: true, aNote: [aBlock[1]]}
        }
        if (iSrcSize <= 1536)
            return {lDiffers: false, aNote: ["ctBytes"]}
        lKeepOpen := true
        return {aHandles: [hSrcHandle, hDstHandle], aKeys: aKeys}
    } finally {
        if !lKeepOpen
            DllCall("CloseHandle", "Ptr", hSrcHandle), DllCall("CloseHandle", "Ptr", hDstHandle)
    }
}

; Formats a byte count in multiples: binary (KiB, MiB, GiB... base 1024) or SI (kB, MB, GB...
; base 1000) depending on the selector, with about 3 significant digits.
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
    iDecimals := fScaled < 10 ? 2 : fScaled < 100 ? 1 : 0   ; ~3 algarismos significativos
    return fsFormatNumber(fScaled, iDecimals) " " aUnitNames[iUnitIndex]
}

; Formats a number with the given decimals and the selected separators
; (EU/global: 1.234.567,89 - US: 1,234,567.89).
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

; Opens a file for sequential reading and returns the handle (-1 on failure); BACKUP_SEMANTICS lets
; an administrator read files without ACL access.
;   psPathLong - full long path.
fhOpenForRead(psPathLong) => DllCall("CreateFileW", "Str", psPathLong, "UInt", 0x80000000, "UInt", 7, "Ptr", 0, "UInt", 3
    , "UInt", 0x0A000000, "Ptr", 0, "Ptr")

; Reads a block of bytes at a file position; returns true only if the whole block was read.
;   phFileHandle - handle from fhOpenForRead; piOffset - byte position; poTarget - Buffer that receives the
;   data; piByteCount - number of bytes to read.
flReadAt(phFileHandle, piOffset, poTarget, piByteCount) {
    iBytesRead := 0
    if !DllCall("SetFilePointerEx", "Ptr", phFileHandle, "Int64", piOffset, "Ptr", 0, "UInt", 0)
        return false
    return DllCall("ReadFile", "Ptr", phFileHandle, "Ptr", poTarget, "UInt", piByteCount, "UInt*", &iBytesRead, "Ptr", 0) && iBytesRead = piByteCount
}

; Compares two memory blocks byte by byte; returns true when equal.
;   poFirst/poSecond - Buffers (or pointers); piByteCount - number of bytes to compare.
flMemoryEqual(poFirst, poSecond, piByteCount) => DllCall("ntdll\RtlCompareMemory", "Ptr", poFirst, "Ptr", poSecond, "UPtr", piByteCount, "UPtr") = piByteCount

; Starts a CNG hash and returns its handle (0 on failure).
;   psAlgorithm - "SHA256" or "SHA512".
fhCreateHash(psAlgorithm) {
    static oProviders := Map()
    if !oProviders.Has(psAlgorithm) {
        hProviderHandle := 0
        if DllCall("bcrypt\BCryptOpenAlgorithmProvider", "Ptr*", &hProviderHandle, "Str", psAlgorithm, "Ptr", 0, "UInt", 0, "UInt")
            return 0
        oProviders[psAlgorithm] := hProviderHandle
    }
    hHashObject := 0
    if DllCall("bcrypt\BCryptCreateHash", "Ptr", oProviders[psAlgorithm], "Ptr*", &hHashObject, "Ptr", 0, "UInt", 0, "Ptr", 0, "UInt", 0, "UInt", 0, "UInt")
        return 0
    return hHashObject
}

; Ends a CNG hash and returns the hex digest ("" on failure). The handle must still be destroyed.
fsFinishHash(phHash, psAlgorithm) {
    iDigestLength := psAlgorithm = "SHA512" ? 64 : 32, sHexDigest := ""
    oDigest := Buffer(iDigestLength)
    if DllCall("bcrypt\BCryptFinishHash", "Ptr", phHash, "Ptr", oDigest, "UInt", iDigestLength, "UInt", 0, "UInt")
        return ""
    loop iDigestLength
        sHexDigest .= Format("{:02x}", NumGet(oDigest, A_Index - 1, "UChar"))
    return sHexDigest
}

; Hashes a whole file on the script's own thread (only when CContentPool cannot start a thread) with cancel
; support; returns the hex digest or "" on error/cancel.
;   phFileHandle - handle from fhOpenForRead; psAlgorithm - "SHA256" or "SHA512".
fsHashHandle(phFileHandle, psAlgorithm) {
    static oChunk := Buffer(1024 * 1024)
    if (!DllCall("SetFilePointerEx", "Ptr", phFileHandle, "Int64", 0, "Ptr", 0, "UInt", 0) || !(hHashObject := fhCreateHash(psAlgorithm)))
        return ""
    try {
        loop {
            iBytesRead := 0
            if (oApp.lCancel || !DllCall("ReadFile", "Ptr", phFileHandle, "Ptr", oChunk, "UInt", oChunk.Size, "UInt*", &iBytesRead, "Ptr", 0))
                return ""
            if (iBytesRead = 0)
                return fsFinishHash(hHashObject, psAlgorithm)
            if DllCall("bcrypt\BCryptHashData", "Ptr", hHashObject, "Ptr", oChunk, "UInt", iBytesRead, "UInt", 0, "UInt")
                return ""
        }
    } finally
        DllCall("bcrypt\BCryptDestroyHash", "Ptr", hHashObject)
}

; ----------------------------------------------------------------------------- volume / cloud / administrator
; Tells whether file attributes mark an online-only file (OneDrive/Dropbox/Google Drive placeholder).
;   piAttributes - Win32 file attribute bits.
flIsOnlineOnly(piAttributes) => !!(piAttributes & iOnlineMask)

; Tells whether a path is the root of a volume (C:\, D:\ or a volume mounted in a folder).
;   psRoot - folder path (with or without a trailing backslash).
flIsVolumeRoot(psRoot) {
    psRoot := Trim(psRoot)
    if (psRoot = "")
        return false
    oVolumePath := Buffer(2 * 32768, 0)
    sProbe := RegExMatch(psRoot, "^[A-Za-z]:\\?$") ? SubStr(psRoot, 1, 2) "\" : RTrim(psRoot, "\") "\"
    if !DllCall("GetVolumePathNameW", "Str", sProbe, "Ptr", oVolumePath, "UInt", 32768)
        return false
    return RTrim(StrGet(oVolumePath), "\") = RTrim(sProbe, "\")
}

; When the source is a volume root, adds the default exclusions (!System Volume Information,
; !$RECYCLE.BIN, !sync.ffs_*) to the filter box if they are missing.
;   psRoot - source folder path as typed.
fEnsureVolumeDefaults(psRoot) {
    if !flIsVolumeRoot(psRoot)
        return
    iAddedCount := 0
    for sDefaultPattern in aVolumeExcludes {
        lAlreadyThere := false
        for sExisting in faRuleLines()
            if (flIsExclusionLine(sExisting) && fsRulePattern(sExisting) = sDefaultPattern)
                lAlreadyThere := true
        if (!lAlreadyThere && flAddExclusionLine(sDefaultPattern))
            iAddedCount++
    }
    if (iAddedCount)
        fSetStatus(fsLoc("volumeDefaults"))
}

; "Restart as administrator..." button: saves the window state and reopens the script through the UAC
; prompt, passing the paths as /src and /dst.
fRelaunchAdmin(*) {
    oMainWin.Opt("+OwnDialogs")   ; dialogs opened here are modal to the main window
    sStateFile := A_Temp "\TimestampSync_estado_" DllCall("GetCurrentProcessId") ".ini"
    try fSaveState(sStateFile)
    catch as oCaught {
        MsgBox(fsLoc("errSaveState", oCaught.Message), fsLoc("appTitle"), "Iconx")
        return
    }
    ; the folders go on the command line (/src and /dst), as in a normal script call
    sPathArguments := ""
    if (Trim(oUi.cbSrc.Text) != "")
        sPathArguments .= ' /src ' fsQuoteArgument(oUi.cbSrc.Text)
    for sFolder in faDstFolders()
        sPathArguments .= ' /dst ' fsQuoteArgument(sFolder)
    sScriptCommand := A_IsCompiled ? fsQuoteArgument(A_ScriptFullPath) : fsQuoteArgument(A_AhkPath) " " fsQuoteArgument(A_ScriptFullPath)
    fSaveSettings()   ; the new window may read them before this one closes
    try Run("*RunAs " sScriptCommand sPathArguments " /restore " fsQuoteArgument(sStateFile))
    catch {
        fSetStatus(fsLoc("elevationCanceled"))
        return
    }
    ExitApp
}

; Quotes one command-line argument; a trailing backslash becomes "\." so it cannot escape the
; closing quote ("C:\" would otherwise arrive as C:").
;   psArgument - raw argument text.
fsQuoteArgument(psArgument) {
    psArgument := Trim(psArgument)
    if (SubStr(psArgument, -1) = "\")
        psArgument .= "."
    return '"' psArgument '"'
}

; ----------------------------------------------------------------------------- settings (INI)
; Restores the last source, destinations and filter rules, the jobs options and the folder history from
; TimestampSync.ini (next to the script); the check boxes of aSavedCheckboxes and the hard links choice too. Every other
; option starts at its default. Missing or unreadable file:
; nothing changes.
fLoadSettings() {
    try {
        sSavedRules := IniRead(sSettingsFile, "last", "rules", "")
        if (sSavedRules != "")
            oUi.edExcl.Value := fsUnpackLines(sSavedRules)
        try oUi.ddlJobs.Text := IniRead(sSettingsFile, "options", "jobs", "Auto")
        oUi.edJobsMax.Value := IniRead(sSettingsFile, "options", "jobsMax", "100m")
        try oUi.ddlOrder.Value := Integer(IniRead(sSettingsFile, "options", "order", 1))
        oUi.chkVolume.Value := IniRead(sSettingsFile, "options", "showVolume", "1") != "0"
        oUi.chkNotify.Value := IniRead(sSettingsFile, "options", "notify", "1") != "0"
        for sControlName in aSavedCheckboxes
            oUi.%sControlName%.Value := IniRead(sSettingsFile, "options", sControlName, "0") = "1"
        try oUi.ddlHardlinks.Value := Integer(IniRead(sSettingsFile, "options", "hardlinks", 2))
        try oUi.ddlHistory.Value := Integer(IniRead(sSettingsFile, "options", "historyLimit", 10)) // 10 + 1
        fSetPaths(IniRead(sSettingsFile, "last", "source", ""), StrSplit(IniRead(sSettingsFile, "last", "destination", ""), "|"))
    }
    fLoadHistory()
    fFillSrcHistory()
}

; Writes the current source, destinations, filter rules, link, content and jobs options, history limit and window to
; TimestampSync.ini. Called 250 ms after a folder changes, when its
; field loses the focus, when a scan or a comparison starts, after a scan and when
; the script exits. When it cannot be written, the reason is kept for the status bar (fsSaveWarning). Folders are
; joined with "|" (a character that cannot appear in Windows paths or names).
fSaveSettings() {
    oApp.sSaveError := ""
    try {
        IniWrite(Trim(oUi.cbSrc.Text), sSettingsFile, "last", "source")
        IniWrite(fsJoinArray(faDstFolders(), "|"), sSettingsFile, "last", "destination")
        IniWrite(fsPackLines(oUi.edExcl.Value), sSettingsFile, "last", "rules")   ; as typed, comments included
        IniWrite(oUi.ddlJobs.Value = 1 ? "Auto" : oUi.ddlJobs.Text, sSettingsFile, "options", "jobs")
        IniWrite(oUi.edJobsMax.Value, sSettingsFile, "options", "jobsMax")
        IniWrite(oUi.ddlOrder.Value, sSettingsFile, "options", "order")
        IniWrite(oUi.chkVolume.Value, sSettingsFile, "options", "showVolume")
        IniWrite(oUi.chkNotify.Value, sSettingsFile, "options", "notify")
        for sControlName in aSavedCheckboxes
            IniWrite(oUi.%sControlName%.Value, sSettingsFile, "options", sControlName)
        IniWrite(oUi.ddlHardlinks.Value, sSettingsFile, "options", "hardlinks")
        IniWrite(fiHistoryLimit(), sSettingsFile, "options", "historyLimit")
        fSaveWindowPlacement()
    } catch as oCaught
        oApp.sSaveError := oCaught.Message
}

; End of a status bar message when the last fSaveSettings failed, else "".
fsSaveWarning() => oApp.sSaveError = "" ? "" : fsLoc("saveFailed", oApp.sSaveError)

; Reads the state of a window into a WINDOWPLACEMENT buffer; returns "" when it fails.
foWindowPlacement(phWnd) {
    oPlacement := Buffer(44, 0), NumPut("UInt", 44, oPlacement)
    return DllCall("GetWindowPlacement", "Ptr", phWnd, "Ptr", oPlacement) ? oPlacement : ""
}

; Saves the main window's state (maximized or not) and its normal (restored) rectangle, read with
; GetWindowPlacement so the size before maximizing is kept. Nothing is saved before the window is shown.
fSaveWindowPlacement() {
    if (!DllCall("IsWindowVisible", "Ptr", oMainWin.Hwnd) || !(oPlacement := foWindowPlacement(oMainWin.Hwnd)))
        return
    iFlags := NumGet(oPlacement, 4, "UInt"), iShowCmd := NumGet(oPlacement, 8, "UInt")
    ; maximized, or minimized from a maximized window (WPF_RESTORETOMAXIMIZED)
    lMaximized := iShowCmd = 3 || (iShowCmd = 2 && (iFlags & 0x2))
    iLeft := NumGet(oPlacement, 28, "Int"), iTop := NumGet(oPlacement, 32, "Int")
    ; opened aside from another window and not moved since: without it, or each time would add up
    iShift := iLeft = oApp.iPlacedLeft && iTop = oApp.iPlacedTop ? oApp.iPlacedShift : 0
    IniWrite(lMaximized ? 1 : 0, sSettingsFile, "window", "maximized")
    IniWrite(iLeft - iShift "," iTop - iShift "," NumGet(oPlacement, 36, "Int") - iShift "," NumGet(oPlacement, 40, "Int") - iShift, sSettingsFile, "window", "rect")
    IniWrite(oApp.iDstGrown, sSettingsFile, "window", "grown")   ; part of the height that the destination field added
}

; Shows the main window (created hidden at the default size) as it was last closed. The saved normal rectangle is
; used only when its title bar still falls on a monitor and it is not tiny; otherwise the default size stays,
; centered.
fRestoreWindowPlacement() {
    lMaximized := IniRead(sSettingsFile, "window", "maximized", 0) = "1"
    aRect := StrSplit(IniRead(sSettingsFile, "window", "rect", ""), ",", " ")
    oPlacement := foWindowPlacement(oMainWin.Hwnd), lValid := oPlacement && aRect.Length = 4
    for sValue in aRect
        lValid := lValid && IsInteger(sValue)
    if lValid {
        iLeft := Integer(aRect[1]), iTop := Integer(aRect[2]), iRight := Integer(aRect[3]), iBottom := Integer(aRect[4])
        lValid := iRight - iLeft >= 400 && iBottom - iTop >= 300
    }
    if lValid {   ; the title bar strip (top 30 px, inset) must be on some monitor
        oStrip := Buffer(16, 0), NumPut("Int", iLeft + 40, "Int", iTop, "Int", iRight - 40, "Int", iTop + 30, oStrip)
        hMonitor := DllCall("MonitorFromRect", "Ptr", oStrip, "UInt", 0, "Ptr")   ; MONITOR_DEFAULTTONULL
        lValid := hMonitor != 0
    }
    if lValid {
        if IsInteger(sGrown := IniRead(sSettingsFile, "window", "grown", 0))
            oApp.iDstGrown := Max(0, Integer(sGrown))
        ; larger than the screen, as when it was saved on another one: fits it (16: the invisible borders)
        oInfo := Buffer(40, 0), NumPut("UInt", 40, oInfo), DllCall("GetMonitorInfoW", "Ptr", hMonitor, "Ptr", oInfo)   ; MONITORINFO: rcWork
        if (iRight - iLeft > NumGet(oInfo, 28, "Int") - NumGet(oInfo, 20, "Int") + 16)
            iLeft := NumGet(oInfo, 20, "Int"), iRight := NumGet(oInfo, 28, "Int")
        if (iBottom - iTop > NumGet(oInfo, 32, "Int") - NumGet(oInfo, 24, "Int") + 16)
            iTop := NumGet(oInfo, 24, "Int"), iBottom := NumGet(oInfo, 32, "Int")
        iShift := lMaximized ? 0 : fiFreeShift(iLeft, iTop)
        oApp.iPlacedShift := iShift, oApp.iPlacedLeft := iLeft + iShift, oApp.iPlacedTop := iTop + iShift
        NumPut("Int", iLeft + iShift, "Int", iTop + iShift, "Int", iRight + iShift, "Int", iBottom + iShift, oPlacement, 28)
    }
    if (oPlacement && (lValid || lMaximized)) {
        NumPut("UInt", 0, "UInt", lMaximized ? 3 : 1, oPlacement, 4)   ; flags; SW_SHOWMAXIMIZED or SW_SHOWNORMAL
        if DllCall("SetWindowPlacement", "Ptr", oMainWin.Hwnd, "Ptr", oPlacement)
            return
    }
    oMainWin.Show(lMaximized ? "Maximize" : "Center")
}

; Distance, in pixels to the right and down, at which a window does not cover another TimestampSync window exactly:
; 0 when none is at that position (a maximized one does not count).
fiFreeShift(piLeft, piTop) {
    for sArgument in A_Args
        if (sArgument = "/restore")   ; restarted as administrator: takes the place of the window that is closing
            return 0
    oTaken := Map()
    for hWnd in WinGetList(fsLoc("appTitle") " ahk_class AutoHotkeyGUI")
        if (hWnd != oMainWin.Hwnd && InStr(WinGetTitle(hWnd), fsLoc("appTitle")) = 1 && (oPlacement := foWindowPlacement(hWnd))
            && NumGet(oPlacement, 8, "UInt") != 3)   ; SW_SHOWMAXIMIZED
            oTaken[NumGet(oPlacement, 28, "Int") "," NumGet(oPlacement, 32, "Int")] := true
    iShift := 0
    while (iShift < 300 && oTaken.Has(piLeft + iShift "," piTop + iShift))
        iShift += 30
    return iShift
}

; Text of the filter box in one line of an INI, exactly as typed (the same form as in ArchiveRepacker):
; "<b>line<n>line<e>". Reading also takes what versions up to 1.20.3 wrote, lines joined with "|".
fsPackLines(psText) => "<b>" StrReplace(StrReplace(StrReplace(psText, "`r"), "<", "<<"), "`n", "<n>") "<e>"
fsUnpackLines(psPacked) {
    if (SubStr(psPacked, 1, 3) != "<b>")
        return StrReplace(psPacked, "|", "`r`n")
    psPacked := SubStr(psPacked, 4)
    if (SubStr(psPacked, -3) = "<e>")
        psPacked := SubStr(psPacked, 1, -3)
    return StrReplace(StrReplace(StrReplace(psPacked, "<<", Chr(1)), "<n>", "`r`n"), Chr(1), "<")
}

; Script exit: keeps the settings (a drive test in progress is abandoned).
fOnExitCleanup(*) {
    for iMessage, fHandler in Map(0x6, fOnActivate, 0x100, fOnKeyDown, 0x202, fOnPopupClick)
        OnMessage(iMessage, fHandler, 0)   ; Windows still sends messages while the window is destroyed
    fSaveSettings()
    CDiskTest.fStop()
}

; Number of this window among the TimestampSync windows running: 1, 2, 3... A mutex per number, held until the
; process ends, so a number is free again even after a crash.
fiInstanceNumber() {
    static hMutex := 0
    Loop 99 {
        hMutex := DllCall("CreateMutexW", "Ptr", 0, "Int", false, "Str", "Global\TimestampSync_instance_" A_Index, "Ptr")
        if (hMutex && A_LastError != 183)   ; ERROR_ALREADY_EXISTS
            return A_Index
        if hMutex
            DllCall("CloseHandle", "Ptr", hMutex)   ; without a handle: held by one running as administrator
    }
    return DllCall("GetCurrentProcessId")
}

; Saves the window state (language, formats, exclusions, options and listing) for the elevated
; restart; the source/destination paths travel on the command line instead.
;   psStateFile - INI file to write (the listing goes to a TSV next to it).
fSaveState(psStateFile) {
    try FileDelete(psStateFile)
    IniWrite(oApp.sLang, psStateFile, "state", "lang")
    IniWrite(fsPackLines(oUi.edExcl.Value), psStateFile, "state", "rules")
    for sControlName in aStateCheckboxes
        IniWrite(oUi.%sControlName%.Value, psStateFile, "state", sControlName)
    IniWrite(oUi.edShift.Value, psStateFile, "state", "shift")
    IniWrite(oUi.ddlHash.Value, psStateFile, "state", "hash")
    IniWrite(oUi.ddlUnits.Value, psStateFile, "state", "units")
    IniWrite(oUi.ddlNumbers.Value, psStateFile, "state", "numbers")
    IniWrite(oUi.ddlHardlinks.Value, psStateFile, "state", "hardlinks")
    for sControlName in ["ddlJobs", "edJobsMax", "ddlOrder", "ddlHistory", "chkNotify", "chkVolume"]
        IniWrite(oUi.%sControlName%.Value, psStateFile, "state", sControlName)
    IniWrite(oUi.edMinSize.Value, psStateFile, "state", "minSize")
    IniWrite(oUi.edMaxSize.Value, psStateFile, "state", "maxSize")
    if (oApp.aList.Length) {
        sListingFile := RegExReplace(psStateFile, "\.ini$") ".tsv"
        fSaveListing(sListingFile, oApp.aList, oApp.oMeta)
        IniWrite(sListingFile, psStateFile, "state", "listing")
    }
}

; Restores the state saved by fSaveState when reopened as administrator, then deletes the temporary files.
;   psStateFile - INI file written by fSaveState.
fRestoreState(psStateFile) {
    if !FileExist(psStateFile)
        return
    sSavedLang := IniRead(psStateFile, "state", "lang", "en")
    oUi.ddlLang.Value := sSavedLang = "pt" ? 2 : 1
    oApp.sLang := sSavedLang = "pt" ? "pt" : "en"
    sListingFile := IniRead(psStateFile, "state", "listing", "")
    if (sListingFile != "" && FileExist(sListingFile))
        fLoadListingFile(sListingFile)
    sSavedRules := IniRead(psStateFile, "state", "rules", Chr(1))
    if (sSavedRules != Chr(1))
        oUi.edExcl.Value := fsUnpackLines(sSavedRules)
    else {   ; state written by an older version (exclusions only, no prefix): each line becomes a "!" line
        aConverted := []
        for sOldLine in StrSplit(IniRead(psStateFile, "state", "excl", ""), "|") {
            sOldLine := Trim(sOldLine)
            if (sOldLine != "")
                aConverted.Push(InStr("#;", SubStr(sOldLine, 1, 1)) ? sOldLine : "!" sOldLine)
        }
        oUi.edExcl.Value := fsJoinArray(aConverted, "`r`n")
    }
    for sControlName in aStateCheckboxes
        oUi.%sControlName%.Value := Integer(IniRead(psStateFile, "state", sControlName, oUi.%sControlName%.Value))
    oUi.edShift.Value := IniRead(psStateFile, "state", "shift", "")
    oUi.ddlHash.Value := Integer(IniRead(psStateFile, "state", "hash", 1))
    oUi.ddlUnits.Value := Integer(IniRead(psStateFile, "state", "units", 1))
    oUi.ddlNumbers.Value := Integer(IniRead(psStateFile, "state", "numbers", 1))
    oUi.ddlHardlinks.Value := Integer(IniRead(psStateFile, "state", "hardlinks", 2))
    for sControlName in ["ddlJobs", "edJobsMax", "ddlOrder", "ddlHistory", "chkNotify", "chkVolume"]
        try oUi.%sControlName%.Value := IniRead(psStateFile, "state", sControlName, oUi.%sControlName%.Value)
    fFillSrcHistory()
    oApp.sUnitStyle := oUi.ddlUnits.Value = 2 ? "si" : "binary"
    oApp.sNumberStyle := oUi.ddlNumbers.Value = 2 ? "us" : "eu"
    oUi.edMinSize.Value := IniRead(psStateFile, "state", "minSize", "")
    oUi.edMaxSize.Value := IniRead(psStateFile, "state", "maxSize", "")
    oFilter := foReadSizeFilter()   ; read with the restored size units
    if oFilter.lOk
        oApp.iMinBytes := oFilter.iMinBytes, oApp.iMaxBytes := oFilter.iMaxBytes
    fApplyLanguage()
    try FileDelete(psStateFile)
    if (sListingFile != "")
        try FileDelete(sListingFile)
}

; ----------------------------------------------------------------------------- 3. apply
; "3. Apply to checked (→ destination)" button: writes the chosen dates to the checked destination items
; (files first, then folders), re-reads each item to confirm and updates the grid.
; "Apply in reverse (→ source)" button (plReverse true): the same, writing the destination's dates onto
; the source items (the listing entries are updated with the dates read back).
;   plReverse - false: source dates → destination; true: destination dates → source.
fDoApply(plReverse) {
    if flBusyFor(fDoApply.Bind(plReverse))
        return
    oMainWin.Opt("+OwnDialogs")   ; dialogs opened here are modal to the main window
    if !oApp.aResults.Length {
        return
    }
    lSetModified := oUi.chkMod.Value, lSetCreated := oUi.chkCre.Value
    lSetAttributes := oUi.chkAttr.Value
    if !(lSetModified || lSetCreated || lSetAttributes) {
        return
    }
    aFileItems := [], aDirItems := [], iRow := 0
    while (iRow := oUi.lv.GetNext(iRow, "C")) {
        oResult := oApp.aResults[Integer(oUi.lv.GetText(iRow, iColumnIndex))]
        if (oResult.oSrc && flIsDirType(oResult.oSrc.sKind))
            aDirItems.Push({iRow: iRow, oResult: oResult})
        else
            aFileItems.Push({iRow: iRow, oResult: oResult})
    }
    iTotalItems := aFileItems.Length + aDirItems.Length
    if !iTotalItems {
        return
    }
    aDst := oApp.oCompareContext.aDst, oOpts := oApp.oOpts
    if (plReverse && aDst.Length > 1 && (sConflicts := fsReverseConflicts([aFileItems, aDirItems], lSetModified, lSetCreated, lSetAttributes, oOpts)) != "") {
        MsgBox(sConflicts, fsLoc("appTitle"), "Icon!")
        return
    }
    sSrcRoot := oApp.oMeta.Get("root", "")
    if (plReverse && (sSrcRoot = "" || DllCall("GetFileAttributesW", "Str", fsApiPath(sSrcRoot), "UInt") = 0xFFFFFFFF)) {
        fSetStatus(fsLoc("errSrcUnreachable", sSrcRoot))
        return
    }
    sSrcLong := plReverse ? fsLongPath(sSrcRoot) : ""
    ; hardlink option read now (it may have changed after the comparison): "apply", "skip" or "copy"
    sHardlinkMode := ["apply", "skip", "copy"][oUi.ddlHardlinks.Value]
    iMultiLinkCount := 0
    for oItem in aFileItems {
        if plReverse {   ; source link counts are not in the listing: read them now
            if (oItem.oResult.oSrc && oItem.oResult.oDst && oItem.oResult.oSrc.sKind = "F"
                && fiLinkCount(sSrcLong "\" oItem.oResult.oSrc.sRel) > 1)
                iMultiLinkCount++
        } else if (oItem.oResult.oDst && oItem.oResult.oDst.HasOwnProp("iLinks") && oItem.oResult.oDst.iLinks > 1)
            iMultiLinkCount++
    }
    ; checked items of each destination (files, folders), for the question and the undo listings
    aPerDest := [], sTargets := ""
    for oDest in aDst
        aPerDest.Push([[], []])
    for iGroup, aGroup in [aFileItems, aDirItems]
        for oItem in aGroup
            aPerDest[oItem.oResult.oDest.iIndex][iGroup].Push(oItem)
    for iIndex, aGroups in aPerDest
        if (iItems := aGroups[1].Length + aGroups[2].Length)
            sTargets .= (sTargets = "" ? "" : "`n") aDst[iIndex].sRoot (aDst.Length > 1 ? "  (" fsFormatNumber(iItems) ")" : "")
    sWhichDates := fsLoc(lSetModified && lSetCreated ? "whatBoth" : lSetModified ? "whatMod" : "whatCre")
    lSetDates := lSetModified || lSetCreated
    sConfirmText := plReverse ? (lSetDates ? fsLoc("confirmApplyRev", sWhichDates, iTotalItems, sSrcRoot) : fsLoc("confirmApplyRevAttr", iTotalItems, sSrcRoot))
        : (lSetDates ? fsLoc("confirmApply", sWhichDates, iTotalItems, sTargets) : fsLoc("confirmApplyAttr", iTotalItems, sTargets))
        . (iMultiLinkCount ? fsLoc("confirmHardlinks", iMultiLinkCount, oUi.ddlHardlinks.Text) : "")
    if (lSetDates && lSetAttributes)
        sConfirmText .= fsLoc("confirmAttr")
    if (lSetDates && oOpts.iShift)
        sConfirmText .= fsLoc(plReverse ? "confirmShiftRev" : "confirmShift", fsShiftText(oOpts.iShift))
    if MsgBox(sConfirmText, fsLoc("appTitle"), "YesNo Icon? Default2") != "Yes"
        return
    ; undo listings: the current dates of the items about to change, saved before anything is written; one for each
    ; folder that changes (every destination, or the source)
    aUndoFiles := []
    try {
        if plReverse
            aUndoFiles.Push(fsWriteUndoListing(aFileItems, aDirItems, sSrcRoot, plReverse, lSetModified, lSetCreated, lSetAttributes, oOpts))
        else
            for iIndex, aGroups in aPerDest
                aUndoFiles.Push(fsWriteUndoListing(aGroups[1], aGroups[2], aDst[iIndex].sRoot, plReverse, lSetModified, lSetCreated, lSetAttributes, oOpts))
    } catch as oCaught {
        if MsgBox(fsLoc("undoFailed", oCaught.Message), fsLoc("appTitle"), "YesNo Icon! Default2") != "Yes"
            return
    }
    if flBusyFor(fDoApply.Bind(plReverse))
        return
    oChangedSources := Map(), oChangedSources.CaseSense := false
    iAppliedCount := 0, iStillDifferentCount := 0, iFailedCount := 0, iSkippedCount := 0, iProcessedCount := 0
    iHardlinkSkippedCount := 0
    oApp.lCancel := false, oApp.iLastTick := 0
    fSetBusy(true)
    try {
        for aGroup in [aFileItems, aDirItems] {   ; files first, then folders
            if (oApp.lCancel)
                break
            for oItem in aGroup {
                if (oApp.lCancel)
                    break
                iRow := oItem.iRow, oResult := oItem.oResult, iProcessedCount++
                fShowProgress(fsLoc("applying"), iProcessedCount, oResult.oSrc ? oResult.oSrc.sRel : "", iTotalItems)
                if (!oResult.oSrc || !oResult.oDst) {
                    iSkippedCount++
                    oUi.lv.Modify(iRow, "-Check")
                    continue
                }
                sTargetPath := (plReverse ? sSrcLong : oResult.oDest.sLong) "\" oResult.oSrc.sRel
                sFailure := ""
                ; files with several hardlinks share their dates with every other name: follow the option
                if plReverse
                    iLinks := oResult.oSrc.sKind = "F" ? fiLinkCount(sTargetPath) : 1
                else
                    iLinks := (oResult.oDst.sKind = "F" && oResult.oDst.HasOwnProp("iLinks")) ? oResult.oDst.iLinks : 1
                if (iLinks > 1) {
                    oResult.iLinksAtApply := iLinks
                    if (sHardlinkMode = "skip") {
                        iHardlinkSkippedCount++
                        oResult.sApplyState := "skipHardlink"
                        fEvaluate(oResult, oOpts)
                        oResult.lCheck := false
                        oUi.lv.Modify(iRow, "-Check", faRowFields(oResult)*)
                        continue
                    }
                    if (sHardlinkMode = "copy") {
                        sCopyResult := fsBreakHardlink(sTargetPath)
                        if (sCopyResult = "")
                            oResult.sHardlinkAction := "copy"
                        else if (sCopyResult = "noowner")
                            oResult.sHardlinkAction := "copyNoOwner"
                        else if (sCopyResult = "nosecurity")
                            oResult.sHardlinkAction := "copyNoSecurity"
                        else
                            sFailure := fsLoc("errCopy", sCopyResult)
                    } else
                        oResult.sHardlinkAction := "all"
                }
                sHashKey := sFailure = "" && lSetModified ? CHashCache.fsKeyOfPath(sTargetPath) : ""
                if (sFailure = "" && lSetDates)
                    sFailure := fsSetTimes(sTargetPath, plReverse ? oResult.oDst : oResult.oSrc, lSetCreated, lSetModified, plReverse ? -oOpts.iShift : oOpts.iShift)
                if (sFailure = "" && sHashKey != "")
                    CHashCache.fFollowDate(sHashKey, sTargetPath)
                if (sFailure = "" && lSetAttributes)   ; after the dates: read-only does not get in their way
                    sFailure := fsSetAttributes(sTargetPath, (plReverse ? oResult.oDst : oResult.oSrc).iAttr, oResult.oDest.iAttrMask)
                if (sFailure != "") {
                    iFailedCount++
                    oResult.sApplyState := "fail", oResult.sApplyError := sFailure
                } else {
                    oQuery := foQueryEntry(sTargetPath, oOpts.lFollowFile)
                    if (oQuery.lExists && oQuery.sKind = "F") {   ; real dates and link count from the file record
                        oFileInfo := foReadFileInfo(sTargetPath)
                        if (oFileInfo.lOk)
                            oQuery.tCreatedFiletime := oFileInfo.tCreatedFiletime, oQuery.tModifiedFiletime := oFileInfo.tModifiedFiletime
                            , oQuery.iLinks := oFileInfo.iLinks, oQuery.iAttr := oFileInfo.iAttr
                    }
                    if plReverse {   ; the listing entry gets the dates read back (same object as in oApp.aList)
                        oChangedSources[oResult.oSrc.sRel] := true
                        if oQuery.lExists
                            oResult.oSrc.tCreatedFiletime := oQuery.tCreatedFiletime, oResult.oSrc.tModifiedFiletime := oQuery.tModifiedFiletime
                                , oResult.oSrc.iAttr := oQuery.iAttr
                    } else
                        oResult.oDst := oQuery.lExists ? oQuery : "", oResult.iDstErr := oQuery.iErr
                    oResult.sApplyState := ""
                    fEvaluate(oResult, oOpts)
                    oDstEntry := oResult.oDst
                    lModifiedOk := !lSetModified || (oDstEntry && fiTimeDelta(oResult.oSrc.tModifiedFiletime + oOpts.iShift * 10000000, oDstEntry.tModifiedFiletime) = 0)
                    lCreatedOk := !lSetCreated || (oDstEntry && fiTimeDelta(oResult.oSrc.tCreatedFiletime + oOpts.iShift * 10000000, oDstEntry.tCreatedFiletime) = 0)
                    lAttributesOk := !lSetAttributes || (oDstEntry && !((oResult.oSrc.iAttr ^ oDstEntry.iAttr) & oResult.oDest.iAttrMask))
                    if (lModifiedOk && lCreatedOk && lAttributesOk)
                        iAppliedCount++, oResult.sApplyState := "ok"
                    else
                        iStillDifferentCount++, oResult.sApplyState := "diff"
                }
                fEvaluate(oResult, oOpts)
                oResult.lCheck := false
                oUi.lv.Modify(iRow, "-Check", faRowFields(oResult)*)
            }
        }
        if (aDst.Length > 1 && oChangedSources.Count)   ; the other destinations of the source items that changed
            Loop oUi.lv.GetCount() {
                oResult := oApp.aResults[Integer(oUi.lv.GetText(A_Index, iColumnIndex))]
                if (oResult.oSrc && oChangedSources.Has(oResult.oSrc.sRel))
                    fEvaluate(oResult, oOpts), oUi.lv.Modify(A_Index, "", faRowFields(oResult)*)
            }
    } finally {
        fApplyColumnLayout()   ; statuses changed ("✔ Applied"…): refits the status column
        fSetBusy(false)
    }
    sSummary := fsLoc("applySummary", oApp.lCancel ? fsLoc("canceledTag") : "", iAppliedCount, iStillDifferentCount, iFailedCount, iSkippedCount)
        . (iHardlinkSkippedCount ? fsLoc("applyHardlinkSkipped", iHardlinkSkippedCount) : "")
    fSetStatus(sSummary)
    sUndoText := "", iUndoFiles := 0
    for sUndoFile in aUndoFiles
        if (sUndoFile != "")
            iUndoFiles++, sUndoText .= "`n" (plReverse || aDst.Length = 1 ? "" : aDst[A_Index].sRoot "  →  ") sUndoFile, sLastUndo := sUndoFile
    sUndoText := iUndoFiles > 1 ? fsLoc("undoFiles", sUndoText) : iUndoFiles ? fsLoc("undoSaved", sLastUndo) : ""
    MsgBox(StrReplace(sSummary, "   ", "`n") sUndoText, fsLoc("appTitle"), iFailedCount ? "Icon!" : "Iconi")
}

; Applying in reverse with several destinations: the same source item may be checked in two of them with different
; dates, and only one can win. Returns the text of the message with the first cases, or "" when there is none.
;   paGroups - arrays of checked items {iRow, oResult}; plSetModified/plSetCreated/plSetAttributes - what to apply; poOpts - options.
fsReverseConflicts(paGroups, plSetModified, plSetCreated, plSetAttributes, poOpts) {
    oFirst := Map(), oConflicts := Map(), sExamples := ""
    oFirst.CaseSense := false, oConflicts.CaseSense := false
    for aGroup in paGroups
        for oItem in aGroup {
            oResult := oItem.oResult
            if (!oResult.oSrc || !oResult.oDst)
                continue
            sRel := oResult.oSrc.sRel
            if !oFirst.Has(sRel) {
                oFirst[sRel] := oResult
                continue
            }
            oOther := oFirst[sRel]
            if (oConflicts.Has(sRel)
                || !((plSetModified && fiTimeDelta(oResult.oDst.tModifiedFiletime, oOther.oDst.tModifiedFiletime) != 0)
                  || (plSetCreated && fiTimeDelta(oResult.oDst.tCreatedFiletime, oOther.oDst.tCreatedFiletime) != 0)
                  || (plSetAttributes && ((oResult.oDst.iAttr ^ oOther.oDst.iAttr) & oResult.oDest.iAttrMask & oOther.oDest.iAttrMask))))
                continue
            oConflicts[sRel] := true
            if (oConflicts.Count <= 5)
                sExamples .= (oConflicts.Count > 1 ? "`n" : "") sRel "  (" oOther.oDest.sRoot ", " oResult.oDest.sRoot ")"
        }
    return oConflicts.Count ? fsLoc("revConflict", oConflicts.Count, sExamples) : ""
}

; Writes the undo listing of an apply: the dates the checked items have right now (read again, not taken
; from the comparison), as a normal listing whose root is the tree about to change, plus "#undo" keys with
; the options to set when it is loaded (fLoadListingFile). Entries go parents first (by depth). The file goes
; to TimestampSync_undo\ next to the script, or to %TEMP% when that folder cannot be written. Returns the
; file path, or "" when no item could be read; throws when the file cannot be written.
;   paFileItems/paDirItems - checked items {iRow, oResult}; psRoot - root of the tree about to change;
;   plReverse - true when the source is the one changed; plSetModified/plSetCreated/plSetAttributes - what is being applied;
;   poOpts - comparison options (link following).
fsWriteUndoListing(paFileItems, paDirItems, psRoot, plReverse, plSetModified, plSetCreated, plSetAttributes, poOpts) {
    sRootLong := fsLongPath(psRoot)
    oByDepth := Map(), iMaxDepth := 0, iCount := 0, lHasDirs := false, oSeen := Map()
    oSeen.CaseSense := false
    for aGroup in [paDirItems, paFileItems] {
        for oItem in aGroup {
            oResult := oItem.oResult
            if (!oResult.oSrc || !oResult.oDst)
                continue   ; not applied either
            sRelPath := oResult.oSrc.sRel
            if oSeen.Has(sRelPath)   ; in reverse, checked in more than one destination
                continue
            oSeen[sRelPath] := true
            sItemLong := sRootLong "\" sRelPath
            oEntry := foQueryEntry(sItemLong, poOpts.lFollowFile)
            if !oEntry.lExists
                continue
            if (oEntry.sKind = "F") {   ; dates from the file record (directory entries can be stale for hardlinks)
                oFileInfo := foReadFileInfo(sItemLong)
                if oFileInfo.lOk
                    oEntry.tCreatedFiletime := oFileInfo.tCreatedFiletime, oEntry.tModifiedFiletime := oFileInfo.tModifiedFiletime, oEntry.iAttr := oFileInfo.iAttr
            }
            oEntry.sRel := sRelPath
            lHasDirs := lHasDirs || flIsDirType(oEntry.sKind)
            StrReplace(sRelPath, "\", , , &iDepth)
            if !oByDepth.Has(iDepth)
                oByDepth[iDepth] := []
            oByDepth[iDepth].Push(oEntry), iMaxDepth := Max(iMaxDepth, iDepth), iCount++
        }
    }
    if !iCount
        return ""
    aEntries := []
    Loop iMaxDepth + 1
        if oByDepth.Has(A_Index - 1)
            for oEntry in oByDepth[A_Index - 1]
                aEntries.Push(oEntry)
    sStamp := FormatTime(, "yyyyMMdd_HHmmss")
    sUndoDir := A_ScriptDir "\TimestampSync_undo"
    try DirCreate(sUndoDir)
    catch {
        sUndoDir := A_Temp "\TimestampSync_undo"
        DirCreate(sUndoDir)
    }
    sUndoFile := fsFreeUndoName(sUndoDir, sStamp)
    oMeta := Map("TimestampSync", 1, "root", psRoot, "date", FormatTime(, "yyyy-MM-dd HH:mm:ss")
        , "computer", A_ComputerName, "followDirLinks", poOpts.lFollowDir, "followFileLinks", poOpts.lFollowFile
        , "includeOnline", 1, "undo", 1, "undoDirection", plReverse ? "reverse" : "forward"
        , "undoDirs", lHasDirs ? 1 : 0, "undoModified", plSetModified ? 1 : 0, "undoCreated", plSetCreated ? 1 : 0, "undoAttributes", plSetAttributes ? 1 : 0
        ; what was in force, for reference only: loading the file does not change these options
        , "undoSizeFilter", fsSizeRangeText(), "undoMinBytes", oApp.iMinBytes, "undoMaxBytes", oApp.iMaxBytes < 0 ? "" : oApp.iMaxBytes
        , "undoRules", fsJoinArray(oApp.oCompareContext.aRuleLines, "|"), "undoShift", poOpts.iShift ? fsShiftText(poOpts.iShift) : "0"
        , "ignoreOutsideLinks", poOpts.lIgnoreOutside, "ignoreFileLinks", poOpts.lIgnoreFileLinks, "undoHardlinks", ["apply", "skip", "copy"][oUi.ddlHardlinks.Value])
    try fSaveListing(sUndoFile, aEntries, oMeta)
    catch as oCaught {
        if (InStr(sUndoDir, A_Temp) = 1)
            throw oCaught
        sUndoDir := A_Temp "\TimestampSync_undo"   ; script folder not writable: %TEMP%
        DirCreate(sUndoDir)
        sUndoFile := fsFreeUndoName(sUndoDir, sStamp)
        fSaveListing(sUndoFile, aEntries, oMeta)
    }
    return sUndoFile
}

; Name of a new undo listing: a second one in the same second (several destinations or windows) gets _2, _3...
fsFreeUndoName(psFolder, psStamp) {
    sFile := psFolder "\TimestampSync_undo_" psStamp ".tsv", iNumber := 1
    while FileExist(sFile)
        sFile := psFolder "\TimestampSync_undo_" psStamp "_" (++iNumber) ".tsv"
    return sFile
}

; Writes the created/modified dates to the destination item itself; links are changed on the link
; (FILE_FLAG_OPEN_REPARSE_POINT), never on their target. Returns "" or the system error message.
;   psPathLong - full long path; poSrcEntry - listing entry with tCreatedFiletime/tModifiedFiletime (FILETIME integers);
;   plSetCreated/plSetModified - true to write that date; piShift - seconds added to both.
fsSetTimes(psPathLong, poSrcEntry, plSetCreated, plSetModified, piShift) {
    hFileHandle := DllCall("CreateFileW", "Str", psPathLong, "UInt", 0x100, "UInt", 7, "Ptr", 0, "UInt", 3
        , "UInt", 0x02200000, "Ptr", 0, "Ptr")
    if (hFileHandle = -1)
        return OSError(A_LastError).Message
    oCreatedTime := Buffer(8), oModifiedTime := Buffer(8)
    NumPut("Int64", poSrcEntry.tCreatedFiletime + piShift * 10000000, oCreatedTime), NumPut("Int64", poSrcEntry.tModifiedFiletime + piShift * 10000000, oModifiedTime)
    lSucceeded := DllCall("SetFileTime", "Ptr", hFileHandle, "Ptr", plSetCreated ? oCreatedTime : 0, "Ptr", 0, "Ptr", plSetModified ? oModifiedTime : 0)
    iLastError := A_LastError
    DllCall("CloseHandle", "Ptr", hFileHandle)
    return lSucceeded ? "" : OSError(iLastError).Message
}

; Reads a file's real metadata through a handle: hardlink count and the dates stored in the file record.
; Directory listings (FindFirstFile) keep a cached copy of the dates per name, and NTFS only refreshes
; the name used to change them, so other names of a multi-link file can show stale dates there.
; Returns {lOk, iLinks, iAttr, tCreatedFiletime, tModifiedFiletime}; lOk false (iLinks 1) when unreadable.
;   psPathLong - full long path of the file (the item itself, links not followed).
foReadFileInfo(psPathLong) {
    oInfo := {lOk: false, iLinks: 1, iAttr: 0, tCreatedFiletime: 0, tModifiedFiletime: 0}
    hFileHandle := DllCall("CreateFileW", "Str", psPathLong, "UInt", 0x80, "UInt", 7, "Ptr", 0, "UInt", 3, "UInt", 0x02200000, "Ptr", 0, "Ptr")
    if (hFileHandle = -1)
        return oInfo
    oFileInfo := Buffer(52, 0)  ; BY_HANDLE_FILE_INFORMATION
    if DllCall("GetFileInformationByHandle", "Ptr", hFileHandle, "Ptr", oFileInfo) {
        oInfo.lOk := true
        oInfo.tCreatedFiletime := NumGet(oFileInfo, 4, "Int64")
        oInfo.tModifiedFiletime := NumGet(oFileInfo, 20, "Int64")
        oInfo.iLinks := NumGet(oFileInfo, 40, "UInt")
        oInfo.iAttr := NumGet(oFileInfo, 0, "UInt")
    }
    DllCall("CloseHandle", "Ptr", hFileHandle)
    return oInfo
}

; Returns how many hardlinks (names) a file has; 1 when it cannot be read. All hardlinks of a file
; share one set of dates, so changing the dates through one name changes them for every name.
;   psPathLong - full long path of the file (the item itself, links not followed).
fiLinkCount(psPathLong) => foReadFileInfo(psPathLong).iLinks

; Replaces one name of a multi-link file with an identical, independent copy of that same destination
; file (not of the source): data, alternate data streams, extended attributes, permissions, attributes
; and the three dates. The other hardlinks keep pointing to the original file, with their dates
; untouched. Returns "" on success, "noowner" (explicit permissions copied, owner not: needs
; administrator rights), "nosecurity" (the copy kept the folder's inherited permissions) or an error.
;   psPathLong - full long path of the destination file.
fsBreakHardlink(psPathLong) {
    sCopyPath := psPathLong ".tsync-" A_TickCount ".tmp"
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

; ----------------------------------------------------------------------------- results / context menu
; "Export results..." button: saves the grid rows to a TSV file: the visible columns plus the exact bytes of both
; sides.
fDoExportResults(*) {
    oMainWin.Opt("+OwnDialogs")   ; dialogs opened here are modal to the main window
    if !oUi.lv.GetCount() {
        return
    }
    sTargetFile := FileSelect("S16", fsLoc("resultsFileName") FormatTime(, "yyyyMMdd_HHmmss") ".tsv", fsLoc("exportResultsTitle"), "TSV (*.tsv)")
    if (sTargetFile = "")
        return
    if !RegExMatch(sTargetFile, "\.\w+$")
        sTargetFile .= ".tsv"
    aExportColumns := faVisibleColumns(), sExportText := ""
    Loop oUi.lv.GetCount() + 1 {
        iRow := A_Index - 1, sLine := ""   ; row 0 = header
        for iColumnNumber in aExportColumns
            sLine .= StrReplace(oUi.lv.GetText(iRow, iColumnNumber), "`t", " ") "`t"
        if iRow
            oResult := foResultAtRow(oUi.lv, iRow), sLine .= (oResult.oSrc ? fiSizeOfEntry(oResult.oSrc) : "") "`t" (oResult.oDst ? fiSizeOfEntry(oResult.oDst) : "")
        else
            sLine .= fsLoc("colBytesSrc") "`t" fsLoc("colBytesDst")
        sExportText .= sLine "`n"
    }
    try {
        hOutFile := FileOpen(sTargetFile, "w`n", "UTF-8")
        hOutFile.Write(sExportText), hOutFile.Close()
        fSetStatus(fsLoc("resultsExported", sTargetFile))
    } catch as oCaught
        MsgBox(fsLoc("errExport", oCaught.Message), fsLoc("appTitle"), "Iconx")
}

; Grid context menu: copy paths and show the item in Explorer (source/destination).
; Does nothing over the column header, over an empty area or on a row that is not a result.
;   poListView - the grid; piRow - clicked row (0 = none); plIsRightClick - true for a mouse click
;   (false for the menu key / Shift+F10); piPosX/piPosY - menu position.
fResultContextMenu(poListView, piRow, plIsRightClick, piPosX, piPosY) {
    if (plIsRightClick && flIsPointerOverHeader(poListView))
        return
    if (!IsInteger(piRow) || piRow < 1 || piRow > poListView.GetCount())
        return
    oResult := foResultAtRow(poListView, piRow)
    if !IsObject(oResult)
        return
    sRelPath := oResult.oSrc ? oResult.oSrc.sRel : oResult.oDst.sRel
    ; filter rules for every selected row (checked or not); the clicked row when none is selected
    aSelected := []
    iSelectedRow := 0
    while (iSelectedRow := poListView.GetNext(iSelectedRow))
        if IsObject(oSelected := foResultAtRow(poListView, iSelectedRow))
            aSelected.Push(oSelected)
    if !aSelected.Length
        aSelected.Push(oResult)
    oContextMenu := Menu()
    oContextMenu.Add(fsLoc("menuCopyRel"), (*) => A_Clipboard := sRelPath)
    oContextMenu.Add(fsLoc("menuCopyDst"), (*) => A_Clipboard := oResult.oDest.sRoot "\" sRelPath)
    oContextMenu.Add()
    oContextMenu.Add(fsLoc("menuShowDst"), (*) => fShowInExplorer(oResult.oDest.sRoot "\" sRelPath))
    if oApp.oMeta.Has("root")
        oContextMenu.Add(fsLoc("menuShowSrc"), (*) => fShowInExplorer(oApp.oMeta["root"] "\" sRelPath))
    ; also while the comparison is still running (the grid fills live): the rules only apply at the next one
    oContextMenu.Add()
    oContextMenu.Add(fsLoc("menuInclude"), foRuleSubmenu(aSelected, false))
    oContextMenu.Add(fsLoc("menuExclude"), foRuleSubmenu(aSelected, true))
    oContextMenu.Show(piPosX, piPosY)
}

; Builds the "Include in filters" / "Exclude in filters" submenu for the selected results: item name
; (name, or name\ for a folder: matches at any level), item with path (\path or \path\, anchored to the
; root) and path only (\its folder\; disabled when every item is at the root).
;   paResults - selected results; plExclude - true for exclusions ("!" lines).
foRuleSubmenu(paResults, plExclude) {
    oSubmenu := Menu()
    for sKind in ["name", "path", "parent"] {
        aPatterns := faRulePatterns(paResults, sKind)
        if (paResults.Length = 1)
            sShown := aPatterns.Length ? aPatterns[1] : "—"
        else
            sShown := fsLoc("menuRuleMany", paResults.Length)
        if (StrLen(sShown) > 80)   ; long paths: start and end
            sShown := SubStr(sShown, 1, 38) "…" SubStr(sShown, -38)
        sLabel := fsLoc(sKind = "name" ? "menuRuleName" : sKind = "path" ? "menuRulePath" : "menuRuleParent", StrReplace(sShown, "&", "&&"))
        oSubmenu.Add(sLabel, fAddRulesFromMenu.Bind(aPatterns, plExclude))
        if !aPatterns.Length
            oSubmenu.Disable(sLabel)
    }
    return oSubmenu
}

; Returns the distinct filter patterns (without ! prefix) for results: "name" = item name (name\ for a
; folder), "path" = \relative path (\path\ for a folder), "parent" = \folder it is in\ (none at the root).
;   paResults - results; psKind - "name", "path" or "parent".
faRulePatterns(paResults, psKind) {
    aPatterns := [], oSeen := Map()
    oSeen.CaseSense := false
    for oResult in paResults {
        oEntry := oResult.oSrc ? oResult.oSrc : oResult.oDst
        sTail := flIsDirType(oEntry.sKind) ? "\" : ""
        iSlashPos := InStr(oEntry.sRel, "\", , -1)
        if (psKind = "name")
            sPattern := (InStr("!#;", SubStr(sName := iSlashPos ? SubStr(oEntry.sRel, iSlashPos + 1) : oEntry.sRel, 1, 1)) ? "**\" : "") sName sTail   ; a first character with a meaning in the box
        else if (psKind = "path")
            sPattern := "\" oEntry.sRel sTail
        else if iSlashPos
            sPattern := "\" SubStr(oEntry.sRel, 1, iSlashPos - 1) "\"
        else
            continue
        if !oSeen.Has(sPattern)
            oSeen[sPattern] := true, aPatterns.Push(sPattern)
    }
    return aPatterns
}

; Context menu "Include/Exclude in filters": adds the patterns to the filter box (the same pattern with the
; opposite meaning is replaced, see flAddRuleLine) and says that they apply at the next comparison.
;   paPatterns - patterns without prefix; plExclude - true to add them as exclusions ("!" prefix).
fAddRulesFromMenu(paPatterns, plExclude, *) {
    iAddedCount := 0
    for sPattern in paPatterns
        if flAddRuleLine((plExclude ? "!" : "") sPattern)
            iAddedCount++
    sFirst := paPatterns.Length ? (plExclude ? "!" : "") paPatterns[1] (paPatterns.Length > 1 ? ", …" : "") : ""
    fSetStatus(fsLoc("sbRulesAdded", iAddedCount, sFirst))
}

; Tells whether the mouse pointer is over the grid's column header (a right-click there must not open
; the result menu).
;   poListView - the grid.
flIsPointerOverHeader(poListView) {
    hHeader := SendMessage(0x101F, 0, 0, poListView)   ; LVM_GETHEADER
    if (!hHeader || !DllCall("IsWindowVisible", "Ptr", hHeader))
        return false
    oPoint := Buffer(8), oRect := Buffer(16)
    if (!DllCall("GetCursorPos", "Ptr", oPoint) || !DllCall("GetWindowRect", "Ptr", hHeader, "Ptr", oRect))
        return false
    iPointX := NumGet(oPoint, 0, "Int"), iPointY := NumGet(oPoint, 4, "Int")
    return iPointX >= NumGet(oRect, 0, "Int") && iPointX < NumGet(oRect, 8, "Int")
        && iPointY >= NumGet(oRect, 4, "Int") && iPointY < NumGet(oRect, 12, "Int")
}

; Returns the result object shown on a grid row, or "" when the row does not hold a valid result index.
;   poListView - the grid; piRow - 1-based row number.
foResultAtRow(poListView, piRow) {
    try sIndex := poListView.GetText(piRow, iColumnIndex)
    catch
        return ""
    if (!IsInteger(sIndex) || Integer(sIndex) < 1 || Integer(sIndex) > oApp.aResults.Length)
        return ""
    return oApp.aResults[Integer(sIndex)]
}

; Opens Explorer with the item selected (or the closest existing parent folder).
;   psPath - full path (normal form, no \\?\ prefix).
fShowInExplorer(psPath) {
    oMainWin.Opt("+OwnDialogs")   ; dialogs opened here are modal to the main window
    ; walks up to the first existing level
    while (psPath != "" && DllCall("GetFileAttributesW", "Str", fsApiPath(psPath), "UInt") = 0xFFFFFFFF) {
        iLastSlash := InStr(psPath, "\", , -1)   ; no RegEx: the path may hold invalid UTF-16
        sParentPath := iLastSlash ? SubStr(psPath, 1, iLastSlash - 1) : psPath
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

; ----------------------------------------------------------------------------- path / Win32 utilities
; Normalizes and validates a root folder: full path, no trailing backslash, existing folder, within
; the ~32,767-character limit. Returns the path, or "" with the reason in errorText.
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
    psPath := StrReplace(psPath, "/", "\")
    iRequired := DllCall("GetFullPathNameW", "Str", psPath, "UInt", 0, "Ptr", 0, "Ptr", 0, "UInt")
    if !iRequired {
        psErrorText := fsLoc("errInvalidPath", psPath, OSError(A_LastError).Message)
        return ""
    }
    oFullBuffer := Buffer(iRequired * 2 + 2, 0)
    DllCall("GetFullPathNameW", "Str", psPath, "UInt", iRequired + 1, "Ptr", oFullBuffer, "Ptr", 0, "UInt")
    sFullPath := RTrim(StrGet(oFullBuffer), "\")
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

; Converts a path to its long form: "C:\x" -> "\\?\C:\x", "\\server\share\x" -> "\\?\UNC\server\share\x".
;   psPath - full path without the \\?\ prefix.
fsLongPath(psPath) => SubStr(psPath, 1, 2) = "\\" ? "\\?\UNC\" SubStr(psPath, 3) : "\\?\" psPath

; Long form for calls on the item itself (drive/share roots need a trailing backslash).
;   psPath - full path without the \\?\ prefix.
fsApiPath(psPath) {
    sLongForm := fsLongPath(psPath)
    ; drive root ("C:") or share root ("\\server\share"); no RegEx, the path may hold any character
    if (StrLen(psPath) = 2 && SubStr(psPath, 2, 1) = ":" && IsAlpha(SubStr(psPath, 1, 1)))
        sLongForm .= "\"
    else if (SubStr(psPath, 1, 2) = "\\" && (aParts := StrSplit(SubStr(psPath, 3), "\")).Length = 2
             && aParts[1] != "" && aParts[2] != "")
        sLongForm .= "\"
    return sLongForm
}

; Returns the object identity "volume-fileindex" following links, or "" if unreachable; used to
; detect link cycles.
;   psPathLong - full long path.
fsGetObjectId(psPathLong) {
    hFileHandle := DllCall("CreateFileW", "Str", psPathLong, "UInt", 0x80, "UInt", 7, "Ptr", 0, "UInt", 3, "UInt", 0x02000000, "Ptr", 0, "Ptr")
    if (hFileHandle = -1)
        return ""
    oFileInfo := Buffer(52, 0)  ; BY_HANDLE_FILE_INFORMATION
    lSucceeded := DllCall("GetFileInformationByHandle", "Ptr", hFileHandle, "Ptr", oFileInfo)
    DllCall("CloseHandle", "Ptr", hFileHandle)
    return lSucceeded ? Format("{:08X}-{:08X}{:08X}", NumGet(oFileInfo, 28, "UInt"), NumGet(oFileInfo, 44, "UInt"), NumGet(oFileInfo, 48, "UInt")) : ""
}

; Returns the size of the file a symlink points to, or -1 when the target is unreachable/broken.
;   psPathLong - full long path of the link.
fiTargetSize(psPathLong) {
    hFileHandle := DllCall("CreateFileW", "Str", psPathLong, "UInt", 0x80, "UInt", 7, "Ptr", 0, "UInt", 3, "UInt", 0x02000000, "Ptr", 0, "Ptr")
    if (hFileHandle = -1)
        return -1
    iByteCount := 0
    lSucceeded := DllCall("GetFileSizeEx", "Ptr", hFileHandle, "Int64*", &iByteCount)
    DllCall("CloseHandle", "Ptr", hFileHandle)
    return lSucceeded ? iByteCount : -1
}

; Enables a privilege in the process token; only works when running as administrator.
;   psPrivilegeName - e.g. "SeBackupPrivilege". Returns true on success.
flEnablePrivilege(psPrivilegeName) {
    hTokenHandle := 0
    if !DllCall("Advapi32\OpenProcessToken", "Ptr", DllCall("GetCurrentProcess", "Ptr"), "UInt", 0x28, "Ptr*", &hTokenHandle)
        return false
    oLuid := Buffer(8, 0), lSucceeded := false
    if DllCall("Advapi32\LookupPrivilegeValueW", "Ptr", 0, "Str", psPrivilegeName, "Ptr", oLuid) {
        oTokenPrivileges := Buffer(16, 0)  ; TOKEN_PRIVILEGES with 1 entry
        NumPut("UInt", 1, oTokenPrivileges, 0), NumPut("Int64", NumGet(oLuid, 0, "Int64"), oTokenPrivileges, 4), NumPut("UInt", 2, oTokenPrivileges, 12)
        DllCall("Advapi32\AdjustTokenPrivileges", "Ptr", hTokenHandle, "Int", 0, "Ptr", oTokenPrivileges, "UInt", 0, "Ptr", 0, "Ptr", 0)
        lSucceeded := (A_LastError = 0)
    }
    DllCall("CloseHandle", "Ptr", hTokenHandle)
    return lSucceeded
}

; Converts a FILETIME (UTC) to local time text "yyyy-mm-dd hh:mm:ss" (whole seconds), using the daylight
; saving rules of that date.
;   ptFileTime  - 64-bit integer (100 ns units since 1601-01-01 UTC); <= 0 returns "".
fsFileTimeToText(ptFileTime) {
    if (ptFileTime <= 0)
        return ""
    oFileTimeBuffer := Buffer(8), oSystemTime := Buffer(16), oLocalTime := Buffer(16)
    NumPut("Int64", ptFileTime, oFileTimeBuffer)
    if !DllCall("FileTimeToSystemTime", "Ptr", oFileTimeBuffer, "Ptr", oSystemTime)
        return "?"
    if !DllCall("SystemTimeToTzSpecificLocalTime", "Ptr", 0, "Ptr", oSystemTime, "Ptr", oLocalTime)
        oLocalTime := oSystemTime
    return Format("{:04}-{:02}-{:02} {:02}:{:02}:{:02}"
        , NumGet(oLocalTime, 0, "UShort"), NumGet(oLocalTime, 2, "UShort"), NumGet(oLocalTime, 6, "UShort")
        , NumGet(oLocalTime, 8, "UShort"), NumGet(oLocalTime, 10, "UShort"), NumGet(oLocalTime, 12, "UShort"))
}

; Difference between two FILETIMEs in 100 ns units (source - destination). Both times are truncated to
; whole seconds first, so fractions of a second never count.
;   ptSourceTime/ptDestTime - 64-bit FILETIME integers.
fiTimeDelta(ptSourceTime, ptDestTime) => (ptSourceTime // 10000000 - ptDestTime // 10000000) * 10000000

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

; Seconds of the "Time offset" field (0 when empty), or "" when it is not valid.
fiShiftSeconds() => (oOffset := foParseDateOffset(oUi.edShift.Value)).lOk ? oOffset.i100ns // 10000000 : ""

; An offset in one unambiguous form, "+21:00:00" or "-2d 03:30:00": the sign is of the whole value (and it means
; the same when typed in the field).
;   piSeconds - offset in seconds.
fsShiftText(piSeconds) {
    iSeconds := Abs(piSeconds), iDays := iSeconds // 86400
    return (piSeconds < 0 ? "-" : "+") (iDays ? iDays "d " : "")
        . Format("{:02}:{:02}:{:02}", Mod(iSeconds, 86400) // 3600, Mod(iSeconds, 3600) // 60, Mod(iSeconds, 60))
}

; What the "Time offset" field means now, for its tooltip.
fsShiftNow() {
    iShift := fiShiftSeconds()
    return iShift = "" ? fsLoc("shiftInvalid") : iShift ? fsShiftText(iShift) : fsLoc("shiftNone")
}

; "?" button beside the field: its format, with examples, and how the text now in it is understood.
fShiftHelp() {
    oMainWin.Opt("+OwnDialogs")
    MsgBox(fsLoc("offsetHelp") "`n`n" fsLoc("offsetHelpNow", oUi.edShift.Value = "" ? "—" : oUi.edShift.Value, fsShiftNow()), fsLoc("appTitle") fsLoc("offsetHelpTitle"), "Iconi")
}

; "Time offset" field changed: the status bar shows how it was understood.
fOnShiftChanged(*) {
    iShift := fiShiftSeconds()
    oUi.edShift.SetFont(iShift = "" ? "cRed" : "cDefault")
    fSetStatus(iShift = "" ? fsLoc("errShift", oUi.edShift.Value) : iShift ? fsLoc("sbShift", fsShiftText(iShift), fsShiftText(iShift)) : fsLoc("sbShiftNone"))
    SetTimer(fUpdateButtonStates, -300)
}

; Formats a time difference as signed "Xd Xh Xm Xs", leaving out the parts that are zero
; (e.g. "+4.183d 22h 58m 59s", "-3h", "+1h 30m", "+2s"); "0s" when there is no difference.
; Days use the thousands separator of the selected number format.
;   piDelta100ns - difference in 100 ns units (source - destination).
fsFormatDelta(piDelta100ns) {
    sSignText := piDelta100ns < 0 ? "-" : "+"
    iWholeSeconds := Abs(piDelta100ns) // 10000000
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
    if (iSeconds)
        aParts.Push(iSeconds "s")
    return aParts.Length ? sSignText fsJoinArray(aParts, " ") : "0s"
}

; Texts of the difference columns: "" when equal or nothing to compare.
fsDeltaText(pxDelta) => pxDelta = "" || pxDelta = 0 ? "" : fsFormatDelta(pxDelta)
fsSizeDeltaText(pxDelta) => !IsNumber(pxDelta) ? pxDelta : pxDelta = 0 ? "" : (pxDelta > 0 ? "+" : "-") fsFormatBytes(Abs(pxDelta))

; Tells whether an entry kind is a folder (plain folder, junction or folder symlink).
;   psKind - "F", "D", "LF", "LD" or "J".
flIsDirType(psKind) => (psKind = "D" || psKind = "J" || psKind = "LD")

; Groups junctions and folder symlinks into one class when comparing kinds.
;   psKind - "F", "D", "LF", "LD" or "J".
fsCompareClass(psKind) => (psKind = "J" || psKind = "LD") ? "LD" : psKind

; Returns the display name of an entry kind in the current language.
;   psKind - "F", "D", "LF", "LD" or "J".
fsKindName(psKind) => psKind = "F" ? fsLoc("kindFile") : psKind = "D" ? fsLoc("kindDir") : psKind = "LF" ? fsLoc("kindFileLink")
    : psKind = "LD" ? fsLoc("kindDirLink") : psKind = "J" ? fsLoc("kindJunction") : psKind

; Text of the "Symlink" column: "" when the item is not a link, "symlink", "junction", or "symlink → junction"; when the
; item is on both sides and is a link on one of them only, also which one ("symlink (src)").
;   poResult - record of the comparison.
fsSymlinkText(poResult) {
    sSrc := poResult.oSrc ? fsLinkName(poResult.oSrc.sKind) : "", sDst := poResult.oDst ? fsLinkName(poResult.oDst.sKind) : ""
    if (sSrc = sDst || !poResult.oSrc || !poResult.oDst)
        return sSrc = "" ? sDst : sSrc
    return sSrc = "" ? sDst " " fsLoc("partDest") : sDst = "" ? sSrc " " fsLoc("partSource") : sSrc " → " sDst
}

; Returns "symlink" or "junction" for a kind that is a link, "" for a plain file or folder.
;   psKind - "F", "D", "LF", "LD" or "J".
fsLinkName(psKind) => psKind = "J" ? fsLoc("kindJunction") : psKind = "LF" || psKind = "LD" ? fsLoc("linkSymlink") : ""

; Returns the size shown in the grid, in multiples ("" for folders and absent items, "?" if unknown).
;   poEntry - listing/destination entry or "".
fsSizeText(poEntry) => !poEntry || flIsDirType(poEntry.sKind) ? "" : poEntry.iSize < 0 ? "?" : fsFormatBytes(poEntry.iSize)

; Joins the items of an array with a separator and returns the text.
;   paItems - array of values; psSeparator - text placed between items.
fsJoinArray(paItems, psSeparator) {
    sJoined := ""
    for xItem in paItems
        sJoined .= (A_Index > 1 ? psSeparator : "") xItem
    return sJoined
}

; ----------------------------------------------------------------------------- content check: jobs and drives
; Files checked at the same time. "Auto": 4 when the source and that destination are on SSDs (never more than the
; processors), 1 otherwise, because a hard disk gets slower when it jumps between files.
;   poSrcDisk/poDstDisk - foDisk objects.
fiContentJobs(poSrcDisk, poDstDisk) {
    if (oUi.ddlJobs.Value > 1)
        return Integer(oUi.ddlJobs.Text)
    return poSrcDisk.sKind = "diskSsd" && poDstDisk.sKind = "diskSsd" ? Max(1, Min(4, Integer(EnvGet("NUMBER_OF_PROCESSORS") || 1))) : 1
}

; True when reading from both drives at the same time is faster than one after the other: different disks (two
; partitions of one hard disk are not), or an SSD.
flReadTogether(poSrcDisk, poDstDisk) => poSrcDisk.sPhysical != poDstDisk.sPhysical || poSrcDisk.sKind = "diskSsd"

; The drives of the source and of the destinations, each one once, for the line of texts above "Group by". The
; first item of the jobs list tells what "Auto" means with them. Each text has the kind of the drive and the access
; time and sequential speed of a short read test (CDiskTest), done once per drive and kept in the INI. Colours: dark
; green = measured now; brownish red = remembered from the INI; gray = being measured.
fShowDisks() {
    static sAutoShown := "Auto", sStateShown := "", sButtonShown := "Gray"
    aDisks := [], aDstDisks := [], oSeen := Map(), oSrcDisk := "", sError := ""
    if ((sRoot := fsNormalizeRoot(oUi.cbSrc.Text, &sError)) != "")
        oSrcDisk := foDisk(sRoot), aDisks.Push(oSrcDisk), oSeen[oSrcDisk.sVolume] := true
    for sFolder in faDstFolders()
        if ((sRoot := fsNormalizeRoot(sFolder, &sError)) != "") {
            aDstDisks.Push(oDisk := foDisk(sRoot))
            if !oSeen.Has(oDisk.sVolume)
                oSeen[oDisk.sVolume] := true, aDisks.Push(oDisk)
        }
    if !oApp.lBusy
        for oDisk in aDisks {   ; one drive at a time; the end of a test calls this function again
            if IsObject(CDiskTest.oDisk)
                break
            if (!oDisk.lTested && flDiskTestable(oDisk))
                CDiskTest.fStart(oDisk.sFolder, oDisk)
        }
    ; what "Auto" gives now
    sAuto := "Auto"
    if (oSrcDisk && aDstDisks.Length) {
        iCurrent := oUi.ddlJobs.Value, iLow := 999, iHigh := 0
        for oDisk in aDstDisks {
            iJobs := oSrcDisk.sKind = "diskSsd" && oDisk.sKind = "diskSsd" ? Max(1, Min(4, Integer(EnvGet("NUMBER_OF_PROCESSORS") || 1))) : 1
            iLow := Min(iLow, iJobs), iHigh := Max(iHigh, iJobs)
        }
        sAuto := "Auto: " (iLow = iHigh ? iLow : iLow "–" iHigh)
    }
    if (sAuto != sAutoShown) {
        sAutoShown := sAuto, iSelected := oUi.ddlJobs.Value, aJobsItems[1] := sAuto
        oUi.ddlJobs.Delete(), oUi.ddlJobs.Add(aJobsItems), oUi.ddlJobs.Value := iSelected
    }
    ; texts
    aTexts := [], sState := oApp.iClientWidth "|", lTestable := false, lSaved := false, lNow := false
    for oDisk in aDisks {
        lTesting := CDiskTest.oDisk = oDisk, aParts := [], iUnit := oApp.sUnitStyle = "si" ? 1000 : 1024
        if lTesting
            aParts.Push(fsLoc("diskTesting"))
        else {
            if (oDisk.fAccess >= 0)
                aParts.Push(fsFormatNumber(oDisk.fAccess, oDisk.fAccess < 1 ? 2 : 1) " ms")
            if oDisk.iSpeed
                aParts.Push(fsFormatNumber(Round(oDisk.iSpeed / iUnit ** 2)) (iUnit = 1000 ? " MB/s" : " MiB/s"))
        }
        lReading := !lTesting && oDisk.sWhen != ""
        sName := StrLen(oDisk.sVolume) <= 3 ? SubStr(oDisk.sVolume, 1, 2) : RTrim(oDisk.sVolume, "\")
        if (StrLen(sName) > 24)
            sName := "…" SubStr(sName, -23)
        sText := StrUpper(sName) " " fsLoc(oDisk.sKind) (oDisk.lGuess ? "?" : "") (aParts.Length ? " " fsJoinArray(aParts, " · ") : "")
        sColor := lTesting ? "Gray" : !lReading ? "Default" : oDisk.lSaved ? "9A3412" : "2E7D32"
        aTexts.Push({sText: sText, sColor: sColor, sTip: lReading ? sName " — " fsLoc(oDisk.lSaved ? "tipDiskSaved" : "tipDiskNow", oDisk.sWhen) : ""})
        sState .= sText "|" sColor "|"
        lTestable := lTestable || flDiskTestable(oDisk)
        lSaved := lSaved || (lReading && oDisk.lSaved), lNow := lNow || (lReading && !oDisk.lSaved)
    }
    oUi.btnDiskTest.Enabled := !oApp.lBusy && lTestable
    if (sState == sStateShown)
        return
    sStateShown := sState
    ; button: check mark = everything just measured, else the loop arrow
    sButton := IsObject(CDiskTest.oDisk) || !(lSaved || lNow) ? "Gray" : lSaved ? "9A3412" : "2E7D32"
    if (sButton != sButtonShown)
        sButtonShown := sButton, oUi.btnDiskTest.SetFont("c" sButton), oUi.btnDiskTest.Text := Chr(sButton = "2E7D32" ? 0x2714 : 0x21BB)
    ; the ones that do not fit go to the tooltip of the last text ("+2")
    oUi.btnDiskTest.GetPos(&iX, , &iWidth)
    iX += iWidth + 8, iRight := oApp.iClientWidth - 340 - 245 - 10, sMore := "", iMore := 0
    for iSlot, oLabel in oUi.aDiskLabels {
        if (iSlot > aTexts.Length || iMore) {
            oLabel.Visible := false
            continue
        }
        oText := aTexts[iSlot]
        iTextWidth := fiDiskTextWidth(oText.sText)
        iReserve := iSlot < aTexts.Length ? 30 : 0   ; room for "+N"
        if (iX + iTextWidth + iReserve > iRight || (iSlot = oUi.aDiskLabels.Length && iReserve)) {
            iMore := aTexts.Length - iSlot + 1, sMore := fsLoc("tipDiskMore")
            Loop iMore
                sMore .= "`n" aTexts[iSlot + A_Index - 1].sText
            oText := {sText: "+" iMore, sColor: "Default", sTip: sMore}, iTextWidth := fiDiskTextWidth(oText.sText)
        }
        oLabel.SetFont("c" oText.sColor)
        oLabel.Text := oText.sText, oLabel.sTip := oText.sTip
        oLabel.Move(iX, , iTextWidth), oLabel.Visible := true, oLabel.Redraw()
        iX += iTextWidth + 14
    }
}

fiDiskTextWidth(psText) => Ceil(fiTextPixels(oUi.aDiskLabels[1], psText) * 96 / A_ScreenDPI) + 2

; Button beside the drives: tests all of them again; the new readings replace the ones in the INI.
fRetestDisks(*) {
    if oApp.lBusy
        return
    sError := ""
    for sFolder in [oUi.cbSrc.Text, faDstFolders()*]
        if ((sRoot := fsNormalizeRoot(sFolder, &sError)) != "")
            foDisk(sRoot).lTested := false
    fShowDisks()
}

; The drive that holds a folder: {sKind: "diskSsd", "diskHdd", "diskNet", "diskCloud" or "diskUnknown" (oStrings keys), iSpeed:
; bytes per second and fAccess: ms per scattered read, both of the read test (0 and -1 = none), lGuess: kind told by
; the test, sWhen: date of the test, lSaved: read from the INI, sKey: name in the INI, lTested, sVolume: root of the
; volume, sPhysical: identity of the disk (the same for two partitions), sFolder: a folder on it, for the test}.
; Links are followed. One object per volume.
;   psFolder - existing folder, full path.
foDisk(psFolder) {
    static oVolumes := Map()
    if oApp.oDiskByFolder.Has(psFolder)
        return oApp.oDiskByFolder[psFolder]
    sReal := foLinkTarget(psFolder).sRealPath
    if (sReal = "")
        sReal := psFolder
    sVolume := StrLower(fsVolumePath(sReal)), sDevice := SubStr(sVolume, 1, 2) = "\\" ? sVolume : fsVolumeDevice(sVolume)
    if !oVolumes.Has(sDevice) {
        oDisk := oVolumes[sDevice] := {sKind: fsDiskKind(sVolume), iSpeed: 0, fAccess: -1, lGuess: false, sWhen: "", lSaved: false
            , sKey: "", lTested: false, sVolume: sVolume, sPhysical: fsPhysicalDisk(sVolume), sFolder: psFolder}
        if flDiskTestable(oDisk)
            oDisk.sKey := fsDiskKey(sVolume), fLoadDiskReading(oDisk)
    }
    oVolumes[sDevice].sFolder := psFolder
    return oApp.oDiskByFolder[psFolder] := oVolumes[sDevice]
}

; Identity of the disk behind a volume: device type and number; the volume itself when Windows does not tell
; (network drives, volumes over several disks).
fsPhysicalDisk(psVolume) {
    if (SubStr(psVolume, 1, 2) = "\\")
        return psVolume
    hDevice := DllCall("CreateFileW", "Str", fsVolumeDevice(psVolume), "UInt", 0, "UInt", 3, "Ptr", 0, "UInt", 3, "UInt", 0, "Ptr", 0, "Ptr")
    if (hDevice = -1)
        return psVolume
    oNumber := Buffer(12, 0), iReturned := 0   ; IOCTL_STORAGE_GET_DEVICE_NUMBER
    lOk := DllCall("DeviceIoControl", "Ptr", hDevice, "UInt", 0x2D1080, "Ptr", 0, "UInt", 0, "Ptr", oNumber, "UInt", 12, "UInt*", &iReturned, "Ptr", 0)
    DllCall("CloseHandle", "Ptr", hDevice)
    return lOk ? NumGet(oNumber, 0, "UInt") ":" NumGet(oNumber, 4, "UInt") : psVolume
}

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

; Tells whether what a path leads to is out of the scanned folder ("Ignore links outside the base path"). A target
; that cannot be opened (broken link, missing file, no permission) is judged by the place written in the link, or
; by the nearest folder above that can be opened.
;   psPath - full path without the \\?\ prefix; piDepth - steps already taken (links in a loop end as "inside").
flLeadsOutside(psPath, piDepth := 0) {
    if (psPath = oApp.sScanRoot || piDepth > 60)
        return false
    if (oApp.sScanRealRoot != "" && (sRealPath := foLinkTarget(psPath).sRealPath) != "")
        return !flIsInFolder(sRealPath, oApp.sScanRealRoot)
    if ((sTarget := fsLinkText(psPath)) != "")
        return flLeadsOutside(sTarget, piDepth + 1)
    sParent := fsParentPath(psPath)
    if (sParent = psPath || sParent = "" || sParent = "\" || SubStr(psPath, 1, 11) = "\\?\Volume{")
        return true   ; reached the top without meeting the scanned folder
    return flLeadsOutside(sParent, piDepth + 1)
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

; True when psFolder is psAncestor or one of its subfolders (compared without case).
flIsInFolder(psFolder, psAncestor) {
    sAncestor := RTrim(psAncestor, "\")
    return psFolder = sAncestor || SubStr(psFolder, 1, StrLen(sAncestor) + 1) = sAncestor "\"
}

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

; Returns the folder part of a path ("C:\a\b.txt" -> "C:\a"; a path without "\" is returned as-is).
fsParentPath(psPath) => (iSlash := InStr(psPath, "\", , -1)) ? SubStr(psPath, 1, iSlash - 1) : psPath

; Root of the volume holding a path, without the \\?\ prefix and with a trailing backslash: "E:\",
; a mount folder "C:\Mount\Disk\", or "\\server\share\".
;   psPath - full path without the \\?\ prefix.
fsVolumePath(psPath) {
    oRoot := Buffer(2 * 32768, 0)
    if !DllCall("GetVolumePathNameW", "Str", fsLongPath(psPath), "Ptr", oRoot, "UInt", 32768)
        && !(StrLen(psPath) < 260 && DllCall("GetVolumePathNameW", "Str", psPath, "Ptr", oRoot, "UInt", 32768))
        return SubStr(psPath, 2, 1) = ":" ? SubStr(psPath, 1, 3) : psPath "\"
    sRoot := StrGet(oRoot)
    sRoot := SubStr(sRoot, 1, 8) = "\\?\UNC\" ? "\\" SubStr(sRoot, 9) : SubStr(sRoot, 1, 4) = "\\?\" ? SubStr(sRoot, 5) : sRoot
    return SubStr(sRoot, -1) = "\" ? sRoot : sRoot "\"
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
    aParts := StrSplit(IniRead(sSettingsFile, "DriveSpeed", poDisk.sKey, ""), ";")
    if (aParts.Length != 4 || !IsNumber(aParts[1]) || !IsInteger(aParts[2]))
        return
    poDisk.fAccess := Number(aParts[1]), poDisk.iSpeed := Integer(aParts[2]), poDisk.sWhen := aParts[4]
    poDisk.lSaved := true, poDisk.lTested := true
    if (poDisk.sKind = "diskUnknown" && (aParts[3] = "diskSsd" || aParts[3] = "diskHdd"))
        poDisk.sKind := aParts[3], poDisk.lGuess := true
}

fSaveDiskReading(poDisk) {
    try IniWrite(Format("{:.3f}", poDisk.fAccess) ";" poDisk.iSpeed ";" (poDisk.lGuess ? poDisk.sKind : "") ";" poDisk.sWhen, sSettingsFile, "DriveSpeed", poDisk.sKey)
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
;  CContentPool — content of several files checked at the same time
; ===========================================================================
; Second phase of a comparison: files whose only difference is the dates. The first, last and middle 512 bytes are
; read here; the hashes run in Windows threads made of a small block of machine code (ArchiveRepacker\src\
; hashthread.c) that never calls back into AutoHotkey, which only runs safely on its own thread. The script starts
; them, polls them and applies the results. One destination at a time (fRunGroup); its progress goes from 0 to 100 %
; by the bytes it has to read. The hashes are kept in CHashCache, so a file is read once, by whatever name or path.
; Task: {oResult, iBytes, iPlan: bytes to read, lAlone, aSides: [source, destination]}; side: {sPath, hFile, hThread,
; sState: "ready", "running", "shared" (another side is reading the same file, oOther), "done" or "failed", sHash,
; hHash, oBuffer, oContext, lKnown: not read by this side, sKey: CHashCache.fsKeyOf when it was opened, iStarted}.
class CContentPool {
    static iBufferSize := 1024 * 1024

    __New(psAlgorithm) {
        this.sAlgorithm := psAlgorithm
        this.iAllFiles := 0, this.iAllBytes := 0, this.iAllMs := 0, this.iMostJobs := 1   ; all destinations
        this.iFiles := 0, this.iPlanned := 1, this.iFilesDone := 0, this.iDone := 0, this.iBytesRead := 0   ; this one
        this.iProgressTick := 0, this.iStartTick := A_TickCount
        this.aActive := [], this.aBuffers := [], this.oReading := Map()   ; key of a file being read: its side
        this.iReused := 0, this.iAllReused := 0   ; sides that did not have to be read
        this.iAloneOver := foParseSize(oUi.edJobsMax.Value).iBytes   ; -1 = no limit
    }

    ; Checks the files of one destination, in the order received.
    ;   paResults - results; poDst - destination (oCompareContext.aDst); plSrcReachable; poOpts - foGetOptions output;
    ;   Returns the text about what was read ("" when nothing had to be hashed).
    fRunGroup(paResults, poDst, psSrcRoot, plSrcReachable, poOpts) {
        this.sLabel := poDst.sLabel, this.iFiles := paResults.Length, this.iFilesDone := 0, this.iDone := 0
        this.iBytesRead := 0, this.iStartTick := A_TickCount, this.iPlanned := 0, this.iReused := 0
        sSrcLong := fsLongPath(psSrcRoot)
        for oResult in paResults {
            oResult.iReadPlan := oResult.oSrc.iSize * (2 - CHashCache.flExpected(sSrcLong "\" oResult.oSrc.sRel, oResult.oSrc, this.sAlgorithm)
                - CHashCache.flExpected(poDst.sLong "\" oResult.oSrc.sRel, oResult.oDst, this.sAlgorithm))
            this.iPlanned += oResult.iReadPlan
        }
        this.lTogether := false, this.iLimit := 1
        if plSrcReachable {
            oSrcDisk := foDisk(psSrcRoot), oDstDisk := foDisk(poDst.sRoot)
            this.lTogether := flReadTogether(oSrcDisk, oDstDisk)
            this.iLimit := fiContentJobs(oSrcDisk, oDstDisk), this.iMostJobs := Max(this.iMostJobs, this.iLimit)
        }
        iNext := 1
        while ((iNext <= paResults.Length || this.aActive.Length) && !oApp.lCancel) {
            this.fCollect()
            iTick := A_TickCount
            while (iNext <= paResults.Length && this.aActive.Length < this.iLimit && !oApp.lCancel && A_TickCount - iTick < 50) {
                oResult := paResults[iNext]
                lAlone := this.iLimit = 1 || (this.iAloneOver >= 0 && oResult.oSrc.iSize > this.iAloneOver)
                if (this.aActive.Length && (lAlone || this.aActive[1].lAlone))
                    break   ; a large file waits for the running ones, and nothing starts beside it
                iNext++
                this.fStart(oResult, poDst, psSrcRoot, plSrcReachable, poOpts, lAlone)
            }
            this.fShow(iNext <= paResults.Length ? paResults[iNext].oSrc.sRel : "")
            if (this.aActive.Length && (this.aActive.Length >= this.iLimit || iNext > paResults.Length || this.aActive[1].lAlone))
                this.fWait()
            Sleep(-1)
        }
        this.fStop()   ; only something to do after Cancel
        this.iAllReused += this.iReused
        this.iAllFiles += this.iFilesDone, this.iAllBytes += this.iBytesRead, this.iAllMs += A_TickCount - this.iStartTick
        return this.fsSummary(this.iBytesRead, A_TickCount - this.iStartTick, this.iLimit, this.iReused)
    }

    ; Cheap checks of a file; when they do not tell the files apart, its hashes are started.
    fStart(poResult, poDst, psSrcRoot, plSrcReachable, poOpts, plAlone) {
        oCheck := foCheckContent(poResult.oSrc, poResult.oDst, psSrcRoot, plSrcReachable, poDst.sLong, poOpts)
        oTask := {oResult: poResult, iBytes: poResult.oSrc.iSize, iPlan: poResult.iReadPlan, lAlone: plAlone, aSides: []}
        if !oCheck.HasOwnProp("aHandles") {
            this.fFinish(oTask, oCheck)
            return
        }
        for iSide, hFile in oCheck.aHandles
            oTask.aSides.Push({iSide: iSide, hFile: hFile, hThread: 0, sState: "ready", sHash: "", hHash: 0, oBuffer: "", oContext: "", lKnown: false
                , sPath: (iSide = 1 ? fsLongPath(psSrcRoot) : poDst.sLong) "\" poResult.oSrc.sRel, sKey: oCheck.aKeys[iSide], iStarted: 0, oOther: ""})
        oSrcSide := oTask.aSides[1]
        this.fStartSide(oTask, oSrcSide)
        if (oSrcSide.sState = "done" || this.lTogether)
            this.fStartSide(oTask, oTask.aSides[2])
        this.aActive.Push(oTask)
        if (poResult.HasOwnProp("iRow") && oTask.iBytes >= 8 * 1024 * 1024)   ; the others end before anyone reads it
            oUi.lv.Modify(poResult.iRow, "-Check", fsLoc("stChecking"))
    }

    ; Gets the hash of one side of a task: a known one, the one that another side is already reading (hard links), or a
    ; new thread that reads the file; without a thread (never seen) it is hashed right here.
    fStartSide(poTask, poSide) {
        static hKernel := DllCall("GetModuleHandleW", "Str", "kernel32", "Ptr")
        static pReadFile := DllCall("GetProcAddress", "Ptr", hKernel, "AStr", "ReadFile", "Ptr")
        static pLastError := DllCall("GetProcAddress", "Ptr", hKernel, "AStr", "GetLastError", "Ptr")
        static pHashData := DllCall("GetProcAddress", "Ptr", DllCall("LoadLibraryW", "Str", "bcrypt", "Ptr"), "AStr", "BCryptHashData", "Ptr")
        if (poSide.sKey != "") {
            CHashCache.oPaths[poSide.sPath] := poSide.sKey
            if ((poSide.sHash := CHashCache.fsHash(poSide.sKey, this.sAlgorithm)) != "") {
                poSide.sState := "done", poSide.lKnown := true, this.iReused++
                return
            }
            if this.oReading.Has(poSide.sKey) {
                poSide.sState := "shared", poSide.oOther := this.oReading[poSide.sKey]
                return
            }
            this.oReading[poSide.sKey] := poSide
        }
        DllCall("GetSystemTimeAsFileTime", "Int64*", &iNow := 0), poSide.iStarted := iNow
        hCode := CContentPool.fhThreadCode()
        if (hCode && (poSide.hHash := fhCreateHash(this.sAlgorithm))
            && DllCall("SetFilePointerEx", "Ptr", poSide.hFile, "Int64", 0, "Ptr", 0, "UInt", 0)) {
            poSide.oBuffer := this.aBuffers.Length ? this.aBuffers.Pop() : Buffer(CContentPool.iBufferSize)
            poSide.oContext := Buffer(120, 0)   ; CTX of hashthread.c with one hasher (kind 1 = CNG)
            NumPut("Ptr", poSide.hFile, "Ptr", pReadFile, "Ptr", pLastError, "Ptr", poSide.oBuffer.Ptr, "Int64", poSide.oBuffer.Size, poSide.oContext)
            NumPut("Int64", 1, "Int64", 1, "Ptr", pHashData, "Ptr", poSide.hHash, poSide.oContext, 72)
            poSide.hThread := DllCall("CreateThread", "Ptr", 0, "UPtr", 0, "Ptr", hCode, "Ptr", poSide.oContext, "UInt", 0, "Ptr", 0, "Ptr")
            if poSide.hThread {
                poSide.sState := "running"
                return
            }
        }
        this.fFreeSide(poSide, false)
        poSide.sHash := fsHashHandle(poSide.hFile, this.sAlgorithm)
        poSide.sState := poSide.sHash = "" ? "failed" : "done"
        this.iBytesRead += poTask.iBytes
        this.fNoteHash(poSide)
    }

    ; A side was read (or failed): its hash is kept, if the file did not change meanwhile.
    fNoteHash(poSide) {
        if (poSide.sKey = "")
            return
        this.oReading.Delete(poSide.sKey)
        if (poSide.sHash != "" && CHashCache.flUnchanged(poSide.hFile, poSide.sKey))
            CHashCache.fRemember(poSide.sKey, this.sAlgorithm, poSide.sHash, poSide.iStarted)
    }

    ; Collects the threads that ended; a task whose two sides are over is finished. Never waits.
    fCollect() {
        iPos := this.aActive.Length
        while (iPos > 0) {
            oTask := this.aActive[iPos]
            for oSide in oTask.aSides
                if (oSide.sState = "running" && DllCall("WaitForSingleObject", "Ptr", oSide.hThread, "UInt", 0, "UInt") != 0x102) {
                    if (NumGet(oSide.oContext, 56, "Int64") = 1)   ; read to the end
                        oSide.sHash := fsFinishHash(oSide.hHash, this.sAlgorithm)
                    this.iBytesRead += NumGet(oSide.oContext, 40, "Int64")
                    oSide.sState := oSide.sHash = "" ? "failed" : "done"
                    this.fFreeSide(oSide, false)
                    this.fNoteHash(oSide)
                } else if (oSide.sState = "shared" && oSide.oOther.sState != "running") {
                    if (oSide.oOther.sState = "done")
                        oSide.sHash := oSide.oOther.sHash, oSide.sState := "done", oSide.lKnown := true, this.iReused++
                    else
                        this.fStartSide(oTask, oSide)   ; the other one failed or was stopped
                    oSide.oOther := ""
                }
            oSrcSide := oTask.aSides[1], oDstSide := oTask.aSides[2]
            if (oSrcSide.sState = "done" && oDstSide.sState = "ready")
                this.fStartSide(oTask, oDstSide)
            for oSide in oTask.aSides   ; one side cannot be read: the other one is not needed
                if (oSide.sState = "running" && oTask.aSides[3 - oSide.iSide].sState = "failed")
                    NumPut("Int64", 1, oSide.oContext, 48)
            if (oSrcSide.sState = "failed" && oDstSide.sState = "shared")
                oDstSide.sState := "failed", oDstSide.oOther := ""
            if (!(oSrcSide.sState ~= "running|shared") && !(oDstSide.sState ~= "running|shared")) {
                this.aActive.RemoveAt(iPos)
                this.fEndTask(oTask)
            }
            iPos--
        }
    }

    ; Both hashes are over (or failed): result of the file.
    fEndTask(poTask) {
        for oSide in poTask.aSides
            this.fFreeSide(oSide, true)
        sSrcHash := poTask.aSides[1].sHash, sDstHash := poTask.aSides[2].sHash
        sName := RegExReplace(this.sAlgorithm, "^SHA", "SHA-")
        if (sSrcHash = "" || sDstHash = "")
            this.fFinish(poTask, {lDiffers: false, aNote: [oApp.lCancel ? "ctCanceled" : "ctHashFail"]})
        else
            this.fFinish(poTask, {lDiffers: sSrcHash != sDstHash, aNote: [sSrcHash = sDstHash ? "ctEqualHash" : "ctDiffHash", sName]})
    }

    fFinish(poTask, poContent) {
        oResult := poTask.oResult
        oResult.oContent := {lDiffers: poContent.lDiffers, aNote: poContent.aNote}
        fEvaluate(oResult, oApp.oOpts)   ; stays listed: "dates" or "content"
        oResult.lCheck := flSomethingToApply(oResult)
        fUpdateResultRow(oResult)
        this.iFilesDone++, this.iDone += poTask.iPlan
    }

    ; Waits until a thread ends or the window gets a message (100 ms at most).
    fWait() {
        aHandles := []
        for oTask in this.aActive
            for oSide in oTask.aSides
                if (oSide.sState = "running" && aHandles.Length < 63)
                    aHandles.Push(oSide.hThread)
        if !aHandles.Length
            return
        oHandles := Buffer(8 * aHandles.Length)
        for iPosition, hThread in aHandles
            NumPut("Ptr", hThread, oHandles, 8 * (iPosition - 1))
        DllCall("MsgWaitForMultipleObjects", "UInt", aHandles.Length, "Ptr", oHandles, "Int", false, "UInt", 100, "UInt", 0x4FF, "UInt")   ; QS_ALLINPUT
    }

    ; Ends the pool: running threads are stopped (Cancel) and their files keep "content not checked".
    fStop() {
        for oTask in this.aActive
            for oSide in oTask.aSides
                if (oSide.sState = "running")
                    NumPut("Int64", 1, oSide.oContext, 48)
        for oTask in this.aActive {
            for oSide in oTask.aSides
                if (oSide.sState = "running") {
                    if (DllCall("WaitForSingleObject", "Ptr", oSide.hThread, "UInt", 5000, "UInt") = 0x102) {
                        static aStuck := []   ; stuck in a read (lost network drive?): it still uses its memory
                        aStuck.Push(oSide.Clone())
                        oSide.hFile := -1, oSide.hThread := 0, oSide.hHash := 0, oSide.oBuffer := ""
                    }
                    oSide.sState := "failed"
                } else if (oSide.sState = "shared")
                    oSide.sState := "failed", oSide.oOther := ""
            oTask.aSides[1].sHash := ""
            this.fEndTask(oTask)
        }
        this.aActive := [], this.aBuffers := [], this.oReading := Map()
    }

    ; Frees what a side holds (its thread must be over).
    ;   plFile - true to close the file too.
    fFreeSide(poSide, plFile) {
        if poSide.hThread
            DllCall("CloseHandle", "Ptr", poSide.hThread), poSide.hThread := 0
        if poSide.hHash
            DllCall("bcrypt\BCryptDestroyHash", "Ptr", poSide.hHash), poSide.hHash := 0
        if IsObject(poSide.oBuffer)
            this.aBuffers.Push(poSide.oBuffer), poSide.oBuffer := ""
        if (plFile && poSide.hFile != -1)
            DllCall("CloseHandle", "Ptr", poSide.hFile), poSide.hFile := -1
    }

    ; Taskbar and status bar, at most five times a second.
    ;   psNext - next file, named while none is being hashed.
    fShow(psNext) {
        if (A_TickCount - this.iProgressTick < 200)
            return
        this.iProgressTick := A_TickCount
        iDone := this.iDone, iRead := this.iBytesRead, sFile := psNext
        for oTask in this.aActive {
            iTask := 0
            for oSide in oTask.aSides {
                iBytes := oSide.sState = "running" ? NumGet(oSide.oContext, 40, "Int64") : oSide.sState = "done" && !oSide.lKnown ? oTask.iBytes : 0
                iTask += iBytes, iRead += oSide.sState = "running" ? iBytes : 0
            }
            iDone += Min(iTask, oTask.iPlan)
            if (A_Index = 1)
                sFile := oTask.oResult.oSrc.sRel " (" (oTask.iPlan ? Min(100, iTask * 100 // oTask.iPlan) : 100) " %)"
        }
        iPlanned := Max(1, this.iPlanned)
        CTaskbarProgress.fSet(oMainWin.Hwnd, iDone, iPlanned)
        fSetStatus(fsLoc("sbChecking", this.sLabel, this.iFilesDone, this.iFiles, this.aActive.Length, Min(100, iDone * 100 // iPlanned)
            , fsFormatBytes(iRead * 1000 // Max(1, A_TickCount - this.iStartTick)), StrLen(sFile) > 90 ? "…" SubStr(sFile, -89) : sFile))
    }

    ; Text with the bytes read, time and speed, and with the hashes reused ("" when nothing was hashed).
    fsSummary(piBytes, piMs, piJobs, piReused) {
        piMs := Max(1, piMs)
        return (piBytes ? fsLoc("sbContentRead", fsFormatBytes(piBytes), fsFormatNumber(piMs / 1000, 1), fsFormatBytes(piBytes * 1000 // piMs), piJobs) : "")
            . (piReused ? fsLoc("sbHashesReused", piReused) : "")
    }

    fsTotal() => this.fsSummary(this.iAllBytes, this.iAllMs, this.iMostJobs, this.iAllReused)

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
;  CHashCache — hashes of the files read since the program was opened
; =============================================================================
; In memory only (Rafael): a program just opened reads everything. It does not depend on the listing, on the folders
; chosen or on which side a file is. A file is the same one while its volume, File ID (FRN), size and modified date
; are the same (Rafael, 2026-12-31): when any of them changes, its hash is no longer found. The names of a file with
; hard links have the same key. Any failure here only means that the file is read again.
class CHashCache {
    static oHashes := Map()                    ; key (fsKeyOf) -> Map(algorithm -> hex digest)
    static oPaths := CHashCache.foNoCase()     ; full long path -> last key seen there; only to foresee what will be read
    static oVolumes := Map()                   ; volume -> true when its File IDs are permanent (NTFS, ReFS)

    static foNoCase() {
        oMap := Map(), oMap.CaseSense := false
        return oMap
    }

    ; Key of an open file, "volume|File ID|size|modified date" ("" when it cannot be known). The volume is its GUID, or
    ; its server and share, besides the serial number: a cloned disk has the same serial number and the same File IDs.
    ; Where File IDs are not permanent (FAT, exFAT, some servers) the path is part of the key.
    static fsKeyOf(phFile) {
        static oInfo := Buffer(52), oId := Buffer(24), oPath := Buffer(2 * 32768)
        if !DllCall("GetFileInformationByHandle", "Ptr", phFile, "Ptr", oInfo)
            return ""
        iSerial := NumGet(oInfo, 28, "UInt")
        iIdHigh := 0, iIdLow := (NumGet(oInfo, 44, "UInt") << 32) | NumGet(oInfo, 48, "UInt")
        if DllCall("GetFileInformationByHandleEx", "Ptr", phFile, "Int", 18, "Ptr", oId, "UInt", 24)   ; FileIdInfo: 128 bits, for ReFS
            iIdLow := NumGet(oId, 8, "Int64"), iIdHigh := NumGet(oId, 16, "Int64")
        sPath := "", sVolume := ""
        for iName in [9, 8] {   ; VOLUME_NAME_GUID, then VOLUME_NAME_DOS (network); FILE_NAME_OPENED is the faster one
            iLength := DllCall("GetFinalPathNameByHandleW", "Ptr", phFile, "Ptr", oPath, "UInt", 32768, "UInt", iName, "UInt")
            if (!iLength || iLength >= 32768)
                continue
            sPath := StrLower(StrGet(oPath, iLength, "UTF-16"))
            if RegExMatch(sPath, "^\\\\\?\\(volume\{[^}]+\}|unc\\[^\\]+\\[^\\]+|[a-z]:)", &oMatch) {
                sVolume := oMatch[1]
                break
            }
        }
        sVolume .= "|" iSerial
        if !this.oVolumes.Has(sVolume) {
            oName := Buffer(2 * 64, 0)
            this.oVolumes[sVolume] := DllCall("GetVolumeInformationByHandleW", "Ptr", phFile, "Ptr", 0, "UInt", 0, "Ptr", 0, "Ptr", 0, "Ptr", 0, "Ptr", oName, "UInt", 64)
                && StrGet(oName) ~= "i)^(NTFS|ReFS)$" ? true : false
        }
        if (!this.oVolumes[sVolume] || !(iIdLow || iIdHigh)) {
            if (sPath = "")
                return ""
            sVolume .= "|" sPath
        }
        return sVolume "|" iIdHigh "." iIdLow this.fsTail((NumGet(oInfo, 32, "UInt") << 32) | NumGet(oInfo, 36, "UInt"), NumGet(oInfo, 20, "Int64"))
    }

    ; Tells whether an open file still has the size and the modified date of its key.
    static flUnchanged(phFile, psKey) {
        static oInfo := Buffer(52)
        if !DllCall("GetFileInformationByHandle", "Ptr", phFile, "Ptr", oInfo)
            return false
        sTail := this.fsTail((NumGet(oInfo, 32, "UInt") << 32) | NumGet(oInfo, 36, "UInt"), NumGet(oInfo, 20, "Int64"))
        return SubStr(psKey, -StrLen(sTail)) == sTail
    }

    static fsTail(piSize, ptModified) => "|" piSize "|" ptModified

    ; Key of a file by its path (a link is not followed), opened for its properties only; "" while there is no hash.
    static fsKeyOfPath(psPathLong) {
        if !this.oHashes.Count
            return ""
        hFile := DllCall("CreateFileW", "Str", psPathLong, "UInt", 0x80, "UInt", 7, "Ptr", 0, "UInt", 3, "UInt", 0x02200000, "Ptr", 0, "Ptr")
        if (hFile = -1)
            return ""
        sKey := this.fsKeyOf(hFile)
        DllCall("CloseHandle", "Ptr", hFile)
        return sKey
    }

    ; Known hash of a file, or "".
    static fsHash(psKey, psAlgorithm) => psKey != "" && this.oHashes.Has(psKey) ? this.oHashes[psKey].Get(psAlgorithm, "") : ""

    ; Tells, without opening the file, whether its hash should be known (for the progress).
    ;   poEntry - listing/destination entry, with the size and the date it has now.
    static flExpected(psPathLong, poEntry, psAlgorithm) {
        sKey := this.oPaths.Get(psPathLong, ""), sTail := this.fsTail(poEntry.iSize, poEntry.tModifiedFiletime)
        return SubStr(sKey, -StrLen(sTail)) == sTail && this.fsHash(sKey, psAlgorithm) != ""
    }

    ; Keeps the hash of a file that was just read whole. Not when it had been changed less than 3 seconds before: one more
    ; change could leave the same date (FAT counts the seconds two by two).
    ;   ptStarted - FILETIME of the start of the reading.
    static fRemember(psKey, psAlgorithm, psHash, ptStarted) {
        if (Abs(ptStarted - Integer(SubStr(psKey, InStr(psKey, "|", , -1) + 1))) < 30000000)
            return
        if !this.oHashes.Has(psKey)
            this.oHashes[psKey] := Map()
        this.oHashes[psKey][psAlgorithm] := psHash
    }

    ; This program changed the modified date of a file: its hashes go with it to the new date.
    ;   psKey - its key before the change; psPathLong - its path.
    static fFollowDate(psKey, psPathLong) {
        if !this.oHashes.Has(psKey)
            return
        sNewKey := this.fsKeyOfPath(psPathLong), iDate := InStr(psKey, "|", , -1)
        if (sNewKey == psKey || SubStr(sNewKey, 1, InStr(sNewKey, "|", , -1)) != SubStr(psKey, 1, iDate))
            return
        this.oHashes[sNewKey] := this.oHashes.Delete(psKey)
        this.oPaths[psPathLong] := sNewKey
    }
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
        SetTimer(fShowDisks, -10)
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
    }

    static fTick() {
        iStepEnd := A_TickCount + 60, oDisk := CDiskTest.oDisk
        while (A_TickCount < iStepEnd && IsObject(oDisk) && CDiskTest.oDisk = oDisk) {   ; a click may end the test meanwhile
            if (!CDiskTest.lPending && !CDiskTest.flNextRead())
                || (A_TickCount - CDiskTest.iStart > 8000) {
                CDiskTest.fStop(true)
                return
            }
            if (DllCall("WaitForSingleObject", "Ptr", CDiskTest.hEvent, "UInt", 60, "UInt") = 0x102)
                return   ; slow (disk waking up?): looked at again in the next step
            if (CDiskTest.oDisk != oDisk)
                return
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
        sLines := "", aSorted := []   ; largest first
        for oFile in aFound
            sLines .= oFile.iSize "|" A_Index "`n"
        Loop Parse Sort(RTrim(sLines, "`n"), "N R"), "`n"
            aSorted.Push(aFound[Integer(StrSplit(A_LoopField, "|")[2])])
        return sLines = "" ? aFound : aSorted
    }
}

; ===========================================================================
;  CLatestVersion — is there a newer version in the public repository?
; ===========================================================================
; Latest version of a script, read once from its folder in the public repository: __latest-version.txt holds the suffix
; of the newest file name, "1.21.8-20261230". The request is asynchronous (the window never waits) and every failure is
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
