#Requires AutoHotkey v2.0
#SingleInstance Force
;@Ahk2Exe-Base ..\v2\AutoHotkey64.exe   ; v2 Unicode 64-bit base, relative to Ahk2Exe's folder
;@Ahk2Exe-SetMainIcon ExplorerFoldersSorting.ico
; =============================================================================
;  ExplorerFoldersSorting — keeps a fixed sorting and grouping per folder in
;  Explorer and imposes it every time the folder is opened, without depending
;  on the views Explorer remembers by itself (BagMRU/Bags, folder types) and
;  without forcing one view on every folder (as WinSetView does).
;
;  Version 1.0.8 — 2026-12-25
;    1.0.8: the tray icon is shown only for 1 minute after the start, while the
;           window is open and for 30 seconds after it is closed; the rest of
;           the time it is hidden. Starting the script again replaces the
;           running one and shows the icon for 1 minute. "Always show tray
;           icon", in the tray menu and in the window (off by default,
;           remembered), turns the hiding off. A notification needs the icon,
;           so a hidden icon comes back for the few seconds it is on screen.
;    1.0.7: "Start with Windows" at the left of the language selector:
;           creates or deletes a shortcut with a fixed name,
;           ExplorerFoldersSorting.lnk, in the user's Startup folder. A
;           shortcut to another version or folder of this script is
;           recognized: the box is then filled, the pointer over it shows
;           what is started, and a click makes it start this one.
;    1.0.6: the window repaints itself (frame and every control) a moment
;           after each resize, maximize or restore, and once after it first
;           shows: buttons and labels no longer keep leftover fragments of
;           what was there before (seen mostly over Remote Desktop). Only
;           this window is repainted, never the whole screen.
;    1.0.5: always compiled on the AutoHotkey v2 Unicode 64-bit base:
;           ;@Ahk2Exe-Base ..\v2\AutoHotkey64.exe (path relative to Ahk2Exe's
;           own folder, i.e. <AutoHotkey>\Compiler\). The compiler's saved
;           default base can stay on a v1 base for v1 scripts; no need to
;           change it in the Ahk2Exe window before compiling this one.
;    1.0.4: fixed "Invalid value" (CMainWindow.aFieldDdls[iRow].Value := 1)
;           when the window was opened by double-clicking the tray icon: the
;           double click asked to open it twice, and the second request ran
;           while the first was still building the window, before the field
;           lists had their items. A request that arrives while the window is
;           being built is now ignored, and a choice is only set on a list
;           that has items.
;    1.0.3: the version in the status bar showed only "1." : right-aligned in
;           the last part, the rest of it was under the size grip. The
;           version now has its own part, as wide as the text, and an empty
;           last part sits under the size grip. The script starts in the
;           tray only (good for the Startup folder): the window opens only with
;           Ctrl+Shift+F1 in Explorer or from the tray icon.
;    1.0.2: Ctrl+F1 on a fixed folder that shows exactly its fixed view turns
;           "also for its subfolders" on or off (a notification tells the new
;           state). Inheritance: a folder without a view of its own takes the
;           view of the nearest folder above it that has "also for its
;           subfolders" on; folders above with a view of their own but that
;           option off are skipped (they only fix themselves).
;    1.0.1: the grouping ("Group by") is fixed and imposed too, next to the
;           sorting levels; a folder may have no grouping. The window only
;           edits and deletes the folders fixed with Ctrl+F1 (no adding
;           folders there). The fixed view is imposed only when a folder is
;           entered in a tab (first time, or going back to it), never when
;           switching windows or tabs: a sorting changed by hand stays while
;           you remain in the folder. Two optional notifications (window
;           options): when a folder was corrected (with the fields imposed),
;           when the view imposed came from a parent folder that covers its
;           subfolders, and when a fixed folder was already right. Ctrl+F1
;           never turns on "also for its subfolders" for a new folder.
;    1.0.0: first version.
;
;  How it works:
;    * Runs in the background (no window at start, so it can go in the Startup
;      folder). The tray icon hides itself while it is not needed: to reach its
;      menu, open the window (Ctrl+Shift+F1 in Explorer) or start the script
;      again. "Always show tray icon" keeps it there all the time. Sort and group a folder in Explorer
;      as you like: click a column header (again for the other direction),
;      Shift+click further columns to add them as next sort levels (e.g. a
;      date, then Name, which keeps folders before files), and choose
;      "Group by" in the view menu if you want.
;    * Nothing is recorded just because a folder was opened or sorted. Press
;      Ctrl+F1 (FixHotkey) while that Explorer window is active: the sorting
;      (every level and direction) and the grouping the folder shows now are
;      fixed for it, and a Windows notification confirms it. Pressing it again
;      later replaces what was fixed.
;    * When an Explorer tab enters a folder with a fixed view (the first time
;      the script sees that tab on it, or after leaving and coming back), the
;      script compares what Explorer shows with what was fixed and, when they
;      differ, imposes the fixed view. Explorer may still apply its own
;      remembered view right after opening a folder, so for 1.5 s after
;      entering it the fixed view is put back if that happens. After that the
;      folder is left alone: switching windows or tabs never reapplies it, so
;      a sorting you change by hand stays while you stay in the folder (and
;      is replaced by the fixed one next time you enter it).
;    * Optional notifications (options in the window): "corrected" when the
;      folder differed and was fixed (shows the fields imposed); "inherited"
;      when what was imposed is the view of a parent folder (any level above)
;      fixed with "also for its subfolders"; "already right" when a fixed
;      folder was opened as fixed. Ctrl+F1 always fixes a NEW folder without
;      "also for its subfolders"; that is turned on only in the window (an
;      existing folder keeps its choice when Ctrl+F1 updates it). Ctrl+F1 on
;      a fixed folder that already shows its fixed view turns "also for its
;      subfolders" on or off instead (with a notification).
;    * Inheritance: a folder with a view of its own always uses it. A folder
;      without one takes the view of the nearest folder above it (any level)
;      that has "also for its subfolders" on. A fixed folder with that option
;      off fixes only itself and does not stop the inheritance from above:
;      A (subfolders on) > B (own view, subfolders off) > C: B uses its own
;      view, C uses A's.
;    * Ctrl+Shift+F1 (EditHotkey) in Explorer, or the tray icon, opens the
;      window: the folders fixed with Ctrl+F1, and an editor to change, for the
;      selected folder, the sort levels (first field and direction, up to three
;      "then by" levels, each optional), the grouping (field and direction, or
;      none) and whether it also covers the subfolders that have no view of
;      their own. Folders are added only with Ctrl+F1; the window can delete
;      them. "Save" imposes the change at once on the open Explorer tabs that
;      show that folder.
;
;  Technical notes:
;    * Read and set with IFolderView2 (GetSortColumns/SetSortColumns,
;      GetGroupBy/SetGroupBy) on the shell view of the Explorer tab (through
;      Shell.Application windows → IShellBrowser → active shell view). Fields
;      are stored by their Windows canonical name (System.DateCreated,
;      System.ItemNameDisplay...); a field without one as "{fmtid} pid".
;    * Only the active Explorer window is watched (a light timer, 300 ms);
;      the Desktop is not handled. With tabbed Explorer (Windows 11) each tab
;      is followed on its own.
;    * Folder paths are kept as Explorer gives them, long paths included.
;      Special folders that are not on disk (Libraries, This PC...) can be
;      fixed too; search results cannot.
;
;  Files next to the script:
;    ExplorerFoldersSorting-folders.tsv - the fixed views (one folder per line:
;                                         folder, sorting, grouping,
;                                         subfolders, date saved). UTF-8.
;    ExplorerFoldersSorting.ini         - language, active, notifications, tray icon,
;                                         hotkeys.
;
;  Code layout:
;    CLang          - interface texts in English and Portuguese.
;    CPropKey       - property keys: names, display names, the field list.
;    CSortSpec      - a sorting as text ("System.DateCreated:D|System.ItemNameDisplay:A").
;    CExplorerView  - Explorer tabs, their folder, reading and setting sorting and grouping.
;    CStore         - the fixed views (TSV file).
;    CWatcher       - follows the active Explorer tab and imposes fixed views on entry.
;    CSettings      - ExplorerFoldersSorting.ini.
;    CMainWindow    - the window.
;    CStartup       - shortcut in the Startup folder; CStartupBox - its check box.
;    CTray          - shows the tray icon only when it is useful.
;    CStatusVersion - version number in the status bar (tooltip, click to copy).
;    CApp           - tray menu, hotkeys, notifications, start.
; =============================================================================

sAppName := "ExplorerFoldersSorting"
sAppVersion := "1.0.8"        ; keep in step with the "Version" line of the header
sAppDate := "2026-12-25"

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
        "appTitle", ["Explorer Folders Sorting", "Ordenação de pastas do Explorer"],
        "trayTip", ["Explorer Folders Sorting`n{1}: fix the view of the folder`n{2}: open the window",
            "Ordenação de pastas do Explorer`n{1}: fixar a visualização da pasta`n{2}: abrir a janela"],
        "trayOpen", ["&Open window", "&Abrir janela"],
        "trayActive", ["&Active (impose fixed views)", "&Ativo (impor visualizações fixadas)"],
        "trayAlways", ["Al&ways show tray icon", "&Manter ícone sempre visível"],
        "trayExit", ["E&xit", "&Sair"],
        "lblList", ["Folders with a fixed view ({1} in Explorer fixes or updates the folder shown):",
            "Pastas com visualização fixada ({1} no Explorer fixa ou atualiza a pasta exibida):"],
        "colFolder", ["Folder", "Pasta"],
        "colSort", ["Sorting", "Ordenação"],
        "colGroup", ["Grouping", "Agrupamento"],
        "colSub", ["Subfolders", "Subpastas"],
        "colSaved", ["Saved", "Gravada"],
        "yes", ["yes", "sim"],
        "btnDelete", ["&Delete", "&Excluir"],
        "btnApplyOpen", ["&Apply to open windows", "&Aplicar nas janelas abertas"],
        "grpEditor", ["View of the selected folder", "Visualização da pasta selecionada"],
        "lblFolder", ["Folder:", "Pasta:"],
        "lblLevel1", ["Sort by:", "Ordenar por:"],
        "lblLevelN", ["Then by:", "Depois por:"],
        "lblGroup", ["Group by:", "Agrupar por:"],
        "none", ["(none)", "(nenhum)"],
        "dirAsc", ["Ascending", "Crescente"],
        "dirDesc", ["Descending", "Decrescente"],
        "chkSub", ["Also for its subfolders (the ones without a fixed view of their own)",
            "Também para as subpastas (as que não têm visualização fixada própria)"],
        "hint", ["Tip: a date first and then Name keeps the folders before the files, as Shift+click on Name in Explorer.",
            "Dica: uma data primeiro e depois Nome mantém as pastas antes dos arquivos, como Shift+clique em Nome no Explorer."],
        "btnSave", ["&Save", "&Gravar"],
        "chkActive", ["Active", "Ativo"],
        "chkToastFixed", ["Notify when a folder is corrected", "Avisar quando corrigir uma pasta"],
        "chkToastOk", ["Notify when a folder is already right", "Avisar quando a pasta já estiver certa"],
        "chkTrayAlways", ["Always show tray icon", "Manter ícone da bandeja sempre visível"],
        "versionCopied", ["copied", "copiado"],
        "stReady", ["{1} folder(s) with a fixed view. {2} in Explorer opens this window on the folder shown.",
            "{1} pasta(s) com visualização fixada. {2} no Explorer abre esta janela na pasta exibida."],
        "stSaved", ["Saved: {1}", "Gravada: {1}"],
        "stDeleted", ["Deleted: {1}", "Excluída: {1}"],
        "stApplied", ["Applied to {1} open tab(s).", "Aplicada em {1} aba(s) aberta(s)."],
        "stNotFixed", ["This folder has no fixed view: press {1} in Explorer to fix it.",
            "Esta pasta não tem visualização fixada: aperte {1} no Explorer para fixar."],
        "errNoField", ["Choose the first sort field.", "Escolha o primeiro campo de ordenação."],
        "confirmDelete", ["Delete the fixed view of this folder?`n`n{1}", "Excluir a visualização fixada desta pasta?`n`n{1}"],
        "toastFixed", ["View fixed", "Visualização fixada"],
        "toastSubOn", ["Now also for its subfolders", "A partir de agora vale também para as subpastas"],
        "toastSubOff", ["Now only for this folder (not its subfolders)", "A partir de agora vale só para esta pasta (não para as subpastas)"],
        "toastUpdated", ["Fixed view updated", "Visualização fixada atualizada"],
        "toastCorrected", ["Folder put back as fixed", "Pasta arrumada como estava fixada"],
        "toastInherited", ["Folder put back with the view of a parent folder", "Pasta arrumada com a visualização de uma pasta acima"],
        "toastFrom", ["Inherited from: {1}", "Herdada de: {1}"],
        "chkToastInherited", ["Notify when a parent folder's view is imposed", "Avisar quando impuser a visualização de uma pasta acima"],
        "toastOk", ["Fixed folder: already right", "Pasta fixada: já estava certa"],
        "toastNoView", ["Could not read the view of this Explorer window.", "Não consegui ler a visualização desta janela do Explorer."],
        "toastNoFolder", ["This view (e.g. search results) cannot be fixed.",
            "Esta visualização (ex.: resultado de busca) não pode ser fixada."],
        "toastSort", ["Sort: {1}", "Ordenação: {1}"],
        "toastGroup", ["Group: {1}", "Agrupamento: {1}"],
        "toastNoGroup", ["Group: none", "Agrupamento: nenhum"],
        "errSaveFile", ["Could not write the file:`n{1}`n`n{2}", "Não consegui gravar o arquivo:`n{1}`n`n{2}"]
    )

    ; Returns the text of psKey in the current language with {1}, {2}... filled in.
    static fsText(psKey, paParams*) {
        sText := CLang.oText[psKey][CLang.sLang = "pt" ? 2 : 1]
        for iIndex, xParam in paParams
            sText := StrReplace(sText, "{" iIndex "}", xParam)
        return sText
    }

    ; Readable form of an AutoHotkey key name ("^+F1" -> "Ctrl+Shift+F1").
    static fsHotkeyText(psHotkey) {
        sKey := psHotkey, sOut := ""
        while StrLen(sKey) > 1 && InStr("^+!#", SubStr(sKey, 1, 1)) {
            sMod := SubStr(sKey, 1, 1), sKey := SubStr(sKey, 2)
            sOut .= sMod = "^" ? "Ctrl+" : sMod = "+" ? "Shift+" : sMod = "!" ? "Alt+" : "Win+"
        }
        return sOut sKey
    }

    ; Notification text of a view: folder, sorting and grouping lines.
    ;   psFrom - the parent folder whose view (covering its subfolders) applies, "" for the folder's own.
    static fsViewText(psFolder, psSpec, psGroup, psFrom := "") {
        return psFolder "`n" (psFrom != "" ? CLang.fsText("toastFrom", psFrom) "`n" : "")
            . CLang.fsText("toastSort", CSortSpec.fsSummary(psSpec)) "`n"
            . (psGroup = "" ? CLang.fsText("toastNoGroup") : CLang.fsText("toastGroup", CSortSpec.fsSummary(psGroup)))
    }
}

; ===========================================================================
;  CPropKey — property keys (the "fields" Explorer sorts by)
; ===========================================================================
; A field is kept as text: its canonical name ("System.DateCreated") or, when
; Windows has none, "{fmtid} pid". PROPERTYKEY = GUID (16 bytes) + PID (4 bytes).
class CPropKey {
    static sIidPropDesc := "{6F79D558-3E96-4549-A1D1-7D75D2288814}"       ; IPropertyDescription
    static sIidPropDescList := "{1F9FC1D0-C39B-4B26-817F-011967D3440E}"   ; IPropertyDescriptionList
    static oNameCache := Map(), oDirCache := Map()
    static aFields := ""      ; [{sKey, sName}], built on first use

    ; The usual fields, shown first in the lists (in this order).
    static aCommon := ["System.ItemNameDisplay", "System.DateModified", "System.DateCreated", "System.DateAccessed",
        "System.Size", "System.ItemTypeText", "System.FileExtension", "System.ItemDate", "System.Photo.DateTaken",
        "System.Media.DateEncoded", "System.Media.Duration", "System.Image.Dimensions", "System.Rating",
        "System.Author", "System.Title", "System.Keywords", "System.ItemFolderPathDisplay"]

    ; Text of the PROPERTYKEY at piOffset of poBuf.
    static fsFromBuffer(poBuf, piOffset := 0) {
        pKey := poBuf.Ptr + piOffset
        if (DllCall("propsys\PSGetNameFromPropertyKey", "Ptr", pKey, "Ptr*", &pName := 0, "Int") >= 0 && pName) {
            sName := StrGet(pName, "UTF-16")
            DllCall("ole32\CoTaskMemFree", "Ptr", pName)
            return sName
        }
        oGuid := Buffer(80, 0)
        DllCall("ole32\StringFromGUID2", "Ptr", pKey, "Ptr", oGuid, "Int", 40)
        return StrGet(oGuid, "UTF-16") " " NumGet(pKey, 16, "UInt")
    }

    ; Writes the PROPERTYKEY of psKey at piOffset of poBuf. False when the text is not a known field.
    static flToBuffer(psKey, poBuf, piOffset := 0) {
        pKey := poBuf.Ptr + piOffset
        if (SubStr(psKey, 1, 1) = "{") {
            iSpace := InStr(psKey, "} ")
            if !iSpace
                return false
            if DllCall("ole32\CLSIDFromString", "WStr", SubStr(psKey, 1, iSpace), "Ptr", pKey, "Int") < 0
                return false
            sPid := Trim(SubStr(psKey, iSpace + 2))
            if !IsInteger(sPid)
                return false
            NumPut("UInt", Integer(sPid), pKey, 16)
            return true
        }
        return DllCall("propsys\PSGetPropertyKeyFromName", "WStr", psKey, "Ptr", pKey, "Int") >= 0
    }

    ; IPropertyDescription of a field (wrapped, released automatically), or "".
    static foDescription(psKey) {
        oKey := Buffer(20, 0)
        if !CPropKey.flToBuffer(psKey, oKey)
            return ""
        oIid := CPropKey.foGuid(CPropKey.sIidPropDesc)
        if (DllCall("propsys\PSGetPropertyDescription", "Ptr", oKey, "Ptr", oIid, "Ptr*", &pDesc := 0, "Int") < 0 || !pDesc)
            return ""
        return ComValue(13, pDesc)
    }

    ; Calls a method that returns an LPWSTR (allocated by COM) as its last argument; "" on failure.
    ;   poObj - the interface; piIndex - vtable index; paArgs - the arguments before the string.
    static fsComString(poObj, piIndex, paArgs*) {
        pText := 0
        aArgs := paArgs.Clone()
        aArgs.Push("Ptr*", &pText)      ; a spread (*) must be the last argument of a call
        try {
            ComCall(piIndex, poObj, aArgs*)
            if !pText
                return ""
            sText := StrGet(pText, "UTF-16")
            DllCall("ole32\CoTaskMemFree", "Ptr", pText)
            return sText
        }
        return ""
    }

    ; Name of a field as Windows shows it in the column header (in the Windows language).
    static fsDisplayName(psKey) {
        if CPropKey.oNameCache.Has(psKey)
            return CPropKey.oNameCache[psKey]
        sName := ""
        oDesc := CPropKey.foDescription(psKey)
        if IsObject(oDesc)
            sName := CPropKey.fsComString(oDesc, 6)          ; IPropertyDescription::GetDisplayName
        if (sName = "")
            sName := psKey
        CPropKey.oNameCache[psKey] := sName
        return sName
    }

    ; Windows' own words for a direction of a field ("A to Z", "Oldest on top"...), or "".
    static fsDirectionWords(psKey, plDescending) {
        sCacheKey := psKey (plDescending ? "|D" : "|A")
        if CPropKey.oDirCache.Has(sCacheKey)
            return CPropKey.oDirCache[sCacheKey]
        sWords := ""
        oDesc := CPropKey.foDescription(psKey)
        if IsObject(oDesc)
            sWords := CPropKey.fsComString(oDesc, 17, "Int", plDescending ? 1 : 0)   ; GetSortDescriptionLabel
        CPropKey.oDirCache[sCacheKey] := sWords
        return sWords
    }

    ; Every field Windows offers as a column: the usual ones first, then the rest by name.
    ; Returns [{sKey, sName}].
    static faFields() {
        if IsObject(CPropKey.aFields)
            return CPropKey.aFields
        aFields := [], oSeen := Map()
        oSeen.CaseSense := false
        for sKey in CPropKey.aCommon {
            sName := CPropKey.fsDisplayName(sKey)
            if (sName = sKey && !CPropKey.flKnown(sKey))
                continue
            aFields.Push({sKey: sKey, sName: sName})
            oSeen[sKey] := true
        }
        aRest := [], oNameCount := Map()
        oNameCount.CaseSense := false
        try {
            oIid := CPropKey.foGuid(CPropKey.sIidPropDescList)
            ; PDEF_COLUMN (6): the properties that can be shown as a column
            if (DllCall("propsys\PSEnumeratePropertyDescriptions", "Int", 6, "Ptr", oIid, "Ptr*", &pList := 0, "Int") >= 0 && pList) {
                oList := ComValue(13, pList)
                ComCall(3, oList, "UInt*", &iCount := 0)                         ; GetCount
                oIidDesc := CPropKey.foGuid(CPropKey.sIidPropDesc)
                loop iCount {
                    try {
                        ComCall(4, oList, "UInt", A_Index - 1, "Ptr", oIidDesc, "Ptr*", &pDesc := 0)   ; GetAt
                        oDesc := ComValue(13, pDesc)
                        sKey := CPropKey.fsComString(oDesc, 4)                     ; GetCanonicalName
                        sName := CPropKey.fsComString(oDesc, 6)                    ; GetDisplayName
                        if (sKey = "" || sName = "" || oSeen.Has(sKey))
                            continue
                        oSeen[sKey] := true
                        CPropKey.oNameCache[sKey] := sName
                        aRest.Push({sKey: sKey, sName: sName})
                        oNameCount[sName] := (oNameCount.Has(sName) ? oNameCount[sName] : 0) + 1
                    }
                }
            }
        }
        ; sort the rest by name; names used by more than one field get the canonical name added
        sLines := ""
        for oField in aRest {
            sShown := oNameCount[oField.sName] > 1 ? oField.sName " (" oField.sKey ")" : oField.sName
            sLines .= sShown "`t" oField.sKey "`n"
        }
        sLines := Sort(RTrim(sLines, "`n"))
        loop parse sLines, "`n" {
            if (A_LoopField = "")
                continue
            aParts := StrSplit(A_LoopField, "`t")
            aFields.Push({sKey: aParts[2], sName: aParts[1]})
        }
        CPropKey.aFields := aFields
        return aFields
    }

    ; True when Windows knows the field.
    static flKnown(psKey) {
        oKey := Buffer(20, 0)
        return CPropKey.flToBuffer(psKey, oKey)
    }

    ; Returns a 16-byte buffer holding a GUID.
    static foGuid(psGuid) {
        oGuid := Buffer(16, 0)
        DllCall("ole32\CLSIDFromString", "WStr", psGuid, "Ptr", oGuid, "Int")
        return oGuid
    }
}

; ===========================================================================
;  CSortSpec — a sorting as text
; ===========================================================================
; "System.DateCreated:D|System.ItemNameDisplay:A": the levels in order, each
; field and A (ascending) or D (descending).
class CSortSpec {
    ; Returns [{sKey, lDesc}].
    static faParse(psSpec) {
        aLevels := []
        loop parse psSpec, "|" {
            iColon := InStr(A_LoopField, ":", , -1)
            if !iColon
                continue
            sKey := SubStr(A_LoopField, 1, iColon - 1)
            if (sKey != "")
                aLevels.Push({sKey: sKey, lDesc: SubStr(A_LoopField, iColon + 1) = "D"})
        }
        return aLevels
    }

    static fsFormat(paLevels) {
        sSpec := ""
        for oLevel in paLevels
            sSpec .= (sSpec = "" ? "" : "|") oLevel.sKey ":" (oLevel.lDesc ? "D" : "A")
        return sSpec
    }

    ; Readable form: "Date created ↓, Name ↑" (↑ ascending, ↓ descending).
    static fsSummary(psSpec) {
        sOut := ""
        for oLevel in CSortSpec.faParse(psSpec)
            sOut .= (sOut = "" ? "" : ", ") CPropKey.fsDisplayName(oLevel.sKey) (oLevel.lDesc ? " ↓" : " ↑")
        return sOut
    }
}

; ===========================================================================
;  CExplorerView — Explorer tabs, their folder and their sorting
; ===========================================================================
class CExplorerView {
    static sIidShellBrowser := "{000214E2-0000-0000-C000-000000000046}"
    static sSidTopLevelBrowser := "{4C96BE40-915C-11CF-99D3-00AA004AE837}"
    static sIidFolderView2 := "{1AF3A467-214F-4298-908E-06B03E0B39F9}"
    static oTabs := Map()      ; tab window (or Explorer window) -> Shell window object

    ; IShellBrowser of a Shell window object.
    static foBrowser(poWindow) => ComObjQuery(poWindow, CExplorerView.sSidTopLevelBrowser, CExplorerView.sIidShellBrowser)

    ; Window of the tab (ShellTabWindowClass) of a Shell window object, 0 when unknown.
    static fiTabOf(poWindow) {
        try {
            ComCall(3, CExplorerView.foBrowser(poWindow), "Ptr*", &hTab := 0)   ; IOleWindow::GetWindow
            return hTab
        }
        return 0
    }

    ; IFolderView2 of the view shown now in a Shell window object (wrapped), or "".
    static foFolderView(poWindow) {
        try {
            oBrowser := CExplorerView.foBrowser(poWindow)
            ComCall(15, oBrowser, "Ptr*", &pView := 0)                           ; QueryActiveShellView
            if !pView
                return ""
            oView := ComValue(13, pView)
            return ComObjQuery(oView, CExplorerView.sIidFolderView2)
        }
        return ""
    }

    ; Folder shown by a Shell window object ("" for search results and unreadable views).
    static fsFolderOf(poWindow) {
        sPath := ""
        try sPath := poWindow.Document.Folder.Self.Path
        return CExplorerView.fsNormalize(sPath)
    }

    ; Clean form of a folder path as a key: no trailing "\" except on a drive root.
    static fsNormalize(psPath) {
        sPath := Trim(psPath)
        if (sPath = "" || SubStr(sPath, 1, 10) = "search-ms:")
            return ""
        if (StrLen(sPath) > 3 && SubStr(sPath, -1) = "\")
            sPath := RTrim(sPath, "\")
        if (StrLen(sPath) = 2 && SubStr(sPath, 2, 1) = ":")
            sPath .= "\"
        return sPath
    }

    ; The Shell window object of the active tab of an Explorer window, or "".
    ;   phWnd - the CabinetWClass window; phTab - its active tab window (0 when none).
    static foWindowOfTab(phWnd, phTab) {
        xKey := phTab ? phTab : phWnd
        if CExplorerView.oTabs.Has(xKey) {
            oWindow := CExplorerView.oTabs[xKey]
            try {
                if (oWindow.HWND = phWnd)
                    return oWindow
            }
            CExplorerView.oTabs.Delete(xKey)
        }
        if (CExplorerView.oTabs.Count > 64)
            CExplorerView.oTabs.Clear()
        for oWindow in ComObject("Shell.Application").Windows {
            try {
                if (oWindow.HWND != phWnd)
                    continue
                hTab := CExplorerView.fiTabOf(oWindow)
                if (phTab && hTab != phTab)
                    continue
                CExplorerView.oTabs[xKey] := oWindow
                return oWindow
            }
        }
        return ""
    }

    ; Every open Explorer tab: [{oWindow, xKey, sFolder}].
    static faOpenTabs() {
        aTabs := []
        for oWindow in ComObject("Shell.Application").Windows {
            try {
                hWnd := oWindow.HWND
                if (WinGetClass(hWnd) != "CabinetWClass")
                    continue
                sFolder := CExplorerView.fsFolderOf(oWindow)
                if (sFolder = "")
                    continue
                hTab := CExplorerView.fiTabOf(oWindow)
                aTabs.Push({oWindow: oWindow, xKey: hTab ? hTab : hWnd, sFolder: sFolder})
            }
        }
        return aTabs
    }

    ; Sorting of a view as text ("" when it cannot be read).
    static fsReadSort(poFolderView) {
        try {
            ComCall(26, poFolderView, "Int*", &iCount := 0)                      ; GetSortColumnCount
            if (iCount <= 0)
                return ""
            oBuf := Buffer(24 * iCount, 0)                                      ; SORTCOLUMN = PROPERTYKEY + direction
            ComCall(28, poFolderView, "Ptr", oBuf, "Int", iCount)               ; GetSortColumns
            aLevels := []
            loop iCount {
                iOffset := (A_Index - 1) * 24
                aLevels.Push({sKey: CPropKey.fsFromBuffer(oBuf, iOffset), lDesc: NumGet(oBuf, iOffset + 20, "Int") < 0})
            }
            return CSortSpec.fsFormat(aLevels)
        }
        return ""
    }

    ; Sets the sorting of a view. True when done.
    static flApplySort(poFolderView, psSpec) {
        aLevels := CSortSpec.faParse(psSpec)
        oBuf := Buffer(24 * Max(1, aLevels.Length), 0), iCount := 0
        for oLevel in aLevels {
            if !CPropKey.flToBuffer(oLevel.sKey, oBuf, iCount * 24)
                continue
            NumPut("Int", oLevel.lDesc ? -1 : 1, oBuf, iCount * 24 + 20)        ; SORT_DESCENDING / SORT_ASCENDING
            iCount++
        }
        if !iCount
            return false
        try {
            ComCall(27, poFolderView, "Ptr", oBuf, "Int", iCount)               ; SetSortColumns
            return true
        }
        return false
    }

    ; Grouping of a view as text ("System.ItemTypeText:A"), "" when not grouped or unreadable.
    static fsReadGroup(poFolderView) {
        try {
            oKey := Buffer(20, 0)
            ComCall(18, poFolderView, "Ptr", oKey, "Int*", &lAscending := 0)     ; GetGroupBy
            if (NumGet(oKey, 0, "Int64") = 0 && NumGet(oKey, 8, "Int64") = 0 && NumGet(oKey, 16, "UInt") = 0)
                return ""                                                       ; PKEY_Null: no grouping
            return CPropKey.fsFromBuffer(oKey) (lAscending ? ":A" : ":D")
        }
        return ""
    }

    ; Sets the grouping of a view ("" = no grouping). True when done.
    static flApplyGroup(poFolderView, psGroup) {
        oKey := Buffer(20, 0)                                                   ; PKEY_Null
        aLevels := CSortSpec.faParse(psGroup)
        lDesc := false
        if aLevels.Length {
            if !CPropKey.flToBuffer(aLevels[1].sKey, oKey)
                return false
            lDesc := aLevels[1].lDesc
        }
        try {
            ComCall(17, poFolderView, "Ptr", oKey, "Int", lDesc ? 0 : 1)        ; SetGroupBy
            return true
        }
        return false
    }

    ; True when a view shows the sorting and grouping of an entry.
    static flShows(poFolderView, poEntry) {
        return CExplorerView.fsReadSort(poFolderView) = poEntry.sSpec
            && CExplorerView.fsReadGroup(poFolderView) = poEntry.sGroup
    }

    ; Imposes the grouping and then the sorting of an entry on a view.
    static fApplyEntry(poFolderView, poEntry) {
        if (CExplorerView.fsReadGroup(poFolderView) != poEntry.sGroup)
            CExplorerView.flApplyGroup(poFolderView, poEntry.sGroup)
        if (CExplorerView.fsReadSort(poFolderView) != poEntry.sSpec)
            CExplorerView.flApplySort(poFolderView, poEntry.sSpec)
    }

    ; The active tab of the active Explorer window: {oWindow, xKey, sFolder, oFolderView}, or "".
    static foActiveTab() {
        hWnd := WinActive("ahk_class CabinetWClass")
        if !hWnd
            return ""
        hTab := 0
        try hTab := ControlGetHwnd("ShellTabWindowClass1", hWnd)
        oWindow := CExplorerView.foWindowOfTab(hWnd, hTab)
        if !IsObject(oWindow)
            return ""
        return {oWindow: oWindow, xKey: hTab ? hTab : hWnd, hWnd: hWnd,
            sFolder: CExplorerView.fsFolderOf(oWindow), oFolderView: CExplorerView.foFolderView(oWindow)}
    }
}


; ===========================================================================
;  CStore — the fixed views (ExplorerFoldersSorting-folders.tsv)
; ===========================================================================
class CStore {
    static sFile := A_ScriptDir "\ExplorerFoldersSorting-folders.tsv"
    static oEntries := Map()   ; folder (case-insensitive) -> {sFolder, sSpec, sGroup, lSub, sSaved}

    static fLoad() {
        CStore.oEntries := Map()
        CStore.oEntries.CaseSense := false
        if !FileExist(CStore.sFile)
            return
        try sText := FileRead(CStore.sFile, "UTF-8")
        catch
            return
        ; columns by the header names, so files of other versions still load
        oCol := Map("Folder", 1, "Sorting", 2, "Grouping", 0, "Subfolders", 3, "Saved", 4)
        aParts := []
        fsCol(psName) => (oCol[psName] && oCol[psName] <= aParts.Length) ? aParts[oCol[psName]] : ""
        loop parse sText, "`n", "`r" {
            if (A_LoopField = "")
                continue
            aParts := StrSplit(A_LoopField, "`t")
            if (A_Index = 1 && aParts[1] = "Folder") {
                oCol := Map("Folder", 0, "Sorting", 0, "Grouping", 0, "Subfolders", 0, "Saved", 0)
                for iIndex, sName in aParts
                    if oCol.Has(sName)
                        oCol[sName] := iIndex
                continue
            }
            sFolder := CExplorerView.fsNormalize(fsCol("Folder"))
            sSpec := fsCol("Sorting")
            if (sFolder = "" || sSpec = "")
                continue
            CStore.oEntries[sFolder] := {sFolder: sFolder, sSpec: sSpec, sGroup: fsCol("Grouping"),
                lSub: fsCol("Subfolders") = "1", sSaved: fsCol("Saved")}
        }
    }

    ; Writes the whole file (through a temporary file, so a failure never leaves it half written).
    static flSave() {
        sText := "Folder`tSorting`tGrouping`tSubfolders`tSaved`r`n"
        for sKey, oEntry in CStore.oEntries
            sText .= oEntry.sFolder "`t" oEntry.sSpec "`t" oEntry.sGroup "`t" (oEntry.lSub ? 1 : 0) "`t" oEntry.sSaved "`r`n"
        sTemp := CStore.sFile ".tmp"
        try {
            if FileExist(sTemp)
                FileDelete(sTemp)
            FileAppend(sText, sTemp, "UTF-8")
            FileMove(sTemp, CStore.sFile, 1)
            return true
        } catch as oErr {
            MsgBox(CLang.fsText("errSaveFile", CStore.sFile, oErr.Message), CLang.fsText("appTitle"), "Icon!")
            return false
        }
    }

    ; Entry of exactly this folder, or "".
    static foGet(psFolder) => CStore.oEntries.Has(psFolder) ? CStore.oEntries[psFolder] : ""

    ; Entry that applies to a folder: its own, or the nearest parent's that covers subfolders; "" when none.
    ; Parents with a view of their own but without "subfolders" are skipped (they fix only themselves).
    static foLookup(psFolder) {
        if CStore.oEntries.Has(psFolder)
            return CStore.oEntries[psFolder]
        sPath := psFolder
        loop 512 {
            sPath := CStore.fsParent(sPath)
            if (sPath = "")
                return ""
            if CStore.oEntries.Has(sPath) && CStore.oEntries[sPath].lSub
                return CStore.oEntries[sPath]
        }
        return ""
    }

    ; Parent folder of a disk or network path, "" at the root (or for special folders).
    static fsParent(psPath) {
        if (SubStr(psPath, 2, 2) = ":\" && StrLen(psPath) <= 3)
            return ""
        iPos := InStr(psPath, "\", , -1)
        if (iPos <= 1)
            return ""
        sParent := SubStr(psPath, 1, iPos - 1)
        if (StrLen(sParent) = 2 && SubStr(sParent, 2, 1) = ":")
            return sParent "\"
        if (SubStr(sParent, 1, 2) = "\\" && StrSplit(sParent, "\").Length < 4)
            return ""   ; above \\server\share
        if !(SubStr(sParent, 2, 2) = ":\" || SubStr(sParent, 1, 2) = "\\")
            return ""   ; "::{…}" special folders have no parent here
        return sParent
    }

    ; Adds or replaces the entry of a folder and writes the file. Returns the previous entry or "".
    static foSet(psFolder, psSpec, psGroup, plSub) {
        oOld := CStore.foGet(psFolder)
        CStore.oEntries[psFolder] := {sFolder: psFolder, sSpec: psSpec, sGroup: psGroup, lSub: plSub ? true : false,
            sSaved: FormatTime(, "yyyy-MM-dd HH:mm")}
        CStore.flSave()
        return oOld
    }

    static fDelete(psFolder) {
        if CStore.oEntries.Has(psFolder) {
            CStore.oEntries.Delete(psFolder)
            CStore.flSave()
        }
    }
}

; ===========================================================================
;  CWatcher — imposes fixed views when a tab enters a folder
; ===========================================================================
; The view is imposed only on entry: when a tab is first seen on a folder, or
; shows another folder than the last time it was seen. Switching windows or
; tabs keeps the per-tab state, so nothing is reapplied then. For iSettleMs
; after the entry the fixed view is put back if Explorer replaces it (its own
; remembered view arriving late); after that the folder is left alone.
class CWatcher {
    static lActive := true
    static iSettleMs := 1500
    static oState := Map()         ; tab -> {sFolder, iEnterTick, oEntry, lCorrected, lNotified}

    static fStart() => SetTimer(CWatcher.foTimer(), 300)

    static foTimer() {
        static oTimer := ObjBindMethod(CWatcher, "fTick")
        return oTimer
    }

    static fTick() {
        CWatcher.fNotifyDone()
        if !CWatcher.lActive
            return
        if !WinActive("ahk_class CabinetWClass")
            return
        try CWatcher.fCheckActiveTab()
    }

    static fCheckActiveTab() {
        oTab := CExplorerView.foActiveTab()
        if (!IsObject(oTab) || oTab.sFolder = "" || !IsObject(oTab.oFolderView))
            return
        oState := CWatcher.oState.Has(oTab.xKey) ? CWatcher.oState[oTab.xKey] : ""
        if (!IsObject(oState) || oState.sFolder != oTab.sFolder) {
            ; the tab entered a folder
            if (CWatcher.oState.Count > 256)
                CWatcher.oState.Clear()
            oEntry := CStore.foLookup(oTab.sFolder)
            oState := {sFolder: oTab.sFolder, iEnterTick: A_TickCount, oEntry: oEntry, lCorrected: false, lNotified: !IsObject(oEntry)}
            CWatcher.oState[oTab.xKey] := oState
        } else if (!IsObject(oState.oEntry) || A_TickCount - oState.iEnterTick > CWatcher.iSettleMs) {
            return   ; settled: the folder is left alone until the tab enters a folder again
        }
        if !IsObject(oState.oEntry)
            return
        if !CExplorerView.flShows(oTab.oFolderView, oState.oEntry) {
            CExplorerView.fApplyEntry(oTab.oFolderView, oState.oEntry)
            oState.lCorrected := true
        }
    }

    ; Once a folder has settled after its entry, shows the optional notification (once per entry).
    static fNotifyDone() {
        for xKey, oState in CWatcher.oState {
            if (oState.lNotified || A_TickCount - oState.iEnterTick <= CWatcher.iSettleMs)
                continue
            oState.lNotified := true
            oEntry := oState.oEntry
            sFrom := oEntry.sFolder != oState.sFolder ? oEntry.sFolder : ""   ; inherited from a parent folder
            sText := CLang.fsViewText(oState.sFolder, oEntry.sSpec, oEntry.sGroup, sFrom)
            if (oState.lCorrected && sFrom != "" && CSettings.lToastInherited)
                CApp.fNotify(CLang.fsText("toastInherited"), sText)
            else if (oState.lCorrected && CSettings.lToastFixed)
                CApp.fNotify(CLang.fsText("toastCorrected"), sText)
            else if (!oState.lCorrected && CSettings.lToastOk)
                CApp.fNotify(CLang.fsText("toastOk"), sText)
        }
    }

    ; Imposes the fixed views on every open Explorer tab now (asked in the window). Returns how many tabs changed.
    static fiApplyToOpen() {
        iChanged := 0
        for oTab in CExplorerView.faOpenTabs() {
            oEntry := CStore.foLookup(oTab.sFolder)
            CWatcher.oState[oTab.xKey] := {sFolder: oTab.sFolder, iEnterTick: 0, oEntry: oEntry, lCorrected: false, lNotified: true}
            if !IsObject(oEntry)
                continue
            oFolderView := CExplorerView.foFolderView(oTab.oWindow)
            if (IsObject(oFolderView) && !CExplorerView.flShows(oFolderView, oEntry)) {
                CExplorerView.fApplyEntry(oFolderView, oEntry)
                iChanged++
            }
        }
        return iChanged
    }

    ; After Ctrl+F1: the tab shows the fixed view now and has settled.
    static fMarkTab(poTab) {
        CWatcher.oState[poTab.xKey] := {sFolder: poTab.sFolder, iEnterTick: 0, oEntry: CStore.foLookup(poTab.sFolder),
            lCorrected: false, lNotified: true}
    }
}

; ===========================================================================
;  CSettings — ExplorerFoldersSorting.ini next to the script
; ===========================================================================
class CSettings {
    static sFile := A_ScriptDir "\ExplorerFoldersSorting.ini"
    static sFixHotkey := "^F1"       ; fixes the view of the folder (F1 and Shift+F1 belong to other scripts)
    static sEditHotkey := "^+F1"     ; opens the window on the folder
    static lToastFixed := true       ; notify when a folder is corrected
    static lToastOk := false         ; notify when a fixed folder is already right
    static lToastInherited := true   ; notify when a parent folder's view was imposed
    static lAlwaysShowIcon := false  ; never hide the tray icon

    static fLoad() {
        if !FileExist(CSettings.sFile)
            return
        try {
            CLang.sLang := IniRead(CSettings.sFile, "Settings", "Language", CLang.sLang) = "pt" ? "pt" : "en"
            CWatcher.lActive := IniRead(CSettings.sFile, "Settings", "Active", 1) ? true : false
            CSettings.lToastFixed := IniRead(CSettings.sFile, "Settings", "NotifyCorrected", 1) ? true : false
            CSettings.lToastOk := IniRead(CSettings.sFile, "Settings", "NotifyAlreadyRight", 0) ? true : false
            CSettings.lToastInherited := IniRead(CSettings.sFile, "Settings", "NotifyInherited", 1) ? true : false
            CSettings.lAlwaysShowIcon := IniRead(CSettings.sFile, "Settings", "AlwaysShowIcon", 0) ? true : false
            CSettings.sFixHotkey := IniRead(CSettings.sFile, "Settings", "FixHotkey", CSettings.sFixHotkey)
            CSettings.sEditHotkey := IniRead(CSettings.sFile, "Settings", "EditHotkey", CSettings.sEditHotkey)
        }
    }

    static fSave() {
        try {
            if !FileExist(CSettings.sFile)
                FileAppend("[Settings]`r`n", CSettings.sFile, "UTF-16")
            IniWrite(CLang.sLang, CSettings.sFile, "Settings", "Language")
            IniWrite(CWatcher.lActive ? 1 : 0, CSettings.sFile, "Settings", "Active")
            IniWrite(CSettings.lToastFixed ? 1 : 0, CSettings.sFile, "Settings", "NotifyCorrected")
            IniWrite(CSettings.lToastOk ? 1 : 0, CSettings.sFile, "Settings", "NotifyAlreadyRight")
            IniWrite(CSettings.lToastInherited ? 1 : 0, CSettings.sFile, "Settings", "NotifyInherited")
            IniWrite(CSettings.lAlwaysShowIcon ? 1 : 0, CSettings.sFile, "Settings", "AlwaysShowIcon")
            IniWrite(CSettings.sFixHotkey, CSettings.sFile, "Settings", "FixHotkey")
            IniWrite(CSettings.sEditHotkey, CSettings.sFile, "Settings", "EditHotkey")
        }
    }
}

; ===========================================================================
;  CMainWindow — the window
; ===========================================================================
; Field lists: index 1..iLevels are the sort levels (level 1 has no "(none)"),
; index iLevels + 1 is the grouping ("(none)" first, as levels 2..iLevels).
class CMainWindow {
    static oGui := "", oLv := "", oSb := ""
    static iLevels := 4
    static aFieldDdls := [], aDirDdls := [], aRowLabels := []
    static aKeys := []            ; field keys in the order of the field lists
    static aRowFolders := []      ; folder of each list row
    static sEditFolder := ""      ; folder loaded in the editor ("" = none)
    static aBottom := []          ; controls below the list: [control, y at the base size]
    static iBaseH := 674, iListH := 200
    static lCreating := false     ; true while fCreate runs (a second "open" then is ignored)

    ; Shows the window; with a folder, selects it (when it has a fixed view).
    static fShow(psFolder := "") {
        if CMainWindow.lCreating
            return   ; a second request (e.g. double click on the tray icon) while the window is being built
        if !IsObject(CMainWindow.oGui) {
            CMainWindow.lCreating := true
            try CMainWindow.fCreate()
            finally CMainWindow.lCreating := false
        }
        CStartupBox.fRefresh()   ; the shortcut may have changed meanwhile
        CMainWindow.fFillList()
        if (psFolder != "") {
            if IsObject(CStore.foGet(psFolder))
                CMainWindow.fSelectRow(psFolder)
            else
                CMainWindow.fSetStatus(CLang.fsText("stNotFixed", CLang.fsHotkeyText(CSettings.sFixHotkey)))
        }
        CMainWindow.oGui.Show()
        CTray.fSetActive(true)
        fScheduleRepaint(CMainWindow.oGui.Hwnd)   ; first paint after the window shows
    }

    static fCreate() {
        oGui := Gui("+Resize +MinSize800x" CMainWindow.iBaseH)
        CMainWindow.oGui := oGui
        oGui.SetFont("s9", "Segoe UI")
        oGui.OnEvent("Close", (*) => CMainWindow.fOnClose())
        oGui.OnEvent("Escape", (*) => CMainWindow.fOnClose())
        oGui.OnEvent("Size", (poGui, piMinMax, piWidth, piHeight) => (CMainWindow.fOnSize(piMinMax, piWidth, piHeight), fScheduleRepaint(poGui.Hwnd)))

        CMainWindow.oLblList := oGui.Add("Text", "x10 y10 w780")
        oLv := oGui.Add("ListView", "x10 y28 w780 h" CMainWindow.iListH " Grid -Multi", ["", "", "", "", ""])
        CMainWindow.oLv := oLv
        oLv.ModifyCol(1, 290), oLv.ModifyCol(2, 200), oLv.ModifyCol(3, 130), oLv.ModifyCol(4, "60 Center"), oLv.ModifyCol(5, 96)
        oLv.OnEvent("ItemSelect", (poLv, piRow, plSelected) => plSelected ? CMainWindow.fOnRowSelected(piRow) : "")

        aBottom := []
        iY := 28 + CMainWindow.iListH + 8
        CMainWindow.oBtnDelete := oGui.Add("Button", "x10 y" iY " w110 h26 Disabled")
        CMainWindow.oBtnApplyOpen := oGui.Add("Button", "x126 y" iY " w210 h26")
        aBottom.Push(CMainWindow.oBtnDelete, CMainWindow.oBtnApplyOpen)

        iY += 36
        iGrpH := 282
        CMainWindow.oGrp := oGui.Add("GroupBox", "x10 y" iY " w780 h" iGrpH)
        CMainWindow.oLblFolder := oGui.Add("Text", "x22 y" (iY + 26) " w80")
        CMainWindow.oEdFolder := oGui.Add("Edit", "x105 y" (iY + 22) " w673 h23 ReadOnly")
        aBottom.Push(CMainWindow.oGrp, CMainWindow.oLblFolder, CMainWindow.oEdFolder)

        CMainWindow.aFieldDdls := [], CMainWindow.aDirDdls := [], CMainWindow.aRowLabels := []
        loop CMainWindow.iLevels + 1 {
            iRow := A_Index
            iRowY := iY + 56 + (iRow - 1) * 30 + (iRow > CMainWindow.iLevels ? 8 : 0)   ; a small gap before "Group by"
            oLabel := oGui.Add("Text", "x22 y" (iRowY + 4) " w80")
            oField := oGui.Add("DropDownList", "x105 y" iRowY " w360 R24 Disabled")
            oDir := oGui.Add("DropDownList", "x472 y" iRowY " w306 R2 Disabled")
            oField.OnEvent("Change", ((piRow, *) => CMainWindow.fFillDirections(piRow)).Bind(iRow))
            CMainWindow.aRowLabels.Push(oLabel), CMainWindow.aFieldDdls.Push(oField), CMainWindow.aDirDdls.Push(oDir)
            aBottom.Push(oLabel, oField, oDir)
        }
        iY2 := iY + 56 + (CMainWindow.iLevels + 1) * 30 + 8
        CMainWindow.oChkSub := oGui.Add("CheckBox", "x22 y" (iY2 + 2) " w640 h20 Disabled")
        CMainWindow.oLblHint := oGui.Add("Text", "x22 y" (iY2 + 30) " w630 h32 cGray")
        CMainWindow.oBtnSave := oGui.Add("Button", "x668 y" (iY2 + 28) " w110 h28 Default Disabled")
        aBottom.Push(CMainWindow.oChkSub, CMainWindow.oLblHint, CMainWindow.oBtnSave)

        iY3 := iY + iGrpH + 12
        CMainWindow.oChkActive := oGui.Add("CheckBox", "x10 y" (iY3 + 3) " w90 h20")
        CMainWindow.oChkActive.Value := CWatcher.lActive ? 1 : 0
        CMainWindow.oChkToastFixed := oGui.Add("CheckBox", "x104 y" (iY3 + 3) " w230 h20")
        CMainWindow.oChkToastFixed.Value := CSettings.lToastFixed ? 1 : 0
        CMainWindow.oChkToastOk := oGui.Add("CheckBox", "x446 y" (iY3 + 27) " w340 h20")
        CMainWindow.oChkToastOk.Value := CSettings.lToastOk ? 1 : 0
        CMainWindow.oChkToastInherited := oGui.Add("CheckBox", "x104 y" (iY3 + 27) " w336 h20")
        CMainWindow.oChkToastInherited.Value := CSettings.lToastInherited ? 1 : 0
        CMainWindow.oChkTrayAlways := oGui.Add("CheckBox", "x104 y" (iY3 + 51) " w336 h20")
        CMainWindow.oChkTrayAlways.Value := CSettings.lAlwaysShowIcon ? 1 : 0
        ; bottom-right corner: language selector
        CMainWindow.oDdlLang := oGui.Add("DropDownList", "x680 y" iY3 " w110", ["English", "Português"])
        CMainWindow.oDdlLang.Value := CLang.sLang = "pt" ? 2 : 1
        CStartupBox.fCreate(oGui, () => CMainWindow.fPlaceStartup(), (psText) => CMainWindow.fSetStatus(psText))
        aBottom.Push(CMainWindow.oChkActive, CMainWindow.oChkToastFixed, CMainWindow.oChkToastOk, CMainWindow.oChkToastInherited,
            CMainWindow.oChkTrayAlways, CMainWindow.oDdlLang)
        CMainWindow.oSb := oGui.Add("StatusBar")

        CMainWindow.aBottom := []
        for oCtrl in aBottom {
            oCtrl.GetPos(, &iCtrlY)
            CMainWindow.aBottom.Push([oCtrl, iCtrlY])
        }

        CMainWindow.oBtnDelete.OnEvent("Click", (*) => CMainWindow.fOnDelete())
        CMainWindow.oBtnApplyOpen.OnEvent("Click", (*) => CMainWindow.fOnApplyOpen())
        CMainWindow.oBtnSave.OnEvent("Click", (*) => CMainWindow.fOnSave())
        CMainWindow.oChkActive.OnEvent("Click", (*) => CApp.fSetActive(CMainWindow.oChkActive.Value ? true : false))
        CMainWindow.oChkToastFixed.OnEvent("Click", (*) => (CSettings.lToastFixed := CMainWindow.oChkToastFixed.Value ? true : false, CSettings.fSave()))
        CMainWindow.oChkToastOk.OnEvent("Click", (*) => (CSettings.lToastOk := CMainWindow.oChkToastOk.Value ? true : false, CSettings.fSave()))
        CMainWindow.oChkToastInherited.OnEvent("Click", (*) => (CSettings.lToastInherited := CMainWindow.oChkToastInherited.Value ? true : false, CSettings.fSave()))
        CMainWindow.oChkTrayAlways.OnEvent("Click", (*) => CTray.fSetAlways(CMainWindow.oChkTrayAlways.Value ? true : false))
        CMainWindow.oDdlLang.OnEvent("Change", (*) => CMainWindow.fOnLanguage())

        CMainWindow.aKeys := []
        for oField in CPropKey.faFields()
            CMainWindow.aKeys.Push(oField.sKey)
        CMainWindow.fApplyTexts()
        oGui.Show("w800 h" CMainWindow.iBaseH " Hide")
        CStatusVersion.fSetup(CMainWindow.oSb)
    }

    ; Sets every text of the window in the current language.
    static fApplyTexts() {
        CMainWindow.oGui.Title := CLang.fsText("appTitle")
        CMainWindow.oLblList.Text := CLang.fsText("lblList", CLang.fsHotkeyText(CSettings.sFixHotkey))
        for iIndex, sKey in ["colFolder", "colSort", "colGroup", "colSub", "colSaved"]
            CMainWindow.oLv.ModifyCol(iIndex, , CLang.fsText(sKey))
        CMainWindow.oBtnDelete.Text := CLang.fsText("btnDelete")
        CMainWindow.oBtnApplyOpen.Text := CLang.fsText("btnApplyOpen")
        CMainWindow.oGrp.Text := CLang.fsText("grpEditor")
        CMainWindow.oLblFolder.Text := CLang.fsText("lblFolder")
        for iRow, oLabel in CMainWindow.aRowLabels
            oLabel.Text := CLang.fsText(iRow = 1 ? "lblLevel1" : iRow <= CMainWindow.iLevels ? "lblLevelN" : "lblGroup")
        CMainWindow.oChkSub.Text := CLang.fsText("chkSub")
        CMainWindow.oLblHint.Text := CLang.fsText("hint")
        CMainWindow.oBtnSave.Text := CLang.fsText("btnSave")
        CMainWindow.oChkActive.Text := CLang.fsText("chkActive")
        CMainWindow.oChkToastFixed.Text := CLang.fsText("chkToastFixed")
        CMainWindow.oChkToastOk.Text := CLang.fsText("chkToastOk")
        CMainWindow.oChkToastInherited.Text := CLang.fsText("chkToastInherited")
        CMainWindow.oChkTrayAlways.Text := CLang.fsText("chkTrayAlways")
        CStartupBox.fRefresh()
        ; field lists ("(none)" is translated) and direction lists, keeping the choices
        aRows := CMainWindow.faRows()
        CMainWindow.fFillFieldLists()
        CMainWindow.fSetRows(aRows)
    }

    ; Fills the field lists: level 1 without "(none)", the other rows with it first.
    static fFillFieldLists() {
        aNames := []
        for sKey in CMainWindow.aKeys
            aNames.Push(CMainWindow.fsFieldName(sKey))
        for iRow, oDdl in CMainWindow.aFieldDdls {
            oDdl.Delete()
            if (iRow > 1)
                oDdl.Add([CLang.fsText("none")])
            oDdl.Add(aNames)
        }
    }

    ; Name shown for a field in the lists.
    static fsFieldName(psKey) {
        for oField in CPropKey.faFields()
            if (oField.sKey = psKey)
                return oField.sName
        return CPropKey.fsDisplayName(psKey)
    }

    ; Index of a field in CMainWindow.aKeys, adding it (and to the lists) when missing.
    static fiKeyIndex(psKey) {
        for iIndex, sKey in CMainWindow.aKeys
            if (sKey = psKey)
                return iIndex
        CMainWindow.aKeys.Push(psKey)
        sName := CMainWindow.fsFieldName(psKey)
        for oDdl in CMainWindow.aFieldDdls
            oDdl.Add([sName])
        return CMainWindow.aKeys.Length
    }

    ; Field key chosen in a row, "" for "(none)" or nothing.
    static fsRowKey(piRow) {
        iValue := CMainWindow.aFieldDdls[piRow].Value
        iKey := piRow = 1 ? iValue : iValue - 1
        return (iKey >= 1 && iKey <= CMainWindow.aKeys.Length) ? CMainWindow.aKeys[iKey] : ""
    }

    ; Every row of the editor: [{sKey ("" = none), lDesc}], sort levels then the grouping.
    static faRows() {
        aRows := []
        loop CMainWindow.aFieldDdls.Length
            aRows.Push({sKey: CMainWindow.fsRowKey(A_Index), lDesc: CMainWindow.aDirDdls[A_Index].Value = 2})
        return aRows
    }

    ; Puts rows into the editor ([{sKey, lDesc}]; a missing or empty row becomes "(none)", level 1 Name).
    static fSetRows(paRows) {
        loop CMainWindow.aFieldDdls.Length {
            iRow := A_Index
            oRow := iRow <= paRows.Length ? paRows[iRow] : {sKey: "", lDesc: false}
            if (oRow.sKey != "") {
                iKey := CMainWindow.fiKeyIndex(oRow.sKey)
                CMainWindow.fSetChoice(CMainWindow.aFieldDdls[iRow], iRow = 1 ? iKey : iKey + 1)
            } else {
                CMainWindow.fSetChoice(CMainWindow.aFieldDdls[iRow], 1)   ; level 1: Name; the others: (none)
            }
            CMainWindow.fFillDirections(iRow)
            CMainWindow.fSetChoice(CMainWindow.aDirDdls[iRow], oRow.lDesc ? 2 : 1)
        }
    }

    ; Selects item piIndex of a drop-down list, only when the list has that many items.
    static fSetChoice(poDdl, piIndex) {
        if (piIndex >= 1 && SendMessage(0x146, 0, 0, poDdl) >= piIndex)   ; CB_GETCOUNT
            poDdl.Value := piIndex
    }

    ; Fills the direction list of a row with the words of its field ("Ascending — A to Z").
    static fFillDirections(piRow) {
        oDir := CMainWindow.aDirDdls[piRow]
        iOld := oDir.Value
        sKey := CMainWindow.fsRowKey(piRow)
        aTexts := []
        for lDesc in [false, true] {
            sText := CLang.fsText(lDesc ? "dirDesc" : "dirAsc")
            sWords := sKey != "" ? CPropKey.fsDirectionWords(sKey, lDesc) : ""
            aTexts.Push(sWords != "" ? sText " — " sWords : sText)
        }
        oDir.Delete()
        oDir.Add(aTexts)
        CMainWindow.fSetChoice(oDir, iOld = 2 ? 2 : 1)
        oDir.Enabled := sKey != "" && CMainWindow.sEditFolder != ""
    }

    ; Loads an entry into the editor ("" = empty, disabled editor).
    static fLoadEditor(poEntry) {
        lEntry := IsObject(poEntry)
        CMainWindow.sEditFolder := lEntry ? poEntry.sFolder : ""
        CMainWindow.oEdFolder.Value := CMainWindow.sEditFolder
        aRows := []
        if lEntry {
            aLevels := CSortSpec.faParse(poEntry.sSpec)
            loop CMainWindow.iLevels
                aRows.Push(A_Index <= aLevels.Length ? aLevels[A_Index] : {sKey: "", lDesc: false})
            aGroup := CSortSpec.faParse(poEntry.sGroup)
            aRows.Push(aGroup.Length ? aGroup[1] : {sKey: "", lDesc: false})
        }
        for oDdl in CMainWindow.aFieldDdls
            oDdl.Enabled := lEntry
        CMainWindow.oChkSub.Enabled := lEntry
        CMainWindow.oBtnSave.Enabled := lEntry
        CMainWindow.oBtnDelete.Enabled := lEntry
        CMainWindow.fSetRows(aRows)
        CMainWindow.oChkSub.Value := lEntry && poEntry.lSub ? 1 : 0
    }

    ; Fills the list of folders with a fixed view (sorted by folder).
    static fFillList() {
        oLv := CMainWindow.oLv
        oLv.Opt("-Redraw")
        oLv.Delete()
        sFolders := ""
        for sKey, oEntry in CStore.oEntries
            sFolders .= oEntry.sFolder "`n"
        CMainWindow.aRowFolders := []
        if (sFolders != "") {
            loop parse Sort(RTrim(sFolders, "`n")), "`n" {
                oEntry := CStore.foGet(A_LoopField)
                if !IsObject(oEntry)
                    continue
                oLv.Add(, oEntry.sFolder, CSortSpec.fsSummary(oEntry.sSpec), CSortSpec.fsSummary(oEntry.sGroup),
                    oEntry.lSub ? CLang.fsText("yes") : "", oEntry.sSaved)
                CMainWindow.aRowFolders.Push(oEntry.sFolder)
            }
        }
        oLv.Opt("+Redraw")
        CMainWindow.fLoadEditor("")
        CMainWindow.fSetStatus(CLang.fsText("stReady", CStore.oEntries.Count, CLang.fsHotkeyText(CSettings.sEditHotkey)))
    }

    ; Selects the row of a folder (and loads it into the editor).
    static fSelectRow(psFolder) {
        for iRow, sFolder in CMainWindow.aRowFolders {
            if (sFolder = psFolder) {
                CMainWindow.oLv.Modify(0, "-Select")
                CMainWindow.oLv.Modify(iRow, "Select Focus Vis")
                CMainWindow.fOnRowSelected(iRow)
                return
            }
        }
    }

    static fOnRowSelected(piRow) {
        if (piRow < 1 || piRow > CMainWindow.aRowFolders.Length)
            return
        CMainWindow.fLoadEditor(CStore.foGet(CMainWindow.aRowFolders[piRow]))
    }

    static fSetStatus(psText) => CMainWindow.oSb.SetText(" " psText, 1)

    static fOnSize(piMinMax, piWidth, piHeight) {
        if (piMinMax = -1)
            return
        iDy := piHeight - CMainWindow.iBaseH
        CMainWindow.oLv.Move(, , piWidth - 20, CMainWindow.iListH + iDy)
        for aItem in CMainWindow.aBottom
            aItem[1].Move(, aItem[2] + iDy)
        CMainWindow.oLblList.Move(, , piWidth - 20)
        CMainWindow.oGrp.Move(, , piWidth - 20)
        CMainWindow.oDdlLang.Move(piWidth - 10 - 110)
        CMainWindow.fPlaceStartup()
        CStatusVersion.fLayout(CMainWindow.oSb, piWidth)
    }

    ; "Start with Windows", at the left of the language selector; as wide as its text needs.
    static fPlaceStartup() {
        CMainWindow.oDdlLang.GetPos(&iLangX, &iLangY)
        CStartupBox.oBox.Move(iLangX - 10 - CStartupBox.fiWidth(), iLangY + 1, CStartupBox.fiWidth())
        fScheduleRepaint(CMainWindow.oGui.Hwnd)
    }

    static fOnClose() {
        CSettings.fSave()
        CMainWindow.oGui.Hide()   ; the script keeps running in the background
        CTray.fSetActive(false)
        return true
    }

    static fOnDelete() {
        sFolder := CMainWindow.sEditFolder
        if (sFolder = "")
            return
        CMainWindow.oGui.Opt("+OwnDialogs")
        if (MsgBox(CLang.fsText("confirmDelete", sFolder), CLang.fsText("appTitle"), "YesNo Icon? Default2") != "Yes")
            return
        CStore.fDelete(sFolder)
        try {
            for oTab in CExplorerView.faOpenTabs()   ; open tabs keep their view; the change counts from their next entry
                CWatcher.fMarkTab(oTab)
        }
        CMainWindow.fFillList()
        CMainWindow.fSetStatus(CLang.fsText("stDeleted", sFolder))
    }

    static fOnApplyOpen() {
        iCount := CWatcher.fiApplyToOpen()
        CMainWindow.fSetStatus(CLang.fsText("stApplied", iCount))
    }

    ; Saves the editor into the selected folder's entry and imposes it on the open tabs.
    static fOnSave() {
        sFolder := CMainWindow.sEditFolder
        if (sFolder = "" || !IsObject(CStore.foGet(sFolder)))
            return
        CMainWindow.oGui.Opt("+OwnDialogs")
        aRows := CMainWindow.faRows()
        aLevels := []
        loop CMainWindow.iLevels
            if (aRows[A_Index].sKey != "")
                aLevels.Push(aRows[A_Index])
        if !aLevels.Length {
            MsgBox(CLang.fsText("errNoField"), CLang.fsText("appTitle"), "Icon!")
            return
        }
        oGroupRow := aRows[CMainWindow.iLevels + 1]
        sGroup := oGroupRow.sKey = "" ? "" : CSortSpec.fsFormat([oGroupRow])
        CStore.foSet(sFolder, CSortSpec.fsFormat(aLevels), sGroup, CMainWindow.oChkSub.Value)
        CMainWindow.fFillList()
        CMainWindow.fSelectRow(sFolder)
        iCount := CWatcher.fiApplyToOpen()
        CMainWindow.fSetStatus(CLang.fsText("stSaved", sFolder) (iCount ? "  —  " CLang.fsText("stApplied", iCount) : ""))
    }

    static fOnLanguage() {
        CLang.sLang := CMainWindow.oDdlLang.Value = 2 ? "pt" : "en"
        sFolder := CMainWindow.sEditFolder
        CMainWindow.fApplyTexts()
        CMainWindow.fFillList()
        if (sFolder != "")
            CMainWindow.fSelectRow(sFolder)
        CApp.fBuildTrayMenu()
        CSettings.fSave()
    }

    ; Refreshes the list when the window exists (after Ctrl+F1), keeping the selection.
    static fRefresh() {
        if !IsObject(CMainWindow.oGui)
            return
        sFolder := CMainWindow.sEditFolder
        CMainWindow.fFillList()
        if (sFolder != "")
            CMainWindow.fSelectRow(sFolder)
    }
}

; ===========================================================================
;  CStartup — "Start with Windows": shortcut in the user's Startup folder
; ===========================================================================
; The shortcut has a fixed name, <name>.lnk. One already there is recognized by that name or by the
; script it starts (<name>-*.ahk / .exe), whatever its version or folder, even when that file is gone.
; Nothing is changed by itself: only a click creates, re-points or deletes it.
class CStartup {
    static sName := "ExplorerFoldersSorting", sFolder := A_Startup, sOther := ""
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
        sText := CStartup.oText[psKey][CLang.sLang = "pt" ? 2 : 1]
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
;  CStartupBox — the "Start with Windows" check box of the window's footer
; ===========================================================================
; Checked: Windows starts this script. Filled: it starts another copy or version; the pointer over the
; box shows which, and one click makes it start this one. Unchecked: neither.
class CStartupBox {
    static oBox := "", oOnPlace := "", oOnMessage := ""

    ; Creates the box. The window places it: at the left of the other footer selectors, with fiWidth().
    ;   poGui - the window; poOnPlace - function that places the box (its width changes with its text);
    ;   poOnMessage - function that shows a text in the status bar.
    static fCreate(poGui, poOnPlace, poOnMessage) {
        CStartupBox.oOnPlace := poOnPlace, CStartupBox.oOnMessage := poOnMessage
        CStartupBox.oBox := poGui.Add("CheckBox", "x10 y10 w150 h21 Check3")
        CStartupBox.oBox.OnEvent("Click", (*) => CStartupBox.fOnClick())
        OnMessage(0x200, (pwParam, plParam, piMsg, phWnd) => (phWnd = CStartupBox.oBox.Hwnd ? CStartupBox.fShowTip() : ""))   ; WM_MOUSEMOVE
    }

    static fiWidth() => CStartupBox.oBox.Value = -1 ? 330 : 150

    ; Shows the shortcut as it is now (call when the window opens and when the language changes).
    static fRefresh() {
        sState := CStartup.fsState(), fPlace := CStartupBox.oOnPlace
        CStartupBox.oBox.Value := sState = "this" ? 1 : sState = "other" ? -1 : 0
        CStartupBox.oBox.Text := CStartup.fsText(sState = "other" ? "chkOther" : "chk")
        fPlace()
    }

    static fOnClick() {
        sMessage := CStartup.fsToggle(), fShow := CStartupBox.oOnMessage
        CStartupBox.fRefresh()
        fShow(sMessage)
    }

    ; Pointer over the box while another copy is the one started: tells which.
    static fShowTip() {
        static lShown := false
        if (lShown || CStartupBox.oBox.Value != -1)
            return
        lShown := true
        ToolTip(CStartup.fsText("tip", CStartup.sOther, A_ScriptFullPath), , , 17)
        SetTimer(fHide, 250)
        fHide() {
            MouseGetPos(, , , &hControl, 2)
            if (hControl = CStartupBox.oBox.Hwnd && CStartupBox.oBox.Value = -1)
                return
            SetTimer(fHide, 0)
            ToolTip(, , , 17)
            lShown := false
        }
    }
}

; ===========================================================================
;  CTray — the tray icon, shown only when it is useful
; ===========================================================================
class CTray {
    static iStartMs := 60000, iAfterMs := 30000   ; how long the icon stays: after the start, after the window is closed
    static iToastMs := 7000                       ; and for a notification (it goes away with the icon)
    static lActive := false, iShowUntil := 0      ; window open now; A_TickCount until when the icon stays without it

    ; Keeps the icon for at least this long; a longer wait still running is kept.
    ;   piMs - time in milliseconds.
    static fKeep(piMs) {
        CTray.iShowUntil := Max(CTray.iShowUntil, A_TickCount + piMs)
        CTray.fUpdateVisible()
    }

    ; Tells that the window was opened (true) or closed (false).
    static fSetActive(plActive) {
        CTray.lActive := plActive
        if plActive
            CTray.fUpdateVisible()
        else
            CTray.fKeep(CTray.iAfterMs)
    }

    ; "Always show tray icon", from the menu or the window: updates both and saves.
    ; Turned off, the icon stays a little longer, so it can be turned on again.
    static fSetAlways(plAlways) {
        CSettings.lAlwaysShowIcon := plAlways
        CApp.fBuildTrayMenu()
        if IsObject(CMainWindow.oGui)
            CMainWindow.oChkTrayAlways.Value := plAlways ? 1 : 0
        CTray.fKeep(CTray.iAfterMs)
        CSettings.fSave()
    }

    ; Shows or hides the icon. When it may be hidden later, comes back by itself when it is time to hide it.
    static fUpdateVisible() {
        static oTimer := ObjBindMethod(CTray, "fUpdateVisible")
        lStay := CSettings.lAlwaysShowIcon || CTray.lActive
        iLeft := lStay ? 0 : CTray.iShowUntil - A_TickCount
        SetTimer(oTimer, iLeft > 0 ? -iLeft : 0)
        lHide := !lStay && iLeft <= 0
        if (A_IconHidden != lHide)
            A_IconHidden := lHide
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

    ; Hooks the status bar (call once).
    static fSetup(poStatusBar) {
        CStatusVersion.oSb := poStatusBar
        poStatusBar.OnEvent("Click", (poCtrl, piPart) => CStatusVersion.fOnClick(piPart))
        OnMessage(0x200, (pwParam, plParam, piMsg, phWnd) => (phWnd = CStatusVersion.oSb.Hwnd ? CStatusVersion.fUpdateTip() : ""))   ; WM_MOUSEMOVE
    }

    ; Sizes the parts: messages, the version (as wide as its text) and an empty last part under the
    ; size grip. With the version in the last part, right-aligned text ended under the grip and only
    ; its start ("1.") showed.
    ;   poStatusBar - the status bar; piWidth - client width in GUI units (as the Size event gives it).
    static fLayout(poStatusBar, piWidth) {
        CStatusVersion.oSb := poStatusBar
        fScale := A_ScreenDPI / 96
        iVersion := Round((CStatusVersion.fiTextWidth(sAppVersion) + 16) / fScale)
        iGrip := Round((DllCall("GetSystemMetrics", "Int", 2) + 4) / fScale)   ; SM_CXVSCROLL: size grip width
        poStatusBar.SetParts(Max(50, piWidth - iVersion - iGrip), iVersion)
        poStatusBar.SetText("`t`t" sAppVersion, 2)   ; two tabs = right-aligned
        poStatusBar.SetText("", 3)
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

    ; True when the mouse pointer is over the version text itself.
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

    ; Status bar click: copies the version text when the click is over it.
    static fOnClick(piPart) {
        if (piPart != 2 || !CStatusVersion.flOverText())
            return
        A_Clipboard := CStatusVersion.fsInfo()
        ToolTip(CStatusVersion.fsInfo() "  ✓ " CLang.fsText("versionCopied"), , , 19)
    }
}


; ===========================================================================
;  CApp — tray menu, hotkeys, notifications, start
; ===========================================================================
class CApp {
    static sIconFile := A_ScriptDir "\ExplorerFoldersSorting.ico"

    static fStart() {
        ; icon (tray and windows): ExplorerFoldersSorting.ico next to the script (the .exe carries its own)
        if (!A_IsCompiled && FileExist(CApp.sIconFile))
            TraySetIcon(CApp.sIconFile)
        CSettings.fLoad()
        CStore.fLoad()
        CApp.fBuildTrayMenu()
        CTray.fKeep(CTray.iStartMs)
        HotIfWinActive("ahk_class CabinetWClass")
        try Hotkey(CSettings.sFixHotkey, (*) => CApp.fOnFixHotkey())
        try Hotkey(CSettings.sEditHotkey, (*) => CApp.fOnEditHotkey())
        HotIfWinActive()
        CWatcher.fStart()
        ; starts without a window: it opens with Ctrl+Shift+F1 in Explorer or from the tray icon
    }

    static fBuildTrayMenu() {
        oMenu := A_TrayMenu
        oMenu.Delete()
        oMenu.Add(CLang.fsText("trayOpen"), (*) => CMainWindow.fShow())
        oMenu.Add(CLang.fsText("trayActive"), (*) => CApp.fSetActive(!CWatcher.lActive))
        if CWatcher.lActive
            oMenu.Check(CLang.fsText("trayActive"))
        oMenu.Add(CLang.fsText("trayAlways"), (*) => CTray.fSetAlways(!CSettings.lAlwaysShowIcon))
        if CSettings.lAlwaysShowIcon
            oMenu.Check(CLang.fsText("trayAlways"))
        oMenu.Add()
        oMenu.Add(CLang.fsText("trayExit"), (*) => CApp.fExit())
        oMenu.Default := CLang.fsText("trayOpen")
        oMenu.ClickCount := 1
        A_IconTip := CLang.fsText("trayTip", CLang.fsHotkeyText(CSettings.sFixHotkey), CLang.fsHotkeyText(CSettings.sEditHotkey))
    }

    ; Turns the watcher on or off. Turning it on does not touch the folders already open: they are
    ; marked as seen, so only folders entered from now on get their fixed view.
    static fSetActive(plActive) {
        if (plActive && !CWatcher.lActive) {
            try {
                for oTab in CExplorerView.faOpenTabs()
                    CWatcher.fMarkTab(oTab)
            }
        }
        CWatcher.lActive := plActive
        CApp.fBuildTrayMenu()
        if IsObject(CMainWindow.oGui)
            CMainWindow.oChkActive.Value := plActive ? 1 : 0
        CSettings.fSave()
    }

    ; Ctrl+F1: fixes the sorting and grouping the active Explorer tab shows now for its folder.
    ; A new folder is fixed without "also for its subfolders"; an existing one keeps that choice.
    ; When the folder already shows exactly its fixed view, toggles "also for its subfolders".
    static fOnFixHotkey() {
        try oTab := CExplorerView.foActiveTab()
        catch
            oTab := ""
        if (!IsObject(oTab) || !IsObject(oTab.oFolderView)) {
            CApp.fNotify(CLang.fsText("appTitle"), CLang.fsText("toastNoView"), true)
            return
        }
        if (oTab.sFolder = "") {
            CApp.fNotify(CLang.fsText("appTitle"), CLang.fsText("toastNoFolder"), true)
            return
        }
        sSpec := CExplorerView.fsReadSort(oTab.oFolderView)
        if (sSpec = "") {
            CApp.fNotify(CLang.fsText("appTitle"), CLang.fsText("toastNoView"), true)
            return
        }
        sGroup := CExplorerView.fsReadGroup(oTab.oFolderView)
        sText := CLang.fsViewText(oTab.sFolder, sSpec, sGroup)
        oOld := CStore.foGet(oTab.sFolder)
        if (IsObject(oOld) && oOld.sSpec = sSpec && oOld.sGroup = sGroup) {
            ; already exactly as fixed: Ctrl+F1 turns "also for its subfolders" on or off
            CStore.foSet(oTab.sFolder, sSpec, sGroup, !oOld.lSub)
            CWatcher.fMarkTab(oTab)
            CApp.fNotify(CLang.fsText(oOld.lSub ? "toastSubOff" : "toastSubOn"), sText)
            CMainWindow.fRefresh()
            return
        }
        CStore.foSet(oTab.sFolder, sSpec, sGroup, IsObject(oOld) ? oOld.lSub : false)
        CWatcher.fMarkTab(oTab)
        CApp.fNotify(CLang.fsText(IsObject(oOld) ? "toastUpdated" : "toastFixed"), sText)
        CMainWindow.fRefresh()
    }

    ; Ctrl+Shift+F1: opens the window on the folder of the active Explorer tab.
    static fOnEditHotkey() {
        sFolder := ""
        try {
            oTab := CExplorerView.foActiveTab()
            if IsObject(oTab)
                sFolder := oTab.sFolder
        }
        CMainWindow.fShow(sFolder)
    }

    ; Windows notification (toast); TrayTip needs the tray icon, so a hidden one is shown meanwhile.
    static fNotify(psTitle, psText, plWarning := false) {
        CTray.fKeep(CTray.iToastMs)
        TrayTip()
        TrayTip(psText, psTitle, (plWarning ? "Iconx" : "Iconi") " Mute")
        SetTimer(() => TrayTip(), -6000)
    }

    static fExit() {
        CSettings.fSave()
        ExitApp()
    }
}

; ===========================================================================
;  Start (last line: every class above is initialized by now)
; ===========================================================================
CApp.fStart()
