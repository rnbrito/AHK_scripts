#Requires AutoHotkey v2.0
#SingleInstance Force
; =============================================================================
;  WeekFolderOrganizer — turns date-named folders into week folders and groups
;  files and folders into week folders, straight from Explorer or the Desktop.
;
;  Version 1.0.1 — 2026-11-21
;    1.0.1: every variable and constant has a type prefix (sLang, sHotkeyName,
;           sIidShellItem, iSvsiSelect...) and nested functions an "f" prefix,
;           as in the other scripts. No change in behaviour.
;
;  Week folder name:
;    _YYYY-wWW_MM.DD~MM.DD   e.g. _2026-w47_NO.16~NO.22
;      YYYY  - ISO 8601 week-numbering year (see below).
;      WW    - ISO 8601 week number, two digits.
;      MM.DD - Monday and Sunday of the week; the month is a two-letter code:
;              JA FE MR AL MA JN JL AU SE OC NO DE.
;    ISO 8601 weeks start on Monday. Week 1 is the week that holds the first
;    Thursday of the year (the same as: the week that holds January 4, or the
;    first week with at least 4 of its days in the new year). So the days of
;    late December can belong to week 1 of the next year, and the days of
;    early January to week 52 or 53 of the year before; the folder takes the
;    year of the week, not of the day.
;
;  How it works:
;    * Runs in the background (tray icon). Press F1 (sHotkeyName below) while
;      the file list of an Explorer window, or the Desktop, has the focus.
;      Anywhere else F1 keeps its normal behaviour, including while a name is
;      being edited in Explorer. The selection is read through the Shell
;      (Shell.Application / the Desktop's shell view); the clipboard is never
;      used. With tabbed Explorer (Windows 11) the active tab is used.
;    * Part 1 — one selected folder whose whole name is a date:
;        optional leading "_", 4-digit year, month, day, separated by "-" or
;        "." or nothing, and nothing after the date. Examples: 2026-11-18,
;        _2026.11.18, 20261118, _20261118. The date must exist.
;      A small window shows the week folder name for that date, selected and
;      editable. On "Rename" the folder is moved to its own parent folder
;      under the new name through the Windows Shell (IFileOperation), exactly
;      as Explorer does it: when a folder with that name already exists there,
;      Explorer itself asks whether to merge them, and you answer.
;    * Part 2 — anything else (files, folders, several items):
;      The creation and modification dates of every selected item are read
;      and grouped by ISO week. A window shows both groupings (how many weeks,
;      how many items in each, and whether all items share the same day) and
;      preselects the date that groups better (fewer weeks; on a tie, the
;      larger group; on a tie, the modification date). You can switch.
;        - All items in one week: "Move" creates the week folder (when it does
;          not exist) in the folder being viewed and moves the items into it.
;        - Items in several weeks: the weeks are listed with their item counts
;          and you choose
;            Distribute: each item goes to the folder of its own week; or
;            Join: every item goes to the week selected in the list.
;      Folders that already have a week folder name are left out of the move.
;    * Every move or rename is one batched IFileOperation with Explorer's own
;      progress window, its own conflict questions (merge folders, replace
;      files) and an undo record, so Ctrl+Z in Explorer undoes it. Shell copy
;      hooks (e.g. Hardlink Shell Extension) run as they do for a move made
;      in Explorer. The script never answers Explorer's questions for you.
;      Week folders created by the script that stay empty (move cancelled) are
;      removed again.
;
;  Settings (top of the script, no settings window):
;    sLang       - interface language: "en" (English) or "pt" (Portuguese).
;    sHotkeyName - the key, in AutoHotkey syntax ("F1", "^F1"...).
;
;  Code layout (each class is self-contained, ready to move to a library):
;    cLang              - interface texts in English and Portuguese.
;    cWeekFormat        - dates, ISO weeks and week folder names.
;    cDateGrouping      - reads item dates and groups items by week.
;    cExplorerSelection - finds the Explorer tab / Desktop and its selection.
;    cShellFileOp       - IFileOperation (Explorer's move engine) through COM.
;    cUi                - shared window helpers.
;    cRenameDialog      - the Part 1 window.
;    cMoveDialog        - the Part 2 window.
;    cApp               - hotkey, tray icon and the flow of both parts.
; =============================================================================

; ---------------------------------------------------------------------------
;  Settings
; ---------------------------------------------------------------------------
sLang := "en"           ; interface language: "en" or "pt"
sHotkeyName := "F1"     ; key that starts the script in Explorer / on the Desktop

cApp.Start()
return

; ===========================================================================
;  cLang — interface texts
; ===========================================================================
class cLang {
    ; Every text: key => [English, Portuguese]. {1}, {2}... are placeholders.
    static mText := Map(
        "appTitle", ["Week Folder Organizer", "Organizador de pastas por semana"],
        "trayTip", ["Week Folder Organizer`nPress {1} in Explorer or on the Desktop",
            "Organizador de pastas por semana`nAperte {1} no Explorer ou na Área de Trabalho"],
        "noWindow", ["Could not read this Explorer window.", "Não consegui ler esta janela do Explorer."],
        "noSelection", ["Select one or more files or folders first.", "Selecione antes um ou mais arquivos ou pastas."],
        "noFileSystem", ["The selection has no files or folders on disk.", "A seleção não tem arquivos nem pastas do disco."],
        "noTargetDir", ["Could not find the folder where the week folder would be created (the items come from different folders).",
            "Não encontrei a pasta onde criar a pasta da semana (os itens vêm de pastas diferentes)."],
        "onlyWeekFolders", ["The selection only has week folders; there is nothing to group.",
            "A seleção só tem pastas de semana; não há nada para agrupar."],
        "errUnexpected", ["Unexpected error:`n{1}", "Erro inesperado:`n{1}"],
        "errCreateDir", ["Could not create the folder:`n{1}`n`n{2}", "Não consegui criar a pasta:`n{1}`n`n{2}"],
        "errFileInTheWay", ["A file (not a folder) already has this name:`n{1}", "Já existe um arquivo (não pasta) com este nome:`n{1}"],
        "errFileOp", ["Windows could not complete the operation:`n{1}", "O Windows não conseguiu concluir a operação:`n{1}"],
        "badName", ["The name is empty or has a character that is not allowed (\ / : * ? `" < > |).",
            "O nome está vazio ou tem um caractere não permitido (\ / : * ? `" < > |)."],
        "renDateIs", ["The folder name is the date {1}.", "O nome da pasta é a data {1}."],
        "renWeekIs", ["ISO week {2} of {1}: Monday {3} to Sunday {4}.", "Semana ISO {2} de {1}: segunda {3} a domingo {4}."],
        "renNewName", ["New name:", "Novo nome:"],
        "renExists", ["A folder with this name already exists here. Explorer will ask whether to merge them.",
            "Já existe uma pasta com este nome aqui. O Explorer vai perguntar se quer mesclar."],
        "btnRename", ["&Rename", "&Renomear"],
        "btnMove", ["&Move", "&Mover"],
        "btnCancel", ["Cancel", "Cancelar"],
        "moveHeader", ["{1} item(s) selected. The week folders go in:`n{2}", "{1} item(s) selecionado(s). As pastas de semana ficam em:`n{2}"],
        "moveSkipped", ["{1} week folder(s) in the selection will stay where they are.",
            "{1} pasta(s) de semana na seleção vão ficar onde estão."],
        "dateGroup", ["Date to use", "Data a usar"],
        "kindC", ["Creation date", "Data de criação"],
        "kindM", ["Modification date", "Data de modificação"],
        "weeksOne", ["1 week", "1 semana"],
        "weeksMany", ["{1} weeks", "{1} semanas"],
        "sameDay", ["same day {1}", "mesmo dia {1}"],
        "recommended", ["recommended", "recomendada"],
        "colFolder", ["Week folder", "Pasta da semana"],
        "colItems", ["Items", "Itens"],
        "colStatus", ["Folder", "Pasta"],
        "statusExists", ["exists", "já existe"],
        "statusNew", ["new", "nova"],
        "actDistribute", ["&Distribute: each item goes to the folder of its own week",
            "&Distribuir: cada item vai para a pasta da sua semana"],
        "actJoin", ["&Join: every item goes to the week selected in the list",
            "&Juntar: todos os itens vão para a semana selecionada na lista"],
        "noteOneWeek", ["All items are in the same week: they go into this folder.",
            "Todos os itens estão na mesma semana: vão para esta pasta."],
        "noteManyWeeks", ["The items fall in different weeks. Choose Distribute or Join.",
            "Os itens caem em semanas diferentes. Escolha Distribuir ou Juntar."],
        "pickWeek", ["Select in the list the week that receives every item.",
            "Selecione na lista a semana que recebe todos os itens."]
    )

    ; Returns the text of a key in the language of sLang, with the placeholders
    ; {1}, {2}... replaced by the parameters.
    ;   psKey    - key in mText.
    ;   paParams - values for the placeholders.
    static T(psKey, paParams*) {
        global sLang
        sText := cLang.mText[psKey][sLang = "pt" ? 2 : 1]
        for iIndex, xParam in paParams
            sText := StrReplace(sText, "{" iIndex "}", xParam)
        return sText
    }
}

; ===========================================================================
;  cWeekFormat — dates, ISO weeks and week folder names
; ===========================================================================
class cWeekFormat {
    ; Two-letter month codes used in the week folder names.
    static aMonthCodes := ["JA", "FE", "MR", "AL", "MA", "JN", "JL", "AU", "SE", "OC", "NO", "DE"]

    ; Parses a folder name that is only a date: optional "_", YYYY, MM, DD,
    ; separated by "-" or "." (the same one twice) or by nothing.
    ; Returns the date as YYYYMMDD, or "" when the name is not a valid date.
    ;   psName - the folder name (no path).
    static ParseDateName(psName) {
        if !RegExMatch(psName, "^_?(\d{4})([-.]?)(\d{2})\2(\d{2})$", &oMatch)
            return ""
        sDate := oMatch[1] oMatch[3] oMatch[4]
        return IsTime(sDate) ? sDate : ""
    }

    ; Tells whether a name already is a week folder name (_YYYY-wWW_...).
    ;   psName - the file or folder name (no path).
    static IsWeekFolderName(psName) => RegExMatch(psName, "^_\d{4}-w\d{2}_") ? true : false

    ; Returns the ISO weekday of a date: 1 = Monday ... 7 = Sunday.
    ;   psDate - timestamp YYYYMMDD[HH24MISS].
    static IsoWeekday(psDate) => Mod(Integer(FormatTime(psDate, "WDay")) + 5, 7) + 1

    ; Returns the ISO week of a date as an object:
    ;   iYear (ISO week-numbering year), iWeek, sMonday, sSunday (YYYYMMDD),
    ;   sKey ("YYYY-wWW", sorts in date order) and sFolder (week folder name).
    ;   psDate - timestamp YYYYMMDD[HH24MISS].
    static WeekOf(psDate) {
        sDay := SubStr(psDate, 1, 8)
        sMonday := SubStr(DateAdd(sDay, 1 - cWeekFormat.IsoWeekday(sDay), "Days"), 1, 8)
        sThursday := SubStr(DateAdd(sMonday, 3, "Days"), 1, 8)
        sSunday := SubStr(DateAdd(sMonday, 6, "Days"), 1, 8)
        ; The week belongs to the year of its Thursday; its number counts the
        ; Thursdays of that year up to this one.
        iYear := Integer(SubStr(sThursday, 1, 4))
        iWeek := (Integer(FormatTime(sThursday, "YDay")) - 1) // 7 + 1
        oWeek := {iYear: iYear, iWeek: iWeek, sMonday: sMonday, sSunday: sSunday}
        oWeek.sKey := Format("{:04}-w{:02}", iYear, iWeek)
        oWeek.sFolder := cWeekFormat.FolderName(iYear, iWeek, sMonday, sSunday)
        return oWeek
    }

    ; Builds the week folder name _YYYY-wWW_MM.DD~MM.DD.
    ;   piYear, piWeek     - ISO year and week.
    ;   psMonday, psSunday - first and last day of the week (YYYYMMDD).
    static FolderName(piYear, piWeek, psMonday, psSunday) {
        return Format("_{:04}-w{:02}_{}~{}", piYear, piWeek,
            cWeekFormat.ShortDay(psMonday), cWeekFormat.ShortDay(psSunday))
    }

    ; Returns a day as "MM.DD" with the month code, e.g. "NO.16".
    ;   psDate - YYYYMMDD.
    static ShortDay(psDate) => cWeekFormat.aMonthCodes[Integer(SubStr(psDate, 5, 2))] "." SubStr(psDate, 7, 2)

    ; Returns a date as YYYY-MM-DD for display.
    ;   psDate - YYYYMMDD[HH24MISS].
    static Display(psDate) => SubStr(psDate, 1, 4) "-" SubStr(psDate, 5, 2) "-" SubStr(psDate, 7, 2)
}

; ===========================================================================
;  cDateGrouping — item dates grouped by week
; ===========================================================================
class cDateGrouping {
    ; Reads the creation and modification dates of an item.
    ; Returns {sPath, sName, mDate: Map("C", ts, "M", ts), mWeek: Map("C", week, "M", week)}.
    ;   psPath - full path of a file or folder.
    static ReadItem(psPath) {
        SplitPath(psPath, &sName)
        oItem := {sPath: psPath, sName: sName, mDate: Map(), mWeek: Map()}
        for sKind in ["C", "M"] {
            sDate := FileGetTime(psPath, sKind)
            oItem.mDate[sKind] := sDate
            oItem.mWeek[sKind] := cWeekFormat.WeekOf(sDate)
        }
        return oItem
    }

    ; Groups items by the week of one of their dates.
    ; Returns {aWeeks: [{oWeek, aItems}, ...] in date order, sSameDay: YYYYMMDD
    ; when every item has that same day, otherwise ""}.
    ;   paItems - items from ReadItem.
    ;   psKind  - "C" (creation) or "M" (modification).
    static Group(paItems, psKind) {
        mByKey := Map()   ; a Map enumerates string keys in order: YYYY-wWW sorts by date
        sSameDay := ""
        for iIndex, oItem in paItems {
            oWeek := oItem.mWeek[psKind]
            if !mByKey.Has(oWeek.sKey)
                mByKey[oWeek.sKey] := {oWeek: oWeek, aItems: []}
            mByKey[oWeek.sKey].aItems.Push(oItem)
            sDay := SubStr(oItem.mDate[psKind], 1, 8)
            if (iIndex = 1)
                sSameDay := sDay
            else if (sDay != sSameDay)
                sSameDay := ""
        }
        aWeeks := []
        for sKey, oGroup in mByKey
            aWeeks.Push(oGroup)
        return {aWeeks: aWeeks, sSameDay: (paItems.Length > 1 ? sSameDay : "")}
    }

    ; Returns the size of the largest week group.
    ;   poGrouping - result of Group.
    static LargestGroup(poGrouping) {
        iMax := 0
        for oGroup in poGrouping.aWeeks
            iMax := Max(iMax, oGroup.aItems.Length)
        return iMax
    }

    ; Chooses the date that groups better: fewer weeks, then the larger group,
    ; then a common day; on a full tie, the modification date.
    ; Returns "C" or "M".
    ;   poCreated, poModified - results of Group for each date.
    static Recommend(poCreated, poModified) {
        iC := poCreated.aWeeks.Length, iM := poModified.aWeeks.Length
        if (iC != iM)
            return iC < iM ? "C" : "M"
        iC := cDateGrouping.LargestGroup(poCreated), iM := cDateGrouping.LargestGroup(poModified)
        if (iC != iM)
            return iC > iM ? "C" : "M"
        if ((poCreated.sSameDay != "") != (poModified.sSameDay != ""))
            return poCreated.sSameDay != "" ? "C" : "M"
        return "M"
    }
}

; ===========================================================================
;  cExplorerSelection — the Explorer tab or Desktop and its selection
; ===========================================================================
class cExplorerSelection {
    ; Reads the view of an Explorer window or of the Desktop.
    ; Returns {hWnd, oDoc (the shell view's Document), sFolder (path of the
    ; folder being viewed, "" when it is not a disk folder), aPaths (paths of
    ; the selected items)}, or "" when the window cannot be read.
    ;   phWnd - the Explorer (CabinetWClass) or Desktop (Progman/WorkerW) window.
    static Get(phWnd) {
        sClass := WinGetClass(phWnd)
        oWindow := (sClass = "CabinetWClass") ? cExplorerSelection.FindExplorerTab(phWnd) : cExplorerSelection.FindDesktop()
        if !IsObject(oWindow)
            return ""
        oDoc := oWindow.Document
        sFolder := ""
        try sFolder := oDoc.Folder.Self.Path
        if !DirExist(sFolder)
            sFolder := ""
        aPaths := []
        for oItem in oDoc.SelectedItems()
            aPaths.Push(oItem.Path)
        return {hWnd: phWnd, oDoc: oDoc, sFolder: sFolder, aPaths: aPaths}
    }

    ; Returns the Shell window object of the active tab of an Explorer window,
    ; or "" when not found.
    ;   phWnd - the CabinetWClass window.
    static FindExplorerTab(phWnd) {
        static sIidShellBrowser := "{000214E2-0000-0000-C000-000000000046}"
        hActiveTab := 0
        try hActiveTab := ControlGetHwnd("ShellTabWindowClass1", phWnd)
        for oWindow in ComObject("Shell.Application").Windows {
            try {
                if (oWindow.HWND != phWnd)
                    continue
                if hActiveTab {
                    ; Several tabs share the window: compare the tab of this view.
                    oBrowser := ComObjQuery(oWindow, sIidShellBrowser, sIidShellBrowser)
                    ComCall(3, oBrowser, "ptr*", &hTab := 0)   ; IOleWindow::GetWindow
                    if (hTab != hActiveTab)
                        continue
                }
                return oWindow
            }
        }
        return ""
    }

    ; Returns the Shell window object of the Desktop, or "" when not found.
    static FindDesktop() {
        static iSwcDesktop := 8, iSwfoNeedDispatch := 1
        oHwnd := Buffer(4, 0)
        try return ComObject("Shell.Application").Windows.FindWindowSW(0, 0, iSwcDesktop, ComValue(0x4003, oHwnd.Ptr), iSwfoNeedDispatch)
        return ""
    }

    ; Selects an item of the view by name (and only it), when it is there.
    ;   poDoc  - the shell view's Document.
    ;   psName - the item name.
    static SelectByName(poDoc, psName) {
        static iSvsiSelect := 0x1, iSvsiDeselectOthers := 0x4, iSvsiEnsureVisible := 0x8, iSvsiFocused := 0x10
        try {
            oItem := poDoc.Folder.ParseName(psName)
            if IsObject(oItem)
                poDoc.SelectItem(oItem, iSvsiSelect | iSvsiDeselectOthers | iSvsiEnsureVisible | iSvsiFocused)
        }
    }
}

; ===========================================================================
;  cShellFileOp — IFileOperation, the engine Explorer uses to move files
; ===========================================================================
class cShellFileOp {
    static sClsidFileOperation := "{3AD05575-8857-4850-9277-11B85BDB8E09}"
    static sIidFileOperation := "{947AAB5F-0A5C-4C13-B4D6-4BF7836FC9F8}"
    static sIidShellItem := "{43826D1E-E718-42EE-BC55-A1E261C37BFE}"
    ; FOF_ALLOWUNDO | FOF_NOCONFIRMMKDIR | FOFX_SHOWELEVATIONPROMPT | FOFX_ADDUNDORECORD:
    ; the same behaviour as a move made in Explorer, undoable with Ctrl+Z there.
    static iFlags := 0x40 | 0x200 | 0x40000 | 0x20000000

    ; Moves items in ONE operation (one progress window, one undo step).
    ; Conflicts (merge folders, replace files) are asked by Explorer's own dialogs.
    ; Returns true when everything was done, false when the user cancelled or
    ; skipped something. Throws when Windows reports an error.
    ;   paMoves - array of {sSource, sDestDir, sNewName} ("" = keep the name).
    ;   phOwner - window that owns the progress and question dialogs.
    static MoveBatch(paMoves, phOwner := 0) {
        oOp := ComObject(cShellFileOp.sClsidFileOperation, cShellFileOp.sIidFileOperation)
        ComCall(5, oOp, "uint", cShellFileOp.iFlags)          ; SetOperationFlags
        if phOwner
            ComCall(9, oOp, "ptr", phOwner)                   ; SetOwnerWindow
        for oMove in paMoves {
            oSource := cShellFileOp.ItemFromPath(oMove.sSource)
            oDest := cShellFileOp.ItemFromPath(oMove.sDestDir)
            if (oMove.sNewName = "")
                ComCall(14, oOp, "ptr", oSource, "ptr", oDest, "ptr", 0, "ptr", 0)               ; MoveItem
            else
                ComCall(14, oOp, "ptr", oSource, "ptr", oDest, "wstr", oMove.sNewName, "ptr", 0) ; MoveItem
        }
        try
            ComCall(21, oOp)                                  ; PerformOperations
        catch OSError as oErr {
            ; Cancelling in the progress window is reported as an error: tell it apart.
            if cShellFileOp.AnyAborted(oOp)
                return false
            throw oErr
        }
        return !cShellFileOp.AnyAborted(oOp)
    }

    ; Tells whether the user cancelled or skipped any part of an operation.
    ;   poOp - the IFileOperation after PerformOperations.
    static AnyAborted(poOp) {
        try {
            ComCall(22, poOp, "int*", &lAborted := 0)         ; GetAnyOperationsAborted
            return lAborted ? true : false
        }
        return false
    }

    ; Returns an IShellItem (wrapped, released automatically) for a path.
    ;   psPath - full path of a file or folder.
    static ItemFromPath(psPath) {
        static oIid := cShellFileOp.GuidBuffer(cShellFileOp.sIidShellItem)
        DllCall("shell32\SHCreateItemFromParsingName", "wstr", psPath, "ptr", 0, "ptr", oIid, "ptr*", &pItem := 0, "hresult")
        return ComValue(13, pItem)
    }

    ; Returns a 16-byte buffer holding a GUID.
    ;   psGuid - "{xxxxxxxx-...}".
    static GuidBuffer(psGuid) {
        oGuid := Buffer(16)
        DllCall("ole32\CLSIDFromString", "wstr", psGuid, "ptr", oGuid, "hresult")
        return oGuid
    }
}

; ===========================================================================
;  cUi — shared window helpers
; ===========================================================================
class cUi {
    ; Shows a message box above everything.
    ;   psText - the message.
    ;   piIcon - 0x10 error, 0x30 warning, 0x40 information.
    static Message(psText, piIcon := 0x40) {
        MsgBox(psText, cLang.T("appTitle"), piIcon | 0x40000)
    }

    ; Creates a dialog window with the script's look.
    static NewDialog() {
        oGui := Gui("+AlwaysOnTop -MinimizeBox -MaximizeBox", cLang.T("appTitle"))
        oGui.SetFont("s9", "Segoe UI")
        oGui.MarginX := 14, oGui.MarginY := 12
        return oGui
    }

    ; Shows a dialog centred over the Explorer window (or, for the Desktop, on
    ; the monitor under the mouse) and waits until it is closed.
    ;   poGui        - the dialog.
    ;   phOwner      - the Explorer or Desktop window.
    ;   pfAfterShow - optional function called once the dialog is visible.
    static ShowModal(poGui, phOwner, pfAfterShow := "") {
        poGui.Show("Hide AutoSize")
        poGui.GetPos(, , &iW, &iH)
        iCx := A_ScreenWidth // 2, iCy := A_ScreenHeight // 2
        try {
            sClass := WinGetClass(phOwner)
            if (sClass = "CabinetWClass") {
                WinGetPos(&iX, &iY, &iOw, &iOh, phOwner)
                iCx := iX + iOw // 2, iCy := iY + iOh // 2
            } else {
                CoordMode("Mouse", "Screen")
                MouseGetPos(&iCx, &iCy)
            }
        }
        ; Keep the dialog inside the work area of the monitor of that point.
        iLeft := 0, iTop := 0, iRight := A_ScreenWidth, iBottom := A_ScreenHeight
        loop MonitorGetCount() {
            MonitorGetWorkArea(A_Index, &iL, &iT, &iR, &iB)
            if (iCx >= iL && iCx < iR && iCy >= iT && iCy < iB) {
                iLeft := iL, iTop := iT, iRight := iR, iBottom := iB
                break
            }
        }
        iX := Max(iLeft, Min(iCx - iW // 2, iRight - iW))
        iY := Max(iTop, Min(iCy - iH // 2, iBottom - iH))
        hGui := poGui.Hwnd
        poGui.Show("x" iX " y" iY)
        if pfAfterShow
            pfAfterShow()
        WinWaitClose(hGui)
    }

    ; Tells whether a text can be a file or folder name.
    ;   psName - the name.
    static IsValidName(psName) {
        return psName != "" && psName != "." && psName != ".." && !RegExMatch(psName, '[\\/:*?"<>|]')
    }
}

; ===========================================================================
;  cRenameDialog — Part 1: rename a date folder to its week
; ===========================================================================
class cRenameDialog {
    ; Asks for the new name of a date folder.
    ; Returns the confirmed name, or "" when cancelled.
    ;   phOwner  - the Explorer or Desktop window.
    ;   psParent - folder that holds the date folder.
    ;   psDate   - the date in the name (YYYYMMDD).
    ;   poWeek   - its week (cWeekFormat.WeekOf).
    static Ask(phOwner, psParent, psDate, poWeek) {
        sResult := ""
        oGui := cUi.NewDialog()
        oGui.AddText("w440", cLang.T("renDateIs", cWeekFormat.Display(psDate)))
        oGui.AddText("w440 y+4", cLang.T("renWeekIs", poWeek.iYear, poWeek.iWeek,
            cWeekFormat.Display(poWeek.sMonday), cWeekFormat.Display(poWeek.sSunday)))
        oGui.AddText("w440 y+12", cLang.T("renNewName"))
        edName := oGui.AddEdit("w440 y+4 r1", poWeek.sFolder)
        txtExists := oGui.AddText("w440 y+6 h30 cMaroon", "")
        btnOk := oGui.AddButton("xm+258 y+8 w88 Default", cLang.T("btnRename"))
        btnCancel := oGui.AddButton("x+6 yp w88", cLang.T("btnCancel"))

        ; Shows the merge note while the typed name already exists.
        fUpdateNote(*) {
            sName := Trim(edName.Value)
            txtExists.Value := (sName != "" && DirExist(psParent "\" sName)) ? cLang.T("renExists") : ""
        }
        ; Accepts the name when it is valid.
        fConfirm(*) {
            sName := Trim(edName.Value)
            if !cUi.IsValidName(sName) {
                cUi.Message(cLang.T("badName"), 0x30)
                return
            }
            sResult := sName
            oGui.Destroy()
        }
        edName.OnEvent("Change", fUpdateNote)
        btnOk.OnEvent("Click", fConfirm)
        btnCancel.OnEvent("Click", (*) => oGui.Destroy())
        oGui.OnEvent("Escape", (*) => oGui.Destroy())
        oGui.OnEvent("Close", (*) => oGui.Destroy())
        fUpdateNote()
        ; Once shown: focus the name with all of it selected (EM_SETSEL).
        cUi.ShowModal(oGui, phOwner, (*) => (edName.Focus(), SendMessage(0xB1, 0, -1, edName)))
        return sResult
    }
}

; ===========================================================================
;  cMoveDialog — Part 2: choose the date and how to group the items
; ===========================================================================
class cMoveDialog {
    ; Shows both groupings and asks what to do.
    ; Returns {oGrouping (the chosen one), sAction ("distribute" | "join"),
    ; oJoinWeek (the week for "join")}, or "" when cancelled.
    ;   phOwner   - the Explorer or Desktop window.
    ;   psTarget  - folder where the week folders go.
    ;   paItems   - items from cDateGrouping.ReadItem.
    ;   piSkipped - number of week folders left out of the selection.
    static Ask(phOwner, psTarget, paItems, piSkipped) {
        mGroupings := Map("C", cDateGrouping.Group(paItems, "C"), "M", cDateGrouping.Group(paItems, "M"))
        sRecommended := cDateGrouping.Recommend(mGroupings["C"], mGroupings["M"])
        oResult := ""
        sShownKind := ""

        oGui := cUi.NewDialog()
        oGui.AddText("w560", cLang.T("moveHeader", paItems.Length, psTarget))
        if piSkipped
            oGui.AddText("w560 y+4 cGray", cLang.T("moveSkipped", piSkipped))
        oGui.AddGroupBox("w560 h76 y+10 Section", cLang.T("dateGroup"))
        rbC := oGui.AddRadio("xs+12 ys+22 w536 Group", cMoveDialog.KindLabel("C", mGroupings["C"], sRecommended))
        rbM := oGui.AddRadio("xs+12 y+8 w536", cMoveDialog.KindLabel("M", mGroupings["M"], sRecommended))
        lvWeeks := oGui.AddListView("xs ys+88 w560 r8 -Multi NoSortHdr",
            [cLang.T("colFolder"), cLang.T("colItems"), cLang.T("colStatus")])
        rbDistribute := oGui.AddRadio("xs y+10 w560 Group Checked", cLang.T("actDistribute"))
        rbJoin := oGui.AddRadio("xs y+6 w560", cLang.T("actJoin"))
        txtNote := oGui.AddText("xs y+8 w560 h18 cNavy", "")
        btnOk := oGui.AddButton("xs+378 y+8 w88 Default", cLang.T("btnMove"))
        btnCancel := oGui.AddButton("x+6 yp w88", cLang.T("btnCancel"))

        ; Fills the week list for the chosen date.
        fRefresh(*) {
            sKind := rbC.Value ? "C" : "M"
            if (sKind = sShownKind)
                return
            sShownKind := sKind
            oGrouping := mGroupings[sKind]
            lvWeeks.Opt("-Redraw")
            lvWeeks.Delete()
            iBestRow := 1, iBestCount := 0
            for iRow, oGroup in oGrouping.aWeeks {
                sStatus := DirExist(psTarget "\" oGroup.oWeek.sFolder) ? cLang.T("statusExists") : cLang.T("statusNew")
                lvWeeks.Add(, oGroup.oWeek.sFolder, oGroup.aItems.Length, sStatus)
                if (oGroup.aItems.Length > iBestCount)
                    iBestRow := iRow, iBestCount := oGroup.aItems.Length
            }
            lvWeeks.Modify(iBestRow, "Select Focus Vis")
            lvWeeks.ModifyCol(1, 330), lvWeeks.ModifyCol(2, "70 Integer"), lvWeeks.ModifyCol(3, 130)
            lvWeeks.Opt("+Redraw")
            lMany := oGrouping.aWeeks.Length > 1
            rbDistribute.Enabled := lMany
            rbJoin.Enabled := lMany
            txtNote.Value := lMany ? cLang.T("noteManyWeeks") : cLang.T("noteOneWeek")
        }
        ; Returns the choice and closes the window.
        fConfirm(*) {
            oGrouping := mGroupings[rbC.Value ? "C" : "M"]
            if (oGrouping.aWeeks.Length = 1) {
                oResult := {oGrouping: oGrouping, sAction: "join", oJoinWeek: oGrouping.aWeeks[1].oWeek}
            } else if rbJoin.Value {
                iRow := lvWeeks.GetNext(0)
                if !iRow {
                    cUi.Message(cLang.T("pickWeek"), 0x30)
                    return
                }
                oResult := {oGrouping: oGrouping, sAction: "join", oJoinWeek: oGrouping.aWeeks[iRow].oWeek}
            } else {
                oResult := {oGrouping: oGrouping, sAction: "distribute", oJoinWeek: ""}
            }
            oGui.Destroy()
        }
        rbC.OnEvent("Click", fRefresh)
        rbM.OnEvent("Click", fRefresh)
        btnOk.OnEvent("Click", fConfirm)
        btnCancel.OnEvent("Click", (*) => oGui.Destroy())
        oGui.OnEvent("Escape", (*) => oGui.Destroy())
        oGui.OnEvent("Close", (*) => oGui.Destroy())
        if (sRecommended = "C")
            rbC.Value := 1
        else
            rbM.Value := 1
        fRefresh()
        btnOk.Focus()
        cUi.ShowModal(oGui, phOwner)
        return oResult
    }

    ; Builds the label of a date option, e.g.
    ; "Modification date: 2 weeks (w46: 3, w47: 5) · recommended".
    ;   psKind       - "C" or "M".
    ;   poGrouping   - result of cDateGrouping.Group.
    ;   psRecommended - the recommended kind.
    static KindLabel(psKind, poGrouping, psRecommended) {
        iWeeks := poGrouping.aWeeks.Length
        sText := cLang.T(psKind = "C" ? "kindC" : "kindM") ": "
            . (iWeeks = 1 ? cLang.T("weeksOne") : cLang.T("weeksMany", iWeeks))
        sList := ""
        for iIndex, oGroup in poGrouping.aWeeks {
            if (iIndex > 4) {
                sList .= ", …"
                break
            }
            sList .= (iIndex > 1 ? ", " : "") Format("w{:02}", oGroup.oWeek.iWeek) ": " oGroup.aItems.Length
        }
        sText .= " (" sList ")"
        if (poGrouping.sSameDay != "")
            sText .= " · " cLang.T("sameDay", cWeekFormat.Display(poGrouping.sSameDay))
        if (psKind = psRecommended)
            sText .= " · " cLang.T("recommended")
        return sText
    }
}

; ===========================================================================
;  cApp — hotkey, tray icon and the flow of both parts
; ===========================================================================
class cApp {
    static lBusy := false

    ; Sets up the tray icon and the hotkey (active only in Explorer / Desktop).
    static Start() {
        global sHotkeyName
        Persistent()
        try TraySetIcon("shell32.dll", 4)
        A_IconTip := cLang.T("trayTip", sHotkeyName)
        HotIf(ObjBindMethod(cApp, "IsExplorerView"))
        Hotkey(sHotkeyName, ObjBindMethod(cApp, "OnHotkey"))
        HotIf()
    }

    ; Hotkey condition: an Explorer window or the Desktop is active and its
    ; file list has the focus (not the address bar, search box, tree or a name
    ; being edited).
    static IsExplorerView(*) {
        try {
            hWnd := WinActive("A")
            sClass := WinGetClass(hWnd)
            if !(sClass = "CabinetWClass" || sClass = "Progman" || sClass = "WorkerW")
                return false
            hFocus := ControlGetFocus(hWnd)
            if !hFocus
                return false
            sFocusClass := WinGetClass(hFocus)
            return sFocusClass = "DirectUIHWND" || sFocusClass = "SysListView32"
        }
        return false
    }

    ; Runs when the hotkey is pressed.
    static OnHotkey(*) {
        if cApp.lBusy
            return
        cApp.lBusy := true
        try
            cApp.Run(WinActive("A"))
        catch Error as oErr
            cUi.Message(cLang.T("errUnexpected", oErr.Message), 0x10)
        cApp.lBusy := false
    }

    ; Reads the selection and starts Part 1 or Part 2.
    ;   phWnd - the active Explorer or Desktop window.
    static Run(phWnd) {
        oSel := cExplorerSelection.Get(phWnd)
        if !IsObject(oSel) {
            cUi.Message(cLang.T("noWindow"), 0x30)
            return
        }
        if !oSel.aPaths.Length {
            cUi.Message(cLang.T("noSelection"))
            return
        }
        aPaths := []
        for sPath in oSel.aPaths
            if (sPath != "" && FileExist(sPath))
                aPaths.Push(sPath)
        if !aPaths.Length {
            cUi.Message(cLang.T("noFileSystem"), 0x30)
            return
        }
        if (aPaths.Length = 1 && InStr(FileExist(aPaths[1]), "D")) {
            SplitPath(aPaths[1], &sName, &sParent)
            sDate := cWeekFormat.ParseDateName(sName)
            if (sDate != "") {
                cApp.RenameDateFolder(oSel, aPaths[1], sName, sParent, sDate)
                return
            }
        }
        cApp.MoveToWeekFolders(oSel, aPaths)
    }

    ; Part 1: renames a date folder to its week folder name, through the Shell
    ; so that Explorer asks to merge when that week folder already exists.
    ;   poSel   - the selection (cExplorerSelection.Get).
    ;   psPath  - the date folder.
    ;   psName  - its name.
    ;   psParent - its parent folder.
    ;   psDate  - the date in the name (YYYYMMDD).
    static RenameDateFolder(poSel, psPath, psName, psParent, psDate) {
        oWeek := cWeekFormat.WeekOf(psDate)
        sNewName := cRenameDialog.Ask(poSel.hWnd, psParent, psDate, oWeek)
        if (sNewName = "" || sNewName == psName)
            return
        try
            lDone := cShellFileOp.MoveBatch([{sSource: psPath, sDestDir: psParent, sNewName: sNewName}], poSel.hWnd)
        catch OSError as oErr {
            cUi.Message(cLang.T("errFileOp", oErr.Message), 0x10)
            return
        }
        if (lDone && poSel.sFolder = psParent) {
            Sleep(300)   ; give the view a moment to show the new name
            cExplorerSelection.SelectByName(poSel.oDoc, sNewName)
        }
    }

    ; Part 2: groups the selected items by week and moves them into week
    ; folders created in the folder being viewed.
    ;   poSel   - the selection (cExplorerSelection.Get).
    ;   paPaths - the selected paths that exist on disk.
    static MoveToWeekFolders(poSel, paPaths) {
        sTarget := cApp.TargetDir(poSel, paPaths)
        if (sTarget = "") {
            cUi.Message(cLang.T("noTargetDir"), 0x30)
            return
        }
        aItems := []
        iSkipped := 0
        for sPath in paPaths {
            SplitPath(sPath, &sName)
            if (InStr(FileExist(sPath), "D") && cWeekFormat.IsWeekFolderName(sName))
                iSkipped += 1
            else
                aItems.Push(cDateGrouping.ReadItem(sPath))
        }
        if !aItems.Length {
            cUi.Message(cLang.T("onlyWeekFolders"))
            return
        }
        oChoice := cMoveDialog.Ask(poSel.hWnd, sTarget, aItems, iSkipped)
        if !IsObject(oChoice)
            return

        ; Plan: which folder receives each item.
        aMoves := []
        aFolders := []
        if (oChoice.sAction = "join") {
            aFolders.Push(oChoice.oJoinWeek.sFolder)
            for oItem in aItems
                aMoves.Push({sSource: oItem.sPath, sDestDir: sTarget "\" oChoice.oJoinWeek.sFolder, sNewName: ""})
        } else {
            for oGroup in oChoice.oGrouping.aWeeks {
                aFolders.Push(oGroup.oWeek.sFolder)
                for oItem in oGroup.aItems
                    aMoves.Push({sSource: oItem.sPath, sDestDir: sTarget "\" oGroup.oWeek.sFolder, sNewName: ""})
            }
        }

        ; Create the week folders that do not exist yet.
        aCreated := []
        for sFolder in aFolders {
            sDir := sTarget "\" sFolder
            if DirExist(sDir)
                continue
            if FileExist(sDir) {
                cUi.Message(cLang.T("errFileInTheWay", sDir), 0x10)
                cApp.RemoveEmptyFolders(aCreated)
                return
            }
            try
                DirCreate(sDir)
            catch Error as oErr {
                cUi.Message(cLang.T("errCreateDir", sDir, oErr.Message), 0x10)
                cApp.RemoveEmptyFolders(aCreated)
                return
            }
            aCreated.Push(sDir)
        }

        try
            cShellFileOp.MoveBatch(aMoves, poSel.hWnd)
        catch OSError as oErr
            cUi.Message(cLang.T("errFileOp", oErr.Message), 0x10)
        cApp.RemoveEmptyFolders(aCreated)

        if (poSel.sFolder = sTarget && DirExist(sTarget "\" aFolders[1])) {
            Sleep(300)
            cExplorerSelection.SelectByName(poSel.oDoc, aFolders[1])
        }
    }

    ; Returns the folder where the week folders go: the folder being viewed,
    ; or, when the view is not a disk folder (search results, libraries), the
    ; common parent of the items. "" when there is none.
    ;   poSel   - the selection.
    ;   paPaths - the selected paths.
    static TargetDir(poSel, paPaths) {
        if (poSel.sFolder != "")
            return poSel.sFolder
        sCommon := ""
        for iIndex, sPath in paPaths {
            SplitPath(sPath, , &sParent)
            if (iIndex = 1)
                sCommon := sParent
            else if (sParent != sCommon)
                return ""
        }
        return DirExist(sCommon) ? sCommon : ""
    }

    ; Removes folders created by the script that are still empty (a move that
    ; was cancelled). A folder that is not empty is kept (DirDelete fails).
    ;   paDirs - full paths.
    static RemoveEmptyFolders(paDirs) {
        for sDir in paDirs
            try DirDelete(sDir, false)
    }
}
