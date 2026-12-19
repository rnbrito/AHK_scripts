#Requires AutoHotkey v2.0
#SingleInstance Force
#NoTrayIcon      ; a run-and-close window tool: nothing to wait for in the tray
;@Ahk2Exe-Base ..\v2\AutoHotkey64.exe   ; v2 Unicode 64-bit base, relative to Ahk2Exe's folder
;@Ahk2Exe-SetMainIcon FileNameNormalizer.ico
; =============================================================================
;  FileNameNormalizer — scans a folder tree for file and folder names that
;  came from another system (macOS, Linux, a NAS) and do not fit Windows,
;  lists them with the reason and a proposed new name, and renames the ones
;  you check.
;
;  Version 1.0.7 — 2026-12-19
;    1.0.7: the window repaints itself (frame and every control) a moment
;           after each resize, maximize or restore, and once after it first
;           shows: buttons and labels no longer keep leftover fragments of
;           what was there before (seen mostly over Remote Desktop). Only
;           this window is repainted, never the whole screen.
;    1.0.6: "Restart as administrator" at the bottom-right corner, next to the
;           language selector (red, hidden when already elevated): reopens
;           the script through the UAC prompt with the same folder, options
;           and language; when a list had been scanned, the folder is scanned
;           again in the elevated window. No tray icon any more (the script
;           is a window you open, use and close). The "…" folder picker now
;           opens with the folder of the field selected, shown inside its
;           parent and not expanded (before, the Windows picker selected it
;           but left the tree scrolled to the top, so it seemed to start at
;           the Desktop); when that folder no longer exists, its nearest
;           existing parent is selected; only an empty field opens at
;           "This PC", expanded.
;    1.0.5: always compiled on the AutoHotkey v2 Unicode 64-bit base:
;           ;@Ahk2Exe-Base ..\v2\AutoHotkey64.exe (path relative to Ahk2Exe's
;           own folder, i.e. <AutoHotkey>\Compiler\). The compiler's saved
;           default base can stay on a v1 base for v1 scripts; no need to
;           change it in the Ahk2Exe window before compiling this one.
;    1.0.4: the version in the status bar showed only "1.": the size grip
;           covered the end of the right-aligned text. The status bar now has
;           three parts: messages, the version (whole, right-aligned) and an
;           empty part under the size grip.
;    1.0.3: own icon, FileNameNormalizer.ico (a name tag and a pencil): window
;           icon when the .ico is next to the script, embedded by Ahk2Exe when
;           compiling (;@Ahk2Exe-SetMainIcon); drawn by archive/make_icon.py.
;           Script version (number only) right-aligned in the status bar: over
;           it, a tooltip with name, version and date; a click on it copies
;           that text (only over the text, never over the size grip). The
;           language selector moved to the bottom-right corner (end of the
;           bottom button row).
;    1.0.2: the "…" folder picker works as in TimestampSync: it starts at the
;           folder in the field or, when the field is empty or the folder
;           does not exist, at "This PC", already expanded to show the
;           drives (the tree root stays the Desktop).
;    1.0.1: the options are laid out in three wider columns, one line each
;           (in 1.0.0 the longer labels wrapped and were cut off).
;    1.0.0: first version.
;
;  What it looks for (each one can be turned off in the window):
;    * Decomposed accents (NFD). macOS writes "é" as "e" + combining accent;
;      Windows and most Windows programs use the composed form (NFC). Both
;      look the same, but they are different names: searches, sorting and
;      sync tools (FreeFileSync normalizes them before comparing) treat them
;      as different. Fix: Unicode NFC (Windows NormalizeString).
;    * Mac/Samba/WSL substitutes. Characters Windows forbids are stored by
;      those systems as private-use characters (shown as boxes):
;        SFM (Services for Macintosh, macOS SMB, Samba "fruit"/"catia"):
;          U+F001–F01F = control characters 1–31, U+F020 ", U+F021 *,
;          U+F022 :, U+F023 <, U+F024 >, U+F025 ?, U+F026 \, U+F027 |,
;          U+F028 trailing space, U+F029 trailing dot.
;        Cygwin / WSL: U+F000 + the ASCII code (U+F022 ", U+F02A *,
;          U+F03A :, U+F03C <, U+F03E >, U+F03F ?, U+F05C \, U+F07C |).
;      U+F022 means ":" in SFM and '"' in Cygwin/WSL: a name with any
;      Cygwin-only code is read as Cygwin/WSL, otherwise as SFM.
;      Fix: the character the substitute stands for, made legal (see below).
;    * Forbidden characters: < > : " / \ | ? * and control characters
;      (codes 1–31). They get onto NTFS through Linux (ntfs-3g) or a NAS and
;      Windows programs then cannot open or delete the item.
;      Fix: look-alike characters (＜ ＞ ： ＂ ⧸ ⧹ ｜ ？ ＊) or "_", as chosen
;      in the window; tab, line feed and carriage return become a space,
;      other control characters "_".
;    * Invalid Unicode: a lone UTF-16 surrogate (half of a pair), usually
;      from a Linux name that was not valid UTF-8. Fix: "_".
;    * Dot or space at the end. Windows drops them, so the item cannot be
;      opened by its name. Fix: removed (a name made only of dots/spaces
;      becomes "_").
;    * Reserved names: CON, PRN, AUX, NUL, CONIN$, CONOUT$, COM0–COM9,
;      LPT0–LPT9, COM¹²³, LPT¹²³, with or without an extension ("nul.txt").
;      Fix: "_" after the name ("nul_.txt").
;    * Space at the start (off by default: Windows allows it, but many
;      programs trim it). Fix: removed.
;    * Names that differ only in upper/lower case in the same folder
;      (possible on Linux and in case-sensitive folders). Fix: " (2)".
;
;  How to use:
;    * Choose the folder with "…", type it, drop it on the window or give it
;      on the command line, and press "Scan". The whole tree is read; links
;      and junctions are listed but not followed. "Stop" ends the scan early
;      and keeps what was found.
;    * The list shows every item with a problem: current name (control
;      characters shown as ␉ ␊…), proposed name, the problems, the type and
;      the folder (relative to the scanned one). All rows start checked.
;      Double-click a row (or right-click > Edit) to type another new name.
;    * "Rename checked" renames the checked items, the deepest first, so
;      the paths of the others stay valid until their turn. When the new
;      name is taken (now or by an earlier rename) " (2)", " (3)"... is
;      added. Renamed items leave the list; failures stay, with the error.
;    * Every renaming is appended to FileNameNormalizer-log.tsv next to the
;      script. "Undo last renaming" puts the names of the last run back
;      (while the window stays open).
;
;  How the names are reached (long paths included, always):
;    * Every path given to Windows has the "\\?\" (or "\\?\UNC\") prefix, so
;      folders deeper than 260 characters are read and renamed like any
;      other, with no need for the LongPathsEnabled setting. Items reached
;      only by file ID do not depend on the path length at all. Only "Open
;      containing folder" relies on Explorer, which may not open such paths.
;    * Folders are read with GetFileInformationByHandleEx (file IDs
;      included), or FindFirstFileEx where that is not supported.
;    * Renames use MoveFileEx with "\\?\" paths, which accepts dots and
;      spaces at the end and reserved names. Names with \ / or : cannot be
;      used in a path at all (they would point to another file or to a
;      stream), and names with other forbidden characters may be refused:
;      those items are opened by their file ID (OpenFileById) and renamed
;      in place (NtSetInformationFile), after checking that the ID still
;      belongs to the same name. This works on local NTFS/ReFS drives; on
;      network shares and FAT drives such names cannot be fixed from Windows.
;    * AutoHotkey's RegEx engine fails (error -10) on texts that start with
;      U+DC00–DFFF/U+FC00–FFFF or end with U+D800–DBFF/U+F800–FBFF, so names
;      are only tested with RegEx between two Chr(1) marks, inside try, and
;      every change is made with plain string functions.
;
;  The "…" folder picker opens with the folder in the field selected (inside
;  its parent, not expanded) or, when it no longer exists, its nearest
;  existing parent; when the field is empty it opens at "This PC", already
;  expanded to show the drives. The tree root stays the Desktop.
;
;  "Restart as administrator" (bottom-right, hidden when already elevated)
;  is for folders your account cannot read or rename: it reopens the script
;  elevated with the same folder, options and language.
;
;  Settings: language, last folder and the options are kept in
;  FileNameNormalizer.ini next to the script.
;
;  Code layout:
;    CLang       - interface texts in English and Portuguese.
;    CNameRules  - finds the problems of a name and proposes the new name.
;    CFileApi    - long paths, folder listing, renaming by path or by ID.
;    CScanner    - walks the tree and collects the items with problems.
;    CFolderPicker - the "…" folder picker (field's folder selected, or This PC).
;    CSettings   - FileNameNormalizer.ini.
;    CLog        - FileNameNormalizer-log.tsv.
;    CMainWindow - the window.
;    CStatusVersion - version number in the status bar (tooltip, click to copy).
; =============================================================================

sAppName := "FileNameNormalizer"
sAppVersion := "1.0.7"        ; keep in step with the "Version" line of the header
sAppDate := "2026-12-19"

; The start call is the last line of the script: AutoHotkey v2 sets the static
; variables of each class only when the startup code reaches the class.

; ===========================================================================
;  CLang — interface texts
; ===========================================================================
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

class CLang {
    static sLang := "en"

    ; key => [English, Portuguese]; {1}, {2}... are placeholders.
    static oText := Map(
        "appTitle", ["File Name Normalizer", "Normalizador de nomes de arquivos"],
        "lblFolder", ["Folder:", "Pasta:"],
        "btnScan", ["&Scan", "&Escanear"],
        "btnStop", ["&Stop", "&Parar"],
        "versionCopied", ["copied", "copiado"],
        "btnAdmin", ["Restart as administrator...", "Reexecutar como administrador..."],
        "confirmAdmin", ["The elevated window will not be able to undo the last renaming (it stays in the log, FileNameNormalizer-log.tsv).`n`nRestart as administrator?",
            "A janela elevada não poderá desfazer a última renomeação (ela continua no registro, FileNameNormalizer-log.tsv).`n`nReexecutar como administrador?"],
        "stElevationCanceled", ["Restart as administrator cancelled.", "Reexecução como administrador cancelada."],
        "grpChecks", ["Look for", "Procurar"],
        "chkNfc", ["Decomposed accents (NFD, macOS)", "Acentos decompostos (NFD, macOS)"],
        "chkMapped", ["Mac/Samba/WSL substitutes (U+F0xx)", "Substitutos Mac/Samba/WSL (U+F0xx)"],
        "chkIllegal", ["Forbidden characters (< > : `" \ | ? * control)", "Caracteres proibidos (< > : `" \ | ? * controle)"],
        "chkSurrogates", ["Invalid Unicode (lone surrogates)", "Unicode inválido (surrogates isolados)"],
        "chkTrailing", ["Dot or space at the end", "Ponto ou espaço no fim"],
        "chkReserved", ["Reserved names (CON, NUL, COM1…)", "Nomes reservados (CON, NUL, COM1…)"],
        "chkLeading", ["Space at the start", "Espaço no início"],
        "chkCaseDup", ["Names differing only in case", "Nomes que só diferem em maiúsculas"],
        "lblReplace", ["Forbidden characters become:", "Caracteres proibidos viram:"],
        "rdoLookalike", ["Look-alikes (＜ ＞ ： ？ ＊ ｜)", "Parecidos (＜ ＞ ： ？ ＊ ｜)"],
        "rdoUnderscore", ["Underscore ( _ )", "Sublinhado ( _ )"],
        "colName", ["Current name", "Nome atual"],
        "colNew", ["New name", "Novo nome"],
        "colReasons", ["Problems", "Problemas"],
        "colType", ["Type", "Tipo"],
        "colFolder", ["Folder", "Pasta"],
        "typeDir", ["Folder", "Pasta"],
        "typeFile", ["File", "Arquivo"],
        "btnAll", ["Check &all", "&Marcar todos"],
        "btnNone", ["&Uncheck all", "&Desmarcar todos"],
        "btnRename", ["&Rename checked", "&Renomear marcados"],
        "btnUndo", ["U&ndo last renaming", "Desfa&zer última renomeação"],
        "lblCount", ["{1} item(s) with problems, {2} checked", "{1} item(ns) com problema, {2} marcado(s)"],
        "stReady", ["Choose a folder and press Scan.", "Escolha uma pasta e aperte Escanear."],
        "stScanning", ["Scanning… {1} folders, {2} items, {3} with problems — {4}",
            "Escaneando… {1} pastas, {2} itens, {3} com problema — {4}"],
        "stDone", ["Scan done in {4} s: {1} folders, {2} items, {3} with problems.",
            "Varredura concluída em {4} s: {1} pastas, {2} itens, {3} com problema."],
        "stStopped", ["Scan stopped after {4} s: {1} folders, {2} items, {3} with problems.",
            "Varredura interrompida após {4} s: {1} pastas, {2} itens, {3} com problema."],
        "stUnreadable", [" {1} folder(s) could not be read (right-click the list for details).",
            " {1} pasta(s) não puderam ser lidas (clique com o botão direito na lista para ver)."],
        "stOptions", ["The options changed: scan again to update the list.", "As opções mudaram: escaneie de novo para atualizar a lista."],
        "stRenaming", ["Renaming {1} of {2}…", "Renomeando {1} de {2}…"],
        "stRenamed", ["{1} item(s) renamed, {2} failed.", "{1} item(ns) renomeado(s), {2} com falha."],
        "stUndoing", ["Undoing {1} of {2}…", "Desfazendo {1} de {2}…"],
        "noFolder", ["Choose a folder that exists.", "Escolha uma pasta que exista."],
        "noneChecked", ["No item is checked.", "Nenhum item está marcado."],
        "confirmRename", ["Rename {1} item(s)?`n`nEvery change is recorded in`n{2}`nand the last renaming can be undone while this window is open.",
            "Renomear {1} item(ns)?`n`nCada mudança fica registrada em`n{2}`ne a última renomeação pode ser desfeita enquanto esta janela estiver aberta."],
        "renameReport", ["{1} item(s) renamed.", "{1} item(ns) renomeado(s)."],
        "renameFailed", ["{1} item(s) could not be renamed:", "{1} item(ns) não puderam ser renomeados:"],
        "andMore", ["… and {1} more.", "… e mais {1}."],
        "confirmUndo", ["Put back the names of the last renaming ({1} item(s))?", "Voltar os nomes da última renomeação ({1} item(ns))?"],
        "undoReport", ["{1} name(s) put back.", "{1} nome(s) restaurado(s)."],
        "undoFailed", ["{1} name(s) could not be put back:", "{1} nome(s) não puderam ser restaurados:"],
        "editPrompt", ["New name for:`n{1}", "Novo nome para:`n{1}"],
        "editInvalid", ["This name cannot be used on Windows: it is empty, has a forbidden character (< > : `" / \ | ? * or a control character), ends with a dot or space, or is reserved (CON, NUL, COM1…).",
            "Este nome não pode ser usado no Windows: está vazio, tem um caractere proibido (< > : `" / \ | ? * ou de controle), termina com ponto ou espaço, ou é reservado (CON, NUL, COM1…)."],
        "menuEdit", ["&Edit new name…", "&Editar novo nome…"],
        "menuOpen", ["&Open containing folder", "&Abrir pasta que contém"],
        "menuCheckSel", ["&Check selected rows", "&Marcar linhas selecionadas"],
        "menuUncheckSel", ["&Uncheck selected rows", "&Desmarcar linhas selecionadas"],
        "menuErrors", ["Folders that could not be read ({1})…", "Pastas que não puderam ser lidas ({1})…"],
        "errorsTitle", ["Folders that could not be read", "Pastas que não puderam ser lidas"],
        "errChanged", ["the item changed since the scan", "o item mudou desde a varredura"],
        "errNoId", ["the name cannot be used in a path and this drive cannot open items by ID", "o nome não pode ser usado num caminho e esta unidade não abre itens por ID"],
        "errPrefix", ["error: {1}", "erro: {1}"],
        "rNfd", ["decomposed accents (NFD)", "acentos decompostos (NFD)"],
        "rMapped", ["{1} substitutes {2}", "substitutos {1} {2}"],
        "rIllegal", ["forbidden {1}", "proibido {1}"],
        "rControl", ["control character {1}", "caractere de controle {1}"],
        "rSurrogate", ["invalid Unicode {1}", "Unicode inválido {1}"],
        "rTrailing", ["dot/space at the end", "ponto/espaço no fim"],
        "rLeading", ["space at the start", "espaço no início"],
        "rReserved", ["reserved name {1}", "nome reservado {1}"],
        "rCaseDup", ["same as “{1}” except for case", "igual a “{1}” exceto maiúsculas"],
        "rSuffix", ["name taken: ({1}) added", "nome em uso: ({1}) acrescentado"]
    )

    ; Returns the text of psKey in the current language with {1}, {2}... filled in.
    static fsText(psKey, paParams*) {
        sText := CLang.oText[psKey][CLang.sLang = "pt" ? 2 : 1]
        for iIndex, xParam in paParams
            sText := StrReplace(sText, "{" iIndex "}", xParam)
        return sText
    }

    ; Formats an integer with thousands separators ("." in Portuguese, "," in English).
    static fsNumber(piValue) {
        sDigits := String(Abs(piValue)), sOut := ""
        while StrLen(sDigits) > 3 {
            sOut := (CLang.sLang = "pt" ? "." : ",") SubStr(sDigits, -3) sOut
            sDigits := SubStr(sDigits, 1, StrLen(sDigits) - 3)
        }
        return (piValue < 0 ? "-" : "") sDigits sOut
    }
}

; ===========================================================================
;  CNameRules — problems of a name and the proposed new name
; ===========================================================================
class CNameRules {
    ; Options (set from the window before each scan).
    static lNfc := true, lMapped := true, lIllegal := true, lSurrogates := true
    static lTrailing := true, lReserved := true, lLeading := false, lCaseDup := true
    static lLookalike := true

    static sForbidden := '<>:"/\|?*'
    static oLookalike := Map('<', '＜', '>', '＞', ':', '：', '"', '＂', '/', '⧸', '\', '⧹', '|', '｜', '?', '？', '*', '＊')
    ; SFM private-use substitutes (control characters U+F001–F01F are handled apart).
    static oSfm := Map(0xF020, '"', 0xF021, '*', 0xF022, ':', 0xF023, '<', 0xF024, '>', 0xF025, '?', 0xF026, '\', 0xF027, '|', 0xF028, ' ', 0xF029, '.')
    ; Cygwin / WSL substitutes: U+F000 + ASCII code.
    static oCygwin := Map(0xF022, '"', 0xF02A, '*', 0xF03A, ':', 0xF03C, '<', 0xF03E, '>', 0xF03F, '?', 0xF05C, '\', 0xF07C, '|')
    static oReservedBases := ""

    ; Finds the problems of one name.
    ;   psName - the name as it is on disk.
    ; Returns {sNew, aReasons}: sNew is the proposed name (equal to psName when
    ; nothing is wrong); aReasons is an array of [reason key, detail].
    static foPropose(psName) {
        aReasons := []
        sName := psName
        if CNameRules.flMayHaveBadChars(sName) {
            if CNameRules.lSurrogates
                sName := CNameRules.fsFixSurrogates(sName, aReasons)
            if CNameRules.lMapped
                sName := CNameRules.fsDecodeMapped(sName, aReasons)
            if CNameRules.lIllegal
                sName := CNameRules.fsReplaceForbidden(sName, aReasons)
            if CNameRules.lNfc {
                sComposed := CNameRules.fsNfc(sName)
                if sComposed !== sName
                    aReasons.Push(["rNfd", ""]), sName := sComposed
            }
        }
        if CNameRules.lLeading && SubStr(sName, 1, 1) = " "
            aReasons.Push(["rLeading", ""]), sName := LTrim(sName, " ")
        if CNameRules.lTrailing {
            sTrimmed := RTrim(sName, " .")
            if sTrimmed !== sName
                aReasons.Push(["rTrailing", ""]), sName := sTrimmed
        }
        if sName = ""
            sName := "_"
        if CNameRules.lReserved {
            sFixed := CNameRules.fsFixReserved(sName)
            if sFixed !== sName
                aReasons.Push(["rReserved", CNameRules.fsReservedBase(sName)]), sName := sFixed
        }
        return {sNew: sName, aReasons: aReasons}
    }

    ; Quick test: true when the name has any character outside printable ASCII
    ; or a forbidden ASCII character. The Chr(1) marks keep the first and last
    ; characters away from the RegEx engine's edge check (PCRE error -10).
    static flMayHaveBadChars(psName) {
        try
            return RegExMatch(Chr(1) psName Chr(1), '[^\x01\x20-\x7E]|[<>:"/\\|?*]') > 0
        catch
            return true
    }

    ; Replaces lone UTF-16 surrogates with "_".
    static fsFixSurrogates(psName, paReasons) {
        sOut := "", aBad := [], iPos := 1, iLen := StrLen(psName)
        while iPos <= iLen {
            iCode := Ord(SubStr(psName, iPos, 1))
            if iCode >= 0xD800 && iCode <= 0xDBFF && iPos < iLen {
                iNext := Ord(SubStr(psName, iPos + 1, 1))
                if iNext >= 0xDC00 && iNext <= 0xDFFF {
                    sOut .= SubStr(psName, iPos, 2), iPos += 2
                    continue
                }
            }
            if iCode >= 0xD800 && iCode <= 0xDFFF
                sOut .= "_", CNameRules.fAddUnique(aBad, CNameRules.fsCodePoint(iCode))
            else
                sOut .= SubStr(psName, iPos, 1)
            iPos += 1
        }
        if aBad.Length
            paReasons.Push(["rSurrogate", CNameRules.fsJoin(aBad)])
        return sOut
    }

    ; Turns SFM / Cygwin / WSL private-use substitutes back into the character
    ; they stand for, made legal for Windows.
    static fsDecodeMapped(psName, paReasons) {
        ; Which scheme: any Cygwin-only code means Cygwin/WSL, otherwise SFM.
        lCygwin := false
        loop parse psName {
            iCode := Ord(A_LoopField)
            if iCode >= 0xF02A && iCode <= 0xF07C && CNameRules.oCygwin.Has(iCode) {
                lCygwin := true
                break
            }
        }
        oMap := lCygwin ? CNameRules.oCygwin : CNameRules.oSfm
        sOut := "", aFound := [], iLen := StrLen(psName)
        loop parse psName {
            iCode := Ord(A_LoopField)
            if iCode >= 0xF001 && iCode <= 0xF01F {
                sOut .= CNameRules.fsLegalFor(Chr(iCode - 0xF000))
                CNameRules.fAddUnique(aFound, CNameRules.fsCodePoint(iCode) "=" CNameRules.fsCodePoint(iCode - 0xF000))
            } else if oMap.Has(iCode) {
                sChar := oMap[iCode]
                if sChar = " " || sChar = "." {
                    ; SFM uses these only for a trailing space / dot: dropped at
                    ; the end (Windows cannot keep them), kept elsewhere.
                    if !CNameRules.flOnlyTrailingMarks(psName, A_Index + 1)
                        sOut .= sChar
                } else
                    sOut .= CNameRules.fsLegalFor(sChar)
                CNameRules.fAddUnique(aFound, CNameRules.fsCodePoint(iCode) "=" (sChar = " " ? "␠" : sChar))
            } else
                sOut .= A_LoopField
        }
        if aFound.Length
            paReasons.Push(["rMapped", lCygwin ? "Cygwin/WSL" : "SFM", CNameRules.fsJoin(aFound)])
        return sOut
    }

    ; True when every character of psName from piPos on is U+F028 or U+F029.
    static flOnlyTrailingMarks(psName, piPos) {
        loop parse SubStr(psName, piPos) {
            iCode := Ord(A_LoopField)
            if iCode != 0xF028 && iCode != 0xF029
                return false
        }
        return true
    }

    ; Replaces forbidden ASCII characters and control characters.
    static fsReplaceForbidden(psName, paReasons) {
        sOut := "", aForbidden := [], aControl := []
        loop parse psName {
            iCode := Ord(A_LoopField)
            if iCode < 0x20 {
                sOut .= CNameRules.fsLegalFor(A_LoopField)
                CNameRules.fAddUnique(aControl, CNameRules.fsCodePoint(iCode))
            } else if iCode < 0x80 && InStr(CNameRules.sForbidden, A_LoopField, true) {
                sOut .= CNameRules.fsLegalFor(A_LoopField)
                CNameRules.fAddUnique(aForbidden, A_LoopField)
            } else
                sOut .= A_LoopField
        }
        if aForbidden.Length
            paReasons.Push(["rIllegal", CNameRules.fsJoin(aForbidden)])
        if aControl.Length
            paReasons.Push(["rControl", CNameRules.fsJoin(aControl)])
        return sOut
    }

    ; Legal replacement for one forbidden or control character.
    static fsLegalFor(psChar) {
        iCode := Ord(psChar)
        if iCode = 9 || iCode = 10 || iCode = 13
            return " "
        if iCode < 0x20
            return "_"
        if CNameRules.lLookalike && CNameRules.oLookalike.Has(psChar)
            return CNameRules.oLookalike[psChar]
        return "_"
    }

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

    ; "nul.txt" -> "nul_.txt"; other names unchanged.
    static fsFixReserved(psName) {
        sBase := CNameRules.fsReservedBase(psName)
        if !CNameRules.flIsReservedBase(sBase)
            return psName
        return sBase "_" SubStr(psName, StrLen(sBase) + 1)
    }

    ; "name.ext" -> "name (2).ext"; folders and names without extension get
    ; the number at the end.
    static fsWithSuffix(psName, plDir, piNumber) {
        iDot := plDir ? 0 : InStr(psName, ".", true, -1)
        if iDot > 1
            return SubStr(psName, 1, iDot - 1) " (" piNumber ")" SubStr(psName, iDot)
        return psName " (" piNumber ")"
    }

    ; True when psName can be used as a Windows file name as it is.
    static flIsValidWindowsName(psName) {
        if psName = "" || psName = "." || psName = ".." || StrLen(psName) > 255
            return false
        aReasons := []
        CNameRules.fsFixSurrogates(psName, aReasons)
        if aReasons.Length
            return false
        loop parse psName {
            if Ord(A_LoopField) < 0x20 || InStr(CNameRules.sForbidden, A_LoopField, true)
                return false
        }
        sLast := SubStr(psName, -1)
        if sLast = " " || sLast = "."
            return false
        return !CNameRules.flIsReservedBase(CNameRules.fsReservedBase(psName))
    }

    ; Text of a name for the list: control characters as ␀–␟ symbols, lone
    ; surrogates as U+FFFD.
    static fsDisplay(psName) {
        if !CNameRules.flMayHaveBadChars(psName)
            return psName
        sOut := "", iPos := 1, iLen := StrLen(psName)
        while iPos <= iLen {
            iCode := Ord(SubStr(psName, iPos, 1))
            if iCode >= 0xD800 && iCode <= 0xDBFF && iPos < iLen {
                iNext := Ord(SubStr(psName, iPos + 1, 1))
                if iNext >= 0xDC00 && iNext <= 0xDFFF {
                    sOut .= SubStr(psName, iPos, 2), iPos += 2
                    continue
                }
            }
            if iCode < 0x20
                sOut .= Chr(0x2400 + iCode)
            else if iCode >= 0xD800 && iCode <= 0xDFFF
                sOut .= Chr(0xFFFD)
            else
                sOut .= SubStr(psName, iPos, 1)
            iPos += 1
        }
        return sOut
    }

    ; Name for logs: control characters and lone surrogates as [U+XXXX].
    static fsEscape(psName) {
        if !CNameRules.flMayHaveBadChars(psName)
            return psName
        sOut := "", iPos := 1, iLen := StrLen(psName)
        while iPos <= iLen {
            iCode := Ord(SubStr(psName, iPos, 1))
            if iCode >= 0xD800 && iCode <= 0xDBFF && iPos < iLen {
                iNext := Ord(SubStr(psName, iPos + 1, 1))
                if iNext >= 0xDC00 && iNext <= 0xDFFF {
                    sOut .= SubStr(psName, iPos, 2), iPos += 2
                    continue
                }
            }
            if iCode < 0x20 || (iCode >= 0xD800 && iCode <= 0xDFFF)
                sOut .= "[" CNameRules.fsCodePoint(iCode) "]"
            else
                sOut .= SubStr(psName, iPos, 1)
            iPos += 1
        }
        return sOut
    }

    ; True when the name can be put in a path: no "\" or "/" (would point to
    ; another item) and no ":" (would point to a stream).
    static flPathSafe(psName) => !InStr(psName, "\") && !InStr(psName, "/") && !InStr(psName, ":")

    static fsCodePoint(piCode) => Format("U+{:04X}", piCode)

    static fAddUnique(paList, psValue) {
        for sValue in paList
            if sValue == psValue
                return
        paList.Push(psValue)
    }

    static fsJoin(paList) {
        sOut := ""
        for sValue in paList
            sOut .= (A_Index > 1 ? " " : "") sValue
        return sOut
    }

    ; Text of the reasons of an item, in the current language.
    static fsReasonText(poItem) {
        sOut := poItem.sError != "" ? CLang.fsText("errPrefix", poItem.sError) "; " : ""
        for aReason in poItem.aReasons {
            if aReason.Length >= 3
                sText := CLang.fsText(aReason[1], aReason[2], aReason[3])
            else
                sText := CLang.fsText(aReason[1], aReason[2] = "" ? "" : CNameRules.fsDisplay(aReason[2]))
            sOut .= (A_Index > 1 ? "; " : "") sText
        }
        return sOut
    }
}

; ===========================================================================
;  CFileApi — long paths, folder listing, renaming
; ===========================================================================
class CFileApi {
    static iListDirectory := 0x0001, iReadAttributes := 0x0080, iDelete := 0x10000, iSynchronize := 0x100000
    static iBackupSemantics := 0x02000000, iOpenReparsePoint := 0x00200000

    ; "C:\a" -> "\\?\C:\a", "\\srv\share\a" -> "\\?\UNC\srv\share\a".
    static fsLongPath(psPath) {
        if SubStr(psPath, 1, 4) = "\\?\"
            return psPath
        if SubStr(psPath, 1, 2) = "\\"
            return "\\?\UNC\" SubStr(psPath, 3)
        return "\\?\" psPath
    }

    static fsJoin(psDir, psName) => (SubStr(psDir, -1) = "\" ? psDir psName : psDir "\" psName)

    ; Full, clean form of a folder typed by the user ("" when it does not exist).
    static fsNormalizeFolder(psPath) {
        sPath := Trim(psPath, " `t`"")
        if sPath = ""
            return ""
        oBuf := Buffer(65536 * 2, 0)
        if DllCall("GetFullPathNameW", "WStr", sPath, "UInt", 65536, "Ptr", oBuf, "Ptr", 0, "UInt")
            sPath := StrGet(oBuf, "UTF-16")
        if StrLen(sPath) > 3 && SubStr(sPath, -1) = "\"
            sPath := RTrim(sPath, "\")
        if StrLen(sPath) = 2 && SubStr(sPath, 2, 1) = ":"
            sPath .= "\"
        return InStr(FileExist(CFileApi.fsLongPath(sPath)), "D") ? sPath : ""
    }

    ; Opens a folder by path. Returns the handle, or 0 (A_LastError is kept).
    static fhOpenDir(psPath, piAccess) {
        hFile := DllCall("CreateFileW", "WStr", CFileApi.fsLongPath(psPath), "UInt", piAccess, "UInt", 7,
            "Ptr", 0, "UInt", 3, "UInt", CFileApi.iBackupSemantics, "Ptr", 0, "Ptr")
        return hFile = -1 ? 0 : hFile
    }

    ; Opens a file or folder by its 64-bit file ID on the volume of phHint.
    ; Returns the handle, or 0 (A_LastError is kept).
    static fhOpenById(phHint, piId, piAccess, piFlags) {
        if !phHint || !piId
            return 0
        oDesc := Buffer(24, 0)              ; FILE_ID_DESCRIPTOR
        NumPut("UInt", 24, oDesc, 0)        ; dwSize
        NumPut("Int", 0, oDesc, 4)          ; Type = FileIdType
        NumPut("Int64", piId, oDesc, 8)     ; FileId
        hFile := DllCall("OpenFileById", "Ptr", phHint, "Ptr", oDesc, "UInt", piAccess, "UInt", 7,
            "Ptr", 0, "UInt", piFlags, "Ptr")
        return hFile = -1 ? 0 : hFile
    }

    ; Lists one folder.
    ;   poDir  - {sPath, iId, lPathOk}: lPathOk = every name in sPath can be
    ;            used in a path; iId = file ID of the folder (0 if unknown).
    ;   phHint - any handle on the same volume (for OpenFileById).
    ; Returns {aEntries, iErr}; each entry is {sName, iAttr, iId}.
    static foListDir(poDir, phHint) {
        hDir := 0, iErr := 0
        if poDir.lPathOk {
            hDir := CFileApi.fhOpenDir(poDir.sPath, CFileApi.iListDirectory | CFileApi.iSynchronize)
            iErr := hDir ? 0 : A_LastError
        }
        if !hDir && poDir.iId {
            hDir := CFileApi.fhOpenById(phHint, poDir.iId, CFileApi.iListDirectory | CFileApi.iSynchronize, CFileApi.iBackupSemantics)
            if !hDir && !iErr
                iErr := A_LastError
        }
        if hDir {
            oResult := CFileApi.foListByHandle(hDir)
            DllCall("CloseHandle", "Ptr", hDir)
            ; Some file systems and servers do not support this listing.
            if !oResult.iErr || !poDir.lPathOk || !(oResult.iErr = 1 || oResult.iErr = 50 || oResult.iErr = 87 || oResult.iErr = 124)
                return oResult
        } else if !poDir.lPathOk
            return {aEntries: [], iErr: iErr ? iErr : 123}
        return CFileApi.foListByFind(poDir.sPath)
    }

    ; Listing through GetFileInformationByHandleEx (FILE_ID_BOTH_DIR_INFO).
    static foListByHandle(phDir) {
        aEntries := []
        oBuf := Buffer(65536)
        loop {
            if !DllCall("GetFileInformationByHandleEx", "Ptr", phDir, "Int", 10, "Ptr", oBuf, "UInt", oBuf.Size) {
                iErr := A_LastError
                if iErr = 18    ; ERROR_NO_MORE_FILES
                    break
                return {aEntries: aEntries, iErr: iErr}
            }
            iOffset := 0
            loop {
                iNext := NumGet(oBuf, iOffset, "UInt")
                iAttr := NumGet(oBuf, iOffset + 56, "UInt")
                iNameBytes := NumGet(oBuf, iOffset + 60, "UInt")
                iId := NumGet(oBuf, iOffset + 96, "Int64")
                sName := StrGet(oBuf.Ptr + iOffset + 104, iNameBytes // 2, "UTF-16")
                if sName !== "." && sName !== ".."
                    aEntries.Push({sName: sName, iAttr: iAttr, iId: iId})
                if !iNext
                    break
                iOffset += iNext
            }
        }
        return {aEntries: aEntries, iErr: 0}
    }

    ; Listing through FindFirstFileExW (no file IDs).
    static foListByFind(psPath) {
        aEntries := []
        oData := Buffer(592, 0)    ; WIN32_FIND_DATAW
        hFind := DllCall("FindFirstFileExW", "WStr", CFileApi.fsJoin(CFileApi.fsLongPath(psPath), "*"), "Int", 1,
            "Ptr", oData, "Int", 0, "Ptr", 0, "UInt", 2, "Ptr")
        if hFind = -1 {
            iErr := A_LastError
            return {aEntries: aEntries, iErr: iErr = 2 || iErr = 18 ? 0 : iErr}
        }
        loop {
            sName := StrGet(oData.Ptr + 44, 260, "UTF-16")
            if sName !== "." && sName !== ".."
                aEntries.Push({sName: sName, iAttr: NumGet(oData, 0, "UInt"), iId: 0})
            if !DllCall("FindNextFileW", "Ptr", hFind, "Ptr", oData)
                break
        }
        DllCall("FindClose", "Ptr", hFind)
        return {aEntries: aEntries, iErr: 0}
    }

    ; Renames psFrom to psTo inside psDir (never replaces an existing item).
    ;   piId    - file ID of the item (0 if unknown).
    ;   plDirOk - every name in psDir can be used in a path.
    ;   phHint  - any handle on the same volume.
    ; Returns 0 on success, a Windows error code, or -1 when the ID now
    ; belongs to another name, -2 when the item can only be reached by ID
    ; and has none.
    static fiRename(psDir, psFrom, psTo, piId, plDirOk, phHint) {
        if plDirOk && CNameRules.flPathSafe(psFrom) && CNameRules.flPathSafe(psTo) {
            if DllCall("MoveFileExW", "WStr", CFileApi.fsLongPath(CFileApi.fsJoin(psDir, psFrom)),
                "WStr", CFileApi.fsLongPath(CFileApi.fsJoin(psDir, psTo)), "UInt", 0)
                return 0
            iErr := A_LastError
            if !piId || iErr = 80 || iErr = 183 || iErr = 5 || iErr = 32
                return iErr
        }
        if !piId
            return -2
        return CFileApi.fiRenameById(phHint, piId, psFrom, psTo)
    }

    ; Renames an item opened by file ID, in its own folder (simple rename).
    static fiRenameById(phHint, piId, psFrom, psTo) {
        hFile := CFileApi.fhOpenById(phHint, piId, CFileApi.iDelete | CFileApi.iSynchronize | CFileApi.iReadAttributes,
            CFileApi.iBackupSemantics | CFileApi.iOpenReparsePoint)
        if !hFile {
            iErr := A_LastError
            return iErr ? iErr : 2
        }
        ; The ID must still belong to an item with the expected name.
        oName := Buffer(4 + 65536, 0)     ; FILE_NAME_INFO
        if DllCall("GetFileInformationByHandleEx", "Ptr", hFile, "Int", 2, "Ptr", oName, "UInt", oName.Size) {
            sPath := StrGet(oName.Ptr + 4, NumGet(oName, 0, "UInt") // 2, "UTF-16")
            iLen := StrLen(psFrom)
            if StrLen(sPath) <= iLen || SubStr(sPath, -iLen) !== psFrom || SubStr(sPath, -iLen - 1, 1) != "\" {
                DllCall("CloseHandle", "Ptr", hFile)
                return -1
            }
        }
        ; FILE_RENAME_INFORMATION: ReplaceIfExists, RootDirectory = NULL,
        ; FileNameLength, FileName = the new name only -> renamed in place.
        iNameOffset := A_PtrSize = 8 ? 20 : 12
        iBytes := StrLen(psTo) * 2
        oInfo := Buffer(Max(iNameOffset + iBytes + 2, A_PtrSize * 3 + 8), 0)
        NumPut("UInt", 0, oInfo, 0)
        NumPut("Ptr", 0, oInfo, A_PtrSize)
        NumPut("UInt", iBytes, oInfo, A_PtrSize * 2)
        StrPut(psTo, oInfo.Ptr + iNameOffset, StrLen(psTo) + 1, "UTF-16")
        oStatus := Buffer(A_PtrSize * 2, 0)    ; IO_STATUS_BLOCK
        iStatus := DllCall("ntdll\NtSetInformationFile", "Ptr", hFile, "Ptr", oStatus, "Ptr", oInfo,
            "UInt", oInfo.Size, "Int", 10, "Int")   ; FileRenameInformation
        DllCall("CloseHandle", "Ptr", hFile)
        return iStatus = 0 ? 0 : DllCall("ntdll\RtlNtStatusToDosError", "Int", iStatus, "UInt")
    }

    ; Text of a code returned by fiRename.
    static fsErrorText(piErr) {
        if piErr = -1
            return CLang.fsText("errChanged")
        if piErr = -2
            return CLang.fsText("errNoId")
        try
            return OSError(piErr).Message
        catch
            return "error " piErr
    }
}

; ===========================================================================
;  CScanner — walks the tree and collects the items with problems
; ===========================================================================
class CScanner {
    static lCancel := false

    ; Scans psRoot. pfProgress(oResult, sCurrentFolder) is called a few times
    ; per second. Returns {aItems, iDirs, iEntries, aErrors, lStopped, iMs}.
    ; Each item: {sParent, sRel, sName, sNew, sBase, aReasons, lDir, iId,
    ; iDepth, lDirOk, sError}.
    static foScan(psRoot, pfProgress) {
        CScanner.lCancel := false
        oResult := {aItems: [], iDirs: 0, iEntries: 0, aErrors: [], lStopped: false, iMs: 0}
        iStart := A_TickCount, iLastProgress := 0
        hHint := CFileApi.fhOpenDir(psRoot, CFileApi.iReadAttributes)
        aStack := [{sPath: psRoot, sRel: "", iDepth: 0, iId: 0, lPathOk: true}]
        while aStack.Length {
            if CScanner.lCancel {
                oResult.lStopped := true
                break
            }
            oDir := aStack.Pop()
            oList := CFileApi.foListDir(oDir, hHint)
            if oList.iErr
                oResult.aErrors.Push(oDir.sPath "  —  " CFileApi.fsErrorText(oList.iErr))
            oResult.iDirs += 1
            oResult.iEntries += oList.aEntries.Length
            CScanner.fCheckFolder(oDir, oList.aEntries, oResult.aItems)
            ; Subfolders go on the stack in reverse, so they come out in order.
            iIndex := oList.aEntries.Length
            while iIndex >= 1 {
                oEntry := oList.aEntries[iIndex--]
                if !(oEntry.iAttr & 0x10) || (oEntry.iAttr & 0x400)    ; not a folder, or a link / junction
                    continue
                if (oEntry.iAttr & 0x4) && (oEntry.sName = "System Volume Information" || oEntry.sName = "$RECYCLE.BIN")
                    continue
                aStack.Push({sPath: CFileApi.fsJoin(oDir.sPath, oEntry.sName),
                    sRel: oDir.sRel = "" ? oEntry.sName : oDir.sRel "\" oEntry.sName,
                    iDepth: oDir.iDepth + 1, iId: oEntry.iId,
                    lPathOk: oDir.lPathOk && CNameRules.flPathSafe(oEntry.sName)})
            }
            if A_TickCount - iLastProgress > 200 {
                iLastProgress := A_TickCount
                pfProgress(oResult, oDir.sPath)
                Sleep(-1)
            }
        }
        if hHint
            DllCall("CloseHandle", "Ptr", hHint)
        oResult.iMs := A_TickCount - iStart
        return oResult
    }

    ; Checks the names of one folder's entries and adds the items with
    ; problems to paItems. Proposed names never repeat a name of the folder
    ; (compared as NTFS does: ignoring case).
    static fCheckFolder(poDir, paEntries, paItems) {
        oTaken := Map()     ; upper-case name -> name, every current name
        oDupOf := Map()     ; entry index -> name it repeats (except for case)
        for iIndex, oEntry in paEntries {
            sKey := StrUpper(oEntry.sName)
            if !oTaken.Has(sKey)
                oTaken[sKey] := oEntry.sName
            else if CNameRules.lCaseDup
                oDupOf[iIndex] := oTaken[sKey]
        }
        for iIndex, oEntry in paEntries {
            oProposal := CNameRules.foPropose(oEntry.sName)
            aReasons := oProposal.aReasons
            if oDupOf.Has(iIndex)
                aReasons.Push(["rCaseDup", oDupOf[iIndex]])
            if !aReasons.Length
                continue
            lDir := (oEntry.iAttr & 0x10) ? true : false
            sNew := oProposal.sNew, iNumber := 1
            while oTaken.Has(StrUpper(sNew))
                iNumber += 1, sNew := CNameRules.fsWithSuffix(oProposal.sNew, lDir, iNumber)
            if iNumber > 1
                aReasons.Push(["rSuffix", iNumber])
            oTaken[StrUpper(sNew)] := sNew
            paItems.Push({sParent: poDir.sPath, sRel: poDir.sRel, sName: oEntry.sName, sNew: sNew,
                sBase: oProposal.sNew, aReasons: aReasons, lDir: lDir, iId: oEntry.iId,
                iDepth: poDir.iDepth + 1, lDirOk: poDir.lPathOk, sError: ""})
        }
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
            if StrLen(sPath) < 260 && InStr(FileExist(CFileApi.fsLongPath(sPath)), "D")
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
;  CSettings — FileNameNormalizer.ini next to the script
; ===========================================================================
class CSettings {
    static sFile := A_ScriptDir "\FileNameNormalizer.ini"
    static aOptions := ["lNfc", "lMapped", "lIllegal", "lSurrogates", "lTrailing", "lReserved", "lLeading", "lCaseDup", "lLookalike"]

    ; Reads the settings into CLang / CNameRules. Returns the last folder.
    static fsLoad() {
        if !FileExist(CSettings.sFile)
            return ""
        try {
            sLang := IniRead(CSettings.sFile, "Settings", "Language", CLang.sLang)
            CLang.sLang := sLang = "pt" ? "pt" : "en"
            for sOption in CSettings.aOptions
                CNameRules.%sOption% := IniRead(CSettings.sFile, "Settings", sOption, CNameRules.%sOption%) ? true : false
            return IniRead(CSettings.sFile, "Settings", "LastFolder", "")
        }
        return ""
    }

    static fSave(psFolder) {
        try {
            if !FileExist(CSettings.sFile)
                FileAppend("[Settings]`r`n", CSettings.sFile, "UTF-16")   ; UTF-16 so any folder name is kept
            IniWrite(CLang.sLang, CSettings.sFile, "Settings", "Language")
            IniWrite(psFolder, CSettings.sFile, "Settings", "LastFolder")
            for sOption in CSettings.aOptions
                IniWrite(CNameRules.%sOption% ? 1 : 0, CSettings.sFile, "Settings", sOption)
        }
    }
}

; ===========================================================================
;  CLog — FileNameNormalizer-log.tsv next to the script
; ===========================================================================
class CLog {
    static sFile := A_ScriptDir "\FileNameNormalizer-log.tsv"

    ; Appends one line per item: time, action, folder, old name, new name, result.
    static fWrite(psAction, paRows) {
        try {
            sText := FileExist(CLog.sFile) ? "" : "Time`tAction`tFolder`tOld name`tNew name`tResult`r`n"
            sTime := FormatTime(, "yyyy-MM-dd HH:mm:ss")
            for aRow in paRows
                sText .= sTime "`t" psAction "`t" CNameRules.fsEscape(aRow[1]) "`t" CNameRules.fsEscape(aRow[2]) "`t"
                    . CNameRules.fsEscape(aRow[3]) "`t" aRow[4] "`r`n"
            FileAppend(sText, CLog.sFile, "UTF-8")
        }
    }
}

; ===========================================================================
;  CMainWindow — the window
; ===========================================================================
class CMainWindow {
    static oGui := "", oLv := "", oSb := "", oMenu := ""
    static aCheckBoxes := [], aCheckKeys := ["lNfc", "lMapped", "lIllegal", "lSurrogates", "lTrailing", "lReserved", "lLeading", "lCaseDup"]
    static aCheckTexts := ["chkNfc", "chkMapped", "chkIllegal", "chkSurrogates", "chkTrailing", "chkReserved", "chkLeading", "chkCaseDup"]
    static aItems := [], aErrors := [], sRoot := "", aLastRun := [], lBusy := false, lFilling := false, sStatus := ""
    static iListTop := 196

    static fCreate(psFolder) {
        ; icon (windows): FileNameNormalizer.ico in the same folder as the script (the .exe carries its own)
        if (!A_IsCompiled && FileExist(A_ScriptDir "\FileNameNormalizer.ico"))
            TraySetIcon(A_ScriptDir "\FileNameNormalizer.ico")
        oGui := Gui("+Resize +MinSize900x510")
        CMainWindow.oGui := oGui
        oGui.SetFont("s9", "Segoe UI")
        oGui.OnEvent("Close", (*) => CMainWindow.fOnClose())
        oGui.OnEvent("Size", (poGui, piMinMax, piWidth, piHeight) => (CMainWindow.fOnSize(piMinMax, piWidth, piHeight), fScheduleRepaint(poGui.Hwnd)))
        oGui.OnEvent("DropFiles", (poGui, poCtrl, paFiles, *) => CMainWindow.fOnDrop(paFiles))

        CMainWindow.oLblFolder := oGui.Add("Text", "x10 y14 w60")
        CMainWindow.oEdPath := oGui.Add("Edit", "x75 y10 w560 h23", psFolder)
        CMainWindow.oBtnBrowse := oGui.Add("Button", "x640 y9 w30 h25", "…")
        CMainWindow.oBtnScan := oGui.Add("Button", "x676 y9 w100 h25 Default")
        CMainWindow.oBtnStop := oGui.Add("Button", "x676 y9 w100 h25 Hidden")

        CMainWindow.oGrp := oGui.Add("GroupBox", "x10 y42 w886 h146")
        CMainWindow.aCheckBoxes := []
        for iIndex, sKey in CMainWindow.aCheckKeys {
            iCol := Mod(iIndex - 1, 3), iRow := (iIndex - 1) // 3
            oCheck := oGui.Add("CheckBox", "x" (22 + iCol * 290) " y" (62 + iRow * 24) " w284 h20")
            oCheck.Value := CNameRules.%sKey% ? 1 : 0
            oCheck.OnEvent("Click", (*) => CMainWindow.fOnOptionChanged())
            CMainWindow.aCheckBoxes.Push(oCheck)
        }
        CMainWindow.oLblReplace := oGui.Add("Text", "x22 y137 w200 h20 +0x200")
        CMainWindow.oRdoLookalike := oGui.Add("Radio", "x312 y137 w284 h20 Group")
        CMainWindow.oRdoUnderscore := oGui.Add("Radio", "x602 y137 w284 h20")
        CMainWindow.oRdoLookalike.Value := CNameRules.lLookalike ? 1 : 0
        CMainWindow.oRdoUnderscore.Value := CNameRules.lLookalike ? 0 : 1
        CMainWindow.oRdoLookalike.OnEvent("Click", (*) => CMainWindow.fOnOptionChanged())
        CMainWindow.oRdoUnderscore.OnEvent("Click", (*) => CMainWindow.fOnOptionChanged())

        oLv := oGui.Add("ListView", "x10 y" CMainWindow.iListTop " w886 h330 Checked Grid", ["", "", "", "", "", "#"])
        CMainWindow.oLv := oLv
        oLv.ModifyCol(1, 250), oLv.ModifyCol(2, 250), oLv.ModifyCol(3, 260), oLv.ModifyCol(4, 60)
        oLv.ModifyCol(5, 250), oLv.ModifyCol(6, "0 Integer")
        oLv.OnEvent("DoubleClick", (poLv, piRow) => CMainWindow.fEditRow(piRow))
        oLv.OnEvent("ItemCheck", (*) => CMainWindow.lFilling ? "" : SetTimer(ObjBindMethod(CMainWindow, "fUpdateCount"), -60))
        oLv.OnEvent("ContextMenu", (poLv, piRow, *) => CMainWindow.fShowMenu(piRow))

        CMainWindow.oBtnAll := oGui.Add("Button", "x10 y496 w120 h26")
        CMainWindow.oBtnNone := oGui.Add("Button", "x136 y496 w120 h26")
        CMainWindow.oLblCount := oGui.Add("Text", "x266 y502 w300")
        CMainWindow.oBtnUndo := oGui.Add("Button", "x444 y496 w180 h26 Disabled")
        CMainWindow.oBtnRename := oGui.Add("Button", "x630 y496 w150 h26 Disabled")
        ; bottom-right corner strip: "Restart as administrator" (red text: a button cannot have a text
        ; colour), then the language selector in the corner
        oGui.SetFont("s9 Bold cRed")
        CMainWindow.oBtnAdmin := oGui.Add("Text", "x550 y530 w230 h23 Border Center 0x200")   ; SS_CENTERIMAGE
        oGui.SetFont("s9 Norm cDefault")
        CMainWindow.oBtnAdmin.Visible := !A_IsAdmin
        CMainWindow.oDdlLang := oGui.Add("DropDownList", "x786 y531 w110", ["English", "Português"])
        CMainWindow.oDdlLang.Value := CLang.sLang = "pt" ? 2 : 1
        CMainWindow.oSb := oGui.Add("StatusBar")

        CMainWindow.oBtnBrowse.OnEvent("Click", (*) => CMainWindow.fOnBrowse())
        CMainWindow.oBtnScan.OnEvent("Click", (*) => CMainWindow.fOnScan())
        CMainWindow.oBtnStop.OnEvent("Click", (*) => CScanner.lCancel := true)
        CMainWindow.oDdlLang.OnEvent("Change", (*) => CMainWindow.fOnLanguage())
        CMainWindow.oBtnAdmin.OnEvent("Click", (*) => CMainWindow.fRestartAsAdmin())
        CMainWindow.oBtnAll.OnEvent("Click", (*) => CMainWindow.fCheckAll(true))
        CMainWindow.oBtnNone.OnEvent("Click", (*) => CMainWindow.fCheckAll(false))
        CMainWindow.oBtnRename.OnEvent("Click", (*) => CMainWindow.fOnRename())
        CMainWindow.oBtnUndo.OnEvent("Click", (*) => CMainWindow.fOnUndo())

        CMainWindow.sStatus := "stReady"
        CMainWindow.fApplyTexts()
        oGui.Show("w906 h630")
        fScheduleRepaint(oGui.Hwnd)   ; first paint after the window shows
        CStatusVersion.fSetup(CMainWindow.oSb)
    }

    ; Sets every text of the window in the current language.
    static fApplyTexts() {
        CMainWindow.oGui.Title := CLang.fsText("appTitle")
        CMainWindow.oBtnAdmin.Text := CLang.fsText("btnAdmin")
        CMainWindow.oLblFolder.Text := CLang.fsText("lblFolder")
        CMainWindow.oBtnScan.Text := CLang.fsText("btnScan")
        CMainWindow.oBtnStop.Text := CLang.fsText("btnStop")
        CMainWindow.oGrp.Text := CLang.fsText("grpChecks")
        for iIndex, oCheck in CMainWindow.aCheckBoxes
            oCheck.Text := CLang.fsText(CMainWindow.aCheckTexts[iIndex])
        CMainWindow.oLblReplace.Text := CLang.fsText("lblReplace")
        CMainWindow.oRdoLookalike.Text := CLang.fsText("rdoLookalike")
        CMainWindow.oRdoUnderscore.Text := CLang.fsText("rdoUnderscore")
        for iIndex, sKey in ["colName", "colNew", "colReasons", "colType", "colFolder"]
            CMainWindow.oLv.ModifyCol(iIndex, , CLang.fsText(sKey))
        CMainWindow.oBtnAll.Text := CLang.fsText("btnAll")
        CMainWindow.oBtnNone.Text := CLang.fsText("btnNone")
        CMainWindow.oBtnRename.Text := CLang.fsText("btnRename")
        CMainWindow.oBtnUndo.Text := CLang.fsText("btnUndo")
        if CMainWindow.sStatus = "stReady" || CMainWindow.sStatus = "stOptions"
            CMainWindow.oSb.SetText(" " CLang.fsText(CMainWindow.sStatus))
        CMainWindow.fUpdateCount()
    }

    static fOnSize(piMinMax, piWidth, piHeight) {
        if piMinMax = -1
            return
        iScanX := piWidth - 10 - 100
        iBrowseX := iScanX - 6 - 30
        CMainWindow.oBtnScan.Move(iScanX), CMainWindow.oBtnStop.Move(iScanX)
        CMainWindow.oBtnBrowse.Move(iBrowseX)
        CMainWindow.oEdPath.Move(, , iBrowseX - 6 - 75)
        CMainWindow.oGrp.Move(, , piWidth - 20)
        iFootY := piHeight - 23 - 29          ; strip above the status bar
        iButtonY := iFootY - 34
        CMainWindow.oLv.Move(, , piWidth - 20, iButtonY - CMainWindow.iListTop - 8)
        CMainWindow.oBtnAll.Move(, iButtonY), CMainWindow.oBtnNone.Move(, iButtonY)
        CMainWindow.oLblCount.Move(, iButtonY + 6, Max(100, piWidth - 266 - 356))
        ; Rename at the right edge, Undo to its left
        CMainWindow.oBtnRename.Move(piWidth - 10 - 150, iButtonY)
        CMainWindow.oBtnUndo.Move(piWidth - 10 - 150 - 6 - 180, iButtonY)
        ; bottom-right corner strip: language selector in the corner, "Restart as administrator" to its left
        iLangX := piWidth - 10 - 110
        CMainWindow.oDdlLang.Move(iLangX, iFootY + 1)
        CMainWindow.oBtnAdmin.Move(iLangX - 6 - 230, iFootY)
        CStatusVersion.fLayout(CMainWindow.oSb, piWidth)
    }

    static fOnClose() {
        if CMainWindow.lBusy {
            CScanner.lCancel := true
            return true    ; keep the window while renaming / scanning
        }
        CSettings.fSave(CMainWindow.oEdPath.Value)
        ExitApp()
    }

    static fOnDrop(paFiles) {
        if CMainWindow.lBusy || !paFiles.Length
            return
        sPath := paFiles[1]
        if !InStr(FileExist(CFileApi.fsLongPath(sPath)), "D")
            SplitPath(sPath, , &sPath)
        CMainWindow.oEdPath.Value := sPath
        CMainWindow.fOnScan()
    }

    static fOnBrowse() {
        sPath := CFolderPicker.fsPick(CMainWindow.oGui, CMainWindow.oEdPath.Value, CLang.fsText("lblFolder"))
        if sPath != ""
            CMainWindow.oEdPath.Value := sPath
    }

    ; "Restart as administrator...": saves the folder, options and language to the INI and reopens the
    ; script through the UAC prompt with the folder on the command line (scanned again when a list had
    ; been scanned; "/noscan" otherwise). Cancelling the UAC prompt keeps this window.
    static fRestartAsAdmin() {
        if CMainWindow.lBusy || A_IsAdmin
            return
        CMainWindow.oGui.Opt("+OwnDialogs")
        if CMainWindow.aLastRun.Length
            && MsgBox(CLang.fsText("confirmAdmin"), CLang.fsText("appTitle"), "YesNo Icon? Owner" CMainWindow.oGui.Hwnd) != "Yes"
            return
        CMainWindow.fReadOptions()
        sFolder := Trim(CMainWindow.oEdPath.Value)
        CSettings.fSave(sFolder)
        sArgs := ""
        if sFolder != ""
            sArgs := " " CMainWindow.fsQuoteArg(sFolder) (CMainWindow.sRoot != "" ? "" : " /noscan")
        sCommand := A_IsCompiled ? CMainWindow.fsQuoteArg(A_ScriptFullPath)
            : CMainWindow.fsQuoteArg(A_AhkPath) " " CMainWindow.fsQuoteArg(A_ScriptFullPath)
        try Run("*RunAs " sCommand sArgs)
        catch {
            CMainWindow.oSb.SetText(" " CLang.fsText("stElevationCanceled"))
            return
        }
        ExitApp()
    }

    ; Quotes one command-line argument; a trailing backslash becomes "\." so it cannot escape the closing
    ; quote ("C:\" would otherwise arrive as C:").
    static fsQuoteArg(psArg) {
        psArg := Trim(psArg)
        if SubStr(psArg, -1) = "\"
            psArg .= "."
        return '"' psArg '"'
    }

    static fOnLanguage() {
        CLang.sLang := CMainWindow.oDdlLang.Value = 2 ? "pt" : "en"
        CMainWindow.fApplyTexts()
        if CMainWindow.aItems.Length
            CMainWindow.fFillList()
    }

    ; Copies the options of the window to CNameRules.
    static fReadOptions() {
        for iIndex, sKey in CMainWindow.aCheckKeys
            CNameRules.%sKey% := CMainWindow.aCheckBoxes[iIndex].Value ? true : false
        CNameRules.lLookalike := CMainWindow.oRdoLookalike.Value ? true : false
    }

    static fOnOptionChanged() {
        CMainWindow.fReadOptions()
        if CMainWindow.aItems.Length && !CMainWindow.lBusy {
            CMainWindow.sStatus := "stOptions"
            CMainWindow.oSb.SetText(" " CLang.fsText("stOptions"))
        }
    }

    static fSetBusy(plBusy, plScanning := false) {
        CMainWindow.lBusy := plBusy
        for oCtrl in [CMainWindow.oEdPath, CMainWindow.oBtnBrowse, CMainWindow.oDdlLang, CMainWindow.oBtnAll,
            CMainWindow.oBtnNone, CMainWindow.oRdoLookalike, CMainWindow.oRdoUnderscore, CMainWindow.oLv]
            oCtrl.Enabled := !plBusy
        for oCheck in CMainWindow.aCheckBoxes
            oCheck.Enabled := !plBusy
        CMainWindow.oBtnScan.Enabled := !plBusy
        CMainWindow.oBtnAdmin.Enabled := !plBusy
        CMainWindow.oBtnScan.Visible := !plScanning
        CMainWindow.oBtnStop.Visible := plScanning
        CMainWindow.oBtnRename.Enabled := !plBusy && CMainWindow.aItems.Length
        CMainWindow.oBtnUndo.Enabled := !plBusy && CMainWindow.aLastRun.Length
    }

    static fOnScan() {
        if CMainWindow.lBusy
            return
        sRoot := CFileApi.fsNormalizeFolder(CMainWindow.oEdPath.Value)
        if sRoot = "" {
            MsgBox(CLang.fsText("noFolder"), CLang.fsText("appTitle"), "Icon! Owner" CMainWindow.oGui.Hwnd)
            return
        }
        CMainWindow.oEdPath.Value := sRoot
        CMainWindow.fReadOptions()
        CSettings.fSave(sRoot)
        CMainWindow.sRoot := sRoot
        CMainWindow.aItems := []
        CMainWindow.oLv.Delete()
        CMainWindow.fUpdateCount()
        CMainWindow.fSetBusy(true, true)
        oResult := CScanner.foScan(sRoot, ObjBindMethod(CMainWindow, "fShowScanProgress"))
        CMainWindow.aItems := oResult.aItems
        CMainWindow.aErrors := oResult.aErrors
        CMainWindow.fSetBusy(false)
        CMainWindow.fFillList()
        sText := CLang.fsText(oResult.lStopped ? "stStopped" : "stDone", CLang.fsNumber(oResult.iDirs),
            CLang.fsNumber(oResult.iEntries), CLang.fsNumber(oResult.aItems.Length), Round(oResult.iMs / 1000, 1))
        if oResult.aErrors.Length
            sText .= CLang.fsText("stUnreadable", CLang.fsNumber(oResult.aErrors.Length))
        CMainWindow.sStatus := "scan"
        CMainWindow.oSb.SetText(" " sText)
    }

    static fShowScanProgress(poResult, psFolder) {
        CMainWindow.oSb.SetText(" " CLang.fsText("stScanning", CLang.fsNumber(poResult.iDirs), CLang.fsNumber(poResult.iEntries),
            CLang.fsNumber(poResult.aItems.Length), CNameRules.fsDisplay(psFolder)))
    }

    ; Fills the list from CMainWindow.aItems (every row checked).
    static fFillList() {
        oLv := CMainWindow.oLv
        CMainWindow.lFilling := true
        oLv.Opt("-Redraw")
        oLv.Delete()
        for iIndex, oItem in CMainWindow.aItems
            oLv.Add("Check", CNameRules.fsDisplay(oItem.sName), CNameRules.fsDisplay(oItem.sNew), CNameRules.fsReasonText(oItem),
                CLang.fsText(oItem.lDir ? "typeDir" : "typeFile"), oItem.sRel = "" ? "." : CNameRules.fsDisplay(oItem.sRel), iIndex)
        oLv.Opt("+Redraw")
        CMainWindow.lFilling := false
        CMainWindow.oBtnRename.Enabled := CMainWindow.aItems.Length > 0
        CMainWindow.fUpdateCount()
    }

    static fUpdateCount() {
        iChecked := 0, iRow := 0
        while iRow := CMainWindow.oLv.GetNext(iRow, "C")
            iChecked += 1
        CMainWindow.oLblCount.Text := CLang.fsText("lblCount", CLang.fsNumber(CMainWindow.aItems.Length), CLang.fsNumber(iChecked))
    }

    static fCheckAll(plCheck) {
        CMainWindow.lFilling := true
        CMainWindow.oLv.Modify(0, plCheck ? "Check" : "-Check")
        CMainWindow.lFilling := false
        CMainWindow.fUpdateCount()
    }

    ; Checks or unchecks the selected rows.
    static fCheckSelected(plCheck) {
        CMainWindow.lFilling := true
        iRow := 0
        while iRow := CMainWindow.oLv.GetNext(iRow)
            CMainWindow.oLv.Modify(iRow, plCheck ? "Check" : "-Check")
        CMainWindow.lFilling := false
        CMainWindow.fUpdateCount()
    }

    static fiItemOfRow(piRow) => Integer(CMainWindow.oLv.GetText(piRow, 6))

    static fShowMenu(piRow) {
        if CMainWindow.lBusy
            return
        oMenu := Menu()
        if piRow {
            oMenu.Add(CLang.fsText("menuEdit"), (*) => CMainWindow.fEditRow(piRow))
            oMenu.Add(CLang.fsText("menuOpen"), (*) => CMainWindow.fOpenFolder(piRow))
            oMenu.Add()
            oMenu.Add(CLang.fsText("menuCheckSel"), (*) => CMainWindow.fCheckSelected(true))
            oMenu.Add(CLang.fsText("menuUncheckSel"), (*) => CMainWindow.fCheckSelected(false))
        }
        if CMainWindow.aErrors.Length {
            if piRow
                oMenu.Add()
            oMenu.Add(CLang.fsText("menuErrors", CMainWindow.aErrors.Length), (*) => CMainWindow.fShowErrors())
        }
        if piRow || CMainWindow.aErrors.Length
            oMenu.Show()
    }

    static fShowErrors() {
        sText := ""
        for sError in CMainWindow.aErrors
            sText .= CNameRules.fsDisplay(sError) "`r`n"
        oDlg := Gui("+Owner" CMainWindow.oGui.Hwnd " +Resize", CLang.fsText("errorsTitle"))
        oDlg.SetFont("s9", "Segoe UI")
        oEdit := oDlg.Add("Edit", "x10 y10 w760 h360 ReadOnly -Wrap +HScroll", sText)
        oDlg.OnEvent("Size", (poDlg, piMinMax, piWidth, piHeight) => piMinMax = -1 ? "" : (oEdit.Move(, , piWidth - 20, piHeight - 20), fScheduleRepaint(poDlg.Hwnd)))
        oDlg.OnEvent("Escape", (poDlg) => poDlg.Destroy())
        oDlg.Show()
    }

    static fOpenFolder(piRow) {
        oItem := CMainWindow.aItems[CMainWindow.fiItemOfRow(piRow)]
        try {
            if oItem.lDirOk && CNameRules.flPathSafe(oItem.sName)
                Run('explorer.exe /select,"' CFileApi.fsJoin(oItem.sParent, oItem.sName) '"')
            else if oItem.lDirOk
                Run('explorer.exe "' oItem.sParent '"')
        }
    }

    ; Asks for another new name for the item of a row.
    static fEditRow(piRow) {
        if !piRow || CMainWindow.lBusy
            return
        iItem := CMainWindow.fiItemOfRow(piRow)
        oItem := CMainWindow.aItems[iItem]
        loop {
            oAnswer := InputBox(CLang.fsText("editPrompt", CNameRules.fsDisplay(oItem.sName)), CLang.fsText("appTitle"), "w460 h140", oItem.sNew)
            if oAnswer.Result != "OK"
                return
            sName := oAnswer.Value
            if CNameRules.flIsValidWindowsName(sName)
                break
            MsgBox(CLang.fsText("editInvalid"), CLang.fsText("appTitle"), "Icon! Owner" CMainWindow.oGui.Hwnd)
        }
        oItem.sNew := sName, oItem.sBase := sName
        CMainWindow.oLv.Modify(piRow, "Check Col2", CNameRules.fsDisplay(sName))
        CMainWindow.fUpdateCount()
    }

    ; Renames the checked items, deepest first.
    static fOnRename() {
        if CMainWindow.lBusy
            return
        aByDepth := Map(), iCount := 0, iMaxDepth := 0, iRow := 0
        while iRow := CMainWindow.oLv.GetNext(iRow, "C") {
            iItem := CMainWindow.fiItemOfRow(iRow)
            iDepth := CMainWindow.aItems[iItem].iDepth
            if !aByDepth.Has(iDepth)
                aByDepth[iDepth] := []
            aByDepth[iDepth].Push(iItem)
            iMaxDepth := Max(iMaxDepth, iDepth), iCount += 1
        }
        if !iCount {
            MsgBox(CLang.fsText("noneChecked"), CLang.fsText("appTitle"), "Iconi Owner" CMainWindow.oGui.Hwnd)
            return
        }
        if MsgBox(CLang.fsText("confirmRename", CLang.fsNumber(iCount), CLog.sFile), CLang.fsText("appTitle"),
            "OKCancel Icon? Owner" CMainWindow.oGui.Hwnd) != "OK"
            return
        aOrder := []
        iDepth := iMaxDepth
        while iDepth >= 0 {
            if aByDepth.Has(iDepth)
                for iItem in aByDepth[iDepth]
                    aOrder.Push(iItem)
            iDepth -= 1
        }

        CMainWindow.fSetBusy(true)
        hHint := CFileApi.fhOpenDir(CMainWindow.sRoot, CFileApi.iReadAttributes)
        aRun := [], aLog := [], aFailed := [], oDone := Map(), iLastProgress := 0
        for iStep, iItem in aOrder {
            oItem := CMainWindow.aItems[iItem]
            sTarget := oItem.sNew, iNumber := 1
            loop {
                iErr := CFileApi.fiRename(oItem.sParent, oItem.sName, sTarget, oItem.iId, oItem.lDirOk, hHint)
                if (iErr != 80 && iErr != 183) || iNumber >= 99
                    break
                ; Name taken: next free number (skipping the one already tried).
                loop {
                    iNumber += 1
                    sCandidate := CNameRules.fsWithSuffix(oItem.sBase, oItem.lDir, iNumber)
                } until sCandidate !== sTarget
                sTarget := sCandidate
            }
            if !iErr {
                aRun.Push({sDir: oItem.sParent, sOld: oItem.sName, sNew: sTarget, iId: oItem.iId, lDirOk: oItem.lDirOk})
                aLog.Push([oItem.sParent, oItem.sName, sTarget, "OK"])
                oDone[iItem] := sTarget
            } else {
                oItem.sError := CFileApi.fsErrorText(iErr)
                aLog.Push([oItem.sParent, oItem.sName, sTarget, oItem.sError])
                aFailed.Push(CNameRules.fsDisplay(CFileApi.fsJoin(oItem.sRel = "" ? "." : oItem.sRel, oItem.sName)) "  —  " oItem.sError)
            }
            if A_TickCount - iLastProgress > 200 {
                iLastProgress := A_TickCount
                CMainWindow.oSb.SetText(" " CLang.fsText("stRenaming", CLang.fsNumber(iStep), CLang.fsNumber(aOrder.Length)))
                Sleep(-1)
            }
        }
        if hHint
            DllCall("CloseHandle", "Ptr", hHint)
        CLog.fWrite("rename", aLog)
        if aRun.Length
            CMainWindow.aLastRun := aRun

        ; Keep the items not renamed; fix the paths under renamed folders.
        aKept := []
        for iItem, oItem in CMainWindow.aItems
            if !oDone.Has(iItem)
                aKept.Push(oItem)
        for iItem in aOrder {   ; deepest first, so inner paths are fixed before outer ones
            oItem := CMainWindow.aItems[iItem]
            if oItem.lDir && oDone.Has(iItem)
                CMainWindow.fMoveUnder(aKept, oItem, oDone[iItem])
        }
        CMainWindow.aItems := aKept
        CMainWindow.fSetBusy(false)
        CMainWindow.fFillList()
        CMainWindow.sStatus := "rename"
        CMainWindow.oSb.SetText(" " CLang.fsText("stRenamed", CLang.fsNumber(aRun.Length), CLang.fsNumber(aFailed.Length)))
        CMainWindow.fReport(CLang.fsText("renameReport", CLang.fsNumber(aRun.Length)), "renameFailed", aFailed)
    }

    ; After folder poDir was renamed to psNewName: items inside it get the new path.
    static fMoveUnder(paItems, poDir, psNewName) {
        sOldPath := CFileApi.fsJoin(poDir.sParent, poDir.sName)
        sNewPath := CFileApi.fsJoin(poDir.sParent, psNewName)
        sOldRel := poDir.sRel = "" ? poDir.sName : poDir.sRel "\" poDir.sName
        sNewRel := poDir.sRel = "" ? psNewName : poDir.sRel "\" psNewName
        lNewOk := poDir.lDirOk && CNameRules.flPathSafe(psNewName)
        for oItem in paItems {
            if oItem.sParent == sOldPath || SubStr(oItem.sParent, 1, StrLen(sOldPath) + 1) == sOldPath "\" {
                lDirectChild := oItem.sParent == sOldPath
                oItem.sParent := sNewPath SubStr(oItem.sParent, StrLen(sOldPath) + 1)
                oItem.sRel := sNewRel SubStr(oItem.sRel, StrLen(sOldRel) + 1)
                if lDirectChild && lNewOk
                    oItem.lDirOk := true
            }
        }
    }

    ; Puts back the names of the last renaming, in reverse order.
    static fOnUndo() {
        if CMainWindow.lBusy || !CMainWindow.aLastRun.Length
            return
        aRun := CMainWindow.aLastRun
        if MsgBox(CLang.fsText("confirmUndo", CLang.fsNumber(aRun.Length)), CLang.fsText("appTitle"),
            "OKCancel Icon? Owner" CMainWindow.oGui.Hwnd) != "OK"
            return
        CMainWindow.fSetBusy(true)
        hHint := CFileApi.fhOpenDir(CMainWindow.sRoot, CFileApi.iReadAttributes)
        aLog := [], aFailed := [], iDone := 0, iLastProgress := 0
        iIndex := aRun.Length
        while iIndex >= 1 {
            oEntry := aRun[iIndex]
            iErr := CFileApi.fiRename(oEntry.sDir, oEntry.sNew, oEntry.sOld, oEntry.iId, oEntry.lDirOk, hHint)
            sResult := iErr ? CFileApi.fsErrorText(iErr) : "OK"
            aLog.Push([oEntry.sDir, oEntry.sNew, oEntry.sOld, sResult])
            if iErr
                aFailed.Push(CNameRules.fsDisplay(CFileApi.fsJoin(oEntry.sDir, oEntry.sNew)) "  —  " sResult)
            else
                iDone += 1
            if A_TickCount - iLastProgress > 200 {
                iLastProgress := A_TickCount
                CMainWindow.oSb.SetText(" " CLang.fsText("stUndoing", CLang.fsNumber(aRun.Length - iIndex + 1), CLang.fsNumber(aRun.Length)))
                Sleep(-1)
            }
            iIndex -= 1
        }
        if hHint
            DllCall("CloseHandle", "Ptr", hHint)
        CLog.fWrite("undo", aLog)
        CMainWindow.aLastRun := []
        CMainWindow.fSetBusy(false)
        CMainWindow.fReport(CLang.fsText("undoReport", CLang.fsNumber(iDone)), "undoFailed", aFailed)
        CMainWindow.oEdPath.Value := CMainWindow.sRoot
        CMainWindow.fOnScan()
    }

    ; Message box with a summary and the first failures.
    static fReport(psSummary, psFailedKey, paFailed) {
        sText := psSummary
        if paFailed.Length {
            sText .= "`n`n" CLang.fsText(psFailedKey, CLang.fsNumber(paFailed.Length)) "`n"
            for sLine in paFailed {
                if A_Index > 15 {
                    sText .= CLang.fsText("andMore", CLang.fsNumber(paFailed.Length - 15)) "`n"
                    break
                }
                sText .= "• " sLine "`n"
            }
        }
        MsgBox(sText, CLang.fsText("appTitle"), (paFailed.Length ? "Icon!" : "Iconi") " Owner" CMainWindow.oGui.Hwnd)
    }
}

; ===========================================================================
;  CStatusVersion — version number in the last part of the status bar
; ===========================================================================
; Right-aligned version number. Over its text: tooltip "name version — date"; a click there copies the
; same text. The size grip (bottom-right corner) never counts.
class CStatusVersion {
    static oSb := ""

    static fsInfo() => sAppName " " sAppVersion " — " sAppDate

    ; Hooks the status bar (call once, after the window is shown).
    static fSetup(poStatusBar) {
        CStatusVersion.oSb := poStatusBar
        poStatusBar.OnEvent("Click", (poCtrl, piPart) => CStatusVersion.fOnClick(piPart))
        OnMessage(0x200, (pwParam, plParam, piMsg, phWnd) => (phWnd = CStatusVersion.oSb.Hwnd ? CStatusVersion.fUpdateTip() : ""))   ; WM_MOUSEMOVE
    }

    ; Sizes the parts: messages, then the version (as wide as its text), then an empty part under
    ; the size grip (right-aligned text in the last part would end under the grip and show only "1.").
    ;   poStatusBar - the status bar; piWidth - client width in GUI units (as the Size event gives it).
    static fLayout(poStatusBar, piWidth) {
        CStatusVersion.oSb := poStatusBar
        fScale := A_ScreenDPI / 96
        iVersion := Round((CStatusVersion.fiTextWidth(sAppVersion) + 16) / fScale)
        iGrip := Round((DllCall("GetSystemMetrics", "Int", 2) + 4) / fScale)   ; SM_CXVSCROLL: the size grip
        poStatusBar.SetParts(Max(50, piWidth - iVersion - iGrip), iVersion)   ; 3rd part: empty, under the size grip
        poStatusBar.SetText("`t`t" sAppVersion, 2)   ; two tabs = right-aligned
    }

    ; Width in pixels of a text in the status bar's font.
    static fiTextWidth(psText) {
        hWnd := CStatusVersion.oSb.Hwnd
        hFont := SendMessage(0x31, 0, 0, hWnd)   ; WM_GETFONT
        hDC := DllCall("GetDC", "Ptr", hWnd, "Ptr")
        hOld := DllCall("SelectObject", "Ptr", hDC, "Ptr", hFont, "Ptr")
        oSize := Buffer(8, 0)
        DllCall("GetTextExtentPoint32W", "Ptr", hDC, "Str", psText, "Int", StrLen(psText), "Ptr", oSize)
        DllCall("SelectObject", "Ptr", hDC, "Ptr", hOld)
        DllCall("ReleaseDC", "Ptr", hWnd, "Ptr", hDC)
        return NumGet(oSize, 0, "Int")
    }

    ; True when the mouse pointer is over the version text itself (not elsewhere in the status bar, not
    ; over the size grip).
    static flOverText() {
        hWnd := CStatusVersion.oSb.Hwnd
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
        iLeft := iRight - CStatusVersion.fiTextWidth(sAppVersion) - 6
        return iX >= iLeft && iX < iRight && iY >= NumGet(oRect, 4, "Int") && iY < NumGet(oRect, 12, "Int")
    }

    ; Shows or hides the version tooltip; while shown, a timer hides it once the pointer leaves the text.
    static fUpdateTip(*) {
        static lShown := false, oTimer := ""
        if !IsObject(oTimer)
            oTimer := ObjBindMethod(CStatusVersion, "fUpdateTip")
        lOver := CStatusVersion.flOverText()
        if (lOver && !lShown)
            ToolTip(CStatusVersion.fsInfo(), , , 19)
        else if (!lOver && lShown)
            ToolTip(, , , 19)
        lShown := lOver
        SetTimer(oTimer, lOver ? 200 : 0)
    }

    ; Status bar click (button released over the bar, so a drag on the size grip never gets here): copies
    ; the version text when the click is over it.
    static fOnClick(piPart) {
        if (piPart != 2 || !CStatusVersion.flOverText())
            return
        A_Clipboard := CStatusVersion.fsInfo()
        ToolTip(CStatusVersion.fsInfo() "  ✓ " CLang.fsText("versionCopied"), , , 19)
    }
}

; ===========================================================================
;  Start (last line: every class above is initialized by now)
; ===========================================================================
; Command line: [folder] [/noscan]. A folder that exists is put in the field and scanned at once,
; unless "/noscan" is given (used by "Restart as administrator" before any scan).
fStart() {
    sFolder := CSettings.fsLoad()
    sArgFolder := "", lNoScan := false
    for sArg in A_Args {
        if sArg = "/noscan"
            lNoScan := true
        else if sArgFolder = ""
            sArgFolder := sArg
    }
    lArgFolder := sArgFolder != "" && CFileApi.fsNormalizeFolder(sArgFolder) != ""
    if lArgFolder
        sFolder := CFileApi.fsNormalizeFolder(sArgFolder)
    CMainWindow.fCreate(sFolder)
    if lArgFolder && !lNoScan
        CMainWindow.fOnScan()
}

fStart()
