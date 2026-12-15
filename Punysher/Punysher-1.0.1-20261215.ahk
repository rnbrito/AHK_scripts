#Requires AutoHotkey v2.0
#SingleInstance Force
;@Ahk2Exe-Base ..\v2\AutoHotkey64.exe   ; v2 Unicode 64-bit base, relative to Ahk2Exe's folder
;@Ahk2Exe-SetMainIcon Punysher.ico

; =============================================================================
;  Punysher - Punycode / IDN converter + clipboard homograph alert
; -----------------------------------------------------------------------------
;  Version 1.0.1 - 2026-12-15
;
;  Purpose
;    A small two-way IDN tool with a watchdog side:
;      - Converter:
;          * ASCII / Unicode domain -> Punycode ("xn--" ASCII form).
;          * Punycode / Unicode domain -> readable Unicode form.
;          * "Make look-alike": plain ASCII -> confusable Unicode variant + its
;            xn-- form, to SEE how a homograph / IDN-spoofing name is built.
;          * "Inspect": full report (Unicode, Punycode, per-char scripts,
;            mixed-script warning, and the ASCII "skeleton" = confusables mapped
;            back to Latin) - the defensive view.
;      - Tray watchdog (new in 1.0.0):
;          * Starts in the tray (no window).
;          * Watches the clipboard. If copied text contains a Punycode label
;            ("xn--") or a look-alike/homograph domain (Latin look-alike letters,
;            or a mixed-script token), it shows a toast.
;          * Clicking the tray icon opens the converter window prefilled with the
;            current clipboard text, with the suspicious part selected/highlighted
;            and an Inspect report already shown.
;
;  This is a local, offline text tool. It makes no network request and writes no
;  files. Intended for security awareness, testing anti-phishing filters, and
;  checking look-alikes of your own domains.
;
;  Changelog
;    1.0.1 (2026-12-15) - fix compile error "Unexpected reserved word" (variable
;                         iN = the `in` operator); all names brought into the
;                         naming convention (no single letters, no PUNY_*).
;    1.0.0 (2026-12-14) - first version. RFC 3492 Punycode encode/decode, IDN
;                         label wrapper (xn--), confusable generate/detect, tray
;                         watchdog with clipboard monitoring + toast + prefilled
;                         open, GUI with EN/PT texts and the standard status-bar
;                         version part.
;
;  How to use
;    Runs in the tray. Copy a domain anywhere; a toast warns if it looks spoofed.
;    Click the tray icon (or tray menu > Open) to open the converter, already
;    filled with the clipboard text. In the window:
;      - "To Punycode"    : Unicode/ASCII -> xn-- form.
;      - "To Unicode"     : xn-- / Unicode -> readable form.
;      - "Make look-alike": ASCII -> confusable Unicode variant + its xn--.
;      - "Inspect"        : full report (scripts, mixed-script flag, skeleton).
;    Tray menu: Open, Monitor clipboard (toggle), Exit.
;
;  Code layout
;    - Settings / localization (sLang, EN/PT table, fsLoc)
;    - Punycode core (fsPunyEncode, fsPunyDecode, fiAdapt, digit helpers)
;    - Code-point helpers (faCodePoints, fsFromCodePoints)
;    - IDN wrapper (fsToPunycode, fsToUnicode per label)
;    - Confusable maps (foConfusables, foDeconfuse, fsScriptOf) + ops
;    - Tray + clipboard watchdog (fBuildTray, fOnClip, fsDetectSuspicious, ...)
;    - GUI (fBuildGui, handlers) + status-bar version (fLayoutStatusParts, ...)
;
;  Naming: s string, i int, n float, l bool, a array, o object/Map, h handle,
;  x any; params p+type; functions f + return-type letter; classes C+Name.
; =============================================================================

sAppName    := "Punysher"
sAppVersion := "1.0.1"
sAppDate    := "2026-12-15"

; --- Language ----------------------------------------------------------------
sLang := "en"   ; UI always starts in English

oTexts := Map(
    "title",       ["Punysher - Punycode / IDN converter", "Punysher - conversor Punycode / IDN"],
    "inputLbl",    ["Domain or text:", "Domínio ou texto:"],
    "toPuny",      ["To Punycode (xn--)", "Para Punycode (xn--)"],
    "toUni",       ["To Unicode (readable)", "Para Unicode (legível)"],
    "makeLook",    ["Make look-alike", "Gerar sósia"],
    "inspect",     ["Inspect", "Inspecionar"],
    "resultLbl",   ["Result:", "Resultado:"],
    "copyBtn",     ["Copy result", "Copiar resultado"],
    "clearBtn",    ["Clear", "Limpar"],
    "copied",      ["Result copied to clipboard.", "Resultado copiado."],
    "empty",       ["Type a domain or text first.", "Digite um domínio ou texto primeiro."],
    "ready",       ["Ready.", "Pronto."],
    "resPuny",     ["Punycode (xn--):", "Punycode (xn--):"],
    "resUni",      ["Unicode (readable):", "Unicode (legível):"],
    "resSkel",     ["ASCII skeleton:", "Esqueleto ASCII:"],
    "resScripts",  ["Scripts used:", "Scripts usados:"],
    "resMixed",    ["Mixed-script:", "Scripts misturados:"],
    "yes",         ["YES - looks like a possible spoof", "SIM - possível domínio falso"],
    "no",          ["no", "não"],
    "resChanged",  ["Characters swapped:", "Caracteres trocados:"],
    "noAscii",     ["(input had no plain ASCII letters to swap)", "(sem letras ASCII para trocar)"],
    "same",        ["(no look-alike swap possible for this input)", "(sem troca de sósia possível)"],
    "badPuny",     ["Could not decode as Punycode.", "Não foi possível decodificar como Punycode."],
    "trayOpen",    ["Open", "Abrir"],
    "trayMonitor", ["Monitor clipboard", "Monitorar área de transferência"],
    "trayExit",    ["Exit", "Sair"],
    "toastTitle",  ["Punysher - possible spoofed domain", "Punysher - possível domínio falso"],
    "toastBody",   ["Clipboard text looks like a homograph/IDN spoof:", "O texto copiado parece um domínio falso (homógrafo/IDN):"],
    "trayTipRun",  ["Punysher is running in the tray.", "Punysher está rodando na bandeja."]
)

fsLoc(psKey) {
    global oTexts, sLang
    if (!oTexts.Has(psKey))
        return psKey
    return oTexts[psKey][sLang = "pt" ? 2 : 1]
}

; =============================================================================
;  Punycode core (RFC 3492 / Bootstring)
; =============================================================================
iPunyBase  := 36
iPunyTMin  := 1
iPunyTMax  := 26
iPunySkew  := 38
iPunyDamp  := 700
iPunyInitialBias := 72
iPunyInitialN    := 128

fsDigitToChar(piDigit) {
    if (piDigit < 26)
        return Chr(Ord("a") + piDigit)
    return Chr(Ord("0") + piDigit - 26)
}

fiCharToDigit(psChar) {
    iCharCode := Ord(psChar)
    if (iCharCode >= Ord("A") && iCharCode <= Ord("Z"))
        return iCharCode - Ord("A")
    if (iCharCode >= Ord("a") && iCharCode <= Ord("z"))
        return iCharCode - Ord("a")
    if (iCharCode >= Ord("0") && iCharCode <= Ord("9"))
        return iCharCode - Ord("0") + 26
    return -1
}

fiAdapt(piDelta, piNumPoints, plFirstTime) {
    global iPunyBase, iPunyTMin, iPunyTMax, iPunySkew, iPunyDamp
    piDelta := plFirstTime ? (piDelta // iPunyDamp) : (piDelta // 2)
    piDelta += piDelta // piNumPoints
    iLevel := 0
    iLimit := ((iPunyBase - iPunyTMin) * iPunyTMax) // 2
    while (piDelta > iLimit) {
        piDelta //= (iPunyBase - iPunyTMin)
        iLevel += iPunyBase
    }
    return iLevel + ((iPunyBase - iPunyTMin + 1) * piDelta) // (piDelta + iPunySkew)
}

faCodePoints(psStr) {
    aOut := []
    iLength := StrLen(psStr)
    iPos := 1
    while (iPos <= iLength) {
        iHighUnit := Ord(SubStr(psStr, iPos, 1))
        if (iHighUnit >= 0xD800 && iHighUnit <= 0xDBFF && iPos < iLength) {
            iLowUnit := Ord(SubStr(psStr, iPos + 1, 1))
            if (iLowUnit >= 0xDC00 && iLowUnit <= 0xDFFF) {
                aOut.Push(0x10000 + ((iHighUnit - 0xD800) << 10) + (iLowUnit - 0xDC00))
                iPos += 2
                continue
            }
        }
        aOut.Push(iHighUnit)
        iPos += 1
    }
    return aOut
}

fsFromCodePoints(paCodePoints) {
    sOut := ""
    for iPos, iCodePoint in paCodePoints
        sOut .= Chr(iCodePoint)
    return sOut
}

fsPunyEncode(psInput) {
    global iPunyBase, iPunyTMin, iPunyTMax, iPunyInitialBias, iPunyInitialN
    aInput := faCodePoints(psInput)
    sOut := ""
    iNextCp := iPunyInitialN
    iDelta := 0
    iBias := iPunyInitialBias
    iBasicCount := 0
    for iPos, iCodePoint in aInput {
        if (iCodePoint < 0x80) {
            sOut .= Chr(iCodePoint)
            iBasicCount += 1
        }
    }
    iHandled := iBasicCount
    if (iBasicCount > 0)
        sOut .= "-"
    while (iHandled < aInput.Length) {
        iMinCp := 0x7FFFFFFF
        for iPos, iCodePoint in aInput {
            if (iCodePoint >= iNextCp && iCodePoint < iMinCp)
                iMinCp := iCodePoint
        }
        iDelta += (iMinCp - iNextCp) * (iHandled + 1)
        iNextCp := iMinCp
        for iPos, iCodePoint in aInput {
            if (iCodePoint < iNextCp)
                iDelta += 1
            if (iCodePoint = iNextCp) {
                iQuotient := iDelta
                iLevel := iPunyBase
                loop {
                    if (iLevel <= iBias)
                        iThreshold := iPunyTMin
                    else if (iLevel >= iBias + iPunyTMax)
                        iThreshold := iPunyTMax
                    else
                        iThreshold := iLevel - iBias
                    if (iQuotient < iThreshold)
                        break
                    sOut .= fsDigitToChar(iThreshold + Mod(iQuotient - iThreshold, iPunyBase - iThreshold))
                    iQuotient := (iQuotient - iThreshold) // (iPunyBase - iThreshold)
                    iLevel += iPunyBase
                }
                sOut .= fsDigitToChar(iQuotient)
                iBias := fiAdapt(iDelta, iHandled + 1, iHandled = iBasicCount)
                iDelta := 0
                iHandled += 1
            }
        }
        iDelta += 1
        iNextCp += 1
    }
    return sOut
}

fsPunyDecode(psInput) {
    global iPunyBase, iPunyTMin, iPunyTMax, iPunyInitialBias, iPunyInitialN
    iNextCp := iPunyInitialN
    iBias := iPunyInitialBias
    iPos := 0
    aOut := []
    iDelimPos := InStr(psInput, "-", , -1)
    sExtended := psInput
    if (iDelimPos > 0) {
        sBasic := SubStr(psInput, 1, iDelimPos - 1)
        loop parse sBasic {
            if (Ord(A_LoopField) >= 0x80)
                throw Error("non-basic code point in literal part")
            aOut.Push(Ord(A_LoopField))
        }
        sExtended := SubStr(psInput, iDelimPos + 1)
    }
    iLength := StrLen(sExtended)
    iCharPos := 1
    while (iCharPos <= iLength) {
        iOldPos := iPos
        iWeight := 1
        iLevel := iPunyBase
        loop {
            if (iCharPos > iLength)
                throw Error("bad Punycode: ran out of digits")
            iDigit := fiCharToDigit(SubStr(sExtended, iCharPos, 1))
            if (iDigit < 0)
                throw Error("bad Punycode digit")
            iCharPos += 1
            iPos += iDigit * iWeight
            if (iLevel <= iBias)
                iThreshold := iPunyTMin
            else if (iLevel >= iBias + iPunyTMax)
                iThreshold := iPunyTMax
            else
                iThreshold := iLevel - iBias
            if (iDigit < iThreshold)
                break
            iWeight *= (iPunyBase - iThreshold)
            iLevel += iPunyBase
        }
        iOutLen := aOut.Length + 1
        iBias := fiAdapt(iPos - iOldPos, iOutLen, iOldPos = 0)
        iNextCp += iPos // iOutLen
        iPos := Mod(iPos, iOutLen)
        aOut.InsertAt(iPos + 1, iNextCp)
        iPos += 1
    }
    return fsFromCodePoints(aOut)
}

; =============================================================================
;  IDN wrapper (per-label xn-- handling)
; =============================================================================
flHasNonAscii(psStr) {
    loop parse psStr {
        if (Ord(A_LoopField) >= 0x80)
            return true
    }
    return false
}

fsToPunycode(psDomain) {
    aParts := StrSplit(psDomain, ".")
    sResult := ""
    for iPos, sLabel in aParts {
        sOutLabel := sLabel
        if (sLabel != "" && flHasNonAscii(sLabel))
            sOutLabel := "xn--" fsPunyEncode(sLabel)
        sResult .= (iPos > 1 ? "." : "") sOutLabel
    }
    return sResult
}

fsToUnicode(psDomain) {
    aParts := StrSplit(psDomain, ".")
    sResult := ""
    for iPos, sLabel in aParts {
        sOutLabel := sLabel
        if (SubStr(StrLower(sLabel), 1, 4) = "xn--") {
            try
                sOutLabel := fsPunyDecode(SubStr(sLabel, 5))
            catch
                sOutLabel := sLabel
        }
        sResult .= (iPos > 1 ? "." : "") sOutLabel
    }
    return sResult
}

; =============================================================================
;  Confusables (homograph) maps
; =============================================================================
foConfusables() {
    static oCache := ""
    if (IsObject(oCache))
        return oCache
    oCache := Map(
        "a", 0x0430, "c", 0x0441, "e", 0x0435, "i", 0x0456, "j", 0x0458,
        "o", 0x043E, "p", 0x0440, "s", 0x0455, "x", 0x0445, "y", 0x0443,
        "d", 0x0501, "h", 0x04BB, "q", 0x051B,
        "A", 0x0410, "B", 0x0412, "C", 0x0421, "E", 0x0415, "H", 0x041D,
        "I", 0x0406, "J", 0x0408, "K", 0x041A, "M", 0x041C, "O", 0x041E,
        "P", 0x0420, "S", 0x0405, "T", 0x0422, "X", 0x0425, "Y", 0x0423
    )
    return oCache
}

foDeconfuse() {
    static oCache := ""
    if (IsObject(oCache))
        return oCache
    oCache := Map()
    for sAscii, iCodePoint in foConfusables()
        oCache[iCodePoint] := sAscii
    return oCache
}

fsScriptOf(piCodePoint) {
    if (piCodePoint < 0x80)
        return "Latin (ASCII)"
    if (piCodePoint >= 0x0370 && piCodePoint <= 0x03FF)
        return "Greek"
    if (piCodePoint >= 0x0400 && piCodePoint <= 0x04FF)
        return "Cyrillic"
    if (piCodePoint >= 0x0530 && piCodePoint <= 0x058F)
        return "Armenian"
    if (piCodePoint >= 0x0100 && piCodePoint <= 0x024F)
        return "Latin Extended"
    if (piCodePoint >= 0x4E00 && piCodePoint <= 0x9FFF)
        return "CJK"
    return "Other"
}

; =============================================================================
;  Operations (return text for the result box)
; =============================================================================
fsOpToPunycode(psInput) {
    sUni := fsToUnicode(psInput)
    return fsLoc("resPuny") " " fsToPunycode(sUni) "`r`n" fsLoc("resUni") " " sUni
}

fsOpToUnicode(psInput) {
    sUni := fsToUnicode(psInput)
    if (sUni = psInput && InStr(StrLower(psInput), "xn--") && !flHasNonAscii(psInput))
        return fsLoc("badPuny")
    return fsLoc("resUni") " " sUni "`r`n" fsLoc("resPuny") " " fsToPunycode(sUni)
}

fsOpMakeLookAlike(psInput) {
    oConfMap := foConfusables()
    sUniOut := ""
    sChanged := ""
    iSwaps := 0
    loop parse psInput {
        sChar := A_LoopField
        if (sChar != "." && oConfMap.Has(sChar)) {
            iCodePoint := oConfMap[sChar]
            sUniOut .= Chr(iCodePoint)
            iSwaps += 1
            sChanged .= (sChanged != "" ? ", " : "") sChar " -> " Chr(iCodePoint) " (U+" Format("{:04X}", iCodePoint) ")"
        } else {
            sUniOut .= sChar
        }
    }
    sBody := fsLoc("resUni") " " sUniOut "`r`n"
         . fsLoc("resPuny") " " fsToPunycode(sUniOut) "`r`n"
         . fsLoc("resChanged") " "
    if (iSwaps = 0)
        sBody .= RegExMatch(psInput, "[A-Za-z]") ? fsLoc("same") : fsLoc("noAscii")
    else
        sBody .= sChanged
    return sBody
}

fsOpInspect(psInput) {
    sUni := fsToUnicode(psInput)
    sPuny := fsToPunycode(sUni)
    oDeconfuse := foDeconfuse()
    oSeen := Map()
    aScripts := []
    sSkeleton := ""
    for iPos, iCodePoint in faCodePoints(sUni) {
        sScript := fsScriptOf(iCodePoint)
        if (!oSeen.Has(sScript)) {
            oSeen[sScript] := true
            aScripts.Push(sScript)
        }
        sSkeleton .= oDeconfuse.Has(iCodePoint) ? oDeconfuse[iCodePoint] : Chr(iCodePoint)
    }
    iLetterScripts := 0
    sScriptsLine := ""
    for iPos, sScript in aScripts {
        if (sScript != "Other")
            iLetterScripts += 1
        sScriptsLine .= (iPos > 1 ? ", " : "") sScript
    }
    sMixed := (iLetterScripts > 1) ? fsLoc("yes") : fsLoc("no")
    return fsLoc("resUni") " " sUni "`r`n"
         . fsLoc("resPuny") " " sPuny "`r`n"
         . fsLoc("resScripts") " " sScriptsLine "`r`n"
         . fsLoc("resMixed") " " sMixed "`r`n"
         . fsLoc("resSkel") " " sSkeleton
}

; Return the first clipboard token that looks like a spoofed domain, else "".
fsDetectSuspicious(psText) {
    oDeconfuse := foDeconfuse()
    sNorm := RegExReplace(psText, "[\s,;:<>()\[\]{}" . Chr(34) . "']+", "`n")
    for iPos, sTok in StrSplit(sNorm, "`n") {
        if (sTok = "")
            continue
        if (InStr(StrLower(sTok), "xn--"))
            return sTok
        lHasConfusable := false
        lHasAscii := false
        lHasNonAscii := false
        lHasDot := InStr(sTok, ".") > 0
        for iTokPos, iCodePoint in faCodePoints(sTok) {
            if (oDeconfuse.Has(iCodePoint))
                lHasConfusable := true
            if ((iCodePoint >= 0x41 && iCodePoint <= 0x5A) || (iCodePoint >= 0x61 && iCodePoint <= 0x7A))
                lHasAscii := true
            else if (iCodePoint >= 0x80)
                lHasNonAscii := true
        }
        if (lHasConfusable && (lHasDot || (lHasAscii && lHasNonAscii)))
            return sTok
    }
    return ""
}

; =============================================================================
;  Tray + clipboard watchdog
; =============================================================================
lMonitor := true
lIgnoreClip := false
sLastDetected := ""

fBuildTray() {
    global sAppName, lMonitor
    oTray := A_TrayMenu
    oTray.Delete()
    oTray.Add(fsLoc("trayOpen"), (*) => fShowMain())
    oTray.Add()
    oTray.Add(fsLoc("trayMonitor"), fToggleMonitor)
    oTray.Add()
    oTray.Add(fsLoc("trayExit"), (*) => ExitApp())
    oTray.Default := fsLoc("trayOpen")
    oTray.ClickCount := 1          ; single click on the tray icon opens the window
    if (lMonitor)
        oTray.Check(fsLoc("trayMonitor"))
    A_IconTip := sAppName
}

fToggleMonitor(psName, piPos, poMenu) {
    global lMonitor
    lMonitor := !lMonitor
    if (lMonitor)
        poMenu.Check(psName)
    else
        poMenu.Uncheck(psName)
}

fOnClip(piType) {
    global lMonitor, lIgnoreClip, sLastDetected
    if (lIgnoreClip) {
        lIgnoreClip := false
        return
    }
    if (!lMonitor || piType != 1)
        return
    sText := ""
    try sText := A_Clipboard
    if (sText = "" || StrLen(sText) > 4000)
        return
    sHit := fsDetectSuspicious(sText)
    if (sHit = "" || sHit = sLastDetected)
        return
    sLastDetected := sHit
    TrayTip(fsLoc("toastBody") "`n" sHit, fsLoc("toastTitle"), 0x1)
}

; =============================================================================
;  GUI
; =============================================================================
oGui := ""
oInputEdit := ""
oResultEdit := ""
oStatusBar := ""
oLangList := ""
iCurW := 664
sCurMsg := ""

fBuildGui() {
    global oGui, oInputEdit, oResultEdit, oStatusBar, oLangList, sAppName, sLang
    oGui := Gui("+Resize +MinSize560x400", sAppName)
    oGui.MarginX := 12
    oGui.MarginY := 12
    oGui.SetFont("s10", "Segoe UI")

    oGui.AddText("xm", fsLoc("inputLbl"))
    oInputEdit := oGui.AddEdit("xm w640 r2 +WantReturn", "")

    oGui.AddButton("xm w150", fsLoc("toPuny")).OnEvent("Click", (*) => fRun("puny"))
    oGui.AddButton("x+8 w150", fsLoc("toUni")).OnEvent("Click", (*) => fRun("uni"))
    oGui.AddButton("x+8 w150", fsLoc("makeLook")).OnEvent("Click", (*) => fRun("look"))
    oGui.AddButton("x+8 w130", fsLoc("inspect")).OnEvent("Click", (*) => fRun("inspect"))

    oGui.AddText("xm", fsLoc("resultLbl"))
    oResultEdit := oGui.AddEdit("xm w640 r9 +ReadOnly +Wrap", "")

    oGui.AddButton("xm w150", fsLoc("copyBtn")).OnEvent("Click", (*) => fCopy())
    oGui.AddButton("x+8 w110", fsLoc("clearBtn")).OnEvent("Click", (*) => fClear())
    oLangList := oGui.AddDropDownList("x+8 yp w120 Choose" (sLang = "pt" ? 2 : 1), ["English", "Português"])
    oLangList.OnEvent("Change", fOnLang)

    oStatusBar := oGui.AddStatusBar()
    oStatusBar.OnEvent("Click", fOnStatusClick)
    fLayoutStatusParts()
    fSetStatus(fsLoc("ready"))

    oGui.OnEvent("Size", fOnSize)
    oGui.OnEvent("Close", fOnClose)
    oGui.Title := fsLoc("title")
}

; Open (build if needed), prefill from clipboard, highlight any suspicious part.
fShowMain() {
    global oGui, oInputEdit, oResultEdit, iCurW
    if (!oGui)
        fBuildGui()
    sClip := ""
    try sClip := A_Clipboard
    sHit := ""
    if (sClip != "" && StrLen(sClip) <= 4000) {
        oInputEdit.Value := sClip
        sHit := fsDetectSuspicious(sClip)
        if (sHit != "")
            oResultEdit.Value := fsOpInspect(sHit)
    }
    oGui.Show("w" iCurW)
    try oInputEdit.Focus()
    if (sHit != "")
        fSelectInInput(sHit)
    fSetStatus(sHit != "" ? fsLoc("yes") : fsLoc("ready"))
}

fSelectInInput(psSub) {
    global oInputEdit
    iPos := InStr(oInputEdit.Value, psSub)
    if (!iPos)
        return
    try {
        oInputEdit.Focus()
        SendMessage(0x00B1, iPos - 1, iPos - 1 + StrLen(psSub), oInputEdit)   ; EM_SETSEL
    }
}

fRun(psOp) {
    global oInputEdit, oResultEdit
    sInputText := Trim(oInputEdit.Value, " `t`r`n")
    if (sInputText = "") {
        fSetStatus(fsLoc("empty"))
        return
    }
    try {
        switch psOp {
            case "puny":    sOut := fsOpToPunycode(sInputText)
            case "uni":     sOut := fsOpToUnicode(sInputText)
            case "look":    sOut := fsOpMakeLookAlike(sInputText)
            case "inspect": sOut := fsOpInspect(sInputText)
            default:        sOut := ""
        }
    } catch as oErr {
        sOut := "Error: " oErr.Message
    }
    oResultEdit.Value := sOut
    fSetStatus(fsLoc("ready"))
}

fCopy() {
    global oResultEdit, lIgnoreClip
    if (oResultEdit.Value = "")
        return
    lIgnoreClip := true      ; don't let our own copy trigger a toast
    A_Clipboard := oResultEdit.Value
    fSetStatus(fsLoc("copied"))
}

fClear() {
    global oInputEdit, oResultEdit
    oInputEdit.Value := ""
    oResultEdit.Value := ""
    fSetStatus(fsLoc("ready"))
}

fOnClose(*) {
    global oGui
    oGui.Hide()
    return 1   ; keep the window (just hidden to tray), don't destroy/exit
}

fOnLang(poCtrl, *) {
    global sLang
    sLang := (poCtrl.Value = 2) ? "pt" : "en"
    fRelabel()
}

fRelabel() {
    global oGui, oInputEdit, oResultEdit, iCurW
    sInputText := oInputEdit.Value
    sRes := oResultEdit.Value
    oGui.Destroy()
    fBuildTray()
    fBuildGui()
    oInputEdit.Value := sInputText
    oResultEdit.Value := sRes
    oGui.Show("w" iCurW)
}

fOnSize(poGui, piMinMax, piWidth, piHeight) {
    global oInputEdit, oResultEdit, iCurW
    if (piMinMax = -1)
        return
    iCurW := piWidth
    iEditWidth := piWidth - 24
    oInputEdit.Move(, , iEditWidth)
    oResultEdit.Move(, , iEditWidth)
    fLayoutStatusParts()
}

; --- Status bar version (parts: messages | version | grip pad) ---------------
fLayoutStatusParts() {
    global oStatusBar, sAppVersion, sCurMsg, iCurW
    if (!oStatusBar)
        return
    iVerW := fiTextWidthPx(sAppVersion) + 16
    iGrip := SysGet(2) + 4                 ; SM_CXVSCROLL + 4
    iMsgW := iCurW - iVerW - iGrip
    if (iMsgW < 60)
        iMsgW := 60
    oStatusBar.SetParts(iMsgW, iVerW)         ; 3rd (auto) part = grip pad
    oStatusBar.SetText(sCurMsg, 1)
    oStatusBar.SetText("`t`t" sAppVersion, 2) ; right-aligned, off the grip
}

fiTextWidthPx(psText) {
    return StrLen(psText) * 8 + 10
}

fOnStatusClick(poStatus, piPart, *) {
    global sAppName, sAppVersion, sAppDate
    if (piPart = 2)
        A_Clipboard := sAppName " " sAppVersion " - " sAppDate
}

fSetStatus(psText) {
    global oStatusBar, sCurMsg
    sCurMsg := psText
    if (oStatusBar)
        oStatusBar.SetText(psText, 1)
}

; =============================================================================
;  Startup - run in the tray, watch the clipboard
; =============================================================================
fInit() {
    global sAppName
    Persistent(true)
    if (!A_IsCompiled && FileExist(A_ScriptDir "\Punysher.ico"))
        TraySetIcon(A_ScriptDir "\Punysher.ico")
    fBuildTray()
    fBuildGui()                 ; built hidden; shown on tray click
    OnClipboardChange(fOnClip)
    TrayTip(fsLoc("trayTipRun"), sAppName, 0x1)
}

fInit()
