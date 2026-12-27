#Requires AutoHotkey v2.0
#SingleInstance Force
;@Ahk2Exe-Base ..\v2\AutoHotkey64.exe   ; v2 Unicode 64-bit base, relative to Ahk2Exe's folder
;@Ahk2Exe-SetMainIcon Punysher.ico

; =============================================================================
;  Punysher - Punycode / IDN converter + clipboard homograph alert
; -----------------------------------------------------------------------------
;  Version 1.0.0 - 2026-12-14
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
sAppVersion := "1.0.0"
sAppDate    := "2026-12-14"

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
PUNY_BASE  := 36
PUNY_TMIN  := 1
PUNY_TMAX  := 26
PUNY_SKEW  := 38
PUNY_DAMP  := 700
PUNY_IBIAS := 72
PUNY_IN    := 128

fsDigitToChar(piD) {
    if (piD < 26)
        return Chr(Ord("a") + piD)
    return Chr(Ord("0") + piD - 26)
}

fiCharToDigit(psCh) {
    iC := Ord(psCh)
    if (iC >= Ord("A") && iC <= Ord("Z"))
        return iC - Ord("A")
    if (iC >= Ord("a") && iC <= Ord("z"))
        return iC - Ord("a")
    if (iC >= Ord("0") && iC <= Ord("9"))
        return iC - Ord("0") + 26
    return -1
}

fiAdapt(piDelta, piNumPoints, plFirstTime) {
    global PUNY_BASE, PUNY_TMIN, PUNY_TMAX, PUNY_SKEW, PUNY_DAMP
    piDelta := plFirstTime ? (piDelta // PUNY_DAMP) : (piDelta // 2)
    piDelta += piDelta // piNumPoints
    iK := 0
    iLimit := ((PUNY_BASE - PUNY_TMIN) * PUNY_TMAX) // 2
    while (piDelta > iLimit) {
        piDelta //= (PUNY_BASE - PUNY_TMIN)
        iK += PUNY_BASE
    }
    return iK + ((PUNY_BASE - PUNY_TMIN + 1) * piDelta) // (piDelta + PUNY_SKEW)
}

faCodePoints(psStr) {
    aOut := []
    iLen := StrLen(psStr)
    iI := 1
    while (iI <= iLen) {
        iHi := Ord(SubStr(psStr, iI, 1))
        if (iHi >= 0xD800 && iHi <= 0xDBFF && iI < iLen) {
            iLo := Ord(SubStr(psStr, iI + 1, 1))
            if (iLo >= 0xDC00 && iLo <= 0xDFFF) {
                aOut.Push(0x10000 + ((iHi - 0xD800) << 10) + (iLo - 0xDC00))
                iI += 2
                continue
            }
        }
        aOut.Push(iHi)
        iI += 1
    }
    return aOut
}

fsFromCodePoints(paCp) {
    sOut := ""
    for iI, iCp in paCp
        sOut .= Chr(iCp)
    return sOut
}

fsPunyEncode(psInput) {
    global PUNY_BASE, PUNY_TMIN, PUNY_TMAX, PUNY_IBIAS, PUNY_IN
    aInput := faCodePoints(psInput)
    sOut := ""
    iN := PUNY_IN
    iDelta := 0
    iBias := PUNY_IBIAS
    iBasic := 0
    for iI, iCp in aInput {
        if (iCp < 0x80) {
            sOut .= Chr(iCp)
            iBasic += 1
        }
    }
    iH := iBasic
    if (iBasic > 0)
        sOut .= "-"
    while (iH < aInput.Length) {
        iM := 0x7FFFFFFF
        for iI, iCp in aInput {
            if (iCp >= iN && iCp < iM)
                iM := iCp
        }
        iDelta += (iM - iN) * (iH + 1)
        iN := iM
        for iI, iCp in aInput {
            if (iCp < iN)
                iDelta += 1
            if (iCp = iN) {
                iQ := iDelta
                iK := PUNY_BASE
                loop {
                    if (iK <= iBias)
                        iT := PUNY_TMIN
                    else if (iK >= iBias + PUNY_TMAX)
                        iT := PUNY_TMAX
                    else
                        iT := iK - iBias
                    if (iQ < iT)
                        break
                    sOut .= fsDigitToChar(iT + Mod(iQ - iT, PUNY_BASE - iT))
                    iQ := (iQ - iT) // (PUNY_BASE - iT)
                    iK += PUNY_BASE
                }
                sOut .= fsDigitToChar(iQ)
                iBias := fiAdapt(iDelta, iH + 1, iH = iBasic)
                iDelta := 0
                iH += 1
            }
        }
        iDelta += 1
        iN += 1
    }
    return sOut
}

fsPunyDecode(psInput) {
    global PUNY_BASE, PUNY_TMIN, PUNY_TMAX, PUNY_IBIAS, PUNY_IN
    iN := PUNY_IN
    iBias := PUNY_IBIAS
    iI := 0
    aOut := []
    iDelimPos := InStr(psInput, "-", , -1)
    sExt := psInput
    if (iDelimPos > 0) {
        sBasic := SubStr(psInput, 1, iDelimPos - 1)
        loop parse sBasic {
            if (Ord(A_LoopField) >= 0x80)
                throw Error("non-basic code point in literal part")
            aOut.Push(Ord(A_LoopField))
        }
        sExt := SubStr(psInput, iDelimPos + 1)
    }
    iLen := StrLen(sExt)
    iIdx := 1
    while (iIdx <= iLen) {
        iOldI := iI
        iW := 1
        iK := PUNY_BASE
        loop {
            if (iIdx > iLen)
                throw Error("bad Punycode: ran out of digits")
            iDigit := fiCharToDigit(SubStr(sExt, iIdx, 1))
            if (iDigit < 0)
                throw Error("bad Punycode digit")
            iIdx += 1
            iI += iDigit * iW
            if (iK <= iBias)
                iT := PUNY_TMIN
            else if (iK >= iBias + PUNY_TMAX)
                iT := PUNY_TMAX
            else
                iT := iK - iBias
            if (iDigit < iT)
                break
            iW *= (PUNY_BASE - iT)
            iK += PUNY_BASE
        }
        iOutLen := aOut.Length + 1
        iBias := fiAdapt(iI - iOldI, iOutLen, iOldI = 0)
        iN += iI // iOutLen
        iI := Mod(iI, iOutLen)
        aOut.InsertAt(iI + 1, iN)
        iI += 1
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
    for iI, sLabel in aParts {
        sOutLabel := sLabel
        if (sLabel != "" && flHasNonAscii(sLabel))
            sOutLabel := "xn--" fsPunyEncode(sLabel)
        sResult .= (iI > 1 ? "." : "") sOutLabel
    }
    return sResult
}

fsToUnicode(psDomain) {
    aParts := StrSplit(psDomain, ".")
    sResult := ""
    for iI, sLabel in aParts {
        sOutLabel := sLabel
        if (SubStr(StrLower(sLabel), 1, 4) = "xn--") {
            try
                sOutLabel := fsPunyDecode(SubStr(sLabel, 5))
            catch
                sOutLabel := sLabel
        }
        sResult .= (iI > 1 ? "." : "") sOutLabel
    }
    return sResult
}

; =============================================================================
;  Confusables (homograph) maps
; =============================================================================
foConfusables() {
    static o := ""
    if (o != "")
        return o
    o := Map(
        "a", 0x0430, "c", 0x0441, "e", 0x0435, "i", 0x0456, "j", 0x0458,
        "o", 0x043E, "p", 0x0440, "s", 0x0455, "x", 0x0445, "y", 0x0443,
        "d", 0x0501, "h", 0x04BB, "q", 0x051B,
        "A", 0x0410, "B", 0x0412, "C", 0x0421, "E", 0x0415, "H", 0x041D,
        "I", 0x0406, "J", 0x0408, "K", 0x041A, "M", 0x041C, "O", 0x041E,
        "P", 0x0420, "S", 0x0405, "T", 0x0422, "X", 0x0425, "Y", 0x0423
    )
    return o
}

foDeconfuse() {
    static o := ""
    if (o != "")
        return o
    o := Map()
    for sAscii, iCp in foConfusables()
        o[iCp] := sAscii
    return o
}

fsScriptOf(piCp) {
    if (piCp < 0x80)
        return "Latin (ASCII)"
    if (piCp >= 0x0370 && piCp <= 0x03FF)
        return "Greek"
    if (piCp >= 0x0400 && piCp <= 0x04FF)
        return "Cyrillic"
    if (piCp >= 0x0530 && piCp <= 0x058F)
        return "Armenian"
    if (piCp >= 0x0100 && piCp <= 0x024F)
        return "Latin Extended"
    if (piCp >= 0x4E00 && piCp <= 0x9FFF)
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
    oMap := foConfusables()
    sUniOut := ""
    sChanged := ""
    iSwaps := 0
    loop parse psInput {
        sCh := A_LoopField
        if (sCh != "." && oMap.Has(sCh)) {
            iCp := oMap[sCh]
            sUniOut .= Chr(iCp)
            iSwaps += 1
            sChanged .= (sChanged != "" ? ", " : "") sCh " -> " Chr(iCp) " (U+" Format("{:04X}", iCp) ")"
        } else {
            sUniOut .= sCh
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
    oDe := foDeconfuse()
    oSeen := Map()
    aScripts := []
    sSkeleton := ""
    for iI, iCp in faCodePoints(sUni) {
        sScript := fsScriptOf(iCp)
        if (!oSeen.Has(sScript)) {
            oSeen[sScript] := true
            aScripts.Push(sScript)
        }
        sSkeleton .= oDe.Has(iCp) ? oDe[iCp] : Chr(iCp)
    }
    iLetterScripts := 0
    sScriptsLine := ""
    for iI, sScript in aScripts {
        if (sScript != "Other")
            iLetterScripts += 1
        sScriptsLine .= (iI > 1 ? ", " : "") sScript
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
    oDe := foDeconfuse()
    sNorm := RegExReplace(psText, "[\s,;:<>()\[\]{}" . Chr(34) . "']+", "`n")
    for iI, sTok in StrSplit(sNorm, "`n") {
        if (sTok = "")
            continue
        if (InStr(StrLower(sTok), "xn--"))
            return sTok
        lHasConf := false
        lHasAscii := false
        lHasNon := false
        lHasDot := InStr(sTok, ".") > 0
        for iJ, iCp in faCodePoints(sTok) {
            if (oDe.Has(iCp))
                lHasConf := true
            if ((iCp >= 0x41 && iCp <= 0x5A) || (iCp >= 0x61 && iCp <= 0x7A))
                lHasAscii := true
            else if (iCp >= 0x80)
                lHasNon := true
        }
        if (lHasConf && (lHasDot || (lHasAscii && lHasNon)))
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
    oT := A_TrayMenu
    oT.Delete()
    oT.Add(fsLoc("trayOpen"), (*) => fShowMain())
    oT.Add()
    oT.Add(fsLoc("trayMonitor"), fToggleMonitor)
    oT.Add()
    oT.Add(fsLoc("trayExit"), (*) => ExitApp())
    oT.Default := fsLoc("trayOpen")
    oT.ClickCount := 1          ; single click on the tray icon opens the window
    if (lMonitor)
        oT.Check(fsLoc("trayMonitor"))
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
hInput := ""
hResult := ""
hStatus := ""
hLang := ""
iCurW := 664
sCurMsg := ""

fBuildGui() {
    global oGui, hInput, hResult, hStatus, hLang, sAppName, sLang
    oGui := Gui("+Resize +MinSize560x400", sAppName)
    oGui.MarginX := 12
    oGui.MarginY := 12
    oGui.SetFont("s10", "Segoe UI")

    oGui.AddText("xm", fsLoc("inputLbl"))
    hInput := oGui.AddEdit("xm w640 r2 +WantReturn", "")

    oGui.AddButton("xm w150", fsLoc("toPuny")).OnEvent("Click", (*) => fRun("puny"))
    oGui.AddButton("x+8 w150", fsLoc("toUni")).OnEvent("Click", (*) => fRun("uni"))
    oGui.AddButton("x+8 w150", fsLoc("makeLook")).OnEvent("Click", (*) => fRun("look"))
    oGui.AddButton("x+8 w130", fsLoc("inspect")).OnEvent("Click", (*) => fRun("inspect"))

    oGui.AddText("xm", fsLoc("resultLbl"))
    hResult := oGui.AddEdit("xm w640 r9 +ReadOnly +Wrap", "")

    oGui.AddButton("xm w150", fsLoc("copyBtn")).OnEvent("Click", (*) => fCopy())
    oGui.AddButton("x+8 w110", fsLoc("clearBtn")).OnEvent("Click", (*) => fClear())
    hLang := oGui.AddDropDownList("x+8 yp w120 Choose" (sLang = "pt" ? 2 : 1), ["English", "Português"])
    hLang.OnEvent("Change", fOnLang)

    hStatus := oGui.AddStatusBar()
    hStatus.OnEvent("Click", fOnStatusClick)
    fLayoutStatusParts()
    fSetStatus(fsLoc("ready"))

    oGui.OnEvent("Size", fOnSize)
    oGui.OnEvent("Close", fOnClose)
    oGui.Title := fsLoc("title")
}

; Open (build if needed), prefill from clipboard, highlight any suspicious part.
fShowMain() {
    global oGui, hInput, hResult, iCurW
    if (!oGui)
        fBuildGui()
    sClip := ""
    try sClip := A_Clipboard
    sHit := ""
    if (sClip != "" && StrLen(sClip) <= 4000) {
        hInput.Value := sClip
        sHit := fsDetectSuspicious(sClip)
        if (sHit != "")
            hResult.Value := fsOpInspect(sHit)
    }
    oGui.Show("w" iCurW)
    try hInput.Focus()
    if (sHit != "")
        fSelectInInput(sHit)
    fSetStatus(sHit != "" ? fsLoc("yes") : fsLoc("ready"))
}

fSelectInInput(psSub) {
    global hInput
    iPos := InStr(hInput.Value, psSub)
    if (!iPos)
        return
    try {
        hInput.Focus()
        SendMessage(0x00B1, iPos - 1, iPos - 1 + StrLen(psSub), hInput)   ; EM_SETSEL
    }
}

fRun(psOp) {
    global hInput, hResult
    sIn := Trim(hInput.Value, " `t`r`n")
    if (sIn = "") {
        fSetStatus(fsLoc("empty"))
        return
    }
    try {
        switch psOp {
            case "puny":    sOut := fsOpToPunycode(sIn)
            case "uni":     sOut := fsOpToUnicode(sIn)
            case "look":    sOut := fsOpMakeLookAlike(sIn)
            case "inspect": sOut := fsOpInspect(sIn)
            default:        sOut := ""
        }
    } catch as e {
        sOut := "Error: " e.Message
    }
    hResult.Value := sOut
    fSetStatus(fsLoc("ready"))
}

fCopy() {
    global hResult, lIgnoreClip
    if (hResult.Value = "")
        return
    lIgnoreClip := true      ; don't let our own copy trigger a toast
    A_Clipboard := hResult.Value
    fSetStatus(fsLoc("copied"))
}

fClear() {
    global hInput, hResult
    hInput.Value := ""
    hResult.Value := ""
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
    global oGui, hInput, hResult, iCurW
    sIn := hInput.Value
    sRes := hResult.Value
    oGui.Destroy()
    fBuildTray()
    fBuildGui()
    hInput.Value := sIn
    hResult.Value := sRes
    oGui.Show("w" iCurW)
}

fOnSize(poGui, piMinMax, piW, piH) {
    global hInput, hResult, iCurW
    if (piMinMax = -1)
        return
    iCurW := piW
    iW := piW - 24
    hInput.Move(, , iW)
    hResult.Move(, , iW)
    fLayoutStatusParts()
}

; --- Status bar version (parts: messages | version | grip pad) ---------------
fLayoutStatusParts() {
    global hStatus, sAppVersion, sCurMsg, iCurW
    if (!hStatus)
        return
    iVerW := fiTextWidthPx(sAppVersion) + 16
    iGrip := SysGet(2) + 4                 ; SM_CXVSCROLL + 4
    iMsgW := iCurW - iVerW - iGrip
    if (iMsgW < 60)
        iMsgW := 60
    hStatus.SetParts(iMsgW, iVerW)         ; 3rd (auto) part = grip pad
    hStatus.SetText(sCurMsg, 1)
    hStatus.SetText("`t`t" sAppVersion, 2) ; right-aligned, off the grip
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
    global hStatus, sCurMsg
    sCurMsg := psText
    if (hStatus)
        hStatus.SetText(psText, 1)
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
