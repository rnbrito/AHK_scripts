#Requires AutoHotkey v2.0
#SingleInstance Off
;@Ahk2Exe-Base ..\v2\AutoHotkey64.exe   ; v2 Unicode 64-bit base, relative to Ahk2Exe's folder
;@Ahk2Exe-SetMainIcon ExplorerUndoHistory.ico
; =============================================================================
;  ExplorerUndoHistory — lists the renames and moves done on your drives (the
;  things Explorer's Ctrl+Z would undo), shows where each item came from and
;  where it went, and undoes or redoes any of them, one operation or several.
;
;  Version 1.0.8 — 2026-12-24
;    1.0.8: "Start with Windows" in the tray menu: creates or deletes
;           a shortcut with a fixed name, ExplorerUndoHistory.lnk, in
;           the user's Startup folder. A shortcut to another version or
;           folder of this script is recognized; the item then shows
;           which one it starts and a click makes it start this one.
;           The helper still needs administrator rights: without a
;           valid scheduled task (tray menu), Windows asks (UAC) at
;           each logon.
;    1.0.7: the window repaints itself (frame and every control) a moment
;           after each resize, maximize or restore, and once after it first
;           shows: buttons and labels no longer keep leftover fragments of
;           what was there before (seen mostly over Remote Desktop). Only
;           this window is repainted, never the whole screen.
;    1.0.1: removed the top-level return that made AutoHotkey warn that the
;           class definitions were unreachable.
;    1.0.2: the start call moved to the end of the file, so that the static
;           values of every class are set before anything uses them.
;    1.0.3: names and paths that start with a character such as the fullwidth
;           "＜" (U+FC00-U+FFFF) or end with one in U+F800-U+FBFF no longer stop
;           the journal reading or the list with "PCRE execution error -10"
;           (an AutoHotkey bug: its PCRE checks the first and last character
;           with the wrong mask). Paths are parsed without RegEx, and the
;           exclusion settings see such a character as a neutral one.
;    1.0.4: own icon, ExplorerUndoHistory.ico (a folder with a blue undo arrow): tray icon
;           while the helper runs (the warning icon still shows when it is
;           down), window icon, and embedded by Ahk2Exe when compiling
;           (;@Ahk2Exe-SetMainIcon). Drawn by archive/make_icon.py.
;    1.0.6: always compiled on the AutoHotkey v2 Unicode 64-bit base:
;           ;@Ahk2Exe-Base ..\v2\AutoHotkey64.exe (path relative to Ahk2Exe's
;           own folder, i.e. <AutoHotkey>\Compiler\). The compiler's saved
;           default base can stay on a v1 base for v1 scripts; no need to
;           change it in the Ahk2Exe window before compiling this one.
;    1.0.5: fixed 'Unexpected "Else"' when loading or compiling 1.0.4: a
;           one-line "try" followed by "else" takes that else as its own
;           (try/else), so the icon choice now uses braces.
;
;  Why not Explorer's own undo list:
;    Explorer keeps its undo stack only inside explorer.exe, with no public
;    interface to read it; Windows only offers "undo the last one" (Ctrl+Z).
;    This script rebuilds the list from the NTFS USN journal instead, which
;    records every rename and move with the old name, the new name, the
;    source and destination folders and the time, for the whole volume.
;
;  How it works:
;    * Two processes from this same file:
;        - user mode (the one you start): tray icon, hotkey, the window, and
;          undo/redo through IFileOperation, exactly as Explorer does them
;          (its progress window, its conflict questions, shell copy hooks such
;          as Hardlink Shell Extension, and an Explorer undo record);
;        - helper mode (/helper): started elevated (one UAC prompt, or none
;          through the optional scheduled task), only reads the USN journals.
;          It answers a fixed set of commands on a named pipe that only your
;          user can open, and it ends when the user-mode script closes.
;      Reading the journal needs administrator rights; moving your files does
;      not, so the moves run as you, like in Explorer.
;    * Real time: the folders open in Explorer windows and tabs (and the
;      Desktop) are watched with ReadDirectoryChangesW. A change there makes
;      the helper read the new part of the journal at once; the list is also
;      refreshed every 30 seconds and whenever the window opens. Operations
;      done while the script was not running are read from the journal at the
;      next start, as long as the journal still holds them.
;    * Drives without a USN journal (FAT32/exFAT pen drives, network shares):
;      the folder watching itself is the source, only for folders open in
;      Explorer. Those operations are marked with * as possibly incomplete.
;    * What is listed: renames, moves on the same drive, items sent to the
;      Recycle Bin, and moves to another drive (seen in the journal as a copy
;      plus a delete, matched by name, kind and time). A moved folder counts
;      as one item. Operations close in time (iBatchGapSeconds) with the same
;      kind and the same folder form one batch, like one Ctrl+Z in Explorer.
;      System and program folders (Windows, Program Files, ProgramData,
;      AppData...) and temporary files are left out (settings below).
;    * The window (Shift+F1 in Explorer or on the Desktop, or the tray menu):
;      batches from newest to oldest; the items of the selected batch with
;      their original and new place and where they are now. You can undo the
;      selected batches, undo everything "up to here", or redo what was
;      undone. Before anything is moved, every item is checked: an item that
;      was moved, renamed or deleted after the operation is left out and
;      listed. Items are found by their NTFS file ID, so an item still counts
;      as "in place" when only a parent folder was renamed meanwhile.
;    * Each undo or redo is one IFileOperation per batch, newest first; it
;      never answers Explorer's questions for you. An undone batch stays in
;      the list (marked "undone") and can be redone.
;    * USN journal size: the helper lists the NTFS/ReFS volumes; when a
;      journal is smaller than iJournalMinMb (or missing), a window offers to
;      enlarge it (you confirm; journals are never reduced). Also in the tray
;      menu. A larger journal keeps the history for longer.
;    * Files next to the script: ExplorerUndoHistory.ini (journal positions,
;      choices) and ExplorerUndoHistory-history.tsv (the batches and what was
;      undone), so the list survives a restart.
;
;  Known limits:
;    * A permanent delete (Shift+Del, or a drive without Recycle Bin) cannot
;      be undone and is not listed. Copies and new files are not listed.
;    * Windows discards the oldest journal entries when the journal is full.
;    * A move to another drive depends on the name/kind/time match.
;    * The journal does not say which program made a change: renames made by
;      other programs in your folders are listed too.
;
;  Settings (top of the script, no settings window):
;    sLang              - interface language: "en" or "pt".
;    sHotkeyName        - the key, in AutoHotkey syntax ("+F1" = Shift+F1).
;    iJournalMinMb      - minimum USN journal size offered (MB).
;    iBatchGapSeconds   - operations closer than this join one batch.
;    iHistoryDays       - batches older than this are dropped.
;    iMaxBatches        - at most this many batches are kept.
;    sExcludePathRegex  - paths left out (system and program folders).
;    sExcludeNameRegex  - names left out (temporary files).
;
;  Code layout (each class is self-contained, ready to move to a library):
;    CLang          - interface texts in English and Portuguese.
;    CWin           - small Win32 helpers (SID, times, paths, privileges).
;    COverlapped    - an OVERLAPPED structure with its event.
;    CBytes         - growing byte buffer (pipe messages).
;    CPipeServer    - the helper's end of the named pipe.
;    CPipeClient    - the user-mode end of the named pipe.
;    CUsnVolume     - one volume's USN journal: query, read, enlarge, IDs.
;    CHelper        - helper mode: the command loop.
;    CHelperLink    - user mode: starts and talks to the helper.
;    CTask          - optional scheduled task that starts the helper.
;    CJournalSync   - user mode: reads the new journal entries.
;    CHistory       - operations grouped into batches.
;    CSelfOps       - the script's own undo/redo moves (not listed again).
;    CDirWatch      - ReadDirectoryChangesW on the folders open in Explorer.
;    CExplorer      - Explorer windows, tabs and their folders.
;    CStore         - history file and INI.
;    CShellFileOp   - IFileOperation (Explorer's move engine) through COM.
;    CUndo          - checks items and runs undo/redo.
;    CUi            - shared window helpers.
;    CJournalDialog - the USN journal size window.
;    CHistoryWindow - the main window.
;    CStartup       - shortcut in the Startup folder; CStartupMenu - its tray item.
;    CApp           - start, tray icon, hotkey, timers.
;
;  Naming: type prefix + PascalCase for variables (s string, i integer,
;  l boolean, a array, o object/Map, h handle, x any) and p for parameters;
;  functions are f + the type they return (fName returns nothing).
; =============================================================================

; ---------------------------------------------------------------------------
;  Settings
; ---------------------------------------------------------------------------
sLang := "en"                ; interface language: "en" or "pt"
sHotkeyName := "+F1"         ; opens the history in Explorer / on the Desktop
iJournalMinMb := 128         ; USN journals smaller than this are offered to grow
iBatchGapSeconds := 2        ; operations closer than this form one batch
iHistoryDays := 30           ; batches older than this are dropped
iMaxBatches := 3000          ; at most this many batches are kept
; Full paths left out: system and program folders at the root of any drive,
; and every AppData folder.
sExcludePathRegex := "i)^[a-z]:\\(Windows|ProgramData|Program Files|Program Files \(x86\)|System Volume Information|\$Extend|Windows\.old|\$WinREAgent|\$Windows\.~BT|\$Windows\.~WS|\$SysReset|Recovery|Config\.Msi)(\\|$)|\\AppData(\\|$)"
; Names left out: temporary files (Office "~..." files, downloads in progress).
sExcludeNameRegex := "i)^~|\.(tmp|temp|crdownload|part|partial|download)$"

; The script starts at the very end of the file, after every class: the
; static values of the classes are set when the run reaches their definition.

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
    ; Every text: key => [English, Portuguese]. {1}, {2}... are placeholders.
    static oText := Map(
        "appTitle", ["Explorer Undo History", "Histórico de desfazer do Explorer"],
        "trayTip", ["Explorer Undo History`n{1} in Explorer opens the list",
            "Histórico de desfazer do Explorer`n{1} no Explorer abre a lista"],
        "trayTipDown", ["Explorer Undo History`nHelper not running: the list may be incomplete",
            "Histórico de desfazer do Explorer`nAuxiliar parado: a lista pode ficar incompleta"],
        "menuOpen", ["&Open history", "&Abrir histórico"],
        "menuJournal", ["Check USN &journal sizes…", "Verificar tamanho dos &journals USN…"],
        "menuRestart", ["&Restart helper", "&Reiniciar auxiliar"],
        "menuTaskCreate", ["Start the helper without UAC prompt (create &scheduled task)…",
            "Iniciar o auxiliar sem UAC (criar &tarefa agendada)…"],
        "menuTaskDelete", ["Remove the scheduled &task", "Remover a &tarefa agendada"],
        "menuExit", ["E&xit", "&Sair"],
        "helperDown", ["The helper (the part that reads the USN journal as administrator) is not running.`nOnly renames and moves seen in the folders open in Explorer are listed, and the list may be incomplete.`n`nUse “Restart helper” in the tray menu to start it.",
            "O auxiliar (a parte que lê o journal USN como administrador) não está rodando.`nSó entram na lista as renomeações e movimentações vistas nas pastas abertas no Explorer, e ela pode ficar incompleta.`n`nUse “Reiniciar auxiliar” no menu da bandeja para iniciá-lo."],
        "helperStopped", ["The helper stopped. Use “Restart helper” in the tray menu.",
            "O auxiliar parou. Use “Reiniciar auxiliar” no menu da bandeja."],
        "helperImpostor", ["The program answering on the helper's channel is not this script:`n{1}`n`nIt was not used.",
            "O programa que respondeu no canal do auxiliar não é este script:`n{1}`n`nEle não foi usado."],
        "helperNeeded", ["This needs the helper, and it could not be started.", "Isto precisa do auxiliar, e ele não pôde ser iniciado."],
        "taskCreated", ["The scheduled task was created. From now on the helper starts without the UAC prompt.",
            "A tarefa agendada foi criada. A partir de agora o auxiliar inicia sem o aviso do UAC."],
        "taskFailed", ["The scheduled task was not created (cancelled or error {1}).", "A tarefa agendada não foi criada (cancelado ou erro {1})."],
        "taskDeleted", ["The scheduled task was removed.", "A tarefa agendada foi removida."],
        "taskMissing", ["There is no scheduled task for this script.", "Não há tarefa agendada para este script."],
        "taskStale", ["The scheduled task starts another script file (an older version?). The UAC prompt is used instead.`nCreate the task again from the tray menu to update it.",
            "A tarefa agendada inicia outro arquivo de script (versão anterior?). O aviso do UAC foi usado no lugar.`nCrie a tarefa de novo pelo menu da bandeja para atualizá-la."],
        "journalGap", ["Part of the history of {1} could not be read: its USN journal was full or was recreated.",
            "Parte do histórico de {1} não pôde ser lida: o journal USN estava cheio ou foi recriado."],
        "firstRead", ["Reading the USN journals for the first time. This can take a moment.",
            "Lendo os journals USN pela primeira vez. Isso pode levar um momento."],
        "errUnexpected", ["Unexpected error:`n{1}", "Erro inesperado:`n{1}"],
        "errFileOp", ["Windows could not complete the operation:`n{1}", "O Windows não conseguiu concluir a operação:`n{1}"],
        ; Journal window
        "jTitle", ["USN journal sizes", "Tamanho dos journals USN"],
        "jIntro", ["The USN journal is where the history of renames and moves comes from. When it is full, Windows drops the oldest entries, so a small journal keeps less history.`nVolumes below {1} MB can be enlarged to {1} MB. Larger journals are never reduced.",
            "O journal USN é de onde vem o histórico de renomeações e movimentações. Quando ele enche, o Windows descarta as entradas mais antigas; um journal pequeno guarda menos histórico.`nVolumes abaixo de {1} MB podem ser aumentados para {1} MB. Journals maiores nunca são reduzidos."],
        "jColVol", ["Volume", "Volume"],
        "jColLabel", ["Label", "Rótulo"],
        "jColFs", ["File system", "Sistema de arquivos"],
        "jColCur", ["Current", "Atual"],
        "jColNew", ["After", "Depois"],
        "jNone", ["no journal", "sem journal"],
        "jKeep", ["(unchanged)", "(sem mudança)"],
        "jNoVolumes", ["No NTFS or ReFS volume was found.", "Nenhum volume NTFS ou ReFS foi encontrado."],
        "jDontAsk", ["Don't ask again for the unchecked volumes", "Não perguntar de novo pelos volumes desmarcados"],
        "jBtnGrow", ["&Enlarge checked", "&Aumentar marcados"],
        "jBtnClose", ["Close", "Fechar"],
        "jResultOk", ["{1}: {2} → {3}", "{1}: {2} → {3}"],
        "jResultErr", ["{1}: error {2}", "{1}: erro {2}"],
        "jNothing", ["No checked volume needs to be enlarged.", "Nenhum volume marcado precisa ser aumentado."],
        ; Main window
        "lblFolder", ["Explorer folder: {1}", "Pasta do Explorer: {1}"],
        "lblNoFolder", ["Explorer folder: (none)", "Pasta do Explorer: (nenhuma)"],
        "chkOnlyFolder", ["Only this folder", "Só esta pasta"],
        "chkShowUndone", ["Show undone", "Mostrar desfeitas"],
        "btnRefresh", ["Re&fresh", "A&tualizar"],
        "colWhen", ["When", "Quando"],
        "colAction", ["Action", "Ação"],
        "colItems", ["Items", "Itens"],
        "colFrom", ["From", "De"],
        "colTo", ["To", "Para"],
        "colState", ["State", "Estado"],
        "colName", ["Name", "Nome"],
        "colNewName", ["New name", "Nome novo"],
        "colNow", ["Now", "Agora"],
        "lblItems", ["Items of the selected operation: where they came from, where they went, and where they are now",
            "Itens da operação selecionada: de onde vieram, para onde foram e onde estão agora"],
        "typeRename", ["Rename", "Renomear"],
        "typeMove", ["Move", "Mover"],
        "typeXmove", ["Move to another drive", "Mover para outra unidade"],
        "typeRecycle", ["To Recycle Bin", "Para a Lixeira"],
        "recycleBin", ["Recycle Bin", "Lixeira"],
        "several", ["(several folders)", "(várias pastas)"],
        "stateUndone", ["undone", "desfeita"],
        "statePartial", ["{1} of {2} undone", "{1} de {2} desfeitos"],
        "nowDone", ["in place", "no lugar"],
        "nowUndone", ["back in the original place", "de volta ao lugar original"],
        "nowMoved", ["changed since: {1}", "mudou depois: {1}"],
        "nowMissing", ["no longer exists", "não existe mais"],
        "nowUnknown", ["not checked (helper not running)", "não verificado (auxiliar parado)"],
        "btnUndo", ["&Undo selected", "&Desfazer selecionadas"],
        "btnUndoTo", ["Undo up to &here", "Desfazer até &aqui"],
        "btnRedo", ["&Redo selected", "&Refazer selecionadas"],
        "btnClose", ["Close", "Fechar"],
        "statusOk", ["Helper running · journals: {1} · watching {2} folder(s)", "Auxiliar rodando · journals: {1} · vigiando {2} pasta(s)"],
        "statusDown", ["Helper not running · watching {1} folder(s): the list may be incomplete", "Auxiliar parado · vigiando {1} pasta(s): a lista pode ficar incompleta"],
        "statusWatchNote", [" · * = seen by folder watching, may be incomplete", " · * = visto pela vigilância de pastas, pode estar incompleto"],
        "nothingSelected", ["Select one or more operations in the list first.", "Selecione antes uma ou mais operações na lista."],
        "nothingToUndo", ["The selected operations are already undone.", "As operações selecionadas já estão desfeitas."],
        "nothingToRedo", ["The selected operations have nothing undone to redo.", "As operações selecionadas não têm nada desfeito para refazer."],
        "confirmUndo", ["Undo {1} operation(s) with {2} item(s)?`n`nItems changed after the operation are left out and listed at the end.",
            "Desfazer {1} operação(ões) com {2} item(ns)?`n`nItens que mudaram depois da operação ficam de fora e são listados no fim."],
        "confirmRedo", ["Redo {1} operation(s) with {2} item(s)?`n`nItems changed after the undo are left out and listed at the end.",
            "Refazer {1} operação(ões) com {2} item(ns)?`n`nItens que mudaram depois do desfazer ficam de fora e são listados no fim."],
        "resultSkipped", ["{1} item(s) were left out:", "{1} item(ns) ficaram de fora:"],
        "resultFailed", ["{1} item(s) were not moved (cancelled or failed).", "{1} item(ns) não foram movidos (cancelado ou falha)."],
        "resultMore", ["… and {1} more", "… e mais {1}"],
        "skipMoved", ["changed after the operation, now at {1}", "mudou depois da operação, agora em {1}"],
        "skipMovedLater", ["changed again at {1} (that operation is not being undone), now at {2}",
            "mudou de novo às {1} (essa operação não está sendo desfeita), agora em {2}"],
        "skipMissing", ["no longer exists", "não existe mais"],
        "skipNoFolder", ["the folder it goes to no longer exists", "a pasta para onde ele vai não existe mais"],
        "skipUnknown", ["could not be checked (helper not running)", "não pôde ser verificado (auxiliar parado)"]
    )

    ; Returns the text of a key in the language of sLang, with the
    ; placeholders {1}, {2}... replaced by the parameters.
    ;   psKey    - key in oText.
    ;   paParams - values for the placeholders.
    static fsT(psKey, paParams*) {
        global sLang
        sText := CLang.oText[psKey][sLang = "pt" ? 2 : 1]
        for iIndex, xParam in paParams
            sText := StrReplace(sText, "{" iIndex "}", xParam)
        return sText
    }
}

; ===========================================================================
;  CWin — small Win32 helpers
; ===========================================================================
class CWin {
    ; Returns the SID of the user running the script (S-1-5-21-...), or "".
    static fsCurrentUserSid() {
        hToken := 0
        if !DllCall("advapi32\OpenProcessToken", "ptr", DllCall("GetCurrentProcess", "ptr"), "uint", 0x8, "ptr*", &hToken)
            return ""
        iSize := 0
        DllCall("advapi32\GetTokenInformation", "ptr", hToken, "int", 1, "ptr", 0, "uint", 0, "uint*", &iSize)
        oBuf := Buffer(Max(iSize, 64), 0)
        lOk := DllCall("advapi32\GetTokenInformation", "ptr", hToken, "int", 1, "ptr", oBuf, "uint", oBuf.Size, "uint*", &iSize)
        DllCall("CloseHandle", "ptr", hToken)
        if !lOk
            return ""
        iStrPtr := 0
        if !DllCall("advapi32\ConvertSidToStringSidW", "ptr", NumGet(oBuf, 0, "ptr"), "ptr*", &iStrPtr)
            return ""
        sSid := StrGet(iStrPtr, "UTF-16")
        DllCall("LocalFree", "ptr", iStrPtr)
        return sSid
    }

    ; Returns the current time as a FILETIME (100 ns units since 1601, UTC).
    static fiNowFileTime() {
        iFileTime := 0
        DllCall("GetSystemTimeAsFileTime", "int64*", &iFileTime)
        return iFileTime
    }

    ; Converts a FILETIME (UTC) to a local timestamp YYYYMMDDHH24MISS, or "".
    ;   piFileTime - the FILETIME as a 64-bit integer.
    static fsFileTimeToLocal(piFileTime) {
        oFt := Buffer(8), oUtc := Buffer(16), oLocal := Buffer(16)
        NumPut("int64", piFileTime, oFt)
        if !DllCall("FileTimeToSystemTime", "ptr", oFt, "ptr", oUtc)
            return ""
        if !DllCall("SystemTimeToTzSpecificLocalTime", "ptr", 0, "ptr", oUtc, "ptr", oLocal)
            return ""
        return Format("{:04}{:02}{:02}{:02}{:02}{:02}", NumGet(oLocal, 0, "ushort"), NumGet(oLocal, 2, "ushort"),
            NumGet(oLocal, 6, "ushort"), NumGet(oLocal, 8, "ushort"), NumGet(oLocal, 10, "ushort"), NumGet(oLocal, 12, "ushort"))
    }

    ; Returns a FILETIME as local "YYYY-MM-DD HH:MM:SS" for display.
    ;   piFileTime - the FILETIME.
    static fsDisplayTime(piFileTime) {
        sLocal := CWin.fsFileTimeToLocal(piFileTime)
        return sLocal = "" ? "?" : FormatTime(sLocal, "yyyy-MM-dd HH:mm:ss")
    }

    ; Returns the full path of the program of a process, or "".
    ;   piPid - the process ID.
    static fsProcessImagePath(piPid) {
        hProcess := DllCall("OpenProcess", "uint", 0x1000, "int", 0, "uint", piPid, "ptr")   ; QUERY_LIMITED_INFORMATION
        if !hProcess
            return ""
        oBuf := Buffer(65536, 0)
        iLen := 32767
        lOk := DllCall("QueryFullProcessImageNameW", "ptr", hProcess, "uint", 0, "ptr", oBuf, "uint*", &iLen)
        DllCall("CloseHandle", "ptr", hProcess)
        return lOk ? StrGet(oBuf, iLen, "UTF-16") : ""
    }

    ; Enables a privilege of the script's own token (e.g. SeBackupPrivilege).
    ; Returns true when it worked.
    ;   psName - the privilege name.
    static flEnablePrivilege(psName) {
        hToken := 0
        if !DllCall("advapi32\OpenProcessToken", "ptr", DllCall("GetCurrentProcess", "ptr"), "uint", 0x28, "ptr*", &hToken)
            return false
        oPrivileges := Buffer(16, 0)        ; TOKEN_PRIVILEGES with one LUID_AND_ATTRIBUTES
        NumPut("uint", 1, oPrivileges, 0)
        lOk := DllCall("advapi32\LookupPrivilegeValueW", "ptr", 0, "str", psName, "ptr", oPrivileges.Ptr + 4)
        NumPut("uint", 2, oPrivileges, 12)  ; SE_PRIVILEGE_ENABLED
        if lOk
            lOk := DllCall("advapi32\AdjustTokenPrivileges", "ptr", hToken, "int", 0, "ptr", oPrivileges, "uint", 0, "ptr", 0, "ptr", 0)
        DllCall("CloseHandle", "ptr", hToken)
        return lOk ? true : false
    }

    ; Joins a folder (stored without trailing "\") and a name; "" when the
    ; folder is unknown.
    static fsJoin(psDir, psName) => (psDir = "") ? "" : psDir "\" psName

    ; Returns a stored folder as a usable path: a drive root "C:" becomes "C:\".
    static fsDirPath(psDir) => (StrLen(psDir) = 2 && CWin.flHasDrivePrefix(psDir)) ? psDir "\" : psDir

    ; Removes the trailing "\" of a folder path ("C:\" becomes "C:").
    static fsNormDir(psPath) => RTrim(psPath, "\")

    ; Returns the drive of a path ("C:") or its share ("\\server\share"), or "".
    static fsVolumeOf(psPath) {
        if CWin.flHasDrivePrefix(psPath)
            return StrUpper(SubStr(psPath, 1, 2))
        if (iShareLength := CWin.fiShareRootLength(psPath))
            return SubStr(psPath, 1, iShareLength)
        return ""
    }

    ; Tells whether a path starts with a drive letter and a colon ("C:...").
    static flHasDrivePrefix(psPath) => SubStr(psPath, 2, 1) = ":" && InStr("ABCDEFGHIJKLMNOPQRSTUVWXYZ", SubStr(psPath, 1, 1))

    ; Returns the length of the "\\server\share" part at the start of a
    ; path, 0 when there is none.
    static fiShareRootLength(psPath) {
        if (SubStr(psPath, 1, 2) != "\\")
            return 0
        iSlash := InStr(psPath, "\", , 3)
        if (iSlash <= 3 || SubStr(psPath, iSlash + 1, 1) = "" || SubStr(psPath, iSlash + 1, 1) = "\")
            return 0
        iEnd := InStr(psPath, "\", , iSlash + 1)
        return iEnd ? iEnd - 1 : StrLen(psPath)
    }

    ; Tells whether RegExMatch/RegExReplace accept a text as subject.
    ; AutoHotkey's PCRE replaces UTF-16 validation with a quick check of the
    ; first and last character that uses the wrong mask, so it throws
    ; "execution error -10" on valid text that starts with U+DC00-U+DFFF or
    ; U+FC00-U+FFFF (e.g. the fullwidth "＜" U+FF1C, even U+FFFD) or ends with
    ; U+D800-U+DBFF or U+F800-U+FBFF. File names and paths never go to RegEx
    ; unchecked.
    ;   psText - the subject.
    static flRegExSafe(psText) {
        iLength := StrLen(psText)
        return !iLength || ((NumGet(StrPtr(psText), 0, "UShort") & 0xDC00) != 0xDC00
            && (NumGet(StrPtr(psText), (iLength - 1) * 2, "UShort") & 0xDC00) != 0xD800)
    }

    ; Returns a text that RegEx accepts, for a yes/no test only: a refused
    ; first or last character (see flRegExSafe) becomes U+E000, a private-use
    ; character that, like it, is not ASCII, so patterns that do not name such
    ; characters give the same answer.
    ;   psText - the subject.
    static fsRegExSubject(psText) {
        if CWin.flRegExSafe(psText)
            return psText
        iLength := StrLen(psText)
        if ((NumGet(StrPtr(psText), 0, "UShort") & 0xDC00) = 0xDC00)
            psText := Chr(0xE000) SubStr(psText, 2)
        if ((NumGet(StrPtr(psText), (iLength - 1) * 2, "UShort") & 0xDC00) = 0xD800)
            psText := SubStr(psText, 1, iLength - 1) Chr(0xE000)
        return psText
    }

    ; Returns the path with the name as it is on disk (real upper/lower case),
    ; or "" when it does not exist.
    ;   psPath - full path of a file or folder.
    static fsTrueName(psPath) {
        if (psPath = "" || InStr(psPath, "*") || InStr(psPath, "?"))
            return ""
        loop files psPath, "FD"
            return A_LoopFileFullPath
        return ""
    }

    ; Converts a hex text of exactly 16 digits to a 64-bit integer.
    static fiHexToInt64(psHex) {
        return (Integer("0x" SubStr(psHex, 1, 8)) << 32) | Integer("0x" SubStr(psHex, 9, 8))
    }

    ; Writes a file ID in hex (16 or 32 digits, as made by CUsnVolume.fsIdHex)
    ; into a buffer as little-endian bytes.
    ;   psHex    - the ID.
    ;   poBuf    - the buffer.
    ;   piOffset - where to write.
    static fHexToBytes(psHex, poBuf, piOffset) {
        iLen := StrLen(psHex)
        loop iLen // 8
            NumPut("uint", Integer("0x" SubStr(psHex, iLen - 8 * A_Index + 1, 8)), poBuf, piOffset + 4 * (A_Index - 1))
    }

    ; Tells whether a folder is inside a drive's Recycle Bin.
    static flIsRecycleDir(psDir) => CWin.flHasDrivePrefix(psDir) && SubStr(psDir, 3, 13) = "\$Recycle.Bin"
        && (StrLen(psDir) = 15 || SubStr(psDir, 16, 1) = "\")

    ; Tells whether a full path is left out (sExcludePathRegex).
    static flIsExcludedPath(psPath) {
        global sExcludePathRegex
        return (sExcludePathRegex != "" && RegExMatch(CWin.fsRegExSubject(psPath), sExcludePathRegex)) ? true : false
    }

    ; Tells whether a name is left out (sExcludeNameRegex).
    static flIsExcludedName(psName) {
        global sExcludeNameRegex
        return (sExcludeNameRegex != "" && RegExMatch(CWin.fsRegExSubject(psName), sExcludeNameRegex)) ? true : false
    }
}

; ===========================================================================
;  COverlapped — an OVERLAPPED structure with its own event
; ===========================================================================
class COverlapped {
    __New() {
        this.oBuf := Buffer(A_PtrSize * 3 + 8, 0)
        this.hEvent := DllCall("CreateEventW", "ptr", 0, "int", 1, "int", 0, "ptr", 0, "ptr")
        this.fReset()
    }

    ; DllCall reads the address of the structure from this property.
    Ptr => this.oBuf.Ptr

    ; Clears the structure for a new operation (keeps the event).
    fReset() {
        NumPut("ptr", 0, "ptr", 0, "uint", 0, "uint", 0, "ptr", this.hEvent, this.oBuf)
        DllCall("ResetEvent", "ptr", this.hEvent)
    }

    ; Tells whether the operation finished (the event is set), without waiting.
    flIsDone() => DllCall("WaitForSingleObject", "ptr", this.hEvent, "uint", 0, "uint") = 0

    __Delete() => DllCall("CloseHandle", "ptr", this.hEvent)
}

; ===========================================================================
;  CBytes — growing byte buffer
; ===========================================================================
class CBytes {
    __New() {
        this.oBuf := Buffer(65536)
        this.iLen := 0
    }

    ; Appends bytes.
    ;   piPtr   - address of the bytes.
    ;   piCount - how many.
    fAppend(piPtr, piCount) {
        if (piCount <= 0)
            return
        if (this.iLen + piCount > this.oBuf.Size)
            this.oBuf.Size := Max(this.oBuf.Size * 2, this.iLen + piCount)
        DllCall("RtlMoveMemory", "ptr", this.oBuf.Ptr + this.iLen, "ptr", piPtr, "uptr", piCount)
        this.iLen += piCount
    }

    ; Returns the bytes as UTF-8 text.
    fsText() => this.iLen ? StrGet(this.oBuf, this.iLen, "UTF-8") : ""

    ; Returns a buffer holding a text as UTF-8 (no terminator counted) and its
    ; length in bytes through piLen.
    static foUtf8(psText, &piLen) {
        piLen := StrPut(psText, "UTF-8") - 1
        oBuf := Buffer(piLen + 1)
        StrPut(psText, oBuf, "UTF-8")
        return oBuf
    }
}

; ===========================================================================
;  CPipeServer — the helper's end of the named pipe
; ===========================================================================
class CPipeServer {
    ; Creates the pipe. Only the given user (and SYSTEM/Administrators) can
    ; open it, never from the network, and only one instance can exist.
    ; Throws when it cannot be created (e.g. another helper already runs).
    ;   psName      - \\.\pipe\...
    ;   psClientSid - SID of the user-mode script's user.
    __New(psName, psClientSid) {
        this.hFile := -1
        sSddl := "D:P(D;;GA;;;NU)(A;;GRGW;;;" psClientSid ")(A;;GA;;;SY)(A;;GA;;;BA)S:(ML;;NW;;;ME)"
        iSd := 0
        if !DllCall("advapi32\ConvertStringSecurityDescriptorToSecurityDescriptorW", "str", sSddl, "uint", 1, "ptr*", &iSd, "ptr", 0)
            throw OSError(A_LastError, "SDDL")
        oSa := Buffer(A_PtrSize * 3, 0)     ; SECURITY_ATTRIBUTES
        NumPut("uint", A_PtrSize * 3, oSa, 0)
        NumPut("ptr", iSd, oSa, A_PtrSize)
        ; PIPE_ACCESS_DUPLEX | FILE_FLAG_FIRST_PIPE_INSTANCE | FILE_FLAG_OVERLAPPED;
        ; PIPE_TYPE_MESSAGE | PIPE_READMODE_MESSAGE | PIPE_REJECT_REMOTE_CLIENTS.
        this.hFile := DllCall("CreateNamedPipeW", "str", psName, "uint", 0x3 | 0x80000 | 0x40000000, "uint", 0x4 | 0x2 | 0x8,
            "uint", 1, "uint", 65536, "uint", 65536, "uint", 0, "ptr", oSa, "ptr")
        iErr := A_LastError
        DllCall("LocalFree", "ptr", iSd)
        if (this.hFile = -1)
            throw OSError(iErr, "CreateNamedPipe")
        this.oOv := COverlapped()
        this.oChunk := Buffer(65536)
    }

    ; Waits for the user-mode script to connect. Returns false on timeout.
    ;   piTimeoutMs - how long to wait.
    flWaitClient(piTimeoutMs) {
        this.oOv.fReset()
        if DllCall("ConnectNamedPipe", "ptr", this.hFile, "ptr", this.oOv)
            return true
        iErr := A_LastError
        if (iErr = 535)                      ; ERROR_PIPE_CONNECTED
            return true
        if (iErr != 997)                     ; ERROR_IO_PENDING
            return false
        iDone := 0
        if (DllCall("WaitForSingleObject", "ptr", this.oOv.hEvent, "uint", piTimeoutMs, "uint") = 0)
            return DllCall("GetOverlappedResult", "ptr", this.hFile, "ptr", this.oOv, "uint*", &iDone, "int", 0) ? true : false
        DllCall("CancelIoEx", "ptr", this.hFile, "ptr", this.oOv)
        DllCall("GetOverlappedResult", "ptr", this.hFile, "ptr", this.oOv, "uint*", &iDone, "int", 1)
        return false
    }

    ; Reads one whole message. Throws when the client is gone.
    fsRead() {
        oMsg := CBytes()
        loop {
            this.oOv.fReset()
            lOk := DllCall("ReadFile", "ptr", this.hFile, "ptr", this.oChunk, "uint", this.oChunk.Size, "ptr", 0, "ptr", this.oOv)
            iErr := A_LastError
            if (!lOk && iErr != 997 && iErr != 234)    ; not pending, not ERROR_MORE_DATA
                throw OSError(iErr, "ReadFile")
            iRead := 0
            lOk := DllCall("GetOverlappedResult", "ptr", this.hFile, "ptr", this.oOv, "uint*", &iRead, "int", 1)
            iErr := A_LastError
            oMsg.fAppend(this.oChunk.Ptr, iRead)
            if lOk
                return oMsg.fsText()
            if (iErr != 234)
                throw OSError(iErr, "ReadFile")
        }
    }

    ; Sends one message. Throws when the client is gone.
    ;   psText - the message.
    fWrite(psText) {
        oBuf := CBytes.foUtf8(psText, &iLen)
        this.oOv.fReset()
        lOk := DllCall("WriteFile", "ptr", this.hFile, "ptr", oBuf, "uint", iLen, "ptr", 0, "ptr", this.oOv)
        if (!lOk && A_LastError != 997)
            throw OSError(A_LastError, "WriteFile")
        iDone := 0
        if !DllCall("GetOverlappedResult", "ptr", this.hFile, "ptr", this.oOv, "uint*", &iDone, "int", 1)
            throw OSError(A_LastError, "WriteFile")
    }

    ; Drops the current client so that another can connect.
    fDisconnect() => DllCall("DisconnectNamedPipe", "ptr", this.hFile)

    __Delete() {
        if (this.hFile != -1)
            DllCall("CloseHandle", "ptr", this.hFile)
    }
}

; ===========================================================================
;  CPipeClient — the user-mode end of the named pipe
; ===========================================================================
class CPipeClient {
    __New(psName) {
        this.sName := psName
        this.hFile := -1
    }

    ; Connects to the helper's pipe. Returns false when it is not there
    ; within the time given.
    ;   piTimeoutMs - how long to keep trying.
    flOpen(piTimeoutMs) {
        iEnd := A_TickCount + piTimeoutMs
        loop {
            this.hFile := DllCall("CreateFileW", "str", this.sName, "uint", 0xC0000000, "uint", 0, "ptr", 0, "uint", 3, "uint", 0, "ptr", 0, "ptr")
            if (this.hFile != -1)
                break
            iErr := A_LastError
            if (A_TickCount >= iEnd)
                return false
            if (iErr = 231)                  ; ERROR_PIPE_BUSY
                DllCall("WaitNamedPipeW", "str", this.sName, "uint", 500)
            else
                Sleep(250)
        }
        iMode := 2                           ; PIPE_READMODE_MESSAGE
        DllCall("SetNamedPipeHandleState", "ptr", this.hFile, "uint*", &iMode, "ptr", 0, "ptr", 0)
        return true
    }

    ; Returns the process ID of the program that created the pipe, or 0.
    fiServerPid() {
        iPid := 0
        DllCall("GetNamedPipeServerProcessId", "ptr", this.hFile, "uint*", &iPid)
        return iPid
    }

    ; Sends a command and returns the whole answer. Throws (and closes the
    ; connection) when the helper is gone.
    ;   psText - the command.
    fsRequest(psText) {
        if (this.hFile = -1)
            throw Error("pipe closed")
        oBuf := CBytes.foUtf8(psText, &iLen)
        iDone := 0
        if !DllCall("WriteFile", "ptr", this.hFile, "ptr", oBuf, "uint", iLen, "uint*", &iDone, "ptr", 0) {
            this.fClose()
            throw OSError(A_LastError, "WriteFile")
        }
        oMsg := CBytes()
        oChunk := Buffer(65536)
        loop {
            iRead := 0
            lOk := DllCall("ReadFile", "ptr", this.hFile, "ptr", oChunk, "uint", oChunk.Size, "uint*", &iRead, "ptr", 0)
            iErr := A_LastError
            oMsg.fAppend(oChunk.Ptr, iRead)
            if lOk
                return oMsg.fsText()
            if (iErr != 234) {               ; not ERROR_MORE_DATA
                this.fClose()
                throw OSError(iErr, "ReadFile")
            }
        }
    }

    ; Closes the connection.
    fClose() {
        if (this.hFile != -1)
            DllCall("CloseHandle", "ptr", this.hFile)
        this.hFile := -1
    }

    __Delete() => this.fClose()
}

; ===========================================================================
;  CUsnVolume — one volume's USN journal (helper mode, elevated)
; ===========================================================================
class CUsnVolume {
    ; Opens the volume. Throws when it cannot be opened.
    ;   psLetter - "C:".
    __New(psLetter) {
        this.sLetter := psLetter
        this.hFile := DllCall("CreateFileW", "str", "\\.\" psLetter, "uint", 0x80000000, "uint", 3, "ptr", 0, "uint", 3, "uint", 0, "ptr", 0, "ptr")
        if (this.hFile = -1)
            throw OSError(A_LastError, "open " psLetter)
        this.oReadBuf := Buffer(1048576)
        this.lReadV0 := false             ; true when the system only takes READ_USN_JOURNAL_DATA_V0
        this.fReset()
    }

    ; Forgets the pending renames and created folders (new read position).
    fReset() {
        this.oRenames := Map()            ; file ID => {sPid, sName, iUsn, iTime}: first old-name record of an open rename
        this.oCreatedDirs := Map()        ; IDs of folders created recently (their content is not listed)
        this.iNextUsn := -1               ; where the last read stopped
    }

    ; Queries the journal. Returns {lOk, iErr, sJid, iFirst, iNext, iMaxSize, iDelta}.
    foQuery() {
        oBuf := Buffer(80, 0)
        iDone := 0
        if !DllCall("DeviceIoControl", "ptr", this.hFile, "uint", 0x900F4, "ptr", 0, "uint", 0, "ptr", oBuf, "uint", 80, "uint*", &iDone, "ptr", 0)
            return {lOk: false, iErr: A_LastError, sJid: "", iFirst: 0, iNext: 0, iMaxSize: 0, iDelta: 0}
        return {lOk: true, iErr: 0, sJid: Format("{:08X}{:08X}", NumGet(oBuf, 4, "uint"), NumGet(oBuf, 0, "uint")),
            iFirst: NumGet(oBuf, 8, "int64"), iNext: NumGet(oBuf, 16, "int64"),
            iMaxSize: NumGet(oBuf, 40, "int64"), iDelta: NumGet(oBuf, 48, "int64")}
    }

    ; Reads raw journal records from a USN into oReadBuf. Only records with a
    ; rename, create or delete reason are returned by the system. Returns the
    ; number of bytes (the first 8 are the next USN). Throws on error.
    ;   piStartUsn - where to start.
    ;   psJid      - the journal ID (hex).
    fiReadRaw(piStartUsn, psJid) {
        oIn := Buffer(48, 0)                       ; READ_USN_JOURNAL_DATA_V1
        NumPut("int64", piStartUsn, oIn, 0)
        NumPut("uint", 0x3300, oIn, 8)             ; RENAME_OLD_NAME | RENAME_NEW_NAME | FILE_CREATE | FILE_DELETE
        NumPut("int64", CWin.fiHexToInt64(psJid), oIn, 32)
        NumPut("ushort", 2, oIn, 40), NumPut("ushort", 3, oIn, 42)
        iDone := 0
        loop 2 {
            iInSize := this.lReadV0 ? 40 : 48
            if DllCall("DeviceIoControl", "ptr", this.hFile, "uint", 0x900BB, "ptr", oIn, "uint", iInSize, "ptr", this.oReadBuf, "uint", this.oReadBuf.Size, "uint*", &iDone, "ptr", 0)
                return iDone
            iErr := A_LastError
            if (iErr != 87 || this.lReadV0)        ; ERROR_INVALID_PARAMETER: try the V0 structure once
                throw OSError(iErr, "FSCTL_READ_USN_JOURNAL")
            this.lReadV0 := true
        }
    }

    ; Returns a file ID from a record as hex text (16 or 32 digits).
    ;   poBuf  - the buffer.
    ;   piOff  - where the ID starts.
    ;   piSize - 8 (USN_RECORD_V2) or 16 (USN_RECORD_V3).
    static fsIdHex(poBuf, piOff, piSize) {
        if (piSize = 8)
            return Format("{:08X}{:08X}", NumGet(poBuf, piOff + 4, "uint"), NumGet(poBuf, piOff, "uint"))
        return Format("{:08X}{:08X}{:08X}{:08X}", NumGet(poBuf, piOff + 12, "uint"), NumGet(poBuf, piOff + 8, "uint"),
            NumGet(poBuf, piOff + 4, "uint"), NumGet(poBuf, piOff, "uint"))
    }

    ; Turns the records in oReadBuf into output lines (poCtx.aOut):
    ;   R  usn time id isDir oldParentId oldDir oldName newParentId newDir newName
    ;   C  usn time id isDir parentId dir name     (item created)
    ;   D  usn time id isDir parentId dir name     (item deleted)
    ; A rename is taken from the first old-name record of a file and the
    ; record that closes it, so several renames in one go become one.
    ;   piBytes - bytes in oReadBuf.
    ;   poCtx   - {iMinTime, oPaths (path cache), aOut, iLastTime}.
    fParse(piBytes, poCtx) {
        oBuf := this.oReadBuf
        iOff := 8
        while (iOff + 8 <= piBytes) {
            iLen := NumGet(oBuf, iOff, "uint")
            if (iLen < 8 || iOff + iLen > piBytes)
                break
            iRec := iOff
            iOff += iLen
            iMajor := NumGet(oBuf, iRec + 4, "ushort")
            if (iMajor = 2)
                iIdSize := 8, iBase := 24          ; iBase = offset of the Usn field
            else if (iMajor = 3)
                iIdSize := 16, iBase := 40
            else
                continue
            iReason := NumGet(oBuf, iRec + iBase + 16, "uint")
            if NumGet(oBuf, iRec + iBase + 20, "uint")        ; SourceInfo set: not a user action
                continue
            lClose := (iReason & 0x80000000) != 0
            if (!lClose && !(iReason & 0x1000))
                continue
            sFid := CUsnVolume.fsIdHex(oBuf, iRec + 8, iIdSize)
            if !lClose {
                ; Old-name record: remember the first one until the file is closed.
                if !this.oRenames.Has(sFid)
                    this.oRenames[sFid] := {sPid: CUsnVolume.fsIdHex(oBuf, iRec + 8 + iIdSize, iIdSize),
                        sName: CUsnVolume.fsRecordName(oBuf, iRec, iBase),
                        iUsn: NumGet(oBuf, iRec + iBase, "int64"), iTime: NumGet(oBuf, iRec + iBase + 8, "int64")}
                continue
            }
            oOld := this.oRenames.Has(sFid) ? this.oRenames.Delete(sFid) : ""
            lCreated := (iReason & 0x100) && !(iReason & 0x200)
            lDeleted := (iReason & 0x200) && !(iReason & 0x100)
            if (!lCreated && !lDeleted && !(IsObject(oOld) && (iReason & 0x2000)))
                continue
            iTime := NumGet(oBuf, iRec + iBase + 8, "int64")
            poCtx.iLastTime := iTime
            iAttr := NumGet(oBuf, iRec + iBase + 28, "uint")
            if (iAttr & 0x104)                     ; SYSTEM or TEMPORARY
                continue
            lDir := (iAttr & 0x10) ? 1 : 0
            sPid := CUsnVolume.fsIdHex(oBuf, iRec + 8 + iIdSize, iIdSize)
            if lCreated {
                ; The content of a folder created just before is not listed.
                if this.oCreatedDirs.Has(sPid) {
                    if lDir
                        this.oCreatedDirs[sFid] := 1
                    continue
                }
                if lDir {
                    if (this.oCreatedDirs.Count > 100000)
                        this.oCreatedDirs := Map()
                    this.oCreatedDirs[sFid] := 1
                }
            }
            if (iTime < poCtx.iMinTime)
                continue
            sName := CUsnVolume.fsRecordName(oBuf, iRec, iBase)
            if RegExMatch(CWin.fsRegExSubject(sName), "[\x00-\x1F]")
                continue
            iUsn := NumGet(oBuf, iRec + iBase, "int64")
            if (lCreated || lDeleted) {
                sDir := this.fsPathOf(sPid, poCtx.oPaths)
                if (sDir = "" || CWin.flIsRecycleDir(sDir) || CWin.flIsExcludedName(sName) || CWin.flIsExcludedPath(sDir "\" sName))
                    continue
                poCtx.aOut.Push(Format("{}`t{}`t{}`t{}`t{}`t{}`t{}`t{}", lCreated ? "C" : "D", iUsn, iTime, sFid, lDir, sPid, sDir, sName))
                continue
            }
            if (oOld.sName == sName && oOld.sPid = sPid)
                continue
            sOldDir := this.fsPathOf(oOld.sPid, poCtx.oPaths)
            sNewDir := this.fsPathOf(sPid, poCtx.oPaths)
            if (sOldDir = "" || sNewDir = "" || CWin.flIsRecycleDir(sOldDir))
                continue
            if (CWin.flIsExcludedName(oOld.sName) || CWin.flIsExcludedName(sName))
                continue
            if (CWin.flIsExcludedPath(sOldDir "\" oOld.sName) && CWin.flIsExcludedPath(sNewDir "\" sName))
                continue
            poCtx.aOut.Push(Format("R`t{}`t{}`t{}`t{}`t{}`t{}`t{}`t{}`t{}`t{}", iUsn, iTime, sFid, lDir,
                oOld.sPid, sOldDir, oOld.sName, sPid, sNewDir, sName))
        }
    }

    ; Returns the name stored in a record.
    static fsRecordName(poBuf, piRec, piBase) {
        iNameLen := NumGet(poBuf, piRec + piBase + 32, "ushort")
        iNameOff := NumGet(poBuf, piRec + piBase + 34, "ushort")
        return StrGet(poBuf.Ptr + piRec + iNameOff, iNameLen // 2, "UTF-16")
    }

    ; Returns the current path of a file ID, with a cache, or "".
    ;   psId    - the file ID.
    ;   poCache - Map ID => path.
    fsPathOf(psId, poCache) {
        if poCache.Has(psId)
            return poCache[psId]
        sPath := this.fsOpenPath(psId)
        poCache[psId] := sPath
        return sPath
    }

    ; Returns the current full path of a file ID (no trailing "\"), or "" when
    ; it no longer exists.
    ;   psId - the file ID (16 or 32 hex digits).
    fsOpenPath(psId) {
        oDesc := Buffer(24, 0)                     ; FILE_ID_DESCRIPTOR
        NumPut("uint", 24, oDesc, 0)
        NumPut("int", StrLen(psId) > 16 ? 2 : 0, oDesc, 4)   ; ExtendedFileIdType : FileIdType
        CWin.fHexToBytes(psId, oDesc, 8)
        ; FILE_READ_ATTRIBUTES, share all, FILE_FLAG_BACKUP_SEMANTICS (folders).
        hFile := DllCall("OpenFileById", "ptr", this.hFile, "ptr", oDesc, "uint", 0x80, "uint", 7, "ptr", 0, "uint", 0x02000000, "ptr")
        if (hFile = -1)
            return ""
        oBuf := Buffer(65536)
        iLen := DllCall("GetFinalPathNameByHandleW", "ptr", hFile, "ptr", oBuf, "uint", 32767, "uint", 0, "uint")
        DllCall("CloseHandle", "ptr", hFile)
        if (!iLen || iLen >= 32767)
            return ""
        sPath := StrGet(oBuf, iLen, "UTF-16")
        if (SubStr(sPath, 1, 4) = "\\?\")
            sPath := SubStr(sPath, 5)
        if !CWin.flHasDrivePrefix(sPath)
            return ""
        return CWin.fsNormDir(sPath)
    }

    ; Enlarges (or creates) the journal to at least piMinBytes; never reduces
    ; it. Returns "" when done, otherwise the error code.
    ;   piMinBytes - the minimum size.
    fsGrow(piMinBytes) {
        oQuery := this.foQuery()
        if (oQuery.lOk && oQuery.iMaxSize >= piMinBytes)
            return ""
        oIn := Buffer(16, 0)                       ; CREATE_USN_JOURNAL_DATA
        NumPut("int64", piMinBytes, "int64", Max(oQuery.lOk ? oQuery.iDelta : 0, piMinBytes // 8), oIn)
        iDone := 0
        if !DllCall("DeviceIoControl", "ptr", this.hFile, "uint", 0x900E7, "ptr", oIn, "uint", 16, "ptr", 0, "uint", 0, "uint*", &iDone, "ptr", 0)
            return A_LastError
        return ""
    }

    __Delete() {
        if (this.hFile != -1)
            DllCall("CloseHandle", "ptr", this.hFile)
    }
}

; ===========================================================================
;  CHelper — helper mode (elevated): answers the user-mode script
; ===========================================================================
class CHelper {
    static oVolumes := Map()       ; "C:" => CUsnVolume

    ; Runs the helper: creates the pipe and answers commands until the
    ; user-mode script is gone (no new connection within 20 s).
    ;   psClientSid - SID of the user-mode script's user.
    static fStart(psClientSid) {
        A_IconHidden := true
        if (!CWin.flRegExSafe(psClientSid) || !RegExMatch(psClientSid, "^S-1-\d+(-\d+)+$") || !A_IsAdmin)
            ExitApp(2)
        CWin.flEnablePrivilege("SeBackupPrivilege")   ; read paths of folders the account cannot list
        try
            oPipe := CPipeServer(CApp.fsPipeName(psClientSid), psClientSid)
        catch
            ExitApp(3)                                ; another helper already serves this user
        lFirst := true
        loop {
            if !oPipe.flWaitClient(lFirst ? 60000 : 20000)
                ExitApp(0)
            lFirst := false
            loop {
                try
                    sRequest := oPipe.fsRead()
                catch
                    break
                try
                    sReply := CHelper.fsHandle(sRequest)
                catch Error as oErr
                    sReply := "E`tINTERNAL`t" oErr.Message
                try
                    oPipe.fWrite(sReply)
                catch
                    break
                if (sRequest = "QUIT")
                    ExitApp(0)
            }
            oPipe.fDisconnect()
        }
    }

    ; Runs one command and returns the answer. Only these fixed commands
    ; exist; all of them only read, except GROW, which can only enlarge a
    ; journal to the size set in this file.
    ;   psRequest - the command line (fields separated by tabs).
    static fsHandle(psRequest) {
        aArgs := StrSplit(psRequest, "`t")
        switch aArgs[1] {
            case "PING", "QUIT":
                return "OK"
            case "VOLUMES":
                return CHelper.fsCmdVolumes()
            case "READ":
                return CHelper.fsCmdRead(aArgs)
            case "RESOLVE":
                return CHelper.fsCmdResolve(aArgs)
            case "GROW":
                return CHelper.fsCmdGrow(aArgs)
        }
        return "E`tUNKNOWN"
    }

    ; Returns the open volume of a drive letter (and its journal query), or ""
    ; when it cannot be opened. A stale handle (drive removed) is reopened.
    ;   psLetter - "C:".
    ;   poQuery  - receives the journal query.
    static foVolume(psLetter, &poQuery) {
        poQuery := ""
        if (StrLen(psLetter) != 2 || !CWin.flHasDrivePrefix(psLetter))
            return ""
        sKey := StrUpper(psLetter)
        loop 2 {
            if !CHelper.oVolumes.Has(sKey) {
                try
                    CHelper.oVolumes[sKey] := CUsnVolume(sKey)
                catch
                    return ""
            }
            oVol := CHelper.oVolumes[sKey]
            poQuery := oVol.foQuery()
            if (poQuery.lOk || poQuery.iErr = 1179)    ; ok, or ERROR_JOURNAL_NOT_ACTIVE
                return oVol
            CHelper.oVolumes.Delete(sKey)              ; stale: try once more with a new handle
        }
        return CHelper.oVolumes.Has(sKey) ? CHelper.oVolumes[sKey] : ""
    }

    ; VOLUMES: one line per fixed or removable drive:
    ;   V letter fileSystem state journalId first next maxSize delta driveType label
    ; state: ok, inactive (no journal), nofs (no journal possible), error<code>.
    static fsCmdVolumes() {
        sOut := ""
        iChars := DllCall("GetLogicalDriveStringsW", "uint", 0, "ptr", 0, "uint")
        oBuf := Buffer(iChars * 2 + 4, 0)
        DllCall("GetLogicalDriveStringsW", "uint", iChars, "ptr", oBuf)
        iOff := 0
        loop {
            sRoot := StrGet(oBuf.Ptr + iOff, "UTF-16")
            if (sRoot = "")
                break
            iOff += (StrLen(sRoot) + 1) * 2
            iType := DllCall("GetDriveTypeW", "str", sRoot, "uint")
            if !(iType = 2 || iType = 3)               ; removable or fixed
                continue
            oFs := Buffer(80, 0), oLabel := Buffer(530, 0)
            if !DllCall("GetVolumeInformationW", "str", sRoot, "ptr", oLabel, "uint", 261, "ptr", 0, "ptr", 0, "ptr", 0, "ptr", oFs, "uint", 40)
                continue
            sLetter := SubStr(sRoot, 1, 2), sFs := StrGet(oFs, "UTF-16"), sLabel := StrGet(oLabel, "UTF-16")
            if !(sFs = "NTFS" || sFs = "ReFS") {
                sOut .= Format("V`t{}`t{}`tnofs`t`t0`t0`t0`t0`t{}`t{}`n", sLetter, sFs, iType, sLabel)
                continue
            }
            oVol := CHelper.foVolume(sLetter, &oQuery)
            if !IsObject(oVol) {
                sOut .= Format("V`t{}`t{}`terror5`t`t0`t0`t0`t0`t{}`t{}`n", sLetter, sFs, iType, sLabel)
                continue
            }
            sState := oQuery.lOk ? "ok" : (oQuery.iErr = 1179 ? "inactive" : "error" oQuery.iErr)
            sOut .= Format("V`t{}`t{}`t{}`t{}`t{}`t{}`t{}`t{}`t{}`t{}`n", sLetter, sFs, sState, oQuery.sJid,
                oQuery.iFirst, oQuery.iNext, oQuery.iMaxSize, oQuery.iDelta, iType, sLabel)
        }
        return sOut "END"
    }

    ; READ letter journalId fromUsn maxOps minFileTime: the operations from a
    ; USN on, then a last line
    ;   N resumeUsn nextUsn more
    ; (resumeUsn: where a new helper must start so that no open rename is
    ; lost; nextUsn: where to continue with this helper; more: 1 when stopped
    ; early). Errors: E JOURNAL newId first (journal recreated), E TOOOLD
    ; newId first (entries already discarded), E INACTIVE, E NOVOLUME, E READ.
    static fsCmdRead(paArgs) {
        if (paArgs.Length < 6)
            return "E`tARGS"
        sLetter := paArgs[2], sJid := paArgs[3]
        iFrom := Integer(paArgs[4]), iMax := Integer(paArgs[5]), iMinTime := Integer(paArgs[6])
        oVol := CHelper.foVolume(sLetter, &oQuery)
        if !IsObject(oVol)
            return "E`tNOVOLUME"
        if !oQuery.lOk
            return "E`tINACTIVE`t" oQuery.iErr
        if (oQuery.sJid != sJid)
            return "E`tJOURNAL`t" oQuery.sJid "`t" oQuery.iFirst
        if (iFrom < oQuery.iFirst)
            return "E`tTOOOLD`t" oQuery.sJid "`t" oQuery.iFirst
        if (oVol.iNextUsn != iFrom)
            oVol.fReset()
        oCtx := {iMinTime: iMinTime, oPaths: Map(), aOut: [], iLastTime: 0}
        iUsn := iFrom, iMore := 0, iStart := A_TickCount
        while (iUsn < oQuery.iNext) {
            try
                iBytes := oVol.fiReadRaw(iUsn, sJid)
            catch OSError as oErr {
                oVol.fReset()
                if (oErr.Number = 1181)                    ; ERROR_JOURNAL_ENTRY_DELETED
                    return "E`tTOOOLD`t" oQuery.sJid "`t" oVol.foQuery().iFirst
                return "E`tREAD`t" oErr.Number
            }
            iNextRead := NumGet(oVol.oReadBuf, 0, "int64")
            if (iBytes > 8)
                oVol.fParse(iBytes, oCtx)
            if (iNextRead <= iUsn)
                break
            iUsn := iNextRead
            if (oCtx.aOut.Length >= iMax || A_TickCount - iStart > 2000) {
                iMore := (iUsn < oQuery.iNext) ? 1 : 0
                break
            }
        }
        oVol.iNextUsn := iUsn
        ; Renames still open for more than an hour are given up.
        iResume := iUsn
        for sFid, oOld in oVol.oRenames.Clone() {
            if (oCtx.iLastTime && oCtx.iLastTime - oOld.iTime > 36000000000)
                oVol.oRenames.Delete(sFid)
            else
                iResume := Min(iResume, oOld.iUsn)
        }
        sOut := ""
        for sLine in oCtx.aOut
            sOut .= sLine "`n"
        return sOut "N`t" iResume "`t" iUsn "`t" iMore
    }

    ; RESOLVE letter|journalId id id ...: the current path of each file ID:
    ;   P id path        (path empty when it no longer exists)
    static fsCmdResolve(paArgs) {
        if (paArgs.Length < 2)
            return "E`tARGS"
        aKey := StrSplit(paArgs[2], "|")
        oVol := CHelper.foVolume(aKey[1], &oQuery)
        if !IsObject(oVol) || !oQuery.lOk
            return "E`tNOVOLUME"
        if (aKey.Length >= 2 && aKey[2] != "" && aKey[2] != oQuery.sJid)
            return "E`tJOURNAL"                           ; another volume now has this letter
        sOut := ""
        loop paArgs.Length - 2 {
            sId := paArgs[A_Index + 2]
            if (CWin.flRegExSafe(sId) && RegExMatch(sId, "^[0-9A-F]{16}([0-9A-F]{16})?$"))
                sOut .= "P`t" sId "`t" oVol.fsOpenPath(sId) "`n"
        }
        return sOut "END"
    }

    ; GROW letter: enlarges the journal to iJournalMinMb (set in this file);
    ; never reduces it. Answers OK oldSize newSize, or E GROW code.
    static fsCmdGrow(paArgs) {
        global iJournalMinMb
        if (paArgs.Length < 2)
            return "E`tARGS"
        oVol := CHelper.foVolume(paArgs[2], &oQuery)
        if !IsObject(oVol)
            return "E`tNOVOLUME"
        iOld := oQuery.lOk ? oQuery.iMaxSize : 0
        sErr := oVol.fsGrow(iJournalMinMb * 1048576)
        if (sErr != "")
            return "E`tGROW`t" sErr
        return "OK`t" iOld "`t" oVol.foQuery().iMaxSize
    }
}

; ===========================================================================
;  CHelperLink — user mode: starts the helper and talks to it
; ===========================================================================
class CHelperLink {
    static oPipe := ""             ; CPipeClient while connected
    static oVolumes := Map()       ; "C:" => {sLetter, sFs, sState, sJid, iFirst, iNext, iMaxSize, iDelta, iType, sLabel}
    static lNotifiedDown := false  ; the "helper stopped" balloon was shown

    ; Tells whether the helper is connected.
    static flIsUp() => IsObject(CHelperLink.oPipe)

    ; Connects to the helper; when it is not running and plLaunch is true,
    ; starts it (scheduled task or UAC prompt). Returns true when connected.
    ;   plLaunch - start the helper when needed.
    static flConnect(plLaunch) {
        if CHelperLink.flIsUp()
            return true
        oPipe := CPipeClient(CApp.sPipeName)
        if !oPipe.flOpen(300) {
            if (!plLaunch || !CHelperLink.flLaunch())
                return false
            if !oPipe.flOpen(20000)
                return false
        }
        ; The pipe must belong to this script's interpreter, not to an impostor.
        sImage := CWin.fsProcessImagePath(oPipe.fiServerPid())
        if (sImage = "" || StrLower(sImage) != StrLower(CApp.fsHelperExe())) {
            oPipe.fClose()
            CUi.fMessage(CLang.fsT("helperImpostor", sImage = "" ? "?" : sImage), 0x30)
            return false
        }
        CHelperLink.oPipe := oPipe
        try
            CHelperLink.fRefreshVolumes()
        catch
            return false
        CHelperLink.lNotifiedDown := false
        CJournalSync.fOnNewHelper()
        CApp.fUpdateTray()
        return true
    }

    ; Starts the helper: through the scheduled task when it exists and points
    ; to this script, otherwise with the UAC prompt. Returns false when the
    ; prompt was declined.
    static flLaunch() {
        if CTask.flRunIfValid()
            return true
        try
            Run("*RunAs " CApp.fsHelperCommand())
        catch
            return false
        return true
    }

    ; Sends a command to the helper and returns the answer. Throws when the
    ; helper is not running or stops (the tray shows it).
    ;   psText - the command.
    static fsRequest(psText) {
        if !CHelperLink.flIsUp()
            throw Error("helper not running")
        try
            return CHelperLink.oPipe.fsRequest(psText)
        catch Error as oErr {
            CHelperLink.fMarkDown()
            throw oErr
        }
    }

    ; Marks the helper as stopped and tells it once in a balloon.
    static fMarkDown() {
        if IsObject(CHelperLink.oPipe)
            CHelperLink.oPipe.fClose()
        CHelperLink.oPipe := ""
        CApp.fUpdateTray()
        if !CHelperLink.lNotifiedDown {
            CHelperLink.lNotifiedDown := true
            TrayTip(CLang.fsT("helperStopped"), CLang.fsT("appTitle"), 0x12)
        }
    }

    ; Reads the list of volumes and their journals from the helper.
    static fRefreshVolumes() {
        sReply := CHelperLink.fsRequest("VOLUMES")
        oVolumes := Map()
        for sLine in StrSplit(sReply, "`n") {
            aF := StrSplit(sLine, "`t")
            if (aF[1] != "V" || aF.Length < 11)
                continue
            oVolumes[StrUpper(aF[2])] := {sLetter: StrUpper(aF[2]), sFs: aF[3], sState: aF[4], sJid: aF[5],
                iFirst: Integer(aF[6]), iNext: Integer(aF[7]), iMaxSize: Integer(aF[8]), iDelta: Integer(aF[9]),
                iType: Integer(aF[10]), sLabel: aF[11]}
        }
        CHelperLink.oVolumes := oVolumes
    }

    ; Tells whether a drive's operations come from its journal (helper up and
    ; journal active); otherwise the folder watching is the source.
    ;   psVolume - "C:" (or a share, which never has a journal here).
    static flHasJournal(psVolume) {
        return CHelperLink.flIsUp() && CHelperLink.oVolumes.Has(psVolume)
            && CHelperLink.oVolumes[psVolume].sState = "ok"
    }

    ; Returns a comma list of the drives whose journal is read ("C: D:").
    static fsJournalDrives() {
        sList := ""
        for sLetter, oVol in CHelperLink.oVolumes
            if (oVol.sState = "ok")
                sList .= (sList = "" ? "" : " ") sLetter
        return sList = "" ? "-" : sList
    }

    ; Asks the helper for the current path of file IDs. Throws when the
    ; helper is not running.
    ; Returns Map "volumeKey#id" => path ("" when the item no longer exists).
    ;   poRequest - Map volumeKey ("C:|journalId") => Map(id => 1).
    static foResolve(poRequest) {
        oOut := Map()
        for sVolKey, oIds in poRequest {
            sLine := "RESOLVE`t" sVolKey
            for sId in oIds
                sLine .= "`t" sId
            sReply := CHelperLink.fsRequest(sLine)
            for sReplyLine in StrSplit(sReply, "`n") {
                aF := StrSplit(sReplyLine, "`t")
                if (aF[1] = "P" && aF.Length >= 3)
                    oOut[sVolKey "#" aF[2]] := aF[3]
            }
            for sId in oIds                     ; volume gone or replaced: the items are missing
                if !oOut.Has(sVolKey "#" sId)
                    oOut[sVolKey "#" sId] := ""
        }
        return oOut
    }
}

; ===========================================================================
;  CTask — optional scheduled task that starts the helper without UAC prompt
; ===========================================================================
class CTask {
    static lStaleWarned := false

    ; Returns the task name (one per Windows user).
    static fsName() => "ExplorerUndoHistory helper - " A_UserName

    ; Returns the registered task, or "" when there is none.
    static foGet() {
        try {
            oService := ComObject("Schedule.Service")
            oService.Connect()
            return oService.GetFolder("\").GetTask(CTask.fsName())
        }
        return ""
    }

    ; Tells whether the task starts this script file for this user.
    ;   poTask - the registered task.
    static flIsValid(poTask) {
        try {
            oAction := poTask.Definition.Actions.Item(1)
            if (StrLower(Trim(oAction.Path, '"')) != StrLower(CApp.fsHelperExe()))
                return false
            if !InStr(oAction.Arguments, CApp.sSid)
                return false
            return A_IsCompiled || InStr(oAction.Arguments, A_ScriptFullPath) ? true : false
        }
        return false
    }

    ; Starts the helper through the task when the task exists and is valid.
    ; Returns true when it was started.
    static flRunIfValid() {
        oTask := CTask.foGet()
        if !IsObject(oTask)
            return false
        if !CTask.flIsValid(oTask) {
            if !CTask.lStaleWarned {
                CTask.lStaleWarned := true
                TrayTip(CLang.fsT("taskStale"), CLang.fsT("appTitle"), 0x12)
            }
            return false
        }
        try
            iExit := RunWait('"' A_WinDir '\System32\schtasks.exe" /Run /TN "' CTask.fsName() '"', , "Hide")
        catch
            return false
        return iExit = 0
    }

    ; Creates (or replaces) the task, with one UAC prompt. Returns "" when
    ; done, otherwise the exit code or "cancelled".
    static fsCreate() {
        sFile := A_Temp "\ExplorerUndoHistory-task.xml"
        try FileDelete(sFile)
        FileAppend(CTask.fsXml(), sFile, "UTF-16")
        try
            iExit := RunWait('*RunAs "' A_WinDir '\System32\schtasks.exe" /Create /TN "' CTask.fsName() '" /XML "' sFile '" /F', , "Hide")
        catch
            iExit := "cancelled"
        try FileDelete(sFile)
        return iExit = 0 ? "" : iExit
    }

    ; Removes the task, with one UAC prompt. Returns true when removed.
    static flDelete() {
        try
            iExit := RunWait('*RunAs "' A_WinDir '\System32\schtasks.exe" /Delete /TN "' CTask.fsName() '" /F', , "Hide")
        catch
            return false
        return iExit = 0
    }

    ; Returns the task definition: no trigger (only started on demand), run
    ; with the highest privileges of this user, only while logged on.
    static fsXml() {
        sArguments := (A_IsCompiled ? "" : '"' A_ScriptFullPath '" ') "/helper " CApp.sSid
        return '<?xml version="1.0" encoding="UTF-16"?>`n'
            . '<Task version="1.2" xmlns="http://schemas.microsoft.com/windows/2004/02/mit/task">`n'
            . '  <RegistrationInfo><Description>Starts the elevated helper of ExplorerUndoHistory on demand (no trigger).</Description></RegistrationInfo>`n'
            . '  <Principals><Principal id="Author"><UserId>' CApp.sSid '</UserId><LogonType>InteractiveToken</LogonType><RunLevel>HighestAvailable</RunLevel></Principal></Principals>`n'
            . '  <Settings><MultipleInstancesPolicy>IgnoreNew</MultipleInstancesPolicy><DisallowStartIfOnBatteries>false</DisallowStartIfOnBatteries>'
            . '<StopIfGoingOnBatteries>false</StopIfGoingOnBatteries><AllowHardTerminate>true</AllowHardTerminate><StartWhenAvailable>false</StartWhenAvailable>'
            . '<AllowStartOnDemand>true</AllowStartOnDemand><Enabled>true</Enabled><Hidden>false</Hidden><ExecutionTimeLimit>PT0S</ExecutionTimeLimit><Priority>7</Priority></Settings>`n'
            . '  <Actions Context="Author"><Exec><Command>' CTask.fsXmlText(CApp.fsHelperExe()) '</Command><Arguments>' CTask.fsXmlText(sArguments) '</Arguments></Exec></Actions>`n'
            . '</Task>`n'
    }

    ; Escapes a text for XML.
    static fsXmlText(psText) {
        return StrReplace(StrReplace(StrReplace(StrReplace(psText, "&", "&amp;"), "<", "&lt;"), ">", "&gt;"), '"', "&quot;")
    }
}

; ===========================================================================
;  CJournalSync — user mode: reads the new journal entries through the helper
; ===========================================================================
class CJournalSync {
    static oPos := Map()           ; "C:" => {sJid, iNext (this helper), iResume (saved, safe for a new helper)}
    static lFirstReadNoted := false

    ; A new helper knows nothing of the old one's pending renames: start again
    ; from the safe positions (operations read twice are dropped by CHistory).
    static fOnNewHelper() {
        for sLetter, oPos in CJournalSync.oPos
            oPos.iNext := oPos.iResume
    }

    ; Returns the read position of a volume, from the INI the first time.
    ;   psLetter - "C:".
    ;   poVol    - the volume from CHelperLink.oVolumes.
    static foPosition(psLetter, poVol) {
        if (CJournalSync.oPos.Has(psLetter) && CJournalSync.oPos[psLetter].sJid = poVol.sJid)
            return CJournalSync.oPos[psLetter]
        sSaved := IniRead(CStore.sIniFile, "Journal", psLetter, "")
        aSaved := StrSplit(sSaved, "|")
        if (aSaved.Length = 2 && aSaved[1] = poVol.sJid && IsInteger(aSaved[2]) && Integer(aSaved[2]) >= poVol.iFirst) {
            oPos := {sJid: poVol.sJid, iNext: Integer(aSaved[2]), iResume: Integer(aSaved[2])}
        } else {
            if (sSaved != "")
                CApp.fNotify(CLang.fsT("journalGap", psLetter))
            else if !CJournalSync.lFirstReadNoted {
                CJournalSync.lFirstReadNoted := true
                CApp.fNotify(CLang.fsT("firstRead"))
            }
            oPos := {sJid: poVol.sJid, iNext: poVol.iFirst, iResume: poVol.iFirst}
        }
        CJournalSync.oPos[psLetter] := oPos
        return oPos
    }

    ; Reads the new entries of every journal. Throws when the helper stops.
    ; Returns {aOps, lMore} (lMore: there is still more to read).
    static foSync() {
        global iHistoryDays
        aOps := [], lMore := false
        iMinTime := CWin.fiNowFileTime() - iHistoryDays * 864000000000
        for sLetter, oVol in CHelperLink.oVolumes.Clone() {
            if (oVol.sState != "ok")
                continue
            oPos := CJournalSync.foPosition(sLetter, oVol)
            loop 10 {
                sVolKey := sLetter "|" oPos.sJid
                sReply := CHelperLink.fsRequest(Format("READ`t{}`t{}`t{}`t{}`t{}", sLetter, oPos.sJid, oPos.iNext, 5000, iMinTime))
                aLines := StrSplit(sReply, "`n")
                aLast := StrSplit(aLines[aLines.Length], "`t")
                if (aLast[1] = "E") {
                    if (aLast.Length >= 4 && (aLast[2] = "JOURNAL" || aLast[2] = "TOOOLD")) {
                        ; Journal recreated or entries discarded: continue from its start.
                        CApp.fNotify(CLang.fsT("journalGap", sLetter))
                        oVol.sJid := aLast[3]
                        oPos.sJid := aLast[3], oPos.iNext := Integer(aLast[4]), oPos.iResume := oPos.iNext
                        continue
                    }
                    break                               ; not readable now
                }
                for sLine in aLines {
                    oOp := CJournalSync.foParseLine(sLine, sVolKey)
                    if IsObject(oOp)
                        aOps.Push(oOp)
                }
                if (aLast[1] = "N" && aLast.Length >= 4) {
                    oPos.iResume := Integer(aLast[2]), oPos.iNext := Integer(aLast[3])
                    if (aLast[4] = "1") {
                        if (A_Index = 10)
                            lMore := true
                        continue
                    }
                }
                break
            }
        }
        return {aOps: aOps, lMore: lMore}
    }

    ; Turns one line of a READ answer into an operation, or "".
    ;   psLine   - the line.
    ;   psVolKey - "C:|journalId".
    static foParseLine(psLine, psVolKey) {
        aF := StrSplit(psLine, "`t")
        if (aF[1] == "R" && aF.Length >= 11)
            return {sKind: "R", sSource: "J", iUsn: Integer(aF[2]), iTime: Integer(aF[3]), sFid: aF[4], sFidVol: psVolKey,
                lDir: aF[5] = "1", sOldVol: psVolKey, sOldPid: aF[6], sOldDir: aF[7], sOldName: aF[8],
                sNewVol: psVolKey, sNewPid: aF[9], sNewDir: aF[10], sNewName: aF[11]}
        if ((aF[1] == "C" || aF[1] == "D") && aF.Length >= 8)
            return {sKind: aF[1], sSource: "J", iUsn: Integer(aF[2]), iTime: Integer(aF[3]), sFid: aF[4],
                lDir: aF[5] = "1", sVol: psVolKey, sPid: aF[6], sDir: aF[7], sName: aF[8]}
        return ""
    }
}

; ===========================================================================
;  CHistory — operations grouped into batches
; ===========================================================================
;  An item (one renamed/moved file or folder) has: sType (rename, move,
;  xmove, recycle), sSource (J journal, W folder watching), iUsn, iTime
;  (FILETIME), sFid + sFidVol (its file ID and the volume it belongs to),
;  lDir, sOldVol/sOldPid/sOldDir/sOldName, sNewVol/sNewPid/sNewDir/sNewName
;  (volume key "C:|journalId", parent folder ID, parent path, name) and
;  lUndone. A batch: {iId, sType, sSource, sKey, iTime, iLastTime, aItems}.
class CHistory {
    static aBatches := []          ; oldest first
    static oSeen := Map()          ; journal operations already taken ("C:|jid:usn")
    static aCreates := []          ; created items not matched yet (moves to another drive)
    static aDeletes := []          ; deleted items not matched yet
    static iNextId := 1

    ; Adds operations (from the journal or the folder watching). Returns true
    ; when the list changed.
    ;   paOps - operations: R (rename/move), C (created), D (deleted).
    static flAddOps(paOps) {
        lChanged := false
        for oOp in CHistory.faSortByTime(paOps) {
            if (oOp.sKind = "C") {
                CHistory.aCreates.Push(oOp)
                continue
            }
            if (oOp.sKind = "D") {
                oMatched := CHistory.foMatchCrossDrive(oOp)
                if !IsObject(oMatched) {
                    oOp.iTick := A_TickCount
                    CHistory.aDeletes.Push(oOp)
                    continue
                }
                oOp := oMatched
            }
            if CHistory.flAddOp(oOp)
                lChanged := true
        }
        ; Deletes read earlier: the copy on the other drive may have arrived now.
        iIndex := 1
        while (iIndex <= CHistory.aDeletes.Length) {
            oDel := CHistory.aDeletes[iIndex]
            if (A_TickCount - oDel.iTick > 60000) {
                CHistory.aDeletes.RemoveAt(iIndex)
                continue
            }
            oMatched := CHistory.foMatchCrossDrive(oDel)
            if IsObject(oMatched) {
                CHistory.aDeletes.RemoveAt(iIndex)
                if CHistory.flAddOp(oMatched)
                    lChanged := true
                continue
            }
            iIndex++
        }
        ; Created items wait two hours for their delete (a long copy).
        iOldest := CWin.fiNowFileTime() - 72000000000
        while (CHistory.aCreates.Length && (CHistory.aCreates[1].iTime < iOldest || CHistory.aCreates.Length > 20000))
            CHistory.aCreates.RemoveAt(1)
        if lChanged
            CStore.fMarkDirty()
        return lChanged
    }

    ; Adds one rename/move to the latest matching batch or to a new one.
    ; Returns true when it was added.
    ;   poOp - the operation (becomes the item).
    static flAddOp(poOp) {
        global iBatchGapSeconds
        if (poOp.sSource = "J") {
            sSeenKey := poOp.sOldVol ":" poOp.iUsn
            if CHistory.oSeen.Has(sSeenKey)
                return false
            CHistory.oSeen[sSeenKey] := 1
        }
        if CSelfOps.flConsume(poOp)
            return false
        sType := CHistory.fsClassify(poOp)
        if (sType = "")
            return false
        if (poOp.sSource = "W") {
            if (CWin.flIsExcludedName(poOp.sOldName) || CWin.flIsExcludedName(poOp.sNewName))
                return false
            if (CWin.flIsExcludedPath(CWin.fsJoin(poOp.sOldDir, poOp.sOldName)) && CWin.flIsExcludedPath(CWin.fsJoin(poOp.sNewDir, poOp.sNewName)))
                return false
        } else
            CHistory.fDropWatchDuplicate(poOp)
        poOp.sType := sType
        poOp.lUndone := false
        sKey := CHistory.fsBatchKey(poOp)
        iGap := iBatchGapSeconds * 10000000
        iCount := CHistory.aBatches.Length
        loop Min(3, iCount) {
            oBatch := CHistory.aBatches[iCount - A_Index + 1]
            if (oBatch.sKey == sKey && !CHistory.fiCountUndone(oBatch)
                && poOp.iTime - oBatch.iLastTime <= iGap && oBatch.iTime - poOp.iTime <= iGap) {
                oBatch.aItems.Push(poOp)
                oBatch.iLastTime := Max(oBatch.iLastTime, poOp.iTime)
                oBatch.iTime := Min(oBatch.iTime, poOp.iTime)
                return true
            }
        }
        oBatch := {iId: CHistory.iNextId, sType: sType, sSource: poOp.sSource, sKey: sKey,
            iTime: poOp.iTime, iLastTime: poOp.iTime, aItems: [poOp]}
        CHistory.iNextId += 1
        CHistory.fInsertBatch(oBatch)
        return true
    }

    ; Returns the type of a rename/move: rename, move, xmove, recycle, or ""
    ; when it is not listed (taken out of the Recycle Bin, internal moves).
    static fsClassify(poOp) {
        if CWin.flIsRecycleDir(poOp.sOldDir)
            return ""
        if CWin.flIsRecycleDir(poOp.sNewDir)
            return (poOp.sKind = "X") ? "" : "recycle"
        if (poOp.sKind = "X")
            return "xmove"
        if (poOp.sSource = "J" ? poOp.sOldPid == poOp.sNewPid : poOp.sOldDir = poOp.sNewDir)
            return "rename"
        return "move"
    }

    ; Returns the key that items of one batch share: type, folder, source.
    static fsBatchKey(poItem) {
        switch poItem.sType {
            case "rename":
                sFolder := poItem.sOldDir
            case "recycle":
                sFolder := ""
            default:
                sFolder := poItem.sNewDir
        }
        return poItem.sType "|" StrLower(sFolder) "|" poItem.sSource
    }

    ; Returns how many items of a batch are undone.
    static fiCountUndone(poBatch) {
        iCount := 0
        for oItem in poBatch.aItems
            if oItem.lUndone
                iCount += 1
        return iCount
    }

    ; Inserts a batch keeping the list in time order.
    static fInsertBatch(poBatch) {
        iIndex := CHistory.aBatches.Length
        while (iIndex >= 1 && CHistory.aBatches[iIndex].iTime > poBatch.iTime)
            iIndex -= 1
        CHistory.aBatches.InsertAt(iIndex + 1, poBatch)
    }

    ; Matches a delete with a create of the same name and kind on another
    ; drive, made before it (a move to another drive is a copy plus a delete).
    ; Returns the move (sKind "X"), or "".
    ;   poDel - the delete.
    static foMatchCrossDrive(poDel) {
        iIndex := CHistory.aCreates.Length
        while (iIndex >= 1) {
            oCreate := CHistory.aCreates[iIndex]
            if (oCreate.sVol != poDel.sVol && oCreate.lDir = poDel.lDir && oCreate.sName = poDel.sName
                && oCreate.iTime <= poDel.iTime + 50000000 && oCreate.iTime >= poDel.iTime - 72000000000) {
                CHistory.aCreates.RemoveAt(iIndex)
                return {sKind: "X", sSource: "J", iUsn: poDel.iUsn, iTime: poDel.iTime,
                    sFid: oCreate.sFid, sFidVol: oCreate.sVol, lDir: oCreate.lDir,
                    sOldVol: poDel.sVol, sOldPid: poDel.sPid, sOldDir: poDel.sDir, sOldName: poDel.sName,
                    sNewVol: oCreate.sVol, sNewPid: oCreate.sPid, sNewDir: oCreate.sDir, sNewName: oCreate.sName}
            }
            iIndex -= 1
        }
        return ""
    }

    ; When the journal brings an operation that the folder watching already
    ; listed (helper was down for a moment), the watched copy is removed.
    ;   poOp - the journal operation.
    static fDropWatchDuplicate(poOp) {
        sOld := StrLower(CWin.fsJoin(poOp.sOldDir, poOp.sOldName))
        sNew := StrLower(CWin.fsJoin(poOp.sNewDir, poOp.sNewName))
        iIndex := CHistory.aBatches.Length
        loop Min(20, iIndex) {
            oBatch := CHistory.aBatches[iIndex]
            if (oBatch.sSource = "W") {
                for iItem, oItem in oBatch.aItems {
                    if (Abs(oItem.iTime - poOp.iTime) < 6000000000
                        && StrLower(CWin.fsJoin(oItem.sOldDir, oItem.sOldName)) == sOld
                        && StrLower(CWin.fsJoin(oItem.sNewDir, oItem.sNewName)) == sNew) {
                        oBatch.aItems.RemoveAt(iItem)
                        if !oBatch.aItems.Length
                            CHistory.aBatches.RemoveAt(iIndex)
                        return
                    }
                }
            }
            iIndex -= 1
        }
    }

    ; Returns the newest later batch (not undone) that moved the same item
    ; again, or "".
    ;   poBatch - the batch of the item.
    ;   poItem  - the item.
    static foLaterChange(poBatch, poItem) {
        if (poItem.sFid = "")
            return ""
        oFound := ""
        lAfter := false
        for oBatch in CHistory.aBatches {
            if (oBatch = poBatch) {
                lAfter := true
                continue
            }
            if !lAfter
                continue
            for oItem in oBatch.aItems
                if (!oItem.lUndone && oItem.sFid = poItem.sFid
                    && StrSplit(oItem.sOldVol, "|")[1] = StrSplit(poItem.sFidVol, "|")[1])
                    oFound := oBatch
        }
        return oFound
    }

    ; Drops batches older than iHistoryDays and beyond iMaxBatches.
    static fPrune() {
        global iHistoryDays, iMaxBatches
        iOldest := CWin.fiNowFileTime() - iHistoryDays * 864000000000
        while (CHistory.aBatches.Length && (CHistory.aBatches[1].iLastTime < iOldest || CHistory.aBatches.Length > iMaxBatches))
            CHistory.aBatches.RemoveAt(1)
    }

    ; Returns the operations sorted by time (stable merge sort).
    ;   paOps - the operations.
    static faSortByTime(paOps) {
        if (paOps.Length < 2)
            return paOps
        iMid := paOps.Length // 2
        aLeft := [], aRight := []
        loop iMid
            aLeft.Push(paOps[A_Index])
        loop paOps.Length - iMid
            aRight.Push(paOps[iMid + A_Index])
        aLeft := CHistory.faSortByTime(aLeft)
        aRight := CHistory.faSortByTime(aRight)
        aOut := []
        iL := 1, iR := 1
        while (iL <= aLeft.Length && iR <= aRight.Length) {
            if (aRight[iR].iTime < aLeft[iL].iTime)
                aOut.Push(aRight[iR++])
            else
                aOut.Push(aLeft[iL++])
        }
        while (iL <= aLeft.Length)
            aOut.Push(aLeft[iL++])
        while (iR <= aRight.Length)
            aOut.Push(aRight[iR++])
        return aOut
    }
}

; ===========================================================================
;  CSelfOps — the script's own undo/redo moves, so they are not listed again
; ===========================================================================
class CSelfOps {
    static aExpected := []         ; {sOld, sNew ("" = into the Recycle Bin), oItem, sMode, iUntil}

    ; Registers a move the script is about to make. Returns the entry.
    ;   psOld  - current full path of the item.
    ;   psNew  - full path it goes to ("" = Recycle Bin).
    ;   poItem - the history item.
    ;   psMode - "undo" or "redo".
    static foExpect(psOld, psNew, poItem, psMode) {
        oEntry := {sOld: StrLower(psOld), sNew: StrLower(psNew), oItem: poItem, sMode: psMode, iUntil: A_TickCount + 1800000}
        CSelfOps.aExpected.Push(oEntry)
        return oEntry
    }

    ; Removes an entry (the move did not happen).
    static fForget(poEntry) {
        for iIndex, oEntry in CSelfOps.aExpected
            if (oEntry = poEntry) {
                CSelfOps.aExpected.RemoveAt(iIndex)
                return
            }
    }

    ; When an operation is one of the script's own moves, updates the item
    ; (its file ID can change on another drive; a redo to the Recycle Bin
    ; gets a new name there) and returns true.
    ;   poOp - the operation read from the journal or the folder watching.
    static flConsume(poOp) {
        sOld := StrLower(CWin.fsJoin(poOp.sOldDir, poOp.sOldName))
        sNew := StrLower(CWin.fsJoin(poOp.sNewDir, poOp.sNewName))
        iIndex := 1
        while (iIndex <= CSelfOps.aExpected.Length) {
            oEntry := CSelfOps.aExpected[iIndex]
            if (A_TickCount > oEntry.iUntil) {
                CSelfOps.aExpected.RemoveAt(iIndex)
                continue
            }
            if (oEntry.sOld == sOld && (oEntry.sNew = "" ? CWin.flIsRecycleDir(poOp.sNewDir) : oEntry.sNew == sNew)) {
                CSelfOps.aExpected.RemoveAt(iIndex)
                oItem := oEntry.oItem
                if (poOp.sSource = "J") {
                    oItem.sFid := poOp.sFid
                    oItem.sFidVol := poOp.sNewVol
                }
                if (oEntry.sMode = "redo" && oItem.sType = "recycle") {
                    oItem.sNewVol := poOp.sNewVol, oItem.sNewPid := poOp.sNewPid
                    oItem.sNewDir := poOp.sNewDir, oItem.sNewName := poOp.sNewName
                }
                CStore.fMarkDirty()
                return true
            }
            iIndex += 1
        }
        return false
    }
}

; ===========================================================================
;  CDirWatch — ReadDirectoryChangesW on the folders open in Explorer
; ===========================================================================
;  On drives with a journal a change only makes the script read the journal
;  at once; on the others (and while the helper is down) the changes
;  themselves become operations: a rename inside a folder, or a removal and
;  an addition of the same name in two watched folders (a move).
class CDirWatch {
    static oWatches := Map()       ; lower-case folder => {sPath, h, oOv, oBuf, hNotify}
    static aAdds := []             ; {sDir, sName, iTick} not paired yet
    static aRemoves := []
    static oOldNames := Map()      ; folder => old name of a rename in progress
    static oCooldown := Map()      ; drive => tick until which it is not watched (being removed)

    ; Watches exactly the given folders (opens new ones, closes the others).
    ;   paFolders - folder paths.
    static fUpdate(paFolders) {
        oWanted := Map()
        for sPath in paFolders {
            sPath := CWin.fsNormDir(sPath)
            sVol := CWin.fsVolumeOf(sPath)
            if (CDirWatch.oCooldown.Has(sVol) && A_TickCount < CDirWatch.oCooldown[sVol])
                continue
            oWanted[StrLower(sPath)] := sPath
        }
        for sKey in CDirWatch.oWatches.Clone()
            if !oWanted.Has(sKey)
                CDirWatch.fClose(sKey, true)
        for sKey, sPath in oWanted
            if !CDirWatch.oWatches.Has(sKey)
                CDirWatch.fOpen(sKey, sPath)
    }

    ; Starts watching a folder.
    ;   psKey  - lower-case path.
    ;   psPath - the path.
    static fOpen(psKey, psPath) {
        ; FILE_LIST_DIRECTORY, share all, BACKUP_SEMANTICS | OVERLAPPED.
        hDir := DllCall("CreateFileW", "str", CWin.fsDirPath(psPath), "uint", 1, "uint", 7, "ptr", 0, "uint", 3, "uint", 0x42000000, "ptr", 0, "ptr")
        if (hDir = -1)
            return
        oWatch := {sPath: psPath, h: hDir, oOv: COverlapped(), oBuf: Buffer(65536), hNotify: 0}
        ; Be told when the drive is about to be removed, to let it go.
        oFilter := Buffer(A_PtrSize = 8 ? 56 : 44, 0)     ; DEV_BROADCAST_HANDLE
        NumPut("uint", oFilter.Size, oFilter, 0)
        NumPut("uint", 6, oFilter, 4)                     ; DBT_DEVTYP_HANDLE
        NumPut("ptr", hDir, oFilter, A_PtrSize = 8 ? 16 : 12)
        oWatch.hNotify := DllCall("RegisterDeviceNotificationW", "ptr", CApp.hMain, "ptr", oFilter, "uint", 0, "ptr")
        if !CDirWatch.flIssue(oWatch) {
            CDirWatch.fRelease(oWatch, false)
            return
        }
        CDirWatch.oWatches[psKey] := oWatch
    }

    ; Starts the next asynchronous read of changes. Returns false on error.
    static flIssue(poWatch) {
        poWatch.oOv.fReset()
        ; Not the subtree; FILE_NOTIFY_CHANGE_FILE_NAME | FILE_NOTIFY_CHANGE_DIR_NAME.
        return DllCall("ReadDirectoryChangesW", "ptr", poWatch.hFile, "ptr", poWatch.oBuf, "uint", poWatch.oBuf.Size,
            "int", 0, "uint", 0x3, "ptr", 0, "ptr", poWatch.oOv, "ptr", 0) ? true : false
    }

    ; Stops watching a folder.
    ;   psKey     - lower-case path.
    ;   plPending - a read is pending and must be cancelled first.
    static fClose(psKey, plPending) {
        if CDirWatch.oWatches.Has(psKey)
            CDirWatch.fRelease(CDirWatch.oWatches.Delete(psKey), plPending)
    }

    ; Frees the handles of a watch.
    static fRelease(poWatch, plPending) {
        if poWatch.hNotify
            DllCall("UnregisterDeviceNotification", "ptr", poWatch.hNotify)
        if plPending {
            DllCall("CancelIoEx", "ptr", poWatch.hFile, "ptr", poWatch.oOv)
            iDone := 0
            DllCall("GetOverlappedResult", "ptr", poWatch.hFile, "ptr", poWatch.oOv, "uint*", &iDone, "int", 1)
        }
        DllCall("CloseHandle", "ptr", poWatch.hFile)
    }

    ; Stops every watch (exit).
    static fCloseAll() {
        for sKey in CDirWatch.oWatches.Clone()
            CDirWatch.fClose(sKey, true)
    }

    ; Timer: collects finished reads, starts the next ones, pairs moves.
    static fPoll() {
        for sKey, oWatch in CDirWatch.oWatches.Clone() {
            if !oWatch.oOv.flIsDone()
                continue
            iBytes := 0
            if !DllCall("GetOverlappedResult", "ptr", oWatch.hFile, "ptr", oWatch.oOv, "uint*", &iBytes, "int", 0) {
                CDirWatch.fClose(sKey, false)           ; folder gone or drive removed
                continue
            }
            if CHelperLink.flHasJournal(CWin.fsVolumeOf(oWatch.sPath))
                CApp.fRequestSync()
            else if iBytes
                CDirWatch.fParse(oWatch, iBytes)
            if !CDirWatch.flIssue(oWatch)
                CDirWatch.fClose(sKey, false)
        }
        CDirWatch.fPairMoves()
    }

    ; Reads the FILE_NOTIFY_INFORMATION records of a watch.
    static fParse(poWatch, piBytes) {
        sKey := StrLower(poWatch.sPath)
        iOff := 0
        loop {
            iNext := NumGet(poWatch.oBuf, iOff, "uint")
            iAction := NumGet(poWatch.oBuf, iOff + 4, "uint")
            iLen := NumGet(poWatch.oBuf, iOff + 8, "uint")
            sName := StrGet(poWatch.oBuf.Ptr + iOff + 12, iLen // 2, "UTF-16")
            switch iAction {
                case 1:                                 ; added
                    CDirWatch.aAdds.Push({sDir: poWatch.sPath, sName: sName, iTick: A_TickCount})
                case 2:                                 ; removed
                    CDirWatch.aRemoves.Push({sDir: poWatch.sPath, sName: sName, iTick: A_TickCount})
                case 4:                                 ; renamed, old name
                    CDirWatch.oOldNames[sKey] := sName
                case 5:                                 ; renamed, new name
                    if CDirWatch.oOldNames.Has(sKey)
                        CDirWatch.fEmit(poWatch.sPath, CDirWatch.oOldNames.Delete(sKey), poWatch.sPath, sName)
            }
            if (!iNext || iOff + iNext >= piBytes)
                break
            iOff += iNext
        }
    }

    ; Pairs a removal and an addition of the same name in two watched folders
    ; within 3 seconds (a move); the rest is dropped after 3 seconds.
    static fPairMoves() {
        iR := 1
        while (iR <= CDirWatch.aRemoves.Length) {
            oRemove := CDirWatch.aRemoves[iR]
            lPaired := false
            for iA, oAdd in CDirWatch.aAdds {
                if (oAdd.sName = oRemove.sName && oAdd.sDir != oRemove.sDir && Abs(oAdd.iTick - oRemove.iTick) <= 3000) {
                    CDirWatch.aAdds.RemoveAt(iA)
                    CDirWatch.fEmit(oRemove.sDir, oRemove.sName, oAdd.sDir, oAdd.sName)
                    lPaired := true
                    break
                }
            }
            if (lPaired || A_TickCount - oRemove.iTick > 3000)
                CDirWatch.aRemoves.RemoveAt(iR)
            else
                iR += 1
        }
        while (CDirWatch.aAdds.Length && A_TickCount - CDirWatch.aAdds[1].iTick > 3000)
            CDirWatch.aAdds.RemoveAt(1)
    }

    ; Adds a rename/move seen by the folder watching to the history.
    static fEmit(psOldDir, psOldName, psNewDir, psNewName) {
        sNewFull := CWin.fsJoin(psNewDir, psNewName)
        oOp := {sKind: "R", sSource: "W", iUsn: 0, iTime: CWin.fiNowFileTime(), sFid: "", sFidVol: "",
            lDir: DirExist(sNewFull) ? true : false,
            sOldVol: CWin.fsVolumeOf(psOldDir), sOldPid: "", sOldDir: psOldDir, sOldName: psOldName,
            sNewVol: CWin.fsVolumeOf(psNewDir), sNewPid: "", sNewDir: psNewDir, sNewName: psNewName}
        if CHistory.flAddOps([oOp])
            CHistoryWindow.fOnHistoryChanged()
    }

    ; WM_DEVICECHANGE: a drive with a watched folder is about to be removed:
    ; let go of its folders for a minute so that the removal is not blocked.
    static fxOnDeviceChange(piWParam, piLParam, piMsg, phWnd) {
        if !(piWParam = 0x8001 || piWParam = 0x8004) || !piLParam   ; DBT_DEVICEQUERYREMOVE / REMOVECOMPLETE
            return
        if (NumGet(piLParam, 4, "uint") != 6)                       ; DBT_DEVTYP_HANDLE
            return
        hHandle := NumGet(piLParam, A_PtrSize = 8 ? 16 : 12, "ptr")
        sVol := ""
        for sKey, oWatch in CDirWatch.oWatches
            if (oWatch.hFile = hHandle)
                sVol := CWin.fsVolumeOf(oWatch.sPath)
        if (sVol = "")
            return
        CDirWatch.oCooldown[sVol] := A_TickCount + 60000
        for sKey, oWatch in CDirWatch.oWatches.Clone()
            if (CWin.fsVolumeOf(oWatch.sPath) = sVol)
                CDirWatch.fClose(sKey, true)
        return true
    }
}

; ===========================================================================
;  CExplorer — Explorer windows, tabs and their folders
; ===========================================================================
class CExplorer {
    static oShell := ""

    ; Returns the Shell.Application object (created once).
    static foShell() {
        if !IsObject(CExplorer.oShell)
            CExplorer.oShell := ComObject("Shell.Application")
        return CExplorer.oShell
    }

    ; Returns the disk folders open in Explorer windows and tabs, plus the
    ; Desktop.
    static faOpenFolders() {
        aPaths := [A_Desktop]
        try {
            for oWindow in CExplorer.foShell().Windows {
                try {
                    sPath := oWindow.Document.Folder.Self.Path
                    if (sPath != "" && !InStr(sPath, "::") && DirExist(sPath))
                        aPaths.Push(sPath)
                }
            }
        }
        return aPaths
    }

    ; Returns the folder shown in the active tab of an Explorer window (or the
    ; Desktop folder), or "".
    ;   phWnd - the Explorer (CabinetWClass) or Desktop window.
    static fsActiveFolder(phWnd) {
        try {
            sClass := WinGetClass(phWnd)
            if (sClass = "Progman" || sClass = "WorkerW")
                return CWin.fsNormDir(A_Desktop)
            oWindow := CExplorer.foFindTab(phWnd)
            if IsObject(oWindow) {
                sPath := oWindow.Document.Folder.Self.Path
                if DirExist(sPath)
                    return CWin.fsNormDir(sPath)
            }
        }
        return ""
    }

    ; Returns the Shell window object of the active tab of an Explorer
    ; window, or "".
    ;   phWnd - the CabinetWClass window.
    static foFindTab(phWnd) {
        static sIidShellBrowser := "{000214E2-0000-0000-C000-000000000046}"
        hActiveTab := 0
        try hActiveTab := ControlGetHwnd("ShellTabWindowClass1", phWnd)
        for oWindow in CExplorer.foShell().Windows {
            try {
                if (oWindow.HWND != phWnd)
                    continue
                if hActiveTab {
                    ; Several tabs share the window: compare the tab of this view.
                    oBrowser := ComObjQuery(oWindow, sIidShellBrowser, sIidShellBrowser)
                    hTab := 0
                    ComCall(3, oBrowser, "ptr*", &hTab)    ; IOleWindow::GetWindow
                    if (hTab != hActiveTab)
                        continue
                }
                return oWindow
            }
        }
        return ""
    }
}

; ===========================================================================
;  CStore — the history file and the INI next to the script
; ===========================================================================
class CStore {
    static sHistoryFile := A_ScriptDir "\ExplorerUndoHistory-history.tsv"
    static sIniFile := A_ScriptDir "\ExplorerUndoHistory.ini"
    static oFnSave := ""

    ; Loads the saved batches.
    static fLoad() {
        CStore.oFnSave := ObjBindMethod(CStore, "fSave")
        if !FileExist(CStore.sHistoryFile)
            return
        try
            sText := FileRead(CStore.sHistoryFile, "UTF-8")
        catch
            return
        oBatch := ""
        for sLine in StrSplit(sText, "`n", "`r") {
            aF := StrSplit(sLine, "`t")
            try {
                if (aF[1] == "B" && aF.Length >= 4) {
                    oBatch := {iId: Integer(aF[2]), sType: aF[3], sSource: aF[4], sKey: "", iTime: 0, iLastTime: 0, aItems: []}
                    CHistory.aBatches.Push(oBatch)
                    CHistory.iNextId := Max(CHistory.iNextId, oBatch.iId + 1)
                } else if (aF[1] == "I" && aF.Length >= 15 && IsObject(oBatch)) {
                    oItem := {sType: oBatch.sType, sSource: oBatch.sSource, sKind: oBatch.sType = "xmove" ? "X" : "R",
                        lUndone: aF[2] = "1", iUsn: Integer(aF[3]), iTime: Integer(aF[4]), sFid: aF[5], sFidVol: aF[6],
                        lDir: aF[7] = "1", sOldVol: aF[8], sOldPid: aF[9], sOldDir: aF[10], sOldName: aF[11],
                        sNewVol: aF[12], sNewPid: aF[13], sNewDir: aF[14], sNewName: aF[15]}
                    oBatch.aItems.Push(oItem)
                    oBatch.iTime := oBatch.iTime ? Min(oBatch.iTime, oItem.iTime) : oItem.iTime
                    oBatch.iLastTime := Max(oBatch.iLastTime, oItem.iTime)
                    if (oItem.sSource = "J")
                        CHistory.oSeen[oItem.sOldVol ":" oItem.iUsn] := 1
                }
            }
        }
        iIndex := 1
        while (iIndex <= CHistory.aBatches.Length) {
            oBatch := CHistory.aBatches[iIndex]
            if !oBatch.aItems.Length {
                CHistory.aBatches.RemoveAt(iIndex)
                continue
            }
            oBatch.sKey := CHistory.fsBatchKey(oBatch.aItems[1])
            iIndex += 1
        }
    }

    ; Saves a few seconds later (several changes become one write).
    static fMarkDirty() => SetTimer(CStore.oFnSave, -3000)

    ; Saves the batches and the journal positions together.
    static fSave(*) {
        CHistory.fPrune()
        sOut := "#ExplorerUndoHistory history 1`n"
        for oBatch in CHistory.aBatches {
            sOut .= Format("B`t{}`t{}`t{}`n", oBatch.iId, oBatch.sType, oBatch.sSource)
            for oItem in oBatch.aItems
                sOut .= Format("I`t{}`t{}`t{}`t{}`t{}`t{}`t{}`t{}`t{}`t{}`t{}`t{}`t{}`t{}`n", oItem.lUndone ? 1 : 0,
                    oItem.iUsn, oItem.iTime, oItem.sFid, oItem.sFidVol, oItem.lDir ? 1 : 0,
                    oItem.sOldVol, oItem.sOldPid, oItem.sOldDir, oItem.sOldName,
                    oItem.sNewVol, oItem.sNewPid, oItem.sNewDir, oItem.sNewName)
        }
        sTemp := CStore.sHistoryFile ".tmp"
        try {
            oFile := FileOpen(sTemp, "w", "UTF-8")
            oFile.Write(sOut)
            oFile.Close()
            FileMove(sTemp, CStore.sHistoryFile, 1)
        }
        for sLetter, oPos in CJournalSync.oPos
            try IniWrite(oPos.sJid "|" oPos.iResume, CStore.sIniFile, "Journal", sLetter)
    }
}

; ===========================================================================
;  CShellFileOp — IFileOperation, the engine Explorer uses to move files
; ===========================================================================
class CShellFileOp {
    static sClsid := "{3AD05575-8857-4850-9277-11B85BDB8E09}"
    static sIid := "{947AAB5F-0A5C-4C13-B4D6-4BF7836FC9F8}"
    static sIidShellItem := "{43826D1E-E718-42EE-BC55-A1E261C37BFE}"
    ; FOF_ALLOWUNDO | FOF_NOCONFIRMMKDIR | FOFX_SHOWELEVATIONPROMPT |
    ; FOFX_RECYCLEONDELETE | FOFX_ADDUNDORECORD: as Explorer does it, and
    ; undoable with Ctrl+Z there too.
    static iFlags := 0x40 | 0x200 | 0x40000 | 0x80000 | 0x20000000

    ; Runs moves and sends to the Recycle Bin in ONE operation (one progress
    ; window). Conflicts are asked by Explorer's own dialogs. Returns false
    ; when the user cancelled or skipped something (or nothing could be
    ; queued). Throws when Windows reports an error.
    ;   paActions - {sMode ("move" | "recycle"), sSrc, sDestDir, sName}.
    ;   phOwner   - window that owns the progress and question dialogs.
    static flRun(paActions, phOwner := 0) {
        oOp := ComObject(CShellFileOp.sClsid, CShellFileOp.sIid)
        ComCall(5, oOp, "uint", CShellFileOp.iFlags)                 ; SetOperationFlags
        if phOwner
            ComCall(9, oOp, "ptr", phOwner)                          ; SetOwnerWindow
        iQueued := 0
        for oAction in paActions {
            try {
                oSource := CShellFileOp.foItemFromPath(oAction.sSrc)
                if (oAction.sMode = "recycle") {
                    ComCall(18, oOp, "ptr", oSource, "ptr", 0)        ; DeleteItem (to the Recycle Bin)
                } else {
                    oDest := CShellFileOp.foItemFromPath(CWin.fsDirPath(oAction.sDestDir))
                    SplitPath(oAction.sSrc, &sCurName)
                    if (sCurName == oAction.sName)
                        ComCall(14, oOp, "ptr", oSource, "ptr", oDest, "ptr", 0, "ptr", 0)                   ; MoveItem
                    else
                        ComCall(14, oOp, "ptr", oSource, "ptr", oDest, "wstr", oAction.sName, "ptr", 0)      ; MoveItem + new name
                }
                iQueued += 1
            }
        }
        if !iQueued
            return false
        try
            ComCall(21, oOp)                                         ; PerformOperations
        catch OSError as oErr {
            if CShellFileOp.flAnyAborted(oOp)                        ; cancelled in the progress window
                return false
            throw oErr
        }
        return !CShellFileOp.flAnyAborted(oOp)
    }

    ; Tells whether the user cancelled or skipped any part of an operation.
    static flAnyAborted(poOp) {
        try {
            iAborted := 0
            ComCall(22, poOp, "int*", &iAborted)                     ; GetAnyOperationsAborted
            return iAborted ? true : false
        }
        return false
    }

    ; Returns an IShellItem (released automatically) for a path. Throws when
    ; the path does not exist.
    static foItemFromPath(psPath) {
        static oIid := CShellFileOp.foGuidBuffer(CShellFileOp.sIidShellItem)
        iItem := 0
        DllCall("shell32\SHCreateItemFromParsingName", "wstr", psPath, "ptr", 0, "ptr", oIid, "ptr*", &iItem, "hresult")
        return ComValue(13, iItem)
    }

    ; Returns a 16-byte buffer holding a GUID.
    static foGuidBuffer(psGuid) {
        oGuid := Buffer(16)
        DllCall("ole32\CLSIDFromString", "wstr", psGuid, "ptr", oGuid, "hresult")
        return oGuid
    }
}

; ===========================================================================
;  CUndo — checks where items are now, and runs undo / redo
; ===========================================================================
class CUndo {
    ; Checks every item of a batch. Returns Map item => {sState, sCur,
    ; sOldDirNow, sNewDirNow}; sState is "done" (where the operation left it:
    ; can be undone), "undone" (back in the original place: can be redone),
    ; "moved" (changed after), "missing" or "unknown" (helper not running).
    ; Folders are found by their file ID, so a renamed parent still counts.
    ;   poBatch - the batch.
    static foInspect(poBatch) {
        oRequest := Map()
        for oItem in poBatch.aItems {
            if (oItem.sSource != "J")
                continue
            CUndo.fAddId(oRequest, oItem.sFidVol, oItem.sFid)
            CUndo.fAddId(oRequest, oItem.sOldVol, oItem.sOldPid)
            CUndo.fAddId(oRequest, oItem.sNewVol, oItem.sNewPid)
        }
        oPaths := ""
        if oRequest.Count {
            try
                oPaths := CHelperLink.foResolve(oRequest)
        }
        oInfo := Map()
        for oItem in poBatch.aItems {
            if (oItem.sSource = "J") {
                if !IsObject(oPaths) {
                    oInfo[oItem] := {sState: "unknown", sCur: "", sOldDirNow: "", sNewDirNow: ""}
                    continue
                }
                sCur := oPaths[oItem.sFidVol "#" oItem.sFid]
                sOldDirNow := oPaths[oItem.sOldVol "#" oItem.sOldPid]
                sNewDirNow := oPaths[oItem.sNewVol "#" oItem.sNewPid]
            } else {
                sOldDirNow := DirExist(CWin.fsDirPath(oItem.sOldDir)) ? oItem.sOldDir : ""
                sNewDirNow := DirExist(CWin.fsDirPath(oItem.sNewDir)) ? oItem.sNewDir : ""
                sCur := CWin.fsTrueName(CWin.fsJoin(oItem.sNewDir, oItem.sNewName))
                if (sCur = "")
                    sCur := CWin.fsTrueName(CWin.fsJoin(oItem.sOldDir, oItem.sOldName))
            }
            sAtNew := CWin.fsJoin(sNewDirNow, oItem.sNewName)
            sAtOld := CWin.fsJoin(sOldDirNow, oItem.sOldName)
            ; Exact case first, so that a rename that only changed the case is told apart.
            if (sCur = "")
                sState := "missing"
            else if (sCur == sAtNew)
                sState := "done"
            else if (sCur == sAtOld)
                sState := "undone"
            else if (sCur = sAtNew)
                sState := "done"
            else if (sCur = sAtOld)
                sState := "undone"
            else
                sState := "moved"
            oInfo[oItem] := {sState: sState, sCur: sCur, sOldDirNow: sOldDirNow, sNewDirNow: sNewDirNow}
        }
        return oInfo
    }

    ; Adds a file ID to a resolve request.
    static fAddId(poRequest, psVolKey, psId) {
        if (psVolKey = "" || psId = "")
            return
        if !poRequest.Has(psVolKey)
            poRequest[psVolKey] := Map()
        poRequest[psVolKey][psId] := 1
    }

    ; Undoes or redoes batches, one IFileOperation per batch, in the order
    ; given (undo: newest first; redo: oldest first). Items that changed
    ; after the operation are left out and listed at the end.
    ;   paBatches - the batches.
    ;   psMode    - "undo" or "redo".
    ;   phOwner   - window that owns the dialogs.
    static fRun(paBatches, psMode, phOwner) {
        lUndo := (psMode = "undo")
        iBatches := 0, iItems := 0
        for oBatch in paBatches {
            iCount := 0
            for oItem in oBatch.aItems
                if (oItem.lUndone != lUndo)
                    iCount += 1
            if iCount
                iBatches += 1, iItems += iCount
        }
        if !iItems {
            CUi.fMessage(CLang.fsT(lUndo ? "nothingToUndo" : "nothingToRedo"))
            return
        }
        if !CUi.flConfirm(CLang.fsT(lUndo ? "confirmUndo" : "confirmRedo", iBatches, iItems))
            return

        aSkipped := [], iFailed := 0
        for oBatch in paBatches {
            oInfo := CUndo.foInspect(oBatch)
            aActions := []
            for oItem in oBatch.aItems {
                if (oItem.lUndone = lUndo)
                    continue
                oState := oInfo[oItem]
                if (oState.sState = (lUndo ? "undone" : "done")) {
                    oItem.lUndone := lUndo        ; already there (e.g. Ctrl+Z in Explorer)
                    continue
                }
                if (oState.sState != (lUndo ? "done" : "undone")) {
                    aSkipped.Push(oItem.sOldName " — " CUndo.fsSkipReason(oBatch, oItem, oState))
                    continue
                }
                if (!lUndo && oItem.sType = "recycle") {
                    aActions.Push({oItem: oItem, sMode: "recycle", sSrc: oState.sCur, sDestDir: "", sName: ""})
                    continue
                }
                sDestDir := lUndo ? oState.sOldDirNow : oState.sNewDirNow
                if (sDestDir = "" || !DirExist(CWin.fsDirPath(sDestDir))) {
                    aSkipped.Push(oItem.sOldName " — " CLang.fsT("skipNoFolder"))
                    continue
                }
                aActions.Push({oItem: oItem, sMode: "move", sSrc: oState.sCur, sDestDir: sDestDir,
                    sName: lUndo ? oItem.sOldName : oItem.sNewName})
            }
            if !aActions.Length
                continue
            for oAction in aActions
                oAction.oExpect := CSelfOps.foExpect(oAction.sSrc,
                    oAction.sMode = "recycle" ? "" : CWin.fsJoin(oAction.sDestDir, oAction.sName), oAction.oItem, psMode)
            try
                CShellFileOp.flRun(aActions, phOwner)
            catch Error as oErr
                CUi.fMessage(CLang.fsT("errFileOp", oErr.Message), 0x10)
            ; What really happened (the user may have cancelled or skipped items).
            for oAction in aActions {
                if (oAction.sMode = "recycle")
                    lOk := !FileExist(oAction.sSrc)
                else
                    lOk := CUndo.flArrived(oAction.sSrc, CWin.fsJoin(oAction.sDestDir, oAction.sName))
                if lOk {
                    oAction.oItem.lUndone := lUndo
                    if (lUndo && oAction.oItem.sType = "recycle")
                        CUndo.fDropRecycleInfo(oAction.sSrc)
                } else {
                    iFailed += 1
                    CSelfOps.fForget(oAction.oExpect)
                }
            }
        }
        CStore.fMarkDirty()
        CApp.fRequestSync()

        sReport := ""
        if aSkipped.Length {
            sReport .= CLang.fsT("resultSkipped", aSkipped.Length) "`n"
            for iIndex, sLine in aSkipped {
                if (iIndex > 20) {
                    sReport .= CLang.fsT("resultMore", aSkipped.Length - 20) "`n"
                    break
                }
                sReport .= "  " sLine "`n"
            }
        }
        if iFailed
            sReport .= (sReport = "" ? "" : "`n") CLang.fsT("resultFailed", iFailed)
        if (sReport != "")
            CUi.fMessage(RTrim(sReport, "`n"), 0x30)
    }

    ; Returns why an item is left out.
    ;   poBatch - its batch.
    ;   poItem  - the item.
    ;   poState - its state from foInspect.
    static fsSkipReason(poBatch, poItem, poState) {
        switch poState.sState {
            case "missing":
                return CLang.fsT("skipMissing")
            case "unknown":
                return CLang.fsT("skipUnknown")
        }
        oLater := CHistory.foLaterChange(poBatch, poItem)
        if IsObject(oLater)
            return CLang.fsT("skipMovedLater", CWin.fsDisplayTime(oLater.iTime), poState.sCur)
        return CLang.fsT("skipMoved", poState.sCur)
    }

    ; Tells whether a move reached its destination.
    ;   psSrc  - where the item was.
    ;   psDest - where it should be now.
    static flArrived(psSrc, psDest) {
        if (psSrc = psDest)                       ; rename that only changes the case
            return CWin.fsTrueName(psDest) == psDest
        return (FileExist(psDest) && !FileExist(psSrc)) ? true : false
    }

    ; After an item came back from the Recycle Bin, deletes its "$I" file (the
    ; Recycle Bin's record of the original place) so no broken entry stays.
    ;   psRecycledPath - the "$R..." path the item had in the Recycle Bin.
    static fDropRecycleInfo(psRecycledPath) {
        SplitPath(psRecycledPath, &sName, &sDir)
        if (SubStr(sName, 1, 2) != "$R" || FileExist(psRecycledPath))
            return
        sInfo := sDir "\$I" SubStr(sName, 3)
        if FileExist(sInfo)
            try FileDelete(sInfo)
    }
}

; ===========================================================================
;  CUi — shared window helpers
; ===========================================================================
class CUi {
    ; Shows a message box above everything.
    ;   psText - the message.
    ;   piIcon - 0x10 error, 0x30 warning, 0x40 information.
    static fMessage(psText, piIcon := 0x40) {
        MsgBox(psText, CLang.fsT("appTitle"), piIcon | 0x40000)
    }

    ; Asks a Yes/No question. Returns true for Yes.
    static flConfirm(psText) => MsgBox(psText, CLang.fsT("appTitle"), 0x24 | 0x40000) = "Yes"

    ; Creates a dialog window with the script's look.
    ;   psTitle - the window title.
    static foNewDialog(psTitle) {
        oGui := Gui("+AlwaysOnTop -MinimizeBox -MaximizeBox", psTitle)
        oGui.SetFont("s9", "Segoe UI")
        oGui.MarginX := 14, oGui.MarginY := 12
        return oGui
    }

    ; Shows a dialog centred on the screen and waits until it is closed.
    static fShowModal(poGui) {
        hGui := poGui.Hwnd
        poGui.Show("AutoSize Center")
        WinWaitClose(hGui)
    }
}

; ===========================================================================
;  CJournalDialog — the USN journal size window
; ===========================================================================
class CJournalDialog {
    ; At start: shows the window when a journal is smaller than the minimum
    ; (or missing) on a volume the user did not ask to skip.
    static fCheckOnStart() {
        sSkip := IniRead(CStore.sIniFile, "JournalCheck", "Skip", "")
        for sLetter, oVol in CHelperLink.oVolumes {
            if (CJournalDialog.flIsSmall(oVol) && !InStr(sSkip, sLetter)) {
                CJournalDialog.fShow(false)
                return
            }
        }
    }

    ; Tells whether a volume's journal is missing or below the minimum.
    static flIsSmall(poVol) {
        global iJournalMinMb
        return poVol.sState = "inactive" || (poVol.sState = "ok" && poVol.iMaxSize < iJournalMinMb * 1048576)
    }

    ; Returns a size in bytes as "123 MB".
    static fsMb(piBytes) => Round(piBytes / 1048576) " MB"

    ; Shows the volumes, their journal sizes and what they would become, and
    ; enlarges the checked ones (through the helper) when confirmed.
    ;   plManual - opened from the tray menu (always shown, no "don't ask").
    static fShow(plManual) {
        global iJournalMinMb
        if (!CHelperLink.flIsUp() && !CHelperLink.flConnect(true)) {
            CUi.fMessage(CLang.fsT("helperNeeded"), 0x30)
            return
        }
        try
            CHelperLink.fRefreshVolumes()
        catch {
            CUi.fMessage(CLang.fsT("helperNeeded"), 0x30)
            return
        }
        sSkip := IniRead(CStore.sIniFile, "JournalCheck", "Skip", "")
        aVols := []
        for sLetter, oVol in CHelperLink.oVolumes
            if (oVol.sState = "ok" || oVol.sState = "inactive")
                aVols.Push(oVol)
        if !aVols.Length {
            if plManual
                CUi.fMessage(CLang.fsT("jNoVolumes"))
            return
        }
        oGui := CUi.foNewDialog(CLang.fsT("jTitle"))
        oGui.AddText("w600", CLang.fsT("jIntro", iJournalMinMb))
        oLv := oGui.AddListView("w600 y+10 r" Min(Max(aVols.Length, 3), 12) " Checked -Multi NoSortHdr",
            [CLang.fsT("jColVol"), CLang.fsT("jColLabel"), CLang.fsT("jColFs"), CLang.fsT("jColCur"), CLang.fsT("jColNew")])
        for oVol in aVols {
            lSmall := CJournalDialog.flIsSmall(oVol)
            lCheck := lSmall && (plManual || !InStr(sSkip, oVol.sLetter))
            oLv.Add(lCheck ? "Check" : "", oVol.sLetter, oVol.sLabel, oVol.sFs,
                oVol.sState = "inactive" ? CLang.fsT("jNone") : CJournalDialog.fsMb(oVol.iMaxSize),
                lSmall ? iJournalMinMb " MB" : CLang.fsT("jKeep"))
        }
        loop 5
            oLv.ModifyCol(A_Index, "AutoHdr")
        oChkSkip := plManual ? "" : oGui.AddCheckbox("y+8", CLang.fsT("jDontAsk"))
        oBtnGrow := oGui.AddButton("xm+340 y+12 w150 Default", CLang.fsT("jBtnGrow"))
        oBtnClose := oGui.AddButton("x+6 yp w104", CLang.fsT("jBtnClose"))

        ; Returns the checked rows as a Map row => 1.
        foChecked() {
            oRows := Map()
            iRow := 0
            while (iRow := oLv.GetNext(iRow, "C"))
                oRows[iRow] := 1
            return oRows
        }
        ; Remembers the unchecked small volumes when "don't ask" is ticked.
        fSaveSkip(poChecked) {
            if (!IsObject(oChkSkip) || !oChkSkip.Value)
                return
            sList := ""
            for iRow, oVol in aVols
                if (CJournalDialog.flIsSmall(oVol) && !poChecked.Has(iRow))
                    sList .= oVol.sLetter
            try IniWrite(sList, CStore.sIniFile, "JournalCheck", "Skip")
        }
        ; Enlarges the checked volumes that are below the minimum.
        fGrow(*) {
            oChecked := foChecked()
            fSaveSkip(oChecked)
            oGui.Destroy()
            sResult := ""
            for iRow in oChecked {
                oVol := aVols[iRow]
                if !CJournalDialog.flIsSmall(oVol)
                    continue
                try {
                    aF := StrSplit(CHelperLink.fsRequest("GROW`t" oVol.sLetter), "`t")
                    if (aF[1] = "OK" && aF.Length >= 3)
                        sResult .= CLang.fsT("jResultOk", oVol.sLetter,
                            aF[2] = "0" ? CLang.fsT("jNone") : CJournalDialog.fsMb(Integer(aF[2])), CJournalDialog.fsMb(Integer(aF[3]))) "`n"
                    else
                        sResult .= CLang.fsT("jResultErr", oVol.sLetter, aF.Length >= 3 ? aF[3] : aF[aF.Length]) "`n"
                } catch Error as oErr
                    sResult .= CLang.fsT("jResultErr", oVol.sLetter, oErr.Message) "`n"
            }
            try CHelperLink.fRefreshVolumes()
            CUi.fMessage(sResult = "" ? CLang.fsT("jNothing") : RTrim(sResult, "`n"))
        }
        ; Closes without changing anything.
        fClose(*) {
            fSaveSkip(foChecked())
            oGui.Destroy()
        }
        oBtnGrow.OnEvent("Click", fGrow)
        oBtnClose.OnEvent("Click", fClose)
        oGui.OnEvent("Close", fClose)
        oGui.OnEvent("Escape", fClose)
        CUi.fShowModal(oGui)
    }
}

; ===========================================================================
;  CHistoryWindow — the main window
; ===========================================================================
class CHistoryWindow {
    static oGui := ""
    static oCtl := {}              ; the controls
    static sFolder := ""           ; folder of the Explorer window that opened it
    static aRows := []             ; batch of each list row
    static oFnFill := ""           ; bound fFill (timer)
    static oFnItems := ""          ; bound fFillItems (timer)

    ; Opens (or brings up) the window, after reading the newest operations.
    ;   psFolder - the Explorer folder ("" from the tray menu).
    static fShow(psFolder) {
        CHistoryWindow.sFolder := psFolder
        if !CHelperLink.flIsUp()
            CHelperLink.flConnect(false)
        CApp.fSyncNow()
        if !IsObject(CHistoryWindow.oGui)
            CHistoryWindow.fBuild()
        oCtl := CHistoryWindow.oCtl
        oCtl.oTxtFolder.Value := psFolder = "" ? CLang.fsT("lblNoFolder") : CLang.fsT("lblFolder", CWin.fsDirPath(psFolder))
        oCtl.oChkOnly.Enabled := psFolder != ""
        CHistoryWindow.fFill()
        CHistoryWindow.oGui.Show()
        fScheduleRepaint(CHistoryWindow.oGui.Hwnd)   ; first paint after the window shows
        WinActivate(CHistoryWindow.oGui.Hwnd)
    }

    ; Creates the window and its controls (sizes in pixels, scaled by DPI).
    static fBuild() {
        nScale := A_ScreenDPI / 96
        fiPx(piValue) => Round(piValue * nScale)
        oGui := Gui("+Resize -DPIScale +MinSize" fiPx(760) "x" fiPx(460), CLang.fsT("appTitle"))
        oGui.SetFont("s9", "Segoe UI")
        oGui.MarginX := fiPx(10), oGui.MarginY := fiPx(10)
        iW := fiPx(1040)
        oCtl := {}
        oCtl.oTxtFolder := oGui.AddText("xm ym w" iW " r1", "")
        oCtl.oChkOnly := oGui.AddCheckbox("xm y+" fiPx(8), CLang.fsT("chkOnlyFolder"))
        oCtl.oChkUndone := oGui.AddCheckbox("x+" fiPx(18) " yp Checked", CLang.fsT("chkShowUndone"))
        oCtl.oBtnRefresh := oGui.AddButton("x+" fiPx(18) " yp-" fiPx(4) " w" fiPx(100), CLang.fsT("btnRefresh"))
        oCtl.oLvBatches := oGui.AddListView("xm y+" fiPx(8) " w" iW " r14 Grid",
            [CLang.fsT("colWhen"), CLang.fsT("colAction"), CLang.fsT("colItems"), CLang.fsT("colFrom"), CLang.fsT("colTo"), CLang.fsT("colState")])
        oCtl.oTxtItems := oGui.AddText("xm y+" fiPx(8) " w" iW " r1", CLang.fsT("lblItems"))
        oCtl.oLvItems := oGui.AddListView("xm y+" fiPx(4) " w" iW " r9 Grid -Multi",
            [CLang.fsT("colName"), CLang.fsT("colNewName"), CLang.fsT("colFrom"), CLang.fsT("colTo"), CLang.fsT("colNow")])
        oCtl.oBtnUndo := oGui.AddButton("xm y+" fiPx(8) " w" fiPx(170), CLang.fsT("btnUndo"))
        oCtl.oBtnUndoTo := oGui.AddButton("x+" fiPx(6) " yp w" fiPx(170), CLang.fsT("btnUndoTo"))
        oCtl.oBtnRedo := oGui.AddButton("x+" fiPx(6) " yp w" fiPx(170), CLang.fsT("btnRedo"))
        oCtl.oBtnClose := oGui.AddButton("x+" fiPx(6) " yp w" fiPx(100), CLang.fsT("btnClose"))
        oCtl.oTxtStatus := oGui.AddText("xm y+" fiPx(8) " w" iW " r1 cGray", "")
        for iCol, iWidth in [140, 170, 50, 300, 300, 110]
            oCtl.oLvBatches.ModifyCol(iCol, fiPx(iWidth) (iCol = 3 ? " Integer" : ""))
        for iCol, iWidth in [200, 170, 260, 260, 220]
            oCtl.oLvItems.ModifyCol(iCol, fiPx(iWidth))

        oCtl.oChkOnly.OnEvent("Click", (*) => CHistoryWindow.fFill())
        oCtl.oChkUndone.OnEvent("Click", (*) => CHistoryWindow.fFill())
        oCtl.oBtnRefresh.OnEvent("Click", (*) => (CApp.fSyncNow(), CHistoryWindow.fFill()))
        oCtl.oLvBatches.OnEvent("ItemFocus", (*) => SetTimer(CHistoryWindow.oFnItems, -150))
        oCtl.oLvBatches.OnEvent("ItemSelect", (*) => SetTimer(CHistoryWindow.oFnItems, -150))
        oCtl.oBtnUndo.OnEvent("Click", (*) => CHistoryWindow.fRunSelected("undo"))
        oCtl.oBtnUndoTo.OnEvent("Click", (*) => CHistoryWindow.fUndoUpToHere())
        oCtl.oBtnRedo.OnEvent("Click", (*) => CHistoryWindow.fRunSelected("redo"))
        oCtl.oBtnClose.OnEvent("Click", (*) => CHistoryWindow.fClose())
        oGui.OnEvent("Close", (*) => CHistoryWindow.fClose())
        oGui.OnEvent("Escape", (*) => CHistoryWindow.fClose())
        oGui.OnEvent("Size", ObjBindMethod(CHistoryWindow, "fOnSize"))
        CHistoryWindow.oGui := oGui
        CHistoryWindow.oCtl := oCtl
    }

    ; Closes the window.
    static fClose() {
        if IsObject(CHistoryWindow.oGui)
            CHistoryWindow.oGui.Destroy()
        CHistoryWindow.oGui := ""
        CHistoryWindow.aRows := []
    }

    ; Lays the controls out for a new window size: the two lists share the
    ; height (60/40), buttons and status stay at the bottom.
    static fOnSize(poGui, piMinMax, piWidth, piHeight) {
        if (piMinMax = -1)
            return
        oCtl := CHistoryWindow.oCtl
        nScale := A_ScreenDPI / 96
        iMargin := Round(10 * nScale), iGap := Round(8 * nScale), iSmallGap := Round(4 * nScale)
        iW := piWidth - 2 * iMargin
        oCtl.oTxtFolder.Move(, , iW)
        oCtl.oLvBatches.GetPos(, &iTop)
        oCtl.oTxtItems.GetPos(, , , &iLabelH)
        oCtl.oBtnUndo.GetPos(, , , &iBtnH)
        oCtl.oTxtStatus.GetPos(, , , &iStatusH)
        iAvail := piHeight - iMargin - iStatusH - iGap - iBtnH - iGap - iTop - iGap - iLabelH - iSmallGap
        iBatchesH := Max(Round(iAvail * 0.6), 60), iItemsH := Max(iAvail - iBatchesH, 40)
        oCtl.oLvBatches.Move(, , iW, iBatchesH)
        iY := iTop + iBatchesH + iGap
        oCtl.oTxtItems.Move(, iY, iW)
        iY += iLabelH + iSmallGap
        oCtl.oLvItems.Move(, iY, iW, iItemsH)
        iY += iItemsH + iGap
        iX := iMargin
        for oBtn in [oCtl.oBtnUndo, oCtl.oBtnUndoTo, oCtl.oBtnRedo, oCtl.oBtnClose] {
            oBtn.GetPos(, , &iBtnW)
            oBtn.Move(iX, iY)
            iX += iBtnW + Round(6 * nScale)
        }
        oCtl.oTxtStatus.Move(iMargin, iY + iBtnH + iGap, iW)
        fScheduleRepaint(poGui.Hwnd)   ; clear leftover fragments of moved controls
    }

    ; Called when the history changed: refreshes the open window shortly.
    static fOnHistoryChanged() {
        if IsObject(CHistoryWindow.oGui)
            SetTimer(CHistoryWindow.oFnFill, -300)
    }

    ; Fills the list of batches (newest first), keeping the selection.
    static fFill(*) {
        if !IsObject(CHistoryWindow.oGui)
            return
        oCtl := CHistoryWindow.oCtl
        oSelected := Map()
        iRow := 0
        while (iRow := oCtl.oLvBatches.GetNext(iRow))
            if (iRow <= CHistoryWindow.aRows.Length)
                oSelected[CHistoryWindow.aRows[iRow].iId] := 1
        iFocusId := 0
        iRow := oCtl.oLvBatches.GetNext(0, "F")
        if (iRow && iRow <= CHistoryWindow.aRows.Length)
            iFocusId := CHistoryWindow.aRows[iRow].iId
        sFolder := StrLower(CHistoryWindow.sFolder)
        lOnlyFolder := oCtl.oChkOnly.Value && sFolder != ""
        lShowUndone := oCtl.oChkUndone.Value
        aRows := []
        oCtl.oLvBatches.Opt("-Redraw")
        oCtl.oLvBatches.Delete()
        iIndex := CHistory.aBatches.Length
        while (iIndex >= 1) {
            oBatch := CHistory.aBatches[iIndex]
            iIndex -= 1
            iUndone := CHistory.fiCountUndone(oBatch)
            if (!lShowUndone && iUndone = oBatch.aItems.Length)
                continue
            if (lOnlyFolder && !CHistoryWindow.flTouches(oBatch, sFolder))
                continue
            sOptions := oSelected.Has(oBatch.iId) ? "Select" : ""
            if (oBatch.iId = iFocusId)
                sOptions .= " Focus"
            oCtl.oLvBatches.Add(sOptions, CWin.fsDisplayTime(oBatch.iTime), CHistoryWindow.fsTypeText(oBatch),
                oBatch.aItems.Length, CHistoryWindow.fsFromText(oBatch), CHistoryWindow.fsToText(oBatch),
                CHistoryWindow.fsStateText(oBatch, iUndone))
            aRows.Push(oBatch)
        }
        oCtl.oLvBatches.Opt("+Redraw")
        CHistoryWindow.aRows := aRows
        if (!oCtl.oLvBatches.GetNext(0) && aRows.Length)
            oCtl.oLvBatches.Modify(1, "Select Focus")
        CHistoryWindow.fFillItems()
        CHistoryWindow.fUpdateStatus()
    }

    ; Fills the item list for the focused (or first selected) batch, with
    ; where each item is now.
    static fFillItems(*) {
        if !IsObject(CHistoryWindow.oGui)
            return
        oCtl := CHistoryWindow.oCtl
        iRow := oCtl.oLvBatches.GetNext(0, "F")
        if !iRow
            iRow := oCtl.oLvBatches.GetNext(0)
        oCtl.oLvItems.Delete()
        if (!iRow || iRow > CHistoryWindow.aRows.Length)
            return
        oBatch := CHistoryWindow.aRows[iRow]
        oInfo := CUndo.foInspect(oBatch)
        oCtl.oLvItems.Opt("-Redraw")
        for oItem in oBatch.aItems {
            sNewName := (oItem.sNewName == oItem.sOldName || oItem.sType = "recycle") ? "" : oItem.sNewName
            switch oItem.sType {
                case "recycle":
                    sTo := CLang.fsT("recycleBin")
                case "rename":
                    sTo := ""
                default:
                    sTo := CWin.fsDirPath(oItem.sNewDir)
            }
            oCtl.oLvItems.Add(, oItem.sOldName (oItem.lDir ? "\" : ""), sNewName, CWin.fsDirPath(oItem.sOldDir), sTo,
                CHistoryWindow.fsNowText(oInfo[oItem]))
        }
        oCtl.oLvItems.Opt("+Redraw")
    }

    ; Tells whether a batch has an item in a folder or below it.
    ;   psFolderLower - the folder, lower case.
    static flTouches(poBatch, psFolderLower) {
        iLen := StrLen(psFolderLower)
        for oItem in poBatch.aItems {
            for sDir in [oItem.sOldDir, oItem.sNewDir] {
                sDir := StrLower(sDir)
                if (sDir == psFolderLower || SubStr(sDir, 1, iLen + 1) == psFolderLower "\")
                    return true
            }
        }
        return false
    }

    ; Returns the action text of a batch (* = from the folder watching).
    static fsTypeText(poBatch) {
        sKey := Map("rename", "typeRename", "move", "typeMove", "xmove", "typeXmove", "recycle", "typeRecycle")[poBatch.sType]
        return CLang.fsT(sKey) (poBatch.sSource = "W" ? " *" : "")
    }

    ; Returns the source folder of a batch, or "(several folders)".
    static fsFromText(poBatch) {
        sDir := poBatch.aItems[1].sOldDir
        for oItem in poBatch.aItems
            if (oItem.sOldDir != sDir)
                return CLang.fsT("several")
        return CWin.fsDirPath(sDir)
    }

    ; Returns the destination of a batch ("" for a rename).
    static fsToText(poBatch) {
        if (poBatch.sType = "recycle")
            return CLang.fsT("recycleBin")
        if (poBatch.sType = "rename")
            return ""
        sDir := poBatch.aItems[1].sNewDir
        for oItem in poBatch.aItems
            if (oItem.sNewDir != sDir)
                return CLang.fsT("several")
        return CWin.fsDirPath(sDir)
    }

    ; Returns the state text of a batch.
    static fsStateText(poBatch, piUndone) {
        if !piUndone
            return ""
        if (piUndone = poBatch.aItems.Length)
            return CLang.fsT("stateUndone")
        return CLang.fsT("statePartial", piUndone, poBatch.aItems.Length)
    }

    ; Returns the "Now" text of an item.
    static fsNowText(poState) {
        switch poState.sState {
            case "done":
                return CLang.fsT("nowDone")
            case "undone":
                return CLang.fsT("nowUndone")
            case "moved":
                return CLang.fsT("nowMoved", poState.sCur)
            case "missing":
                return CLang.fsT("nowMissing")
        }
        return CLang.fsT("nowUnknown")
    }

    ; Undoes or redoes the selected batches.
    ;   psMode - "undo" (newest first) or "redo" (oldest first).
    static fRunSelected(psMode) {
        oCtl := CHistoryWindow.oCtl
        aBatches := []
        iRow := 0
        while (iRow := oCtl.oLvBatches.GetNext(iRow))
            if (iRow <= CHistoryWindow.aRows.Length)
                aBatches.Push(CHistoryWindow.aRows[iRow])
        if !aBatches.Length {
            CUi.fMessage(CLang.fsT("nothingSelected"))
            return
        }
        if (psMode = "redo") {
            aReversed := []
            loop aBatches.Length
                aReversed.Push(aBatches[aBatches.Length - A_Index + 1])
            aBatches := aReversed
        }
        CUndo.fRun(aBatches, psMode, CHistoryWindow.oGui.Hwnd)
        CHistoryWindow.fFill()
    }

    ; Undoes every listed batch from the newest down to the focused one.
    static fUndoUpToHere() {
        oCtl := CHistoryWindow.oCtl
        iRow := oCtl.oLvBatches.GetNext(0, "F")
        if !iRow
            iRow := oCtl.oLvBatches.GetNext(0)
        if (!iRow || iRow > CHistoryWindow.aRows.Length) {
            CUi.fMessage(CLang.fsT("nothingSelected"))
            return
        }
        aBatches := []
        loop iRow
            aBatches.Push(CHistoryWindow.aRows[A_Index])
        CUndo.fRun(aBatches, "undo", CHistoryWindow.oGui.Hwnd)
        CHistoryWindow.fFill()
    }

    ; Shows the helper state at the bottom of the window.
    static fUpdateStatus() {
        if !IsObject(CHistoryWindow.oGui)
            return
        iWatched := CDirWatch.oWatches.Count
        sText := CHelperLink.flIsUp() ? CLang.fsT("statusOk", CHelperLink.fsJournalDrives(), iWatched) : CLang.fsT("statusDown", iWatched)
        CHistoryWindow.oCtl.oTxtStatus.Value := sText CLang.fsT("statusWatchNote")
    }
}

; ===========================================================================
;  CStartup — "Start with Windows": shortcut in the user's Startup folder
; ===========================================================================
; The shortcut has a fixed name, <name>.lnk. One already there is recognized by that name or by the
; script it starts (<name>-*.ahk / .exe), whatever its version or folder, even when that file is gone.
; Nothing is changed by itself: only a click creates, re-points or deletes it.
class CStartup {
    static sName := "ExplorerUndoHistory", sFolder := A_Startup, sOther := ""
    static oText := Map(
        "chk", ["Start with Windows", "Iniciar com o Windows"],
        "chkOther", ["Start with Windows (another copy: click to update)", "Iniciar com o Windows (outra cópia: clique p/ atualizar)"],
        "tip", ["Windows starts now:`n{1}`n`nClick to start this one instead:`n{2}", "O Windows inicia hoje:`n{1}`n`nClique para iniciar este no lugar:`n{2}"],
        "on", ["This script will start with Windows.", "Este script vai iniciar com o Windows."],
        "off", ["This script will no longer start with Windows.", "Este script não inicia mais com o Windows."],
        "failed", ["Could not change the Startup shortcut: {1}", "Não foi possível alterar o atalho de inicialização: {1}"]
    )

    ; Text of psKey in the script's language, with {1}, {2}... filled in.
    static fsText(psKey, paParams*) {
        sText := CStartup.oText[psKey][sLang = "pt" ? 2 : 1]
        for iIndex, xParam in paParams
            sText := StrReplace(sText, "{" iIndex "}", xParam)
        return sText
    }

    ; What Windows starts at logon: "this" script, an "other" copy or version of it (its path in sOther),
    ; or "none".
    static fsState() {
        CStartup.sOther := ""
        lThis := false
        for oLink in CStartup.faLinks() {
            if oLink.lThis
                lThis := true
            else
                CStartup.sOther := oLink.sScript
        }
        return CStartup.sOther != "" ? "other" : lThis ? "this" : "none"
    }

    ; Creates the shortcut, or points it to this script; deletes it when it is this one already.
    ; Returns the message to show.
    static fsToggle() {
        lOff := CStartup.fsState() = "this"
        sError := lOff ? CStartup.fsDelete("") : CStartup.fsCreate()
        return sError != "" ? CStartup.fsText("failed", sError) : CStartup.fsText(lOff ? "off" : "on")
    }

    ; Shortcuts of this program, any version, any folder: [{sLink, sScript, lThis}].
    static faLinks() {
        aFound := []
        sFixed := CStartup.sName ".lnk", iLength := StrLen(CStartup.sName)
        loop files CStartup.fsLongPath(CStartup.sFolder "\*.lnk") {
            sFile := A_LoopFileName, sTarget := "", sArgs := ""
            try FileGetShortcut(CStartup.sFolder "\" sFile, &sTarget, , &sArgs)
            sScript := sTarget
            SplitPath(sTarget, &sFound)
            if (SubStr(sFound, 1, 10) = "AutoHotkey") {   ; AutoHotkey64.exe "script.ahk"
                iEnd := InStr(sArgs, ".ahk")
                sScript := LTrim(SubStr(sArgs, 1, iEnd ? iEnd + 3 : 0), '" ')
                if InStr(sScript, '"')                    ; switches before the script
                    sScript := SubStr(sScript, InStr(sScript, '"', , -1) + 1)
            }
            SplitPath(sScript, &sFound, , &sExt)
            lOurs := SubStr(sFound, 1, iLength) = CStartup.sName && InStr("-. ", SubStr(sFound, iLength + 1, 1)) && (sExt = "ahk" || sExt = "exe")
            if (lOurs || sFile = sFixed)
                aFound.Push({sLink: CStartup.sFolder "\" sFile, sScript: sScript = "" ? CStartup.sFolder "\" sFile : sScript
                    , lThis: sScript = A_ScriptFullPath && CStartup.flExists(sTarget)})
        }
        return aFound
    }

    ; Creates the shortcut to this script, replacing the ones of other copies. Returns "" or the error text.
    static fsCreate() {
        sLink := CStartup.sFolder "\" CStartup.sName ".lnk", sIcon := A_ScriptDir "\" CStartup.sName ".ico"
        try {
            if A_IsCompiled
                FileCreateShortcut(A_ScriptFullPath, sLink, A_ScriptDir, , CStartup.sName)
            else if !CStartup.flExists(sIcon)
                FileCreateShortcut(A_AhkPath, sLink, A_ScriptDir, '"' A_ScriptFullPath '"', CStartup.sName)
            else
                FileCreateShortcut(A_AhkPath, sLink, A_ScriptDir, '"' A_ScriptFullPath '"', CStartup.sName, sIcon)
        } catch as oError
            return oError.Message
        return CStartup.fsDelete(sLink)
    }

    ; Deletes the shortcuts of this program (only shortcuts, never what they point to), except psKeep.
    ; Returns "" or the error text.
    static fsDelete(psKeep) {
        for oLink in CStartup.faLinks()
            if (oLink.sLink != psKeep && !DllCall("DeleteFileW", "WStr", CStartup.fsLongPath(oLink.sLink)))
                return OSError(A_LastError).Message
        return ""
    }

    static flExists(psPath) => psPath != "" && DllCall("GetFileAttributesW", "WStr", CStartup.fsLongPath(psPath), "UInt") != 0xFFFFFFFF

    ; "C:\a" -> "\\?\C:\a", "\\srv\share\a" -> "\\?\UNC\srv\share\a".
    static fsLongPath(psPath) {
        if (SubStr(psPath, 1, 4) = "\\?\")
            return psPath
        return SubStr(psPath, 1, 2) = "\\" ? "\\?\UNC\" SubStr(psPath, 3) : "\\?\" psPath
    }
}

; ===========================================================================
;  CStartupMenu — the "Start with Windows" item of the tray menu
; ===========================================================================
; Checked: Windows starts this script. "(another copy: click to update)", with that copy's path at the
; right: it starts another copy or version, and a click makes it start this one. The item is brought up
; to date each time the tray icon is right-clicked.
class CStartupMenu {
    static oMenu := "", sItem := ""

    ; Adds the item.
    ;   poMenu   - the menu; psBefore - item to insert it before ("1&" = the first), "" = at the end.
    static fAdd(poMenu, psBefore := "") {
        CStartupMenu.oMenu := poMenu, CStartupMenu.sItem := CStartup.fsText("chk")
        fClick := (*) => CStartupMenu.fOnClick()
        if (psBefore = "")
            poMenu.Add(CStartupMenu.sItem, fClick)
        else
            poMenu.Insert(psBefore, CStartupMenu.sItem, fClick)
        CStartupMenu.fRefresh()
        OnMessage(0x404, (pwParam, plParam, *) => CStartupMenu.fOnTrayIcon(plParam))   ; AHK_NOTIFYICON
    }

    ; Right button pressed on the tray icon: the menu opens when it is released. Returns nothing, so
    ; AutoHotkey goes on as usual.
    static fOnTrayIcon(piEvent) {
        if ((piEvent & 0xFFFF) = 0x204)   ; WM_RBUTTONDOWN
            CStartupMenu.fRefresh()
    }

    ; Text and check mark for the shortcut as it is now.
    static fRefresh() {
        sState := CStartup.fsState(), sText := CStartup.fsText("chk")
        if (sState = "other") {
            sPath := CStartup.sOther
            if (StrLen(sPath) > 70)
                sPath := SubStr(sPath, 1, 20) "…" SubStr(sPath, -49)
            sText := CStartup.fsText("chkOther") "`t" StrReplace(sPath, "&", "&&")   ; after the tab: right-aligned
        }
        if !(sText == CStartupMenu.sItem) {
            CStartupMenu.oMenu.Rename(CStartupMenu.sItem, sText)
            CStartupMenu.sItem := sText
        }
        if (sState = "this")
            CStartupMenu.oMenu.Check(sText)
        else
            CStartupMenu.oMenu.Uncheck(sText)
    }

    static fOnClick() {
        sMessage := CStartup.fsToggle()
        CStartupMenu.fRefresh()
        TrayTip(sMessage, CStartup.sName, "Mute")
    }
}

; ===========================================================================
;  CApp — start, tray icon, hotkey and timers (user mode)
; ===========================================================================
class CApp {
    static sSid := ""              ; this user's SID
    static sPipeName := ""         ; \\.\pipe\ExplorerUndoHistory-<SID>
    static oMain := ""             ; hidden window (single instance, device messages)
    static hMain := 0
    static lReplacing := false     ; a new instance is taking over
    static lSyncing := false
    static oFnSync := ""           ; bound fSyncNow (timer)

    ; Starts user mode.
    static fStart() {
        global sHotkeyName
        Persistent()
        CApp.sSid := CWin.fsCurrentUserSid()
        if (CApp.sSid = "") {
            CUi.fMessage(CLang.fsT("errUnexpected", "SID"), 0x10)
            ExitApp(1)
        }
        CApp.sPipeName := CApp.fsPipeName(CApp.sSid)
        CApp.fReplaceOldInstance()
        CStore.fLoad()
        CApp.oFnSync := ObjBindMethod(CApp, "fSyncNow")
        CHistoryWindow.oFnFill := ObjBindMethod(CHistoryWindow, "fFill")
        CHistoryWindow.oFnItems := ObjBindMethod(CHistoryWindow, "fFillItems")
        CApp.fSetupTray()
        HotIf(ObjBindMethod(CApp, "flIsExplorerActive"))
        Hotkey(sHotkeyName, ObjBindMethod(CApp, "fOnHotkey"))
        HotIf()
        OnExit(ObjBindMethod(CApp, "fOnExit"))
        CApp.fWatchFolders()
        SetTimer(ObjBindMethod(CDirWatch, "fPoll"), 250)
        SetTimer(ObjBindMethod(CApp, "fWatchFolders"), 2000)
        SetTimer(ObjBindMethod(CApp, "fHeartbeat"), 30000)
        SetTimer(ObjBindMethod(CApp, "fStartHelper"), -200)
    }

    ; Returns the pipe name of a user.
    static fsPipeName(psSid) => "\\.\pipe\ExplorerUndoHistory-" psSid

    ; Returns the program the helper runs in (the interpreter, or the
    ; compiled script).
    static fsHelperExe() => A_IsCompiled ? A_ScriptFullPath : A_AhkPath

    ; Returns the command line that starts the helper.
    static fsHelperCommand() {
        if A_IsCompiled
            return '"' A_ScriptFullPath '" /helper ' CApp.sSid
        return '"' A_AhkPath '" "' A_ScriptFullPath '" /helper ' CApp.sSid
    }

    ; Keeps one user-mode instance: an older one is asked to close (its
    ; helper stays and serves this one). Creates the hidden window.
    static fReplaceOldInstance() {
        sTitle := "ExplorerUndoHistory-main-" CApp.sSid
        iQuitMsg := DllCall("RegisterWindowMessageW", "str", "ExplorerUndoHistory.Quit", "uint")
        DetectHiddenWindows(true)
        hOld := WinExist(sTitle " ahk_class AutoHotkeyGUI")
        if hOld {
            PostMessage(iQuitMsg, 0, 0, , hOld)
            WinWaitClose(hOld, , 5)
        }
        DetectHiddenWindows(false)
        CApp.oMain := Gui(, sTitle)
        CApp.hMain := CApp.oMain.Hwnd
        OnMessage(iQuitMsg, ObjBindMethod(CApp, "fOnQuitMessage"))
        OnMessage(0x219, ObjBindMethod(CDirWatch, "fxOnDeviceChange"))   ; WM_DEVICECHANGE
    }

    ; A newer instance asked this one to close.
    static fOnQuitMessage(*) {
        CApp.lReplacing := true
        ExitApp(0)
    }

    ; Sets up the tray icon and its menu.
    static fSetupTray() {
        A_TrayMenu.Delete()
        A_TrayMenu.Add(CLang.fsT("menuOpen"), (*) => CHistoryWindow.fShow(""))
        A_TrayMenu.Add(CLang.fsT("menuJournal"), (*) => CJournalDialog.fShow(true))
        A_TrayMenu.Add(CLang.fsT("menuRestart"), (*) => CApp.fRestartHelper())
        A_TrayMenu.Add()
        A_TrayMenu.Add(CLang.fsT("menuTaskCreate"), (*) => CApp.fCreateTask())
        A_TrayMenu.Add(CLang.fsT("menuTaskDelete"), (*) => CApp.fDeleteTask())
        A_TrayMenu.Add()
        CStartupMenu.fAdd(A_TrayMenu)
        A_TrayMenu.Add()
        A_TrayMenu.Add(CLang.fsT("menuExit"), (*) => ExitApp(0))
        A_TrayMenu.Default := CLang.fsT("menuOpen")
        CApp.fUpdateTray()
    }

    ; Own icon: the .ico next to the script, or the one carried by the .exe; shell32 history icon as a fallback.
    static fSetOwnTrayIcon() {
        ; braces: a one-line "try" directly followed by "else" would take it as its own try/else
        if A_IsCompiled {
            try TraySetIcon(A_ScriptFullPath, 1)
        } else if FileExist(A_ScriptDir "\ExplorerUndoHistory.ico") {
            try TraySetIcon(A_ScriptDir "\ExplorerUndoHistory.ico")
        } else {
            try TraySetIcon("shell32.dll", 239)
        }
    }

    ; Shows in the tray icon whether the helper is running.
    static fUpdateTray() {
        global sHotkeyName
        if CHelperLink.flIsUp() {
            A_IconTip := CLang.fsT("trayTip", StrReplace(sHotkeyName, "+", "Shift+"))
            CApp.fSetOwnTrayIcon()
        } else {
            A_IconTip := CLang.fsT("trayTipDown")
            try TraySetIcon("shell32.dll", 78)
        }
        CHistoryWindow.fUpdateStatus()
    }

    ; Hotkey condition: an Explorer window or the Desktop is active.
    static flIsExplorerActive(*) {
        return WinActive("ahk_class CabinetWClass") || WinActive("ahk_class Progman") || WinActive("ahk_class WorkerW") ? true : false
    }

    ; Hotkey: opens the window for the folder of the active Explorer tab.
    static fOnHotkey(*) {
        try
            CHistoryWindow.fShow(CExplorer.fsActiveFolder(WinActive("A")))
        catch Error as oErr
            CUi.fMessage(CLang.fsT("errUnexpected", oErr.Message), 0x10)
    }

    ; Timer, once at start: connects to (or starts) the helper, checks the
    ; journal sizes and reads the journals.
    static fStartHelper(*) {
        if CHelperLink.flConnect(true) {
            CApp.fSyncNow()
            CJournalDialog.fCheckOnStart()
        } else {
            CHelperLink.lNotifiedDown := true
            CApp.fUpdateTray()
            TrayTip(CLang.fsT("trayTipDown"), CLang.fsT("appTitle"), 0x12)
        }
    }

    ; Tray menu: stops the helper and starts it again.
    static fRestartHelper() {
        if CHelperLink.flIsUp() {
            try CHelperLink.oPipe.fsRequest("QUIT")
            CHelperLink.oPipe.fClose()
            CHelperLink.oPipe := ""
            Sleep(300)
        }
        if CHelperLink.flConnect(true)
            CApp.fSyncNow()
        else
            CUi.fMessage(CLang.fsT("helperDown"), 0x30)
        CApp.fUpdateTray()
    }

    ; Reads the new journal entries now and adds them to the history.
    static fSyncNow(*) {
        if (CApp.lSyncing || !CHelperLink.flIsUp())
            return
        CApp.lSyncing := true
        try {
            oResult := CJournalSync.foSync()
            if CHistory.flAddOps(oResult.aOps)
                CHistoryWindow.fOnHistoryChanged()
            else if oResult.aOps.Length
                CStore.fMarkDirty()               ; keep the journal positions
            if oResult.lMore
                SetTimer(CApp.oFnSync, -50)
        }
        CApp.lSyncing := false
    }

    ; Asks for a journal read shortly (several changes become one read).
    static fRequestSync() => SetTimer(CApp.oFnSync, -400)

    ; Timer: checks the helper and reads the journals every 30 seconds.
    static fHeartbeat(*) {
        if CHelperLink.flIsUp() {
            try {
                CHelperLink.fRefreshVolumes()     ; also notices drives plugged in since
                CApp.fSyncNow()
            }
        }
        CHistoryWindow.fUpdateStatus()
    }

    ; Timer: watches the folders open in Explorer.
    static fWatchFolders(*) {
        try CDirWatch.fUpdate(CExplorer.faOpenFolders())
    }

    ; Tray menu: creates the scheduled task (one UAC prompt).
    static fCreateTask() {
        sErr := CTask.fsCreate()
        if (sErr = "") {
            CTask.lStaleWarned := false
            CUi.fMessage(CLang.fsT("taskCreated"))
        } else
            CUi.fMessage(CLang.fsT("taskFailed", sErr), 0x30)
    }

    ; Tray menu: removes the scheduled task (one UAC prompt).
    static fDeleteTask() {
        if !IsObject(CTask.foGet()) {
            CUi.fMessage(CLang.fsT("taskMissing"))
            return
        }
        if CTask.flDelete()
            CUi.fMessage(CLang.fsT("taskDeleted"))
    }

    ; Shows a short balloon.
    static fNotify(psText) {
        TrayTip(psText, CLang.fsT("appTitle"), 0x11)
    }

    ; On exit: saves, stops watching and, unless a new instance takes over,
    ; tells the helper to close.
    static fOnExit(*) {
        try CStore.fSave()
        try CDirWatch.fCloseAll()
        if (!CApp.lReplacing && CHelperLink.flIsUp())
            try CHelperLink.oPipe.fsRequest("QUIT")
    }
}

; ===========================================================================
;  Start (here, after every class definition)
; ===========================================================================
if (A_Args.Length >= 1 && A_Args[1] = "/helper")
    CHelper.fStart(A_Args.Length >= 2 ? A_Args[2] : "")
else
    CApp.fStart()
