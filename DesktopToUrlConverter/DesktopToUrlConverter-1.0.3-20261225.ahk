#Requires AutoHotkey v2.0 64-bit
#SingleInstance Off      ; handled by CInstance: opening a .desktop file must not close the tray instance
#NoTrayIcon              ; shown by CTray in the resident mode only
;@Ahk2Exe-Base ..\v2\AutoHotkey64.exe   ; v2 Unicode 64-bit base, relative to Ahk2Exe's folder
;@Ahk2Exe-SetMainIcon DesktopToUrlConverter.ico
; =============================================================================
;  DesktopToUrlConverter — stays in the tray watching up to two folders for
;  link files in the Linux format (.desktop with Type=Link, as saved by the
;  Chrome extension "Save as Shortcut") and converts them to Windows Internet
;  shortcuts (.url), keeping the creation and modification dates.
;
;  Version 1.0.3 — 2026-12-25
;    1.0.3: the icon blinks while there is any file to handle, also when only
;           files waiting for a decision are left; it also stays while the window
;           is open and for 30 seconds after it is closed. After converting from
;           the tray, the window opens by itself when files are left (it used to
;           be a notification).
;    1.0.2: "Always show tray icon" in the tray menu turns the hiding off.
;    1.0.1: the tray icon is shown only for 1 minute after the start, while
;           something is pending and for 30 seconds after that; the rest of the
;           time it is hidden. Starting the script again restarts it quietly
;           (icon for 1 minute, no window), also when the running one is elevated.
;    1.0.0: first version under this name, rewritten from
;           archive/link-converter-from-.desktop-to-.url-v03.ahk.
;
;  Tray icon:
;    * Hidden while there is nothing to do. It is shown for 1 minute after the
;      script starts, while something is pending or the window is open, and for 30
;      seconds after the last pending file is gone or the window is closed. To reach it at any other time, start the script
;      again (the "Start with Windows" shortcut will do): the new instance
;      replaces the running one and shows its icon for 1 minute.
;    * "Always show tray icon" in its menu (off by default, remembered) keeps the
;      icon permanently; turned off again, the icon stays 30 seconds more.
;    * Blinks between its own black and orange while there are files to handle,
;      ready to convert or waiting for a decision; otherwise it is always black.
;      Its tooltip tells how many files are ready and how many need a decision.
;    * Click: converts what is pending (default), or opens the window, as chosen
;      in the window ("Click on the tray icon"). When something is left after
;      converting, because it needs a decision or failed, the window opens.
;    * Right click: menu with "Open window", "Convert pending files", "Always
;      show tray icon" and "Exit".
;
;  Window (settings and manual operation):
;    * Two folders, each with its own "Include subfolders". Changes are applied
;      and saved at once. The "…" button opens a menu with the user's Desktop and
;      Downloads (their real place in grey at the right) and "Other folder…". A folder can also be dropped on the window (on the
;      second field = folder 2). Closing the window leaves the script in the
;      tray; "Exit" is in the tray menu.
;    * The list shows each file, its situation, its folder, its URL and, when
;      there is one, the shortcut it clashes with and that shortcut's URL. The
;      fields under the list show both URLs in full and what differs.
;    * The URL of the selected file can be edited there before converting, or
;      changed with "Remove ?query" and "Remove #part" (all selected rows, also in
;      the right-click menu); "Restore" brings the original back. The situation is
;      worked out again with the new URL, and any conversion uses it. The .desktop
;      file itself is not changed; the edit is forgotten when the script exits.
;    * "Convert checked" converts the rows that are ready. Rows that need a
;      decision are never converted by it (nor by the tray): use, on the checked
;      ones (or in the right-click menu, on the selected ones):
;        Replace existing - the existing shortcut goes to the Recycle Bin and the
;                           new one takes its name;
;        Keep both        - the new one is saved with a free name, "name (2).url";
;        Discard new      - the .desktop goes to the Recycle Bin, nothing else.
;    * "Start with Windows" (beside the language) creates or deletes a shortcut
;      with a fixed name, DesktopToUrlConverter.lnk, in the user's Startup folder.
;      A shortcut already there is recognized by that name or by the script it
;      starts (DesktopToUrlConverter-*.ahk / .exe), whatever its version or folder,
;      even when that file no longer exists. When it is not this very script, the
;      box is filled instead of checked, the pointer over it shows what is started,
;      and one click makes it start this script. Nothing is changed by itself.
;
;  When a decision is needed:
;    * A .url with the same name already exists, whatever its URL.
;    * The name differs only by a " (1)" style number, as browsers add to
;      repeated downloads, from another .url or pending .desktop in the same
;      folder, AND both URLs are the same page (identical, or different only in
;      the "#..." part). With the same kind of name but another page, the file is
;      converted normally.
;    URLs are compared as: identical / same page, only the #part differs / same
;    path, the ?query differs / different. Scheme and host ignore case.
;
;  Conversion:
;    * The .url is created first, with the exact dates (100 ns) of the .desktop,
;      and an existing file is never overwritten; only then the .desktop goes to
;      the Recycle Bin. When it cannot go, the new .url is removed again. Where
;      there is no Recycle Bin (network drives) Windows asks before deleting.
;    * The .url is plain ASCII with no byte-order mark: characters outside ASCII
;      in the URL are percent-encoded.
;
;  Command line:
;    * file.desktop: opens the link in the browser (http/https only) and asks
;      whether to convert it, as v03 did. The tray instance is not affected.
;    * /show: opens the window at start. Without it the script starts in the tray
;      (the window opens by itself on the very first run). Starting the script
;      while it is already running replaces the running one, like any other start.
;
;  Notes:
;    * Folders are watched with Windows change notifications, so nothing is read
;      while nothing changes. Links and junctions are not followed; Recycle Bin
;      folders are skipped. Long paths work ("\\?\" everywhere); the Recycle Bin
;      does not take them, so such a file goes there from its nearest parent folder
;      with a short enough path.
;    * Settings: DesktopToUrlConverter.ini next to the script.
;
;  Code layout:
;    CLang - texts; CFileApi - paths, dates, Recycle Bin; CLinkFile - reads and
;    writes the link files, compares URLs; CSettings - INI; CScanner - finds and
;    classifies the files; CWatcher - change notifications; CConverter - converts
;    and applies the decisions; CTray - icon and menu; CFolderPicker; CPathMenu; CMainWindow;
;    CStatusVersion; CInstance - one resident instance; CStartup - the
;    Startup shortcut; COpenFile - command line.
; =============================================================================

sAppName := "DesktopToUrlConverter"
sAppVersion := "1.0.3"        ; keep in step with the "Version" line of the header
sAppDate := "2026-12-25"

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

; ===========================================================================
;  CLang — interface texts
; ===========================================================================
class CLang {
    static sLang := "en"

    ; key => [English, Portuguese]; {1}, {2}... are placeholders.
    static oText := Map(
        "appTitle", ["Desktop to URL Converter", "Conversor de .desktop para .url"],
        "lblFolder1", ["Folder 1:", "Pasta 1:"],
        "lblFolder2", ["Folder 2:", "Pasta 2:"],
        "pickFolder", ["Folder to watch for .desktop links:", "Pasta a vigiar em busca de links .desktop:"],
        "menuDesktop", ["Desktop", "Desktop"],
        "menuDownloads", ["Downloads", "Downloads"],
        "menuOther", ["Other folder…", "Outra pasta…"],
        "chkSub", ["Include subfolders", "Incluir subpastas"],
        "lblClick", ["Click on the tray icon:", "Clique no ícone da bandeja:"],
        "rdoConvert", ["Converts the pending files", "Converte os arquivos pendentes"],
        "rdoOpen", ["Opens this window", "Abre esta janela"],
        "btnScan", ["&Search now", "&Buscar agora"],
        "colFile", ["File", "Arquivo"],
        "colState", ["Situation", "Situação"],
        "colFolder", ["Folder", "Pasta"],
        "colUrl", ["URL", "URL"],
        "colOther", ["Existing file", "Arquivo existente"],
        "colOtherUrl", ["Existing URL", "URL existente"],
        "colDate", ["Modified", "Modificado"],
        "stateReady", ["Ready to convert", "Pronto para converter"],
        "stateSame", ["Decide: identical URL", "Decidir: URL idêntica"],
        "stateHash", ["Decide: same page, only the #part differs", "Decidir: mesma página, só muda o #trecho"],
        "stateQuery", ["Decide: same path, the ?query differs", "Decidir: mesmo caminho, muda a ?consulta"],
        "stateDiff", ["Decide: different URL", "Decidir: URL diferente"],
        "stateUnreadable", ["Decide: existing file has no readable URL", "Decidir: arquivo existente sem URL legível"],
        "stateError", ["Failed: {1}", "Falhou: {1}"],
        "stateEdited", ["{1} (URL edited)", "{1} (URL editada)"],
        "lblNew", ["New URL:", "URL nova:"],
        "lblOther", ["Existing URL:", "URL existente:"],
        "lblDiff", ["Difference:", "Diferença:"],
        "btnNoQuery", ["Remove ?&query", "Remover ?&query"],
        "btnNoHash", ["Remove #&part", "Remover #&hash"],
        "btnRestore", ["Res&tore", "Res&taurar"],
        "detNone", ["(nothing)", "(nada)"],
        "btnAll", ["Check &all", "&Marcar todos"],
        "btnNone", ["&Uncheck all", "&Desmarcar todos"],
        "btnReplace", ["&Replace existing", "Substituir e&xistente"],
        "btnKeep", ["&Keep both", "Manter os &dois"],
        "btnDiscard", ["&Discard new", "Descartar &novo"],
        "btnConvert", ["&Convert checked", "&Converter marcados"],
        "chkStartup", ["Start with Windows", "Iniciar com o Windows"],
        "chkStartupOther", ["Start with Windows (another copy: click to update)", "Iniciar com o Windows (outra cópia: clique p/ atualizar)"],
        "tipStartup", ["Windows starts now:`n{1}`n`nClick to start this one instead:`n{2}", "O Windows inicia hoje:`n{1}`n`nClique para iniciar este no lugar:`n{2}"],
        "stStartupOn", ["This script will start with Windows.", "Este script vai iniciar com o Windows."],
        "stStartupOff", ["This script will no longer start with Windows.", "Este script não inicia mais com o Windows."],
        "stStartupFailed", ["Could not change the Startup shortcut: {1}", "Não foi possível alterar o atalho de inicialização: {1}"],
        "btnAdmin", ["Restart as administrator...", "Reexecutar como administrador..."],
        "stCanceled", ["Restart as administrator cancelled.", "Reexecução como administrador cancelada."],
        "stNoFolder", ["Choose at least one folder.", "Escolha ao menos uma pasta."],
        "stMissing", ["Folder not found: {1}", "Pasta não encontrada: {1}"],
        "stSearching", ["Searching…", "Buscando…"],
        "stNothing", ["Waiting: nothing to convert.", "Em espera: nada para converter."],
        "stFound", ["{1} ready to convert, {2} to decide.", "{1} para converter, {2} para decidir."],
        "stDone", ["{1} done, {2} failed.", "{1} concluído(s), {2} com falha."],
        "tipNothing", ["Nothing to convert", "Nada para converter"],
        "trayOpen", ["&Open window (settings and manual conversion)", "&Abrir janela (configurações e conversão manual)"],
        "trayConvert", ["&Convert pending files", "&Converter arquivos pendentes"],
        "trayAlways", ["&Always show tray icon", "&Manter ícone sempre visível"],
        "trayExit", ["E&xit", "&Sair"],
        "menuOpenUrl", ["Open &link in the browser", "Abrir &link no navegador"],
        "menuOpenOther", ["Open &existing link in the browser", "Abrir link &existente no navegador"],
        "menuCopy", ["C&opy URL", "C&opiar URL"],
        "menuShow", ["Show in &Explorer", "Mostrar no &Explorer"],
        "versionCopied", ["copied", "copiado"],
        "errNotLink", ["it is not a .desktop link with a URL", "não é um link .desktop com URL"],
        "errRecycle", ["could not be sent to the Recycle Bin: {1} ({2})", "não pôde ir para a Lixeira: {1} ({2})"],
        "errRecycleLong", ["the path is too long for the Recycle Bin: {1}", "caminho longo demais para a Lixeira: {1}"],
        "errRunning", ["The program is already running, probably as administrator, and could not be replaced.`n`nRun this one as administrator to replace it.",
            "O programa já está em execução, provavelmente como administrador, e não pôde ser substituído.`n`nExecute este como administrador para substituí-lo."],
        "cliMissing", ["File not found:`n{1}", "Arquivo não encontrado:`n{1}"],
        "cliBad", ["This file is not a .desktop link with a URL:`n{1}", "Este arquivo não é um link .desktop com URL:`n{1}"],
        "cliAsk", ["{1}`n`nConvert this .desktop file to a Windows shortcut (.url), keeping its dates?",
            "{1}`n`nConverter este arquivo .desktop para um atalho do Windows (.url), mantendo as datas?"],
        "cliClash", ["{1}`n`n{2} already exists:`n{3}`n`nYes = replace it (it goes to the Recycle Bin)`nNo = keep both`nCancel = do nothing",
            "{1}`n`n{2} já existe:`n{3}`n`nSim = substituir (ele vai para a Lixeira)`nNão = manter os dois`nCancelar = não fazer nada"],
        "cliFailed", ["Could not convert the file: {1}", "Não foi possível converter o arquivo: {1}"]
    )

    ; Returns the text of psKey in the current language with {1}, {2}... filled in.
    static fsText(psKey, paParams*) {
        sText := CLang.oText[psKey][CLang.sLang = "pt" ? 2 : 1]
        for iIndex, xParam in paParams
            sText := StrReplace(sText, "{" iIndex "}", xParam)
        return sText
    }
}

; ===========================================================================
;  CFileApi — long paths, dates, folder listing, Recycle Bin
; ===========================================================================
class CFileApi {
    ; "C:\a" -> "\\?\C:\a", "\\srv\share\a" -> "\\?\UNC\srv\share\a".
    static fsLongPath(psPath) {
        if SubStr(psPath, 1, 4) = "\\?\"
            return psPath
        if SubStr(psPath, 1, 2) = "\\"
            return "\\?\UNC\" SubStr(psPath, 3)
        return "\\?\" psPath
    }

    static fsJoin(psDir, psName) => (SubStr(psDir, -1) = "\" ? psDir psName : psDir "\" psName)

    ; Full path, without a backslash at the end (except "C:\"). It may not exist.
    static fsFullPath(psPath) {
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
        return sPath
    }

    static fiAttributes(psPath) => DllCall("GetFileAttributesW", "WStr", CFileApi.fsLongPath(psPath), "UInt")
    static flExists(psPath) => CFileApi.fiAttributes(psPath) != 0xFFFFFFFF
    static flIsFolder(psPath) => psPath != "" && (iAttr := CFileApi.fiAttributes(psPath)) != 0xFFFFFFFF && (iAttr & 0x10) != 0

    ; Lists a folder. psPattern - "*" or a wildcard name.
    ; Returns an array of {sName, iAttr, iTag, iModified} (dates as FILETIME, UTC).
    static faList(psDir, psPattern) {
        aFound := []
        oData := Buffer(592, 0)   ; WIN32_FIND_DATAW
        ; FindExInfoBasic, FindExSearchNameMatch, FIND_FIRST_EX_LARGE_FETCH
        hFind := DllCall("FindFirstFileExW", "WStr", CFileApi.fsLongPath(CFileApi.fsJoin(psDir, psPattern)), "Int", 1, "Ptr", oData,
            "Int", 0, "Ptr", 0, "UInt", 2, "Ptr")
        if hFind = -1
            return aFound
        loop {
            sName := StrGet(oData.Ptr + 44, 260, "UTF-16")
            if sName != "." && sName != ".."
                aFound.Push({sName: sName, iAttr: NumGet(oData, 0, "UInt"), iTag: NumGet(oData, 36, "UInt"), iModified: NumGet(oData, 20, "Int64")})
        } until !DllCall("FindNextFileW", "Ptr", hFind, "Ptr", oData)
        DllCall("FindClose", "Ptr", hFind)
        return aFound
    }

    ; Whole content (up to 1 MB) of a text file: UTF-16 with BOM, or UTF-8. Throws when it cannot be read.
    static fsReadText(psPath) {
        oData := FileRead(CFileApi.fsLongPath(psPath), "RAW m1048576")
        if oData.Size >= 2 && NumGet(oData, 0, "UShort") = 0xFEFF
            return StrGet(oData.Ptr + 2, (oData.Size - 2) // 2, "UTF-16")
        iSkip := oData.Size >= 3 && NumGet(oData, 0, "UShort") = 0xBBEF && NumGet(oData, 2, "UChar") = 0xBF ? 3 : 0
        return oData.Size = iSkip ? "" : StrGet(oData.Ptr + iSkip, oData.Size - iSkip, "UTF-8")
    }

    ; Creation and modification dates of a file: {iCreated, iModified} (FILETIME), or "" when it is gone.
    static foDates(psPath) {
        oData := Buffer(36, 0)   ; WIN32_FILE_ATTRIBUTE_DATA
        if !DllCall("GetFileAttributesExW", "WStr", CFileApi.fsLongPath(psPath), "Int", 0, "Ptr", oData)
            return ""
        return {iCreated: NumGet(oData, 4, "Int64"), iModified: NumGet(oData, 20, "Int64")}
    }

    ; Creates a file (never overwrites one) with the given ASCII text and dates. Returns "" or the error text.
    static fsCreateFile(psPath, psText, poDates) {
        sLong := CFileApi.fsLongPath(psPath)
        ; GENERIC_WRITE, no sharing, CREATE_NEW
        hFile := DllCall("CreateFileW", "WStr", sLong, "UInt", 0x40000000, "UInt", 0, "Ptr", 0, "UInt", 1, "UInt", 0x80, "Ptr", 0, "Ptr")
        if hFile = -1
            return OSError(A_LastError).Message
        oBytes := Buffer(StrPut(psText, "UTF-8") - 1)
        StrPut(psText, oBytes, oBytes.Size, "UTF-8")
        iError := 0, iWritten := 0
        if !DllCall("WriteFile", "Ptr", hFile, "Ptr", oBytes, "UInt", oBytes.Size, "UInt*", &iWritten, "Ptr", 0)
            iError := A_LastError
        else if !DllCall("SetFileTime", "Ptr", hFile, "Int64*", poDates.iCreated, "Ptr", 0, "Int64*", poDates.iModified)
            iError := A_LastError
        DllCall("CloseHandle", "Ptr", hFile)
        if !iError
            return ""
        DllCall("DeleteFileW", "WStr", sLong)   ; ours, incomplete
        return OSError(iError).Message
    }

    ; Sends one file to the Recycle Bin. Returns "" or the error text. Where the drive has no bin, Windows
    ; asks before deleting permanently (FOF_WANTNUKEWARNING).
    static fsRecycle(psPath) {
        SplitPath(psPath, &sName)
        ; SHFileOperation does not take \\?\ paths: long paths go by their short (8.3) form or, on drives
        ; without short names, from a parent folder (fsRecycleLong)
        sShellPath := psPath
        if StrLen(psPath) > 259 {
            oShort := Buffer(2 * 32768, 0)
            sShellPath := DllCall("GetShortPathNameW", "WStr", CFileApi.fsLongPath(psPath), "Ptr", oShort, "UInt", 32768) ? StrGet(oShort) : psPath
            sShellPath := SubStr(sShellPath, 1, 8) = "\\?\UNC\" ? "\\" SubStr(sShellPath, 9) : SubStr(sShellPath, 1, 4) = "\\?\" ? SubStr(sShellPath, 5) : sShellPath
            if StrLen(sShellPath) > 259
                return CFileApi.fsRecycleLong(psPath)
        }
        oFrom := Buffer((StrLen(sShellPath) + 2) * 2, 0)   ; double-NUL-terminated
        StrPut(sShellPath, oFrom, "UTF-16")
        oOperation := Buffer(56, 0)                   ; SHFILEOPSTRUCTW (x64)
        NumPut("UInt", 3, oOperation, 8)              ; FO_DELETE
        NumPut("Ptr", oFrom.Ptr, oOperation, 16)
        ; FOF_ALLOWUNDO | FOF_NOCONFIRMATION | FOF_WANTNUKEWARNING | FOF_SILENT | FOF_NOERRORUI
        NumPut("UShort", 0x40 | 0x10 | 0x4000 | 0x4 | 0x400, oOperation, 32)
        iResult := DllCall("shell32\SHFileOperationW", "Ptr", oOperation, "Int")
        if iResult || NumGet(oOperation, 36, "Int") || CFileApi.flExists(psPath)
            return CLang.fsText("errRecycle", sName, Format("0x{:X}", iResult))
        return ""
    }

    ; Recycle Bin for a path too long for it: the file is moved up to the nearest parent folder where its path
    ; fits and goes to the bin from there (so "Restore" puts it in that folder). Moved back when that fails.
    static fsRecycleLong(psPath) {
        SplitPath(psPath, &sName, &sDir, &sExt, &sStem)
        sParent := sDir
        while StrLen(sParent) + StrLen(sName) > 250 {
            SplitPath(sParent, , &sUp)
            if sUp = "" || StrLen(sUp) >= StrLen(sParent)
                return CLang.fsText("errRecycleLong", sName)
            sParent := sUp
        }
        sMoved := CFileApi.fsJoin(sParent, sName), iNumber := 2
        while CFileApi.flExists(sMoved)
            sMoved := CFileApi.fsJoin(sParent, sStem " (" iNumber++ ")." sExt)
        if !DllCall("MoveFileW", "WStr", CFileApi.fsLongPath(psPath), "WStr", CFileApi.fsLongPath(sMoved))
            return CLang.fsText("errRecycle", sName, OSError(A_LastError).Message)
        sError := CFileApi.fsRecycle(sMoved)
        if sError != "" && CFileApi.flExists(sMoved)
            DllCall("MoveFileW", "WStr", CFileApi.fsLongPath(sMoved), "WStr", CFileApi.fsLongPath(psPath))
        return sError
    }

    static fiNow() {
        iNow := 0
        DllCall("GetSystemTimeAsFileTime", "Int64*", &iNow)
        return iNow
    }

    ; FILETIME (UTC) -> "2026-12-24 09:30:00", local time.
    static fsTimeText(piTime) {
        oUtc := Buffer(16, 0), oLocal := Buffer(16, 0)
        if !DllCall("FileTimeToSystemTime", "Int64*", piTime, "Ptr", oUtc)
            || !DllCall("SystemTimeToTzSpecificLocalTime", "Ptr", 0, "Ptr", oUtc, "Ptr", oLocal)
            return ""
        return Format("{:04}-{:02}-{:02} {:02}:{:02}:{:02}", NumGet(oLocal, 0, "UShort"), NumGet(oLocal, 2, "UShort"), NumGet(oLocal, 6, "UShort"),
            NumGet(oLocal, 8, "UShort"), NumGet(oLocal, 10, "UShort"), NumGet(oLocal, 12, "UShort"))
    }

    ; Where a folder of the user really is, wherever it was moved to. psName - "Desktop" or "Downloads".
    static fsUserFolder(psName) {
        sGuid := psName = "Desktop" ? "{B4BFCC3A-DB2C-424C-B029-7FE99A87C641}" : "{374DE290-123F-4565-9164-39C4925E467B}"
        oGuid := Buffer(16, 0), pPath := 0, sPath := ""
        DllCall("ole32\CLSIDFromString", "WStr", sGuid, "Ptr", oGuid)
        if DllCall("shell32\SHGetKnownFolderPath", "Ptr", oGuid, "UInt", 0, "Ptr", 0, "Ptr*", &pPath, "Int") = 0
            sPath := StrGet(pPath, "UTF-16")
        DllCall("ole32\CoTaskMemFree", "Ptr", pPath)
        return sPath
    }
}

; ===========================================================================
;  CLinkFile — reads .desktop and .url files, compares URLs
; ===========================================================================
; Only string functions here: AutoHotkey's RegEx fails on some texts (PCRE error -10).
class CLinkFile {
    ; URL of a .desktop file with Type=Link, or "" when it is something else or cannot be read.
    static fsDesktopUrl(psPath) {
        oKeys := CLinkFile.foKeys(psPath, "[Desktop Entry]")
        if oKeys.Get("type", "") != "Link"
            return ""
        ; escapes of the Desktop Entry format; Chr(1) guards "\\" from the next replacements
        sUrl := StrReplace(oKeys.Get("url", ""), "\\", Chr(1))
        sUrl := StrReplace(StrReplace(sUrl, "\s", " "), Chr(1), "\")
        return CLinkFile.fsEncode(Trim(sUrl))
    }

    ; URL of a .url file, or "".
    static fsShortcutUrl(psPath) => CLinkFile.fsEncode(CLinkFile.foKeys(psPath, "[InternetShortcut]").Get("url", ""))

    static fsShortcutText(psUrl) => "[InternetShortcut]`r`nURL=" psUrl "`r`n"

    ; Keys (lower case) and values of one section; empty Map when the file cannot be read.
    static foKeys(psPath, psSection) {
        oKeys := Map(), lInside := false
        try sText := CFileApi.fsReadText(psPath)
        catch
            return oKeys
        loop parse sText, "`n", "`r" {
            sLine := Trim(A_LoopField)
            if SubStr(sLine, 1, 1) = "[" {
                lInside := sLine = psSection
                continue
            }
            iEqual := InStr(sLine, "=")
            if !lInside || !iEqual || SubStr(sLine, 1, 1) = "#" || SubStr(sLine, 1, 1) = ";"
                continue
            sKey := StrLower(RTrim(SubStr(sLine, 1, iEqual - 1)))
            if !oKeys.Has(sKey)
                oKeys[sKey] := LTrim(SubStr(sLine, iEqual + 1))
        }
        return oKeys
    }

    ; Percent-encodes (UTF-8) spaces, control characters and everything outside ASCII.
    static fsEncode(psUrl) {
        oBytes := Buffer(StrPut(psUrl, "UTF-8"), 0), sOut := ""
        StrPut(psUrl, oBytes, "UTF-8")
        loop oBytes.Size - 1 {
            iByte := NumGet(oBytes, A_Index - 1, "UChar")
            sOut .= iByte > 0x20 && iByte < 0x7F ? Chr(iByte) : Format("%{:02X}", iByte)
        }
        return sOut
    }

    static flIsWeb(psUrl) => SubStr(psUrl, 1, 7) = "http://" || SubStr(psUrl, 1, 8) = "https://"

    ; Splits a URL: {sPath: scheme and host in lower case + path, sQuery: "?...", sHash: "#..."}.
    static foParts(psUrl) {
        sHash := "", sQuery := "", sPath := psUrl
        if iPos := InStr(sPath, "#")
            sHash := SubStr(sPath, iPos), sPath := SubStr(sPath, 1, iPos - 1)
        if iPos := InStr(sPath, "?")
            sQuery := SubStr(sPath, iPos), sPath := SubStr(sPath, 1, iPos - 1)
        if iPos := InStr(sPath, "://") {
            iSlash := InStr(sPath, "/", , iPos + 3)
            sPath := iSlash ? StrLower(SubStr(sPath, 1, iSlash - 1)) SubStr(sPath, iSlash) : StrLower(sPath) "/"
        }
        return {sPath: sPath, sQuery: sQuery, sHash: sHash}
    }

    ; Compares two URLs: "Same", "Hash" (only the #part differs), "Query" (same path), "Diff" or
    ; "Unreadable" (the second is empty). The words complete the text keys "state...".
    static fsCompare(psNew, psOther) {
        if psOther = ""
            return "Unreadable"
        oNew := CLinkFile.foParts(psNew), oOther := CLinkFile.foParts(psOther)
        if !(oNew.sPath == oOther.sPath)
            return "Diff"
        if !(oNew.sQuery == oOther.sQuery)
            return "Query"
        return oNew.sHash == oOther.sHash ? "Same" : "Hash"
    }

    ; "page (2)" -> "page": the name without the number added to repeated downloads.
    static fsBaseName(psStem) {
        iOpen := InStr(psStem, " (", , -1)
        if iOpen < 2 || SubStr(psStem, -1) != ")"
            return psStem
        sNumber := SubStr(psStem, iOpen + 2, StrLen(psStem) - iOpen - 2)
        return sNumber != "" && StrLen(sNumber) <= 3 && IsDigit(sNumber) ? SubStr(psStem, 1, iOpen - 1) : psStem
    }
}

; ===========================================================================
;  CSettings — DesktopToUrlConverter.ini next to the script
; ===========================================================================
class CSettings {
    static sFile := A_ScriptDir "\DesktopToUrlConverter.ini"
    static aFolders := ["", ""], aSubfolders := [false, false], lClickConverts := true, lAlwaysShowIcon := false, lFirstRun := false

    static fLoad() {
        CSettings.lFirstRun := !FileExist(CSettings.sFile)
        if CSettings.lFirstRun {
            CSettings.aFolders[1] := CFileApi.fsUserFolder("Downloads")
            return
        }
        CLang.sLang := CSettings.fsRead("Language", "en") = "pt" ? "pt" : "en"
        CSettings.lClickConverts := CSettings.fsRead("TrayClick", "convert") != "open"
        CSettings.lAlwaysShowIcon := CSettings.fsRead("AlwaysShowIcon", "0") = "1"
        loop 2 {
            CSettings.aFolders[A_Index] := CSettings.fsRead("Folder" A_Index, "")
            CSettings.aSubfolders[A_Index] := CSettings.fsRead("Subfolders" A_Index, "0") = "1"
        }
    }

    static fsRead(psKey, psDefault) {
        try return IniRead(CSettings.sFile, "Settings", psKey, psDefault)
        return psDefault
    }

    static fSave() {
        try {
            if !FileExist(CSettings.sFile)
                FileAppend("[Settings]`r`n", CSettings.sFile, "UTF-16")   ; UTF-16 so any folder name is kept
            IniWrite(CLang.sLang, CSettings.sFile, "Settings", "Language")
            IniWrite(CSettings.lClickConverts ? "convert" : "open", CSettings.sFile, "Settings", "TrayClick")
            IniWrite(CSettings.lAlwaysShowIcon ? 1 : 0, CSettings.sFile, "Settings", "AlwaysShowIcon")
            loop 2 {
                IniWrite(CSettings.aFolders[A_Index], CSettings.sFile, "Settings", "Folder" A_Index)
                IniWrite(CSettings.aSubfolders[A_Index] ? 1 : 0, CSettings.sFile, "Settings", "Subfolders" A_Index)
            }
        }
    }
}

; ===========================================================================
;  CScanner — finds the .desktop links and tells which need a decision
; ===========================================================================
class CScanner {
    ; Items: {sPath, sDir, sName, sStem, sUrl, iModified, sState, sOther, sOtherUrl}.
    ; sUrl is the edited URL when there is one in oEdits (path => URL).
    ; sState = "Ready", or what CLinkFile.fsCompare said about sOther (file name in the same folder).
    static aItems := [], oErrors := Map(), oEdits := Map(), lBusy := false, lPending := false, iLastMs := 0

    ; Asks for a scan soon. Several requests become one; after a slow scan (huge trees) the next waits longer.
    static fRequest(piDelay := 800) {
        if CScanner.lPending
            return
        CScanner.lPending := true
        SetTimer(CScanner.foTimer(), -Max(piDelay, Min(CScanner.iLastMs * 10, 60000)))
    }

    static foTimer() {
        static oTimer := ObjBindMethod(CScanner, "fOnTimer")
        return oTimer
    }

    static fOnTimer() {
        CScanner.lPending := false
        if CScanner.lBusy
            CScanner.fRequest()
        else
            CScanner.fScan()
    }

    ; Reads the folders now and updates the window and the tray. Not to be called while lBusy.
    static fScan() {
        CScanner.lBusy := true
        iStart := A_TickCount, lRetry := false
        aItems := [], oSeen := Map(), oByDir := Map()
        oSeen.CaseSense := "Off", oByDir.CaseSense := "Off"
        loop 2 {
            iFolder := A_Index
            if !CFileApi.flIsFolder(CSettings.aFolders[iFolder])
                continue
            aDirs := [CSettings.aFolders[iFolder]]
            while aDirs.Length {
                sDir := aDirs.Pop()
                for oEntry in CFileApi.faList(sDir, CSettings.aSubfolders[iFolder] ? "*" : "*.desktop") {
                    sPath := CFileApi.fsJoin(sDir, oEntry.sName)
                    if oEntry.iAttr & 0x10 {
                        ; links and junctions (name surrogate tags) are not followed; cloud folders are
                        lLink := (oEntry.iAttr & 0x400) && (oEntry.iTag & 0x20000000)
                        if CSettings.aSubfolders[iFolder] && !lLink && oEntry.sName != "$RECYCLE.BIN" && oEntry.sName != "System Volume Information"
                            aDirs.Push(sPath)
                        continue
                    }
                    if SubStr(oEntry.sName, -8) != ".desktop" || oSeen.Has(sPath)
                        continue
                    oSeen[sPath] := true
                    sUrl := CLinkFile.fsDesktopUrl(sPath)
                    if sUrl = "" {
                        ; just created and still being written? look again shortly
                        if Abs(CFileApi.fiNow() - oEntry.iModified) < 600000000   ; 60 s
                            lRetry := true
                        continue
                    }
                    oItem := {sPath: sPath, sDir: sDir, sName: oEntry.sName, sStem: SubStr(oEntry.sName, 1, -8), sUrl: CScanner.oEdits.Get(sPath, sUrl),
                        iModified: oEntry.iModified, sState: "Ready", sOther: "", sOtherUrl: ""}
                    if !oByDir.Has(sDir)
                        oByDir[sDir] := []
                    oByDir[sDir].Push(oItem)
                }
            }
        }
        for sDir, aInDir in oByDir {
            CScanner.fSortByLength(aInDir)   ; "page" before "page (1)"
            for iIndex, oItem in aInDir {
                CScanner.fClassify(oItem, aInDir, iIndex)
                aItems.Push(oItem)
            }
        }
        for oMap in [CScanner.oErrors, CScanner.oEdits]
            for sPath in CScanner.faKeys(oMap)
                if !oSeen.Has(sPath)
                    oMap.Delete(sPath)
        CScanner.aItems := aItems
        CScanner.iLastMs := A_TickCount - iStart
        CScanner.lBusy := false
        CMainWindow.fRefresh()
        CTray.fUpdate()
        if lRetry
            CScanner.fRequest(3000)
    }

    ; Changes the URL an item will be converted with ("" = back to the one in the file) and classifies the
    ; files of its folder again. The caller refreshes the window.
    static fSetUrl(poItem, psUrl) {
        sFileUrl := CLinkFile.fsDesktopUrl(poItem.sPath)
        if psUrl = "" || psUrl == sFileUrl {
            if CScanner.oEdits.Has(poItem.sPath)
                CScanner.oEdits.Delete(poItem.sPath)
            psUrl := sFileUrl = "" ? poItem.sUrl : sFileUrl
        } else
            CScanner.oEdits[poItem.sPath] := psUrl
        poItem.sUrl := psUrl
        aInDir := []
        for oItem in CScanner.aItems   ; same order as in fScan
            if oItem.sDir = poItem.sDir
                aInDir.Push(oItem)
        for iIndex, oItem in aInDir {
            oItem.sState := "Ready", oItem.sOther := "", oItem.sOtherUrl := ""
            CScanner.fClassify(oItem, aInDir, iIndex)
        }
    }

    static faKeys(poMap) {
        aKeys := []
        for xKey in poMap
            aKeys.Push(xKey)
        return aKeys
    }

    static fSortByLength(paItems) {
        loop paItems.Length - 1 {
            iPos := A_Index + 1, oItem := paItems[iPos]
            while iPos > 1 && StrLen(paItems[iPos - 1].sName) > StrLen(oItem.sName)
                paItems[iPos] := paItems[iPos - 1], iPos--
            paItems[iPos] := oItem
        }
    }

    ; Fills sState, sOther and sOtherUrl of an item (rules in the header, "When a decision is needed").
    ;   paInDir - the items of the same folder; only the ones before piIndex are compared.
    static fClassify(poItem, paInDir, piIndex) {
        sExact := poItem.sStem ".url"
        if CFileApi.flExists(CFileApi.fsJoin(poItem.sDir, sExact)) {
            poItem.sOther := sExact
            poItem.sOtherUrl := CLinkFile.fsShortcutUrl(CFileApi.fsJoin(poItem.sDir, sExact))
            poItem.sState := CLinkFile.fsCompare(poItem.sUrl, poItem.sOtherUrl)
            return
        }
        sBase := CLinkFile.fsBaseName(poItem.sStem)
        aSimilar := []
        for oEntry in CFileApi.faList(poItem.sDir, sBase "*.url")
            if SubStr(oEntry.sName, -4) = ".url" && !(oEntry.iAttr & 0x10) && CLinkFile.fsBaseName(SubStr(oEntry.sName, 1, -4)) = sBase
                aSimilar.Push([oEntry.sName, CLinkFile.fsShortcutUrl(CFileApi.fsJoin(poItem.sDir, oEntry.sName))])
        loop piIndex - 1
            if CLinkFile.fsBaseName(paInDir[A_Index].sStem) = sBase
                aSimilar.Push([paInDir[A_Index].sName, paInDir[A_Index].sUrl])
        for aOther in aSimilar {
            sState := CLinkFile.fsCompare(poItem.sUrl, aOther[2])
            if sState != "Same" && (sState != "Hash" || poItem.sState = "Hash")
                continue
            poItem.sState := sState, poItem.sOther := aOther[1], poItem.sOtherUrl := aOther[2]
            if sState = "Same"
                return
        }
    }

    static fiCount(plReady) {
        iCount := 0
        for oItem in CScanner.aItems
            iCount += (oItem.sState = "Ready") = plReady
        return iCount
    }
}

; ===========================================================================
;  CWatcher — Windows change notifications for the two folders
; ===========================================================================
class CWatcher {
    static aHandles := [0, 0], iTicks := 0

    ; (Re)starts watching the folders in CSettings.
    static fStart() {
        static oTimer := ObjBindMethod(CWatcher, "fOnTimer")
        loop 2
            CWatcher.fClose(A_Index), CWatcher.fOpen(A_Index)
        CWatcher.iTicks := 0
        SetTimer(oTimer, 500)
    }

    static fClose(piFolder) {
        if CWatcher.aHandles[piFolder]
            DllCall("FindCloseChangeNotification", "Ptr", CWatcher.aHandles[piFolder])
        CWatcher.aHandles[piFolder] := 0
    }

    static fOpen(piFolder) {
        if !CFileApi.flIsFolder(CSettings.aFolders[piFolder])
            return
        ; file and folder names created, renamed or deleted
        hWatch := DllCall("FindFirstChangeNotificationW", "WStr", CFileApi.fsLongPath(CSettings.aFolders[piFolder]),
            "Int", CSettings.aSubfolders[piFolder] ? 1 : 0, "UInt", 0x3, "Ptr")
        CWatcher.aHandles[piFolder] := hWatch = -1 ? 0 : hWatch
    }

    ; Every 500 ms: asks the handles whether something changed. Every 10 s: folders that appeared or
    ; disappeared; one that exists but cannot be watched (some network drives) is simply read again.
    static fOnTimer() {
        CWatcher.iTicks++
        lCheck := Mod(CWatcher.iTicks, 20) = 0
        loop 2 {
            hWatch := CWatcher.aHandles[A_Index]
            if hWatch && DllCall("WaitForSingleObject", "Ptr", hWatch, "UInt", 0, "UInt") = 0 {
                CScanner.fRequest()
                if !DllCall("FindNextChangeNotification", "Ptr", hWatch)
                    CWatcher.fClose(A_Index)
            }
            if !lCheck || CSettings.aFolders[A_Index] = ""
                continue
            lExists := CFileApi.flIsFolder(CSettings.aFolders[A_Index])
            if CWatcher.aHandles[A_Index] && !lExists
                CWatcher.fClose(A_Index), CScanner.fRequest()
            else if !CWatcher.aHandles[A_Index] && lExists
                CWatcher.fOpen(A_Index), CScanner.fRequest()
        }
    }
}

; ===========================================================================
;  CConverter — conversion and decisions
; ===========================================================================
class CConverter {
    ; Applies an action to items and scans again. Does nothing while busy.
    ;   psAction - "convert" (ready items only), "replace", "keep" or "discard" (items to decide only).
    ; Returns {iDone, iFailed}, or "" when busy.
    static foRun(paItems, psAction) {
        if CScanner.lBusy
            return ""
        CScanner.lBusy := true
        iDone := 0, iFailed := 0
        for oItem in paItems {
            if (oItem.sState = "Ready") != (psAction = "convert")
                continue
            try sError := CConverter.fsApply(oItem, psAction)
            catch as oError
                sError := oError.Message
            if sError = "" {
                iDone++
                if CScanner.oErrors.Has(oItem.sPath)
                    CScanner.oErrors.Delete(oItem.sPath)
            } else {
                iFailed++
                CScanner.oErrors[oItem.sPath] := sError
            }
        }
        CScanner.lBusy := false
        if CInstance.lQuit
            ExitApp()
        CScanner.fScan()
        return {iDone: iDone, iFailed: iFailed}
    }

    ; Returns "" or the error text.
    static fsApply(poItem, psAction) {
        if psAction = "discard"
            return CFileApi.fsRecycle(poItem.sPath)
        ; read again: the file may have changed since the scan
        sUrl := CLinkFile.fsDesktopUrl(poItem.sPath)
        oDates := CFileApi.foDates(poItem.sPath)
        if sUrl = "" || !IsObject(oDates)
            return CLang.fsText("errNotLink")
        sUrl := CScanner.oEdits.Get(poItem.sPath, sUrl)
        sTarget := CFileApi.fsJoin(poItem.sDir, poItem.sStem ".url")
        if psAction = "replace" {
            sOther := CFileApi.fsJoin(poItem.sDir, poItem.sOther)
            if CFileApi.flExists(sOther) {
                sError := CFileApi.fsRecycle(sOther)
                if sError != ""
                    return sError
            }
            ; the new shortcut takes the name of the replaced one
            sName := SubStr(poItem.sOther, 1, InStr(poItem.sOther, ".", , -1) - 1) ".url"
            if !CFileApi.flExists(CFileApi.fsJoin(poItem.sDir, sName))
                sTarget := CFileApi.fsJoin(poItem.sDir, sName)
        } else if psAction = "keep" {
            iNumber := 2, sBase := CLinkFile.fsBaseName(poItem.sStem)
            while CFileApi.flExists(sTarget)
                sTarget := CFileApi.fsJoin(poItem.sDir, sBase " (" iNumber++ ").url")
        }
        ; fails when sTarget exists: nothing is ever overwritten
        sError := CFileApi.fsCreateFile(sTarget, CLinkFile.fsShortcutText(sUrl), oDates)
        if sError != ""
            return sError
        sError := CFileApi.fsRecycle(poItem.sPath)
        if sError != "" && CFileApi.flExists(poItem.sPath)
            DllCall("DeleteFileW", "WStr", CFileApi.fsLongPath(sTarget))   ; the .desktop stays: take the new .url back
        return sError
    }
}

; ===========================================================================
;  CTray — icon (shown only when useful), blinking, menu
; ===========================================================================
class CTray {
    static oIcons := Map(), lBlinkOn := false, sShown := ""
    static iStartMs := 60000, iAfterMs := 30000        ; how long the icon stays: after the start, after the last pending file
    static lPending := false, iShowUntil := 0          ; something pending now; A_TickCount until when the icon stays without it

    ; The icon file: the .exe itself when compiled, the .ico next to the script otherwise.
    static fsIconFile() {
        if A_IsCompiled
            return A_ScriptFullPath
        return FileExist(A_ScriptDir "\DesktopToUrlConverter.ico") ? A_ScriptDir "\DesktopToUrlConverter.ico" : ""
    }

    static fSetup() {
        CTray.iShowUntil := A_TickCount + CTray.iStartMs
        CTray.fUpdate()
        CTray.fBuildMenu()
    }

    static fBuildMenu() {
        oMenu := A_TrayMenu
        oMenu.Delete()
        oMenu.Add(CLang.fsText("trayOpen"), (*) => CMainWindow.fShow())
        oMenu.Add(CLang.fsText("trayConvert"), (*) => CTray.fConvert())
        oMenu.Add(CLang.fsText("trayAlways"), (*) => CTray.fToggleAlways())
        if CSettings.lAlwaysShowIcon
            oMenu.Check(CLang.fsText("trayAlways"))
        oMenu.Add()
        oMenu.Add(CLang.fsText("trayExit"), (*) => ExitApp())
        oMenu.Default := CLang.fsText(CSettings.lClickConverts ? "trayConvert" : "trayOpen")
        oMenu.ClickCount := 1   ; a single click runs the default item
    }

    ; "Always show tray icon". Turned off, the icon stays a little longer, so it can be turned on again.
    static fToggleAlways() {
        CSettings.lAlwaysShowIcon := !CSettings.lAlwaysShowIcon
        CSettings.fSave()
        CTray.fBuildMenu()
        CTray.fStayAWhile()
    }

    ; Click on the icon: converts what is ready and opens the window when something is left for the user.
    static fConvert() {
        if CScanner.lBusy
            return
        CMainWindow.fCommitEdit()
        CScanner.fScan()
        oResult := CConverter.foRun(CScanner.aItems, "convert")
        if !IsObject(oResult)
            return
        if oResult.iFailed || CScanner.fiCount(false)
            CMainWindow.fShow()
        else if !oResult.iDone {
            ToolTip(CLang.fsText("tipNothing"), , , 18)
            SetTimer(() => ToolTip(, , , 18), -1500)
        }
    }

    ; Icon and tooltip for the current list: blinks while there is any file to handle.
    static fUpdate() {
        static oTimer := ObjBindMethod(CTray, "fOnBlink"), lBlinking := false
        iReady := CScanner.fiCount(true), iDecide := CScanner.fiCount(false)
        CTray.fLoadIcons()
        lPending := iReady || iDecide
        if !lPending
            CTray.fShowIcon("normal")
        if lPending != lBlinking {
            lBlinking := lPending
            SetTimer(oTimer, lBlinking ? 600 : 0)
        }
        sTip := CLang.fsText("appTitle") "`n" (iReady || iDecide ? CLang.fsText("stFound", iReady, iDecide) : CLang.fsText("stNothing"))
        if A_IconTip != sTip
            A_IconTip := sTip
        lEnded := CTray.lPending && !lPending
        CTray.lPending := lPending
        if lEnded
            CTray.fStayAWhile()
        else
            CTray.fUpdateVisible()
    }

    ; Something just ended: the icon stays iAfterMs from now, or more when a longer wait (just started) still runs.
    static fStayAWhile() {
        CTray.iShowUntil := Max(CTray.iShowUntil, A_TickCount + CTray.iAfterMs)
        CTray.fUpdateVisible()
    }

    ; Shows or hides the icon. When it is only shown for a while, comes back by itself to hide it.
    static fUpdateVisible() {
        static oTimer := ObjBindMethod(CTray, "fUpdateVisible")
        lKeep := CSettings.lAlwaysShowIcon || CTray.lPending || CMainWindow.flIsOpen()
        iLeft := lKeep ? 0 : CTray.iShowUntil - A_TickCount
        SetTimer(oTimer, iLeft > 0 ? -iLeft : 0)
        lHide := !lKeep && iLeft <= 0
        if A_IconHidden != lHide
            A_IconHidden := lHide
    }

    static fOnBlink() {
        CTray.lBlinkOn := !CTray.lBlinkOn
        CTray.fShowIcon(CTray.lBlinkOn ? "alert" : "normal")
    }

    static fShowIcon(psIcon) {
        if CTray.sShown = psIcon || !CTray.oIcons.Has(psIcon)
            return
        try TraySetIcon("HICON:*" CTray.oIcons[psIcon], , true)
        CTray.sShown := psIcon
    }

    ; Loads the icon ("normal") and makes its orange copy ("alert"), once.
    static fLoadIcons() {
        if CTray.oIcons.Count
            return
        sFile := CTray.fsIconFile(), hBase := 0, iType := 0
        try hBase := LoadPicture(sFile = "" ? A_AhkPath : sFile, "Icon1 w" SysGet(49) " h" SysGet(50), &iType)   ; small icon size
        if !hBase || iType != 1
            return
        CTray.oIcons["normal"] := hBase
        CTray.oIcons["alert"] := CTray.fhRecolor(hBase, 0xFF8C00)
    }

    ; Copy of a black icon drawn in another colour, same shape.
    ;   piRgb - the colour black becomes; the grey soft edges become darker shades of it.
    static fhRecolor(phIcon, piRgb) {
        oInfo := Buffer(32, 0)   ; ICONINFO (x64)
        DllCall("GetIconInfo", "Ptr", phIcon, "Ptr", oInfo)
        hMask := NumGet(oInfo, 16, "Ptr"), hColor := NumGet(oInfo, 24, "Ptr")
        iWidth := SysGet(49), iHeight := SysGet(50), iBytes := iWidth * iHeight * 4
        oHeader := Buffer(48, 0)   ; BITMAPINFO: 32 bits, top-down
        NumPut("UInt", 40, "Int", iWidth, "Int", -iHeight, "UShort", 1, "UShort", 32, oHeader)
        oPixels := Buffer(iBytes, 0), oMaskPixels := Buffer(iBytes, 0)
        hDc := DllCall("GetDC", "Ptr", 0, "Ptr")
        DllCall("GetDIBits", "Ptr", hDc, "Ptr", hColor, "UInt", 0, "UInt", iHeight, "Ptr", oPixels, "Ptr", oHeader, "UInt", 0)
        DllCall("GetDIBits", "Ptr", hDc, "Ptr", hMask, "UInt", 0, "UInt", iHeight, "Ptr", oMaskPixels, "Ptr", oHeader, "UInt", 0)
        lAlpha := false
        loop iWidth * iHeight
            lAlpha := lAlpha || NumGet(oPixels, A_Index * 4 - 1, "UChar")
        aTarget := [piRgb & 0xFF, piRgb >> 8 & 0xFF, piRgb >> 16 & 0xFF]   ; B, G, R
        loop iWidth * iHeight {
            iAt := (A_Index - 1) * 4
            iAlpha := lAlpha ? NumGet(oPixels, iAt + 3, "UChar") : (NumGet(oMaskPixels, iAt, "UChar") ? 0 : 255)
            nLight := (NumGet(oPixels, iAt, "UChar") + NumGet(oPixels, iAt + 1, "UChar") + NumGet(oPixels, iAt + 2, "UChar")) / 765
            for iChannel, iColor in aTarget
                NumPut("UChar", iAlpha ? Round(iColor * (1 - nLight)) : 0, oPixels, iAt + iChannel - 1)
            NumPut("UChar", iAlpha, oPixels, iAt + 3)
        }
        pBits := 0
        hNew := DllCall("CreateDIBSection", "Ptr", hDc, "Ptr", oHeader, "UInt", 0, "Ptr*", &pBits, "Ptr", 0, "UInt", 0, "Ptr")
        DllCall("RtlMoveMemory", "Ptr", pBits, "Ptr", oPixels, "UPtr", iBytes)
        DllCall("ReleaseDC", "Ptr", 0, "Ptr", hDc)
        NumPut("Ptr", hNew, oInfo, 24)
        hIcon := DllCall("CreateIconIndirect", "Ptr", oInfo, "Ptr")
        for hBitmap in [hMask, hColor, hNew]
            DllCall("DeleteObject", "Ptr", hBitmap)
        return hIcon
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
;  CPathMenu — popup menu with a grey, right-aligned path beside each entry
; ===========================================================================
; A normal menu can right-align text after a tab, but not give it another colour, so the entries are
; drawn here (owner-draw), with the Windows menu theme.
class CPathMenu {
    static aEntries := [], hFont := 0, hTheme := 0, iMaxPath := 640

    ; Shows the menu under a button. paEntries - array of [text, path text].
    ; Returns the number of the chosen entry, or 0.
    static fiShow(poGui, poButton, paEntries) {
        static oMeasure := ObjBindMethod(CPathMenu, "fxOnMeasure"), oDraw := ObjBindMethod(CPathMenu, "fxOnDraw")
        Critical("Off")   ; the messages below must reach this script at once
        CPathMenu.aEntries := paEntries
        CPathMenu.hFont := SendMessage(0x31, 0, 0, poButton)   ; WM_GETFONT
        CPathMenu.hTheme := DllCall("uxtheme\OpenThemeData", "Ptr", poGui.Hwnd, "WStr", "MENU", "Ptr")
        hMenu := DllCall("CreatePopupMenu", "Ptr")
        for iIndex, aEntry in paEntries
            DllCall("AppendMenuW", "Ptr", hMenu, "UInt", 0x100, "UPtr", iIndex, "Ptr", iIndex)   ; MF_OWNERDRAW
        oRect := Buffer(16, 0)
        DllCall("GetWindowRect", "Ptr", poButton.Hwnd, "Ptr", oRect)
        OnMessage(0x2C, oMeasure), OnMessage(0x2B, oDraw)   ; WM_MEASUREITEM, WM_DRAWITEM
        ; TPM_RETURNCMD | TPM_RIGHTALIGN: the menu ends at the right edge of the button
        iChoice := DllCall("TrackPopupMenuEx", "Ptr", hMenu, "UInt", 0x108, "Int", NumGet(oRect, 8, "Int"), "Int", NumGet(oRect, 12, "Int"),
            "Ptr", poGui.Hwnd, "Ptr", 0, "Int")
        OnMessage(0x2C, oMeasure, 0), OnMessage(0x2B, oDraw, 0)
        DllCall("DestroyMenu", "Ptr", hMenu)
        if CPathMenu.hTheme
            DllCall("uxtheme\CloseThemeData", "Ptr", CPathMenu.hTheme)
        return iChoice
    }

    static fiScaled(piValue) => Round(piValue * A_ScreenDPI / 96)

    ; {iWidth, iHeight} of a text in the menu font.
    static foTextSize(phDc, psText) {
        oSize := Buffer(8, 0)
        DllCall("GetTextExtentPoint32W", "Ptr", phDc, "WStr", psText, "Int", StrLen(psText), "Ptr", oSize)
        return {iWidth: NumGet(oSize, 0, "Int"), iHeight: NumGet(oSize, 4, "Int")}
    }

    static fxOnMeasure(pwParam, plParam, *) {
        if NumGet(plParam, 0, "UInt") != 1   ; ODT_MENU
            return
        aEntry := CPathMenu.aEntries[NumGet(plParam, 8, "UInt")]
        hDc := DllCall("GetDC", "Ptr", 0, "Ptr")
        hOld := DllCall("SelectObject", "Ptr", hDc, "Ptr", CPathMenu.hFont, "Ptr")
        oText := CPathMenu.foTextSize(hDc, aEntry[1])
        iPath := aEntry[2] = "" ? 0 : Min(CPathMenu.foTextSize(hDc, aEntry[2]).iWidth, CPathMenu.fiScaled(CPathMenu.iMaxPath)) + CPathMenu.fiScaled(32)
        DllCall("SelectObject", "Ptr", hDc, "Ptr", hOld)
        DllCall("ReleaseDC", "Ptr", 0, "Ptr", hDc)
        NumPut("UInt", oText.iWidth + iPath + CPathMenu.fiScaled(16), "UInt", oText.iHeight + CPathMenu.fiScaled(10), plParam, 12)
        return true
    }

    static fxOnDraw(pwParam, plParam, *) {
        if NumGet(plParam, 0, "UInt") != 1   ; ODT_MENU
            return
        ; DRAWITEMSTRUCT (x64): itemID 8, itemState 16, hDC 32, rcItem 40
        aEntry := CPathMenu.aEntries[NumGet(plParam, 8, "UInt")]
        lSelected := NumGet(plParam, 16, "UInt") & 1
        hDc := NumGet(plParam, 32, "Ptr"), pRect := plParam + 40
        lThemed := CPathMenu.hTheme != 0
        if lThemed {
            DllCall("uxtheme\DrawThemeBackground", "Ptr", CPathMenu.hTheme, "Ptr", hDc, "Int", 9, "Int", 0, "Ptr", pRect, "Ptr", 0)        ; MENU_POPUPBACKGROUND
            if lSelected
                DllCall("uxtheme\DrawThemeBackground", "Ptr", CPathMenu.hTheme, "Ptr", hDc, "Int", 14, "Int", 2, "Ptr", pRect, "Ptr", 0)   ; MENU_POPUPITEM, hot
        } else
            DllCall("FillRect", "Ptr", hDc, "Ptr", pRect, "Ptr", DllCall("GetSysColorBrush", "Int", lSelected ? 13 : 4, "Ptr"))
        lOnHighlight := lSelected && !lThemed
        hOld := DllCall("SelectObject", "Ptr", hDc, "Ptr", CPathMenu.hFont, "Ptr")
        DllCall("SetBkMode", "Ptr", hDc, "Int", 1)
        oRect := Buffer(16)
        NumPut("Int", NumGet(pRect, 0, "Int") + CPathMenu.fiScaled(8), "Int", NumGet(pRect, 4, "Int"),
            "Int", NumGet(pRect, 8, "Int") - CPathMenu.fiScaled(8), "Int", NumGet(pRect, 12, "Int"), oRect)
        ; DT_VCENTER | DT_SINGLELINE | DT_NOPREFIX, then also DT_RIGHT | DT_PATH_ELLIPSIS for the path
        DllCall("SetTextColor", "Ptr", hDc, "UInt", DllCall("GetSysColor", "Int", lOnHighlight ? 14 : 7, "UInt"))
        DllCall("DrawTextW", "Ptr", hDc, "WStr", aEntry[1], "Int", -1, "Ptr", oRect, "UInt", 0x824)
        if aEntry[2] != "" {
            NumPut("Int", NumGet(oRect, 0, "Int") + CPathMenu.foTextSize(hDc, aEntry[1]).iWidth + CPathMenu.fiScaled(16), oRect, 0)
            if !lOnHighlight
                DllCall("SetTextColor", "Ptr", hDc, "UInt", 0x808080)
            DllCall("DrawTextW", "Ptr", hDc, "WStr", aEntry[2], "Int", -1, "Ptr", oRect, "UInt", 0x4826)
        }
        DllCall("SelectObject", "Ptr", hDc, "Ptr", hOld)
        return true
    }
}

; ===========================================================================
;  CMainWindow — settings and manual operation
; ===========================================================================
class CMainWindow {
    static oGui := "", oLv := "", oSb := "", aEdits := [], aSubs := [], aBrowse := [], aLabels := []
    static lShownOnce := false, lFilling := false, sSignature := "", iListTop := 104
    static sEditPath := "", lEditPending := false, oWasReady := Map()   ; file shown in the "New URL" field; typed text not applied yet
    static aColumns := ["colFile", "colState", "colFolder", "colUrl", "colOther", "colOtherUrl", "colDate"]

    static fCreate() {
        sIcon := CTray.fsIconFile()
        if !A_IsCompiled && sIcon != ""
            TraySetIcon(sIcon)   ; before the Gui, so the window gets it
        oGui := Gui("+Resize +MinSize900x460")
        CMainWindow.oGui := oGui
        oGui.SetFont("s9", "Segoe UI")
        oGui.OnEvent("Size", (poGui, piMinMax, piWidth, piHeight) => (CMainWindow.fOnSize(piMinMax, piWidth, piHeight), fScheduleRepaint(poGui.Hwnd)))
        oGui.OnEvent("Close", (poGui) => (poGui.Hide(), CTray.fStayAWhile()))
        oGui.OnEvent("DropFiles", (poGui, poCtrl, paFiles, *) => CMainWindow.fOnDrop(poCtrl, paFiles))
        oApply := ObjBindMethod(CMainWindow, "fApplyFolders")
        loop 2 {
            iY := 10 + (A_Index - 1) * 30
            CMainWindow.aLabels.Push(oGui.Add("Text", "x10 y" (iY + 4) " w62"))
            oEdit := oGui.Add("Edit", "x75 y" iY " w600 h23", CSettings.aFolders[A_Index])
            oEdit.OnEvent("Change", (*) => SetTimer(oApply, -900))
            DllCall("shlwapi\SHAutoComplete", "Ptr", oEdit.Hwnd, "UInt", 0x20 | 0x10000000)   ; folder names
            CMainWindow.aEdits.Push(oEdit)
            oBrowse := oGui.Add("Button", "x680 y" (iY - 1) " w30 h25", "…")
            oBrowse.OnEvent("Click", ObjBindMethod(CMainWindow, "fOnBrowse", A_Index))
            CMainWindow.aBrowse.Push(oBrowse)
            oSub := oGui.Add("CheckBox", "x720 y" (iY + 1) " w150 h21")
            oSub.Value := CSettings.aSubfolders[A_Index]
            oSub.OnEvent("Click", oApply)
            CMainWindow.aSubs.Push(oSub)
        }
        CMainWindow.oLblClick := oGui.Add("Text", "x10 y75 w165")
        CMainWindow.oRdoConvert := oGui.Add("Radio", "x180 y73 w210 h20 Group")
        CMainWindow.oRdoOpen := oGui.Add("Radio", "x395 y73 w160 h20")
        CMainWindow.oRdoConvert.Value := CSettings.lClickConverts, CMainWindow.oRdoOpen.Value := !CSettings.lClickConverts
        CMainWindow.oRdoConvert.OnEvent("Click", (*) => CMainWindow.fOnTrayClickOption(true))
        CMainWindow.oRdoOpen.OnEvent("Click", (*) => CMainWindow.fOnTrayClickOption(false))
        CMainWindow.oBtnScan := oGui.Add("Button", "x770 y71 w120 h25")
        CMainWindow.oBtnScan.OnEvent("Click", (*) => CMainWindow.fOnScan())

        oLv := oGui.Add("ListView", "x10 y" CMainWindow.iListTop " w880 h300 Checked", ["", "", "", "", "", "", "", "#"])
        CMainWindow.oLv := oLv
        for iIndex, iWidth in [200, 250, 190, 260, 150, 260, 125]
            oLv.ModifyCol(iIndex, iWidth)
        oLv.ModifyCol(8, "0 Integer")
        oLv.OnEvent("ItemCheck", (*) => CMainWindow.lFilling ? "" : CMainWindow.fUpdateButtons())
        ; a moment later: changing other controls while the list handles the mouse button would lose the click
        oSelect := ObjBindMethod(CMainWindow, "fOnSelect")
        oLv.OnEvent("ItemSelect", (*) => SetTimer(oSelect, -50))
        oLv.OnEvent("DoubleClick", (poLv, piRow) => piRow ? CMainWindow.fOpenUrl(CMainWindow.foItem(piRow).sUrl) : "")
        oLv.OnEvent("ContextMenu", (poLv, piRow, *) => CMainWindow.fShowMenu(piRow))
        oLv.OnNotify(-12, (poLv, piParam) => CMainWindow.fiCustomDraw(piParam))   ; NM_CUSTOMDRAW

        CMainWindow.oLblNew := oGui.Add("Text", "x10 y400 w85")
        CMainWindow.oEdNew := oGui.Add("Edit", "x100 y396 w400 h23 ReadOnly")
        CMainWindow.oEdNew.OnEvent("Change", (*) => CMainWindow.fOnUrlTyped())
        CMainWindow.oBtnNoQuery := oGui.Add("Button", "x510 y395 w120 h25 Disabled")
        CMainWindow.oBtnNoHash := oGui.Add("Button", "x634 y395 w120 h25 Disabled")
        CMainWindow.oBtnRestore := oGui.Add("Button", "x758 y395 w90 h25 Disabled")
        for sChange, oButton in Map("query", CMainWindow.oBtnNoQuery, "hash", CMainWindow.oBtnNoHash, "restore", CMainWindow.oBtnRestore)
            oButton.OnEvent("Click", ObjBindMethod(CMainWindow, "fChangeUrls", sChange))
        CMainWindow.oLblOther := oGui.Add("Text", "x10 y428 w85")
        CMainWindow.oEdOther := oGui.Add("Edit", "x100 y424 w790 h23 ReadOnly")
        CMainWindow.oLblDiff := oGui.Add("Text", "x10 y456 w85")
        CMainWindow.oEdDiff := oGui.Add("Edit", "x100 y452 w790 h23 ReadOnly")
        CMainWindow.oBtnAll := oGui.Add("Button", "x10 y480 w100 h26")
        CMainWindow.oBtnNone := oGui.Add("Button", "x114 y480 w115 h26")
        CMainWindow.oBtnReplace := oGui.Add("Button", "x250 y480 w140 h26")
        CMainWindow.oBtnKeep := oGui.Add("Button", "x394 y480 w115 h26")
        CMainWindow.oBtnDiscard := oGui.Add("Button", "x513 y480 w115 h26")
        CMainWindow.oBtnConvert := oGui.Add("Button", "x740 y480 w150 h26 Default")
        CMainWindow.oBtnAll.OnEvent("Click", (*) => CMainWindow.fCheckAll(true))
        CMainWindow.oBtnNone.OnEvent("Click", (*) => CMainWindow.fCheckAll(false))
        for sAction, oButton in Map("replace", CMainWindow.oBtnReplace, "keep", CMainWindow.oBtnKeep, "discard", CMainWindow.oBtnDiscard, "convert", CMainWindow.oBtnConvert)
            oButton.OnEvent("Click", ObjBindMethod(CMainWindow, "fRunOn", "Checked", sAction))

        ; bottom-right corner strip: "Restart as administrator" (red text: a button cannot have a text
        ; colour), then the language selector in the corner
        oGui.SetFont("s9 Bold cRed")
        CMainWindow.oBtnAdmin := oGui.Add("Text", "x540 y512 w230 h23 Border Center 0x200")   ; SS_CENTERIMAGE
        oGui.SetFont("s9 Norm cDefault")
        CMainWindow.oBtnAdmin.Visible := !A_IsAdmin
        CMainWindow.oBtnAdmin.OnEvent("Click", (*) => CMainWindow.fRestartAsAdmin())
        CMainWindow.oDdlLang := oGui.Add("DropDownList", "x780 y513 w110", ["English", "Português"])
        CMainWindow.oDdlLang.Value := CLang.sLang = "pt" ? 2 : 1
        CMainWindow.oDdlLang.OnEvent("Change", (*) => CMainWindow.fOnLanguage())
        CMainWindow.oChkStartup := oGui.Add("CheckBox", "x380 y514 w150 h21 Check3")
        CMainWindow.oChkStartup.OnEvent("Click", (*) => CMainWindow.fOnStartup())
        OnMessage(0x200, (pwParam, plParam, piMsg, phWnd) => phWnd = CMainWindow.oChkStartup.Hwnd ? CMainWindow.fStartupTip() : "")   ; WM_MOUSEMOVE
        CMainWindow.oSb := oGui.Add("StatusBar")
        CMainWindow.fApplyTexts()
    }

    static fShow() {
        CMainWindow.fShowStartup()   ; the shortcut may have changed meanwhile
        if CMainWindow.lShownOnce
            CMainWindow.oGui.Show()
        else {
            CMainWindow.lShownOnce := true
            CMainWindow.oGui.Show("w1100 h600")
            CStatusVersion.fSetup(CMainWindow.oSb)
        }
        fScheduleRepaint(CMainWindow.oGui.Hwnd)
        WinActivate(CMainWindow.oGui)
        CTray.fUpdateVisible()   ; the icon stays while the window is open
    }

    static flIsOpen() => IsObject(CMainWindow.oGui) && DllCall("IsWindowVisible", "Ptr", CMainWindow.oGui.Hwnd)   ; also when minimized

    static fApplyTexts() {
        CMainWindow.oGui.Title := CLang.fsText("appTitle")
        loop 2
            CMainWindow.aLabels[A_Index].Text := CLang.fsText("lblFolder" A_Index), CMainWindow.aSubs[A_Index].Text := CLang.fsText("chkSub")
        for sControl in ["LblClick", "RdoConvert", "RdoOpen", "BtnScan", "BtnAll", "BtnNone", "BtnReplace", "BtnKeep", "BtnDiscard", "BtnConvert", "BtnAdmin",
            "LblNew", "LblOther", "LblDiff", "BtnNoQuery", "BtnNoHash", "BtnRestore"]
            CMainWindow.o%sControl%.Text := CLang.fsText(StrLower(SubStr(sControl, 1, 1)) SubStr(sControl, 2))
        for iIndex, sKey in CMainWindow.aColumns
            CMainWindow.oLv.ModifyCol(iIndex, , CLang.fsText(sKey))
        CMainWindow.fShowStartup()
        CMainWindow.sSignature := ""
        CMainWindow.fRefresh()
    }

    static fOnSize(piMinMax, piWidth, piHeight) {
        if piMinMax = -1
            return
        loop 2 {
            CMainWindow.aSubs[A_Index].Move(piWidth - 160)
            CMainWindow.aBrowse[A_Index].Move(piWidth - 200)
            CMainWindow.aEdits[A_Index].Move(, , piWidth - 206 - 75)
        }
        CMainWindow.oBtnScan.Move(piWidth - 130)
        iFootY := piHeight - 23 - 29   ; strip above the status bar
        iButtonY := iFootY - 34
        iDetailsY := iButtonY - 90
        CMainWindow.oLv.Move(, , piWidth - 20, iDetailsY - CMainWindow.iListTop - 6)
        for iIndex, sName in ["New", "Other", "Diff"] {
            iY := iDetailsY + (iIndex - 1) * 28
            CMainWindow.oLbl%sName%.Move(, iY + 4)
            CMainWindow.oEd%sName%.Move(, iY, piWidth - 110 - (sName = "New" ? 342 : 0))
        }
        CMainWindow.oBtnNoQuery.Move(piWidth - 346, iDetailsY - 1), CMainWindow.oBtnNoHash.Move(piWidth - 223, iDetailsY - 1)
        CMainWindow.oBtnRestore.Move(piWidth - 100, iDetailsY - 1)
        for oButton in [CMainWindow.oBtnAll, CMainWindow.oBtnNone, CMainWindow.oBtnReplace, CMainWindow.oBtnKeep, CMainWindow.oBtnDiscard]
            oButton.Move(, iButtonY)
        CMainWindow.oBtnConvert.Move(piWidth - 160, iButtonY)
        CMainWindow.oDdlLang.Move(piWidth - 120, iFootY + 1)
        CMainWindow.fPlaceStartup()
        CStatusVersion.fLayout(CMainWindow.oSb, piWidth)
    }

    ; ---- settings
    ; Reads folders and subfolder options from the window; when something changed: saves, watches, scans.
    static fApplyFolders(*) {
        lChanged := false
        loop 2 {
            sFolder := CFileApi.fsFullPath(CMainWindow.aEdits[A_Index].Value), lSub := CMainWindow.aSubs[A_Index].Value = 1
            lChanged := lChanged || !(sFolder == CSettings.aFolders[A_Index]) || lSub != CSettings.aSubfolders[A_Index]
            CSettings.aFolders[A_Index] := sFolder, CSettings.aSubfolders[A_Index] := lSub
        }
        if !lChanged
            return
        CSettings.fSave()
        CWatcher.fStart()
        CMainWindow.fOnScan()
    }

    static fSetFolder(piFolder, psFolder) {
        CMainWindow.aEdits[piFolder].Value := psFolder
        CMainWindow.fApplyFolders()
    }

    ; "…" button: menu with the user's Desktop, Downloads and "Other folder…" (the folder picker).
    static fOnBrowse(piFolder, *) {
        aNames := ["Desktop", "Downloads"], aPaths := [], aEntries := []
        for sName in aNames {
            sPath := CFileApi.fsUserFolder(sName)
            aPaths.Push(sPath)
            ; a folder that has the usual name shows only where it is; another name shows in full
            SplitPath(sPath, &sLeaf, &sParent)
            sParent .= StrLen(sParent) = 2 ? "\" : ""   ; "D:" -> "D:\"
            aEntries.Push([CLang.fsText("menu" sName), sPath = "" ? "" : "(" (sLeaf = sName ? sParent : sPath) ")"])
        }
        aEntries.Push([CLang.fsText("menuOther"), ""])
        iChoice := CPathMenu.fiShow(CMainWindow.oGui, CMainWindow.aBrowse[piFolder], aEntries)
        if !iChoice
            return
        if iChoice <= aPaths.Length {
            if aPaths[iChoice] != ""
                CMainWindow.fSetFolder(piFolder, aPaths[iChoice])
            return
        }
        sFolder := CFolderPicker.fsPick(CMainWindow.oGui, CMainWindow.aEdits[piFolder].Value, CLang.fsText("pickFolder"))
        if sFolder != ""
            CMainWindow.fSetFolder(piFolder, sFolder)
    }

    static fOnDrop(poCtrl, paFiles) {
        sPath := paFiles[1]
        if !CFileApi.flIsFolder(sPath)
            SplitPath(sPath, , &sPath)
        CMainWindow.fSetFolder(IsObject(poCtrl) && poCtrl.Hwnd = CMainWindow.aEdits[2].Hwnd ? 2 : 1, sPath)
    }

    static fOnTrayClickOption(plConverts) {
        CSettings.lClickConverts := plConverts
        CSettings.fSave()
        CTray.fBuildMenu()
    }

    static fOnLanguage() {
        CLang.sLang := CMainWindow.oDdlLang.Value = 2 ? "pt" : "en"
        CSettings.fSave()
        CMainWindow.fApplyTexts()
        CTray.fBuildMenu()
        CTray.fUpdate()
    }

    ; ---- "Start with Windows"
    ; Checked = Windows starts this script; filled = it starts another copy or version; else unchecked.
    static fShowStartup() {
        sState := CStartup.fsState()
        CMainWindow.oChkStartup.Value := sState = "this" ? 1 : sState = "other" ? -1 : 0
        CMainWindow.oChkStartup.Text := CLang.fsText(sState = "other" ? "chkStartupOther" : "chkStartup")
        CMainWindow.fPlaceStartup()
    }

    ; Beside the language selector, then "Restart as administrator"; as wide as its text needs.
    static fPlaceStartup() {
        CMainWindow.oDdlLang.GetPos(&iLangX, &iLangY)
        iWidth := CMainWindow.oChkStartup.Value = -1 ? 330 : 150
        CMainWindow.oChkStartup.Move(iLangX - 10 - iWidth, iLangY + 1, iWidth)
        CMainWindow.oBtnAdmin.Move(iLangX - 10 - iWidth - 12 - 230, iLangY - 1)
        fScheduleRepaint(CMainWindow.oGui.Hwnd)
    }

    ; Click: creates the shortcut, or points it to this script; deletes it when it is this one already.
    static fOnStartup() {
        lOff := CStartup.fsState() = "this"
        sError := lOff ? CStartup.fsRemove() : CStartup.fsCreate()
        CMainWindow.fShowStartup()
        CMainWindow.oSb.SetText(" " (sError != "" ? CLang.fsText("stStartupFailed", sError) : CLang.fsText(lOff ? "stStartupOff" : "stStartupOn")))
    }

    ; Pointer over the box while another copy is the one started: tells which.
    static fStartupTip() {
        static lShown := false
        if lShown || CMainWindow.oChkStartup.Value != -1
            return
        lShown := true
        ToolTip(CLang.fsText("tipStartup", CStartup.sOther, A_ScriptFullPath), , , 17)
        SetTimer(fHide, 250)
        fHide() {
            MouseGetPos(, , , &hControl, 2)
            if hControl = CMainWindow.oChkStartup.Hwnd && CMainWindow.oChkStartup.Value = -1
                return
            SetTimer(fHide, 0)
            ToolTip(, , , 17)
            lShown := false
        }
    }

    ; ---- list
    static fOnScan() {
        if CScanner.lBusy {
            CScanner.fRequest()
            return
        }
        CMainWindow.oSb.SetText(" " CLang.fsText("stSearching"))
        CScanner.fScan()
        CMainWindow.fShowSummary()   ; also when the list did not change
    }

    ; Shows CScanner.aItems. Files already listed keep their check mark; new ones come checked when ready.
    static fRefresh() {
        if !IsObject(CMainWindow.oSb)
            return
        sSignature := CLang.sLang
        loop 2
            sSignature .= "|" CFileApi.flIsFolder(CSettings.aFolders[A_Index])
        for oItem in CScanner.aItems
            sSignature .= "`n" oItem.sPath "|" CScanner.oEdits.Has(oItem.sPath) "|" oItem.sState "|" oItem.sUrl "|" oItem.sOther "|" oItem.sOtherUrl "|" oItem.iModified "|" CScanner.oErrors.Get(oItem.sPath, "")
        if sSignature == CMainWindow.sSignature
            return   ; the status bar keeps the result of the last action
        CMainWindow.sSignature := sSignature
        CMainWindow.fShowSummary()
        oLv := CMainWindow.oLv
        CMainWindow.lFilling := true
        oOld := Map(), oSelected := Map()   ; path => checked / selected
        loop oLv.GetCount() {
            sKey := oLv.GetText(A_Index, 3) "\" oLv.GetText(A_Index, 1)
            oOld[sKey] := oLv.GetNext(A_Index - 1, "C") = A_Index
            oSelected[sKey] := oLv.GetNext(A_Index - 1) = A_Index
        }
        oWasReady := CMainWindow.oWasReady, CMainWindow.oWasReady := Map()
        oLv.Opt("-Redraw")
        oLv.Delete()
        for iIndex, oItem in CScanner.aItems {
            sKey := oItem.sDir "\" oItem.sName
            lReady := oItem.sState = "Ready"
            ; a file that became ready, or stopped being ready, starts with the default check mark again
            lCheck := oWasReady.Get(sKey, !lReady) = lReady ? oOld.Get(sKey, lReady) : lReady
            CMainWindow.oWasReady[sKey] := lReady
            oLv.Add((lCheck ? "Check" : "-Check") (oSelected.Get(sKey, false) ? " Select" : ""), oItem.sName, CMainWindow.fsStateText(oItem), oItem.sDir,
                oItem.sUrl, oItem.sOther, oItem.sOtherUrl, CFileApi.fsTimeText(oItem.iModified), iIndex)
        }
        oLv.Opt("+Redraw")
        CMainWindow.lFilling := false
        CMainWindow.fUpdateButtons()
        CMainWindow.fShowDetails()
    }

    static fsStateText(poItem) {
        if CScanner.oErrors.Has(poItem.sPath)
            return CLang.fsText("stateError", CScanner.oErrors[poItem.sPath])
        sText := CLang.fsText("state" poItem.sState)
        return CScanner.oEdits.Has(poItem.sPath) ? CLang.fsText("stateEdited", sText) : sText
    }

    static fShowSummary(psPrefix := "") {
        sText := "", lAny := false
        loop 2 {
            sFolder := CSettings.aFolders[A_Index]
            lAny := lAny || sFolder != ""
            if sFolder != "" && !CFileApi.flIsFolder(sFolder)
                sText .= "   " CLang.fsText("stMissing", sFolder)
        }
        iReady := CScanner.fiCount(true), iDecide := CScanner.fiCount(false)
        sFirst := !lAny ? CLang.fsText("stNoFolder") : iReady || iDecide ? CLang.fsText("stFound", iReady, iDecide) : CLang.fsText("stNothing")
        CMainWindow.oSb.SetText(" " (psPrefix = "" ? "" : psPrefix "   ") sFirst sText)
    }

    static foItem(piRow) => CScanner.aItems[Integer(CMainWindow.oLv.GetText(piRow, 8))]

    ; Items of the rows that are checked (psWhich "Checked") or selected ("").
    static faRows(psWhich) {
        aFound := [], iRow := 0
        while iRow := CMainWindow.oLv.GetNext(iRow, psWhich)
            aFound.Push(CMainWindow.foItem(iRow))
        return aFound
    }

    static fUpdateButtons() {
        iReady := 0, iDecide := 0
        for oItem in CMainWindow.faRows("Checked")
            iReady += oItem.sState = "Ready", iDecide += oItem.sState != "Ready"
        CMainWindow.oBtnConvert.Enabled := iReady > 0
        for oButton in [CMainWindow.oBtnReplace, CMainWindow.oBtnKeep, CMainWindow.oBtnDiscard]
            oButton.Enabled := iDecide > 0
        CMainWindow.oBtnAll.Enabled := CMainWindow.oBtnNone.Enabled := CMainWindow.oLv.GetCount() > 0
    }

    static fCheckAll(plCheck) {
        CMainWindow.lFilling := true
        CMainWindow.oLv.Modify(0, plCheck ? "Check" : "-Check")
        CMainWindow.lFilling := false
        CMainWindow.fUpdateButtons()
    }

    ; ---- URL fields under the list
    ; Shows both URLs of the first selected row and the part that differs. The "New URL" field can be edited
    ; when a single row is selected; while it is being typed in, its text is left alone.
    static fShowDetails() {
        if CMainWindow.lFilling
            return
        aSelected := CMainWindow.faRows(""), sNewUrl := "", sOther := "", sDiff := "", sPath := ""
        lQuery := false, lHash := false, lEdited := false
        for oItem in aSelected {
            oParts := CLinkFile.foParts(oItem.sUrl)
            lQuery := lQuery || oParts.sQuery != "", lHash := lHash || oParts.sHash != ""
            lEdited := lEdited || CScanner.oEdits.Has(oItem.sPath)
        }
        if aSelected.Length {
            oItem := aSelected[1], sPath := oItem.sPath, sNewUrl := oItem.sUrl
            if oItem.sOther != ""
                sOther := oItem.sOtherUrl "   (" oItem.sOther ")"
            if oItem.sState = "Hash" || oItem.sState = "Query" {
                oNew := CLinkFile.foParts(oItem.sUrl), oOther := CLinkFile.foParts(oItem.sOtherUrl)
                sLeft := (oItem.sState = "Query" ? oNew.sQuery : "") oNew.sHash
                sRight := (oItem.sState = "Query" ? oOther.sQuery : "") oOther.sHash
                sDiff := (sLeft = "" ? CLang.fsText("detNone") : sLeft) "   ×   " (sRight = "" ? CLang.fsText("detNone") : sRight)
            }
        }
        lTyping := sPath != "" && sPath == CMainWindow.sEditPath && ControlGetFocus(CMainWindow.oGui) = CMainWindow.oEdNew.Hwnd
        if !lTyping && !(CMainWindow.oEdNew.Value == sNewUrl)
            CMainWindow.oEdNew.Value := sNewUrl
        CMainWindow.sEditPath := sPath
        CMainWindow.oEdNew.Opt(aSelected.Length = 1 ? "-ReadOnly" : "+ReadOnly")
        CMainWindow.oEdOther.Value := sOther, CMainWindow.oEdDiff.Value := sDiff
        CMainWindow.oBtnNoQuery.Enabled := lQuery, CMainWindow.oBtnNoHash.Enabled := lHash, CMainWindow.oBtnRestore.Enabled := lEdited
    }

    static fOnSelect() {
        CMainWindow.fCommitEdit()
        CMainWindow.fShowDetails()
    }

    static fOnUrlTyped() {
        static oTimer := ObjBindMethod(CMainWindow, "fCommitEdit")
        if ControlGetFocus(CMainWindow.oGui) != CMainWindow.oEdNew.Hwnd
            return   ; text set by the script
        CMainWindow.lEditPending := true
        SetTimer(oTimer, -500)
    }

    ; Applies what was typed in "New URL" to its file. Text that is not a URL (no scheme) is ignored.
    static fCommitEdit() {
        if !CMainWindow.lEditPending
            return
        if CScanner.lBusy {
            CMainWindow.fOnUrlTyped()
            return
        }
        CMainWindow.lEditPending := false
        sUrl := CLinkFile.fsEncode(Trim(CMainWindow.oEdNew.Value))
        if InStr(sUrl, ":") < 2
            return
        for oItem in CScanner.aItems
            if oItem.sPath == CMainWindow.sEditPath {
                if !(oItem.sUrl == sUrl)
                    CScanner.fSetUrl(oItem, sUrl), CMainWindow.fAfterUrlChange()
                return
            }
    }

    ; Buttons and menu: psChange - "query", "hash" (removes that part) or "restore"; all selected rows.
    static fChangeUrls(psChange, *) {
        CMainWindow.fCommitEdit()
        if CScanner.lBusy
            return
        for oItem in CMainWindow.faRows("") {
            oParts := CLinkFile.foParts(oItem.sUrl)
            if psChange = "restore"
                CScanner.fSetUrl(oItem, "")
            else if psChange = "query" && oParts.sQuery != ""
                CScanner.fSetUrl(oItem, StrReplace(oItem.sUrl, oParts.sQuery oParts.sHash, oParts.sHash, true, , 1))
            else if psChange = "hash" && oParts.sHash != ""
                CScanner.fSetUrl(oItem, SubStr(oItem.sUrl, 1, StrLen(oItem.sUrl) - StrLen(oParts.sHash)))
        }
        CMainWindow.fAfterUrlChange()
    }

    static fAfterUrlChange() {
        CMainWindow.fRefresh()
        CMainWindow.fShowDetails()
        CTray.fUpdate()
    }

    ; Applies an action to the checked or selected rows; the result goes to the status bar.
    static fRunOn(psWhich, psAction, *) {
        CMainWindow.fCommitEdit()
        oResult := CConverter.foRun(CMainWindow.faRows(psWhich), psAction)
        if IsObject(oResult)
            CMainWindow.fShowSummary(CLang.fsText("stDone", oResult.iDone, oResult.iFailed))
    }

    static fOpenUrl(psUrl) {
        if CLinkFile.flIsWeb(psUrl)   ; anything else could start a program
            try Run(psUrl)
    }

    static fShowMenu(piRow) {
        if !piRow || CScanner.lBusy
            return
        oItem := CMainWindow.foItem(piRow), lReady := false, lDecide := false
        for oSelected in CMainWindow.faRows("")
            lReady := lReady || oSelected.sState = "Ready", lDecide := lDecide || oSelected.sState != "Ready"
        oMenu := Menu()
        for aEntry in [["btnConvert", "convert", lReady], ["btnReplace", "replace", lDecide], ["btnKeep", "keep", lDecide], ["btnDiscard", "discard", lDecide]] {
            sText := aEntry[1] = "btnConvert" ? CLang.fsText("trayConvert") : CLang.fsText(aEntry[1])
            if aEntry[3]
                oMenu.Add(sText, ObjBindMethod(CMainWindow, "fRunOn", "", aEntry[2]))
        }
        oMenu.Add()
        for aEntry in [["NoQuery", "query"], ["NoHash", "hash"], ["Restore", "restore"]]
            if CMainWindow.oBtn%aEntry[1]%.Enabled
                oMenu.Add(CLang.fsText("btn" aEntry[1]), ObjBindMethod(CMainWindow, "fChangeUrls", aEntry[2]))
        if CLinkFile.flIsWeb(oItem.sUrl)
            oMenu.Add(CLang.fsText("menuOpenUrl"), (*) => CMainWindow.fOpenUrl(oItem.sUrl))
        if CLinkFile.flIsWeb(oItem.sOtherUrl)
            oMenu.Add(CLang.fsText("menuOpenOther"), (*) => CMainWindow.fOpenUrl(oItem.sOtherUrl))
        oMenu.Add(CLang.fsText("menuCopy"), (*) => A_Clipboard := oItem.sUrl)
        oMenu.Add(CLang.fsText("menuShow"), (*) => Run('explorer.exe /select,"' oItem.sPath '"'))
        oMenu.Show()
    }

    ; Striped rows; the ones that need a decision (or failed) in dark orange.
    static fiCustomDraw(piParam) {
        static iStripe := CMainWindow.fiStripeColor()
        iStage := NumGet(piParam, 24, "UInt")
        if iStage = 0x1        ; CDDS_PREPAINT
            return 0x20        ; CDRF_NOTIFYITEMDRAW
        if iStage != 0x10001   ; CDDS_ITEMPREPAINT
            return 0
        iRow := NumGet(piParam, 56, "UPtr")
        if SendMessage(0x102C, iRow, 0x2, CMainWindow.oLv)   ; LVM_GETITEMSTATE, selected
            return 0
        if Mod(iRow, 2)
            NumPut("UInt", iStripe, piParam, 84)      ; clrTextBk
        try {
            oItem := CMainWindow.foItem(iRow + 1)
            if oItem.sState != "Ready" || CScanner.oErrors.Has(oItem.sPath)
                NumPut("UInt", 0x0048C0, piParam, 80)   ; clrText (BGR)
        }
        return 0
    }

    static fiStripeColor() {   ; window colour darkened, with a light blue tint
        iColor := DllCall("GetSysColor", "Int", 5, "UInt")
        return Round((iColor & 0xFF) * 0.88) | (Round((iColor >> 8 & 0xFF) * 0.91) << 8) | (Round((iColor >> 16 & 0xFF) * 0.95) << 16)
    }

    ; Reopens the script through the UAC prompt; cancelling it keeps this one.
    static fRestartAsAdmin() {
        if CScanner.lBusy || A_IsAdmin
            return
        CMainWindow.fApplyFolders()
        sCommand := A_IsCompiled ? '"' A_ScriptFullPath '"' : '"' A_AhkPath '" "' A_ScriptFullPath '"'
        try Run("*RunAs " sCommand " /show")
        catch {
            CMainWindow.oSb.SetText(" " CLang.fsText("stCanceled"))
            return
        }
        ExitApp()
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
;  CStartup — shortcut in the user's Startup folder
; ===========================================================================
class CStartup {
    static sLink := A_Startup "\DesktopToUrlConverter.lnk", sOther := ""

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

    ; Shortcuts of this program, any version, any folder: [{sLink, sScript, lThis}].
    static faLinks() {
        aFound := []
        for oEntry in CFileApi.faList(A_Startup, "*.lnk") {
            sLink := CFileApi.fsJoin(A_Startup, oEntry.sName), sTarget := "", sArgs := ""
            try FileGetShortcut(sLink, &sTarget, , &sArgs)
            sScript := sTarget
            SplitPath(sTarget, &sName)
            if SubStr(sName, 1, 10) = "AutoHotkey" {   ; AutoHotkey64.exe "script.ahk"
                iEnd := InStr(sArgs, ".ahk")
                sScript := LTrim(SubStr(sArgs, 1, iEnd ? iEnd + 3 : 0), '" ')
                if InStr(sScript, '"')                    ; switches before the script
                    sScript := SubStr(sScript, InStr(sScript, '"', , -1) + 1)
            }
            SplitPath(sScript, &sName, , &sExt)
            lOurs := SubStr(sName, 1, 21) = sAppName && InStr("-. ", SubStr(sName, 22, 1)) && (sExt = "ahk" || sExt = "exe")
            if lOurs || sLink = CStartup.sLink
                aFound.Push({sLink: sLink, sScript: sScript = "" ? sLink : sScript, lThis: sScript = A_ScriptFullPath && CFileApi.flExists(sTarget)})
        }
        return aFound
    }

    ; Creates the shortcut to this script, replacing the ones of other copies. Returns "" or the error text.
    static fsCreate() {
        try {
            if A_IsCompiled
                FileCreateShortcut(A_ScriptFullPath, CStartup.sLink, A_ScriptDir, , sAppName)
            else if CTray.fsIconFile() = ""
                FileCreateShortcut(A_AhkPath, CStartup.sLink, A_ScriptDir, '"' A_ScriptFullPath '"', sAppName)
            else
                FileCreateShortcut(A_AhkPath, CStartup.sLink, A_ScriptDir, '"' A_ScriptFullPath '"', sAppName, CTray.fsIconFile())
        } catch as oError
            return oError.Message
        return CStartup.fsDelete(CStartup.sLink)
    }

    static fsRemove() => CStartup.fsDelete("")

    ; Deletes the shortcuts of this program (only shortcuts, never what they point to), except psKeep.
    static fsDelete(psKeep) {
        for oLink in CStartup.faLinks()
            if oLink.sLink != psKeep && !DllCall("DeleteFileW", "WStr", CFileApi.fsLongPath(oLink.sLink))
                return OSError(A_LastError).Message
        return ""
    }
}

; ===========================================================================
;  CInstance — one resident instance: the newest one stays
; ===========================================================================
class CInstance {
    static iMessage := 0, lQuit := false

    ; Asks a running instance (any version) to exit and takes its place.
    ; Returns true when there was one. Exits when it could not be replaced.
    static flTakeOver() {
        CInstance.iMessage := DllCall("RegisterWindowMessageW", "WStr", "DesktopToUrlConverter.Quit", "UInt")
        lRunning := !CInstance.flTakeMutex()
        if lRunning {
            DllCall("PostMessageW", "Ptr", 0xFFFF, "UInt", CInstance.iMessage, "Ptr", DllCall("GetCurrentProcessId"), "Ptr", 0)   ; HWND_BROADCAST
            iStart := A_TickCount
            while !CInstance.flTakeMutex() {
                if A_TickCount - iStart > 5000 {
                    MsgBox(CLang.fsText("errRunning"), CLang.fsText("appTitle"), "Icon!")
                    ExitApp()
                }
                Sleep(50)
            }
        }
        ; lets a later instance without elevation replace this one when this one is elevated
        DllCall("ChangeWindowMessageFilter", "UInt", CInstance.iMessage, "UInt", 1)   ; MSGFLT_ADD
        OnMessage(CInstance.iMessage, (pwParam, *) => CInstance.fOnQuit(pwParam))
        return lRunning
    }

    ; Takes the mutex that marks the resident instance, kept until the end. False while another one has it;
    ; the mutex of an elevated instance cannot even be opened without elevation (handle 0).
    static flTakeMutex() {
        hMutex := DllCall("CreateMutexW", "Ptr", 0, "Int", 0, "WStr", "Local\DesktopToUrlConverter", "Ptr")
        if !hMutex
            return false
        iWait := DllCall("WaitForSingleObject", "Ptr", hMutex, "UInt", 0, "UInt")
        if iWait = 0 || iWait = 0x80   ; WAIT_OBJECT_0, WAIT_ABANDONED
            return true
        DllCall("CloseHandle", "Ptr", hMutex)
        return false
    }

    static fOnQuit(piSender) {
        if piSender = DllCall("GetCurrentProcessId")
            return
        CInstance.lQuit := true   ; a conversion under way ends first (CConverter.foRun)
        if !CScanner.lBusy
            ExitApp()
        SetTimer(() => CScanner.lBusy ? "" : ExitApp(), 100)
    }
}

; ===========================================================================
;  COpenFile — a .desktop file given on the command line
; ===========================================================================
class COpenFile {
    ; Opens the link and asks whether to convert it.
    static fRun(psPath) {
        sTitle := CLang.fsText("appTitle"), sPath := CFileApi.fsFullPath(psPath)
        if !CFileApi.flExists(sPath) {
            MsgBox(CLang.fsText("cliMissing", sPath), sTitle, "Iconx")
            return
        }
        sUrl := CLinkFile.fsDesktopUrl(sPath)
        if sUrl = "" {
            MsgBox(CLang.fsText("cliBad", sPath), sTitle, "Icon!")
            return
        }
        CMainWindow.fOpenUrl(sUrl)
        SplitPath(sPath, &sName, &sDir, , &sStem)
        oItem := {sPath: sPath, sDir: sDir, sName: sName, sStem: sStem, sUrl: sUrl, sOther: sStem ".url"}
        sOther := CFileApi.fsJoin(sDir, oItem.sOther)
        if CFileApi.flExists(sOther) {
            sAnswer := MsgBox(CLang.fsText("cliClash", sUrl, oItem.sOther, CLinkFile.fsShortcutUrl(sOther)), sTitle, "YesNoCancel Icon? Default3")
            sAction := sAnswer = "Yes" ? "replace" : sAnswer = "No" ? "keep" : ""
        } else
            sAction := MsgBox(CLang.fsText("cliAsk", sUrl), sTitle, "YesNo Icon?") = "Yes" ? "convert" : ""
        if sAction = ""
            return
        sError := CConverter.fsApply(oItem, sAction)
        if sError != ""
            MsgBox(CLang.fsText("cliFailed", sError), sTitle, "Iconx")
    }
}

; ===========================================================================
;  Start (last line: every class above is initialized by now)
; ===========================================================================
fStart() {
    CSettings.fLoad()
    lShow := false, lFiles := false
    for sArg in A_Args {
        if sArg = "/show"
            lShow := true
        else
            lFiles := true, COpenFile.fRun(sArg)
    }
    if lFiles
        ExitApp()
    if CInstance.flTakeOver()
        CSettings.fLoad()   ; the replaced instance may have saved something
    Persistent()
    CMainWindow.fCreate()
    CTray.fSetup()
    if CSettings.lFirstRun
        CSettings.fSave()
    CWatcher.fStart()
    if lShow || CSettings.lFirstRun
        CMainWindow.fShow()
    CScanner.fScan()
}

fStart()
