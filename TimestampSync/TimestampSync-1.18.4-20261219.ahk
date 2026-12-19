#Requires AutoHotkey v2.0
#SingleInstance Off
#NoTrayIcon   ; no tray icon: the script only works through its main window
; =============================================================================
;  TimestampSync — copies modified/created dates from one folder tree (source)
;  to another tree with an equivalent structure (destination).
;
;  Version 1.18.4 — 2026-12-19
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
;    TimestampSync.ahk [source_folder] [destination_folder] [listing.tsv|.tsv.zip|.tsv.gz|.tsv.z]
;    TimestampSync.ahk /src <folder> /dst <folder> [/restore <state.ini>]
;    Without switches, the 1st folder is the source and the 2nd the destination;
;    a file is loaded as a listing. Folders given here win over the last ones
;    remembered in TimestampSync.ini (next to the script: last source,
;    destination and filter rules, nothing else). Dropping folders onto the script icon in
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
;    * Compact grid: the "Type" column only shows when folders are included, the
;      modified/created date columns only while their option is checked, and
;      the status, size and date columns fit their content (dates wider with
;      fractions; status refitted after comparing and after applying).
;    * Grid filled live during the comparison, with status, relative path,
;      type, size, source/destination dates and notes columns (including the
;      difference Δ = destination − source); sortable by column.
;    * A single "Size" column (source size, or the destination's for items that
;      only exist there); a size difference is described in the notes.
;    * Sizes shown in multiples, binary (KiB, MiB, GiB… base 1024, default) or
;      SI (kB, MB, GB… base 1000); the size column sorts by the exact byte count
;      (files over 2 GiB included), and exports include the exact bytes.
;    * Notes column sorts by the first date difference it mentions (signed, in
;      time units); rows without a date difference always go to the end.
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
;      one checked row and one date kind), "+ Files..."/"+ Folder..." (valid
;      source), "Review as tree..." (a listing), "Export results..." (rows).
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
;    * Detects differences in dates (modified and/or created, with a tolerance
;      in ms), size (with the exact bytes in the notes), type, items missing
;      from the destination and items that exist only in the destination.
;      Defaults: only the modified date is compared; created date, folders,
;      missing items, destination-only items and online-only files are off.
;    * "Consider fractions of a second" (off by default): when off, dates are
;      compared and shown in whole seconds; when on, with full 100 ns precision.
;      The listing (temporary or exported) always keeps the full precision, so
;      this is decided at comparison time.
;    * Whole-hour differences (1 to 14 h, within 2 s) are flagged in the status,
;      e.g. "Modified ≠ (-3 h)", with a note pointing to a likely time zone or
;      daylight saving offset; the status bar counts them.
;    * Hardlinks: for destination files whose dates differ, the number of hardlinks
;      is read and shown (all names of a file share one set of dates). Option
;      "Hardlinks:" decides what applying does with them: apply anyway (changes
;      every name), do not apply (default), or replace that name with an
;      identical independent copy of the destination file (data, ADS, extended
;      attributes, permissions when allowed, attributes, dates) and apply to it,
;      leaving the other names and their dates untouched.
;    * Tolerance helpers: "−1 h"/"+1 h" buttons change the tolerance by one hour,
;      and "FAT tolerance (+2 s)" adds the 2-second granularity of FAT/exFAT
;      modified times (also used when verifying applied dates).
;    * Optional content check when dates differ: first, last and middle 512
;      bytes and, if all equal, a full hash (SHA-256/SHA-512 via CNG). Files are
;      checked from the smallest to the largest (the grid keeps its order), so
;      the "file X of Y" counter moves quickly through the many small files.
;    * Size filter "Compare only files sized" with inclusive "min" and "max"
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
;    * Text box with rules, one per line, same syntax as ChecksumSidecars and
;      ArchiveRepacker: plain lines include, lines starting with - or !
;      exclude (exclusions win); folders end with \ or /; wildcards * ? **;
;      name rules or rules anchored to the root. With at least one include,
;      only files matching a file include, and folders (with everything in
;      them) matching a folder include, are compared and exported; other
;      folders are still scanned, only not listed for comparison.
;    * Exclusions are applied while scanning (excluded folders are not
;      entered) and again when comparing/exporting; includes only when
;      comparing/exporting, so editing them needs no new scan.
;    * Visual selection of exclusions before the scan ("+ Files...", "+
;      Folder...") and after it ("Review as tree...": unchecking items creates
;      "-" rules; the tree shows every item not excluded).
;    * Volume root (C:\, D:\, volume mounted in a folder) as source: the
;      exclusions -\System Volume Information\, -\$RECYCLE.BIN\ and -sync.ffs_db
;      (FreeFileSync database, any folder) are pre-filled.
;    * Older listings/restart states (exclusions only, no prefix) load their
;      rules as "-" lines.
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
sAppVersion := "1.18.4"       ; keep in step with the "Version" line of the header
sAppDate := "2026-12-19"

; Icon (tray + windows): TimestampSync.ico in the same folder as the script
if (!A_IsCompiled && FileExist(A_ScriptDir "\TimestampSync.ico"))
    TraySetIcon(A_ScriptDir "\TimestampSync.ico")

; ----------------------------------------------------------------------------- oUi texts [English, Portuguese]
oStrings := Map(
    "appTitle", ["TimestampSync — file timestamp transfer", "TimestampSync — transferência de datas de arquivos"],
    "adminTitle", ["   [Administrator]", "   [Administrador]"],
    "lblSource", ["Source folder:", "Pasta de origem:"],
    "lblListing", ["Listing:", "Listagem:"],
    "lblDest", ["Destination folder:", "Pasta de destino:"],
    "btnScan", ["1. Scan source", "1. Escanear origem"],
    "listingNone", ["(none — scan the source or load a listing)", "(nenhuma — escaneie a origem ou carregue uma listagem)"],
    "btnLoad", ["Load...", "Carregar..."],
    "btnExport", ["Export...", "Exportar..."],
    "btnCompare", ["2. Compare with destination", "2. Comparar com destino"],
    "chkFollowDir", ["Follow folder symlinks/junctions", "Seguir symlinks/junctions de pastas"],
    "chkFollowFile", ["Follow file symlinks (target size)", "Seguir symlinks de arquivos (tamanho do alvo)"],
    "chkDirs", ["Include folders", "Incluir pastas"],
    "chkExtras", ["List items only in destination", "Listar itens só no destino"],
    "chkMissing", ["List items missing from destination", "Listar itens inexistentes no destino"],
    "chkMod", ["Modified date", "Data de modificação"],
    "chkCre", ["Created date", "Data de criação"],
    "chkFat", ["FAT tolerance (+2 s)", "Tolerância FAT (+2 s)"],
    "chkSubSecond", ["Consider fractions of a second", "Considerar frações de segundo"],
    "sbSubSecondOn", ["Fractions of a second are now compared and shown; run the comparison again to also list items that differ only in fractions.", "Frações de segundo agora são comparadas e exibidas; compare de novo para listar também itens que diferem só nas frações."],
    "stHours", [" ({} h)", " ({} h)"],
    "noteTimeZone", ["whole-hour difference: likely a time zone/daylight saving offset", "diferença em horas inteiras: provável fuso horário/horário de verão"],
    "compareWholeHours", [" — {} with whole-hour differences (time zone?)", " — {} com diferença em horas inteiras (fuso horário?)"],
    "sbTolerance", ["Tolerance: {} ms ({})", "Tolerância: {} ms ({})"],
    "sbSubSecondOff", ["Fractions of a second are now ignored (times compared and shown in whole seconds).", "Frações de segundo agora são ignoradas (horários comparados e exibidos em segundos inteiros)."],
    "lblTol", ["Tolerance (ms):", "Tolerância (ms):"],
    "btnCancel", ["Cancel", "Cancelar"],
    "chkOnline", ["Include online-only files (OneDrive/Dropbox/Google Drive)", "Incluir arquivos somente online (OneDrive/Dropbox/Google Drive)"],
    "chkContent", ["If dates differ, check the content:", "Se as datas diferirem, verificar o conteúdo:"],
    "btnAdmin", ["Restart as administrator...", "Reexecutar como administrador..."],
    "versionCopied", ["copied", "copiado"],
    "lblExcl", ["Filters — one per line: names, extensions or paths to consider; start a line with - or ! to exclude; folders end with \ (see `"Syntax...`").", "Filtros — um por linha: nomes, extensões ou caminhos a considerar; inicie a linha com - ou ! para excluir; pastas terminam com \ (veja `"Sintaxe...`")."],
    "btnExclFiles", ["+ Files...", "+ Arquivos..."],
    "btnExclDir", ["+ Folder...", "+ Pasta..."],
    "btnExclTree", ["Review as tree...", "Revisar em árvore..."],
    "btnExclHelp", ["Syntax...", "Sintaxe..."],
    "colStatus", ["Status", "Status"],
    "colPath", ["Relative path", "Caminho relativo"],
    "colKind", ["Type", "Tipo"],
    "colSize", ["Size", "Tamanho"],
    "colModSrc", ["Modified (source)", "Modificação origem"],
    "colModDst", ["Modified (dest.)", "Modificação destino"],
    "colCreSrc", ["Created (source)", "Criação origem"],
    "colCreDst", ["Created (dest.)", "Criação destino"],
    "colNotes", ["Notes (Δ = dest. − source)", "Obs. (Δ = destino − origem)"],
    "btnAll", ["Check all", "Marcar todos"],
    "btnNone", ["Uncheck all", "Desmarcar todos"],
    "btnDates", ["Check dates ≠ only", "Marcar só datas ≠"],
    "btnApply", ["3. Apply to checked (→ destination)", "3. Aplicar aos marcados (→ destino)"],
    "btnApplyRev", ["Apply in reverse (→ source)", "Aplicar inverso (→ origem)"],
    "confirmApplyRev", ["REVERSE: apply the destination's {} dates to {} item(s) of the SOURCE:`n`n{}`n`nSymlinks and junctions are changed on the link itself (the target is not touched).`n`nContinue?", "INVERSO: aplicar as datas de {} do destino em {} item(ns) da ORIGEM:`n`n{}`n`nSymlinks e junctions são alterados no próprio link (o alvo não é tocado).`n`nContinuar?"],
    "undoSaved", ["`n`nUndo listing (original dates, load it to restore): {}", "`n`nListagem de undo (datas originais; carregue-a para restaurar): {}"],
    "undoFailed", ["The undo listing could not be written ({}).`n`nApply anyway, without undo?", "Não foi possível gravar a listagem de undo ({}).`n`nAplicar mesmo assim, sem undo?"],
    "undoLoaded", ["This is an UNDO listing, written on {} before applying dates: it holds the ORIGINAL dates of {} item(s) of:`n`n{}`n`n"
        . "Set as they were when applying:`n• Destination: that same folder`n• Include folders: {}`n• Modified date: {}`n• Created date: {}`n`n"
        . "To restore: 2. Compare, check the rows (`"Check dates ≠ only`") and 3. Apply.`n`n"
        . "Check before comparing:`n• the filter box ({} rule(s) now) and the size filter still apply: clear them so no item is left out;`n"
        . "• turn on `"Consider fractions of a second`" to restore sub-second differences too;`n"
        . "• `"List items only in destination`" is not needed for a restore.",
        "Esta é uma listagem de UNDO, gravada em {} antes de aplicar datas: ela guarda as datas ORIGINAIS de {} item(ns) de:`n`n{}`n`n"
        . "Ajustado como estava ao aplicar:`n• Destino: essa mesma pasta`n• Incluir pastas: {}`n• Data de modificação: {}`n• Data de criação: {}`n`n"
        . "Para restaurar: 2. Comparar, marcar as linhas (`"Marcar só datas ≠`") e 3. Aplicar.`n`n"
        . "Confira antes de comparar:`n• a caixa de filtros ({} regra(s) agora) e o filtro de tamanho continuam valendo: limpe-os para nenhum item ficar de fora;`n"
        . "• ligue `"Considerar frações de segundo`" para restaurar também diferenças abaixo de 1 s;`n"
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
    "helpText", ["One rule per line (case-insensitive). Lines starting with # or `; are comments.`n`n"
        . "• Plain line  →  INCLUDE: when there is at least one, only matching items are compared and exported.`n"
        . "• Line starting with - or !  →  EXCLUDE (exclusions win over includes).`n`n"
        . "• Ends with \ or /  →  FOLDER rule (the folder and all its contents).`n"
        . "   No trailing slash  →  FILE rule (includes file symlinks).`n`n"
        . "• No \ in the middle  →  matches the NAME at any level:`n"
        . "      *.mkv      -*.tmp      !Thumbs.db      -~$*      -node_modules\      -.git\`n`n"
        . "• With \ (or starting with \)  →  path relative to the source root:`n"
        . "      \2024\      -\backup\      -\a.txt      docs\*.bak      -photos\2020\`n`n"
        . "• Wildcards:  *  anything except \     ?  one character     **  anything, including \`n"
        . "      -**\cache\   (cache folder at any depth — same as  -cache\ )`n"
        . "      \proj\**\*.obj   (only *.obj at any level below \proj)`n`n"
        . "With only file includes (e.g. *.mkv), folders are not compared; a folder include (e.g. \2024\) "
        . "also takes the folder itself and everything under it.`n`n"
        . "Exclusions apply when scanning the source (excluded folders are not entered) and again when comparing and exporting "
        . "(and when scanning destination extras); removing one only brings items back after a new scan. "
        . "Includes apply when comparing and exporting; an include anchored to the root (\_2026*\, docs\*.bak) also limits "
        . "the scan to the folders where it can match, so widening one needs a new scan.`n"
        . "`"+ Files...`" / `"+ Folder...`" pick items to exclude before the scan; `"Review as tree...`" "
        . "lets you uncheck items after the scan.",
        "Uma regra por linha (maiúsculas/minúsculas são indiferentes). Linhas iniciadas por # ou `; são comentários.`n`n"
        . "• Linha comum  →  INCLUIR: havendo ao menos uma, só os itens que combinam são comparados e exportados.`n"
        . "• Linha iniciada por - ou !  →  EXCLUIR (exclusões prevalecem sobre inclusões).`n`n"
        . "• Termina com \ ou /  →  regra de PASTA (a pasta e todo o conteúdo).`n"
        . "   Sem barra no final  →  regra de ARQUIVO (inclui symlinks de arquivo).`n`n"
        . "• Sem \ no meio  →  vale para o NOME em qualquer nível:`n"
        . "      *.mkv      -*.tmp      !Thumbs.db      -~$*      -node_modules\      -.git\`n`n"
        . "• Com \ (ou começando com \)  →  caminho relativo à raiz da origem:`n"
        . "      \2024\      -\backup\      -\a.txt      docs\*.bak      -fotos\2020\`n`n"
        . "• Curingas:  *  qualquer coisa exceto \     ?  um caractere     **  qualquer coisa, inclusive \`n"
        . "      -**\cache\   (pasta cache em qualquer profundidade — igual a  -cache\ )`n"
        . "      \proj\**\*.obj   (só *.obj em qualquer nível abaixo de \proj)`n`n"
        . "Só com inclusões de arquivo (ex.: *.mkv), pastas não são comparadas; uma inclusão de pasta (ex.: \2024\) "
        . "leva a própria pasta e tudo o que há dentro dela.`n`n"
        . "As exclusões valem na varredura da origem (pastas excluídas não são percorridas) e de novo ao comparar e ao exportar "
        . "(e na varredura de extras do destino); remover uma só traz itens de volta após nova varredura. "
        . "As inclusões valem ao comparar e ao exportar; uma inclusão ancorada na raiz (\_2026*\, docs\*.bak) também limita "
        . "a varredura às pastas onde ela pode combinar, então ampliá-la exige nova varredura.`n"
        . "`"+ Arquivos...`" / `"+ Pasta...`" escolhem itens a excluir antes da varredura; `"Revisar em árvore...`" "
        . "permite desmarcar itens depois da varredura."],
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
    "deltaMod", ["Δmod {}", "Δmod {}"],
    "deltaCre", ["Δcre {}", "Δcri {}"],
    "stApplied", ["✔ Applied", "✔ Aplicado"],
    "stStill", [" — still: {}", " — ainda: {}"],
    "stAppliedDiffers", ["⚠ Applied, but differs: {}", "⚠ Aplicado, mas difere: {}"],
    "stApplyFailed", ["✖ ERROR applying", "✖ ERRO ao aplicar"],
    "noteFsResolution", ["file system date resolution? (adjust the tolerance)", "resolução de datas do sistema de arquivos? (ajuste a tolerância)"],
    "stChecking", ["⏳ Checking content…", "⏳ Verificando conteúdo…"],
    "noteLongSrc", ["long path in source ({})", "caminho longo na origem ({})"],
    "noteLongDst", ["long path in destination ({})", "caminho longo no destino ({})"],
    "noteSrc", ["source: {}", "origem: {}"],
    "noteDst", ["destination: {}", "destino: {}"],
    "noteSrcOnline", ["source is online-only", "origem somente online"],
    "noteContentPending", ["content not checked (click Compare with destination)", "conteúdo não verificado (clique em Comparar com destino)"],
    "noteDstOnline", ["destination is online-only", "destino somente online"],
    "ctSrcUnreachable", ["content not checked: source unreachable", "conteúdo não verificado: origem inacessível"],
    "ctOnline", ["content not checked: online-only (avoids download)", "conteúdo não verificado: somente online (evita download)"],
    "ctOpenSrc", ["content not checked (source): {}", "conteúdo não verificado (origem): {}"],
    "ctOpenDst", ["content not checked (destination): {}", "conteúdo não verificado (destino): {}"],
    "ctSizeNow", ["content ≠ (current size differs)", "conteúdo ≠ (tamanho atual difere)"],
    "ctEmpty", ["content equal (empty)", "conteúdo igual (vazio)"],
    "ctReadFail", ["content not checked: read failure", "conteúdo não verificado: falha de leitura"],
    "ctHead", ["content ≠ (first 512 bytes)", "conteúdo ≠ (512 bytes iniciais)"],
    "ctTail", ["content ≠ (last 512 bytes)", "conteúdo ≠ (512 bytes finais)"],
    "ctMiddle", ["content ≠ (middle 512 bytes)", "conteúdo ≠ (512 bytes do meio)"],
    "ctBytes", ["content equal (byte by byte)", "conteúdo igual (comparado byte a byte)"],
    "ctHashFail", ["content not checked: hash failure", "conteúdo não verificado: falha no hash"],
    "ctCanceled", ["content not checked (canceled)", "conteúdo não verificado (cancelado)"],
    "ctEqualHash", ["content equal ({})", "conteúdo igual ({})"],
    "ctDiffHash", ["content ≠ ({})", "conteúdo ≠ ({})"],
    "progContent", ["Checking content — file {} of {} ({}%, {} in total)", "Verificando conteúdo — arquivo {} de {} ({}%, {} no total)"],
    "progContentShort", ["Checking content", "Verificando conteúdo"],
    "progHash", [" — hash {}%", " — hash {}%"],
    "hashSrcTag", [" (source)", " (origem)"],
    "hashDstTag", [" (destination)", " (destino)"],
    "volumeDefaults", ["Volume root: default exclusions added (System Volume Information, $RECYCLE.BIN, sync.ffs_db). Remove them from the box to include them.", "Raiz de volume: exclusões padrão adicionadas (System Volume Information, $RECYCLE.BIN, sync.ffs_db). Remova-as da caixa se quiser incluí-las."],
    "errSaveState", ["Could not save the current state:`n{}", "Não foi possível salvar o estado atual:`n{}"],
    "elevationCanceled", ["Elevation canceled — continuing without administrator privileges.", "Elevação cancelada — continuando sem privilégios de administrador."],
    "whatBoth", ["modified and created", "modificação e criação"],
    "whatMod", ["modified", "modificação"],
    "whatCre", ["created", "criação"],
    "confirmApply", ["Apply the listing's {} dates to {} item(s) in:`n`n{}`n`nSymlinks and junctions are changed on the link itself (the target is not touched).`n`nContinue?", "Aplicar as datas de {} da listagem em {} item(ns) de:`n`n{}`n`nSymlinks e junctions são alterados no próprio link (o alvo não é tocado).`n`nContinuar?"],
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
    "lblUnits", ["Size units:", "Unidades de tamanho:"],
    "unitsBinary", ["Binary (KiB, MiB, GiB…)", "Binário (KiB, MiB, GiB…)"],
    "unitsSI", ["SI (kB, MB, GB…)", "SI (kB, MB, GB…)"],
    "lblNumbers", ["Number format:", "Formato numérico:"],
    "numbersEU", ["EU/global (1.234,56)", "UE/global (1.234,56)"],
    "numbersUS", ["US (1,234.56)", "EUA (1,234.56)"],
    "lblHardlinks", ["Hardlinks:", "Hardlinks:"],
    "hlApply", ["Apply anyway (changes every link)", "Aplicar mesmo assim (altera todos os links)"],
    "hlSkip", ["Do not apply to files with several links", "Não aplicar em arquivos com vários links"],
    "hlCopy", ["Make an identical copy and apply to it", "Criar cópia idêntica e aplicar nela"],
    "noteHardlinks", ["hardlinks: {}", "hardlinks: {}"],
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
    "noteSize", ["size: {} → {}", "tamanho: {} → {}"],
    "noteSizeBytes", ["size: {} → {} bytes", "tamanho: {} → {} bytes"],
    "colBytes", ["Size (bytes)", "Tamanho (bytes)"],
    "lblSizeFilter", ["Compare only files sized (inclusive):", "Comparar só arquivos com tamanho (inclusivo):"],
    "lblMinSize", ["min", "mín."],
    "lblMaxSize", ["max", "máx."],
    "lblSizeHint", ["bytes or k, m, g, t; ▲▼ change the multiple; folders are not filtered", "bytes ou k, m, g, t; ▲▼ trocam o múltiplo; pastas não são filtradas"],
    "sizeCueNone", ["no limit", "sem limite"],
    "errMinSize", ["Invalid minimum size: `"{}`" (examples: 1536, 100k, 1,5g).", "Tamanho mínimo inválido: `"{}`" (exemplos: 1536, 100k, 1,5g)."],
    "errMaxSize", ["Invalid maximum size: `"{}`" (examples: 1536, 100k, 1,5g).", "Tamanho máximo inválido: `"{}`" (exemplos: 1536, 100k, 1,5g)."],
    "errSizeRange", ["The minimum size is larger than the maximum size.", "O tamanho mínimo é maior que o máximo."],
    "sizeRangeNone", ["no limits", "sem limites"],
    "sbSizeFilterSet", ["Size filter: {} (used by the next comparison).", "Filtro de tamanho: {} (vale na próxima comparação)."],
    "sbSizeFilter", ["{}Size filter: {} — {} row(s) shown, {} hidden{}.", "{}Filtro de tamanho: {} — {} linha(s) exibida(s), {} oculta(s){}."],
    "sbSizeFilterNew", ["; {} file(s) compared now", "; {} arquivo(s) comparado(s) agora"],
    "sbSizeFilterContent", [" — content of {} file(s) NOT checked: click `"2. Compare with destination`" to check dates and content", " — conteúdo de {} arquivo(s) NÃO verificado: clique em `"2. Comparar com destino`" para verificar datas e conteúdo"],
    "compareSizeFilter", [" — size filter {}: {} file(s) outside it not compared", " — filtro de tamanho {}: {} arquivo(s) fora dele não comparado(s)"],
    "btnToggle", ["Toggle selected", "Alternar selecionadas"]
)
aColumnKeys := ["colStatus", "colPath", "colKind", "colSize", "colModSrc", "colModDst", "colCreSrc", "colCreDst", "colNotes"]
iSizeColumn := 4          ; visible size column (multiples)
iNotesColumn := 9         ; visible notes column
iColumnIndex := 10        ; hidden column with the result index (survives grid sorting)
iBytesColumn := 11        ; hidden column with the exact size in bytes (sorting and export)
iDeltaSortColumn := 12    ; hidden column with the notes sort key, filled when the notes column is sorted

sTempList := A_Temp "\TimestampSync_listagem.tsv"
sSettingsFile := A_ScriptDir "\" sAppName ".ini"   ; last source, destination and filter rules (nothing else)
sThisPcClsid := "::{20D04FE0-3AEA-1069-A2D8-08002B30309D}"   ; "This PC" (My Computer) shell folder
iPickerExpandTries := 0   ; fExpandPickerThisPc attempts while the folder picker opens
iPickerReachedAt := 0      ; fExpandPickerThisPc try at which the field's folder was reached (0 = not yet)
sPickerTargetName := ""    ; tree text of the folder the picker should show ("" = "This PC" mode)
; default exclusions (patterns without the "-" prefix) when the chosen root is a volume root (C:\, D:\, mount folder...)
aVolumeExcludes := ["\System Volume Information\", "\$RECYCLE.BIN\", "sync.ffs_db"]
; "online-only" files (Files On-Demand): RECALL_ON_DATA_ACCESS | RECALL_ON_OPEN | OFFLINE
iOnlineMask := 0x400000 | 0x40000 | 0x1000
; check boxes saved/restored when restarting as administrator
aStateCheckboxes := ["chkFollowDir", "chkFollowFile", "chkDirs", "chkExtras", "chkMissing", "chkMod", "chkCre", "chkSubSecond", "chkFat", "chkOnline", "chkContent"]

oApp := {sLang: "en", aList: [], oMeta: Map(), aResults: [], oOpts: "", sDstRoot: "", lCancel: false, iLastTick: 0
    , aScanRules: [], aScanIncludes: [], iScanExcluded: 0, iLastExcluded: 0, lScanOnline: false, iScanOnlineExcluded: 0
    , oContentProgress: "", aLocalized: [], aLocalizedLists: [], lBusy: false
    , sUnitStyle: "binary", sNumberStyle: "eu"   ; defaults: binary multiples (KiB, MiB...) and EU separators (1.234,56)
    , iMinBytes: 0, iMaxBytes: -1                 ; size filter in force (inclusive; -1 = no maximum)
    , aCompareCandidates: [], oComparedKeys: "", oResultByRel: "", oCompareContext: "", lBulkCheck: false}
oApp.lPrivileges := flEnablePrivilege("SeBackupPrivilege") && flEnablePrivilege("SeRestorePrivilege")

; ----------------------------------------------------------------------------- GUI
oMainWin := Gui("+Resize +MinSize1100x670")
oMainWin.SetFont("s9", "Segoe UI")
oUi := {}

foAddLocalized("Text", "x10 y14 w115", "lblSource")
oUi.edSrc := oMainWin.AddEdit("x130 y10 w500 h23")
oUi.btnSrc := oMainWin.AddButton("x635 y10 w30 h23", "...")
oUi.btnScan := foAddLocalized("Button", "x670 y10 w180 h23", "btnScan")

foAddLocalized("Text", "x10 y46 w80", "lblListing")
oUi.btnSwap := oMainWin.AddButton("x95 y42 w30 h23", "⇅")   ; swaps source and destination
oUi.btnSwap.SetFont("s12 bold")   ; larger, bold arrows are easier to read
oUi.edList := oMainWin.AddEdit("x130 y42 w500 h23 ReadOnly")
oUi.btnLoad := foAddLocalized("Button", "x635 y42 w105 h23", "btnLoad")
oUi.btnExport := foAddLocalized("Button", "x745 y42 w105 h23", "btnExport")

foAddLocalized("Text", "x10 y78 w115", "lblDest")
oUi.edDst := oMainWin.AddEdit("x130 y74 w500 h23")
oUi.btnDst := oMainWin.AddButton("x635 y74 w30 h23", "...")
oUi.btnCompare := foAddLocalized("Button", "x670 y74 w180 h23 Default", "btnCompare")

oUi.chkFollowDir := foAddLocalized("Checkbox", "x10 y110", "chkFollowDir")
oUi.chkFollowFile := foAddLocalized("Checkbox", "x+20 yp", "chkFollowFile")
oUi.chkDirs := foAddLocalized("Checkbox", "x+20 yp", "chkDirs")
oUi.chkExtras := foAddLocalized("Checkbox", "x+20 yp", "chkExtras")
oUi.chkMissing := foAddLocalized("Checkbox", "x+20 yp", "chkMissing")

oUi.chkMod := foAddLocalized("Checkbox", "x10 y136 Checked", "chkMod")
oUi.chkCre := foAddLocalized("Checkbox", "x+20 yp", "chkCre")
oUi.chkSubSecond := foAddLocalized("Checkbox", "x+20 yp", "chkSubSecond")   ; off: whole seconds only
foAddLocalized("Text", "x+25 yp", "lblTol")
oUi.edTol := oMainWin.AddEdit("x+5 yp-3 w70 h21 Number", "0")
oUi.btnTolMinus := oMainWin.AddButton("x+3 yp-1 w42 h23", "−1 h")   ; tolerance -1 hour (not below 0)
oUi.btnTolPlus := oMainWin.AddButton("x+2 yp w42 h23", "+1 h")      ; tolerance +1 hour
oUi.chkFat := foAddLocalized("Checkbox", "x+15 yp+4", "chkFat")    ; +2 s: FAT/exFAT store times in 2 s steps

oUi.chkOnline := foAddLocalized("Checkbox", "x10 y164", "chkOnline")
oUi.chkContent := foAddLocalized("Checkbox", "x+20 yp", "chkContent")
oUi.ddlHash := oMainWin.AddDropDownList("x+5 yp-3 w80 Choose1", ["SHA-256", "SHA-512"])

foAddLocalized("Text", "x10 y194", "lblUnits")
oUi.ddlUnits := foAddLocalizedList("x+5 y190 w190", ["unitsBinary", "unitsSI"])
foAddLocalized("Text", "x+25 y194", "lblNumbers")
oUi.ddlNumbers := foAddLocalizedList("x+5 y190 w190", ["numbersEU", "numbersUS"])
foAddLocalized("Text", "x+25 y194", "lblHardlinks")
oUi.ddlHardlinks := foAddLocalizedList("x+5 y190 w290", ["hlApply", "hlSkip", "hlCopy"])
oUi.ddlHardlinks.Value := 2   ; default: do not apply to files with several links (no side effects)

; size filter: inclusive min/max fields with "▲"/"▼" buttons that move the value one multiple up/down
foAddLocalized("Text", "x10 y224", "lblSizeFilter")
foAddLocalized("Text", "x+8 y224", "lblMinSize")
oUi.edMinSize := oMainWin.AddEdit("x+4 y220 w80 h21")
oUi.btnMinUp := oMainWin.AddButton("x+2 y219 w22 h23", "▲")
oUi.btnMinDown := oMainWin.AddButton("x+1 y219 w22 h23", "▼")
oUi.btnSizeSwap := oMainWin.AddButton("x+8 y219 w30 h23 Disabled", "⇄")   ; moves the only filled value to the other field
oUi.btnSizeSwap.SetFont("s12 bold")
foAddLocalized("Text", "x+8 y224", "lblMaxSize")
oUi.edMaxSize := oMainWin.AddEdit("x+4 y220 w80 h21")
oUi.btnMaxUp := oMainWin.AddButton("x+2 y219 w22 h23", "▲")
oUi.btnMaxDown := oMainWin.AddButton("x+1 y219 w22 h23", "▼")
foAddLocalized("Text", "x+14 y224", "lblSizeHint")

foAddLocalized("Text", "x10 y250", "lblExcl")
oUi.edExcl := oMainWin.AddEdit("x10 y268 w800 h96 Multi WantReturn -Wrap HScroll")
oUi.btnExclFiles := foAddLocalized("Button", "x815 y268 w150 h23", "btnExclFiles")
oUi.btnExclDir := foAddLocalized("Button", "x815 y292 w150 h23", "btnExclDir")
oUi.btnExclTree := foAddLocalized("Button", "x815 y316 w150 h23", "btnExclTree")
oUi.btnExclHelp := foAddLocalized("Button", "x815 y340 w150 h23", "btnExclHelp")

iGridTop := 372
aColumnTitles := []
for sColumnKey in aColumnKeys
    aColumnTitles.Push(fsLoc(sColumnKey))
aColumnTitles.Push("#", "bytes", "deltaSort")
oUi.lv := oMainWin.AddListView("x10 y" iGridTop " w900 h300 Checked Grid", aColumnTitles)
; size and notes columns are sorted through hidden columns (fOnGridColumnClick); "Float" sorts 64-bit
; values correctly ("Integer" only handles 32-bit numbers, so files over 2 GiB would sort wrong)
for iColumnNumber, sColumnWidth in [170, 330, 100, "95 Right NoSort", 180, 180, 180, 180, "260 NoSort", "0 Integer", "0 Float", "0 Float"]
    oUi.lv.ModifyCol(iColumnNumber, sColumnWidth)

oUi.btnAll := foAddLocalized("Button", "x10 y470 w110 h28", "btnAll")
oUi.btnNone := foAddLocalized("Button", "x+5 yp w120 h28", "btnNone")
oUi.btnDates := foAddLocalized("Button", "x+5 yp w130 h28", "btnDates")
oUi.btnToggle := foAddLocalized("Button", "x+5 yp w140 h28 Disabled", "btnToggle")   ; flips the checks of the selected rows
oUi.btnApply := foAddLocalized("Button", "x+15 yp w230 h28", "btnApply")
oUi.btnApplyRev := foAddLocalized("Button", "x+5 yp w195 h28 Disabled", "btnApplyRev")   ; destination dates onto the source
oUi.btnCancel := foAddLocalized("Button", "x+10 yp w90 h28 Disabled", "btnCancel")
oUi.btnExportRes := foAddLocalized("Button", "x10 y502 w150 h26", "btnExportRes")   ; bottom strip, left
; bottom-right corner strip: "Restart as administrator" (red text: a button cannot have a text colour),
; then the language selector in the corner
oMainWin.SetFont("s9 Bold cRed")
oUi.btnAdmin := foAddLocalized("Text", "x684 y504 w230 h23 Border Center 0x200", "btnAdmin")   ; SS_CENTERIMAGE
oMainWin.SetFont("s9 Norm cDefault")
if (A_IsAdmin)
    oUi.btnAdmin.Visible := false
oUi.ddlLang := oMainWin.AddDropDownList("x920 y505 w100 Choose1", ["English", "Português"])
oUi.statusBar := oMainWin.AddStatusBar()
flEnablePathAutoComplete(oUi.edSrc), flEnablePathAutoComplete(oUi.edDst)

oUi.btnSrc.OnEvent("Click", (*) => (fBrowseInto(oUi.edSrc, fsLoc("pickSource")), fEnsureVolumeDefaults(oUi.edSrc.Value)))
oUi.btnDst.OnEvent("Click", (*) => fBrowseInto(oUi.edDst, fsLoc("pickDest")))
oUi.btnSwap.OnEvent("Click", fSwapPaths)
oUi.btnScan.OnEvent("Click", fDoScan)
oUi.btnLoad.OnEvent("Click", fDoLoad)
oUi.btnExport.OnEvent("Click", fDoExport)
oUi.btnCompare.OnEvent("Click", fDoCompare)
oUi.btnCancel.OnEvent("Click", (*) => oApp.lCancel := true)
oUi.btnAll.OnEvent("Click", (*) => (oUi.lv.Modify(0, "Check"), fUpdateButtonStates()))
oUi.btnNone.OnEvent("Click", (*) => (oUi.lv.Modify(0, "-Check"), fUpdateButtonStates()))
oUi.btnDates.OnEvent("Click", (*) => (fMarkDates(), fUpdateButtonStates()))
oUi.btnToggle.OnEvent("Click", fToggleSelectedChecks)
oUi.btnApply.OnEvent("Click", (*) => fDoApply(false))
oUi.btnApplyRev.OnEvent("Click", (*) => fDoApply(true))
oUi.btnExportRes.OnEvent("Click", fDoExportResults)
oUi.lv.OnEvent("ContextMenu", fResultContextMenu)
oUi.lv.OnEvent("ColClick", fOnGridColumnClick)
oUi.lv.OnEvent("ItemCheck", fUpdateButtonStates)
oUi.lv.OnEvent("ItemSelect", fOnGridSelect)
oUi.lv.OnNotify(-12, fOnGridCustomDraw)   ; NM_CUSTOMDRAW: alternating row background
oUi.edSrc.OnEvent("Change", fOnPathTyped)
oUi.edDst.OnEvent("Change", fOnPathTyped)
oUi.chkMod.OnEvent("Click", (*) => (fUpdateButtonStates(), fApplyColumnLayout()))
oUi.chkCre.OnEvent("Click", (*) => (fUpdateButtonStates(), fApplyColumnLayout()))
oUi.ddlUnits.OnEvent("Change", (*) => (fSetDisplayFormat(), fOnSizeFilterChanged()))   ; k/M/G change meaning
oUi.edMinSize.OnEvent("Change", (*) => (SetTimer(fOnSizeFilterChanged, -1500), fUpdateSizeSwapButton()))   ; applied 1.5 s after the last key
oUi.edMaxSize.OnEvent("Change", (*) => (SetTimer(fOnSizeFilterChanged, -1500), fUpdateSizeSwapButton()))
oUi.btnSizeSwap.OnEvent("Click", fSwapSizeFields)
for oSizeEdit in [oUi.edMinSize, oUi.edMaxSize] {   ; thousands separators only while not being edited
    oSizeEdit.OnEvent("Focus", (poControl, *) => fOnSizeFieldFocus(poControl, true))
    oSizeEdit.OnEvent("LoseFocus", (poControl, *) => (fOnSizeFieldFocus(poControl, false), SetTimer(fOnSizeFilterChanged, -1)))   ; leaving the field applies it at once
}
oUi.btnMinUp.OnEvent("Click", (*) => fStepSizeField(oUi.edMinSize, 1))
oUi.btnMinDown.OnEvent("Click", (*) => fStepSizeField(oUi.edMinSize, -1))
oUi.btnMaxUp.OnEvent("Click", (*) => fStepSizeField(oUi.edMaxSize, 1))
oUi.btnMaxDown.OnEvent("Click", (*) => fStepSizeField(oUi.edMaxSize, -1))
oUi.chkSubSecond.OnEvent("Click", fToggleSubSecond)
oUi.chkDirs.OnEvent("Click", (*) => fApplyColumnLayout())
oUi.btnTolMinus.OnEvent("Click", (*) => fAdjustTolerance(-1))
oUi.btnTolPlus.OnEvent("Click", (*) => fAdjustTolerance(1))
oUi.ddlNumbers.OnEvent("Change", (*) => fSetDisplayFormat())
oUi.btnExclFiles.OnEvent("Click", fExclAddFiles)
oUi.btnExclDir.OnEvent("Click", fExclAddDir)
oUi.btnExclTree.OnEvent("Click", fReviewTree)
oUi.btnExclHelp.OnEvent("Click", fExclHelp)
oUi.btnAdmin.OnEvent("Click", fRelaunchAdmin)
oUi.ddlLang.OnEvent("Change", (*) => fSetLanguage(oUi.ddlLang.Value = 2 ? "pt" : "en"))
oUi.edSrc.OnEvent("LoseFocus", (*) => fEnsureVolumeDefaults(oUi.edSrc.Value))
oMainWin.OnEvent("Size", fOnSize)
oMainWin.OnEvent("DropFiles", fOnDrop)
oMainWin.OnEvent("Close", (*) => ExitApp())

fApplyLanguage()
fSetStatus(fsLoc(A_IsAdmin ? (oApp.lPrivileges ? "sbAdminPriv" : "sbAdminNoPriv") : "sbNotAdmin"))
oMainWin.Show("w1150 h800")
fScheduleRepaint(oMainWin.Hwnd)   ; first paint after the window shows
fSetupStatusVersion()

fLoadSettings()          ; last paths and filter rules; the command line below wins
fParseCommandLine()
fUpdateButtonStates()
OnExit(fSaveSettings)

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
    for aPair in oApp.aLocalized
        aPair[1].Text := fsLoc(aPair[2])
    sCueText := fsLoc("sizeCueNone")
    for oSizeEdit in [oUi.edMinSize, oUi.edMaxSize]
        SendMessage(0x1501, 1, StrPtr(sCueText), oSizeEdit)   ; EM_SETCUEBANNER: grey "no limit" while empty
    for aPair in oApp.aLocalizedLists {   ; rebuilds the items keeping the selection
        oDropDown := aPair[1], iSelectedIndex := oDropDown.Value
        aItemTexts := []
        for sItemKey in aPair[2]
            aItemTexts.Push(fsLoc(sItemKey))
        oDropDown.Delete(), oDropDown.Add(aItemTexts), oDropDown.Value := iSelectedIndex
    }
    for iColumnNumber, sColumnKey in aColumnKeys
        oUi.lv.ModifyCol(iColumnNumber, , fsLoc(sColumnKey))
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
}

; Adjusts the grid columns: "Type" is shown only when folders are included (without them the rows are
; files and the type rarely matters); the modified-date columns (6-7) and created-date columns (8-9) are
; shown only while their option ("Modified date" / "Created date") is checked; the status column and the
; visible size and date columns are fitted to their content, header and expected format (fFitColumn),
; keeping the list compact without cutting the rows that arrive while the grid is filled live.
fApplyColumnLayout() {
    fFitColumn(1, fsLoc("stMod") fsLoc("stHours", 1))   ; typical status text, e.g. "Modified ≠ (1 h)"
    oUi.lv.ModifyCol(3, oUi.chkDirs.Value ? 100 : 0)
    sSizeSample := fsFormatBytes(1047552)                           ; widest usual size text, e.g. "1.023 KiB"
    sDateSample := fsFileTimeToText(133000000000000000, flShowFraction())   ; full date in the current format
    fFitColumn(iSizeColumn, sSizeSample)
    for iColumnNumber, lVisible in [oUi.chkMod.Value, oUi.chkMod.Value, oUi.chkCre.Value, oUi.chkCre.Value] {
        if lVisible
            fFitColumn(iSizeColumn + iColumnNumber, sDateSample)
        else
            SendMessage(0x101E, iSizeColumn + iColumnNumber - 1, 0, oUi.lv)   ; LVM_SETCOLUMNWIDTH: hidden
    }
}

; Sets a grid column to the largest of: its content, its header and a sample of the text it will show.
; The sample keeps the column wide enough while the grid is empty or still being filled live (otherwise
; it would shrink to the header and cut the rows that arrive later).
;   piColumn - 1-based column number; psSample - typical (widest) cell text for that column.
fFitColumn(piColumn, psSample) {
    oUi.lv.ModifyCol(piColumn, "Auto")      ; fits the content
    iContentWidth := SendMessage(0x101D, piColumn - 1, 0, oUi.lv)   ; LVM_GETCOLUMNWIDTH
    oUi.lv.ModifyCol(piColumn, "AutoHdr")   ; fits the header
    iHeaderWidth := SendMessage(0x101D, piColumn - 1, 0, oUi.lv)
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
    iEditWidth := piWidth - 360
    iButtonX := 130 + iEditWidth + 5
    for oEditControl in [oUi.edSrc, oUi.edList, oUi.edDst]
        oEditControl.Move(, , iEditWidth)
    oUi.btnSrc.Move(iButtonX), oUi.btnScan.Move(iButtonX + 35)
    oUi.btnLoad.Move(iButtonX), oUi.btnExport.Move(iButtonX + 110)
    oUi.btnDst.Move(iButtonX), oUi.btnCompare.Move(iButtonX + 35)
    oUi.edExcl.Move(, , piWidth - 180)
    for oButton in [oUi.btnExclFiles, oUi.btnExclDir, oUi.btnExclTree, oUi.btnExclHelp]
        oButton.Move(piWidth - 160)
    iFootY := piHeight - 23 - 30               ; bottom strip, above the status bar
    iButtonY := iFootY - 36
    oUi.lv.Move(, , piWidth - 20, iButtonY - iGridTop - 6)
    for oButton in [oUi.btnAll, oUi.btnNone, oUi.btnDates, oUi.btnToggle, oUi.btnApply, oUi.btnApplyRev, oUi.btnCancel]
        oButton.Move(, iButtonY)
    oUi.btnExportRes.Move(10, iFootY - 2)
    oUi.ddlLang.Move(piWidth - 10 - 100, iFootY)
    oUi.btnAdmin.Move(piWidth - 10 - 100 - 6 - 230, iFootY)
    fLayoutStatusParts(piWidth)
    fScheduleRepaint(poGuiObj.Hwnd)   ; clear leftover fragments of moved controls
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

; Main window "DropFiles" event. Two folders: 1st = source, 2nd = destination (the "⇅" button
; swaps them); one folder: destination if dropped on its field, otherwise source; a file: loaded as
; a listing.
;   poGuiObj - the window; poDroppedOn - control under the mouse ("" if none);
;   paFileList - array of full paths; piPosX/piPosY - drop position (unused).
fOnDrop(poGuiObj, poDroppedOn, paFileList, piPosX, piPosY) {
    aDroppedFolders := [], aDroppedFiles := []
    for sDroppedPath in paFileList {
        if InStr(FileExist(sDroppedPath), "D")
            aDroppedFolders.Push(sDroppedPath)
        else
            aDroppedFiles.Push(sDroppedPath)
    }
    wTargetHwnd := IsObject(poDroppedOn) ? poDroppedOn.Hwnd : 0
    if (aDroppedFolders.Length >= 2)   ; two folders: 1st = source, 2nd = destination (the ⇅ button swaps them)
        fSetPaths(aDroppedFolders[1], aDroppedFolders[2])
    else if (aDroppedFolders.Length = 1 && wTargetHwnd = oUi.edDst.Hwnd)
        oUi.edDst.Value := aDroppedFolders[1]
    else if (aDroppedFolders.Length = 1)
        fSetPaths(aDroppedFolders[1], "")
    if (aDroppedFiles.Length)
        fLoadListingFile(aDroppedFiles[1])
}

; Enables the Windows folder autocomplete (same as the Run dialog) on a path field.
;   poEditControl - single-line Edit control. Returns true on success.
flEnablePathAutoComplete(poEditControl) {
    static iComReady := DllCall("ole32\CoInitialize", "Ptr", 0)   ; requires COM on the oUi thread
    return DllCall("shlwapi\SHAutoComplete", "Ptr", poEditControl.Hwnd, "UInt", 0x20 | 0x10000000, "Int") = 0
}

; Fills the source and/or destination fields; an empty value leaves that field unchanged.
;   psSrcPath/psDstPath - folder paths as typed by the user (any form accepted by fsNormalizeRoot).
fSetPaths(psSrcPath, psDstPath) {
    if (psSrcPath != "")
        oUi.edSrc.Value := psSrcPath, fEnsureVolumeDefaults(psSrcPath)
    if (psDstPath != "")
        oUi.edDst.Value := psDstPath
    fUpdateButtonStates()
}

; "⇅" button: swaps the source and destination fields (useful when drag and drop or the
; command line delivered them in the opposite order).
fSwapPaths(*) {
    sPreviousSrc := oUi.edSrc.Value
    oUi.edSrc.Value := oUi.edDst.Value
    oUi.edDst.Value := sPreviousSrc
    fEnsureVolumeDefaults(oUi.edSrc.Value)
    fUpdateButtonStates()
}

; Reads the command line (A_Args): "/src <folder>", "/dst <folder>", "/restore <state.ini>";
; without switches the 1st folder is the source, the 2nd the destination and a file is loaded as a
; listing. This is also what happens when folders are dropped onto the script icon in Explorer.
fParseCommandLine() {
    sStateFile := "", sSrcPath := "", sDstPath := "", aPositionalFolders := [], sListingFile := ""
    iArgumentIndex := 1
    while (iArgumentIndex <= A_Args.Length) {
        sArgument := A_Args[iArgumentIndex]
        lHasValue := iArgumentIndex < A_Args.Length
        if (sArgument = "/restore" && lHasValue)
            sStateFile := A_Args[++iArgumentIndex]
        else if (sArgument = "/src" && lHasValue)
            sSrcPath := fsCleanArgumentPath(A_Args[++iArgumentIndex])
        else if (sArgument = "/dst" && lHasValue)
            sDstPath := fsCleanArgumentPath(A_Args[++iArgumentIndex])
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
    if (sDstPath = "" && aPositionalFolders.Length >= 2)
        sDstPath := aPositionalFolders[2]
    fSetPaths(sSrcPath, sDstPath)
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

; Opens the folder picker and writes the chosen folder into a field.
;   poEditControl - Edit control that receives the path. Its folder is shown selected (scrolled into view,
;                   not expanded); a folder that no longer exists starts at its nearest existing parent;
;                   an empty field (or no existing parent) starts at "This PC", expanded to show the drives.
;   psPrompt      - text shown in the picker.
fBrowseInto(poEditControl, psPrompt) {
    global iPickerExpandTries, iPickerReachedAt, sPickerTargetName
    oMainWin.Opt("+OwnDialogs")   ; dialogs opened here are modal to the main window
    sStartPath := fsNearestExistingFolder(poEditControl.Value)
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
    if (sChosen != "")
        poEditControl.Value := sChosen
    fUpdateButtonStates()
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
fsVersionInfo() => sAppName " " sAppVersion " — " sAppDate

fSetupStatusVersion() {
    oUi.statusBar.OnEvent("Click", fOnStatusClick)
    OnMessage(0x200, fOnStatusMouseMove)   ; WM_MOUSEMOVE
}

; Sizes the parts: messages, then the version (as wide as its text), then an empty part under the size
; grip (right-aligned text in the last part would end under the grip and show only "1.").
;   piWidth - client width in GUI units (as the Size event gives it).
fLayoutStatusParts(piWidth) {
    fScale := A_ScreenDPI / 96
    iVersion := Round((fiStatusTextWidth(sAppVersion) + 16) / fScale)
    iGrip := Round((DllCall("GetSystemMetrics", "Int", 2) + 4) / fScale)   ; SM_CXVSCROLL: the size grip
    oUi.statusBar.SetParts(Max(50, piWidth - iVersion - iGrip), iVersion)   ; 3rd part: empty, under the size grip
    oUi.statusBar.SetText("`t`t" sAppVersion, 2)   ; two tabs = right-aligned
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
}

; Shows or hides the version tooltip; while shown, a timer hides it once the pointer leaves the text.
fUpdateVersionTip() {
    static lShown := false
    lOver := flOverVersionText()
    if (lOver && !lShown)
        ToolTip(fsVersionInfo(), , , 19)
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
    for oControl in [oUi.edSrc, oUi.edDst, oUi.btnSrc, oUi.btnSwap, oUi.btnScan, oUi.btnLoad, oUi.btnExport, oUi.btnDst, oUi.btnCompare, oUi.btnAll, oUi.btnNone
                  , oUi.btnDates, oUi.btnApply, oUi.btnApplyRev, oUi.btnExportRes, oUi.chkFollowDir, oUi.chkFollowFile, oUi.chkDirs
                  , oUi.chkExtras, oUi.chkMissing, oUi.chkMod, oUi.chkCre, oUi.chkSubSecond, oUi.edTol, oUi.btnTolMinus, oUi.btnTolPlus, oUi.chkFat, oUi.edExcl, oUi.btnExclFiles, oUi.btnExclDir
                  , oUi.btnExclTree, oUi.btnExclHelp, oUi.chkOnline, oUi.chkContent, oUi.ddlHash, oUi.btnAdmin, oUi.ddlLang, oUi.ddlUnits, oUi.ddlNumbers, oUi.ddlHardlinks
                  , oUi.edMinSize, oUi.edMaxSize, oUi.btnMinUp, oUi.btnMinDown, oUi.btnMaxUp, oUi.btnMaxDown, oUi.btnToggle, oUi.btnSizeSwap]
        oControl.Enabled := !plBusy
    oUi.btnCancel.Enabled := plBusy
    if !plBusy
        fUpdateButtonStates()   ; action buttons only where their requirements are met
}

; Enables each action button only when its requirements are met, instead of showing a message box:
;   Scan    - the source field holds an existing folder;
;   Export  - there is a listing (scanned or loaded);
;   Compare - there is a listing, the destination field holds an existing folder and the size filter is valid;
;   Apply   - there is a comparison, at least one row is checked and at least one date kind is checked;
;   Apply in reverse - same, and the source folder was reachable at the comparison;
;   also "+ Files..."/"+ Folder..." (valid source), "Review as tree..." (listing), "Export results..." (rows),
;   "Toggle selected" (selected rows), size "⇄" (exactly one size field filled).
; Does nothing while an operation runs (fSetBusy keeps everything disabled then) or while many rows are being
; checked at once (lBulkCheck: one ItemCheck event per row would probe the folders every time).
fUpdateButtonStates(*) {
    if (oApp.lBusy || oApp.lBulkCheck)
        return
    lHasListing := oApp.aList.Length > 0
    lSourceIsFolder := flIsExistingFolder(oUi.edSrc.Value)
    oUi.btnScan.Enabled := lSourceIsFolder
    oUi.btnExport.Enabled := lHasListing
    oUi.btnCompare.Enabled := lHasListing && flIsExistingFolder(oUi.edDst.Value) && foReadSizeFilter().lOk
    oUi.btnApply.Enabled := oApp.aResults.Length > 0 && oUi.lv.GetNext(0, "C") > 0 && (oUi.chkMod.Value || oUi.chkCre.Value)
    oUi.btnApplyRev.Enabled := oUi.btnApply.Enabled && IsObject(oApp.oCompareContext) && oApp.oCompareContext.lSrcReachable
    ; same rule for the helper buttons: exclusion pickers need the source, tree review a listing,
    ; results export a non-empty grid
    oUi.btnExclFiles.Enabled := lSourceIsFolder, oUi.btnExclDir.Enabled := lSourceIsFolder
    oUi.btnExclTree.Enabled := lHasListing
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
; not probed on every key.
fOnPathTyped(*) => SetTimer(fUpdateButtonStates, -300)

; Shows progress in the status bar, at most every 150 ms so it does not slow the work down.
;   psLabel - operation name (already translated); piCount - items processed so far;
;   psRelPath - relative path of the current item (shortened from the left when long).
fShowProgress(psLabel, piCount, psRelPath) {
    if (A_TickCount - oApp.iLastTick < 150)
        return
    oApp.iLastTick := A_TickCount
    fSetStatus(fsLoc("progressItems", psLabel, piCount, StrLen(psRelPath) > 140 ? "…" SubStr(psRelPath, -139) : psRelPath))
}

; Empties the grid and the result list, and forgets the comparison kept for size-filter changes.
fClearResults() {
    oApp.aResults := []
    oApp.aCompareCandidates := [], oApp.oCompareContext := ""
    oApp.oComparedKeys := Map(), oApp.oComparedKeys.CaseSense := false   ; relative paths already compared
    oApp.oResultByRel := Map(), oApp.oResultByRel.CaseSense := false     ; listed result of each relative path
    oUi.lv.Delete()
    fUpdateButtonStates()
}

; ----------------------------------------------------------------------------- 1. scan source
; "1. Scan source" button: scans the source folder with the current exclusions and options, keeps
; the listing in memory (oApp.aList/oApp.oMeta) and writes the temporary listing to %TEMP%.
fDoScan(*) {
    oMainWin.Opt("+OwnDialogs")   ; dialogs opened here are modal to the main window
    sSrcRoot := fsNormalizeRoot(oUi.edSrc.Value, &sErrorText)
    if (sSrcRoot = "") {
        return
    }
    fEnsureVolumeDefaults(sSrcRoot)
    lFollowDir := oUi.chkFollowDir.Value, lFollowFile := oUi.chkFollowFile.Value, lIncludeOnline := oUi.chkOnline.Value
    aErrors := []
    oApp.lCancel := false
    fSetBusy(true)
    iStartTick := A_TickCount
    try {
        aRuleLines := faRuleLines()
        aScanned := faScanTree(sSrcRoot, lFollowDir, lFollowFile, aErrors, fsLoc("scanning"), (oScanRules := foParseRules(aRuleLines)).aExclude, lIncludeOnline, oScanRules.aInclude)
    } catch as oCaught {
        MsgBox(fsLoc("errScan", oCaught.Message, oCaught.What, String(oCaught.Line), oCaught.Extra != "" ? "`n" oCaught.Extra : ""), fsLoc("appTitle"), "Iconx")
        return
    } finally {
        fSetBusy(false)
    }
    if (oApp.lCancel) {
        fSetStatus(fsLoc("scanCanceled"))
        return
    }
    oApp.aList := aScanned
    oApp.oMeta := Map("TimestampSync", 1, "root", sSrcRoot, "date", FormatTime(, "yyyy-MM-dd HH:mm:ss")
        , "computer", A_ComputerName, "followDirLinks", lFollowDir, "followFileLinks", lFollowFile
        , "rules", fsJoinArray(aRuleLines, "|"), "exclude", fsJoinArray(faExclusionPatterns(aRuleLines), "|")
        , "includeOnline", lIncludeOnline)
    fClearResults()
    fUpdateListingInfo()
    sTempMessage := ""
    try fSaveListing(sTempList, oApp.aList, oApp.oMeta)
    catch as oCaught
        sTempMessage := fsLoc("tempFailed", oCaught.Message)
    else
        sTempMessage := fsLoc("tempSaved", sTempList)
    fSaveSettings()
    fSetStatus(fsLoc("scanDone", aScanned.Length, fsFormatNumber((A_TickCount - iStartTick) / 1000, 1), oApp.iScanExcluded
        , oApp.iScanOnlineExcluded ? fsLoc("scanOnlineSkipped", oApp.iScanOnlineExcluded) : "") sTempMessage)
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
faScanTree(psRoot, plFollowDir, plFollowFile, paErrors, psLabel, paRules, plIncludeOnline := true, paIncludes := "") {
    aCollected := []
    oAncestors := Map()
    oApp.aScanRules := paRules, oApp.iScanExcluded := 0, oApp.lScanOnline := plIncludeOnline, oApp.iScanOnlineExcluded := 0
    oApp.aScanIncludes := IsObject(paIncludes) ? paIncludes : []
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
    oMeta["rules"] := fsJoinArray(aRuleLines, "|")                              ; typed lines, with -/! prefixes
    oMeta["exclude"] := fsJoinArray(faExclusionPatterns(aRuleLines), "|")       ; older versions (exclusions only)
    oMeta["includeOnline"] := oUi.chkOnline.Value
    iExcludedCount := oApp.iLastExcluded
    try {
        if lCompressed {
            ; the .tsv goes to %TEMP% under its final name (the name of the entry inside a zip)
            SplitPath(sPlainFile, &sPlainName)
            sTempDir := A_Temp "\TimestampSync_pack_" A_TickCount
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
    oMainWin.Opt("+OwnDialogs")   ; dialogs opened here are modal to the main window
    try {
        if ((sFormat := fsCompressedFormat(psPath)) != "") {   ; compressed listing: unpack to %TEMP% and read it
            sUnzippedFile := A_Temp "\TimestampSync_unpacked_" A_TickCount ".tsv"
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
        return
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
        return
    }
    oApp.aList := aEntries, oApp.oMeta := oMeta
    oUi.chkFollowDir.Value := Integer(oMeta.Get("followDirLinks", 0))
    oUi.chkFollowFile.Value := Integer(oMeta.Get("followFileLinks", 0))
    oUi.chkOnline.Value := Integer(oMeta.Get("includeOnline", 1))   ; older listings included everything
    ; brings back the rules used for the listing: "rules" holds the typed lines (1.18.0+); older
    ; listings only have "exclude" (exclusions without prefix), which come back as "-" lines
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
        oUi.edDst.Value := oMeta.Get("root", "")
        oUi.chkDirs.Value := Integer(oMeta.Get("undoDirs", 0))
        oUi.chkMod.Value := Integer(oMeta.Get("undoModified", 1))
        oUi.chkCre.Value := Integer(oMeta.Get("undoCreated", 0))
    }
    fClearResults()
    fUpdateListingInfo()
    fUpdateButtonStates()
    fSetStatus(fsLoc("listingLoaded", psPath, aEntries.Length, iInvalidCount ? fsLoc("invalidLines", iInvalidCount) : ""))
    if lUndo
        MsgBox(fsLoc("undoLoaded", oMeta.Get("date", "?"), aEntries.Length, oMeta.Get("root", "?")
            , fsLoc(oUi.chkDirs.Value ? "optYes" : "optNo"), fsLoc(oUi.chkMod.Value ? "optYes" : "optNo"), fsLoc(oUi.chkCre.Value ? "optYes" : "optNo")
            , faRuleLines().Length), fsLoc("appTitle"), "Iconi")
}

; ----------------------------------------------------------------------------- filters
; Returns the rules typed in the filter box (non-empty lines, comments removed), with their -/! prefixes.
; Rule syntax (case-insensitive, same as ChecksumSidecars/ArchiveRepacker): plain lines include, lines
; starting with - or ! exclude; a trailing \ or / makes a FOLDER rule, otherwise a FILE rule; no \ in the
; middle matches the NAME at any level (*.tmp, node_modules\); with \ it is a path relative to the root
; (\backup\, docs\*.bak); * = anything but \, ? = one character, ** = anything including \;
; lines starting with # or ; are comments.
faRuleLines() {
    aLines := []
    Loop Parse oUi.edExcl.Value, "`n", "`r" {
        sLine := Trim(A_LoopField)
        if (sLine != "" && !InStr("#;", SubStr(sLine, 1, 1)))
            aLines.Push(sLine)
    }
    return aLines
}

; Tells whether a rule line is an exclusion (starts with - or !).
;   psLine - trimmed rule line.
flIsExclusionLine(psLine) {
    return psLine != "" && InStr("-!", SubStr(psLine, 1, 1)) > 0
}

; Returns the pattern of a rule line without its -/! prefix.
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
; Plain lines include, lines starting with - or ! exclude.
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
;   psPattern - rule text without the -/! prefix, e.g. "*.tmp", "\backup\", "docs\*.bak".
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
;   psNewLine - rule line, e.g. "-\backup\" or "*.mkv".
flAddRuleLine(psNewLine) {
    lNewExclude := flIsExclusionLine(psNewLine), sNewPattern := fsRulePattern(psNewLine)
    aKept := []
    Loop Parse oUi.edExcl.Value, "`n", "`r" {
        sLine := Trim(A_LoopField)
        if (sLine = "")
            continue
        if (!InStr("#;", SubStr(sLine, 1, 1)) && fsRulePattern(sLine) = sNewPattern) {
            if (flIsExclusionLine(sLine) = lNewExclude)
                return false   ; already there (- and ! are the same)
            continue   ; opposite rule: removed
        }
        aKept.Push(sLine)
    }
    aKept.Push(psNewLine)
    oUi.edExcl.Value := fsJoinArray(aKept, "`r`n")
    return true
}

; Same as flAddRuleLine, for callers that do not need the result (listing load).
;   psNewLine - rule line.
fAddRuleLine(psNewLine) {
    flAddRuleLine(psNewLine)
}

; Adds an exclusion ("-" + pattern) to the filter box (see flAddRuleLine). Returns true when the box changed.
;   psPattern - pattern without prefix, e.g. "\backup\".
flAddExclusionLine(psPattern) {
    return flAddRuleLine("-" psPattern)
}

; Same as flAddExclusionLine, for callers that do not need the result.
;   psPattern - pattern without prefix.
fAddExclusionLine(psPattern) {
    flAddExclusionLine(psPattern)
}

; Validates the source folder for the exclusion pickers (picked items must be inside it).
; Returns the normalized root, or "" when it is invalid (the picker buttons are disabled in that case).
fsExclusionRoot() {
    sRoot := fsNormalizeRoot(oUi.edSrc.Value, &sErrorText)
    return sRoot
}

; Returns a path relative to a root, or "" when the path is outside it (or is the root itself).
;   psRoot - normalized root (no trailing backslash); psPath - full path.
fsRelativeTo(psRoot, psPath) {
    psPath := RTrim(psPath, "\")
    return SubStr(psPath, 1, StrLen(psRoot) + 1) = psRoot "\" ? SubStr(psPath, StrLen(psRoot) + 2) : ""
}

; "+ Files..." button: picks files inside the source and adds them as root-anchored exclusions.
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

; "+ Folder..." button: picks a folder inside the source and adds it as a root-anchored exclusion.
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
    fSetStatus(fsLoc("dirAdded", "-\" sRelPath "\"))
}

; "Syntax..." button: shows the exclusion rule syntax.
fExclHelp(*) {
    oMainWin.Opt("+OwnDialogs")   ; dialogs opened here are modal to the main window
    MsgBox(fsLoc("helpText"), fsLoc("appTitle") fsLoc("helpTitle"), "Iconi")
}

; "Review as tree..." button: opens a window with the listing as a tree (folders load when
; expanded) with check boxes; unchecked items become root-anchored exclusions (-\path or -\folder\) in the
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
    iToleranceMs := oUi.edTol.Value = "" ? 0 : Integer(oUi.edTol.Value)
    return {lFollowDir: oUi.chkFollowDir.Value
        , lFollowFile: Integer(oApp.oMeta.Get("followFileLinks", 0))  ; same rule the listing was made with
        , lDirs: oUi.chkDirs.Value, lExtras: oUi.chkExtras.Value, lMissing: oUi.chkMissing.Value
        , lCompareModified: oUi.chkMod.Value, lCompareCreated: oUi.chkCre.Value, iTolerance: iToleranceMs * 10000 + (oUi.chkFat.Value ? 20000000 : 0)   ; FAT: +2 s
        , lSubSecond: oUi.chkSubSecond.Value   ; false: compare/show whole seconds only
        , lIncludeOnline: oUi.chkOnline.Value
        , lCheckContent: oUi.chkContent.Value, sAlgorithm: StrReplace(oUi.ddlHash.Text, "-")}   ; "SHA256" / "SHA512" (CNG algorithm ids)
}

; Creates a comparison result record and returns it.
;   poSrcEntry - listing entry ("" for destination-only items); poDstEntry - entry read from the destination
;   ("" when missing); piDstError - Win32 error code reading the destination (0 = none);
;   paNotes - array of notes, each [key, params...] (see fsNoteText).
foNewResult(poSrcEntry, poDstEntry, piDstError, paNotes) => ({oSrc: poSrcEntry, oDst: poDstEntry, iDstErr: piDstError, aNotes: paNotes
    , oContent: "", sApplyState: "", sApplyError: "", lCheck: false})

; "2. Compare with destination" button: compares the listing entries within the size filter with the
; destination, fills the grid live, checks content in a second phase (when enabled) and lists
; destination-only items (when enabled). The candidates and what was compared are kept, so a later change
; of the size filter only has to compare the files it brings in (fRefreshSizeFilter).
fDoCompare(*) {
    oMainWin.Opt("+OwnDialogs")   ; dialogs opened here are modal to the main window
    if !oApp.aList.Length {
        return
    }
    sDstRoot := fsNormalizeRoot(oUi.edDst.Value, &sErrorText)
    if (sDstRoot = "") {
        return
    }
    oFilter := foReadSizeFilter()   ; the button is disabled while the filter is invalid
    if !oFilter.lOk {
        fSetStatus(oFilter.sError)
        return
    }
    sSrcRoot := oApp.oMeta.Get("root", "")
    ; an undo listing is compared with its own folder: no question then
    if (sDstRoot = sSrcRoot && oApp.oMeta.Get("undo", "") != "1"
        && MsgBox(fsLoc("sameAsSource"), fsLoc("appTitle"), "YesNo Icon?") != "Yes")
        return
    oOpts := foGetOptions()
    fClearResults()
    oApp.iMinBytes := oFilter.iMinBytes, oApp.iMaxBytes := oFilter.iMaxBytes
    oApp.sDstRoot := sDstRoot, oApp.oOpts := oOpts, oApp.lCancel := false
    fSaveSettings()
    sDstLong := fsLongPath(sDstRoot)
    aResults := oApp.aResults          ; the grid is filled live and can be used right away
    aErrors := []
    oUi.lv.Opt("+NoSort")            ; no re-sorting during the analysis (row indexes)
    iStartTick := A_TickCount, oApp.iLastTick := 0
    oRules := foParseRules(faRuleLines())
    aFiltered := faFilterList(oApp.aList, oRules, oOpts.lIncludeOnline)   ; rules edited after the scan apply too
    iExcludedCount := oApp.iLastExcluded
    ; every entry that could be compared is kept; the size filter decides which ones are compared now
    aCandidates := [], aToCompare := [], iSizeSkipped := 0
    for oSrcEntry in aFiltered {
        if (!oOpts.lDirs && flIsDirType(oSrcEntry.sKind))
            continue
        aCandidates.Push(oSrcEntry)
        if flInSizeRange(oSrcEntry)
            aToCompare.Push(oSrcEntry)
        else
            iSizeSkipped++
    }
    lSrcReachable := sSrcRoot != "" && DllCall("GetFileAttributesW", "Str", fsApiPath(sSrcRoot), "UInt") != 0xFFFFFFFF
    oContext := {sSrcRoot: sSrcRoot, sDstRoot: sDstRoot, sDstLong: sDstLong, lSrcReachable: lSrcReachable, iHiddenMissing: 0}
    oApp.aCompareCandidates := aCandidates, oApp.oCompareContext := oContext
    oBatch := {iCheckedCount: 0, iContentCount: 0}
    fSetBusy(true)
    try {
        oBatch := foCompareBatch(aToCompare, oContext, oOpts)
        if (oOpts.lExtras && !oApp.lCancel) {
            oListedKeys := Map()
            oListedKeys.CaseSense := false
            for oSrcEntry in oApp.aList
                oListedKeys[oSrcEntry.sRel] := true
            aDstRules := oRules.aExclude.Clone()
            if flIsVolumeRoot(sDstRoot)   ; volume root as destination: skip system folders
                for sVolumePattern in aVolumeExcludes
                    aDstRules.Push(foMakeRule(sVolumePattern))
            aDstScanned := faScanTree(sDstRoot, oOpts.lFollowDir, oOpts.lFollowFile, aErrors, fsLoc("scanningExtras"), aDstRules, oOpts.lIncludeOnline, oRules.aInclude)
            if oRules.aInclude.Length   ; includes apply to destination extras too (exclusions already did)
                aDstScanned := faFilterList(aDstScanned, {aInclude: oRules.aInclude, aExclude: []}, true)
            for oDstEntry in aDstScanned {
                if (oListedKeys.Has(oDstEntry.sRel) || (!oOpts.lDirs && flIsDirType(oDstEntry.sKind)))
                    continue
                oResult := foNewResult("", oDstEntry, 0, faPathNotes("", sDstRoot, oDstEntry.sRel))
                fEvaluate(oResult, oOpts)
                fAddResult(aResults, oResult)   ; kept even outside the size filter (shown if the filter changes)
            }
        }
    } finally {
        oUi.lv.Opt("-NoSort")
        fApplyColumnLayout()
        fSetBusy(false)
    }
    oCategoryCounts := Map(), iWholeHourCount := 0, iHardlinkCount := 0, iShownCount := 0
    for oResult in aResults {
        if !flResultInSizeRange(oResult)   ; destination-only items outside the filter are not shown
            continue
        iShownCount++
        oCategoryCounts[oResult.sCat] := oCategoryCounts.Get(oResult.sCat, 0) + 1
        if (oResult.HasOwnProp("lWholeHours") && oResult.lWholeHours)
            iWholeHourCount++
        if (oResult.oDst && oResult.oDst.HasOwnProp("iLinks") && oResult.oDst.iLinks > 1)
            iHardlinkCount++
    }
    fSetStatus(fsLoc("compareDone", oApp.lCancel ? fsLoc("canceledTag") : "", iShownCount, oBatch.iCheckedCount, iExcludedCount
        , oCategoryCounts.Get("dates", 0), oCategoryCounts.Get("content", 0), oCategoryCounts.Get("size", 0), oCategoryCounts.Get("type", 0)
        , oOpts.lMissing ? oCategoryCounts.Get("missing", 0) : fsLoc("notListed", oContext.iHiddenMissing)
        , oCategoryCounts.Get("extra", 0), oCategoryCounts.Get("error", 0)
        , oBatch.iContentCount ? fsLoc("contentChecked", oBatch.iContentCount, lSrcReachable ? "" : fsLoc("sourceUnreachableTag")) : ""
        , fsFormatNumber((A_TickCount - iStartTick) / 1000, 1))
        . (iWholeHourCount ? fsLoc("compareWholeHours", iWholeHourCount) : "")
        . (iHardlinkCount ? fsLoc("compareHardlinks", iHardlinkCount) : "")
        . (flSizeFilterActive() ? fsLoc("compareSizeFilter", fsSizeRangeText(), iSizeSkipped) : ""))
    fShowErrors(aErrors, fsLoc("errsDest"))
}

; Compares listing entries with the destination: each one is queried, evaluated and (unless equal, or
; missing while missing items are not listed) added to oApp.aResults and to the grid; then, when the content
; check is on, the files whose only difference is the dates have their content checked, smallest first (the
; grid keeps the listing order). Every entry processed is recorded in oApp.oComparedKeys. Stops on Cancel.
; With poOpts.lDeferContent (size filter changed after a comparison) content is never checked: those files
; get a "content not checked" note and are counted in iContentPending.
; Returns {iCheckedCount, iContentCount, iContentPending}.
;   paEntries - listing entries to compare (already filtered by rules, folders option and size filter);
;   poContext - oApp.oCompareContext {sSrcRoot, sDstRoot, sDstLong, lSrcReachable, iHiddenMissing (updated)};
;   poOpts    - foGetOptions output used by the comparison.
foCompareBatch(paEntries, poContext, poOpts) {
    aResults := oApp.aResults, aPendingContent := [], iCheckedCount := 0, iContentCount := 0, iContentPending := 0
    lDeferContent := poOpts.HasOwnProp("lDeferContent") && poOpts.lDeferContent
    sSrcRoot := poContext.sSrcRoot, sDstRoot := poContext.sDstRoot, sDstLong := poContext.sDstLong
    for oSrcEntry in paEntries {
        if (oApp.lCancel)
            break
        iCheckedCount++
        oApp.oComparedKeys[oSrcEntry.sRel] := true
        oQuery := foQueryEntry(sDstLong "\" oSrcEntry.sRel, poOpts.lFollowFile)
        oResult := foNewResult(oSrcEntry, oQuery.lExists ? oQuery : "", oQuery.iErr, faPathNotes(sSrcRoot, sDstRoot, oSrcEntry.sRel))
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
        if (oResult.lDatesDiffer && oResult.oDst.sKind = "F") {
            oFileInfo := foReadFileInfo(sDstLong "\" oSrcEntry.sRel)
            oResult.oDst.iLinks := oFileInfo.iLinks
            if (oFileInfo.iLinks > 1) {
                oResult.oDst.tCreatedFiletime := oFileInfo.tCreatedFiletime
                oResult.oDst.tModifiedFiletime := oFileInfo.tModifiedFiletime
                fEvaluate(oResult, poOpts)   ; real dates + hardlink note
            }
        }
        oResult.lCheck := (oResult.sCat = "dates")
        ; different dates on same-size files: content is checked in the 2nd phase
        if (poOpts.lCheckContent && oResult.sCat = "dates" && oSrcEntry.sKind = "F" && oResult.oDst.sKind = "F") {
            if (lDeferContent) {   ; only "2. Compare with destination" checks content
                oResult.aNotes.Push(["noteContentPending"]), oResult.lContentPending := true
                fEvaluate(oResult, poOpts)
                iContentPending++
            } else
                aPendingContent.Push(oResult)
        }
        if (oResult.sCat = "missing" && !poOpts.lMissing)
            poContext.iHiddenMissing++   ; counted, but not listed
        else if (oResult.sCat != "ok")
            fAddResult(aResults, oResult)
        fShowProgress(fsLoc("comparing", aResults.Length), iCheckedCount, oSrcEntry.sRel)
    }
    ; 2nd phase: content check from the smallest file to the largest, with "file X of Y" progress
    aPendingContent := faSortResultsBySize(aPendingContent)
    iTotalBytes := 0
    for oResult in aPendingContent
        iTotalBytes += oResult.oSrc.iSize
    for iPosition, oResult in aPendingContent {
        if (oApp.lCancel)
            break
        oApp.oContentProgress := {iPosition: iPosition, iTotal: aPendingContent.Length, iTotalBytes: iTotalBytes}
        fContentProgress(oResult.oSrc.sRel, 0, true)
        if oResult.HasOwnProp("iRow")
            oUi.lv.Modify(oResult.iRow, "-Check", fsLoc("stChecking"))
        oResult.oContent := foCheckContent(oResult.oSrc, oResult.oDst, sSrcRoot, poContext.lSrcReachable, sDstLong, poOpts)
        iContentCount++
        fEvaluate(oResult, poOpts)   ; stays listed: "dates" or "content"
        oResult.lCheck := (oResult.sCat = "dates")
        fUpdateResultRow(oResult)
    }
    oApp.oContentProgress := ""
    return {iCheckedCount: iCheckedCount, iContentCount: iContentCount, iContentPending: iContentPending}
}

; Returns a copy of an array of results sorted by source size, smallest first (stable merge sort: equal
; sizes keep their listing order). Used to order the content check.
;   paResults - results with an oSrc entry (files).
faSortResultsBySize(paResults) {
    if (paResults.Length < 2)
        return paResults.Clone()
    iMiddle := paResults.Length // 2
    aLeft := [], aRight := []
    for iPosition, oResult in paResults {
        if (iPosition <= iMiddle)
            aLeft.Push(oResult)
        else
            aRight.Push(oResult)
    }
    aLeft := faSortResultsBySize(aLeft), aRight := faSortResultsBySize(aRight)
    aMerged := [], iLeft := 1, iRight := 1
    while (iLeft <= aLeft.Length && iRight <= aRight.Length) {
        if (aRight[iRight].oSrc.iSize < aLeft[iLeft].oSrc.iSize)
            aMerged.Push(aRight[iRight++])
        else
            aMerged.Push(aLeft[iLeft++])
    }
    while (iLeft <= aLeft.Length)
        aMerged.Push(aLeft[iLeft++])
    while (iRight <= aRight.Length)
        aMerged.Push(aRight[iRight++])
    return aMerged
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
; or past the smallest/largest multiple. The filter is then applied (fOnSizeFilterChanged).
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
    fOnSizeFilterChanged()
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
    fOnSizeFilterChanged()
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

; Size fields changed (500 ms after the last key, a "▲"/"▼" button or the "Size units" selector): stores the
; new filter and, when there is a comparison, updates the grid (fRefreshSizeFilter). An invalid field is
; reported in the status bar and keeps the filter in force unchanged.
fOnSizeFilterChanged(*) {
    if (oApp.lBusy)
        return
    fUpdateButtonStates()   ; Compare needs a valid filter
    oFilter := foReadSizeFilter()
    if !oFilter.lOk {
        fSetStatus(oFilter.sError)
        return
    }
    if (oFilter.iMinBytes = oApp.iMinBytes && oFilter.iMaxBytes = oApp.iMaxBytes)
        return
    oApp.iMinBytes := oFilter.iMinBytes, oApp.iMaxBytes := oFilter.iMaxBytes
    if !oApp.oCompareContext {
        fSetStatus(fsLoc("sbSizeFilterSet", fsSizeRangeText()))
        return
    }
    fRefreshSizeFilter()
}

; Applies a new size filter to the last comparison without scanning again: keeps the check state of the
; rows shown, compares only the candidates that entered the range and were never compared (same options as
; the comparison, but NEVER the content check: those files get a "content not checked" note and the status
; bar asks for "2. Compare with destination"), then refills the grid with the results within the range.
fRefreshSizeFilter() {
    fSnapshotChecks()
    aNewEntries := []
    for oSrcEntry in oApp.aCompareCandidates
        if (flInSizeRange(oSrcEntry) && !oApp.oComparedKeys.Has(oSrcEntry.sRel))
            aNewEntries.Push(oSrcEntry)
    oBatch := {iCheckedCount: 0, iContentCount: 0, iContentPending: 0}
    oBatchOpts := oApp.oOpts.Clone(), oBatchOpts.lDeferContent := true
    oApp.lCancel := false, oApp.iLastTick := 0
    oUi.lv.Opt("+NoSort")   ; new rows are appended live; row indexes must not move
    fSetBusy(true)
    try {
        if aNewEntries.Length
            oBatch := foCompareBatch(aNewEntries, oApp.oCompareContext, oBatchOpts)
        iShownCount := fRebuildGrid()
    } finally {
        oUi.lv.Opt("-NoSort")
        fSetBusy(false)
    }
    iPendingShown := 0   ; rows shown whose content was left for the next "2. Compare with destination"
    for oResult in oApp.aResults
        if (oResult.HasOwnProp("lContentPending") && oResult.HasOwnProp("iRow") && oResult.sCat = "dates")
            iPendingShown++
    fSetStatus(fsLoc("sbSizeFilter", oApp.lCancel ? fsLoc("canceledTag") : "", fsSizeRangeText(), iShownCount
        , oApp.aResults.Length - iShownCount, oBatch.iCheckedCount ? fsLoc("sbSizeFilterNew", oBatch.iCheckedCount) : "")
        . (iPendingShown ? fsLoc("sbSizeFilterContent", iPendingShown) : ""))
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

; Refills the grid with the results that pass the size filter, in the listing order (destination-only
; items last), re-evaluated with the current options and with their stored check state. Returns the
; number of rows shown.
fRebuildGrid() {
    oApp.lBulkCheck := true
    oUi.lv.Opt("-Redraw")
    oUi.lv.Delete()
    for oSrcEntry in oApp.aCompareCandidates
        if (oResult := oApp.oResultByRel.Get(oSrcEntry.sRel, ""))
            fShowResultIfInRange(oResult, true)
    for oResult in oApp.aResults
        if !oResult.oSrc
            fShowResultIfInRange(oResult, true)
    oUi.lv.Opt("+Redraw")
    oApp.lBulkCheck := false
    fApplyColumnLayout()
    return oUi.lv.GetCount()
}

; Adds a grid row for a result when it passes the size filter; otherwise forgets its row number.
;   poResult   - evaluated record; plEvaluate - true to re-evaluate it first (options or language may have
;                changed while it was hidden); a result that became equal is left unchecked.
fShowResultIfInRange(poResult, plEvaluate := false) {
    if !flResultInSizeRange(poResult) {
        if poResult.HasOwnProp("iRow")
            poResult.DeleteProp("iRow")
        return
    }
    if (plEvaluate) {
        fEvaluate(poResult, oApp.oOpts)
        if (poResult.sCat = "ok")
            poResult.lCheck := false
    }
    poResult.iRow := oUi.lv.Add(poResult.lCheck ? "Check" : "", faRowFields(poResult)*)
}

; Returns the number of whole hours (signed, 1 to 14) when a time difference is a whole number of hours
; within 2 seconds (FAT stores times in 2-second steps), otherwise 0. Differences like these usually
; come from a time stored in the wrong time zone or with/without daylight saving.
;   piDelta100ns - time difference in 100 ns units (destination - source).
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

; Classifies a result (ok, dates, content, size, type, missing, extra, error) and builds its status
; and notes texts in the current language; it can run again later (after apply, on language/format
; change).
;   poResult - record from foNewResult; poOpts - foGetOptions output.
fEvaluate(poResult, poOpts) {
    oSrcEntry := poResult.oSrc, oDstEntry := poResult.oDst
    poResult.lWholeHours := false, poResult.lDatesDiffer := false
    poResult.xSortDelta := ""   ; first date difference cited in the notes (100 ns units), "" = none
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
        iDeltaModified := fiTimeDelta(oSrcEntry.tModifiedFiletime, oDstEntry.tModifiedFiletime, poOpts.lSubSecond)
        iDeltaCreated := fiTimeDelta(oSrcEntry.tCreatedFiletime, oDstEntry.tCreatedFiletime, poOpts.lSubSecond)
        lModifiedDiffers := poOpts.lCompareModified && Abs(iDeltaModified) > poOpts.iTolerance
        lCreatedDiffers := poOpts.lCompareCreated && Abs(iDeltaCreated) > poOpts.iTolerance
        if (lTypeDiffers)
            aParts.Push(fsLoc("stType"))
        if (lSizeDiffers)   ; exact sizes: small differences can vanish in the multiples
            aParts.Push(fsLoc("stSize")), aNotes.Push(fsSizeNote(oSrcEntry.iSize, oDstEntry.iSize))
        ; whole-hour offsets (1 to 14 h) usually mean a time stored with the wrong time zone/DST
        iModifiedHours := lModifiedDiffers ? fiWholeHourOffset(iDeltaModified) : 0
        iCreatedHours := lCreatedDiffers ? fiWholeHourOffset(iDeltaCreated) : 0
        if (lModifiedDiffers)
            aParts.Push(fsLoc("stMod") (iModifiedHours ? fsLoc("stHours", fsSignedHours(iModifiedHours)) : ""))
            , aNotes.Push(fsLoc("deltaMod", fsFormatDelta(iDeltaModified, poOpts.lSubSecond)))
        if (lCreatedDiffers)
            aParts.Push(fsLoc("stCre") (iCreatedHours ? fsLoc("stHours", fsSignedHours(iCreatedHours)) : ""))
            , aNotes.Push(fsLoc("deltaCre", fsFormatDelta(iDeltaCreated, poOpts.lSubSecond)))
        poResult.lWholeHours := (iModifiedHours || iCreatedHours) ? true : false
        if (poResult.lWholeHours)
            aNotes.Push(fsLoc("noteTimeZone"))
        poResult.lDatesDiffer := (lModifiedDiffers || lCreatedDiffers) ? true : false
        poResult.xSortDelta := lModifiedDiffers ? iDeltaModified : lCreatedDiffers ? iDeltaCreated : ""
        ; hardlinks share one set of dates: applying through one name changes all of them
        if (oDstEntry.HasOwnProp("iLinks") && oDstEntry.iLinks > 1)
            aNotes.Push(fsLoc("noteHardlinks", oDstEntry.iLinks))
        poResult.sCat := lTypeDiffers ? "type" : lSizeDiffers ? "size" : (lModifiedDiffers || lCreatedDiffers) ? "dates" : "ok"
        if (poResult.oContent) {
            aNotes.Push(fsNoteText(poResult.oContent.aNote))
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
        oApp.oResultByRel[poResult.oSrc.sRel] := poResult
    fShowResultIfInRange(poResult)
}

; Rewrites the grid row of a result that is already shown (used during the analysis).
;   poResult - record with an "iRow" property (set by fAddResult).
fUpdateResultRow(poResult) {
    if poResult.HasOwnProp("iRow")
        oUi.lv.Modify(poResult.iRow, poResult.lCheck ? "Check" : "-Check", faRowFields(poResult)*)
}

; Returns the column values of a grid row for a result: the 10 visible columns, then the hidden
; result index, the exact size in bytes (-1 = not applicable) and an empty notes sort key.
;   poResult - evaluated record.
faRowFields(poResult) {
    oSrcEntry := poResult.oSrc, oDstEntry := poResult.oDst
    sRelPath := oSrcEntry ? oSrcEntry.sRel : oDstEntry.sRel
    if (oSrcEntry && oDstEntry && fsCompareClass(oSrcEntry.sKind) != fsCompareClass(oDstEntry.sKind))
        sKindText := fsKindName(oSrcEntry.sKind) " → " fsKindName(oDstEntry.sKind)
    else
        sKindText := fsKindName(oSrcEntry ? oSrcEntry.sKind : oDstEntry.sKind)
    lFraction := flShowFraction()
    oSizeEntry := oSrcEntry ? oSrcEntry : oDstEntry   ; items only in the destination show its size
    return [poResult.sStatus, sRelPath, sKindText, fsSizeText(oSizeEntry)
        , oSrcEntry ? fsFileTimeToText(oSrcEntry.tModifiedFiletime, lFraction) : "", oDstEntry ? fsFileTimeToText(oDstEntry.tModifiedFiletime, lFraction) : ""
        , oSrcEntry ? fsFileTimeToText(oSrcEntry.tCreatedFiletime, lFraction) : "", oDstEntry ? fsFileTimeToText(oDstEntry.tCreatedFiletime, lFraction) : ""
        , poResult.sObs, poResult.iIndex, fiSizeBytes(oSizeEntry), ""]
}

; Grid custom draw (NM_CUSTOMDRAW): paints every other row with a background slightly darker than the
; system window color, making long lists easier to read. Rows are striped by their position on screen,
; so sorting keeps the alternation; selected rows keep the normal system highlight.
;   poListView - the grid; piParam - pointer to an NMLVCUSTOMDRAW structure.
; Returns the custom-draw flags expected by the ListView for each drawing stage.
fOnGridCustomDraw(poListView, piParam) {
    static iStripeColor := fiStripeColor()
    iDrawStage := NumGet(piParam, 24, "UInt")              ; NMCUSTOMDRAW.dwDrawStage (after the 24-byte NMHDR)
    if (iDrawStage = 0x1)                                   ; CDDS_PREPAINT: ask for one notification per row
        return 0x20                                         ; CDRF_NOTIFYITEMDRAW
    if (iDrawStage = 0x10001) {                             ; CDDS_ITEMPREPAINT
        iRow := NumGet(piParam, 56, "UPtr")                 ; NMCUSTOMDRAW.dwItemSpec = row index (0-based, on screen)
        lSelected := SendMessage(0x102C, iRow, 0x2, poListView)   ; LVM_GETITEMSTATE, LVIS_SELECTED
        if (Mod(iRow, 2) = 1 && !lSelected)
            NumPut("UInt", iStripeColor, piParam, 84)       ; NMLVCUSTOMDRAW.clrTextBk
        return 0x2                                          ; CDRF_NEWFONT: use the changed colors
    }
    return 0                                                ; CDRF_DODEFAULT
}

; Returns the stripe color: the system window background (COLOR_WINDOW) about 5% darker, as a COLORREF
; (0x00BBGGRR), so it follows the Windows color scheme instead of a fixed color.
fiStripeColor() {
    iWindowColor := DllCall("GetSysColor", "Int", 5, "UInt")   ; COLOR_WINDOW
    iRed := iWindowColor & 0xFF, iGreen := (iWindowColor >> 8) & 0xFF, iBlue := (iWindowColor >> 16) & 0xFF
    return Round(iRed * 0.95) | (Round(iGreen * 0.95) << 8) | (Round(iBlue * 0.95) << 16)
}

; Grid "ColClick" event, toggling ascending/descending (first click: ascending); other columns use the
; grid's built-in sorting.
;   * Size column: sorts by the exact bytes kept in a hidden "Float" column (64-bit safe).
;   * Notes column: sorts by the first date difference the notes mention (modified, else created), signed
;     and numeric, so negative differences come first when ascending. Rows without a date difference get
;     a key beyond any real one for the chosen direction, so they always stay at the end.
;   poListView - the grid; piColumnNumber - clicked column (1-based).
fOnGridColumnClick(poListView, piColumnNumber) {
    static oDescendingByColumn := Map()
    if (oApp.lBusy || (piColumnNumber != iSizeColumn && piColumnNumber != iNotesColumn))
        return
    lDescending := !oDescendingByColumn.Get(piColumnNumber, true)
    oDescendingByColumn[piColumnNumber] := lDescending
    if (piColumnNumber = iSizeColumn) {
        poListView.ModifyCol(iBytesColumn, lDescending ? "SortDesc" : "Sort")
        return
    }
    sNoDeltaKey := lDescending ? "-99999999999999999999" : "99999999999999999999"   ; beyond any 100 ns delta
    poListView.Opt("-Redraw")
    Loop poListView.GetCount() {
        oResult := oApp.aResults[Integer(poListView.GetText(A_Index, iColumnIndex))]
        xDelta := oResult.HasOwnProp("xSortDelta") ? oResult.xSortDelta : ""
        poListView.Modify(A_Index, "Col" iDeltaSortColumn, xDelta = "" ? sNoDeltaKey : xDelta)
    }
    poListView.ModifyCol(iDeltaSortColumn, lDescending ? "SortDesc" : "Sort")
    poListView.Opt("+Redraw")
}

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

; "Check dates ≠ only" button: checks only the rows whose only difference is the dates.
fMarkDates(*) {
    oApp.lBulkCheck := true
    oUi.lv.Opt("-Redraw")
    Loop oUi.lv.GetCount()
        oUi.lv.Modify(A_Index, oApp.aResults[Integer(oUi.lv.GetText(A_Index, iColumnIndex))].sCat = "dates" ? "Check" : "-Check")
    oUi.lv.Opt("+Redraw")
    oApp.lBulkCheck := false
}

; ----------------------------------------------------------------------------- content check
; Content check for one file: returns {lDiffers, aNote} without reading anything when the source is
; unreachable or either side is online-only (avoids downloads); otherwise calls foContentCompare.
;   poSrcEntry/poDstEntry - listing/destination entries; psSrcRoot - source root; plSrcReachable - true when
;   the source root exists; psDstLong - destination root in long form; poOpts - foGetOptions output.
foCheckContent(poSrcEntry, poDstEntry, psSrcRoot, plSrcReachable, psDstLong, poOpts) {
    if !plSrcReachable
        return {lDiffers: false, aNote: ["ctSrcUnreachable"]}
    if (flIsOnlineOnly(poSrcEntry.iAttr) || flIsOnlineOnly(poDstEntry.iAttr))
        return {lDiffers: false, aNote: ["ctOnline"]}
    return foContentCompare(fsLongPath(psSrcRoot) "\" poSrcEntry.sRel, psDstLong "\" poSrcEntry.sRel, poOpts.sAlgorithm, poSrcEntry.sRel)
}

; Compares the content of two same-size files, cheapest checks first: first 512 bytes, last 512 bytes,
; middle 512 bytes and, only when all are equal and the file is over 1,536 bytes (not fully covered by
; the three blocks), a full hash. Returns {lDiffers, aNote} where aNote is [key, params...].
;   psSrcPath/psDstPath - full long paths; psAlgorithm - "SHA256" or "SHA512"; psRelPath - shown in progress.
foContentCompare(psSrcPath, psDstPath, psAlgorithm, psRelPath) {
    hSrcHandle := fhOpenForRead(psSrcPath)
    if (hSrcHandle = -1)
        return {lDiffers: false, aNote: ["ctOpenSrc", OSError(A_LastError).Message]}
    hDstHandle := fhOpenForRead(psDstPath)
    if (hDstHandle = -1) {
        iLastError := A_LastError
        DllCall("CloseHandle", "Ptr", hSrcHandle)
        return {lDiffers: false, aNote: ["ctOpenDst", OSError(iLastError).Message]}
    }
    try {
        iSrcSize := 0, iDstSize := 0
        DllCall("GetFileSizeEx", "Ptr", hSrcHandle, "Int64*", &iSrcSize), DllCall("GetFileSizeEx", "Ptr", hDstHandle, "Int64*", &iDstSize)
        if (iSrcSize != iDstSize)
            return {lDiffers: true, aNote: ["ctSizeNow"]}
        if (iSrcSize = 0)
            return {lDiffers: false, aNote: ["ctEmpty"]}
        iSampleSize := Min(512, iSrcSize)
        oSrcSample := Buffer(512), oDstSample := Buffer(512)
        if (!flReadAt(hSrcHandle, 0, oSrcSample, iSampleSize) || !flReadAt(hDstHandle, 0, oDstSample, iSampleSize))
            return {lDiffers: false, aNote: ["ctReadFail"]}
        if !flMemoryEqual(oSrcSample, oDstSample, iSampleSize)
            return {lDiffers: true, aNote: ["ctHead"]}
        if (iSrcSize > 512) {
            iTailOffset := iSrcSize - iSampleSize
            if (!flReadAt(hSrcHandle, iTailOffset, oSrcSample, iSampleSize) || !flReadAt(hDstHandle, iTailOffset, oDstSample, iSampleSize))
                return {lDiffers: false, aNote: ["ctReadFail"]}
            if !flMemoryEqual(oSrcSample, oDstSample, iSampleSize)
                return {lDiffers: true, aNote: ["ctTail"]}
        }
        if (iSrcSize <= 1024)   ; start + end already covered the whole file
            return {lDiffers: false, aNote: ["ctBytes"]}
        ; middle block, centered in the file: one more cheap read before hashing the whole file
        iMiddleOffset := iSrcSize // 2 - 256
        if (!flReadAt(hSrcHandle, iMiddleOffset, oSrcSample, 512) || !flReadAt(hDstHandle, iMiddleOffset, oDstSample, 512))
            return {lDiffers: false, aNote: ["ctReadFail"]}
        if !flMemoryEqual(oSrcSample, oDstSample, 512)
            return {lDiffers: true, aNote: ["ctMiddle"]}
        if (iSrcSize <= 1536)   ; start + middle + end already covered the whole file
            return {lDiffers: false, aNote: ["ctBytes"]}
        sAlgorithmName := RegExReplace(psAlgorithm, "^SHA", "SHA-")
        sSrcHash := fsHashHandle(hSrcHandle, psAlgorithm, psRelPath fsLoc("hashSrcTag"), iSrcSize)
        sDstHash := sSrcHash = "" ? "" : fsHashHandle(hDstHandle, psAlgorithm, psRelPath fsLoc("hashDstTag"), iDstSize)
        if (sSrcHash = "" || sDstHash = "")
            return {lDiffers: false, aNote: [oApp.lCancel ? "ctCanceled" : "ctHashFail"]}
        return sSrcHash = sDstHash ? {lDiffers: false, aNote: ["ctEqualHash", sAlgorithmName]}
                                 : {lDiffers: true, aNote: ["ctDiffHash", sAlgorithmName]}
    } finally {
        DllCall("CloseHandle", "Ptr", hSrcHandle), DllCall("CloseHandle", "Ptr", hDstHandle)
    }
}

; Shows content-check progress in the status bar (file X of Y, total size, hash % of the current file).
;   psLabel - current file text; pfFilePercent - hash progress 0-100 (0 = not hashing);
;   plForce - true to update even within the 150 ms throttle.
fContentProgress(psLabel, pfFilePercent, plForce := false) {
    if (!plForce && A_TickCount - oApp.iLastTick < 150)
        return
    oApp.iLastTick := A_TickCount
    oProgress := oApp.oContentProgress
    sHeader := oProgress ? fsLoc("progContent", oProgress.iPosition, oProgress.iTotal, fsFormatNumber((oProgress.iPosition - 1) * 100 / oProgress.iTotal), fsFormatBytes(oProgress.iTotalBytes))
                       : fsLoc("progContentShort")
    fSetStatus(sHeader " — " (StrLen(psLabel) > 90 ? "…" SubStr(psLabel, -89) : psLabel) (pfFilePercent ? fsLoc("progHash", fsFormatNumber(pfFilePercent)) : ""))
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

; Hashes a whole file through CNG/BCrypt with progress and cancel support; returns the hex digest
; or "" on error/cancel.
;   phFileHandle - handle from fhOpenForRead; psAlgorithm - "SHA256" or "SHA512"; psLabel - progress text;
;   piTotalBytes - file size (for the percentage).
fsHashHandle(phFileHandle, psAlgorithm, psLabel, piTotalBytes) {
    static oProviders := Map(), oChunk := Buffer(1024 * 1024)
    if !oProviders.Has(psAlgorithm) {
        hProviderHandle := 0
        if DllCall("bcrypt\BCryptOpenAlgorithmProvider", "Ptr*", &hProviderHandle, "Str", psAlgorithm, "Ptr", 0, "UInt", 0, "UInt")
            return ""
        oProviders[psAlgorithm] := hProviderHandle
    }
    hHashObject := 0
    if DllCall("bcrypt\BCryptCreateHash", "Ptr", oProviders[psAlgorithm], "Ptr*", &hHashObject, "Ptr", 0, "UInt", 0, "Ptr", 0, "UInt", 0, "UInt", 0, "UInt")
        return ""
    sHexDigest := ""
    try {
        if !DllCall("SetFilePointerEx", "Ptr", phFileHandle, "Int64", 0, "Ptr", 0, "UInt", 0)
            return ""
        iBytesDone := 0
        loop {
            if (oApp.lCancel)
                return ""
            iBytesRead := 0
            if !DllCall("ReadFile", "Ptr", phFileHandle, "Ptr", oChunk, "UInt", oChunk.Size, "UInt*", &iBytesRead, "Ptr", 0)
                return ""
            if (iBytesRead = 0)
                break
            if DllCall("bcrypt\BCryptHashData", "Ptr", hHashObject, "Ptr", oChunk, "UInt", iBytesRead, "UInt", 0, "UInt")
                return ""
            iBytesDone += iBytesRead
            fContentProgress(psLabel, piTotalBytes ? iBytesDone * 100 / piTotalBytes : 100)
        }
        iDigestLength := psAlgorithm = "SHA512" ? 64 : 32
        oDigest := Buffer(iDigestLength)
        if DllCall("bcrypt\BCryptFinishHash", "Ptr", hHashObject, "Ptr", oDigest, "UInt", iDigestLength, "UInt", 0, "UInt")
            return ""
        loop iDigestLength
            sHexDigest .= Format("{:02x}", NumGet(oDigest, A_Index - 1, "UChar"))
    } finally {
        DllCall("bcrypt\BCryptDestroyHash", "Ptr", hHashObject)
    }
    return sHexDigest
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

; When the source is a volume root, adds the default exclusions (-System Volume Information,
; -$RECYCLE.BIN, -sync.ffs_db) to the filter box if they are missing.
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
    sStateFile := A_Temp "\TimestampSync_estado.ini"
    try fSaveState(sStateFile)
    catch as oCaught {
        MsgBox(fsLoc("errSaveState", oCaught.Message), fsLoc("appTitle"), "Iconx")
        return
    }
    ; the folders go on the command line (/src and /dst), as in a normal script call
    sPathArguments := ""
    if (Trim(oUi.edSrc.Value) != "")
        sPathArguments .= ' /src ' fsQuoteArgument(oUi.edSrc.Value)
    if (Trim(oUi.edDst.Value) != "")
        sPathArguments .= ' /dst ' fsQuoteArgument(oUi.edDst.Value)
    sScriptCommand := A_IsCompiled ? fsQuoteArgument(A_ScriptFullPath) : fsQuoteArgument(A_AhkPath) " " fsQuoteArgument(A_ScriptFullPath)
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
; Restores the last source, destination and filter rules from TimestampSync.ini (next to the script).
; Only these three are remembered; every other option starts at its default. Missing or unreadable
; file: nothing changes.
fLoadSettings() {
    if !FileExist(sSettingsFile)
        return
    try {
        sSavedRules := IniRead(sSettingsFile, "last", "rules", "")
        if (sSavedRules != "")
            oUi.edExcl.Value := StrReplace(sSavedRules, "|", "`r`n")
        fSetPaths(IniRead(sSettingsFile, "last", "source", ""), IniRead(sSettingsFile, "last", "destination", ""))
    }
}

; Writes the current source, destination and filter rules to TimestampSync.ini. Called after a scan, at
; the start of a comparison and when the script exits; a read-only folder is silently ignored.
; Lines are joined with "|" (a character that cannot appear in Windows paths or names).
fSaveSettings(*) {
    try {
        IniWrite(Trim(oUi.edSrc.Value), sSettingsFile, "last", "source")
        IniWrite(Trim(oUi.edDst.Value), sSettingsFile, "last", "destination")
        IniWrite(Trim(StrReplace(StrReplace(oUi.edExcl.Value, "`r`n", "|"), "`n", "|"), "|"), sSettingsFile, "last", "rules")   ; comments kept
    }
}

; Saves the window state (language, formats, exclusions, options and listing) for the elevated
; restart; the source/destination paths travel on the command line instead.
;   psStateFile - INI file to write (the listing goes to a TSV next to it).
fSaveState(psStateFile) {
    try FileDelete(psStateFile)
    IniWrite(oApp.sLang, psStateFile, "state", "lang")
    IniWrite(StrReplace(StrReplace(oUi.edExcl.Value, "`r`n", "|"), "`n", "|"), psStateFile, "state", "rules")
    for sControlName in aStateCheckboxes
        IniWrite(oUi.%sControlName%.Value, psStateFile, "state", sControlName)
    IniWrite(oUi.edTol.Value, psStateFile, "state", "tol")
    IniWrite(oUi.ddlHash.Value, psStateFile, "state", "hash")
    IniWrite(oUi.ddlUnits.Value, psStateFile, "state", "units")
    IniWrite(oUi.ddlNumbers.Value, psStateFile, "state", "numbers")
    IniWrite(oUi.ddlHardlinks.Value, psStateFile, "state", "hardlinks")
    IniWrite(oUi.edMinSize.Value, psStateFile, "state", "minSize")
    IniWrite(oUi.edMaxSize.Value, psStateFile, "state", "maxSize")
    if (oApp.aList.Length) {
        sListingFile := A_Temp "\TimestampSync_estado.tsv"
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
        oUi.edExcl.Value := StrReplace(sSavedRules, "|", "`r`n")
    else {   ; state written by an older version (exclusions only, no prefix): each line becomes a "-" line
        aConverted := []
        for sOldLine in StrSplit(IniRead(psStateFile, "state", "excl", ""), "|") {
            sOldLine := Trim(sOldLine)
            if (sOldLine != "")
                aConverted.Push(InStr("#;", SubStr(sOldLine, 1, 1)) ? sOldLine : "-" sOldLine)
        }
        oUi.edExcl.Value := fsJoinArray(aConverted, "`r`n")
    }
    for sControlName in aStateCheckboxes
        oUi.%sControlName%.Value := Integer(IniRead(psStateFile, "state", sControlName, oUi.%sControlName%.Value))
    oUi.edTol.Value := IniRead(psStateFile, "state", "tol", "0")
    oUi.ddlHash.Value := Integer(IniRead(psStateFile, "state", "hash", 1))
    oUi.ddlUnits.Value := Integer(IniRead(psStateFile, "state", "units", 1))
    oUi.ddlNumbers.Value := Integer(IniRead(psStateFile, "state", "numbers", 1))
    oUi.ddlHardlinks.Value := Integer(IniRead(psStateFile, "state", "hardlinks", 2))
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
    oMainWin.Opt("+OwnDialogs")   ; dialogs opened here are modal to the main window
    if !oApp.aResults.Length {
        return
    }
    lSetModified := oUi.chkMod.Value, lSetCreated := oUi.chkCre.Value
    if !(lSetModified || lSetCreated) {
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
    sWhichDates := fsLoc(lSetModified && lSetCreated ? "whatBoth" : lSetModified ? "whatMod" : "whatCre")
    sConfirmText := plReverse ? fsLoc("confirmApplyRev", sWhichDates, iTotalItems, sSrcRoot)
        : fsLoc("confirmApply", sWhichDates, iTotalItems, oApp.sDstRoot)
        . (iMultiLinkCount ? fsLoc("confirmHardlinks", iMultiLinkCount, oUi.ddlHardlinks.Text) : "")
    if MsgBox(sConfirmText, fsLoc("appTitle"), "YesNo Icon? Default2") != "Yes"
        return
    oOpts := oApp.oOpts, sDstLong := fsLongPath(oApp.sDstRoot)
    ; undo listing: the current dates of the items about to change, saved before anything is written
    sUndoFile := ""
    try sUndoFile := fsWriteUndoListing(aFileItems, aDirItems, plReverse ? sSrcRoot : oApp.sDstRoot, plReverse, lSetModified, lSetCreated, oOpts)
    catch as oCaught {
        if MsgBox(fsLoc("undoFailed", oCaught.Message), fsLoc("appTitle"), "YesNo Icon! Default2") != "Yes"
            return
    }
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
                fShowProgress(fsLoc("applying"), iProcessedCount, oResult.oSrc ? oResult.oSrc.sRel : "")
                if (!oResult.oSrc || !oResult.oDst) {
                    iSkippedCount++
                    oUi.lv.Modify(iRow, "-Check")
                    continue
                }
                sTargetPath := (plReverse ? sSrcLong : sDstLong) "\" oResult.oSrc.sRel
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
                if (sFailure = "")
                    sFailure := fsSetTimes(sTargetPath, plReverse ? oResult.oDst : oResult.oSrc, lSetCreated, lSetModified)
                if (sFailure != "") {
                    iFailedCount++
                    oResult.sApplyState := "fail", oResult.sApplyError := sFailure
                } else {
                    oQuery := foQueryEntry(sTargetPath, oOpts.lFollowFile)
                    if (oQuery.lExists && oQuery.sKind = "F") {   ; real dates and link count from the file record
                        oFileInfo := foReadFileInfo(sTargetPath)
                        if (oFileInfo.lOk)
                            oQuery.tCreatedFiletime := oFileInfo.tCreatedFiletime, oQuery.tModifiedFiletime := oFileInfo.tModifiedFiletime
                            , oQuery.iLinks := oFileInfo.iLinks
                    }
                    if plReverse {   ; the listing entry gets the dates read back (same object as in oApp.aList)
                        if oQuery.lExists
                            oResult.oSrc.tCreatedFiletime := oQuery.tCreatedFiletime, oResult.oSrc.tModifiedFiletime := oQuery.tModifiedFiletime
                    } else
                        oResult.oDst := oQuery.lExists ? oQuery : "", oResult.iDstErr := oQuery.iErr
                    oResult.sApplyState := ""
                    fEvaluate(oResult, oOpts)
                    oDstEntry := oResult.oDst
                    lModifiedOk := !lSetModified || (oDstEntry && Abs(fiTimeDelta(oResult.oSrc.tModifiedFiletime, oDstEntry.tModifiedFiletime, oOpts.lSubSecond)) <= oOpts.iTolerance)
                    lCreatedOk := !lSetCreated || (oDstEntry && Abs(fiTimeDelta(oResult.oSrc.tCreatedFiletime, oDstEntry.tCreatedFiletime, oOpts.lSubSecond)) <= oOpts.iTolerance)
                    if (lModifiedOk && lCreatedOk)
                        iAppliedCount++, oResult.sApplyState := "ok"
                    else
                        iStillDifferentCount++, oResult.sApplyState := "diff"
                }
                fEvaluate(oResult, oOpts)
                oResult.lCheck := false
                oUi.lv.Modify(iRow, "-Check", faRowFields(oResult)*)
            }
        }
    } finally {
        fApplyColumnLayout()   ; statuses changed ("✔ Applied"…): refits the status column
        fSetBusy(false)
    }
    sSummary := fsLoc("applySummary", oApp.lCancel ? fsLoc("canceledTag") : "", iAppliedCount, iStillDifferentCount, iFailedCount, iSkippedCount)
        . (iHardlinkSkippedCount ? fsLoc("applyHardlinkSkipped", iHardlinkSkippedCount) : "")
    fSetStatus(sSummary)
    MsgBox(StrReplace(sSummary, "   ", "`n") (sUndoFile != "" ? fsLoc("undoSaved", sUndoFile) : ""), fsLoc("appTitle"), iFailedCount ? "Icon!" : "Iconi")
}

; Writes the undo listing of an apply: the dates the checked items have right now (read again, not taken
; from the comparison), as a normal listing whose root is the tree about to change, plus "#undo" keys with
; the options to set when it is loaded (fLoadListingFile). Entries go parents first (by depth). The file goes
; to TimestampSync_undo\ next to the script, or to %TEMP% when that folder cannot be written. Returns the
; file path, or "" when no item could be read; throws when the file cannot be written.
;   paFileItems/paDirItems - checked items {iRow, oResult}; psRoot - root of the tree about to change;
;   plReverse - true when the source is the one changed; plSetModified/plSetCreated - dates being applied;
;   poOpts - comparison options (link following).
fsWriteUndoListing(paFileItems, paDirItems, psRoot, plReverse, plSetModified, plSetCreated, poOpts) {
    sRootLong := fsLongPath(psRoot)
    oByDepth := Map(), iMaxDepth := 0, iCount := 0, lHasDirs := false
    for aGroup in [paDirItems, paFileItems] {
        for oItem in aGroup {
            oResult := oItem.oResult
            if (!oResult.oSrc || !oResult.oDst)
                continue   ; not applied either
            sRelPath := oResult.oSrc.sRel
            sItemLong := sRootLong "\" sRelPath
            oEntry := foQueryEntry(sItemLong, poOpts.lFollowFile)
            if !oEntry.lExists
                continue
            if (oEntry.sKind = "F") {   ; dates from the file record (directory entries can be stale for hardlinks)
                oFileInfo := foReadFileInfo(sItemLong)
                if oFileInfo.lOk
                    oEntry.tCreatedFiletime := oFileInfo.tCreatedFiletime, oEntry.tModifiedFiletime := oFileInfo.tModifiedFiletime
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
    sUndoFile := sUndoDir "\TimestampSync_undo_" sStamp ".tsv"
    oMeta := Map("TimestampSync", 1, "root", psRoot, "date", FormatTime(, "yyyy-MM-dd HH:mm:ss")
        , "computer", A_ComputerName, "followDirLinks", poOpts.lFollowDir, "followFileLinks", poOpts.lFollowFile
        , "includeOnline", 1, "undo", 1, "undoDirection", plReverse ? "reverse" : "forward"
        , "undoDirs", lHasDirs ? 1 : 0, "undoModified", plSetModified ? 1 : 0, "undoCreated", plSetCreated ? 1 : 0)
    try fSaveListing(sUndoFile, aEntries, oMeta)
    catch as oCaught {
        if (InStr(sUndoDir, A_Temp) = 1)
            throw oCaught
        sUndoDir := A_Temp "\TimestampSync_undo"   ; script folder not writable: %TEMP%
        DirCreate(sUndoDir)
        sUndoFile := sUndoDir "\TimestampSync_undo_" sStamp ".tsv"
        fSaveListing(sUndoFile, aEntries, oMeta)
    }
    return sUndoFile
}

; Writes the created/modified dates to the destination item itself; links are changed on the link
; (FILE_FLAG_OPEN_REPARSE_POINT), never on their target. Returns "" or the system error message.
;   psPathLong - full long path; poSrcEntry - listing entry with tCreatedFiletime/tModifiedFiletime (FILETIME integers);
;   plSetCreated/plSetModified - true to write that date.
fsSetTimes(psPathLong, poSrcEntry, plSetCreated, plSetModified) {
    hFileHandle := DllCall("CreateFileW", "Str", psPathLong, "UInt", 0x100, "UInt", 7, "Ptr", 0, "UInt", 3
        , "UInt", 0x02200000, "Ptr", 0, "Ptr")
    if (hFileHandle = -1)
        return OSError(A_LastError).Message
    oCreatedTime := Buffer(8), oModifiedTime := Buffer(8)
    NumPut("Int64", poSrcEntry.tCreatedFiletime, oCreatedTime), NumPut("Int64", poSrcEntry.tModifiedFiletime, oModifiedTime)
    lSucceeded := DllCall("SetFileTime", "Ptr", hFileHandle, "Ptr", plSetCreated ? oCreatedTime : 0, "Ptr", 0, "Ptr", plSetModified ? oModifiedTime : 0)
    iLastError := A_LastError
    DllCall("CloseHandle", "Ptr", hFileHandle)
    return lSucceeded ? "" : OSError(iLastError).Message
}

; Reads a file's real metadata through a handle: hardlink count and the dates stored in the file record.
; Directory listings (FindFirstFile) keep a cached copy of the dates per name, and NTFS only refreshes
; the name used to change them, so other names of a multi-link file can show stale dates there.
; Returns {lOk, iLinks, tCreatedFiletime, tModifiedFiletime}; lOk false (iLinks 1) when unreadable.
;   psPathLong - full long path of the file (the item itself, links not followed).
foReadFileInfo(psPathLong) {
    oInfo := {lOk: false, iLinks: 1, tCreatedFiletime: 0, tModifiedFiletime: 0}
    hFileHandle := DllCall("CreateFileW", "Str", psPathLong, "UInt", 0x80, "UInt", 7, "Ptr", 0, "UInt", 3, "UInt", 0x02200000, "Ptr", 0, "Ptr")
    if (hFileHandle = -1)
        return oInfo
    oFileInfo := Buffer(52, 0)  ; BY_HANDLE_FILE_INFORMATION
    if DllCall("GetFileInformationByHandle", "Ptr", hFileHandle, "Ptr", oFileInfo) {
        oInfo.lOk := true
        oInfo.tCreatedFiletime := NumGet(oFileInfo, 4, "Int64")
        oInfo.tModifiedFiletime := NumGet(oFileInfo, 20, "Int64")
        oInfo.iLinks := NumGet(oFileInfo, 40, "UInt")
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
; "Export results..." button: saves the grid rows to a TSV file (visible columns plus exact bytes).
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
    ; visible columns + exact size in bytes (hidden column) at the end
    aExportColumns := []
    Loop aColumnKeys.Length
        aExportColumns.Push(A_Index)
    aExportColumns.Push(iBytesColumn)
    sExportText := ""
    Loop oUi.lv.GetCount() + 1 {
        iRow := A_Index - 1, sLine := ""   ; row 0 = header
        for iPosition, iColumnNumber in aExportColumns {
            if (iRow = 0 && iColumnNumber > aColumnKeys.Length)
                sCellText := fsLoc("colBytes")
            else
                sCellText := oUi.lv.GetText(iRow, iColumnNumber)
            sLine .= (iPosition > 1 ? "`t" : "") (sCellText = "-1" ? "" : sCellText)
        }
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
    oContextMenu.Add(fsLoc("menuCopyDst"), (*) => A_Clipboard := oApp.sDstRoot "\" sRelPath)
    oContextMenu.Add()
    oContextMenu.Add(fsLoc("menuShowDst"), (*) => fShowInExplorer(oApp.sDstRoot "\" sRelPath))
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
;   paResults - selected results; plExclude - true for exclusions ("-" lines).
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

; Returns the distinct filter patterns (without -/! prefix) for results: "name" = item name (name\ for a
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
            sPattern := (iSlashPos ? SubStr(oEntry.sRel, iSlashPos + 1) : oEntry.sRel) sTail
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
;   paPatterns - patterns without prefix; plExclude - true to add them as exclusions ("-" prefix).
fAddRulesFromMenu(paPatterns, plExclude, *) {
    iAddedCount := 0
    for sPattern in paPatterns
        if flAddRuleLine((plExclude ? "-" : "") sPattern)
            iAddedCount++
    sFirst := paPatterns.Length ? (plExclude ? "-" : "") paPatterns[1] (paPatterns.Length > 1 ? ", …" : "") : ""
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

; Converts a FILETIME (UTC) to local time text "yyyy-mm-dd hh:mm:ss[.fffffff]", using the daylight
; saving rules of that date.
;   ptFileTime  - 64-bit integer (100 ns units since 1601-01-01 UTC); <= 0 returns "".
;   plFraction  - true to append the fraction of a second (7 digits), false for whole seconds.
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

; Difference between two FILETIMEs in 100 ns units (destination - source). With plSubSecond false,
; both times are truncated to whole seconds first, so fractions of a second never count.
;   ptSourceTime/ptDestTime - 64-bit FILETIME integers; plSubSecond - true to keep the fractions.
fiTimeDelta(ptSourceTime, ptDestTime, plSubSecond) => plSubSecond ? ptDestTime - ptSourceTime
    : (ptDestTime // 10000000 - ptSourceTime // 10000000) * 10000000

; Tells whether the grid shows fractions of a second: the option used by the last comparison, or the
; check box while no comparison was made.
flShowFraction() => oApp.oOpts ? oApp.oOpts.lSubSecond : oUi.chkSubSecond.Value

; "−1 h"/"+1 h" buttons: changes the tolerance field by one hour (never below 0) and shows the new value.
;   piDirection - +1 to add an hour, -1 to remove one.
fAdjustTolerance(piDirection) {
    iToleranceMs := oUi.edTol.Value = "" ? 0 : Integer(oUi.edTol.Value)
    iToleranceMs := Max(0, iToleranceMs + piDirection * 3600000)
    oUi.edTol.Value := iToleranceMs
    fSetStatus(fsLoc("sbTolerance", iToleranceMs, fsFormatNumber(iToleranceMs / 3600000, 2) " h"))
}

; "Consider fractions of a second" check box: applies the new setting to the results already in the
; grid (re-classified and redrawn); rows that become equal are shown as "Equal" and unchecked.
; Turning it on cannot reveal items that differ only in fractions — that needs a new comparison.
fToggleSubSecond(*) {
    if (oApp.oOpts && oApp.aResults.Length) {
        oApp.oOpts.lSubSecond := oUi.chkSubSecond.Value
        fApplyLanguage()   ; re-evaluates and redraws every row
        Loop oUi.lv.GetCount() {
            oResult := oApp.aResults[Integer(oUi.lv.GetText(A_Index, iColumnIndex))]
            if (oResult.sCat = "ok")
                oResult.lCheck := false, oUi.lv.Modify(A_Index, "-Check")
        }
    } else if (oApp.oOpts)
        oApp.oOpts.lSubSecond := oUi.chkSubSecond.Value
    fSetStatus(fsLoc(oUi.chkSubSecond.Value ? "sbSubSecondOn" : "sbSubSecondOff"))
    fUpdateButtonStates()   ; rows that became equal were unchecked
}

; Formats a time difference as signed "Xd Xh Xm Xs", leaving out the parts that are zero
; (e.g. "+4.183d 22h 58m 59s", "-3h", "+1h 30m", "+2s"); "0s" when there is no difference.
; Days use the thousands separator of the selected number format.
;   piDelta100ns - difference in 100 ns units (destination - source).
;   plFraction   - true to keep the fraction of a second on the seconds part (selected decimal mark,
;                  trailing zeros dropped, e.g. "+0,5s"); false for whole seconds.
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

; Returns the size shown in the grid, in multiples ("" for folders and absent items, "?" if unknown).
;   poEntry - listing/destination entry or "".
fsSizeText(poEntry) => !poEntry || flIsDirType(poEntry.sKind) ? "" : poEntry.iSize < 0 ? "?" : fsFormatBytes(poEntry.iSize)

; Returns the exact size in bytes for the hidden sort/export columns (-1 when not applicable).
;   poEntry - listing/destination entry or "".
fiSizeBytes(poEntry) => !poEntry || flIsDirType(poEntry.sKind) ? -1 : poEntry.iSize

; Returns the note describing a size difference, e.g. "size: 1,95 KiB → 2 KiB"; when both sizes look the
; same in multiples, shows the exact bytes instead, e.g. "size: 2.000 → 2.001 bytes".
;   piSrcSize/piDstSize - source and destination sizes in bytes.
fsSizeNote(piSrcSize, piDstSize) {
    sSrcText := fsFormatBytes(piSrcSize), sDstText := fsFormatBytes(piDstSize)
    return sSrcText != sDstText ? fsLoc("noteSize", sSrcText, sDstText) : fsLoc("noteSizeBytes", piSrcSize, piDstSize)
}

; Joins the items of an array with a separator and returns the text.
;   paItems - array of values; psSeparator - text placed between items.
fsJoinArray(paItems, psSeparator) {
    sJoined := ""
    for xItem in paItems
        sJoined .= (A_Index > 1 ? psSeparator : "") xItem
    return sJoined
}
