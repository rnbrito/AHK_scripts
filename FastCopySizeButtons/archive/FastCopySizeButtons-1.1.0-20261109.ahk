#Requires AutoHotkey v2.0
#SingleInstance Force
; =============================================================================
;  FastCopySizeButtons — adds the TimestampSync size-field buttons to the size
;  filter of a running FastCopy, without changing FastCopy's own window.
;
;  Version 1.1.0 — 2026-11-09
;
;  How it works:
;    * Runs in the background (tray icon "FastCopy size buttons"; right-click it
;      to exit). By default it restarts itself as administrator through UAC, so
;      it can also change the fields of a FastCopy that runs elevated (Windows
;      blocks a non-elevated script from writing to an elevated window). If the
;      UAC prompt is declined, it keeps running without elevation, which is
;      enough when FastCopy is not elevated either.
;    * Every 100 ms it checks whether the active window is a FastCopy main
;      window (ahk_class #32770 ahk_exe FastCopy.exe that holds the size
;      fields) and whether the keyboard focus is in its "MinSize" or "MaxSize"
;      field. While it is, a small floating bar is shown right below that field,
;      temporarily covering whatever is there; it disappears as soon as the
;      focus leaves the size fields, FastCopy loses the focus or the field's
;      history list is opened. The bar never takes the focus away from FastCopy
;      (WS_EX_NOACTIVATE), so the caret stays in the field.
;    * Bar contents (same rules as TimestampSync 1.15.2):
;        ▲ / ▼  move the value one multiple up (bytes → k → m → g → t) or down,
;               keeping exactly the same size, only when the result is exact;
;               otherwise the button has no effect. FastCopy only accepts a
;               whole number followed by K, M, G or T (base 1024, no decimals,
;               no thousands separators, no space before the multiple), so by
;               default only whole results are written: 1536m ▲ 1,5g is not
;               possible, 1536m ▼ 1572864k is; 3g ▲ does nothing. With
;               lAllowDecimalOutput the TimestampSync tenths/quarters rule is
;               used instead (only for a FastCopy version that reads decimals).
;               Steps whose number would exceed 2147483647 are refused, since
;               FastCopy reads the number as a 32-bit value.
;        -10 -1 +1 +10  add to or subtract from the number, keeping the multiple
;               (10m +1 → 11m, 1536k -10 → 1526k). Nothing happens on an empty
;               or invalid field, when the result would be negative, not whole
;               (e.g. 1,5g +1 → 2,5g, unless lAllowDecimalOutput) or over
;               2147483647.
;        ⇄      moves the value to the other size field (a minimum becomes a
;               maximum and vice versa); enabled only while exactly one of the
;               two fields is filled.
;        info   the size in bytes as this script reads it ("no limit" when
;               empty, "invalid size" when unreadable) and a ⚠ warning when
;               FastCopy itself would not read the text the same way (decimals,
;               separators, a space before the multiple, a leading zero, which
;               FastCopy reads as octal, or a number over 2147483647).
;    * Reading the fields follows TimestampSync: a plain byte count or a number
;      with a multiple suffix (k, m, g, t, p, any case; "KiB"/"MB" forms
;      accepted; "," or "." as decimal mark; thousands separators of the
;      selected number format accepted). Multiples are always binary (1024),
;      like FastCopy. A value typed in a form FastCopy rejects, e.g. "1,5g", can
;      be fixed with ▼ (→ "1536m"). Written values use a lowercase multiple.
;    * The fields are found first by their dialog control IDs taken from the
;      FastCopy source code (MINSIZE_COMBO 3155, MAXSIZE_COMBO 3152), then by
;      their ClassNN as shown by Window Spy (Edit7, Edit8). Both are in the
;      settings block below, together with the window criteria and options.
; =============================================================================

; ----------------------------------------------------------------------------- settings
sLanguage := "en"                 ; "en" or "pt" (bar texts and messages)
sNumberStyle := "eu"              ; how typed numbers are read and bytes shown: "eu" 1.234,56 / "us" 1,234.56
lRunAsAdmin := true               ; restart elevated through UAC at start (needed for an elevated FastCopy)
sFastCopyWindow := "ahk_class #32770 ahk_exe FastCopy.exe"   ; FastCopy main window (Window Spy)
iMinSizeComboId := 3155           ; MINSIZE_COMBO in FastCopy's resource.h
iMaxSizeComboId := 3152           ; MAXSIZE_COMBO in FastCopy's resource.h
sMinSizeClassNN := "Edit7"        ; fallback when the ID is not found (Window Spy)
sMaxSizeClassNN := "Edit8"
lAllowDecimalOutput := false      ; true only if your FastCopy accepts decimals such as "1.5g"
iMaxFieldNumber := 2147483647     ; largest number FastCopy reads in the field (32-bit)
iMaxUnit := 4                     ; largest multiple FastCopy knows: 0 bytes, 1 k, 2 m, 3 g, 4 t
iPollMs := 100                    ; focus check interval (ms)

; ----------------------------------------------------------------------------- elevation
if (lRunAsAdmin && !A_IsAdmin && !InStr(DllCall("GetCommandLineW", "Str"), "/elevated")) {
    try {
        if A_IsCompiled
            Run('*RunAs "' A_ScriptFullPath '" /restart /elevated')
        else
            Run('*RunAs "' A_AhkPath '" /restart "' A_ScriptFullPath '" /elevated')
        ExitApp
    }
    ; UAC declined or unavailable: keeps running without elevation
}

; ----------------------------------------------------------------------------- texts
mTexts := Map(
    "noLimit", ["no limit", "sem limite"],
    "invalid", ["invalid size", "tamanho inválido"],
    "bytes", ["{} bytes", "{} bytes"],
    "fcWarn", ["⚠ FastCopy reads only whole numbers + K, M, G, T", "⚠ o FastCopy só lê inteiros + K, M, G, T"],
    "writeFailed", ["Could not change the FastCopy field. If FastCopy runs as administrator, run this script as administrator too."
        , "Não foi possível alterar o campo do FastCopy. Se o FastCopy roda como administrador, rode este script como administrador também."],
    "trayTip", ["FastCopy size buttons", "Botões de tamanho do FastCopy"]
)

; ----------------------------------------------------------------------------- floating bar
oState := {wWindow: 0, oMin: 0, oMax: 0, oActive: 0, lShown: false, sPosition: "", sInfoSource: ""}

oBar := Gui("+AlwaysOnTop -Caption +ToolWindow +Border +E0x08000000")   ; WS_EX_NOACTIVATE: never takes the focus
oBar.MarginX := 3, oBar.MarginY := 2
oBar.SetFont("s9", "Segoe UI")
oUi := {}
oUi.btnUp := oBar.AddButton("x3 y2 w22 h23", "▲")
oUi.btnDown := oBar.AddButton("x+1 yp w22 h23", "▼")
oUi.btnMinus10 := oBar.AddButton("x+8 yp w30 h23", "-10")
oUi.btnMinus1 := oBar.AddButton("x+1 yp w26 h23", "-1")
oUi.btnPlus1 := oBar.AddButton("x+1 yp w26 h23", "+1")
oUi.btnPlus10 := oBar.AddButton("x+1 yp w30 h23", "+10")
oUi.btnSwap := oBar.AddButton("x+8 yp w30 h23", "⇄")
oUi.btnSwap.SetFont("s12 bold")
oUi.txtInfo := oBar.AddText("x+8 yp+5 w330")
oUi.btnUp.OnEvent("Click", (*) => fStepActiveField(1))
oUi.btnDown.OnEvent("Click", (*) => fStepActiveField(-1))
for oButton, iDelta in Map(oUi.btnMinus10, -10, oUi.btnMinus1, -1, oUi.btnPlus1, 1, oUi.btnPlus10, 10)
    oButton.OnEvent("Click", fAddToActiveField.Bind(iDelta))
oUi.btnSwap.OnEvent("Click", fSwapFields)

A_IconTip := fsLoc("trayTip")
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

; Timer: shows the bar below the focused FastCopy size field, keeps it in place and up to date,
; or hides it when FastCopy is not active or the focus is elsewhere.
fOnTimer() {
    wWindow := WinActive(sFastCopyWindow)
    if !wWindow
        return fHideBar()
    oMin := foFindField(wWindow, iMinSizeComboId, sMinSizeClassNN)
    oMax := foFindField(wWindow, iMaxSizeComboId, sMaxSizeClassNN)
    if (!oMin || !oMax)   ; another FastCopy dialog (settings, confirmation...)
        return fHideBar()
    try wFocus := ControlGetFocus(wWindow)
    catch
        return fHideBar()
    oActive := (wFocus && (wFocus = oMin.wEdit || wFocus = oMin.wCombo)) ? oMin
             : (wFocus && (wFocus = oMax.wEdit || wFocus = oMax.wCombo)) ? oMax : 0
    if !oActive
        return fHideBar()
    if (oActive.wCombo != oActive.wEdit) {   ; history list open: the bar would cover it
        try {
            if SendMessage(0x157, 0, 0, oActive.wCombo)   ; CB_GETDROPPEDSTATE
                return fHideBar()
        }
    }
    oState.wWindow := wWindow, oState.oMin := oMin, oState.oMax := oMax, oState.oActive := oActive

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

; Hides the floating bar (if shown) and forgets the active field.
fHideBar() {
    oState.oActive := 0
    if oState.lShown {
        oBar.Hide()
        oState.lShown := false
    }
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

; "▲"/"▼" buttons: moves the value of the focused size field one multiple up or down (fsSteppedText).
;   piDirection - +1 (▲, larger multiple) or -1 (▼, smaller multiple).
fStepActiveField(piDirection) {
    if !oState.oActive
        return
    sNewText := fsSteppedText(fsReadField(oState.oActive), piDirection)
    if (sNewText != "")
        flWriteField(oState.oActive, sNewText)
}

; "-10"/"-1"/"+1"/"+10" buttons: adds a value to the number of the focused size field (fsAddedText).
;   piDelta - value added to the number, in the field's multiple; paIgnored - Click event parameters.
fAddToActiveField(piDelta, paIgnored*) {
    if !oState.oActive
        return
    sNewText := fsAddedText(fsReadField(oState.oActive), piDelta)
    if (sNewText != "")
        flWriteField(oState.oActive, sNewText)
}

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
; number format (EU 1.331,2 / US 1,331.2: thousands groups of exactly 3 digits); otherwise, without
; thousands separators, with "," or "." as the decimal mark. Multiples are binary (1024), like FastCopy.
; Returns {lOk, lEmpty, fNumber (the typed number), iUnit (0 = bytes, 1 = k ... 5 = p), iBytes}.
;   psText - field text.
foParseSize(psText) {
    psText := Trim(psText)
    if (psText = "")
        return {lOk: true, lEmpty: true, fNumber: 0, iUnit: 0, iBytes: -1}
    lUseUS := sNumberStyle = "us"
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
    fByteCount := fNumber * (1024 ** iUnit)
    iBytes := fByteCount >= 9.2e18 ? 0x7FFFFFFFFFFFFFFF : Round(fByteCount)
    return {lOk: true, lEmpty: false, fNumber: fNumber, iUnit: iUnit, iBytes: iBytes}
}

; Returns the text for one multiple up or down keeping exactly the same size, or "" when the step is not
; possible: empty/invalid field, more than 2 typed decimals, past bytes or the largest multiple, a result
; that is not whole (or, with lAllowDecimalOutput, not an exact tenth or quarter), or a number over
; iMaxFieldNumber. E.g. 1536m ▲ "" (1,5g is not whole), 1536m ▼ "1572864k", 1,5g ▼ "1536m".
;   psText - current field text; piDirection - +1 (larger multiple) or -1 (smaller multiple).
fsSteppedText(psText, piDirection) {
    oParsed := foParseSize(psText)
    if (!oParsed.lOk || oParsed.lEmpty)
        return ""
    iNewUnit := oParsed.iUnit + piDirection
    if (iNewUnit < 0 || iNewUnit > iMaxUnit)
        return ""
    ; works in hundredths (integers) so the tests are exact
    iHundredths := Round(oParsed.fNumber * 100)
    if (Abs(oParsed.fNumber * 100 - iHundredths) > 1e-6)
        return ""
    if (piDirection > 0) {
        if Mod(iHundredths, 1024)   ; the larger multiple would need more than 2 decimals
            return ""
        iNewHundredths := iHundredths // 1024
    } else
        iNewHundredths := iHundredths * 1024
    if lAllowDecimalOutput {
        if (iNewUnit = 0 && Mod(iNewHundredths, 100))   ; bytes must be whole
            return ""
        if (Mod(iNewHundredths, 10) && Mod(iNewHundredths, 25))   ; neither a tenth nor a quarter
            return ""
    } else if Mod(iNewHundredths, 100)   ; FastCopy reads whole numbers only
        return ""
    if (iNewHundredths // 100 > iMaxFieldNumber)
        return ""
    return fsFieldText(iNewHundredths / 100, iNewUnit)
}

; Returns the text with a value added to its number, keeping the multiple, e.g. 10m +1 "11m", or "" when
; not possible: empty/invalid field, more than 2 typed decimals, a negative result, a result that is not
; whole (without lAllowDecimalOutput) or a number over iMaxFieldNumber.
;   psText - current field text; piDelta - value added to the number (negative to subtract).
fsAddedText(psText, piDelta) {
    oParsed := foParseSize(psText)
    if (!oParsed.lOk || oParsed.lEmpty)
        return ""
    iHundredths := Round(oParsed.fNumber * 100)   ; hundredths (integers) so the result is exact
    if (Abs(oParsed.fNumber * 100 - iHundredths) > 1e-6)
        return ""
    iNewHundredths := iHundredths + piDelta * 100
    if (iNewHundredths < 0 || iNewHundredths // 100 > iMaxFieldNumber)
        return ""
    if (!lAllowDecimalOutput && Mod(iNewHundredths, 100))   ; FastCopy reads whole numbers only
        return ""
    if (oParsed.iUnit > iMaxUnit)   ; "p" is not a FastCopy multiple
        return ""
    return fsFieldText(iNewHundredths / 100, oParsed.iUnit)
}

; Returns a field text FastCopy can read: the number without thousands separators ("." before decimals,
; only possible with lAllowDecimalOutput) and the multiple in lowercase, e.g. "1536m", "256".
;   pfNumber - value in the multiple; piUnit - 0 = bytes, 1 = k, 2 = m, 3 = g, 4 = t.
fsFieldText(pfNumber, piUnit) {
    aSuffixes := ["", "k", "m", "g", "t", "p"]
    sNumber := RTrim(RTrim(Format("{:.2f}", pfNumber), "0"), ".")
    return sNumber aSuffixes[piUnit + 1]
}

; Tells whether FastCopy reads the text as this script does: a whole number (decimals only with
; lAllowDecimalOutput), no leading zero (octal for FastCopy), up to iMaxFieldNumber, and a K/M/G/T
; multiple right after it.
;   psText - field text (not empty).
flFastCopyReadable(psText) {
    sPattern := lAllowDecimalOutput ? "i)^\s*(\d+(?:\.\d+)?)[kmgt]?\s*$" : "i)^\s*(\d+)[kmgt]?\s*$"
    if !RegExMatch(psText, sPattern, &oMatch)
        return false
    if (StrLen(oMatch[1]) > 1 && SubStr(oMatch[1], 1, 1) = "0" && !InStr(oMatch[1], "."))
        return false
    return Number(oMatch[1]) <= iMaxFieldNumber
}

; Returns the info text of the bar for a field text: "no limit", "invalid size" or the exact size in
; bytes, followed by a warning when FastCopy would not read the text the same way.
;   psText - field text.
fsInfoText(psText) {
    oParsed := foParseSize(psText)
    if oParsed.lEmpty
        return fsLoc("noLimit")
    if !oParsed.lOk
        return fsLoc("invalid")
    sInfo := fsLoc("bytes", fsFormatNumber(oParsed.iBytes))
    if !flFastCopyReadable(psText)
        sInfo .= "   " fsLoc("fcWarn")
    return sInfo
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
    lUseUS := sNumberStyle = "us"
    sIntegerDigits := RegExReplace(sIntegerDigits, "\d(?=(\d{3})+$)", "$0" (lUseUS ? "," : "."))
    return sSignText sIntegerDigits (sFractionDigits != "" ? (lUseUS ? "." : ",") sFractionDigits : "")
}
