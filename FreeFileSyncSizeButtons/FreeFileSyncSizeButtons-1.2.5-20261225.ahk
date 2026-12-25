#Requires AutoHotkey v2.0
#SingleInstance Off      ; handled by CInstance: also replaces a running copy that is elevated
;@Ahk2Exe-Base ..\v2\AutoHotkey64.exe   ; v2 Unicode 64-bit base, relative to Ahk2Exe's folder
;@Ahk2Exe-SetMainIcon FreeFileSyncSizeButtons.ico
; =============================================================================
;  FreeFileSyncSizeButtons — adds the TimestampSync / FastCopySizeButtons size
;  buttons to the file size filter of a running FreeFileSync, without changing
;  FreeFileSync's own window.
;
;  Version 1.2.5 — 2026-12-25
;
;  How it works:
;    * The tray icon is hidden while it is not needed: it is shown for 1 minute
;      after the script starts, while a FreeFileSync window is the active one
;      (no need to click in a size field) and for 15 seconds after that. So, to
;      reach its menu, bring FreeFileSync to the front or start the script again.
;      "Always show tray icon" in that menu (off by default) keeps it there all
;      the time; it is remembered in FreeFileSyncSizeButtons.ini, next to
;      the script.
;    * Only one copy runs: starting the script again, also another version from
;      1.2.4 on, replaces the running one.
;    * Runs in the background (tray icon "FreeFileSync size buttons"; right-
;      click it to exit). By default it restarts itself as administrator through
;      UAC, so it can also change the fields of a FreeFileSync that runs
;      elevated. If the UAC prompt is declined, it keeps running without
;      elevation, which is enough when FreeFileSync is not elevated either.
;    * In FreeFileSync's filter settings each size limit ("Minimum" and
;      "Maximum") is a whole-number field (a spin box) with a unit list right
;      below it ("(None)", "Byte", "KB", "MB"). The value is the number in the
;      field times the unit chosen in the list; "(None)" means no limit (and
;      FreeFileSync disables the field).
;    * Every 100 ms it checks whether the active window belongs to FreeFileSync
;      and whether the keyboard focus is in one of the two size fields or in
;      one of the two unit lists. While it is, a small floating bar is shown
;      right BELOW the unit list of that field, temporarily covering whatever
;      is there; it disappears as soon as the focus leaves the size controls,
;      FreeFileSync loses the focus or the unit list is opened (the bar would
;      cover it). The bar never takes the focus
;      away from FreeFileSync (WS_EX_NOACTIVATE).
;    * The field only takes whole numbers, so every button result is written as
;      a whole number: when the result has decimals in the current unit, the
;      unit goes down until the number is whole (1 MB /2 → 512 KB). A result
;      that is not a whole number of bytes is not possible, so the button has
;      no effect. The fraction buttons are the exception (see below).
;    * Bar contents:
;        ▲ / ▼  move the value one unit up (Byte → KB → MB) or down, keeping
;               exactly the same size, only when the new number is whole;
;               otherwise the button has no effect (1536 KB ▲ → nothing,
;               2048 KB ▲ → 2 MB, 2 MB ▼ → 2048 KB).
;        -10 -1 +1 +10   (whole values in aDeltaButtons, settings below)
;               add to or subtract from the number in the current unit
;               (10 MB +1 → 11 MB); no effect when the result would be
;               negative.
;        -0.25 -0.1 +0.1 +0.25   (fractions in aDeltaButtons)
;               work in the next larger unit, since the FreeFileSync field has
;               no decimals: with KB chosen, +0.1 means +0.1 MB; with Byte,
;               +0.1 KB; with MB, +0.1 GB (even though GB is not in the list).
;               The unit chosen in the list never changes. The value moves to the next multiple of
;               the fraction in that larger unit (the next tenth or quarter,
;               not just "plus 0.1"), and is written as the nearest whole
;               number in the field: 512 KB (0.5 MB) +0.1 → 614 KB (0.6 MB,
;               614.4 KB), +0.1 again → 717 KB (0.7 MB), 500 KB +0.1 → 512 KB
;               (0.5 MB), 1946 KB +0.1 → 2048 KB (2 MB), 1 MB +0.1 → 102 MB
;               (0.1 GB). A value within half a unit of a multiple counts as
;               that multiple, so the rounding never makes a step skip or
;               repeat.
;        /2 x2  halve or double the value (3 MB /2 → 1536 KB).
;        ⇄      exchanges the two size limits: number and unit of the
;               minimum go to the maximum and vice versa, "(None)" included
;               (0 Byte / 1 MB → 1 MB / 0 Byte). Always enabled. Handy to walk
;               through size ranges: run 0 Byte-1 MB, ⇄, set the maximum to
;               5 MB, run 1 MB-5 MB, ⇄, and so on. No effect when a number
;               cannot be read.
;        info   the value in the next larger unit (≈ 0.6 MB, "=" when exact)
;               and the size in bytes, or "no limit" when the unit is "(None)".
;      No button acts on a limit set to "(None)" or on an unreadable field, nor
;      when the number would exceed iMaxFieldNumber.
;    * Units are binary (1 KB = 1024 bytes), like FreeFileSync.
;
;  Finding the fields (settings below):
;    * The ClassNN of the size fields changes between FreeFileSync windows
;      (Edit6/Edit7, Edit8/Edit9, Edit9/Edit10...), but the unit lists are
;      always ComboBox1 (minimum) and ComboBox2 (maximum), each one right AFTER
;      its size field in the tab order and right BELOW it on screen. So the
;      unit lists are the anchors and the Edit ClassNN is never used:
;        1. tab order: the size field is the Edit just before the list among
;           its sibling controls (the tab order of a dialog), skipping the
;           spin arrows (msctls_updown32) and controls without a tab stop;
;        2. position, when the tab order gives no visible Edit: the visible
;           Edit right above the list (overlapping it horizontally, at most
;           iMaxEditGap px above it; the closest one wins).
;    * Automatic fallback, when ComboBox1/ComboBox2 are missing or are not unit
;      lists: the unit lists are the visible combo boxes whose items include
;      "KB" and "MB"; the field of each is found the same way (Edit right
;      above). The first pair (top to bottom, then left to right) is the
;      minimum, the second the maximum.
;    * The unit of each item is taken from its text (KB, MB, GB...; the plain
;      item just before "KB" is Byte; anything else, like "(None)", means no
;      limit), so it does not depend on the language of FreeFileSync.
;    * Hidden controls (other pages of the dialog) are ignored. The detection
;      is kept per window and redone when one of its controls disappears or is
;      hidden, or when the focus is in an Edit / combo box that is not one of
;      the detected ones (at most once a second).
;    * Diagnosis: with a FreeFileSync window active, press Ctrl+Alt+F12
;      (sDiagnoseHotkey). A window lists the window, the Edit / ComboBox /
;      spin controls with ClassNN, position and items, and what the script
;      detected; the text is also copied to the clipboard.
;
;  Changes:
;    1.2.5 - the tray icon hides 15 seconds after FreeFileSync loses the focus (it was
;            30); the time is CTray.iAfterMs.
;    1.2.4 - the tray icon hides itself while FreeFileSync is not in use (see
;            "How it works"); "Always show tray icon" in the tray menu turns
;            that off. Starting the script again replaces the running one even
;            when that one is elevated, and shows the icon for 1 minute.
;    1.2.3 - "Start with Windows" in the tray menu: creates or deletes
;            a shortcut with a fixed name, FreeFileSyncSizeButtons.lnk, in
;            the user's Startup folder. A shortcut to another version or
;            folder of this script is recognized; the item then shows
;            which one it starts and a click makes it start this one.
;            The script still asks for administrator rights (UAC) each time
;            it starts, so also at each Windows logon.
;    1.2.2 - always compiled on the AutoHotkey v2 Unicode 64-bit base:
;            ;@Ahk2Exe-Base ..\v2\AutoHotkey64.exe (path relative to Ahk2Exe's
;            own folder, i.e. <AutoHotkey>\Compiler\). The compiler's saved
;            default base can stay on a v1 base for v1 scripts; no need to
;            change it in the Ahk2Exe window before compiling this one.
;    1.2.1 - ⇄ always enabled and a plain exchange of the two limits (number
;            and unit), also when both are set; it used to be enabled only
;            while exactly one limit was set, moving it to the other one.
;    1.2.0 - size fields found from ComboBox1 / ComboBox2 (unit lists, stable
;            ClassNN): each field is the Edit just before its list in the tab
;            order or, failing that, the visible Edit right above it. The
;            fixed Edit8 / Edit9 settings were removed (FreeFileSync numbers
;            the fields differently in each window: Edit6/Edit7, Edit8/Edit9,
;            Edit9/Edit10), hidden controls
;            are ignored and the detection is redone when the focus is in an
;            Edit / combo box that is not a detected one. The diagnosis says
;            how the fields were found.
;    1.1.2 - own icon, FreeFileSyncSizeButtons.ico (white ▲ ▼ and swap arrows on a green
;            square): tray icon when the .ico is next to the script, embedded by
;            Ahk2Exe when compiling (;@Ahk2Exe-SetMainIcon). Drawn by archive/make_icon.py.
;    1.1.1 - fraction buttons keep the unit of the field: with MB, the fraction
;            is taken in GB (1 MB +0.1 → 102 MB) instead of writing the result
;            in KB; the info shows ≈ GB for MB values.
;    1.1.0 - fraction buttons -0.25 -0.1 +0.1 +0.25 work in the next larger
;            unit, going to the next tenth/quarter and rounding to a whole
;            number in the field; ±0.1 back in the bar; the info shows the
;            value in the next larger unit.
;    1.0.1 - the bar is shown below the unit list of the field being edited
;            (it was above the field); hidden while that list is open.
;    1.0.0 - first version, based on FastCopySizeButtons 1.3.0: ▲ ▼, -10 -1
;            -0.25 +0.25 +1 +10, /2 x2, ⇄ and the byte count, above the
;            FreeFileSync size fields, using the unit list below each field.
; =============================================================================

; ----------------------------------------------------------------------------- settings
sLanguage := "en"                 ; "en" or "pt" (bar texts and messages)
sNumberStyle := "us"              ; numbers shown: "us" 1,234 / "eu" 1.234
lRunAsAdmin := true               ; restart elevated through UAC at start (needed for an elevated FreeFileSync)
aFfsWindows := ["ahk_exe FreeFileSync_x64.exe", "ahk_exe FreeFileSync_Win32.exe"
    , "ahk_exe FreeFileSync_ARM64.exe", "ahk_exe FreeFileSync.exe"]   ; FreeFileSync windows (Window Spy)
; anchors (Window Spy ClassNN, "Synchronization Settings" dialog, ahk_class #32770): the unit lists, whose
; ClassNN does not change; each size field is the visible Edit right above its list (its ClassNN varies).
; Tried first; automatic detection when they are not found or are not unit lists; both empty = automatic only
sMinUnitClassNN := "ComboBox1"    ; unit list below the minimum size field
sMaxUnitClassNN := "ComboBox2"    ; unit list below the maximum size field
iMaxEditGap := 80                 ; largest distance (px) between a size field and the unit list below it
aDeltaButtons := [-1000, -100, -25, -10, 10, 25, 100, 1000]   ; ± buttons, in hundredths (-1000 = "-10", 25 = "+0.25");
                                  ; fractions (below 1) act in the next larger unit (foFractionValue)
iMaxFieldNumber := 2147483647     ; largest number written in a size field
sDiagnoseHotkey := "^!F12"        ; lists the controls of the active FreeFileSync window ("" = off)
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
    "writeFailed", ["Could not change the FreeFileSync field. If FreeFileSync runs as administrator, run this script as administrator too."
        , "Não foi possível alterar o campo do FreeFileSync. Se o FreeFileSync roda como administrador, rode este script como administrador também."],
    "trayAlways", ["&Always show tray icon", "&Manter ícone sempre visível"],
    "errSaveSetting", ["Could not save this choice; it is valid only until the script is closed:`n{}`n`n{}"
        , "Não consegui salvar esta escolha; ela vale só até o script ser fechado:`n{}`n`n{}"],
    "errRunning", ["The copy already running did not close. Close it and start this one again."
        , "A cópia que já está rodando não fechou. Feche-a e inicie esta de novo."],
    "trayTip", ["FreeFileSync size buttons", "Botões de tamanho do FreeFileSync"],
    "diagTitle", ["FreeFileSync size buttons - controls", "Botões de tamanho do FreeFileSync - controles"],
    "diagNoWindow", ["The active window is not a FreeFileSync window.", "A janela ativa não é uma janela do FreeFileSync."],
    "diagCopied", ["(copied to the clipboard)", "(copiado para a área de transferência)"],
    "diagFound", ["Detected: minimum {} + {}, maximum {} + {} ({})", "Detectado: mínimo {} + {}, máximo {} + {} ({})"],
    "diagByAnchor", ["Edit before {} / {} in the tab order", "Edit antes de {} / {} na ordem de tabulação"],
    "diagByPosition", ["Edit right above {} / {}", "Edit logo acima de {} / {}"],
    "diagByScan", ["automatic: combo boxes with KB and MB", "automático: combos com KB e MB"],
    "diagNotFound", ["Size fields NOT detected in this window.", "Campos de tamanho NÃO detectados nesta janela."],
    "close", ["Close", "Fechar"]
)

; ----------------------------------------------------------------------------- window group
for sCriteria in aFfsWindows
    GroupAdd("FreeFileSync", sCriteria)

; ===========================================================================
;  CStartup — "Start with Windows": shortcut in the user's Startup folder
; ===========================================================================
; The shortcut has a fixed name, <name>.lnk. One already there is recognized by that name or by the
; script it starts (<name>-*.ahk / .exe), whatever its version or folder, even when that file is gone.
; Nothing is changed by itself: only a click creates, re-points or deletes it.
class CStartup {
    static sName := "FreeFileSyncSizeButtons", sFolder := A_Startup, sOther := ""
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
    static iStartMs := 60000, iAfterMs := 15000   ; how long the icon stays: after the start, after FreeFileSync loses the focus
    static lActive := false, iShowUntil := 0      ; FreeFileSync active now; A_TickCount until when the icon stays without it
    static sFile := A_ScriptDir "\FreeFileSyncSizeButtons.ini", lAlways := false   ; "Always show tray icon", kept in the file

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

    ; Tells whether a FreeFileSync window is the active one; called on every focus check, acts only on a change.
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
        CInstance.iMessage := DllCall("RegisterWindowMessageW", "WStr", "FreeFileSyncSizeButtons.Quit", "UInt")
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
        hMutex := DllCall("CreateMutexW", "Ptr", 0, "Int", 0, "WStr", "Local\FreeFileSyncSizeButtons", "Ptr")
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
; oActive: field under the bar; mFields: per window handle, {oMin, oMax, iTick} of the last detection
; (oMin/oMax 0 when not found; a failed detection is retried after 1 s)
oState := {oMin: 0, oMax: 0, oActive: 0, mFields: Map(), lShown: false, sPosition: "", sInfoSource: ""}

oBar := Gui("+AlwaysOnTop -Caption +ToolWindow +Border +E0x08000000")   ; WS_EX_NOACTIVATE: never takes the focus
oBar.MarginX := 3, oBar.MarginY := 2
oBar.SetFont("s9", "Segoe UI")
oUi := {}
oUi.btnUp := oBar.AddButton("x3 y2 w22 h23", "▲")
oUi.btnDown := oBar.AddButton("x+1 yp w22 h23", "▼")
; "-10" ... "+10": value added to the number, in hundredths (foAddedValue)
for iButtonIndex, iDeltaHundredths in aDeltaButtons {
    sLabel := (iDeltaHundredths > 0 ? "+" : "-") fsHundredthsText(Abs(iDeltaHundredths))
    oButton := oBar.AddButton((iButtonIndex = 1 ? "x+8" : "x+1") " yp w" (StrLen(sLabel) * 6 + 14) " h23", sLabel)
    oButton.OnEvent("Click", fAddClick.Bind(iDeltaHundredths))
}
oUi.btnHalf := oBar.AddButton("x+8 yp w28 h23", "/2")
oUi.btnDouble := oBar.AddButton("x+1 yp w28 h23", "x2")
oUi.btnSwap := oBar.AddButton("x+8 yp w30 h23", "⇄")
oUi.btnSwap.SetFont("s12 bold")
oUi.txtInfo := oBar.AddText("x+8 yp+5 w250")
oUi.btnUp.OnEvent("Click", (*) => fChangeActiveField(foSteppedValue, 1))
oUi.btnDown.OnEvent("Click", (*) => fChangeActiveField(foSteppedValue, -1))
oUi.btnHalf.OnEvent("Click", (*) => fChangeActiveField(foScaledValue, 1, 2))
oUi.btnDouble.OnEvent("Click", (*) => fChangeActiveField(foScaledValue, 2, 1))
oUi.btnSwap.OnEvent("Click", fSwapFields)
oBar.Show("Hide AutoSize")

; icon (tray): FreeFileSyncSizeButtons.ico in the same folder as the script (the .exe carries its own)
if (!A_IsCompiled && FileExist(A_ScriptDir "\FreeFileSyncSizeButtons.ico"))
    TraySetIcon(A_ScriptDir "\FreeFileSyncSizeButtons.ico")
A_IconTip := fsLoc("trayTip")
; "Start with Windows" and "Always show tray icon" above the standard items of the tray menu
CStartupMenu.fAdd(A_TrayMenu, "1&")
CTray.fSetup(A_TrayMenu, "2&")
A_TrayMenu.Insert("3&")   ; separator
if (sDiagnoseHotkey != "")
    Hotkey(sDiagnoseHotkey, fDiagnose)
Persistent()
SetTimer(fOnTimer, iPollMs)

; ----------------------------------------------------------------------------- functions
; Returns a text in the selected language; each "{}" is replaced by the next parameter.
;   psKey - key in mTexts; paParams - values for the "{}" placeholders.
fsLoc(psKey, paParams*) {
    sText := mTexts[psKey][sLanguage = "pt" ? 2 : 1]
    for xParam in paParams
        sText := StrReplace(sText, "{}", xParam, , , 1)
    return sText
}

; Timer: shows the bar below the unit list of the focused FreeFileSync size field (or of the focused unit
; list), keeping it in place and up to date, or hides it.
fOnTimer() {
    oActive := 0, oFields := 0
    wWindow := WinActive("ahk_group FreeFileSync")
    CTray.fSetActive(wWindow != 0)
    if wWindow {
        wFocus := 0
        try wFocus := ControlGetFocus(wWindow)
        sFocusClass := wFocus ? fsClassName(wFocus) : ""
        if (sFocusClass = "Edit" || sFocusClass = "ComboBox") {
            oFields := foWindowFields(wWindow)
            oActive := foFocusedField(oFields, wFocus)
            ; focus in another Edit / combo box: the detection may be stale (layout or page changed), redone
            ; at most once a second
            if (!oActive && A_TickCount - oState.mFields[wWindow].iTick >= 1000) {
                oFields := foWindowFields(wWindow, true)
                oActive := foFocusedField(oFields, wFocus)
            }
        }
    }
    if !oActive
        return fHideBar()
    try {
        if SendMessage(0x157, 0, 0, oActive.wUnit)   ; CB_GETDROPPEDSTATE: unit list open, the bar would cover it
            return fHideBar()
    }
    oState.oMin := oFields.oMin, oState.oMax := oFields.oMax, oState.oActive := oActive

    oMinValue := foReadField(oFields.oMin), oMaxValue := foReadField(oFields.oMax)
    oValue := oActive = oFields.oMin ? oMinValue : oMaxValue
    sInfoSource := sNumberStyle "|" oValue.lOk "|" oValue.iNumber "|" oValue.iUnit
    if (sInfoSource != oState.sInfoSource)
        oState.sInfoSource := sInfoSource, oUi.txtInfo.Value := fsInfoText(oValue, oActive)

    oRect := Buffer(16)
    DllCall("GetWindowRect", "Ptr", oActive.wUnit, "Ptr", oRect)
    sPosition := "x" NumGet(oRect, 0, "Int") " y" (NumGet(oRect, 12, "Int") + 1)
    if (!oState.lShown || sPosition != oState.sPosition) {
        oBar.Show("NoActivate " sPosition)
        oState.lShown := true, oState.sPosition := sPosition
    }
}

; Returns the size field ({wEdit, wUnit, aUnits}) whose number field or unit list has the focus, or 0.
;   poFields - {oMin, oMax} or 0; pwFocus - focused control.
foFocusedField(poFields, pwFocus) {
    if !poFields
        return 0
    return (pwFocus = poFields.oMin.wEdit || pwFocus = poFields.oMin.wUnit) ? poFields.oMin
         : (pwFocus = poFields.oMax.wEdit || pwFocus = poFields.oMax.wUnit) ? poFields.oMax : 0
}

; Hides the floating bar (if shown) and forgets the field under it.
fHideBar() {
    oState.oActive := 0
    if oState.lShown {
        oBar.Hide()
        oState.lShown := false
    }
}

; Returns the size fields of a FreeFileSync window, {oMin, oMax} (each {wEdit, wUnit, aUnits}), or 0 when
; the window does not have them. The result is kept per window while its controls exist and are visible; a
; failed search is repeated at most once a second.
;   pwWindow - FreeFileSync window handle; plForce - true: searches again, ignoring the kept result.
foWindowFields(pwWindow, plForce := false) {
    if (!plForce && oState.mFields.Has(pwWindow)) {
        oCached := oState.mFields[pwWindow]
        if oCached.oMin {
            if (flFieldAlive(oCached.oMin) && flFieldAlive(oCached.oMax))
                return oCached
        } else if (A_TickCount - oCached.iTick < 1000)
            return 0
    }
    ; forgets windows that no longer exist
    for wKnown in [oState.mFields*]
        if !DllCall("IsWindow", "Ptr", wKnown)
            oState.mFields.Delete(wKnown)
    oFields := foFindFields(pwWindow)
    oState.mFields[pwWindow] := oFields ? {oMin: oFields.oMin, oMax: oFields.oMax, sMethod: oFields.sMethod, iTick: A_TickCount}
                                        : {oMin: 0, oMax: 0, sMethod: "", iTick: A_TickCount}
    return oFields
}

; Tells whether the controls of a size field still exist and are visible.
;   poField - {wEdit, wUnit, aUnits}.
flFieldAlive(poField) => DllCall("IsWindowVisible", "Ptr", poField.wEdit) && DllCall("IsWindowVisible", "Ptr", poField.wUnit)

; Finds the two size fields of a window. First by the anchors, the unit lists sMinUnitClassNN /
; sMaxUnitClassNN (ComboBox1 / ComboBox2): each field is the Edit just before its list in the tab order
; ("anchor"), or else the visible Edit right above it ("position"). Otherwise automatically: the unit lists
; are the visible combo boxes with KB and MB items, each field the Edit right above its list ("scan").
; Returns {oMin, oMax, sMethod} or 0.
;   pwWindow - window handle.
foFindFields(pwWindow) {
    aEdits := faVisibleEdits(pwWindow)
    if (sMinUnitClassNN != "" && sMaxUnitClassNN != "") {
        wMinUnit := 0, wMaxUnit := 0
        try wMinUnit := ControlGetHwnd(sMinUnitClassNN, pwWindow)
        try wMaxUnit := ControlGetHwnd(sMaxUnitClassNN, pwWindow)
        oMin := foFieldOfList(wMinUnit, aEdits, true)
        oMax := foFieldOfList(wMaxUnit, aEdits, true)
        if (oMin && oMax && oMin.wEdit != oMax.wEdit)
            return {oMin: oMin, oMax: oMax, sMethod: oMin.lByTab && oMax.lByTab ? "anchor" : "position"}
    }
    aPairs := faDetectPairs(pwWindow, aEdits)
    return aPairs.Length = 2 ? {oMin: aPairs[1], oMax: aPairs[2], sMethod: "scan"} : 0
}

; Returns the visible Edit controls of a window, each {wEdit, oRect} (screen coordinates). Edits on hidden
; pages of the dialog are left out, so they cannot be taken for a size field.
;   pwWindow - window handle.
faVisibleEdits(pwWindow) {
    aEdits := []
    try aControls := WinGetControlsHwnd(pwWindow)
    catch
        return aEdits
    for wControl in aControls
        if (fsClassName(wControl) = "Edit" && DllCall("IsWindowVisible", "Ptr", wControl))
            aEdits.Push({wEdit: wControl, oRect: foWindowRect(wControl)})
    return aEdits
}

; Builds the size field of a unit list: the list must be visible and a unit list; the field is the Edit
; just before it in the tab order (foEditBefore, when plTabOrder) or else the Edit right above it
; (foEditAbove). Returns {wEdit, wUnit, aUnits, iTop, iLeft, lByTab} or 0.
;   pwUnit - unit list (combo box) handle, 0 = none; paEdits - faVisibleEdits result;
;   plTabOrder - true: tries the tab order first.
foFieldOfList(pwUnit, paEdits, plTabOrder := false) {
    if (!pwUnit || !DllCall("IsWindowVisible", "Ptr", pwUnit))
        return 0
    aUnits := faUnitList(pwUnit)
    if !aUnits
        return 0
    wEdit := plTabOrder ? fwEditBefore(pwUnit) : 0
    if wEdit {
        oRect := foWindowRect(wEdit)
        return {wEdit: wEdit, wUnit: pwUnit, aUnits: aUnits, iTop: oRect.iTop, iLeft: oRect.iLeft, lByTab: true}
    }
    oEdit := foEditAbove(foWindowRect(pwUnit), paEdits)
    return oEdit ? {wEdit: oEdit.wEdit, wUnit: pwUnit, aUnits: aUnits, iTop: oEdit.oRect.iTop
        , iLeft: oEdit.oRect.iLeft, lByTab: false} : 0
}

; Returns the visible Edit just before a control in the tab order (the order of its sibling controls), or 0.
; Going back from the control, the spin arrows (msctls_updown32) and controls without WS_TABSTOP are skipped;
; any other control (or more than 4 skipped) stops the search.
;   pwControl - control handle (the unit list).
fwEditBefore(pwControl) {
    wSibling := pwControl
    loop 5 {
        wSibling := DllCall("GetWindow", "Ptr", wSibling, "UInt", 3, "Ptr")   ; GW_HWNDPREV
        if !wSibling
            return 0
        sClass := fsClassName(wSibling)
        if (sClass = "Edit")
            return DllCall("IsWindowVisible", "Ptr", wSibling) ? wSibling : 0
        lTabStop := DllCall("GetWindowLongPtr", "Ptr", wSibling, "Int", -16, "Ptr") & 0x10000   ; GWL_STYLE, WS_TABSTOP
        if (sClass != "msctls_updown32" && lTabStop)
            return 0
    }
    return 0
}

; Returns the Edit ({wEdit, oRect}) placed right above a control: it overlaps the control horizontally and
; its bottom edge is at most iMaxEditGap px above the control's top (2 px of overlap allowed). The closest
; one wins; on a tie, the one that overlaps the control the most horizontally. Returns 0 when there is none.
;   poRect - control rectangle {iLeft, iTop, iRight, iBottom}; paEdits - faVisibleEdits result.
foEditAbove(poRect, paEdits) {
    oBest := 0, iBestGap := iMaxEditGap + 1, iBestOverlap := 0
    for oEdit in paEdits {
        iOverlap := Min(oEdit.oRect.iRight, poRect.iRight) - Max(oEdit.oRect.iLeft, poRect.iLeft)
        iGap := poRect.iTop - oEdit.oRect.iBottom
        if (iOverlap <= 0 || iGap < -2 || iGap > iMaxEditGap)
            continue
        if (iGap < iBestGap || (iGap = iBestGap && iOverlap > iBestOverlap))
            oBest := oEdit, iBestGap := iGap, iBestOverlap := iOverlap
    }
    return oBest
}

; Automatic detection: returns the size fields found in a window, in reading order (top to bottom, then
; left to right), each {wEdit, wUnit, aUnits, iTop, iLeft}.
;   pwWindow - window handle; paEdits - faVisibleEdits result.
faDetectPairs(pwWindow, paEdits) {
    aPairs := []
    try aControls := WinGetControlsHwnd(pwWindow)
    catch
        return aPairs
    for wControl in aControls {
        if (fsClassName(wControl) != "ComboBox")
            continue
        oField := foFieldOfList(wControl, paEdits)
        if oField
            aPairs.Push(oField)
    }
    ; reading order (rows within 8 px count as the same row): the first is the minimum
    loop aPairs.Length - 1 {
        loop aPairs.Length - A_Index {
            oA := aPairs[A_Index], oB := aPairs[A_Index + 1]
            if (Abs(oA.iTop - oB.iTop) > 8 ? oA.iTop > oB.iTop : oA.iLeft > oB.iLeft)
                aPairs[A_Index] := oB, aPairs[A_Index + 1] := oA
        }
    }
    return aPairs
}

; Reads the items of a combo box and returns, per item (1-based), its unit: 0 Byte, 1 KB, 2 MB, 3 GB,
; 4 TB, -1 none ("(None)" or anything else). The plain item right before "KB" is Byte. Returns 0 when the
; list does not have both KB and MB, i.e. it is not a unit list.
;   pwCombo - combo box handle.
faUnitList(pwCombo) {
    try aItems := ControlGetItems(pwCombo)
    catch
        return 0
    if (aItems.Length < 2 || aItems.Length > 8)
        return 0
    aUnits := []
    for sItem in aItems
        aUnits.Push(RegExMatch(Trim(sItem), "i)^([kmgt])i?b$", &oMatch) ? InStr("kmgt", oMatch[1]) : -1)
    iKbIndex := 0, lHasMb := false
    for iIndex, iUnit in aUnits
        iKbIndex := iUnit = 1 ? iIndex : iKbIndex, lHasMb := lHasMb || iUnit = 2
    if (!iKbIndex || !lHasMb)
        return 0
    if (iKbIndex > 1 && !InStr(aItems[iKbIndex - 1], "("))   ; "(None)"-like items are not Byte
        aUnits[iKbIndex - 1] := 0
    return aUnits
}

; Returns {iLeft, iTop, iRight, iBottom} of a window or control in screen coordinates.
;   pwHandle - window/control handle.
foWindowRect(pwHandle) {
    oRect := Buffer(16, 0)
    DllCall("GetWindowRect", "Ptr", pwHandle, "Ptr", oRect)
    return {iLeft: NumGet(oRect, 0, "Int"), iTop: NumGet(oRect, 4, "Int")
        , iRight: NumGet(oRect, 8, "Int"), iBottom: NumGet(oRect, 12, "Int")}
}

; Returns the window class name of a window or control.
;   pwHandle - window/control handle.
fsClassName(pwHandle) {
    oBuffer := Buffer(512)
    DllCall("GetClassName", "Ptr", pwHandle, "Ptr", oBuffer, "Int", 256)
    return StrGet(oBuffer)
}

; Reads a size field. Returns {lOk, iNumber, iUnit}: iUnit -1 = no limit ("(None)"), 0 Byte, 1 KB...;
; lOk false when the number cannot be read (with a unit set).
;   poField - {wEdit, wUnit, aUnits}.
foReadField(poField) {
    iIndex := 0, sText := ""
    try iIndex := ControlGetIndex(poField.wUnit)
    try sText := ControlGetText(poField.wEdit)
    iUnit := (iIndex >= 1 && iIndex <= poField.aUnits.Length) ? poField.aUnits[iIndex] : -1
    if (iUnit < 0)
        return {lOk: true, iNumber: 0, iUnit: -1}
    ; whole number; thousands separators of the selected format accepted
    sDigits := RegExReplace(Trim(sText), sNumberStyle = "us" ? "," : "\.")
    if !RegExMatch(sDigits, "^\d{1,15}$")
        return {lOk: false, iNumber: 0, iUnit: iUnit}
    return {lOk: true, iNumber: Integer(sDigits), iUnit: iUnit}
}

; Writes a value into a size field: the number into the field and the unit into the list (the list change
; is notified to FreeFileSync like a user choice). Shows a tooltip and returns false when the field did not
; change (typically FreeFileSync elevated and this script not).
;   poField - {wEdit, wUnit, aUnits}; poValue - {iNumber, iUnit} (iUnit -1 = no limit).
flWriteField(poField, poValue) {
    iIndex := 0
    for iItem, iUnit in poField.aUnits
        if (iUnit = poValue.iUnit) {
            iIndex := iItem
            break
        }
    if !iIndex
        return false
    lOk := true
    if (poValue.iUnit >= 0) {
        sText := String(poValue.iNumber)
        try ControlSetText(sText, poField.wEdit)
        sRead := ""
        try sRead := ControlGetText(poField.wEdit)
        lOk := sRead = sText
    }
    iCurrent := 0
    try iCurrent := ControlGetIndex(poField.wUnit)
    if (lOk && iCurrent != iIndex) {
        try ControlChooseIndex(iIndex, poField.wUnit)
        try lOk := ControlGetIndex(poField.wUnit) = iIndex
        catch
            lOk := false
    }
    if !lOk {
        ToolTip(fsLoc("writeFailed"))
        SetTimer(() => ToolTip(), -5000)
        return false
    }
    if (poValue.iUnit >= 0 && poField.wEdit = fwFocusedControl()) {
        iLength := StrLen(String(poValue.iNumber))
        try SendMessage(0xB1, iLength, iLength, poField.wEdit)   ; EM_SETSEL: caret at the end
    }
    oState.sInfoSource := ""                                     ; refreshes the info text on the next tick
    return true
}

; Returns the control with the keyboard focus in the active window (0 when unknown).
fwFocusedControl() {
    try return ControlGetFocus("A")
    return 0
}

; Bar buttons (except ⇄): replaces the value of the focused size field by the result of a value function;
; nothing happens when the function returns 0 or the limit is "(None)".
;   pfnChange - foSteppedValue, foAddedValue or foScaledValue; paParams - its parameters after the value.
fChangeActiveField(pfnChange, paParams*) {
    oField := oState.oActive
    if !oField
        return
    oValue := foReadField(oField)
    if (!oValue.lOk || oValue.iUnit < 0)
        return
    oNewValue := pfnChange(oField, oValue, paParams*)
    if oNewValue
        flWriteField(oField, oNewValue)
}

; "-10" ... "+10" buttons: adds a value to the number of the focused size field (foAddedValue).
;   piDeltaHundredths - value added, in hundredths; paIgnored - Click event parameters.
fAddClick(piDeltaHundredths, paIgnored*) => fChangeActiveField(foAddedValue, piDeltaHundredths)

; "⇄" button: exchanges the two size limits, number and unit ("(None)" included): the minimum gets the
; value of the maximum and the maximum the value of the minimum. Nothing changes when a number cannot be
; read or a unit is missing from the other list.
fSwapFields(*) {
    oMin := oState.oMin, oMax := oState.oMax
    if (!oMin || !oMax)
        return
    oMinValue := foReadField(oMin), oMaxValue := foReadField(oMax)
    if (!oMinValue.lOk || !oMaxValue.lOk || !flHasUnit(oMin, oMaxValue.iUnit) || !flHasUnit(oMax, oMinValue.iUnit))
        return
    if flWriteField(oMax, oMinValue)
        flWriteField(oMin, oMaxValue)
}

; Tells whether the unit list of a field has a unit (-1 = "(None)").
;   poField - {wEdit, wUnit, aUnits}; piUnit - unit.
flHasUnit(poField, piUnit) {
    for iUnit in poField.aUnits
        if (iUnit = piUnit)
            return true
    return false
}

; Returns the value as a whole number for a number in hundredths in a unit: the same unit when the number
; is whole, otherwise the first lower unit where it is (1.5 MB → 1536 KB). Returns 0 when it is not a whole
; number of bytes, the unit is not in the list or the number exceeds iMaxFieldNumber.
;   poField - {wEdit, wUnit, aUnits}; piNumerator, piDivisor - the number in hundredths is
;   piNumerator / piDivisor (a fraction, so halves stay exact); piUnit - 0 Byte, 1 KB...
foWholeValue(poField, piNumerator, piDivisor, piUnit) {
    if (piNumerator < 0)
        return 0
    loop {
        if !Mod(piNumerator, piDivisor * 100) {
            iNumber := piNumerator // (piDivisor * 100)
            return (iNumber <= iMaxFieldNumber && flHasUnit(poField, piUnit)) ? {iNumber: iNumber, iUnit: piUnit} : 0
        }
        if (piUnit = 0 || piNumerator > 0x7FFFFFFFFFFFF)
            return 0
        piNumerator *= 1024, piUnit--
    }
}

; ▲ / ▼: the same size one unit up or down, when the number stays whole: 2048 KB ▲ 2 MB, 2 MB ▼ 2048 KB,
; 1536 KB ▲ nothing.
;   poField - size field; poValue - {iNumber, iUnit}; piDirection - +1 or -1.
foSteppedValue(poField, poValue, piDirection) {
    if (piDirection > 0) {
        if Mod(poValue.iNumber, 1024)
            return 0
        oNew := {iNumber: poValue.iNumber // 1024, iUnit: poValue.iUnit + 1}
    } else
        oNew := {iNumber: poValue.iNumber * 1024, iUnit: poValue.iUnit - 1}
    return (oNew.iUnit >= 0 && oNew.iNumber <= iMaxFieldNumber && flHasUnit(poField, oNew.iUnit)) ? oNew : 0
}

; ± buttons: whole values add to the number in the current unit (10 MB +1 11 MB); fractions go to the next
; multiple of the fraction in the next larger unit (foFractionValue).
;   poField - size field; poValue - {iNumber, iUnit}; piDeltaHundredths - value added, in hundredths.
foAddedValue(poField, poValue, piDeltaHundredths) {
    if (Abs(piDeltaHundredths) < 100)
        return foFractionValue(poField, poValue, piDeltaHundredths)
    return foWholeValue(poField, poValue.iNumber * 100 + piDeltaHundredths, 1, poValue.iUnit)
}

; Fraction buttons (±0.1, ±0.25...): the field has no decimals, so the fraction is taken in the next larger
; unit (KB field: +0.1 MB). The value moves to the next multiple of the fraction in that unit, up or down,
; and is written as the nearest whole number in the field: 512 KB +0.1 614 KB (0.6 MB = 614.4 KB), 614 KB
; +0.1 717 KB, 500 KB +0.1 512 KB. A value within half a field unit of a multiple counts as that multiple.
; The unit of the field never changes; with MB the larger unit is GB even if the list does not have it
; (1 MB +0.1 102 MB). Returns {iNumber, iUnit} or 0 (nothing to do: below zero, number too large).
;   poField - size field; poValue - {iNumber, iUnit}; piDeltaHundredths - the fraction, in hundredths.
foFractionValue(poField, poValue, piDeltaHundredths) {
    iUnit := poValue.iUnit, iNumber := poValue.iNumber
    fStep := Abs(piDeltaHundredths) * 1024 / 100      ; the fraction of the larger unit, in field units
    fMultiples := iNumber / fStep
    iNearest := Round(fMultiples)
    lOnMultiple := Abs(iNumber - iNearest * fStep) < 0.5 + 1e-9
    if (piDeltaHundredths > 0)
        iTarget := lOnMultiple ? iNearest + 1 : Floor(fMultiples) + 1
    else
        iTarget := lOnMultiple ? iNearest - 1 : Ceil(fMultiples) - 1
    if (iTarget < 0)
        return 0
    iNewNumber := Round(iTarget * fStep)
    if (iNewNumber > iMaxFieldNumber)
        return 0
    if (iNewNumber = poValue.iNumber && iUnit = poValue.iUnit)
        return 0
    return {iNumber: iNewNumber, iUnit: iUnit}
}

; /2 and x2: the value multiplied by piMultiplier/piDivisor, going down a unit when the result has
; decimals: 3 MB /2 1536 KB.
;   poField - size field; poValue - {iNumber, iUnit}; piMultiplier, piDivisor - the factor.
foScaledValue(poField, poValue, piMultiplier, piDivisor)
    => foWholeValue(poField, poValue.iNumber * 100 * piMultiplier, piDivisor, poValue.iUnit)

; Returns a button label for a number in hundredths: "10", "1", "0.25" (decimal mark of the number format).
;   piHundredths - the number in hundredths.
fsHundredthsText(piHundredths) {
    sNumber := String(piHundredths // 100)
    iFraction := Mod(piHundredths, 100)
    if iFraction
        sNumber .= (sNumberStyle = "eu" ? "," : ".") RTrim(Format("{:02}", iFraction), "0")
    return sNumber
}

; Returns the info text of the bar for a field value: "no limit", "invalid size" or the value in the next
; larger unit ("≈ 0.6 MB", "= 2 MB" when exact, up to 2 decimals) and the size in bytes.
;   poValue - {lOk, iNumber, iUnit}; poField - size field (its unit list).
fsInfoText(poValue, poField) {
    if (poValue.iUnit < 0)
        return fsLoc("noLimit")
    if !poValue.lOk
        return fsLoc("invalid")
    sInfo := fsLoc("bytes", fsFormatNumber(poValue.iNumber * (1024 ** poValue.iUnit)))
    if (poValue.iUnit < 4) {
        aUnitNames := ["KB", "MB", "GB", "TB"]
        fLarger := poValue.iNumber / 1024
        sLarger := RTrim(RTrim(Format("{:.2f}", fLarger), "0"), ".")
        if (sNumberStyle = "eu")
            sLarger := StrReplace(sLarger, ".", ",")
        sInfo := (Round(fLarger, 2) = fLarger ? "= " : "≈ ") sLarger " " aUnitNames[poValue.iUnit + 1] "   " sInfo
    }
    return sInfo
}

; Formats a whole number with the thousands separator of the selected format (US 1,234,567 - EU 1.234.567).
;   piValue - number.
fsFormatNumber(piValue) => RegExReplace(String(piValue), "\d(?=(\d{3})+$)", "$0" (sNumberStyle = "us" ? "," : "."))

; Diagnosis hotkey: lists the window and its Edit, ComboBox and spin (msctls_updown32) controls with
; ClassNN, position, text/items and the detection result, in a window and in the clipboard.
fDiagnose(*) {
    wWindow := WinActive("ahk_group FreeFileSync")
    if !wWindow {
        ToolTip(fsLoc("diagNoWindow"))
        SetTimer(() => ToolTip(), -3000)
        return
    }
    aLines := []
    aLines.Push("Window: " WinGetTitle(wWindow) "  |  ahk_class " WinGetClass(wWindow)
        "  |  ahk_exe " WinGetProcessName(wWindow) "  |  admin script: " (A_IsAdmin ? "yes" : "no"))
    oWindowRect := foWindowRect(wWindow)
    try aControls := WinGetControlsHwnd(wWindow)
    catch
        aControls := []
    for wControl in aControls {
        sClass := fsClassName(wControl)
        if !RegExMatch(sClass, "i)^(Edit|ComboBox|msctls_updown32)$")
            continue
        sClassNN := ""
        try sClassNN := ControlGetClassNN(wControl)
        oRect := foWindowRect(wControl)
        sLine := Format("{:-16} x{} y{} w{} h{}{}", sClassNN
            , oRect.iLeft - oWindowRect.iLeft, oRect.iTop - oWindowRect.iTop
            , oRect.iRight - oRect.iLeft, oRect.iBottom - oRect.iTop
            , DllCall("IsWindowVisible", "Ptr", wControl) ? "" : " (hidden)")
        if (sClass = "ComboBox") {
            sItems := ""
            try for sItem in ControlGetItems(wControl)
                sItems .= (sItems = "" ? "" : " | ") sItem
            iIndex := 0
            try iIndex := ControlGetIndex(wControl)
            sLine .= "  items: " sItems "  (selected " iIndex ")" (faUnitList(wControl) ? "  <- unit list" : "")
        } else if (sClass = "Edit") {
            sText := ""
            try sText := ControlGetText(wControl)
            sLine .= '  text: "' SubStr(sText, 1, 40) '"'
        }
        aLines.Push(sLine)
    }
    if oState.mFields.Has(wWindow)
        oState.mFields.Delete(wWindow)
    oFields := foFindFields(wWindow)
    if oFields
        aLines.Push(fsLoc("diagFound", ControlGetClassNN(oFields.oMin.wEdit), ControlGetClassNN(oFields.oMin.wUnit)
            , ControlGetClassNN(oFields.oMax.wEdit), ControlGetClassNN(oFields.oMax.wUnit)
            , oFields.sMethod = "anchor" ? fsLoc("diagByAnchor", sMinUnitClassNN, sMaxUnitClassNN)
            : oFields.sMethod = "position" ? fsLoc("diagByPosition", sMinUnitClassNN, sMaxUnitClassNN) : fsLoc("diagByScan")))
    else
        aLines.Push(fsLoc("diagNotFound"))
    sReport := ""
    for sLine in aLines
        sReport .= sLine "`r`n"
    A_Clipboard := sReport
    oDiag := Gui("+AlwaysOnTop +Resize", fsLoc("diagTitle"))
    oDiag.SetFont("s9", "Consolas")
    oDiag.AddEdit("w900 r25 ReadOnly", sReport)
    oDiag.SetFont("s9", "Segoe UI")
    oDiag.AddText("xm", fsLoc("diagCopied"))
    oDiag.AddButton("xm w80 Default", fsLoc("close")).OnEvent("Click", (*) => oDiag.Destroy())
    oDiag.OnEvent("Escape", (*) => oDiag.Destroy())
    oDiag.Show()
}
