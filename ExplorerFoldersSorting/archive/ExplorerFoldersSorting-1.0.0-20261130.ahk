#Requires AutoHotkey v2.0
#SingleInstance Force
;@Ahk2Exe-SetMainIcon ExplorerFoldersSorting.ico
; =============================================================================
;  ExplorerFoldersSorting — keeps a fixed sorting per folder in Explorer and
;  puts it back every time the folder is opened, without depending on the
;  views Explorer remembers by itself (BagMRU/Bags, folder types) and without
;  forcing one view on every folder (as WinSetView does).
;
;  Version 1.0.0 — 2026-11-30
;    1.0.0: first version.
;
;  How it works:
;    * Runs in the background (tray icon). Sort a folder in Explorer as you
;      like: click a column header (again for the other direction) and, when
;      you want, Shift+click a second column (e.g. Name), which Explorer adds
;      as a second sort level. That is the trick that keeps folders before
;      files while sorting by a date.
;    * Nothing is recorded just because a folder was opened or sorted. Press
;      Ctrl+F1 (sFixHotkey) while that Explorer window is active: the sorting
;      the folder shows now (every level and direction) is fixed for it, and
;      a Windows notification confirms it. Sortings you change without
;      Ctrl+F1 are left to Explorer, as always.
;    * Whenever an Explorer window or tab shows a folder with a fixed sorting
;      (opening it, navigating to it, switching to that tab or window), the
;      script applies it, so the folder always opens the way you fixed it.
;      Explorer may still apply its own remembered view right after opening
;      a folder; for 1.5 s after a folder is opened the fixed sorting is put
;      back if that happens.
;    * Ctrl+Shift+F1 (sEditHotkey) in Explorer, or the tray icon, opens the
;      window: the list of folders with a fixed sorting and an editor where
;      you choose, for a folder, the first sort field and its direction and
;      up to three further levels ("then by"), from every field Windows
;      offers as a column (Name, Date created, Date modified, Size, Type,
;      Date taken...). An entry can also cover the subfolders that have no
;      fixed sorting of their own. "Save" applies it at once to the open
;      Explorer windows that show it.
;
;  Technical notes:
;    * The sorting is read and set with IFolderView2::GetSortColumns /
;      SetSortColumns on the shell view of the Explorer tab (through
;      Shell.Application windows → IShellBrowser → active shell view), which
;      hold every level, each as a property key and a direction. Fields are
;      stored by their Windows canonical name (System.DateCreated,
;      System.ItemNameDisplay...); a field without one as "{fmtid} pid".
;    * Only the active Explorer window is watched (a light timer, 300 ms);
;      the Desktop is not handled. With tabbed Explorer (Windows 11) each tab
;      is followed on its own.
;    * Folder paths are kept as Explorer gives them, long paths included
;      (the folder check uses the \\?\ form). Special folders that are not on
;      disk (Libraries, This PC...) can be fixed too; search results cannot.
;
;  Files next to the script:
;    ExplorerFoldersSorting-folders.tsv - the fixed sortings (one folder per
;                                         line: folder, sorting, subfolders,
;                                         date saved). UTF-8.
;    ExplorerFoldersSorting.ini         - language, active, hotkeys.
;
;  Code layout:
;    CLang          - interface texts in English and Portuguese.
;    CPropKey       - property keys: names, display names, the field list.
;    CSortSpec      - a sorting as text ("System.DateCreated:D|System.ItemNameDisplay:A").
;    CExplorerView  - Explorer tabs, their folder, reading and setting the sorting.
;    CStore         - the fixed sortings (TSV file).
;    CWatcher       - follows the active Explorer tab and applies fixed sortings.
;    CFileApi       - long paths, folder check.
;    CFolderPicker  - the "…" folder picker (starts at "This PC", expanded).
;    CSettings      - ExplorerFoldersSorting.ini.
;    CMainWindow    - the window.
;    CStatusVersion - version number in the status bar (tooltip, click to copy).
;    CApp           - tray menu, hotkeys, notifications, start.
; =============================================================================

sAppName := "ExplorerFoldersSorting"
sAppVersion := "1.0.0"        ; keep in step with the "Version" line of the header
sAppDate := "2026-11-30"

; The start call is the last line of the script: AutoHotkey v2 sets the static
; variables of each class only when the startup code reaches the class.

; ===========================================================================
;  CLang — interface texts
; ===========================================================================
class CLang {
    static sLang := "en"

    ; key => [English, Portuguese]; {1}, {2}... are placeholders.
    static oText := Map(
        "appTitle", ["Explorer Folders Sorting", "Ordenação de pastas do Explorer"],
        "trayTip", ["Explorer Folders Sorting`n{1}: fix the sorting of the folder`n{2}: open the window",
            "Ordenação de pastas do Explorer`n{1}: fixar a ordenação da pasta`n{2}: abrir a janela"],
        "trayOpen", ["&Open window", "&Abrir janela"],
        "trayActive", ["&Active (apply fixed sortings)", "&Ativo (aplicar ordenações fixadas)"],
        "trayExit", ["E&xit", "&Sair"],
        "lblList", ["Folders with a fixed sorting:", "Pastas com ordenação fixada:"],
        "colFolder", ["Folder", "Pasta"],
        "colSort", ["Sorting", "Ordenação"],
        "colSub", ["Subfolders", "Subpastas"],
        "colSaved", ["Saved", "Gravada"],
        "yes", ["yes", "sim"],
        "btnNew", ["&New", "&Nova"],
        "btnDelete", ["&Delete", "&Excluir"],
        "btnApplyOpen", ["&Apply to open windows", "&Aplicar nas janelas abertas"],
        "grpEditor", ["Sorting of the folder", "Ordenação da pasta"],
        "lblFolder", ["Folder:", "Pasta:"],
        "btnFromExplorer", ["&Read from Explorer", "&Ler do Explorer"],
        "lblLevel1", ["Sort by:", "Ordenar por:"],
        "lblLevelN", ["Then by:", "Depois por:"],
        "none", ["(none)", "(nenhum)"],
        "dirAsc", ["Ascending", "Crescente"],
        "dirDesc", ["Descending", "Decrescente"],
        "chkSub", ["Also for its subfolders (the ones without a fixed sorting of their own)",
            "Também para as subpastas (as que não têm ordenação fixada própria)"],
        "hint", ["Tip: a date first and then Name keeps the folders before the files, as Shift+click on Name in Explorer.",
            "Dica: uma data primeiro e depois Nome mantém as pastas antes dos arquivos, como Shift+clique em Nome no Explorer."],
        "btnSave", ["&Save", "&Gravar"],
        "chkActive", ["Active", "Ativo"],
        "lblHotkeys", ["In Explorer: {1} fixes the sorting of the folder, {2} opens this window.",
            "No Explorer: {1} fixa a ordenação da pasta, {2} abre esta janela."],
        "versionCopied", ["copied", "copiado"],
        "stReady", ["{1} folder(s) with a fixed sorting.", "{1} pasta(s) com ordenação fixada."],
        "stSaved", ["Saved: {1}", "Gravada: {1}"],
        "stDeleted", ["Deleted: {1}", "Excluída: {1}"],
        "stApplied", ["Applied to {1} open tab(s).", "Aplicada em {1} aba(s) aberta(s)."],
        "stRead", ["Read from Explorer (not saved yet).", "Lida do Explorer (ainda não gravada)."],
        "stNotOpen", ["This folder is not open in any Explorer window.", "Esta pasta não está aberta em nenhuma janela do Explorer."],
        "stUnsaved", ["Sorting shown by Explorer now (not saved yet).", "Ordenação que o Explorer mostra agora (ainda não gravada)."],
        "errNoFolder", ["Type or choose a folder.", "Digite ou escolha uma pasta."],
        "errFolderMissing", ["This folder does not exist:`n{1}`n`nSave anyway?", "Esta pasta não existe:`n{1}`n`nGravar mesmo assim?"],
        "errNoField", ["Choose the first sort field.", "Escolha o primeiro campo de ordenação."],
        "confirmDelete", ["Delete the fixed sorting of this folder?`n`n{1}", "Excluir a ordenação fixada desta pasta?`n`n{1}"],
        "toastFixed", ["Sorting fixed", "Ordenação fixada"],
        "toastSame", ["Sorting already fixed (unchanged)", "Ordenação já estava fixada (sem mudança)"],
        "toastUpdated", ["Sorting updated", "Ordenação atualizada"],
        "toastNoView", ["Could not read the sorting of this Explorer window.", "Não consegui ler a ordenação desta janela do Explorer."],
        "toastNoFolder", ["This view (e.g. search results) cannot have a fixed sorting.",
            "Esta visualização (ex.: resultado de busca) não pode ter ordenação fixada."],
        "toastBody", ["{1}`n{2}", "{1}`n{2}"],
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
;  CStore — the fixed sortings (ExplorerFoldersSorting-folders.tsv)
; ===========================================================================
class CStore {
    static sFile := A_ScriptDir "\ExplorerFoldersSorting-folders.tsv"
    static oEntries := Map()   ; folder (case-insensitive) -> {sFolder, sSpec, lSub, sSaved}

    static fLoad() {
        CStore.oEntries := Map()
        CStore.oEntries.CaseSense := false
        if !FileExist(CStore.sFile)
            return
        try sText := FileRead(CStore.sFile, "UTF-8")
        catch
            return
        loop parse sText, "`n", "`r" {
            if (A_LoopField = "" || A_Index = 1 && SubStr(A_LoopField, 1, 7) = "Folder`t")
                continue
            aParts := StrSplit(A_LoopField, "`t")
            if (aParts.Length < 2)
                continue
            sFolder := CExplorerView.fsNormalize(aParts[1])
            if (sFolder = "" || aParts[2] = "")
                continue
            CStore.oEntries[sFolder] := {sFolder: sFolder, sSpec: aParts[2],
                lSub: aParts.Length >= 3 && aParts[3] = "1", sSaved: aParts.Length >= 4 ? aParts[4] : ""}
        }
    }

    ; Writes the whole file (through a temporary file, so a failure never leaves it half written).
    static flSave() {
        sText := "Folder`tSorting`tSubfolders`tSaved`r`n"
        for sKey, oEntry in CStore.oEntries
            sText .= oEntry.sFolder "`t" oEntry.sSpec "`t" (oEntry.lSub ? 1 : 0) "`t" oEntry.sSaved "`r`n"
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
    static foSet(psFolder, psSpec, plSub) {
        oOld := CStore.foGet(psFolder)
        CStore.oEntries[psFolder] := {sFolder: psFolder, sSpec: psSpec, lSub: plSub ? true : false,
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
;  CWatcher — follows the active Explorer tab and applies fixed sortings
; ===========================================================================
class CWatcher {
    static lActive := true
    static iSettleMs := 1500       ; after a folder opens, Explorer may still apply its own view
    static oState := Map()         ; tab -> {sFolder, iOpenTick, sApplied}

    static fStart() => SetTimer(CWatcher.foTimer(), 300)

    static foTimer() {
        static oTimer := ObjBindMethod(CWatcher, "fTick")
        return oTimer
    }

    static fTick() {
        if !CWatcher.lActive
            return
        if !WinActive("ahk_class CabinetWClass")
            return
        try CWatcher.fCheckActiveTab()
    }

    ; A folder newly shown in the tab gets its fixed sorting; during the first
    ; moments after that, the fixed sorting is put back when Explorer replaces it.
    static fCheckActiveTab() {
        oTab := CExplorerView.foActiveTab()
        if (!IsObject(oTab) || oTab.sFolder = "" || !IsObject(oTab.oFolderView))
            return
        oState := CWatcher.oState.Has(oTab.xKey) ? CWatcher.oState[oTab.xKey] : ""
        if (!IsObject(oState) || oState.sFolder != oTab.sFolder) {
            if (CWatcher.oState.Count > 256)
                CWatcher.oState.Clear()
            oEntry := CStore.foLookup(oTab.sFolder)
            oState := {sFolder: oTab.sFolder, iOpenTick: A_TickCount, sApplied: IsObject(oEntry) ? oEntry.sSpec : ""}
            CWatcher.oState[oTab.xKey] := oState
            if (oState.sApplied != "" && CExplorerView.fsReadSort(oTab.oFolderView) != oState.sApplied)
                CExplorerView.flApplySort(oTab.oFolderView, oState.sApplied)
            return
        }
        if (oState.sApplied = "" || A_TickCount - oState.iOpenTick > CWatcher.iSettleMs)
            return
        if (CExplorerView.fsReadSort(oTab.oFolderView) != oState.sApplied)
            CExplorerView.flApplySort(oTab.oFolderView, oState.sApplied)
    }

    ; Applies the fixed sortings to every open Explorer tab. Returns how many tabs changed.
    static fiApplyToOpen() {
        iChanged := 0
        for oTab in CExplorerView.faOpenTabs() {
            oEntry := CStore.foLookup(oTab.sFolder)
            CWatcher.oState[oTab.xKey] := {sFolder: oTab.sFolder, iOpenTick: A_TickCount, sApplied: IsObject(oEntry) ? oEntry.sSpec : ""}
            if !IsObject(oEntry)
                continue
            oFolderView := CExplorerView.foFolderView(oTab.oWindow)
            if (IsObject(oFolderView) && CExplorerView.fsReadSort(oFolderView) != oEntry.sSpec)
                iChanged += CExplorerView.flApplySort(oFolderView, oEntry.sSpec) ? 1 : 0
        }
        return iChanged
    }

    ; Remembers that a tab shows a fixed sorting now (after Ctrl+F1).
    static fMarkTab(poTab, psSpec) {
        CWatcher.oState[poTab.xKey] := {sFolder: poTab.sFolder, iOpenTick: 0, sApplied: psSpec}
    }
}

; ===========================================================================
;  CFileApi — long paths, folder check
; ===========================================================================
class CFileApi {
    ; "C:\a" -> "\\?\C:\a", "\\srv\share\a" -> "\\?\UNC\srv\share\a".
    static fsLongPath(psPath) {
        if (SubStr(psPath, 1, 4) = "\\?\")
            return psPath
        if (SubStr(psPath, 1, 2) = "\\")
            return "\\?\UNC\" SubStr(psPath, 3)
        return "\\?\" psPath
    }

    ; True when the path is an existing folder (long paths included).
    static flFolderExists(psPath) {
        if (psPath = "" || SubStr(psPath, 1, 2) = "::")
            return false
        return InStr(FileExist(CFileApi.fsLongPath(psPath)), "D") ? true : false
    }

    ; Full, clean form of a folder typed by the user ("" when it does not exist).
    static fsNormalizeFolder(psPath) {
        sPath := Trim(psPath, " `t`"")
        if (sPath = "")
            return ""
        oBuf := Buffer(65536 * 2, 0)
        if DllCall("GetFullPathNameW", "WStr", sPath, "UInt", 65536, "Ptr", oBuf, "Ptr", 0, "UInt")
            sPath := StrGet(oBuf, "UTF-16")
        sPath := CExplorerView.fsNormalize(sPath)
        return CFileApi.flFolderExists(sPath) ? sPath : ""
    }
}

; ===========================================================================
;  CFolderPicker — the "…" folder picker
; ===========================================================================
class CFolderPicker {
    static sThisPcClsid := "::{20D04FE0-3AEA-1069-A2D8-08002B30309D}"   ; "This PC" shell folder
    static iTries := 0, sThisPcName := ""

    ; Shows the folder picker, modal to poOwner.
    ;   psStart  - folder to start at; when empty or not an existing folder the
    ;              picker starts at "This PC", expanded to show the drives.
    ;   psPrompt - text shown in the picker.
    ; Returns the chosen folder, or "" when cancelled.
    static fsPick(poOwner, psStart, psPrompt) {
        poOwner.Opt("+OwnDialogs")
        sStart := CFileApi.fsNormalizeFolder(psStart)
        if (sStart = "") {
            sStart := CFolderPicker.sThisPcClsid
            CFolderPicker.iTries := 0
            SetTimer(CFolderPicker.foTimer(), 100)   ; runs while the picker is open
        }
        ; "*" = initial selection only: the tree root stays the Desktop
        sChosen := DirSelect("*" sStart, 3, psPrompt)
        CFolderPicker.fStopTimer()
        return sChosen
    }

    ; Timer while the picker is open: once "This PC" is the selected tree item,
    ; expands it so the drives show at once. Gives up after about 3 s.
    static fExpandThisPc() {
        if (CFolderPicker.sThisPcName = "")
            try CFolderPicker.sThisPcName := ComObject("Shell.Application").NameSpace(17).Title   ; 17 = ssfDRIVES (localized name)
        if (++CFolderPicker.iTries > 30) {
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
        if (!hItem || (CFolderPicker.sThisPcName != "" && CFolderPicker.fsTreeItemText(hTree, hItem) != CFolderPicker.sThisPcName))
            return   ; the picker has not selected "This PC" yet
        SendMessage(0x1102, 2, hItem, hTree)   ; TVM_EXPAND, TVE_EXPAND
        SendMessage(0x1114, 0, hItem, hTree)   ; TVM_ENSUREVISIBLE
        CFolderPicker.fStopTimer()
    }

    ; SetTimer needs the same function object to stop it.
    static fStopTimer() => SetTimer(CFolderPicker.foTimer(), 0)

    static foTimer() {
        static oTimer := ObjBindMethod(CFolderPicker, "fExpandThisPc")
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
;  CSettings — ExplorerFoldersSorting.ini next to the script
; ===========================================================================
class CSettings {
    static sFile := A_ScriptDir "\ExplorerFoldersSorting.ini"
    static sFixHotkey := "^F1"       ; fixes the sorting of the folder (F1 and Shift+F1 belong to other scripts)
    static sEditHotkey := "^+F1"     ; opens the window on the folder

    static fLoad() {
        if !FileExist(CSettings.sFile)
            return
        try {
            CLang.sLang := IniRead(CSettings.sFile, "Settings", "Language", CLang.sLang) = "pt" ? "pt" : "en"
            CWatcher.lActive := IniRead(CSettings.sFile, "Settings", "Active", 1) ? true : false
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
            IniWrite(CSettings.sFixHotkey, CSettings.sFile, "Settings", "FixHotkey")
            IniWrite(CSettings.sEditHotkey, CSettings.sFile, "Settings", "EditHotkey")
        }
    }
}

; ===========================================================================
;  CMainWindow — the window
; ===========================================================================
class CMainWindow {
    static oGui := "", oLv := "", oSb := ""
    static iLevels := 4
    static aFieldDdls := [], aDirDdls := [], aLevelLabels := []
    static aKeys := []            ; field keys in the order of the field lists
    static aRowFolders := []      ; folder of each list row
    static aBottom := []          ; controls below the list: [control, y at the base size]
    static iBaseH := 600, iListH := 210
    static sStatus := "", lLoading := false

    ; Shows the window; with a folder, loads it into the editor
    ; (its fixed sorting, or psSpec when it has none).
    static fShow(psFolder := "", psSpec := "") {
        if !IsObject(CMainWindow.oGui)
            CMainWindow.fCreate()
        CMainWindow.fFillList()
        if (psFolder != "") {
            oEntry := CStore.foGet(psFolder)
            if IsObject(oEntry) {
                CMainWindow.fSelectRow(psFolder)
            } else {
                CMainWindow.fLoadEditor(psFolder, psSpec, false)
                CMainWindow.fSetStatus(CLang.fsText("stUnsaved"))
            }
        }
        CMainWindow.oGui.Show()
    }

    static fCreate() {
        oGui := Gui("+Resize +MinSize800x" CMainWindow.iBaseH)
        CMainWindow.oGui := oGui
        oGui.SetFont("s9", "Segoe UI")
        oGui.OnEvent("Close", (*) => CMainWindow.fOnClose())
        oGui.OnEvent("Escape", (*) => CMainWindow.fOnClose())
        oGui.OnEvent("Size", (poGui, piMinMax, piWidth, piHeight) => CMainWindow.fOnSize(piMinMax, piWidth, piHeight))

        CMainWindow.oLblList := oGui.Add("Text", "x10 y10 w600")
        oLv := oGui.Add("ListView", "x10 y28 w780 h" CMainWindow.iListH " Grid -Multi", ["", "", "", ""])
        CMainWindow.oLv := oLv
        oLv.ModifyCol(1, 360), oLv.ModifyCol(2, 260), oLv.ModifyCol(3, "70 Center"), oLv.ModifyCol(4, 110)
        oLv.OnEvent("ItemSelect", (poLv, piRow, plSelected) => plSelected ? CMainWindow.fOnRowSelected(piRow) : "")

        aBottom := []
        iY := 28 + CMainWindow.iListH + 8
        CMainWindow.oBtnNew := oGui.Add("Button", "x10 y" iY " w100 h26")
        CMainWindow.oBtnDelete := oGui.Add("Button", "x116 y" iY " w100 h26 Disabled")
        CMainWindow.oBtnApplyOpen := oGui.Add("Button", "x222 y" iY " w200 h26")
        aBottom.Push(CMainWindow.oBtnNew, CMainWindow.oBtnDelete, CMainWindow.oBtnApplyOpen)

        iY += 36
        CMainWindow.oGrp := oGui.Add("GroupBox", "x10 y" iY " w780 h236")
        CMainWindow.oLblFolder := oGui.Add("Text", "x22 y" (iY + 26) " w80")
        CMainWindow.oEdFolder := oGui.Add("Edit", "x105 y" (iY + 22) " w482 h23")
        CMainWindow.oBtnBrowse := oGui.Add("Button", "x592 y" (iY + 21) " w30 h25", "…")
        CMainWindow.oBtnFromExplorer := oGui.Add("Button", "x628 y" (iY + 21) " w150 h25")
        aBottom.Push(CMainWindow.oGrp, CMainWindow.oLblFolder, CMainWindow.oEdFolder, CMainWindow.oBtnBrowse, CMainWindow.oBtnFromExplorer)

        CMainWindow.aFieldDdls := [], CMainWindow.aDirDdls := [], CMainWindow.aLevelLabels := []
        loop CMainWindow.iLevels {
            iRowY := iY + 56 + (A_Index - 1) * 30
            oLabel := oGui.Add("Text", "x22 y" (iRowY + 4) " w80")
            oField := oGui.Add("DropDownList", "x105 y" iRowY " w360 R24")
            oDir := oGui.Add("DropDownList", "x472 y" iRowY " w306 R2")
            iLevel := A_Index
            oField.OnEvent("Change", ((piLevel, *) => CMainWindow.fOnFieldChanged(piLevel)).Bind(iLevel))
            CMainWindow.aLevelLabels.Push(oLabel), CMainWindow.aFieldDdls.Push(oField), CMainWindow.aDirDdls.Push(oDir)
            aBottom.Push(oLabel, oField, oDir)
        }
        iY2 := iY + 56 + CMainWindow.iLevels * 30
        CMainWindow.oChkSub := oGui.Add("CheckBox", "x22 y" (iY2 + 2) " w640 h20")
        CMainWindow.oLblHint := oGui.Add("Text", "x22 y" (iY2 + 28) " w640 h32 cGray")
        CMainWindow.oBtnSave := oGui.Add("Button", "x668 y" (iY2 + 26) " w110 h28 Default")
        aBottom.Push(CMainWindow.oChkSub, CMainWindow.oLblHint, CMainWindow.oBtnSave)

        iY3 := iY + 236 + 12
        CMainWindow.oChkActive := oGui.Add("CheckBox", "x10 y" (iY3 + 3) " w110 h20")
        CMainWindow.oChkActive.Value := CWatcher.lActive ? 1 : 0
        CMainWindow.oLblHotkeys := oGui.Add("Text", "x126 y" (iY3 + 5) " w540 h20")
        ; bottom-right corner: language selector
        CMainWindow.oDdlLang := oGui.Add("DropDownList", "x680 y" iY3 " w110", ["English", "Português"])
        CMainWindow.oDdlLang.Value := CLang.sLang = "pt" ? 2 : 1
        aBottom.Push(CMainWindow.oChkActive, CMainWindow.oLblHotkeys, CMainWindow.oDdlLang)
        CMainWindow.oSb := oGui.Add("StatusBar")

        CMainWindow.aBottom := []
        for oCtrl in aBottom {
            oCtrl.GetPos(, &iCtrlY)
            CMainWindow.aBottom.Push([oCtrl, iCtrlY])
        }

        CMainWindow.oBtnNew.OnEvent("Click", (*) => CMainWindow.fOnNew())
        CMainWindow.oBtnDelete.OnEvent("Click", (*) => CMainWindow.fOnDelete())
        CMainWindow.oBtnApplyOpen.OnEvent("Click", (*) => CMainWindow.fOnApplyOpen())
        CMainWindow.oBtnBrowse.OnEvent("Click", (*) => CMainWindow.fOnBrowse())
        CMainWindow.oBtnFromExplorer.OnEvent("Click", (*) => CMainWindow.fOnFromExplorer())
        CMainWindow.oBtnSave.OnEvent("Click", (*) => CMainWindow.fOnSave())
        CMainWindow.oChkActive.OnEvent("Click", (*) => CApp.fSetActive(CMainWindow.oChkActive.Value ? true : false))
        CMainWindow.oDdlLang.OnEvent("Change", (*) => CMainWindow.fOnLanguage())

        CMainWindow.aKeys := []
        for oField in CPropKey.faFields()
            CMainWindow.aKeys.Push(oField.sKey)
        CMainWindow.fApplyTexts()
        CMainWindow.fLoadEditor("", "System.ItemNameDisplay:A", false)
        oGui.Show("w800 h" CMainWindow.iBaseH " Hide")
        CStatusVersion.fSetup(CMainWindow.oSb)
    }

    ; Sets every text of the window in the current language.
    static fApplyTexts() {
        CMainWindow.oGui.Title := CLang.fsText("appTitle")
        CMainWindow.oLblList.Text := CLang.fsText("lblList")
        for iIndex, sKey in ["colFolder", "colSort", "colSub", "colSaved"]
            CMainWindow.oLv.ModifyCol(iIndex, , CLang.fsText(sKey))
        CMainWindow.oBtnNew.Text := CLang.fsText("btnNew")
        CMainWindow.oBtnDelete.Text := CLang.fsText("btnDelete")
        CMainWindow.oBtnApplyOpen.Text := CLang.fsText("btnApplyOpen")
        CMainWindow.oGrp.Text := CLang.fsText("grpEditor")
        CMainWindow.oLblFolder.Text := CLang.fsText("lblFolder")
        CMainWindow.oBtnFromExplorer.Text := CLang.fsText("btnFromExplorer")
        for iIndex, oLabel in CMainWindow.aLevelLabels
            oLabel.Text := CLang.fsText(iIndex = 1 ? "lblLevel1" : "lblLevelN")
        CMainWindow.oChkSub.Text := CLang.fsText("chkSub")
        CMainWindow.oLblHint.Text := CLang.fsText("hint")
        CMainWindow.oBtnSave.Text := CLang.fsText("btnSave")
        CMainWindow.oChkActive.Text := CLang.fsText("chkActive")
        CMainWindow.oLblHotkeys.Text := CLang.fsText("lblHotkeys", CLang.fsHotkeyText(CSettings.sFixHotkey), CLang.fsHotkeyText(CSettings.sEditHotkey))
        ; field lists ("(none)" is translated) and direction lists, keeping the choices
        aLevels := CMainWindow.faEditorLevels(true)
        CMainWindow.fFillFieldLists()
        CMainWindow.fSetEditorLevels(aLevels)
    }

    ; Fills the field lists: level 1 without "(none)", the others with it first.
    static fFillFieldLists() {
        aNames := []
        for sKey in CMainWindow.aKeys
            aNames.Push(CMainWindow.fsFieldName(sKey))
        for iIndex, oDdl in CMainWindow.aFieldDdls {
            oDdl.Delete()
            if (iIndex > 1)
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

    ; Levels chosen in the editor: [{sKey, lDesc}]. With plKeepEmpty, levels set to "(none)" give {sKey: ""}.
    static faEditorLevels(plKeepEmpty := false) {
        aLevels := []
        for iIndex, oDdl in CMainWindow.aFieldDdls {
            iValue := oDdl.Value
            iKey := iIndex = 1 ? iValue : iValue - 1
            if (iKey < 1 || iKey > CMainWindow.aKeys.Length) {
                if plKeepEmpty
                    aLevels.Push({sKey: "", lDesc: false})
                continue
            }
            aLevels.Push({sKey: CMainWindow.aKeys[iKey], lDesc: CMainWindow.aDirDdls[iIndex].Value = 2})
        }
        return aLevels
    }

    ; Puts levels into the editor (missing levels become "(none)").
    static fSetEditorLevels(paLevels) {
        aUsed := []
        for oLevel in paLevels
            if (oLevel.sKey != "")
                aUsed.Push(oLevel)
        loop CMainWindow.iLevels {
            iLevel := A_Index
            if (iLevel <= aUsed.Length) {
                iKey := CMainWindow.fiKeyIndex(aUsed[iLevel].sKey)
                CMainWindow.aFieldDdls[iLevel].Value := iLevel = 1 ? iKey : iKey + 1
                CMainWindow.fFillDirections(iLevel)
                CMainWindow.aDirDdls[iLevel].Value := aUsed[iLevel].lDesc ? 2 : 1
            } else {
                CMainWindow.aFieldDdls[iLevel].Value := 1   ; level 1: Name; others: (none)
                CMainWindow.fFillDirections(iLevel)
                CMainWindow.aDirDdls[iLevel].Value := 1
            }
        }
    }

    ; Fills the direction list of a level with the words of its field ("Ascending — A to Z").
    static fFillDirections(piLevel) {
        oDir := CMainWindow.aDirDdls[piLevel]
        iOld := oDir.Value
        iValue := CMainWindow.aFieldDdls[piLevel].Value
        iKey := piLevel = 1 ? iValue : iValue - 1
        sKey := (iKey >= 1 && iKey <= CMainWindow.aKeys.Length) ? CMainWindow.aKeys[iKey] : ""
        aTexts := []
        for lDesc in [false, true] {
            sText := CLang.fsText(lDesc ? "dirDesc" : "dirAsc")
            sWords := sKey != "" ? CPropKey.fsDirectionWords(sKey, lDesc) : ""
            aTexts.Push(sWords != "" ? sText " — " sWords : sText)
        }
        oDir.Delete()
        oDir.Add(aTexts)
        oDir.Value := iOld = 2 ? 2 : 1
        oDir.Enabled := sKey != ""
    }

    static fOnFieldChanged(piLevel) => CMainWindow.fFillDirections(piLevel)

    ; Loads a folder and a sorting into the editor.
    static fLoadEditor(psFolder, psSpec, plSub) {
        CMainWindow.oEdFolder.Value := psFolder
        CMainWindow.fSetEditorLevels(CSortSpec.faParse(psSpec))
        CMainWindow.oChkSub.Value := plSub ? 1 : 0
    }

    ; Fills the list of folders with a fixed sorting (sorted by folder).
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
                oLv.Add(, oEntry.sFolder, CSortSpec.fsSummary(oEntry.sSpec), oEntry.lSub ? CLang.fsText("yes") : "", oEntry.sSaved)
                CMainWindow.aRowFolders.Push(oEntry.sFolder)
            }
        }
        oLv.Opt("+Redraw")
        CMainWindow.oBtnDelete.Enabled := false
        CMainWindow.fSetStatus(CLang.fsText("stReady", CStore.oEntries.Count))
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
        oEntry := CStore.foGet(CMainWindow.aRowFolders[piRow])
        if !IsObject(oEntry)
            return
        CMainWindow.fLoadEditor(oEntry.sFolder, oEntry.sSpec, oEntry.lSub)
        CMainWindow.oBtnDelete.Enabled := true
    }

    static fSetStatus(psText) {
        CMainWindow.sStatus := psText
        CMainWindow.oSb.SetText(" " psText, 1)
    }

    static fOnSize(piMinMax, piWidth, piHeight) {
        if (piMinMax = -1)
            return
        iDy := piHeight - CMainWindow.iBaseH
        CMainWindow.oLv.Move(, , piWidth - 20, CMainWindow.iListH + iDy)
        for aItem in CMainWindow.aBottom
            aItem[1].Move(, aItem[2] + iDy)
        CMainWindow.oGrp.Move(, , piWidth - 20)
        CMainWindow.oDdlLang.Move(piWidth - 10 - 110)
        CMainWindow.oLblHotkeys.Move(, , Max(100, piWidth - 126 - 130))
        CStatusVersion.fLayout(CMainWindow.oSb, piWidth)
    }

    static fOnClose() {
        CSettings.fSave()
        CMainWindow.oGui.Hide()   ; the script keeps running in the tray
        return true
    }

    static fOnNew() {
        CMainWindow.oLv.Modify(0, "-Select")
        CMainWindow.oBtnDelete.Enabled := false
        CMainWindow.fLoadEditor("", "System.ItemNameDisplay:A", false)
        CMainWindow.oEdFolder.Focus()
    }

    static fOnDelete() {
        iRow := CMainWindow.oLv.GetNext(0)
        if (iRow < 1 || iRow > CMainWindow.aRowFolders.Length)
            return
        sFolder := CMainWindow.aRowFolders[iRow]
        CMainWindow.oGui.Opt("+OwnDialogs")
        if (MsgBox(CLang.fsText("confirmDelete", sFolder), CLang.fsText("appTitle"), "YesNo Icon? Default2") != "Yes")
            return
        CStore.fDelete(sFolder)
        CMainWindow.fFillList()
        CMainWindow.fSetStatus(CLang.fsText("stDeleted", sFolder))
    }

    static fOnApplyOpen() {
        iCount := CWatcher.fiApplyToOpen()
        CMainWindow.fSetStatus(CLang.fsText("stApplied", iCount))
    }

    static fOnBrowse() {
        sPath := CFolderPicker.fsPick(CMainWindow.oGui, CMainWindow.oEdFolder.Value, CLang.fsText("lblFolder"))
        if (sPath != "")
            CMainWindow.oEdFolder.Value := CExplorerView.fsNormalize(sPath)
    }

    ; Reads the sorting an open Explorer tab shows for the folder of the editor.
    static fOnFromExplorer() {
        sFolder := CExplorerView.fsNormalize(CMainWindow.oEdFolder.Value)
        for oTab in CExplorerView.faOpenTabs() {
            if (sFolder != "" && oTab.sFolder != sFolder)
                continue
            oFolderView := CExplorerView.foFolderView(oTab.oWindow)
            sSpec := IsObject(oFolderView) ? CExplorerView.fsReadSort(oFolderView) : ""
            if (sSpec = "")
                continue
            CMainWindow.oEdFolder.Value := oTab.sFolder
            CMainWindow.fSetEditorLevels(CSortSpec.faParse(sSpec))
            CMainWindow.fSetStatus(CLang.fsText("stRead"))
            return
        }
        CMainWindow.fSetStatus(CLang.fsText("stNotOpen"))
    }

    static fOnSave() {
        CMainWindow.oGui.Opt("+OwnDialogs")
        sFolder := CExplorerView.fsNormalize(CMainWindow.oEdFolder.Value)
        if (sFolder = "") {
            MsgBox(CLang.fsText("errNoFolder"), CLang.fsText("appTitle"), "Icon!")
            return
        }
        if (!CFileApi.flFolderExists(sFolder) && SubStr(sFolder, 1, 2) != "::"
            && MsgBox(CLang.fsText("errFolderMissing", sFolder), CLang.fsText("appTitle"), "YesNo Icon? Default2") != "Yes")
            return
        aLevels := CMainWindow.faEditorLevels()
        if !aLevels.Length {
            MsgBox(CLang.fsText("errNoField"), CLang.fsText("appTitle"), "Icon!")
            return
        }
        CStore.foSet(sFolder, CSortSpec.fsFormat(aLevels), CMainWindow.oChkSub.Value)
        CMainWindow.fFillList()
        CMainWindow.fSelectRow(sFolder)
        iCount := CWatcher.fiApplyToOpen()
        CMainWindow.fSetStatus(CLang.fsText("stSaved", sFolder) (iCount ? "  —  " CLang.fsText("stApplied", iCount) : ""))
    }

    static fOnLanguage() {
        CLang.sLang := CMainWindow.oDdlLang.Value = 2 ? "pt" : "en"
        CMainWindow.fApplyTexts()
        CMainWindow.fFillList()
        CApp.fBuildTrayMenu()
        CSettings.fSave()
    }

    ; Refreshes the list when the window exists (after Ctrl+F1).
    static fRefresh() {
        if IsObject(CMainWindow.oGui)
            CMainWindow.fFillList()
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

    ; Sizes the parts: the version part is as wide as its text plus the size grip.
    ;   poStatusBar - the status bar; piWidth - client width in GUI units (as the Size event gives it).
    static fLayout(poStatusBar, piWidth) {
        CStatusVersion.oSb := poStatusBar
        fScale := A_ScreenDPI / 96
        iVersion := Round((CStatusVersion.fiTextWidth(sAppVersion) + 16 + DllCall("GetSystemMetrics", "Int", 2)) / fScale)   ; SM_CXVSCROLL
        poStatusBar.SetParts(Max(50, piWidth - iVersion))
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
        HotIfWinActive("ahk_class CabinetWClass")
        try Hotkey(CSettings.sFixHotkey, (*) => CApp.fOnFixHotkey())
        try Hotkey(CSettings.sEditHotkey, (*) => CApp.fOnEditHotkey())
        HotIfWinActive()
        CWatcher.fStart()
        ; started by hand: show the window; "/tray" (e.g. from the Startup folder): tray only
        lTray := false
        for sArg in A_Args
            if (sArg = "/tray")
                lTray := true
        if !lTray
            CMainWindow.fShow()
    }

    static fBuildTrayMenu() {
        oMenu := A_TrayMenu
        oMenu.Delete()
        oMenu.Add(CLang.fsText("trayOpen"), (*) => CMainWindow.fShow())
        oMenu.Add(CLang.fsText("trayActive"), (*) => CApp.fSetActive(!CWatcher.lActive))
        if CWatcher.lActive
            oMenu.Check(CLang.fsText("trayActive"))
        oMenu.Add()
        oMenu.Add(CLang.fsText("trayExit"), (*) => CApp.fExit())
        oMenu.Default := CLang.fsText("trayOpen")
        oMenu.ClickCount := 1
        A_IconTip := CLang.fsText("trayTip", CLang.fsHotkeyText(CSettings.sFixHotkey), CLang.fsHotkeyText(CSettings.sEditHotkey))
    }

    static fSetActive(plActive) {
        CWatcher.lActive := plActive
        if plActive
            CWatcher.oState.Clear()   ; the open folders get their fixed sorting again
        CApp.fBuildTrayMenu()
        if IsObject(CMainWindow.oGui)
            CMainWindow.oChkActive.Value := plActive ? 1 : 0
        CSettings.fSave()
    }

    ; Ctrl+F1: fixes the sorting the active Explorer tab shows now for its folder.
    static fOnFixHotkey() {
        try oTab := CExplorerView.foActiveTab()
        catch
            oTab := ""
        if !IsObject(oTab) || !IsObject(oTab.oFolderView) {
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
        oOld := CStore.foGet(oTab.sFolder)
        if (IsObject(oOld) && oOld.sSpec = sSpec) {
            CApp.fNotify(CLang.fsText("toastSame"), CLang.fsText("toastBody", oTab.sFolder, CSortSpec.fsSummary(sSpec)))
            return
        }
        CStore.foSet(oTab.sFolder, sSpec, IsObject(oOld) ? oOld.lSub : false)
        CWatcher.fMarkTab(oTab, sSpec)
        CApp.fNotify(CLang.fsText(IsObject(oOld) ? "toastUpdated" : "toastFixed"),
            CLang.fsText("toastBody", oTab.sFolder, CSortSpec.fsSummary(sSpec)))
        CMainWindow.fRefresh()
    }

    ; Ctrl+Shift+F1: opens the window on the folder of the active Explorer tab.
    static fOnEditHotkey() {
        sFolder := "", sSpec := ""
        try {
            oTab := CExplorerView.foActiveTab()
            if IsObject(oTab) {
                sFolder := oTab.sFolder
                if IsObject(oTab.oFolderView)
                    sSpec := CExplorerView.fsReadSort(oTab.oFolderView)
            }
        }
        CMainWindow.fShow(sFolder, sSpec)
    }

    ; Windows notification (toast); TrayTip needs the tray icon, which this script always has.
    static fNotify(psTitle, psText, plWarning := false) {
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
