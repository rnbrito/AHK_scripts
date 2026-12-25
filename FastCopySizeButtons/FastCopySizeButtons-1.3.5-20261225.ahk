#Requires AutoHotkey v2.0
#SingleInstance Off      ; handled by CInstance: also replaces a running copy that is elevated
;@Ahk2Exe-Base ..\v2\AutoHotkey64.exe   ; v2 Unicode 64-bit base, relative to Ahk2Exe's folder
;@Ahk2Exe-SetMainIcon FastCopySizeButtons.ico
; =============================================================================
;  FastCopySizeButtons — adds the TimestampSync size-field buttons to the size
;  filter of a running FastCopy, without changing FastCopy's own window.
;
;  Version 1.3.5 — 2026-12-25
;
;  How it works:
;    * The tray icon is hidden while it is not needed: it is shown for 1 minute
;      after the script starts, while a FastCopy window is the active one
;      (no need to click in a size field) and for 15 seconds after that. So, to
;      reach its menu, bring FastCopy to the front or start the script again.
;      "Always show tray icon" in that menu (off by default) keeps it there all
;      the time; it is remembered in FastCopySizeButtons.ini, next to
;      the script.
;    * Only one copy runs: starting the script again, also another version from
;      1.3.4 on, replaces the running one.
;    * Runs in the background (tray icon "FastCopy size buttons"; right-click it
;      to exit). By default it restarts itself as administrator through UAC, so
;      it can also change the fields of a FastCopy that runs elevated (Windows
;      blocks a non-elevated script from writing to an elevated window). If the
;      UAC prompt is declined, it keeps running without elevation, which is
;      enough when FastCopy is not elevated either.
;    * Every 100 ms it checks whether the active window is a FastCopy main
;      window (ahk_class #32770 ahk_exe FastCopy.exe that holds the size
;      fields) and whether the keyboard focus is in its "MinSize" or "MaxSize"
;      field. While it is, a small floating bar is shown right below that field
;      (its position is read again on every check, so the bar follows the field
;      when the window moves or the layout changes), temporarily covering
;      whatever is there; it disappears as soon as the focus leaves the size
;      fields, FastCopy loses the focus or the field's history list is opened.
;      The bar never takes the focus away from FastCopy (WS_EX_NOACTIVATE), so
;      the caret stays in the field.
;    * Decimals exist only while a field is being edited. FastCopy only reads a
;      whole number followed by K, M, G or T (base 1024, no decimals, no
;      thousands separators, no space before the multiple, at most 2147483647),
;      so:
;        - when a size field loses the focus (Tab, a click elsewhere, FastCopy
;          deactivated) or Enter is pressed in it, its value is rewritten in a
;          form FastCopy reads, going down the multiples until the number is
;          whole, e.g. 1.5g → 1536m, 0.25m → 256k, "10 KiB" → 10k. A tenth that
;          is never whole in base 1024 (1.3g = 1395864371.2 bytes) becomes the
;          nearest whole byte count (1395864371). A click elsewhere converts
;          the value at the press of the mouse button, before FastCopy reacts
;          to the click (e.g. on Execute);
;        - when the field gets the focus, the value is shown with the smallest
;          number that is a whole number, an exact tenth or an exact quarter
;          (the TimestampSync rule), going up the multiples: 1536m → 1.5g,
;          2048k → 2m, 512k → 0.5m. When the field still holds a value converted
;          on leaving it, the text typed before is the starting point, so a
;          tenth that became bytes (1.3g → 1395864371) comes back as 1.3g.
;    * Bar contents:
;        ▲ / ▼  move the value one multiple up (bytes → k → m → g → t) or down,
;               keeping exactly the same size, only when the new number is a
;               whole number, an exact tenth or an exact quarter (whole bytes);
;               otherwise the button has no effect (TimestampSync rule), e.g.
;               1536m ▲ 1.5g, 1.3g ▼ 1331.2m, 1g ▲ nothing.
;        -10 -1 -0.25 -0.1 +0.1 +0.25 +1 +10
;               add to or subtract from the number, keeping the multiple
;               (10m +1 → 11m, 1.5g +1 → 2.5g, 1g +0.25 → 1.25g); no effect
;               when the result would be negative or not a whole number, tenth
;               or quarter (1.1g +0.25 → 1.35g: nothing; decimals of bytes:
;               nothing).
;        /2 x2  halve or double the number, keeping the multiple when the result
;               is a whole number, tenth or quarter (3m /2 → 1.5m, 0.5m /2 →
;               0.25m), otherwise in the smallest-step lower multiple where it
;               is (0.25m /2 → 128k, 3 /2 → nothing, since bytes are whole).
;        ⇄      moves the value to the other size field (a minimum becomes a
;               maximum and vice versa); enabled only while exactly one of the
;               two fields is filled.
;        info   the size in bytes ("no limit" when empty, "invalid size" when
;               unreadable) and, when FastCopy cannot read the text as it is,
;               the text it will get when the field loses the focus
;               ("→ FastCopy: 1536m"), or a ⚠ warning when there is no such text
;               (a number over 2147483647 even in the largest exact multiple).
;      No button acts on an empty or invalid field, past bytes or terabytes, or
;      when the number would exceed 2147483647.
;    * Reading the fields follows TimestampSync: a plain byte count or a number
;      with a multiple suffix (k, m, g, t, p, any case; "KiB"/"MB" forms
;      accepted; "." or "," as decimal mark; thousands separators of the
;      selected number format accepted). Number format US by default (1,234.5;
;      decimals with "."). Multiples are always binary (1024), like FastCopy.
;      Written values use a lowercase multiple.
;    * The fields are found first by their dialog control IDs taken from the
;      FastCopy source code (MINSIZE_COMBO 3155, MAXSIZE_COMBO 3152), then by
;      their ClassNN as shown by Window Spy (Edit7, Edit8). Both are in the
;      settings block below, together with the window criteria and options.
;
;  Changes:
;    1.3.5 - the tray icon hides 15 seconds after FastCopy loses the focus (it was
;            30); the time is CTray.iAfterMs.
;    1.3.4 - the tray icon hides itself while FastCopy is not in use (see
;            "How it works"); "Always show tray icon" in the tray menu turns
;            that off. Starting the script again replaces the running one even
;            when that one is elevated, and shows the icon for 1 minute.
;    1.3.3 - "Start with Windows" in the tray menu: creates or deletes
;            a shortcut with a fixed name, FastCopySizeButtons.lnk, in
;            the user's Startup folder. A shortcut to another version or
;            folder of this script is recognized; the item then shows
;            which one it starts and a click makes it start this one.
;            The script still asks for administrator rights (UAC) each time
;            it starts, so also at each Windows logon.
;    1.3.2 - always compiled on the AutoHotkey v2 Unicode 64-bit base:
;            ;@Ahk2Exe-Base ..\v2\AutoHotkey64.exe (path relative to Ahk2Exe's
;            own folder, i.e. <AutoHotkey>\Compiler\). The compiler's saved
;            default base can stay on a v1 base for v1 scripts; no need to
;            change it in the Ahk2Exe window before compiling this one.
;    1.3.1 - own icon, FastCopySizeButtons.ico (white ▲ ▼ and swap arrows on a blue
;            square): tray icon when the .ico is next to the script, embedded by
;            Ahk2Exe when compiling (;@Ahk2Exe-SetMainIcon). Drawn by archive/make_icon.py.
;    1.3.0 - -0.25, -0.1, +0.1, +0.25 buttons; the ± buttons only produce whole
;            numbers, tenths and quarters.
;    1.2.0 - decimals only while editing: converted on leaving the field, shown
;            on entering it with the smallest whole/tenth/quarter number; /2
;            and x2 buttons; US number format by default; ▲▼ and ±1/±10
;            accept tenths and quarters.
;    1.1.0 - -10, -1, +1, +10 buttons.
;    1.0.0 - first version: ▲ ▼ ⇄ and the byte count.
; =============================================================================

; ----------------------------------------------------------------------------- settings
sLanguage := "en"                 ; "en" or "pt" (bar texts and messages)
sNumberStyle := "us"              ; numbers read and shown: "us" 1,234.56 / "eu" 1.234,56
lRunAsAdmin := true               ; restart elevated through UAC at start (needed for an elevated FastCopy)
sFastCopyWindow := "ahk_class #32770 ahk_exe FastCopy.exe"   ; FastCopy main window (Window Spy)
sFastCopyProcess := "ahk_exe FastCopy.exe"   ; any FastCopy window: while one is active, the tray icon is shown
iMinSizeComboId := 3155           ; MINSIZE_COMBO in FastCopy's resource.h
iMaxSizeComboId := 3152           ; MAXSIZE_COMBO in FastCopy's resource.h
sMinSizeClassNN := "Edit7"        ; fallback when the ID is not found (Window Spy)
sMaxSizeClassNN := "Edit8"
iMaxFieldNumber := 2147483647     ; largest number FastCopy reads in the field (32-bit)
iMaxUnit := 4                     ; largest multiple FastCopy knows: 0 bytes, 1 k, 2 m, 3 g, 4 t
iPollMs := 100                    ; focus check interval (ms)

; ----------------------------------------------------------------------------- elevation
if (lRunAsAdmin && !A_IsAdmin && !InStr(DllCall("GetCommandLineW", "Str"), "/elevated")) {
    try {
        if A_IsCompiled
            Run('*RunAs "' A_ScriptFullPath '" /elevated')
        else
            Run('*RunAs "' A_AhkPath '" "' A_ScriptFullPath '" /elevated')
        ExitApp
    }
    ; UAC declined or unavailable: keeps running without elevation
}

; ----------------------------------------------------------------------------- texts
mTexts := Map(
    "noLimit", ["no limit", "sem limite"],
    "invalid", ["invalid size", "tamanho inválido"],
    "bytes", ["{} bytes", "{} bytes"],
    "willBe", ["→ FastCopy: {}", "→ FastCopy: {}"],
    "fcWarn", ["⚠ FastCopy cannot read this value", "⚠ o FastCopy não consegue ler este valor"],
    "writeFailed", ["Could not change the FastCopy field. If FastCopy runs as administrator, run this script as administrator too."
        , "Não foi possível alterar o campo do FastCopy. Se o FastCopy roda como administrador, rode este script como administrador também."],
    "trayAlways", ["&Always show tray icon", "&Manter ícone sempre visível"],
    "errSaveSetting", ["Could not save this choice; it is valid only until the script is closed:`n{}`n`n{}"
        , "Não consegui salvar esta escolha; ela vale só até o script ser fechado:`n{}`n`n{}"],
    "errRunning", ["The copy already running did not close. Close it and start this one again."
        , "A cópia que já está rodando não fechou. Feche-a e inicie esta de novo."],
    "trayTip", ["FastCopy size buttons", "Botões de tamanho do FastCopy"]
)

; ===========================================================================
;  CStartup — "Start with Windows": shortcut in the user's Startup folder
; ===========================================================================
; The shortcut has a fixed name, <name>.lnk. One already there is recognized by that name or by the
; script it starts (<name>-*.ahk / .exe), whatever its version or folder, even when that file is gone.
; Nothing is changed by itself: only a click creates, re-points or deletes it.
class CStartup {
    static sName := "FastCopySizeButtons", sFolder := A_Startup, sOther := ""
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
        sText := CStartup.oText[psKey][sLanguage = "pt" ? 2 : 1]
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
        CTray.fKeep(CTray.iAfterMs)   ; the notification goes away with the icon
        TrayTip(sMessage, CStartup.sName, "Mute")
    }
}

; ===========================================================================
;  CTray — the tray icon, shown only when it is useful
; ===========================================================================
class CTray {
    static iStartMs := 60000, iAfterMs := 15000   ; how long the icon stays: after the start, after FastCopy loses the focus
    static lActive := false, iShowUntil := 0      ; FastCopy active now; A_TickCount until when the icon stays without it
    static sFile := A_ScriptDir "\FastCopySizeButtons.ini", lAlways := false   ; "Always show tray icon", kept in the file

    ; Reads the saved choice, adds the menu item and starts the first wait.
    ;   poMenu   - the tray menu; psBefore - item to insert it before.
    static fSetup(poMenu, psBefore) {
        try CTray.lAlways := IniRead(CTray.sFile, "Settings", "AlwaysShowIcon", "0") = "1"
        poMenu.Insert(psBefore, fsLoc("trayAlways"), (*) => CTray.fToggleAlways())
        if CTray.lAlways
            poMenu.Check(fsLoc("trayAlways"))
        CTray.fKeep(CTray.iStartMs)
    }

    ; Menu item clicked: switches and saves the choice. When turned off, the icon stays a little longer.
    static fToggleAlways() {
        CTray.lAlways := !CTray.lAlways
        A_TrayMenu.ToggleCheck(fsLoc("trayAlways"))
        CTray.fKeep(CTray.iAfterMs)
        try
            IniWrite(CTray.lAlways ? 1 : 0, CTray.sFile, "Settings", "AlwaysShowIcon")
        catch Error as oErr
            MsgBox(fsLoc("errSaveSetting", CTray.sFile, oErr.Message), CStartup.sName, "Icon!")
    }

    ; Keeps the icon for at least this long; a longer wait still running is kept.
    ;   piMs - time in milliseconds.
    static fKeep(piMs) {
        CTray.iShowUntil := Max(CTray.iShowUntil, A_TickCount + piMs)
        CTray.fUpdateVisible()
    }

    ; Tells whether a FastCopy window is the active one; called on every focus check, acts only on a change.
    static fSetActive(plActive) {
        if (plActive = CTray.lActive)
            return
        CTray.lActive := plActive
        if plActive
            CTray.fUpdateVisible()
        else
            CTray.fKeep(CTray.iAfterMs)
    }

    ; Shows or hides the icon. When it may be hidden later, comes back by itself when it is time to hide it.
    static fUpdateVisible() {
        static oTimer := ObjBindMethod(CTray, "fUpdateVisible")
        lStay := CTray.lAlways || CTray.lActive
        iLeft := lStay ? 0 : CTray.iShowUntil - A_TickCount
        SetTimer(oTimer, iLeft > 0 ? -iLeft : 0)
        lHide := !lStay && iLeft <= 0
        if (A_IconHidden != lHide)
            A_IconHidden := lHide
    }
}

; ===========================================================================
;  CInstance — one resident instance: the newest one stays
; ===========================================================================
class CInstance {
    static iMessage := 0

    ; Asks a running instance (any version that has this class) to exit and takes its place. Exits when it
    ; could not be replaced.
    static fTakeOver() {
        CInstance.iMessage := DllCall("RegisterWindowMessageW", "WStr", "FastCopySizeButtons.Quit", "UInt")
        if !CInstance.flTakeMutex() {
            DllCall("PostMessageW", "Ptr", 0xFFFF, "UInt", CInstance.iMessage, "Ptr", DllCall("GetCurrentProcessId"), "Ptr", 0)   ; HWND_BROADCAST
            iStart := A_TickCount
            while !CInstance.flTakeMutex() {
                if (A_TickCount - iStart > 5000) {
                    MsgBox(fsLoc("errRunning"), CStartup.sName, "Icon!")
                    ExitApp()
                }
                Sleep(50)
            }
        }
        ; lets a later instance without elevation replace this one when this one is elevated
        DllCall("ChangeWindowMessageFilter", "UInt", CInstance.iMessage, "UInt", 1)   ; MSGFLT_ADD
        OnMessage(CInstance.iMessage, (pwParam, *) => CInstance.fOnQuit(pwParam))
    }

    ; Takes the mutex that marks the resident instance, kept until the end. False while another one has it;
    ; the mutex of an elevated instance cannot even be opened without elevation (handle 0).
    static flTakeMutex() {
        hMutex := DllCall("CreateMutexW", "Ptr", 0, "Int", 0, "WStr", "Local\FastCopySizeButtons", "Ptr")
        if !hMutex
            return false
        iWait := DllCall("WaitForSingleObject", "Ptr", hMutex, "UInt", 0, "UInt")
        if (iWait = 0 || iWait = 0x80)   ; WAIT_OBJECT_0, WAIT_ABANDONED
            return true
        DllCall("CloseHandle", "Ptr", hMutex)
        return false
    }

    static fOnQuit(piSender) {
        if (piSender != DllCall("GetCurrentProcessId"))
            ExitApp()
    }
}

CInstance.fTakeOver()

; ----------------------------------------------------------------------------- floating bar
; oActive: field under the bar; oFocusField/wFocusEdit: size field with the focus at the last check;
; mRemembered: per edit handle, {sWritten, sOriginal} of the last conversion made on leaving the field
oState := {oMin: 0, oMax: 0, oActive: 0, oFocusField: 0, wFocusEdit: 0, mRemembered: Map()
    , lShown: false, sPosition: "", sInfoSource: ""}

oBar := Gui("+AlwaysOnTop -Caption +ToolWindow +Border +E0x08000000")   ; WS_EX_NOACTIVATE: never takes the focus
oBar.MarginX := 3, oBar.MarginY := 2
oBar.SetFont("s9", "Segoe UI")
oUi := {}
oUi.btnUp := oBar.AddButton("x3 y2 w22 h23", "▲")
oUi.btnDown := oBar.AddButton("x+1 yp w22 h23", "▼")
; "-10" ... "+10": value added to the number, in hundredths (fsAddedText)
; (an array keeps the button order; a Map would sort the labels)
for iButtonIndex, iDeltaHundredths in [-1000, -100, -25, -10, 10, 25, 100, 1000] {
    sLabel := (iDeltaHundredths > 0 ? "+" : "-") fsFieldText(Abs(iDeltaHundredths), 0)
    oButton := oBar.AddButton((iButtonIndex = 1 ? "x+8" : "x+1") " yp w" (StrLen(sLabel) * 6 + 14) " h23", sLabel)
    oButton.OnEvent("Click", fAddClick.Bind(iDeltaHundredths))
}
oUi.btnHalf := oBar.AddButton("x+8 yp w28 h23", "/2")
oUi.btnDouble := oBar.AddButton("x+1 yp w28 h23", "x2")
oUi.btnSwap := oBar.AddButton("x+8 yp w30 h23", "⇄")
oUi.btnSwap.SetFont("s12 bold")
oUi.txtInfo := oBar.AddText("x+8 yp+5 w300")
oUi.btnUp.OnEvent("Click", (*) => fChangeActiveField(fsSteppedText, 1))
oUi.btnDown.OnEvent("Click", (*) => fChangeActiveField(fsSteppedText, -1))
oUi.btnHalf.OnEvent("Click", (*) => fChangeActiveField(fsScaledText, 1, 2))
oUi.btnDouble.OnEvent("Click", (*) => fChangeActiveField(fsScaledText, 2, 1))
oUi.btnSwap.OnEvent("Click", fSwapFields)

; icon (tray): FastCopySizeButtons.ico in the same folder as the script (the .exe carries its own)
if (!A_IsCompiled && FileExist(A_ScriptDir "\FastCopySizeButtons.ico"))
    TraySetIcon(A_ScriptDir "\FastCopySizeButtons.ico")
A_IconTip := fsLoc("trayTip")
; "Start with Windows" and "Always show tray icon" above the standard items of the tray menu
CStartupMenu.fAdd(A_TrayMenu, "1&")
CTray.fSetup(A_TrayMenu, "2&")
A_TrayMenu.Insert("3&")   ; separator
Persistent()
SetTimer(fOnTimer, iPollMs)

; ----------------------------------------------------------------------------- hotkeys
; while a size field has the focus: a click elsewhere or Enter converts its value first, so FastCopy
; never reads decimals (the click and the key still reach FastCopy)
#HotIf oState.oFocusField && WinActive(sFastCopyWindow)
~LButton::fOnClickWhileEditing()
$Enter::
$NumpadEnter::
{
    fNormalizeField(oState.oFocusField)
    Send("{" SubStr(A_ThisHotkey, 2) "}")
}
#HotIf

; ----------------------------------------------------------------------------- functions
; Returns a text in the selected language; each "{}" is replaced by the next parameter.
;   psKey - key in mTexts; paParams - values for the "{}" placeholders.
fsLoc(psKey, paParams*) {
    sText := mTexts[psKey][sLanguage = "pt" ? 2 : 1]
    for xParam in paParams
        sText := StrReplace(sText, "{}", xParam, , , 1)
    return sText
}

; Timer: follows the focus (conversions on leaving/entering a size field, fTrackFocus) and shows the bar
; below the focused FastCopy size field, keeping it in place and up to date, or hides it.
fOnTimer() {
    oActive := 0, oMin := 0, oMax := 0
    CTray.fSetActive(WinActive(sFastCopyProcess) != 0)
    wWindow := WinActive(sFastCopyWindow)
    if wWindow {
        oMin := foFindField(wWindow, iMinSizeComboId, sMinSizeClassNN)
        oMax := foFindField(wWindow, iMaxSizeComboId, sMaxSizeClassNN)
        if (oMin && oMax) {   ; otherwise another FastCopy dialog (settings, confirmation...)
            wFocus := 0
            try wFocus := ControlGetFocus(wWindow)
            if wFocus
                oActive := (wFocus = oMin.wEdit || wFocus = oMin.wCombo) ? oMin
                         : (wFocus = oMax.wEdit || wFocus = oMax.wCombo) ? oMax : 0
        }
    }
    fTrackFocus(oActive)
    if !oActive
        return fHideBar()
    if (oActive.wCombo != oActive.wEdit) {   ; history list open: the bar would cover it
        try {
            if SendMessage(0x157, 0, 0, oActive.wCombo)   ; CB_GETDROPPEDSTATE
                return fHideBar()
        }
    }
    oState.oMin := oMin, oState.oMax := oMax, oState.oActive := oActive

    sMinText := fsReadField(oMin), sMaxText := fsReadField(oMax)
    sActiveText := oActive = oMin ? sMinText : sMaxText
    lSwapEnabled := (Trim(sMinText) = "") != (Trim(sMaxText) = "")
    if (oUi.btnSwap.Enabled != lSwapEnabled)
        oUi.btnSwap.Enabled := lSwapEnabled
    sInfoSource := sNumberStyle "|" sActiveText
    if (sInfoSource != oState.sInfoSource)
        oState.sInfoSource := sInfoSource, oUi.txtInfo.Value := fsInfoText(sActiveText)

    oRect := Buffer(16)
    DllCall("GetWindowRect", "Ptr", oActive.wCombo, "Ptr", oRect)
    sPosition := "x" NumGet(oRect, 0, "Int") " y" (NumGet(oRect, 12, "Int") + 1)
    if (!oState.lShown || sPosition != oState.sPosition) {
        oBar.Show("NoActivate AutoSize " sPosition)
        oState.lShown := true, oState.sPosition := sPosition
    }
}

; Detects a focus change between size fields: the field that lost the focus gets a value FastCopy reads
; (fNormalizeField) and the one that got it shows its decimal form again (fRestoreField).
;   poActive - size field with the focus now ({wCombo, wEdit}) or 0.
fTrackFocus(poActive) {
    wNewEdit := poActive ? poActive.wEdit : 0
    if (wNewEdit = oState.wFocusEdit)
        return
    if oState.oFocusField
        fNormalizeField(oState.oFocusField)
    oState.oFocusField := poActive, oState.wFocusEdit := wNewEdit
    if poActive
        fRestoreField(poActive)
}

; Hides the floating bar (if shown) and forgets the field under it.
fHideBar() {
    oState.oActive := 0
    if oState.lShown {
        oBar.Hide()
        oState.lShown := false
    }
}

; Left mouse button pressed while a size field has the focus: converts its value at once (before
; FastCopy handles the click, e.g. on Execute), unless the click is on the field itself or on the bar.
fOnClickWhileEditing() {
    oField := oState.oFocusField
    if !oField
        return
    MouseGetPos(, , &wWindowUnder, &wControlUnder, 2)
    if (wWindowUnder = oBar.Hwnd || wControlUnder = oField.wEdit || wControlUnder = oField.wCombo)
        return
    fNormalizeField(oField)
}

; Rewrites a size field in a form FastCopy reads (fsCanonicalText) when it is not already, and
; remembers the decimal text it replaced so fRestoreField can show it again.
;   poField - {wCombo, wEdit}.
fNormalizeField(poField) {
    if !DllCall("IsWindow", "Ptr", poField.wEdit)
        return
    sText := fsReadField(poField)
    sCanonical := fsCanonicalText(sText)
    if (sCanonical = "" || sCanonical == sText)
        return
    oParsed := foParseSize(sText)
    if (flWriteField(poField, sCanonical) && !(oParsed.lExact && !Mod(oParsed.iHundredths, 100)))
        oState.mRemembered[poField.wEdit] := {sWritten: sCanonical, sOriginal: Trim(sText)}
}

; A size field got the focus: shows the value with the smallest showable number (fsPromotedText),
; starting from the decimal text replaced on leaving it when the field still holds the converted value.
;   poField - {wCombo, wEdit}.
fRestoreField(poField) {
    sText := fsReadField(poField)
    sStart := sText
    if oState.mRemembered.Has(poField.wEdit) {
        oRemembered := oState.mRemembered[poField.wEdit]
        oState.mRemembered.Delete(poField.wEdit)
        if (oRemembered.sWritten == sText)
            sStart := oRemembered.sOriginal
    }
    sPromoted := fsPromotedText(sStart)
    sNewText := sPromoted != "" ? sPromoted : sStart
    if (sNewText != sText)
        flWriteField(poField, sNewText)
}

; Finds a FastCopy size field. Returns {wCombo, wEdit} (the combo box and the edit inside it, where the
; focus and the text are) or 0 when the window does not have it.
;   pwWindow - FastCopy window; piComboId - dialog control ID of the combo box;
;   psClassNN - ClassNN of the edit, used when the ID is not found (it must be inside a combo box).
foFindField(pwWindow, piComboId, psClassNN) {
    wCombo := DllCall("GetDlgItem", "Ptr", pwWindow, "Int", piComboId, "Ptr")
    if wCombo {
        wEdit := DllCall("FindWindowEx", "Ptr", wCombo, "Ptr", 0, "Str", "Edit", "Ptr", 0, "Ptr")
        return {wCombo: wCombo, wEdit: wEdit ? wEdit : wCombo}
    }
    try wEdit := ControlGetHwnd(psClassNN, pwWindow)
    catch
        return 0
    ; the size fields are editable combo boxes: an Edit with that ClassNN outside a combo box belongs to
    ; another FastCopy dialog (e.g. the settings), so it is ignored
    wParent := DllCall("GetParent", "Ptr", wEdit, "Ptr")
    if !(wParent && wParent != pwWindow && InStr(fsClassName(wParent), "ComboBox"))
        return 0
    return {wCombo: wParent, wEdit: wEdit}
}

; Returns the window class name of a window or control.
;   pwHandle - window/control handle.
fsClassName(pwHandle) {
    oBuffer := Buffer(512)
    DllCall("GetClassName", "Ptr", pwHandle, "Ptr", oBuffer, "Int", 256)
    return StrGet(oBuffer)
}

; Returns the text of a size field ("" when it cannot be read).
;   poField - {wCombo, wEdit} from foFindField.
fsReadField(poField) {
    try return ControlGetText(poField.wEdit)
    return ""
}

; Writes a text into a size field and puts the caret at its end. Shows a tooltip and returns false when
; the text did not change (typically FastCopy elevated and this script not).
;   poField - {wCombo, wEdit}; psText - new text.
flWriteField(poField, psText) {
    try ControlSetText(psText, poField.wEdit)
    if (fsReadField(poField) != psText) {
        ToolTip(fsLoc("writeFailed"))
        SetTimer(() => ToolTip(), -5000)
        return false
    }
    iLength := StrLen(psText)
    try SendMessage(0xB1, iLength, iLength, poField.wEdit)   ; EM_SETSEL: caret at the end
    oState.sInfoSource := ""                                 ; refreshes the info text on the next tick
    return true
}

; Bar buttons (except ⇄): replaces the text of the focused size field by the result of a text function;
; nothing happens when the function returns "".
;   pfnChange - fsSteppedText, fsAddedText or fsScaledText; paParams - its parameters after the text.
fChangeActiveField(pfnChange, paParams*) {
    if !oState.oActive
        return
    sNewText := pfnChange(fsReadField(oState.oActive), paParams*)
    if (sNewText != "")
        flWriteField(oState.oActive, sNewText)
}

; "-10" ... "+10" buttons: adds a value to the number of the focused size field (fsAddedText).
;   piDeltaHundredths - value added, in hundredths; paIgnored - Click event parameters.
fAddClick(piDeltaHundredths, paIgnored*) => fChangeActiveField(fsAddedText, piDeltaHundredths)

; "⇄" button: moves the value of the only filled size field to the other one.
fSwapFields(*) {
    if (!oState.oMin || !oState.oMax)
        return
    sMinText := fsReadField(oState.oMin), sMaxText := fsReadField(oState.oMax)
    if ((Trim(sMinText) = "") = (Trim(sMaxText) = ""))   ; both or none filled
        return
    if flWriteField(oState.oMin, sMaxText)
        flWriteField(oState.oMax, sMinText)
}

; Parses a size field: a plain byte count or a number with a multiple suffix (k, m, g, t, p, any case;
; forms like "KiB" or "MB" are accepted too). The number is read first with the separators of the selected
; number format (US 1,331.2 / EU 1.331,2: thousands groups of exactly 3 digits); otherwise, without
; thousands separators, with "." or "," as the decimal mark. Multiples are binary (1024), like FastCopy.
; Returns {lOk, lEmpty, fNumber (the typed number), iUnit (0 = bytes, 1 = k ... 5 = p), iBytes,
; lExact (the number has at most 2 decimals), iHundredths (the number in hundredths, when lExact)}.
;   psText - field text.
foParseSize(psText) {
    psText := Trim(psText)
    if (psText = "")
        return {lOk: true, lEmpty: true, fNumber: 0, iUnit: 0, iBytes: -1, lExact: true, iHundredths: 0}
    lUseUS := sNumberStyle = "us"
    sThousandsRegex := lUseUS ? "," : "\.", sDecimalRegex := lUseUS ? "\." : ","
    ; group 1: grouped number in the selected format; group 2: plain number; group 3: multiple
    if !RegExMatch(psText, "i)^(?:(\d{1,3}(?:" sThousandsRegex "\d{3})+(?:" sDecimalRegex "\d+)?)|(\d+(?:[.,]\d+)?|[.,]\d+))"
        . "\s*(?:([kmgtp])i?b?|b?)$", &oMatch)
        return {lOk: false, lEmpty: false, fNumber: 0, iUnit: 0, iBytes: -1, lExact: false, iHundredths: 0}
    if (oMatch[1] != "")
        sNumber := StrReplace(StrReplace(oMatch[1], lUseUS ? "," : "."), ",", ".")   ; drops the thousands separators
    else
        sNumber := StrReplace(oMatch[2], ",", ".")
    fNumber := Number(sNumber)
    iUnit := oMatch[3] = "" ? 0 : InStr("kmgtp", oMatch[3])
    fByteCount := fNumber * (1024 ** iUnit)
    iBytes := fByteCount >= 9.2e18 ? 0x7FFFFFFFFFFFFFFF : Round(fByteCount)
    ; exact hundredths from the digits themselves (no float error): at most 2 decimals and a sane size
    iPointPosition := InStr(sNumber, ".")
    sDecimals := iPointPosition ? SubStr(sNumber, iPointPosition + 1) : ""
    sInteger := iPointPosition ? SubStr(sNumber, 1, iPointPosition - 1) : sNumber
    lExact := StrLen(sDecimals) <= 2 && StrLen(LTrim(sInteger, "0")) <= 15
    iHundredths := lExact ? Integer((sInteger = "" ? 0 : sInteger) * 100 + (SubStr(sDecimals "00", 1, 2) + 0)) : 0
    return {lOk: true, lEmpty: false, fNumber: fNumber, iUnit: iUnit, iBytes: iBytes, lExact: lExact, iHundredths: iHundredths}
}

; Tells whether a number in hundredths can be shown in a multiple: a whole number, an exact tenth or an
; exact quarter (,1 ,2 ,25 ,3 ... ,75 ... ,9), and whole in bytes.
;   piHundredths - the number in hundredths; piUnit - 0 = bytes ... 4 = t.
flShowable(piHundredths, piUnit) => piUnit = 0 ? !Mod(piHundredths, 100) : (!Mod(piHundredths, 10) || !Mod(piHundredths, 25))

; Returns the text for one multiple up or down keeping exactly the same size, or "" when the step is not
; possible (flShowable, past bytes or terabytes, number over iMaxFieldNumber). E.g. 1536m ▲ "1.5g",
; 1.3g ▼ "1331.2m", 1g ▲ "" (0,0009765625t).
;   psText - current field text; piDirection - +1 (larger multiple) or -1 (smaller multiple).
fsSteppedText(psText, piDirection) {
    oParsed := foParseSize(psText)
    if (!oParsed.lOk || oParsed.lEmpty || !oParsed.lExact)
        return ""
    iNewUnit := oParsed.iUnit + piDirection
    if (iNewUnit < 0 || iNewUnit > iMaxUnit)
        return ""
    if (piDirection > 0) {
        if Mod(oParsed.iHundredths, 1024)   ; the larger multiple would need more than 2 decimals
            return ""
        iNewHundredths := oParsed.iHundredths // 1024
    } else
        iNewHundredths := oParsed.iHundredths * 1024
    if (!flShowable(iNewHundredths, iNewUnit) || iNewHundredths // 100 > iMaxFieldNumber)
        return ""
    return fsFieldText(iNewHundredths, iNewUnit)
}

; Returns the text with a value added to its number, keeping the multiple, e.g. 10m +1 "11m", 1.5g +1
; "2.5g", 1g +0.25 "1.25g"; "" when not possible (negative result or not showable (flShowable: whole
; number, tenth or quarter; whole bytes), past terabytes, number too large).
;   psText - current field text; piDeltaHundredths - value added, in hundredths (negative to subtract).
fsAddedText(psText, piDeltaHundredths) {
    oParsed := foParseSize(psText)
    if (!oParsed.lOk || oParsed.lEmpty || !oParsed.lExact || oParsed.iUnit > iMaxUnit)
        return ""
    iNewHundredths := oParsed.iHundredths + piDeltaHundredths
    if (iNewHundredths < 0 || iNewHundredths // 100 > iMaxFieldNumber || !flShowable(iNewHundredths, oParsed.iUnit))
        return ""
    return fsFieldText(iNewHundredths, oParsed.iUnit)
}

; Returns the text with its number multiplied by piMultiplier/piDivisor (x2: 2/1, /2: 1/2), in the same
; multiple when the result is showable there (flShowable), otherwise in the first lower multiple where it
; is: 3m /2 "1.5m", 0.25m /2 "128k", 3 /2 "" (bytes must be whole).
;   psText - current field text; piMultiplier, piDivisor - the factor.
fsScaledText(psText, piMultiplier, piDivisor) {
    oParsed := foParseSize(psText)
    if (!oParsed.lOk || oParsed.lEmpty || !oParsed.lExact || oParsed.iUnit > iMaxUnit)
        return ""
    iNumerator := oParsed.iHundredths * piMultiplier, iUnit := oParsed.iUnit
    loop {
        if !Mod(iNumerator, piDivisor) {
            iNewHundredths := iNumerator // piDivisor
            if (iNewHundredths // 100 > iMaxFieldNumber)
                return ""
            if flShowable(iNewHundredths, iUnit)
                return fsFieldText(iNewHundredths, iUnit)
        }
        if (iUnit = 0)
            return ""
        iNumerator *= 1024, iUnit--
    }
}

; Returns the text FastCopy will read for a field text: a whole number (no separators) with the largest
; multiple, not above the typed one, where it is whole, e.g. "1.5g" "1536m", "10 KiB" "10k", "1.3g"
; "1395864371" (nearest whole byte); "" for an empty or invalid text or when the number would exceed
; iMaxFieldNumber.
;   psText - field text.
fsCanonicalText(psText) {
    oParsed := foParseSize(psText)
    if (!oParsed.lOk || oParsed.lEmpty)
        return ""
    if oParsed.lExact
        iHundredths := oParsed.iHundredths, iUnit := oParsed.iUnit
    else   ; more than 2 decimals: the nearest whole byte count
        iHundredths := oParsed.iBytes * 100, iUnit := 0
    while (iUnit > 0 && (Mod(iHundredths, 100) || iUnit > iMaxUnit)) {
        iHundredths *= 1024, iUnit--
        if (iHundredths // 100 > iMaxFieldNumber)
            return ""
    }
    if Mod(iHundredths, 100)   ; bytes: a tenth that never becomes whole in base 1024
        iHundredths := Round(iHundredths / 100) * 100
    if (iHundredths // 100 > iMaxFieldNumber)
        return ""
    return fsFieldText(iHundredths, iUnit)
}

; Returns the text moved up the multiples while the number stays showable (flShowable), i.e. with the
; smallest whole number, tenth or quarter: "1536m" "1.5g", "2048k" "2m", "512k" "0.5m", "1000" "1000";
; "" for an empty or invalid text.
;   psText - field text.
fsPromotedText(psText) {
    oParsed := foParseSize(psText)
    if (!oParsed.lOk || oParsed.lEmpty || !oParsed.lExact)
        return ""
    sResult := Trim(psText)
    loop {
        sNext := fsSteppedText(sResult, 1)
        if (sNext = "")
            return sResult
        sResult := sNext
    }
}

; Returns a field text for a number in hundredths and a multiple: no thousands separators, the decimal mark
; of the selected number format, no trailing zeros and the multiple in lowercase, e.g. "1536m", "1.5g".
;   piHundredths - the number in hundredths; piUnit - 0 = bytes, 1 = k, 2 = m, 3 = g, 4 = t, 5 = p.
fsFieldText(piHundredths, piUnit) {
    aSuffixes := ["", "k", "m", "g", "t", "p"]
    sNumber := String(piHundredths // 100)
    iFraction := Mod(piHundredths, 100)
    if iFraction
        sNumber .= (sNumberStyle = "eu" ? "," : ".") RTrim(Format("{:02}", iFraction), "0")
    return sNumber aSuffixes[piUnit + 1]
}

; Returns the info text of the bar for a field text: "no limit", "invalid size" or the size in bytes,
; followed by the text FastCopy will get on leaving the field when it differs, or a warning when there is
; none.
;   psText - field text.
fsInfoText(psText) {
    oParsed := foParseSize(psText)
    if oParsed.lEmpty
        return fsLoc("noLimit")
    if !oParsed.lOk
        return fsLoc("invalid")
    sInfo := fsLoc("bytes", fsFormatNumber(oParsed.iBytes))
    sCanonical := fsCanonicalText(psText)
    if (sCanonical = "")
        sInfo .= "   " fsLoc("fcWarn")
    else if (sCanonical != Trim(psText))
        sInfo .= "   " fsLoc("willBe", sCanonical)
    return sInfo
}

; Formats a number with the given decimals and the selected separators
; (US: 1,234,567.89 - EU/global: 1.234.567,89).
;   pfValue - number; piDecimals - digits after the decimal mark (default 0).
fsFormatNumber(pfValue, piDecimals := 0) {
    sPlainText := Format("{:." piDecimals "f}", pfValue)
    sSignText := ""
    if (SubStr(sPlainText, 1, 1) = "-")
        sSignText := "-", sPlainText := SubStr(sPlainText, 2)
    iPointPosition := InStr(sPlainText, ".")
    sIntegerDigits := iPointPosition ? SubStr(sPlainText, 1, iPointPosition - 1) : sPlainText
    sFractionDigits := iPointPosition ? SubStr(sPlainText, iPointPosition + 1) : ""
    lUseUS := sNumberStyle = "us"
    sIntegerDigits := RegExReplace(sIntegerDigits, "\d(?=(\d{3})+$)", "$0" (lUseUS ? "," : "."))
    return sSignText sIntegerDigits (sFractionDigits != "" ? (lUseUS ? "." : ",") sFractionDigits : "")
}
