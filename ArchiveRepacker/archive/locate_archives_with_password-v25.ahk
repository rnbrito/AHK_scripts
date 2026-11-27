; locate_archives_with_password-v25.ahk
#Requires AutoHotkey v2.0
#SingleInstance Force

; ==============================================================================
; Column Layout Definitions & Dynamic Column Management
; ==============================================================================
global ColDefs := [
    { Key: "Status",   Title: "Status / Password",            AutoMode: "AutoHdr", MinW: 0 },
    { Key: "Path",     Title: "Archive Path",                 AutoMode: "Elastic", MinW: 120 },
    { Key: "FileMod",  Title: "File Modified",                AutoMode: "Auto",    MinW: 55 },
    { Key: "Newest",   Title: "Newest Item",                  AutoMode: "Auto",    MinW: 70 },
    { Key: "Format",   Title: "Format (* encrypted listing)", AutoMode: "Auto",    MinW: 65 },
    { Key: "TimeFmt",  Title: "TimeFmt",                      AutoMode: "Auto",    MinW: 65 },
    { Key: "Checksum", Title: "Checksum",                     AutoMode: "Auto",    MinW: 75 }
]

GetColIndex(key) {
    for idx, col in ColDefs {
        if (col.Key = key)
            return idx
    }
    return 0
}

GetColHeaders() {
    headers := []
    for col in ColDefs
        headers.Push(col.Title)
    return headers
}

GetGroupOptions() {
    options := ["(None)"]
    for col in ColDefs {
        if (col.Key != "Path")
            options.Push(col.Title)
    }
    return options
}

GetLVText(row, colKey) {
    global LV
    colIdx := GetColIndex(colKey)
    return (colIdx > 0) ? LV.GetText(row, colIdx) : ""
}

SetLVText(row, colKey, val) {
    global LV
    colIdx := GetColIndex(colKey)
    if (colIdx > 0)
        LV.Modify(row, "Col" . colIdx, val)
}

; ==============================================================================
; Initialization & Global Constants
; ==============================================================================
global SevenZipPath := Find7Zip()
global LastSelectedDir := A_ScriptDir
global IniPath := A_ScriptDir . "\locate_archives_with_password.ini"
global TempCachePath := A_Temp . "\locate_archives_cache.tmp"

; Check if persistent cache exists from previous sessions
global CacheFilePreExisted := FileExist(TempCachePath) ? true : false
global GlobalCache := CacheFilePreExisted ? LoadTempCache() : Map()
global HardlinkMap := Map()

; Dynamic UI Column Auto-Fitting & Grouping State
global ManualColResizeOccurred := false
global ActiveGroupCol := 0
global ActiveGroupMap := Map()
global NextGroupId := 1

; Asynchronous Scan Context
global IsScanning := false
global StopScanRequested := false
global ScanCtx := {
    Queue: [],
    Index: 0,
    Total: 0,
    Listed: 0,
    RootDir: "",
    Passwords: [],
    UseCache: true,
    Reanalyze: false,
    IncludeFolders: false,
    SearchUpwards: true
}

global ActivePCM2 := 0
global ActivePCM3 := 0

; Register process exit cleanup for temp cache
OnExit(CleanUpTempCache)

if !SevenZipPath {
    MsgBox("7z.exe was not found. Please locate the 7-Zip CLI executable.", "7-Zip Required", "Icon!")
    SevenZipPath := FileSelect(3, A_ProgramFiles, "Select 7z.exe executable", "Executables (*.exe)")
    if !SevenZipPath || !FileExist(SevenZipPath) {
        MsgBox("Execution aborted. 7-Zip CLI is required to proceed.", "Error", "IconHand")
        ExitApp()
    }
}

; ==============================================================================
; Graphical User Interface (GUI)
; ==============================================================================
AppGui := Gui("+Resize", "Archive Password Auditor & Integrity Inspector (ZIP / 7Z / RAR)")
AppGui.SetFont("s9", "Segoe UI")

AppGui.AddText("xm ym", "Scan Directory:")
EdtFolder := AppGui.AddEdit("xm y+3 w970 r1 ReadOnly", LastSelectedDir)
BtnSelect := AppGui.AddButton("x+10 yp-1 w100 h26", "Browse...")

AppGui.AddText("xm y+10", "Candidate Passwords (one per line):")
EdtPasswords := AppGui.AddEdit("xm y+3 w1080 r4", LoadSavedPasswords())

; Action Buttons & Dynamic Grouping Selector
BtnScan := AppGui.AddButton("xm y+10 w100 h30 Default", "Start Scan")
BtnRetest := AppGui.AddButton("x+8 yp w115 h30", "Retest Pending")
BtnApplyNewestModTime := AppGui.AddButton("x+8 yp w150 h30", "Apply Newest ModTime")
BtnCreateSha512 := AppGui.AddButton("x+8 yp w120 h30", "Create .sha512")
BtnAppendPwd := AppGui.AddButton("x+8 yp w155 h30", "Append Password to Name")

AppGui.AddText("x+15 yp+6", "Group by:")
CbxGroupBy := AppGui.AddDropDownList("x+6 yp-4 w150 Choose1", GetGroupOptions())

; Options & Cache Toggles
ChkUseCache := AppGui.AddCheckbox("xm y+12 Checked", "Use temporary cache")
ChkKeepCache := AppGui.AddCheckbox("x+15 yp" . (CacheFilePreExisted ? " Checked" : ""), "Keep cache on exit")
ChkReanalyze := AppGui.AddCheckbox("x+15 yp", "Reanalyze archives with password")
ChkIncludeFolders := AppGui.AddCheckbox("x+15 yp", "Include internal folders in ModTime")
ChkUpwardChecksum := AppGui.AddCheckbox("x+15 yp Checked", "Search checksums upwards")

; ListView with dynamic column structure
LV := AppGui.AddListView("xm y+10 w1080 h370 +Grid", GetColHeaders())

SB := AppGui.AddStatusBar()
SB.SetText(" Ready." . (CacheFilePreExisted ? " (Loaded " . GlobalCache.Count . " cached records from previous session)" : ""))

; Event Bindings
BtnSelect.OnEvent("Click", (*) => SelectFolder(EdtFolder))
BtnScan.OnEvent("Click", (*) => ToggleScan(EdtFolder.Value, ParsePasswordList(EdtPasswords.Value), LV, SB, ChkUseCache.Value, ChkReanalyze.Value, ChkIncludeFolders.Value, ChkUpwardChecksum.Value))
BtnRetest.OnEvent("Click", (*) => RetestPendingPasswords(ParsePasswordList(EdtPasswords.Value), LV, SB, ChkIncludeFolders.Value))
BtnApplyNewestModTime.OnEvent("Click", (*) => ApplyNewestModTimeToSelected(LV, SB))
BtnCreateSha512.OnEvent("Click", (*) => CreateSha512ForSelected(LV, SB))
BtnAppendPwd.OnEvent("Click", (*) => AppendPasswordToNameForSelected(LV, SB))
CbxGroupBy.OnEvent("Change", (ctrl, *) => OnGroupByChange(ctrl.Text))

ChkUseCache.OnEvent("Click", (ctrl, *) => (
    ChkKeepCache.Enabled := ctrl.Value,
    ChkReanalyze.Enabled := ctrl.Value
))

EdtPasswords.OnEvent("LoseFocus", (*) => SavePasswords(EdtPasswords.Value))
LV.OnEvent("DoubleClick", LV_DoubleClick)
LV.OnEvent("ContextMenu", LV_ContextMenu)
AppGui.OnEvent("Size", GuiSizeHandler)
AppGui.OnEvent("Close", GuiCloseHandler)

; Intercept WM_NOTIFY for manual column drags and divider double-clicks
OnMessage(0x004E, WM_NOTIFY_Handler)

AppGui.Show("w1110 h680")
AutoFitColumns(true)

; ==============================================================================
; ListView Native Win32 Grouping Engine
; ==============================================================================
OnGroupByChange(selectedText) {
    if (selectedText == "(None)") {
        ApplyGrouping(0)
        return
    }
    for idx, col in ColDefs {
        if (col.Title == selectedText) {
            ApplyGrouping(idx)
            return
        }
    }
}

ApplyGrouping(colIdx) {
    global ActiveGroupCol, ActiveGroupMap, NextGroupId, LV
    static LVM_ENABLEGROUPVIEW := 0x109D
    static LVM_REMOVEALLGROUPS := 0x10A0
    static LVM_INSERTGROUP := 0x1091
    static LVM_SETITEMW := 0x104C

    ActiveGroupCol := colIdx
    ActiveGroupMap := Map()
    NextGroupId := 1

    hLV := LV.Hwnd
    if !hLV
        return

    LV.Opt("-Redraw")

    if (colIdx <= 0) {
        SendMessage(LVM_REMOVEALLGROUPS, 0, 0, hLV)
        SendMessage(LVM_ENABLEGROUPVIEW, 0, 0, hLV)
        LV.Opt("+Redraw")
        AutoFitColumns(true)
        return
    }

    SendMessage(LVM_REMOVEALLGROUPS, 0, 0, hLV)
    SendMessage(LVM_ENABLEGROUPVIEW, 1, 0, hLV)

    itemCount := LV.GetCount()
    if (itemCount > 0) {
        loop itemCount {
            rowIdx := A_Index
            val := Trim(LV.GetText(rowIdx, colIdx))
            if (val == "")
                val := "(Blank)"

            if !ActiveGroupMap.Has(val) {
                grpId := NextGroupId++
                ActiveGroupMap[val] := grpId

                LVGROUP := Buffer(A_PtrSize == 8 ? 152 : 96, 0)
                NumPut("UInt", LVGROUP.Size, LVGROUP, 0)
                NumPut("UInt", 0x15, LVGROUP, 4)
                NumPut("Ptr", StrPtr(val), LVGROUP, 8)
                NumPut("Int", grpId, LVGROUP, A_PtrSize == 8 ? 36 : 24)
                NumPut("UInt", 0x8, LVGROUP, A_PtrSize == 8 ? 40 : 28)
                NumPut("UInt", 0x8, LVGROUP, A_PtrSize == 8 ? 44 : 32)

                SendMessage(LVM_INSERTGROUP, -1, LVGROUP.Ptr, hLV)
            } else {
                grpId := ActiveGroupMap[val]
            }

            LVITEM := Buffer(A_PtrSize == 8 ? 88 : 60, 0)
            NumPut("UInt", 0x0100, LVITEM, 0)
            NumPut("Int", rowIdx - 1, LVITEM, 4)
            NumPut("Int", 0, LVITEM, 8)
            NumPut("Int", grpId, LVITEM, A_PtrSize == 8 ? 52 : 40)

            SendMessage(LVM_SETITEMW, 0, LVITEM.Ptr, hLV)
        }
    }

    LV.Opt("+Redraw")
    AutoFitColumns(true)
}

; ==============================================================================
; Column Layout & Responsive Dimensioning Handlers
; ==============================================================================
AutoFitColumns(force := false) {
    global ManualColResizeOccurred, LV, ColDefs
    if (!force && ManualColResizeOccurred)
        return

    static LVM_GETCOLUMNWIDTH := 0x101D
    static LVM_SETCOLUMNWIDTH := 0x101E

    hLV := LV.Hwnd
    if !hLV
        return

    LV.Opt("-Redraw")

    ; 1. Size secondary non-elastic columns according to their AutoMode definition
    for idx, col in ColDefs {
        if (col.AutoMode == "Elastic")
            continue

        if (col.AutoMode == "AutoHdr") {
            LV.ModifyCol(idx, "AutoHdr")
        } else if (col.AutoMode == "Auto") {
            LV.ModifyCol(idx, "Auto")
            curW := SendMessage(LVM_GETCOLUMNWIDTH, idx - 1, 0, LV)
            if (curW < col.MinW)
                SendMessage(LVM_SETCOLUMNWIDTH, idx - 1, col.MinW, LV)
        }
    }

    ; 2. Assign entire remaining width dynamically to the Elastic column (Path)
    pathIdx := GetColIndex("Path")
    rc := Buffer(16, 0)
    DllCall("GetClientRect", "Ptr", hLV, "Ptr", rc)
    clientWidth := NumGet(rc, 8, "Int")

    if (pathIdx > 0 && clientWidth > 0) {
        otherColsWidth := 0
        for idx, col in ColDefs {
            if (idx != pathIdx)
                otherColsWidth += SendMessage(LVM_GETCOLUMNWIDTH, idx - 1, 0, LV)
        }

        pathColWidth := clientWidth - otherColsWidth - 4
        if (pathColWidth < 120)
            pathColWidth := 120

        SendMessage(LVM_SETCOLUMNWIDTH, pathIdx - 1, pathColWidth, LV)
    }

    LV.Opt("+Redraw")
}

AutoFitPathColumn(force := false) {
    global ManualColResizeOccurred, LV, ColDefs
    if (!force && ManualColResizeOccurred)
        return

    static LVM_GETCOLUMNWIDTH := 0x101D
    static LVM_SETCOLUMNWIDTH := 0x101E

    hLV := LV.Hwnd
    if !hLV
        return

    rc := Buffer(16, 0)
    DllCall("GetClientRect", "Ptr", hLV, "Ptr", rc)
    clientWidth := NumGet(rc, 8, "Int")
    if (clientWidth <= 0)
        return

    pathIdx := GetColIndex("Path")
    if (pathIdx <= 0)
        return

    otherColsWidth := 0
    for idx, col in ColDefs {
        if (idx != pathIdx)
            otherColsWidth += SendMessage(LVM_GETCOLUMNWIDTH, idx - 1, 0, LV)
    }

    pathColWidth := clientWidth - otherColsWidth - 4
    if (pathColWidth < 120)
        pathColWidth := 120

    SendMessage(LVM_SETCOLUMNWIDTH, pathIdx - 1, pathColWidth, LV)
}

WM_NOTIFY_Handler(wParam, lParam, msg, hwnd) {
    global ManualColResizeOccurred, LV
    static HDN_ENDTRACKW := -327
    static HDN_ENDTRACKA := -307
    static HDN_DIVIDERDBLCLICKW := -325
    static HDN_DIVIDERDBLCLICKA := -305

    code := NumGet(lParam, A_PtrSize * 2, "Int")

    if (code == HDN_ENDTRACKW || code == HDN_ENDTRACKA) {
        ManualColResizeOccurred := true
    } else if (code == HDN_DIVIDERDBLCLICKW || code == HDN_DIVIDERDBLCLICKA) {
        ManualColResizeOccurred := false
        SetTimer(() => AutoFitColumns(true), -20)
    }
}

GuiSizeHandler(guiObj, minMax, width, height) {
    if (minMax = -1)
        return
    EdtFolder.Move(, , width - 140)
    BtnSelect.Move(width - 120)
    EdtPasswords.Move(, , width - 30)
    LV.Move(, , width - 30, height - 300)

    AutoFitPathColumn()
}

; ==============================================================================
; Password Detection & Synchronization Routine
; ==============================================================================
AppendDetectedPassword(newPwd) {
    global EdtPasswords, ScanCtx
    if (newPwd == "")
        return

    isKnown := false
    for existing in ScanCtx.Passwords {
        if (existing == newPwd) {
            isKnown := true
            break
        }
    }

    if !isKnown {
        ScanCtx.Passwords.Push(newPwd)
        currentText := EdtPasswords.Value
        if (currentText != "" && !RegExMatch(currentText, "`n$"))
            EdtPasswords.Value .= "`n" . newPwd
        else
            EdtPasswords.Value .= newPwd
        SavePasswords(EdtPasswords.Value)
    }
}

ExtractPasswordFromFileName(fileNameWithoutExt) {
    cleanName := RegExReplace(fileNameWithoutExt, "i)\.(zip|7z|rar)$", "")

    if RegExMatch(cleanName, "i)[\(\[\{][-_.\s]*(?:pass(?:word)?|pwd|senha)\s*[:=_-]?(?:is|e)?\s*[:=_-]?\s*([^\)\]\}]+)[\)\]\}]", &m)
        return CleanExtractedPassword(m[1])

    if RegExMatch(cleanName, "i)(?<!sem)[-_.\s\(\[]+(?:pass(?:word)?|pwd|senha)[-_.\s]*(?:[:=]|(?:[-_.\s]+(?:is|e)[-_.\s:=]*))[-_.\s]*([^\s\)\]]+)", &m)
        return CleanExtractedPassword(m[1])

    if RegExMatch(cleanName, "i)(?<!sem)[-_.\s]*(?:pass(?:word)?|pwd|senha)\s*[:=]\s*([^\s\)\]]+)$", &m)
        return CleanExtractedPassword(m[1])

    if RegExMatch(cleanName, "i)(?<!sem)[-_](?:pass(?:word)?|pwd|senha)[-_](.+)$", &m)
        return CleanExtractedPassword(m[1])

    return ""
}

CleanExtractedPassword(pwd) {
    cleaned := Trim(pwd)
    cleaned := RegExReplace(cleaned, "[\)\]\}]+$", "")
    cleaned := RegExReplace(cleaned, "i)\.(zip|7z|rar)$", "")
    return Trim(cleaned)
}

; ==============================================================================
; Temporary Cache & Hardlink Helpers
; ==============================================================================
LoadTempCache() {
    global TempCachePath
    cacheMap := Map()
    if !FileExist(TempCachePath)
        return cacheMap

    try {
        content := FileRead(TempCachePath, "UTF-8")
        loop parse content, "`n", "`r" {
            line := Trim(A_LoopField)
            if (line == "")
                continue
            parts := StrSplit(line, "`t")
            if (parts.Length < 15)
                continue

            item := {
                Path: parts[1],
                ModTime: parts[2],
                Size: parts[3],
                FileId: parts[4],
                NumLinks: Integer(parts[5]),
                IsEncrypted: (parts[6] == "1"),
                EncryptedHeader: (parts[7] == "1"),
                FirstEncryptedFile: parts[8],
                LatestItemModTime: parts[9],
                TimeStorage: parts[10],
                RealType: parts[11],
                ExtensionMismatch: (parts[12] == "1"),
                IsInvalid: (parts[13] == "1"),
                KnownPassword: parts[14],
                ChecksumStatus: parts[15]
            }
            cacheMap[parts[1]] := item
        }
    }
    return cacheMap
}

SaveTempCache(cacheMap) {
    global TempCachePath
    try {
        f := FileOpen(TempCachePath, "w", "UTF-8")
        if !f
            return
        for path, item in cacheMap {
            firstEnc := StrReplace(StrReplace(item.FirstEncryptedFile, "`t", " "), "`n", " ")
            line := item.Path . "`t"
                 . item.ModTime . "`t"
                 . item.Size . "`t"
                 . item.FileId . "`t"
                 . item.NumLinks . "`t"
                 . (item.IsEncrypted ? 1 : 0) . "`t"
                 . (item.EncryptedHeader ? 1 : 0) . "`t"
                 . firstEnc . "`t"
                 . item.LatestItemModTime . "`t"
                 . item.TimeStorage . "`t"
                 . item.RealType . "`t"
                 . (item.ExtensionMismatch ? 1 : 0) . "`t"
                 . (item.IsInvalid ? 1 : 0) . "`t"
                 . item.KnownPassword . "`t"
                 . item.ChecksumStatus . "`n"
            f.Write(line)
        }
        f.Close()
    }
}

CleanUpTempCache(ExitReason := "", ExitCode := 0) {
    global TempCachePath, ChkKeepCache, ChkUseCache, GlobalCache
    try {
        if (IsSet(ChkKeepCache) && !ChkKeepCache.Value) {
            if FileExist(TempCachePath)
                FileDelete(TempCachePath)
        } else if (IsSet(ChkUseCache) && ChkUseCache.Value) {
            SaveTempCache(GlobalCache)
        }
    }
}

GetFileIdentity(filePath) {
    static INVALID_HANDLE_VALUE := -1
    hFile := DllCall("CreateFileW", "WStr", filePath, "UInt", 0x80, "UInt", 7, "Ptr", 0, "UInt", 3, "UInt", 0x02000000, "Ptr", 0, "Ptr")
    if (hFile == INVALID_HANDLE_VALUE || !hFile)
        return { FileId: "", NumLinks: 1 }

    bhfi := Buffer(52, 0)
    success := DllCall("GetFileInformationByHandle", "Ptr", hFile, "Ptr", bhfi)
    DllCall("CloseHandle", "Ptr", hFile)

    if !success
        return { FileId: "", NumLinks: 1 }

    volSerial := NumGet(bhfi, 28, "UInt")
    numLinks := NumGet(bhfi, 40, "UInt")
    fileIdxHigh := NumGet(bhfi, 44, "UInt")
    fileIdxLow := NumGet(bhfi, 48, "UInt")
    fileId := Format("{:08X}:{:08X}:{:08X}", volSerial, fileIdxHigh, fileIdxLow)

    return { FileId: fileId, NumLinks: numLinks }
}

CheckExtensionMismatch(originalExt, realType) {
    if (realType == "")
        return false
    ext := StrLower(originalExt)
    real := StrLower(realType)
    isCompatible := (ext == real)
        || (ext = "rar" && (real = "rar" || real = "rar5"))
        || (ext = "zip" && (real = "zip" || real = "zipx"))
        || (ext = "7z" && real = "7z")
    return !isCompatible
}

; ==============================================================================
; INI Configuration & Password Persistence Handlers
; ==============================================================================
LoadSavedPasswords() {
    defaultPwds := ["123", "taiwebs.com", "nirsoft123!", "nirsoft9876$"]
    rawSection := ""
    try rawSection := IniRead(IniPath, "Passwords", , "")

    if (Trim(rawSection) == "") {
        WritePasswordsToIni(defaultPwds)
        return JoinStrings(defaultPwds, "`n")
    }

    rawKeys := []
    rawValues := []
    loop parse rawSection, "`n", "`r" {
        line := Trim(A_LoopField)
        if (line == "" || SubStr(line, 1, 1) == ";")
            continue
        eqPos := InStr(line, "=")
        if (eqPos > 1) {
            rawKeys.Push(Trim(SubStr(line, 1, eqPos - 1)))
            rawValues.Push(SubStr(line, eqPos + 1))
        }
    }

    if (rawValues.Length == 0) {
        WritePasswordsToIni(defaultPwds)
        return JoinStrings(defaultPwds, "`n")
    }

    seen := Map()
    cleanPwds := []
    for pwd in rawValues {
        if !seen.Has(pwd) {
            seen[pwd] := true
            cleanPwds.Push(pwd)
        }
    }

    width := Max(2, StrLen(cleanPwds.Length))
    needsRewrite := (cleanPwds.Length != rawValues.Length)

    if !needsRewrite {
        for idx, key in rawKeys {
            expectedKey := Format("{:0" . width . "}", idx)
            if (key != expectedKey) {
                needsRewrite := true
                break
            }
        }
    }

    if needsRewrite
        WritePasswordsToIni(cleanPwds)

    return JoinStrings(cleanPwds, "`n")
}

SavePasswords(rawText) {
    seen := Map()
    newPwds := []
    loop parse rawText, "`n", "`r" {
        pwd := Trim(A_LoopField)
        if (pwd != "" && !seen.Has(pwd)) {
            seen[pwd] := true
            newPwds.Push(pwd)
        }
    }

    currentPwds := ReadCurrentIniPasswords()

    if (newPwds.Length == currentPwds.Length) {
        isIdentical := true
        for idx, pwd in newPwds {
            if (pwd != currentPwds[idx]) {
                isIdentical := false
                break
            }
        }
        if isIdentical
            return
    }

    WritePasswordsToIni(newPwds)
}

ReadCurrentIniPasswords() {
    pwds := []
    rawSection := ""
    try rawSection := IniRead(IniPath, "Passwords", , "")
    loop parse rawSection, "`n", "`r" {
        line := Trim(A_LoopField)
        if (line == "" || SubStr(line, 1, 1) == ";")
            continue
        eqPos := InStr(line, "=")
        if (eqPos > 1)
            pwds.Push(SubStr(line, eqPos + 1))
    }
    return pwds
}

WritePasswordsToIni(pwds) {
    try IniDelete(IniPath, "Passwords")
    if (pwds.Length == 0)
        return

    width := Max(2, StrLen(pwds.Length))
    sectionContent := ""
    for idx, pwd in pwds {
        key := Format("{:0" . width . "}", idx)
        sectionContent .= key . "=" . pwd . "`n"
    }
    try IniWrite(RTrim(sectionContent, "`n"), IniPath, "Passwords")
}

JoinStrings(arr, delimiter) {
    output := ""
    for idx, str in arr
        output .= (idx == 1 ? "" : delimiter) . str
    return output
}

; ==============================================================================
; UI Event Handlers
; ==============================================================================
SelectFolder(CtrlEdit) {
    global LastSelectedDir
    picked := DirSelect("*" . A_Desktop . " " . LastSelectedDir, 1, "Select folder to scan")
    if picked {
        LastSelectedDir := picked
        CtrlEdit.Value := picked
    }
}

ParsePasswordList(rawText) {
    passwords := []
    seen := Map()
    for line in StrSplit(rawText, "`n", "`r") {
        cleanLine := Trim(line)
        if (cleanLine != "" && !seen.Has(cleanLine)) {
            seen[cleanLine] := true
            passwords.Push(cleanLine)
        }
    }
    return passwords
}

GuiCloseHandler(guiObj) {
    global IsScanning, StopScanRequested, GlobalCache, ChkUseCache, ChkKeepCache
    if IsScanning {
        StopScanRequested := true
        SetTimer(ScanStep, 0)
        FinishScan(true)
    }
    SavePasswords(EdtPasswords.Value)
    if (ChkUseCache.Value && ChkKeepCache.Value)
        SaveTempCache(GlobalCache)
    ExitApp()
}

LV_DoubleClick(ctrl, row) {
    if (row <= 0)
        return
    filePath := GetLVText(row, "Path")
    if (filePath != "" && FileExist(filePath)) {
        Run('explorer.exe /select,"' . filePath . '"')
    }
}

LV_ContextMenu(ctrl, item, isRightClick, x, y) {
    if (item <= 0)
        return

    filePath := GetLVText(item, "Path")
    if (filePath == "" || !FileExist(filePath))
        return

    if isRightClick {
        CoordMode("Mouse", "Screen")
        MouseGetPos(&screenX, &screenY)
    } else {
        pt := Buffer(8, 0)
        NumPut("Int", x, pt, 0)
        NumPut("Int", y, pt, 4)
        DllCall("ClientToScreen", "Ptr", ctrl.Gui.Hwnd, "Ptr", pt)
        screenX := NumGet(pt, 0, "Int")
        screenY := NumGet(pt, 4, "Int")
    }

    ShowShellContextMenu(ctrl.Gui.Hwnd, filePath, screenX, screenY)
}

; ==============================================================================
; Batch Operations: Timestamps, Checksums & File Renaming
; ==============================================================================
ApplyNewestModTimeToSelected(lvControl, statusBar) {
    global GlobalCache, TempCachePath
    selectedRow := 0
    selectedRows := []
    while (selectedRow := lvControl.GetNext(selectedRow))
        selectedRows.Push(selectedRow)

    if (selectedRows.Length == 0)
        return

    updatedCount := 0
    skippedCount := 0

    for row in selectedRows {
        filePath := GetLVText(row, "Path")
        latestModTime := GetLVText(row, "Newest")

        if !RegExMatch(latestModTime, "^\d{4}-\d{2}-\d{2}\s\d{2}:\d{2}:\d{2}$") {
            skippedCount++
            continue
        }

        if !FileExist(filePath) {
            skippedCount++
            continue
        }

        cleanTimestamp := RegExReplace(latestModTime, "\D")

        try {
            FileSetTime(cleanTimestamp, filePath, "M")
            newRawMod := FileGetTime(filePath)
            newFileMod := FormatTime(newRawMod, "yyyy-MM-dd HH:mm:ss")
            SetLVText(row, "FileMod", newFileMod)

            if GlobalCache.Has(filePath)
                GlobalCache[filePath].ModTime := newRawMod

            ident := GetFileIdentity(filePath)
            if (ident.FileId != "") {
                for cPath, cItem in GlobalCache {
                    if (cItem.FileId == ident.FileId)
                        cItem.ModTime := newRawMod
                }
            }

            updatedCount++
        } catch {
            skippedCount++
        }
    }

    if (updatedCount > 0) {
        if FileExist(TempCachePath)
            SaveTempCache(GlobalCache)
        AutoFitColumns(true)
    }

    statusBar.SetText(" Timestamp update: " . updatedCount . " archive(s) modified, " . skippedCount . " skipped.")
}

CreateSha512ForSelected(lvControl, statusBar) {
    global GlobalCache, TempCachePath, ScanCtx
    selectedRow := 0
    selectedRows := []
    while (selectedRow := lvControl.GetNext(selectedRow))
        selectedRows.Push(selectedRow)

    if (selectedRows.Length == 0)
        return

    successCount := 0
    skippedCount := 0

    for row in selectedRows {
        filePath := GetLVText(row, "Path")
        if (filePath == "" || !FileExist(filePath)) {
            skippedCount++
            continue
        }

        SplitPath(filePath, &fileName, &fileDir)
        sha512Path := filePath . ".sha512"

        statusBar.SetText(" Computing SHA-512: " . fileName)
        Sleep(-1)

        hash := ComputeFileHash(filePath, "SHA512")
        if (hash == "") {
            skippedCount++
            continue
        }

        try {
            f := FileOpen(sha512Path, "w", "UTF-8")
            if !f {
                skippedCount++
                continue
            }
            f.Write(hash . " *" . fileName . "`n")
            f.Close()

            ; Apply archive's modtime directly to the new checksum file
            archiveMod := FileGetTime(filePath)
            FileSetTime(archiveMod, sha512Path, "M")

            ; Refresh checksum column in ListView and cache
            newChkStatus := ValidateArchiveChecksum(filePath, ScanCtx.RootDir, ScanCtx.SearchUpwards)
            SetLVText(row, "Checksum", newChkStatus)

            if GlobalCache.Has(filePath)
                GlobalCache[filePath].ChecksumStatus := newChkStatus

            successCount++
        } catch {
            skippedCount++
        }
    }

    if (successCount > 0) {
        if FileExist(TempCachePath)
            SaveTempCache(GlobalCache)
        AutoFitColumns(true)
    }

    statusBar.SetText(" SHA-512 Checksum: " . successCount . " created, " . skippedCount . " skipped.")
}

AppendPasswordToNameForSelected(lvControl, statusBar) {
    global GlobalCache, TempCachePath, ScanCtx
    selectedRow := 0
    selectedRows := []
    while (selectedRow := lvControl.GetNext(selectedRow))
        selectedRows.Push(selectedRow)

    if (selectedRows.Length == 0)
        return

    renamedCount := 0
    skippedCount := 0

    for row in selectedRows {
        filePath := GetLVText(row, "Path")
        pwd := GetLVText(row, "Status")

        ; Require existing file and genuine unlocked password
        if (filePath == "" || !FileExist(filePath) || pwd == ""
            || InStr(pwd, "Pending Password") || InStr(pwd, "Hint:")
            || InStr(pwd, "Invalid") || InStr(pwd, "Unprotected")) {
            skippedCount++
            continue
        }

        SplitPath(filePath, &fileName, &fileDir, &fileExt, &nameNoExt)
        safePwd := RegExReplace(pwd, '[\\/:*?"<>|]', "_")
        targetSuffix := "_pass_" . safePwd

        ; Ignore if already formatted with this password
        if (SubStr(nameNoExt, -StrLen(targetSuffix)) = targetSuffix) {
            skippedCount++
            continue
        }

        newFileName := nameNoExt . targetSuffix . "." . fileExt
        newFilePath := fileDir . "\" . newFileName

        if FileExist(newFilePath) {
            skippedCount++
            continue
        }

        try {
            FileMove(filePath, newFilePath, 0)

            ; Update Path in ListView
            SetLVText(row, "Path", newFilePath)

            ; If a companion .sha512 exists, rename it and update file reference inside
            oldSha512 := filePath . ".sha512"
            newSha512 := newFilePath . ".sha512"
            if (FileExist(oldSha512) && !FileExist(newSha512)) {
                try {
                    content := FileRead(oldSha512, "UTF-8")
                    content := StrReplace(content, fileName, newFileName)
                    f := FileOpen(newSha512, "w", "UTF-8")
                    if f {
                        f.Write(content)
                        f.Close()
                        FileSetTime(FileGetTime(newFilePath), newSha512, "M")
                        FileDelete(oldSha512)
                    }
                }
            }

            ; Re-verify checksum column with the renamed path
            newChkStatus := ValidateArchiveChecksum(newFilePath, ScanCtx.RootDir, ScanCtx.SearchUpwards)
            SetLVText(row, "Checksum", newChkStatus)

            ; Synchronize memory cache key
            if GlobalCache.Has(filePath) {
                cachedItem := GlobalCache[filePath]
                cachedItem.Path := newFilePath
                cachedItem.ChecksumStatus := newChkStatus
                GlobalCache.Delete(filePath)
                GlobalCache[newFilePath] := cachedItem
            }

            renamedCount++
        } catch {
            skippedCount++
        }
    }

    if (renamedCount > 0) {
        if FileExist(TempCachePath)
            SaveTempCache(GlobalCache)
        AutoFitColumns(true)
    }

    statusBar.SetText(" Renamed with password: " . renamedCount . " archive(s) renamed, " . skippedCount . " skipped.")
}

; ==============================================================================
; Asynchronous Scanning Dispatcher & Engine
; ==============================================================================
ToggleScan(targetFolder, passwordList, lvControl, statusBar, useCache, reanalyzeEncrypted, includeFolders, searchUpwardChecksum) {
    global IsScanning, StopScanRequested

    if IsScanning {
        StopScanRequested := true
        statusBar.SetText(" Stopping scan...")
        SetTimer(ScanStep, 0)
        FinishScan(true)
        return
    }

    StartScanAsync(targetFolder, passwordList, lvControl, statusBar, useCache, reanalyzeEncrypted, includeFolders, searchUpwardChecksum)
}

StartScanAsync(targetFolder, passwordList, lvControl, statusBar, useCache, reanalyzeEncrypted, includeFolders, searchUpwardChecksum) {
    global GlobalCache, HardlinkMap, IsScanning, StopScanRequested, ScanCtx, CbxGroupBy
    global BtnScan, BtnRetest, BtnApplyNewestModTime, BtnCreateSha512, BtnAppendPwd, BtnSelect

    if !DirExist(targetFolder) {
        MsgBox("The selected folder does not exist.", "Warning", "Icon!")
        return
    }

    SendMessage(0x10A0, 0, 0, lvControl.Hwnd) ; LVM_REMOVEALLGROUPS
    SendMessage(0x109D, 0, 0, lvControl.Hwnd) ; LVM_ENABLEGROUPVIEW = 0

    lvControl.Delete()
    statusBar.SetText(" Indexing archives...")

    archiveList := []
    loop files targetFolder . "\*.*", "R" {
        if (A_LoopFileExt ~= "i)^(zip|7z|rar)$")
            archiveList.Push(A_LoopFileFullPath)
    }

    if (archiveList.Length == 0) {
        statusBar.SetText(" No archives found in target directory.")
        return
    }

    if useCache {
        GlobalCache := LoadTempCache()
        deletedKeys := []
        for cachedPath, item in GlobalCache {
            if !FileExist(cachedPath)
                deletedKeys.Push(cachedPath)
        }
        for delKey in deletedKeys
            GlobalCache.Delete(delKey)
    } else {
        GlobalCache := Map()
    }

    HardlinkMap := Map()

    ScanCtx.Queue := archiveList
    ScanCtx.Index := 1
    ScanCtx.Total := archiveList.Length
    ScanCtx.Listed := 0
    ScanCtx.RootDir := targetFolder
    ScanCtx.Passwords := passwordList
    ScanCtx.UseCache := useCache
    ScanCtx.Reanalyze := reanalyzeEncrypted
    ScanCtx.IncludeFolders := includeFolders
    ScanCtx.SearchUpwards := searchUpwardChecksum

    IsScanning := true
    StopScanRequested := false

    BtnScan.Text := "Stop Scan"
    BtnRetest.Enabled := false
    BtnApplyNewestModTime.Enabled := false
    BtnCreateSha512.Enabled := false
    BtnAppendPwd.Enabled := false
    BtnSelect.Enabled := false
    CbxGroupBy.Enabled := false

    SetTimer(ScanStep, -1)
}

ScanStep() {
    global IsScanning, StopScanRequested, ScanCtx, GlobalCache, HardlinkMap, ColDefs

    if (!IsScanning || StopScanRequested)
        return

    if (ScanCtx.Index > ScanCtx.Total) {
        FinishScan(false)
        return
    }

    filePath := ScanCtx.Queue[ScanCtx.Index]
    SplitPath(filePath, &fileName, , &fileExt, &nameNoExt)
    SB.SetText(" Analyzing (" . ScanCtx.Index . "/" . ScanCtx.Total . "): " . fileName)

    filenamePwd := ExtractPasswordFromFileName(nameNoExt)
    if (filenamePwd != "")
        AppendDetectedPassword(filenamePwd)

    rawModTime := FileGetTime(filePath)
    rawSize := FileGetSize(filePath)
    fileModFormatted := FormatTime(rawModTime, "yyyy-MM-dd HH:mm:ss")
    ident := GetFileIdentity(filePath)

    item := ""
    cachedEntry := ""
    isModified := false

    if (ScanCtx.UseCache && GlobalCache.Has(filePath)) {
        candidate := GlobalCache[filePath]
        if (candidate.ModTime == rawModTime && candidate.Size == rawSize && (ident.FileId == "" || candidate.FileId == ident.FileId)) {
            cachedEntry := candidate
        } else {
            isModified := true
            GlobalCache.Delete(filePath)
            if (ident.FileId != "" && HardlinkMap.Has(ident.FileId))
                HardlinkMap.Delete(ident.FileId)

            if (ident.FileId != "") {
                staleKeys := []
                for otherPath, otherItem in GlobalCache {
                    if (otherItem.FileId == ident.FileId)
                        staleKeys.Push(otherPath)
                }
                for sk in staleKeys
                    GlobalCache.Delete(sk)
            }
        }
    }

    if (cachedEntry != "" && !isModified) {
        if (!cachedEntry.IsEncrypted && !cachedEntry.IsInvalid && !cachedEntry.ExtensionMismatch) {
            ScanCtx.Index++
            SetTimer(ScanStep, -1)
            return
        }

        if !ScanCtx.Reanalyze
            item := cachedEntry
    }

    if !item {
        if (ident.FileId != "" && HardlinkMap.Has(ident.FileId)) {
            master := HardlinkMap[ident.FileId]
            if (!master.IsEncrypted && !master.IsInvalid && !master.ExtensionMismatch) {
                cleanItem := {
                    Path: filePath,
                    ModTime: rawModTime,
                    Size: rawSize,
                    FileId: ident.FileId,
                    NumLinks: ident.NumLinks,
                    IsEncrypted: false,
                    EncryptedHeader: false,
                    FirstEncryptedFile: "",
                    LatestItemModTime: master.LatestItemModTime,
                    TimeStorage: master.TimeStorage,
                    RealType: master.RealType,
                    ExtensionMismatch: false,
                    IsInvalid: false,
                    KnownPassword: "",
                    ChecksumStatus: ""
                }
                if ScanCtx.UseCache
                    GlobalCache[filePath] := cleanItem

                ScanCtx.Index++
                SetTimer(ScanStep, -1)
                return
            }

            item := {
                Path: filePath,
                ModTime: rawModTime,
                Size: rawSize,
                FileId: ident.FileId,
                NumLinks: ident.NumLinks,
                IsEncrypted: master.IsEncrypted,
                EncryptedHeader: master.EncryptedHeader,
                FirstEncryptedFile: master.FirstEncryptedFile,
                LatestItemModTime: master.LatestItemModTime,
                TimeStorage: master.TimeStorage,
                RealType: master.RealType,
                ExtensionMismatch: CheckExtensionMismatch(fileExt, master.RealType),
                IsInvalid: master.IsInvalid,
                KnownPassword: master.KnownPassword,
                ChecksumStatus: ValidateArchiveChecksum(filePath, ScanCtx.RootDir, ScanCtx.SearchUpwards)
            }
            if ScanCtx.UseCache
                GlobalCache[filePath] := item
        } else {
            info := InspectArchive(filePath, fileExt, , ScanCtx.IncludeFolders)

            if !(info.IsEncrypted || info.IsInvalid || info.ExtensionMismatch) {
                cleanItem := {
                    Path: filePath,
                    ModTime: rawModTime,
                    Size: rawSize,
                    FileId: ident.FileId,
                    NumLinks: ident.NumLinks,
                    IsEncrypted: false,
                    EncryptedHeader: false,
                    FirstEncryptedFile: "",
                    LatestItemModTime: info.LatestItemModTime,
                    TimeStorage: info.TimeStorage,
                    RealType: info.RealType,
                    ExtensionMismatch: false,
                    IsInvalid: false,
                    KnownPassword: "",
                    ChecksumStatus: ""
                }
                if (ident.FileId != "")
                    HardlinkMap[ident.FileId] := cleanItem
                if ScanCtx.UseCache
                    GlobalCache[filePath] := cleanItem

                ScanCtx.Index++
                SetTimer(ScanStep, -1)
                return
            }

            item := {
                Path: filePath,
                ModTime: rawModTime,
                Size: rawSize,
                FileId: ident.FileId,
                NumLinks: ident.NumLinks,
                IsEncrypted: info.IsEncrypted,
                EncryptedHeader: info.EncryptedHeader,
                FirstEncryptedFile: info.FirstEncryptedFile,
                LatestItemModTime: info.LatestItemModTime,
                TimeStorage: info.TimeStorage,
                RealType: info.RealType,
                ExtensionMismatch: info.ExtensionMismatch,
                IsInvalid: info.IsInvalid,
                KnownPassword: "",
                ChecksumStatus: ValidateArchiveChecksum(filePath, ScanCtx.RootDir, ScanCtx.SearchUpwards)
            }

            if (ident.FileId != "")
                HardlinkMap[ident.FileId] := item
            if ScanCtx.UseCache
                GlobalCache[filePath] := item
        }
    }

    passwordStatus := ""

    if item.IsInvalid {
        passwordStatus := "Invalid / Corrupted"
    } else if item.IsEncrypted {
        if (item.KnownPassword != "" && !ScanCtx.Reanalyze) {
            passwordStatus := item.KnownPassword
        } else {
            passwordStatus := (filenamePwd != "") ? ("Hint: " . filenamePwd) : "Pending Password"

            candidatePool := []
            if (filenamePwd != "")
                candidatePool.Push(filenamePwd)
            for pwd in ScanCtx.Passwords {
                if (pwd != filenamePwd)
                    candidatePool.Push(pwd)
            }

            for pwd in candidatePool {
                if TestArchivePassword(filePath, pwd, item.EncryptedHeader, item.FirstEncryptedFile) {
                    passwordStatus := pwd
                    item.KnownPassword := pwd
                    if (item.EncryptedHeader && InStr(item.LatestItemModTime, "Encrypted")) {
                        updatedInfo := InspectArchive(filePath, fileExt, pwd, ScanCtx.IncludeFolders)
                        item.LatestItemModTime := updatedInfo.LatestItemModTime
                        item.TimeStorage := updatedInfo.TimeStorage
                        if (updatedInfo.RealType != "")
                            item.RealType := updatedInfo.RealType
                    }
                    if (item.FileId != "" && HardlinkMap.Has(item.FileId)) {
                        HardlinkMap[item.FileId].KnownPassword := pwd
                        HardlinkMap[item.FileId].RealType := item.RealType
                    }
                    break
                }
            }
        }
    } else {
        passwordStatus := "Unprotected"
    }

    effectiveType := (item.RealType != "") ? item.RealType : fileExt
    baseFormat := item.IsInvalid ? "Unrecognized" : (item.ExtensionMismatch ? "Mismatch (Real: " . StrUpper(effectiveType) . ")" : StrUpper(effectiveType))
    formatDiag := item.EncryptedHeader ? (baseFormat . "*") : baseFormat

    displayNewest := InStr(item.LatestItemModTime, "Encrypted") ? "(Encrypted)" : item.LatestItemModTime
    displayTimeFmt := InStr(item.TimeStorage, "Encrypted") ? "(Encrypted)" : item.TimeStorage

    ; Construct row values dynamically based on ColDefs order
    rowVals := Map(
        "Status", passwordStatus,
        "Path", filePath,
        "FileMod", fileModFormatted,
        "Newest", displayNewest,
        "Format", formatDiag,
        "TimeFmt", displayTimeFmt,
        "Checksum", item.ChecksumStatus
    )

    rowArgs := []
    for col in ColDefs
        rowArgs.Push(rowVals[col.Key])

    LV.Add(, rowArgs*)
    ScanCtx.Listed++

    if (ScanCtx.Listed == 1 || Mod(ScanCtx.Listed, 10) == 0)
        AutoFitColumns(true)
    else
        AutoFitPathColumn()

    ScanCtx.Index++
    SetTimer(ScanStep, -1)
}

FinishScan(wasStopped) {
    global IsScanning, StopScanRequested, ScanCtx, GlobalCache, CbxGroupBy
    global BtnScan, BtnRetest, BtnApplyNewestModTime, BtnCreateSha512, BtnAppendPwd, BtnSelect

    SetTimer(ScanStep, 0)

    if ScanCtx.UseCache
        SaveTempCache(GlobalCache)

    IsScanning := false
    StopScanRequested := false

    BtnScan.Text := "Start Scan"
    BtnRetest.Enabled := true
    BtnApplyNewestModTime.Enabled := true
    BtnCreateSha512.Enabled := true
    BtnAppendPwd.Enabled := true
    BtnSelect.Enabled := true
    CbxGroupBy.Enabled := true

    if (CbxGroupBy.Text != "(None)")
        OnGroupByChange(CbxGroupBy.Text)
    else
        AutoFitColumns(true)

    if wasStopped
        SB.SetText(" Scan stopped by user. " . ScanCtx.Listed . " item(s) listed so far.")
    else
        SB.SetText(" Scan complete. " . ScanCtx.Listed . " item(s) listed out of " . ScanCtx.Total . " total archives.")
}

; ==============================================================================
; Password Retesting Workflow
; ==============================================================================
RetestPendingPasswords(passwordList, lvControl, statusBar, includeFolders) {
    global GlobalCache, HardlinkMap, CbxGroupBy
    count := lvControl.GetCount()
    if (count == 0)
        return

    resolvedCount := 0
    loop count {
        row := A_Index
        currentStatus := GetLVText(row, "Status")

        if (InStr(currentStatus, "Pending Password") || InStr(currentStatus, "Hint:")) {
            filePath := GetLVText(row, "Path")
            SplitPath(filePath, , , &fileExt, &nameNoExt)
            statusBar.SetText(" Retesting: " . filePath)
            Sleep(-1)

            filenamePwd := ExtractPasswordFromFileName(nameNoExt)
            if (filenamePwd != "")
                AppendDetectedPassword(filenamePwd)

            if (GlobalCache.Has(filePath) && GlobalCache[filePath].FileId != "") {
                fileId := GlobalCache[filePath].FileId
                if (HardlinkMap.Has(fileId) && HardlinkMap[fileId].KnownPassword != "") {
                    SetLVText(row, "Status", HardlinkMap[fileId].KnownPassword)
                    GlobalCache[filePath].KnownPassword := HardlinkMap[fileId].KnownPassword
                    resolvedCount++
                    continue
                }
            }

            isHeaderEnc := false
            firstEncFile := ""
            if GlobalCache.Has(filePath) {
                isHeaderEnc := GlobalCache[filePath].EncryptedHeader
                firstEncFile := GlobalCache[filePath].FirstEncryptedFile
            } else {
                info := InspectArchive(filePath, fileExt, , includeFolders)
                isHeaderEnc := info.EncryptedHeader
                firstEncFile := info.FirstEncryptedFile
            }

            candidatePool := []
            if (filenamePwd != "")
                candidatePool.Push(filenamePwd)
            for pwd in passwordList {
                if (pwd != filenamePwd)
                    candidatePool.Push(pwd)
            }

            for pwd in candidatePool {
                if TestArchivePassword(filePath, pwd, isHeaderEnc, firstEncFile) {
                    SetLVText(row, "Status", pwd)
                    updatedModTime := ""
                    updatedStorage := ""
                    updatedType := ""

                    if isHeaderEnc {
                        updatedInfo := InspectArchive(filePath, fileExt, pwd, includeFolders)
                        SetLVText(row, "Newest", updatedInfo.LatestItemModTime)
                        SetLVText(row, "TimeFmt", updatedInfo.TimeStorage)
                        updatedModTime := updatedInfo.LatestItemModTime
                        updatedStorage := updatedInfo.TimeStorage
                        if (updatedInfo.RealType != "") {
                            updatedType := updatedInfo.RealType
                            baseFmt := StrUpper(updatedType)
                            SetLVText(row, "Format", baseFmt . "*")
                        }
                    }

                    if GlobalCache.Has(filePath) {
                        item := GlobalCache[filePath]
                        item.KnownPassword := pwd
                        if (updatedModTime != "") {
                            item.LatestItemModTime := updatedModTime
                            item.TimeStorage := updatedStorage
                        }
                        if (updatedType != "")
                            item.RealType := updatedType

                        if (item.FileId != "" && HardlinkMap.Has(item.FileId)) {
                            HardlinkMap[item.FileId].KnownPassword := pwd
                            if (updatedType != "")
                                HardlinkMap[item.FileId].RealType := updatedType
                        }

                        if (item.FileId != "") {
                            for cPath, cItem in GlobalCache {
                                if (cItem.FileId == item.FileId) {
                                    cItem.KnownPassword := pwd
                                    if (updatedModTime != "") {
                                        cItem.LatestItemModTime := updatedModTime
                                        cItem.TimeStorage := updatedStorage
                                    }
                                    if (updatedType != "")
                                        cItem.RealType := updatedType
                                }
                            }
                        }
                    }

                    resolvedCount++
                    break
                }
            }
        }
    }

    if (resolvedCount > 0) {
        if FileExist(TempCachePath)
            SaveTempCache(GlobalCache)
        if (CbxGroupBy.Text != "(None)")
            OnGroupByChange(CbxGroupBy.Text)
        else
            AutoFitColumns(true)
    }

    statusBar.SetText(" Retest complete. " . resolvedCount . " pending archive(s) unlocked.")
}

; ==============================================================================
; Archive Metadata & Encryption Inspection via 7-Zip CLI
; ==============================================================================
InspectArchive(filePath, originalExt, accessKey := "", includeFolders := false) {
    result := {
        IsEncrypted: false,
        EncryptedHeader: false,
        FirstEncryptedFile: "",
        LatestItemModTime: "N/A",
        TimeStorage: "-",
        RealType: StrLower(originalExt),
        ExtensionMismatch: false,
        IsInvalid: false
    }

    cmdList := '"' . SevenZipPath . '" l -slt -p"' . EscapeCliArg(accessKey) . '" "' . filePath . '"'
    output := RunSilentStdout(cmdList)

    if (output == "" || output ~= "i)(Cannot open the file as archive|Errors:\s*\n|Is not archive)") {
        if (output ~= "i)(Wrong password|Enter password|Cannot open encrypted archive)") {
            result.IsEncrypted := true
            result.EncryptedHeader := true
            result.LatestItemModTime := "(Encrypted)"
            result.TimeStorage := "(Encrypted)"
            return result
        }
        result.IsInvalid := true
        return result
    }

    if RegExMatch(output, "mi)^Type\s*=\s*(.+)$", &mType) {
        result.RealType := StrLower(Trim(mType[1]))
        if (result.RealType != "")
            result.ExtensionMismatch := CheckExtensionMismatch(originalExt, result.RealType)
    }

    if (output ~= "mi)^Headers Encrypted\s*=\s*\+") {
        result.IsEncrypted := true
        result.EncryptedHeader := true
        result.LatestItemModTime := "(Encrypted)"
        result.TimeStorage := "(Encrypted)"
    }

    normalizedOutput := StrReplace(output, "`r`n", "`n")
    sections := StrSplit(normalizedOutput, "`n----------`n")
    itemsBlock := sections.Length > 1 ? sections[2] : normalizedOutput

    mostRecent := ""
    mostRecentCharacteristics := ""
    entries := StrSplit(itemsBlock, "`n`n")

    for rawEntry in entries {
        entry := Trim(rawEntry)
        if (entry == "")
            continue

        entryPath := ""
        entryIsFolder := false
        entryEncrypted := false
        entryModified := ""
        entryCharacteristics := ""

        loop parse entry, "`n", "`r" {
            line := Trim(A_LoopField)
            if RegExMatch(line, "i)^Path\s*=\s*(.+)$", &mPath)
                entryPath := mPath[1]
            else if RegExMatch(line, "i)^Folder\s*=\s*(\+|\-)$", &mFolder)
                entryIsFolder := (mFolder[1] == "+")
            else if RegExMatch(line, "i)^Encrypted\s*=\s*(\+|\-)$", &mEnc)
                entryEncrypted := (mEnc[1] == "+")
            else if RegExMatch(line, "i)^Modified\s*=\s*(\d{4}-\d{2}-\d{2}\s\d{2}:\d{2}:\d{2})", &mDate)
                entryModified := mDate[1]
            else if RegExMatch(line, "i)^Characteristics\s*=\s*(.+)$", &mChar)
                entryCharacteristics := mChar[1]
        }

        if entryEncrypted {
            result.IsEncrypted := true
            if (!result.FirstEncryptedFile && entryPath != "")
                result.FirstEncryptedFile := entryPath
        }

        eligible := includeFolders ? (entryModified != "") : (!entryIsFolder && entryModified != "")
        if (eligible && (mostRecent == "" || StrCompare(entryModified, mostRecent) > 0)) {
            mostRecent := entryModified
            mostRecentCharacteristics := entryCharacteristics
        }
    }

    if (mostRecent != "") {
        result.LatestItemModTime := mostRecent

        if (result.RealType = "7z" || result.RealType = "rar5") {
            result.TimeStorage := "UTC"
        } else if (result.RealType = "zip" || result.RealType = "zipx") {
            if (mostRecentCharacteristics ~= "i)(NTFS|UnixTime|UT\b|0x5455)")
                result.TimeStorage := "UTC"
            else
                result.TimeStorage := "Local (DOS)"
        } else if (result.RealType = "rar") {
            if (mostRecentCharacteristics ~= "i)(UnixTime|UTC)")
                result.TimeStorage := "UTC"
            else
                result.TimeStorage := "Local (DOS)"
        } else {
            result.TimeStorage := (mostRecentCharacteristics ~= "i)(NTFS|UnixTime|UTC)") ? "UTC" : "Local (DOS)"
        }
    }

    return result
}

TestArchivePassword(filePath, password, isHeaderEncrypted, targetEncryptedFile) {
    escapedPwd := EscapeCliArg(password)

    if isHeaderEncrypted {
        cmd := '"' . SevenZipPath . '" l -p"' . escapedPwd . '" "' . filePath . '"'
        return (RunWait(cmd, , "Hide") == 0)
    }

    target := (targetEncryptedFile != "") ? ('"' . targetEncryptedFile . '"') : "*"
    cmd := '"' . SevenZipPath . '" t -y -p"' . escapedPwd . '" "' . filePath . '" ' . target
    return (RunWait(cmd, , "Hide") == 0)
}

; ==============================================================================
; Native Windows Shell Context Menu (IContextMenu Implementation)
; ==============================================================================
ShowShellContextMenu(hwnd, filePath, screenX, screenY) {
    global ActivePCM2, ActivePCM3

    DllCall("ole32\OleInitialize", "Ptr", 0)

    pidl := 0
    hr := DllCall("shell32\SHParseDisplayName", "WStr", filePath, "Ptr", 0, "Ptr*", &pidl, "UInt", 0, "Ptr", 0, "Int")
    if (hr < 0 || !pidl)
        return

    IID_IShellFolder := Buffer(16, 0)
    DllCall("ole32\CLSIDFromString", "WStr", "{000214E6-0000-0000-C000-000000000046}", "Ptr", IID_IShellFolder)

    pFolder := 0, pidlChild := 0
    hr := DllCall("shell32\SHBindToParent", "Ptr", pidl, "Ptr", IID_IShellFolder, "Ptr*", &pFolder, "Ptr*", &pidlChild, "Int")
    if (hr < 0 || !pFolder) {
        DllCall("ole32\CoTaskMemFree", "Ptr", pidl)
        return
    }

    IID_IContextMenu := Buffer(16, 0)
    DllCall("ole32\CLSIDFromString", "WStr", "{000214E4-0000-0000-C000-000000000046}", "Ptr", IID_IContextMenu)

    apidl := Buffer(A_PtrSize, 0)
    NumPut("Ptr", pidlChild, apidl)

    pcm := 0
    hr := ComCall(10, pFolder, "Ptr", hwnd, "UInt", 1, "Ptr", apidl, "Ptr", IID_IContextMenu, "Ptr", 0, "Ptr*", &pcm)
    ObjRelease(pFolder)
    DllCall("ole32\CoTaskMemFree", "Ptr", pidl)

    if (hr < 0 || !pcm)
        return

    IID_IContextMenu3 := Buffer(16, 0)
    DllCall("ole32\CLSIDFromString", "WStr", "{BCFCE0A0-EC17-11D0-8D10-00A0C90F2719}", "Ptr", IID_IContextMenu3)
    pcm3 := 0
    try ComCall(0, pcm, "Ptr", IID_IContextMenu3, "Ptr*", &pcm3)

    IID_IContextMenu2 := Buffer(16, 0)
    DllCall("ole32\CLSIDFromString", "WStr", "{000214F4-0000-0000-C000-000000000046}", "Ptr", IID_IContextMenu2)
    pcm2 := 0
    try ComCall(0, pcm, "Ptr", IID_IContextMenu2, "Ptr*", &pcm2)

    ActivePCM3 := pcm3
    ActivePCM2 := pcm2

    hMenu := DllCall("CreatePopupMenu", "Ptr")
    cmd := 0

    try {
        OnMessage(0x0117, ShellMenuMsgHandler)
        OnMessage(0x002B, ShellMenuMsgHandler)
        OnMessage(0x002C, ShellMenuMsgHandler)
        OnMessage(0x0120, ShellMenuMsgHandler)

        ComCall(3, pcm, "Ptr", hMenu, "UInt", 0, "UInt", 1, "UInt", 0x7FFF, "UInt", 0x00000004)

        DllCall("SetForegroundWindow", "Ptr", hwnd)
        cmd := DllCall("TrackPopupMenuEx", "Ptr", hMenu, "UInt", 0x0102, "Int", screenX, "Int", screenY, "Ptr", hwnd, "Ptr", 0, "UInt")
    } finally {
        OnMessage(0x0117, ShellMenuMsgHandler, 0)
        OnMessage(0x002B, ShellMenuMsgHandler, 0)
        OnMessage(0x002C, ShellMenuMsgHandler, 0)
        OnMessage(0x0120, ShellMenuMsgHandler, 0)

        if ActivePCM3 {
            ObjRelease(ActivePCM3)
            ActivePCM3 := 0
        }
        if ActivePCM2 {
            ObjRelease(ActivePCM2)
            ActivePCM2 := 0
        }
    }

    if (cmd > 0) {
        cmi := Buffer(A_PtrSize == 8 ? 56 : 36, 0)
        NumPut("UInt", cmi.Size, cmi, 0)
        NumPut("UInt", 0, cmi, 4)
        NumPut("Ptr", hwnd, cmi, 8)
        NumPut("Ptr", cmd - 1, cmi, A_PtrSize == 8 ? 16 : 12)
        NumPut("Int", 1, cmi, A_PtrSize == 8 ? 40 : 24)
        try ComCall(4, pcm, "Ptr", cmi)
    }

    if hMenu
        DllCall("DestroyMenu", "Ptr", hMenu)
    ObjRelease(pcm)
}

ShellMenuMsgHandler(wParam, lParam, msg, msgHwnd) {
    global ActivePCM3, ActivePCM2
    if ActivePCM3 {
        lResult := 0
        try {
            if ComCall(7, ActivePCM3, "UInt", msg, "Ptr", wParam, "Ptr", lParam, "Ptr*", &lResult) >= 0
                return lResult
        }
    }
    if ActivePCM2 {
        try {
            if ComCall(6, ActivePCM2, "UInt", msg, "Ptr", wParam, "Ptr", lParam) >= 0
                return 0
        }
    }
}

; ==============================================================================
; Recursive Ascendant Checksum Discovery & Verification
; ==============================================================================
ValidateArchiveChecksum(filePath, rootDir := "", searchUpwards := true) {
    SplitPath(filePath, &fileName, &fileDir, &fileExt, &nameNoExt)

    directCandidates := [
        fileDir . "\" . fileName . ".sha512",
        fileDir . "\" . fileName . ".sha256",
        fileDir . "\" . fileName . ".md5",
        fileDir . "\" . fileName . ".sha1",
        fileDir . "\" . nameNoExt . ".sha512",
        fileDir . "\" . nameNoExt . ".sha256",
        fileDir . "\" . nameNoExt . ".md5",
        fileDir . "\" . nameNoExt . ".sha1"
    ]

    for checkFile in directCandidates {
        if FileExist(checkFile) {
            status := VerifyHashAgainstFile(filePath, fileName, checkFile, fileDir)
            if (status != "Not Found" && status != "Invalid Format")
                return status
        }
    }

    currentDir := fileDir
    stopDir := (rootDir != "" && DirExist(rootDir)) ? RTrim(rootDir, "\") : ""

    loop {
        loop files currentDir . "\*.*" {
            if (A_LoopFileExt ~= "i)^(txt|sha512|sha256|md5|sha1|checksums|sums)$") {
                status := VerifyHashAgainstFile(filePath, fileName, A_LoopFileFullPath, currentDir)
                if (status != "Not Found" && status != "Invalid Format")
                    return status
            }
        }

        if (!searchUpwards)
            break

        if (stopDir == "" || StrLower(currentDir) == StrLower(stopDir))
            break

        parentDir := RegExReplace(currentDir, "\\[^\\]+$")
        if (parentDir == currentDir || parentDir == "")
            break
        currentDir := parentDir
    }

    return "Not Found"
}

VerifyHashAgainstFile(targetFile, targetFileName, checksumFilePath, manifestBaseDir) {
    content := FileRead(checksumFilePath, "UTF-8")
    expected := "", algorithm := ""

    relPath := targetFile
    if (SubStr(targetFile, 1, StrLen(manifestBaseDir) + 1) = manifestBaseDir . "\")
        relPath := SubStr(targetFile, StrLen(manifestBaseDir) + 2)

    normRelPathSlash := StrReplace(relPath, "\", "/")

    loop parse content, "`n", "`r" {
        line := Trim(A_LoopField)
        if (line == "" || SubStr(line, 1, 1) == "#")
            continue

        normLine := StrReplace(line, "/", "\")

        isMatch := InStr(normLine, targetFile)
                || InStr(line, relPath)
                || InStr(line, normRelPathSlash)
                || InStr(normLine, "\" . targetFileName)
                || InStr(line, " " . targetFileName)
                || InStr(line, "*" . targetFileName)

        if isMatch {
            if RegExMatch(line, "i)\b([a-f0-9]{128})\b", &mHex) {
                expected := mHex[1], algorithm := "SHA512"
                break
            } else if RegExMatch(line, "i)\b([a-f0-9]{64})\b", &mHex) {
                expected := mHex[1], algorithm := "SHA256"
                break
            } else if RegExMatch(line, "i)\b([a-f0-9]{32})\b", &mHex) {
                expected := mHex[1], algorithm := "MD5"
                break
            } else if RegExMatch(line, "i)\b([a-f0-9]{40})\b", &mHex) {
                expected := mHex[1], algorithm := "SHA1"
                break
            }
        }
    }

    if (expected == "" && StrLower(manifestBaseDir) == StrLower(RegExReplace(targetFile, "\\[^\\]+$"))) {
        singleLine := Trim(content)
        if (StrLen(singleLine) == 128 && !(singleLine ~= "[^a-fA-F0-9]")) {
            expected := singleLine, algorithm := "SHA512"
        } else if (StrLen(singleLine) == 64 && !(singleLine ~= "[^a-fA-F0-9]")) {
            expected := singleLine, algorithm := "SHA256"
        } else if (StrLen(singleLine) == 32 && !(singleLine ~= "[^a-fA-F0-9]")) {
            expected := singleLine, algorithm := "MD5"
        } else if (StrLen(singleLine) == 40 && !(singleLine ~= "[^a-fA-F0-9]")) {
            expected := singleLine, algorithm := "SHA1"
        }
    }

    if (expected == "")
        return "Not Found"

    computed := ComputeFileHash(targetFile, algorithm)
    return (StrLower(computed) == StrLower(expected)) ? ("Match (" . algorithm . ")") : ("Mismatch (" . algorithm . ")")
}

ComputeFileHash(targetPath, algorithmName := "SHA256") {
    static PROV_RSA_AES := 24
    static CRYPT_VERIFYCONTEXT := 0xF0000000
    static HP_HASHVAL := 0x0002
    static HP_HASHSIZE := 0x0004

    algMap := Map(
        "MD5", 0x8003,
        "SHA1", 0x8004,
        "SHA256", 0x800C,
        "SHA384", 0x800D,
        "SHA512", 0x800E
    )
    algId := algMap.Has(StrUpper(algorithmName)) ? algMap[StrUpper(algorithmName)] : 0x800C

    targetFile := FileOpen(targetPath, "r")
    if !targetFile
        return ""

    hProv := 0, hHash := 0
    if !DllCall("Advapi32\CryptAcquireContextW", "Ptr*", &hProv, "Ptr", 0, "Ptr", 0, "UInt", PROV_RSA_AES, "UInt", CRYPT_VERIFYCONTEXT) {
        targetFile.Close()
        return ""
    }

    if !DllCall("Advapi32\CryptCreateHash", "Ptr", hProv, "UInt", algId, "Ptr", 0, "UInt", 0, "Ptr*", &hHash) {
        DllCall("Advapi32\CryptReleaseContext", "Ptr", hProv, "UInt", 0)
        targetFile.Close()
        return ""
    }

    bufferLen := 65536
    buf := Buffer(bufferLen)
    while (bytesRead := targetFile.RawRead(buf, bufferLen)) > 0 {
        DllCall("Advapi32\CryptHashData", "Ptr", hHash, "Ptr", buf, "UInt", bytesRead, "UInt", 0)
    }
    targetFile.Close()

    hashLen := 0, hashLenSize := 4
    DllCall("Advapi32\CryptGetHashParam", "Ptr", hHash, "UInt", HP_HASHSIZE, "UInt*", &hashLen, "UInt*", &hashLenSize, "UInt", 0)

    hashVal := Buffer(hashLen, 0)
    DllCall("Advapi32\CryptGetHashParam", "Ptr", hHash, "UInt", HP_HASHVAL, "Ptr", hashVal, "UInt*", &hashLen, "UInt", 0)

    DllCall("Advapi32\CryptDestroyHash", "Ptr", hHash)
    DllCall("Advapi32\CryptReleaseContext", "Ptr", hProv, "UInt", 0)

    hexResult := ""
    loop hashLen
        hexResult .= Format("{:02x}", NumGet(hashVal, A_Index - 1, "UChar"))

    return hexResult
}

; ==============================================================================
; Silent Pipe Execution (No Console Flash)
; ==============================================================================
RunSilentStdout(cmd) {
    sa := Buffer(24, 0)
    NumPut("UInt", 24, sa, 0)
    NumPut("Int", 1, sa, 16)

    hRead := 0, hWrite := 0
    if !DllCall("CreatePipe", "Ptr*", &hRead, "Ptr*", &hWrite, "Ptr", sa, "UInt", 0)
        return ""

    DllCall("SetHandleInformation", "Ptr", hRead, "UInt", 1, "UInt", 0)

    si := Buffer(A_PtrSize = 8 ? 104 : 68, 0)
    NumPut("UInt", si.Size, si, 0)
    NumPut("UInt", 0x100, si, A_PtrSize = 8 ? 60 : 44)
    NumPut("Ptr", hWrite, si, A_PtrSize = 8 ? 88 : 60)
    NumPut("Ptr", hWrite, si, A_PtrSize = 8 ? 96 : 64)

    pi := Buffer(A_PtrSize = 8 ? 24 : 16, 0)

    if !DllCall("CreateProcessW", "Ptr", 0, "Str", cmd, "Ptr", 0, "Ptr", 0, "Int", 1, "UInt", 0x08000000, "Ptr", 0, "Ptr", 0, "Ptr", si, "Ptr", pi) {
        DllCall("CloseHandle", "Ptr", hWrite)
        DllCall("CloseHandle", "Ptr", hRead)
        return ""
    }

    DllCall("CloseHandle", "Ptr", hWrite)

    outputData := ""
    chunk := Buffer(4096, 0)
    bytesRead := 0
    while DllCall("ReadFile", "Ptr", hRead, "Ptr", chunk, "UInt", 4096, "UInt*", &bytesRead, "Ptr", 0) && bytesRead > 0 {
        outputData .= StrGet(chunk, bytesRead, "CP850")
    }

    DllCall("CloseHandle", "Ptr", hRead)
    DllCall("CloseHandle", "Ptr", NumGet(pi, 0, "Ptr"))
    DllCall("CloseHandle", "Ptr", NumGet(pi, A_PtrSize, "Ptr"))
    return outputData
}

EscapeCliArg(str) {
    return StrReplace(str, '"', '\"')
}

Find7Zip() {
    candidatePaths := [
        A_ScriptDir . "\7z.exe",
        A_ProgramFiles . "\7-Zip\7z.exe",
        EnvGet("ProgramFiles(x86)") . "\7-Zip\7z.exe",
        "C:\Program Files\7-Zip\7z.exe"
    ]
    for targetPath in candidatePaths {
        if (targetPath != "\7-Zip\7z.exe" && FileExist(targetPath))
            return targetPath
    }
    return ""
}