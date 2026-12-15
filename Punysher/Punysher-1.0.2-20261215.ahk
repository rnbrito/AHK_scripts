#Requires AutoHotkey v2.0
#SingleInstance Off   ; own single-instance logic: see flForwardToRunning
;@Ahk2Exe-Base ..\v2\AutoHotkey64.exe   ; v2 Unicode 64-bit base, relative to Ahk2Exe's folder
;@Ahk2Exe-SetMainIcon Punysher.ico

; =============================================================================
;  Punysher - Punycode / IDN converter + clipboard homograph alert
; -----------------------------------------------------------------------------
;  Version 1.0.2 - 2026-12-15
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
;            or a mixed-script token), it shows an alert popup (bottom-right,
;            since 1.0.2 an own window: Yes = replace it in the clipboard with
;            the safe ASCII text, No, Open Punysher; click on the text = Open).
;          * Clicking the tray icon opens the converter window; when the clipboard
;            holds a suspicious domain, only that domain is filled in (selected)
;            with an Inspect report already shown (since 1.0.2 other clipboard
;            text is not pasted).
;
;  This is a local, offline text tool. It makes no network request and writes no
;  files. Intended for security awareness, testing anti-phishing filters, and
;  checking look-alikes of your own domains.
;
;  Changelog
;    1.0.2 (2026-12-15) - window layout redone to the project standard: controls
;                         aligned on a 10/6 grid and resized with the window
;                         (action buttons share the width, result box takes the
;                         height), Copy/Clear on the bottom row with the language
;                         selector in the bottom-right corner, input/result in
;                         Consolas; language change relabels in place (no
;                         rebuild); status-bar version from FileNameNormalizer
;                         (real text width, tooltip, click on the text copies).
;                         Opening the window no longer pastes any clipboard
;                         text: only a Punycode / look-alike domain found in the
;                         clipboard is put in the input box (and inspected).
;                         Alert is now an own popup (bottom-right, no focus
;                         steal, 20 s) instead of a Windows toast: shows the
;                         copied / displayed / safe text, Yes = replace the
;                         domain in the clipboard with the safe ASCII text, No,
;                         Open Punysher; clicking the text opens the window.
;                         Alert is a NATIVE Windows toast with buttons (Yes, use
;                         safe text / No / Open Punysher; body click = Open),
;                         through WinRT with no library: per-user registration
;                         of an AppUserModelID + the "punysher:" URL protocol
;                         (HKCU, rewritten at every start). The own popup above
;                         is only the fallback when Windows will not show the
;                         toast (notifications off). #SingleInstance Off with
;                         own logic: a "punysher:" start hands the action to the
;                         running instance; a plain second start replaces it.
;                         Detection also splits URLs (/ \ ? # @ = & |), so the
;                         host of "https://xn--...com/path" is found by itself.
;                         Alert has no timeout (toast scenario "reminder"; the
;                         popup no longer closes after 20 s): it stays until a
;                         button is used, and is taken down as soon as the
;                         alerted text leaves the clipboard.
;                         Alert shows the SOURCE of the copy: the program that
;                         wrote the clipboard (GetClipboardOwner) and the active
;                         window (program + title) at that moment; both shown
;                         when they differ (text set by a background program).
;                         All messages (start, "replaced", "clipboard changed")
;                         use the same Punysher toast instead of TrayTip, with
;                         the cop logo (Punysher-toast.png, 96 px, embedded by
;                         FileInstall, copied to %AppData%\Punysher) beside the
;                         text and in the toast header; the popup shows it 32 px
;                         in its top-right corner.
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
;    Runs in the tray. Copy a domain anywhere; an alert popup warns if it looks
;    spoofed and offers to replace it in the clipboard with the safe ASCII text.
;    Click the tray icon (or tray menu > Open) to open the converter; if the
;    clipboard holds a Punycode / look-alike domain, it comes already filled in
;    and inspected (other clipboard text is not pasted). In the window:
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
;    - Tray + clipboard watchdog (fBuildTray, fOnClip, fsDetectSuspicious, fShowAlert, ...)
;    - GUI (fBuildGui, fApplyTexts, fOnSize, handlers) + class CStatusVersion
;
;  Naming: s string, i int, n float, l bool, a array, o object/Map, h handle,
;  x any; params p+type; functions f + return-type letter; classes C+Name.
; =============================================================================

sAppName    := "Punysher"
sAppVersion := "1.0.2"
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
    "alCopied",    ["Copied:", "Copiado:"],
    "alShows",     ["Shows as:", "Aparece como:"],
    "alSafe",      ["Safe text:", "Texto seguro:"],
    "alAsk",       ["Replace it in the clipboard with the safe text?", "Trocar na área de transferência pelo texto seguro?"],
    "alYes",       ["Yes", "Sim"],
    "alYesToast",  ["Yes, use safe text", "Sim, usar texto seguro"],
    "alStale",     ["The clipboard changed since the alert: nothing replaced.", "A área de transferência mudou desde o alerta: nada foi trocado."],
    "alNo",        ["No", "Não"],
    "alClose",     ["Close", "Fechar"],
    "alOpen",      ["Open Punysher", "Abrir Punysher"],
    "alSource",    ["Source:", "Origem:"],
    "alSetBy",     ["set by", "gravado por"],
    "alActive",    ["active window:", "janela ativa:"],
    "alFixed",     ["Clipboard replaced with the safe text", "Área de transferência trocada pelo texto seguro"],
    "trayTipRun",  ["Watching the clipboard for spoofed domains. Click the tray icon to open.", "De olho em domínios falsos na área de transferência. Clique no ícone da bandeja para abrir."],
    "versionCopied", ["copied", "copiado"]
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
    ; separators also cut URLs into host parts ("https://xn--x.com/login?a=b" -> "xn--x.com")
    sNorm := RegExReplace(psText, "[\s,;:<>()\[\]{}/\\?#@=&|" . Chr(34) . "']+", "`n")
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
    if (piType = 0)
        fClearAlert()               ; clipboard emptied: the alert has nothing left to warn about
    if (!lMonitor || piType != 1)
        return
    sText := ""
    try sText := A_Clipboard
    fClearAlertIfStale(sText)       ; the alerted text left the clipboard: take the toast down
    if (sText = "" || StrLen(sText) > 4000)
        return
    sHit := fsDetectSuspicious(sText)
    if (sHit = "" || sHit = sLastDetected)
        return
    sLastDetected := sHit
    fShowAlert(sText, sHit, fsClipSource())
}

; ASCII "skeleton" of a domain: xn-- labels decoded, look-alike letters mapped back to Latin.
fsSafeText(psDomain) {
    oDeconfuse := foDeconfuse()
    sSkeleton := ""
    for iPos, iCodePoint in faCodePoints(fsToUnicode(psDomain))
        sSkeleton .= oDeconfuse.Has(iCodePoint) ? oDeconfuse[iCodePoint] : Chr(iCodePoint)
    return sSkeleton
}

; -----------------------------------------------------------------------------
;  Alert popup (own window instead of a Windows toast: Windows toasts from
;  the tray cannot carry Yes/No buttons, and they vanish silently when
;  notifications / Focus assist are off). Bottom-right corner, above the tray,
;  never steals focus. No timeout: it stays while the alerted text is in the
;  clipboard (fClearAlertIfStale closes it once the clipboard changes).
;    Yes  : replace the domain in the clipboard with its safe ASCII text.
;    No   : just close.
;    Open : open the converter (same rule as the tray click).
;    Click on the text: same as Open.
; -----------------------------------------------------------------------------
oAlertGui := ""

fShowAlertPopup(psClipText, psHit, psSource := "") {
    global oAlertGui
    fCloseAlert()
    sUni := fsToUnicode(psHit)
    sSafe := fsSafeText(psHit)
    lCanFix := (sSafe != psHit)

    oAlertGui := Gui("+AlwaysOnTop -Caption +ToolWindow +Border +Owner", "Punysher alert")
    oAlertGui.BackColor := "FFFFFF"
    oAlertGui.MarginX := 12
    oAlertGui.MarginY := 10
    oAlertGui.SetFont("s10 Bold", "Segoe UI")
    oTitle := oAlertGui.AddText("xm ym w300 cB00000", "⚠ " fsLoc("toastTitle"))
    oAlertGui.SetFont("s9 Norm", "Segoe UI")
    aClickables := [oTitle]
    aClickables.Push(oAlertGui.AddText("xm y+6 w90", fsLoc("alCopied")))
    oAlertGui.SetFont("s10", "Consolas")
    aClickables.Push(oAlertGui.AddText("x+4 yp-1 w246", psHit))
    if (sUni != psHit) {
        oAlertGui.SetFont("s9", "Segoe UI")
        aClickables.Push(oAlertGui.AddText("xm y+4 w90", fsLoc("alShows")))
        oAlertGui.SetFont("s10", "Consolas")
        aClickables.Push(oAlertGui.AddText("x+4 yp-1 w246", sUni))
    }
    if (lCanFix) {
        oAlertGui.SetFont("s9", "Segoe UI")
        aClickables.Push(oAlertGui.AddText("xm y+4 w90", fsLoc("alSafe")))
        oAlertGui.SetFont("s10 Bold", "Consolas")
        aClickables.Push(oAlertGui.AddText("x+4 yp-1 w246 c006000", sSafe))
    }
    if (psSource != "") {
        oAlertGui.SetFont("s9 Norm", "Segoe UI")
        aClickables.Push(oAlertGui.AddText("xm y+4 w90", fsLoc("alSource")))
        aClickables.Push(oAlertGui.AddText("x+4 yp w246 c606060", psSource))
    }
    if (lCanFix) {
        oAlertGui.SetFont("s9 Norm", "Segoe UI")
        aClickables.Push(oAlertGui.AddText("xm y+8 w340", fsLoc("alAsk")))
        oYesBtn := oAlertGui.AddButton("xm y+8 w84 h26 Default", fsLoc("alYes"))
        oYesBtn.OnEvent("Click", (*) => fAlertFix())
        oNoBtn := oAlertGui.AddButton("x+6 w84 h26", fsLoc("alNo"))
    } else {
        oAlertGui.SetFont("s9 Norm", "Segoe UI")
        oNoBtn := oAlertGui.AddButton("xm y+10 w84 h26", fsLoc("alClose"))
    }
    oNoBtn.OnEvent("Click", (*) => fCloseAlert())
    oOpenBtn := oAlertGui.AddButton("x+6 w120 h26", fsLoc("alOpen"))
    oOpenBtn.OnEvent("Click", (*) => (fCloseAlert(), fShowMain()))
    for iPos, oCtrl in aClickables
        oCtrl.OnEvent("Click", (*) => (fCloseAlert(), fShowMain()))
    oAlertGui.OnEvent("Escape", (*) => fCloseAlert())
    if (FileExist(sToastLogo))      ; the cop, small, in the top-right corner (added last: no layout shift)
        oAlertGui.AddPicture("x" (12 + 340 - 32) " y8 w32 h32", sToastLogo)

    ; place it at the bottom-right of the primary monitor's work area (above the taskbar)
    oAlertGui.Show("Hide AutoSize")
    oRect := Buffer(16, 0)
    DllCall("GetWindowRect", "Ptr", oAlertGui.Hwnd, "Ptr", oRect)     ; real pixels, works while hidden
    iAlertW := NumGet(oRect, 8, "Int") - NumGet(oRect, 0, "Int")
    iAlertH := NumGet(oRect, 12, "Int") - NumGet(oRect, 4, "Int")
    MonitorGetWorkArea(MonitorGetPrimary(), , , &iWorkRight, &iWorkBottom)
    oAlertGui.Show("NoActivate x" (iWorkRight - iAlertW - 12) " y" (iWorkBottom - iAlertH - 12))
    SoundPlay("*48")     ; the system "exclamation" sound
}

fCloseAlert(*) {
    global oAlertGui
    if (IsObject(oAlertGui)) {
        try oAlertGui.Destroy()
        oAlertGui := ""
    }
}

; -----------------------------------------------------------------------------
;  Alert dispatcher: native Windows toast with buttons first; when Windows
;  refuses it (notifications off for Punysher / for the user, WinRT error),
;  the own popup below is shown instead.
; -----------------------------------------------------------------------------
sAlertClip := ""        ; clipboard text the last alert was about
sAlertHit := ""         ; the suspicious domain in it
sAlertSafe := ""        ; its safe ASCII text

fShowAlert(psClipText, psHit, psSource := "") {
    global sAlertClip, sAlertHit, sAlertSafe
    sAlertClip := psClipText
    sAlertHit := psHit
    sAlertSafe := fsSafeText(psHit)
    if (!CToast.flShow(fsAlertToastXml(psHit, fsToUnicode(psHit), sAlertSafe, psSource)))
        fShowAlertPopup(psClipText, psHit, psSource)
}

; Where the clipboard text came from, read at the moment of the change:
;   - the clipboard OWNER (GetClipboardOwner: the window that put the data there) -> its program;
;   - the ACTIVE window (what the user was operating) -> its program + title.
; Same program: "chrome.exe - <title>". Different (a program wrote the clipboard by itself, or in
; the background): "set by X.exe · active window: Y.exe - <title>". "" when nothing is known.
fsClipSource() {
    sOwnerExe := ""
    hOwner := DllCall("GetClipboardOwner", "Ptr")
    if (hOwner)
        try sOwnerExe := WinGetProcessName("ahk_id " hOwner)     ; hidden owners found too (DetectHiddenWindows on)
    sActiveExe := "", sActiveTitle := ""
    try {
        hActive := WinExist("A")
        if (hActive) {
            sActiveExe := WinGetProcessName("ahk_id " hActive)
            sActiveTitle := WinGetTitle("ahk_id " hActive)
        }
    }
    if (StrLen(sActiveTitle) > 70)
        sActiveTitle := SubStr(sActiveTitle, 1, 67) "..."
    sActive := sActiveExe (sActiveTitle != "" ? " - " sActiveTitle : "")
    if (sOwnerExe = "" || sOwnerExe = sActiveExe)
        return (sActive != "") ? sActive : sOwnerExe
    return fsLoc("alSetBy") " " sOwnerExe (sActive != "" ? " · " fsLoc("alActive") " " sActive : "")
}

; Toast XML: body click / "Open" = punysher:open, "Yes" = punysher:fix, "No" = system dismiss.
; scenario="reminder": no timeout, the toast stays on screen until a button is used (or until
; fClearAlertIfStale takes it down because the alerted text left the clipboard).
fsAlertToastXml(psHit, psUni, psSafe, psSource := "") {
    sXml := '<toast launch="punysher:open" activationType="protocol" scenario="reminder">'
          . '<visual><binding template="ToastGeneric">' fsToastLogoXml()
          . '<text>' fsXmlEscape(fsLoc("toastTitle")) '</text>'
          . '<text>' fsXmlEscape(fsLoc("alCopied") " " psHit) '</text>'
    sLine3 := ""
    if (psUni != psHit)
        sLine3 := fsLoc("alShows") " " psUni
    if (psSafe != psHit)
        sLine3 .= (sLine3 != "" ? "`n" : "") fsLoc("alSafe") " " psSafe
    if (sLine3 != "")
        sXml .= '<text>' fsXmlEscape(sLine3) '</text>'
    if (psSource != "")                 ; small line at the bottom of the toast
        sXml .= '<text placement="attribution">' fsXmlEscape(fsLoc("alSource") " " psSource) '</text>'
    sXml .= '</binding></visual><actions>'
    if (psSafe != psHit)
        sXml .= '<action content="' fsXmlEscape(fsLoc("alYesToast")) '" activationType="protocol" arguments="punysher:fix"/>'
              . '<action content="' fsXmlEscape(fsLoc("alNo")) '" activationType="system" arguments="dismiss"/>'
    sXml .= '<action content="' fsXmlEscape(fsLoc("alOpen")) '" activationType="protocol" arguments="punysher:open"/>'
          . '</actions><audio src="ms-winsoundevent:Notification.Default"/></toast>'
    return sXml
}

; Takes the alert (toast and popup) down and forgets it, so the same domain alerts again if copied again.
fClearAlert() {
    global sLastDetected, sAlertClip, sAlertHit, sAlertSafe
    CToast.fHideLast()
    fCloseAlert()
    sLastDetected := ""
    sAlertClip := "", sAlertHit := "", sAlertSafe := ""
}

; Clears the alert when the clipboard no longer holds the text it was about.
fClearAlertIfStale(psClipNow) {
    global sAlertClip
    if (sAlertClip != "" && psClipNow != sAlertClip)
        fClearAlert()
}

; -----------------------------------------------------------------------------
;  Every Punysher message goes through the same Punysher toast (name + cop icon
;  in the header, cop logo beside the text); TrayTip only when Windows refuses it.
; -----------------------------------------------------------------------------
sToastLogo := A_AppData "\Punysher\Punysher-toast.png"

; Puts the 96 px cop picture where Windows can read it (embedded in the .exe by Ahk2Exe).
fPrepareToastLogo() {
    global sToastLogo
    try {
        DirCreate(A_AppData "\Punysher")
        FileInstall("Punysher-toast.png", sToastLogo, 1)
    }
}

; The cop logo element of a toast ("" when the picture is missing).
fsToastLogoXml() {
    global sToastLogo
    if (!FileExist(sToastLogo))
        return ""
    return '<image placement="appLogoOverride" src="' fsXmlEscape("file:///" StrReplace(sToastLogo, "\", "/")) '"/>'
}

; A plain info message in the Punysher toast (no buttons; click opens the window).
fNotify(psTitle, psBody) {
    sXml := '<toast launch="punysher:open" activationType="protocol">'
          . '<visual><binding template="ToastGeneric">' fsToastLogoXml()
          . '<text>' fsXmlEscape(psTitle) '</text>'
          . '<text>' fsXmlEscape(psBody) '</text>'
          . '</binding></visual><audio silent="true"/></toast>'
    if (!CToast.flShow(sXml, false))
        TrayTip(psBody, psTitle, 0x11)
}

fsXmlEscape(psText) {
    sOut := StrReplace(psText, "&", "&amp;")
    sOut := StrReplace(sOut, "<", "&lt;")
    sOut := StrReplace(sOut, ">", "&gt;")
    sOut := StrReplace(sOut, '"', "&quot;")
    return StrReplace(sOut, "'", "&apos;")
}

; "Yes" (toast or popup): put the safe ASCII text in place of the suspicious domain in the
; clipboard, but only while the clipboard still holds the text the alert was about.
fAlertFix() {
    global lIgnoreClip, sLastDetected, sAlertClip, sAlertHit, sAlertSafe
    fCloseAlert()
    sNow := ""
    try sNow := A_Clipboard
    if (sAlertHit = "" || sNow != sAlertClip) {
        fNotify(sAppName, fsLoc("alStale"))
        return
    }
    sFixed := StrReplace(sAlertClip, sAlertHit, sAlertSafe)
    sMsg := sAlertHit " → " sAlertSafe
    fClearAlert()
    lIgnoreClip := true            ; our own clipboard change must not re-trigger the alert
    A_Clipboard := sFixed
    fNotify(fsLoc("alFixed"), sMsg)
}

; -----------------------------------------------------------------------------
;  CToast - native Windows 10/11 toast through WinRT (no library, no shortcut).
;  Punysher is registered per user (HKCU, no admin) as:
;    - an AppUserModelID (Software\Classes\AppUserModelId\<id>: DisplayName +
;      IconUri), which lets an unpackaged program show toasts under its own name;
;    - the URL protocol "punysher:" (Software\Classes\punysher), which the toast
;      buttons launch; the new instance hands the action to the running one
;      (see fForwardToRunning) and exits.
;  Registration is rewritten on every start, so a moved script/exe keeps working.
; -----------------------------------------------------------------------------
class CToast {
    static sAppId := "Punysher.ClipboardWatch"
    static oLastToast := ""         ; the toast on screen (kept so it can be taken down)
    static oLastNotifier := ""

    ; Takes the last toast off the screen / Action Center (no error if already gone).
    static fHideLast() {
        if (IsObject(CToast.oLastToast) && IsObject(CToast.oLastNotifier))
            try ComCall(7, CToast.oLastNotifier, "Ptr", CToast.oLastToast)       ; Hide
        CToast.oLastToast := "", CToast.oLastNotifier := ""
    }

    static fRegister() {
        sAumidKey := "HKCU\Software\Classes\AppUserModelId\" CToast.sAppId
        RegWrite(sAppName, "REG_SZ", sAumidKey, "DisplayName")
        if (FileExist(sToastLogo))                      ; header icon of every Punysher toast
            RegWrite(sToastLogo, "REG_SZ", sAumidKey, "IconUri")
        sCommand := A_IsCompiled
            ? '"' A_ScriptFullPath '" "%1"'
            : '"' A_AhkPath '" "' A_ScriptFullPath '" "%1"'
        sProtoKey := "HKCU\Software\Classes\punysher"
        RegWrite("URL:Punysher", "REG_SZ", sProtoKey)
        RegWrite("", "REG_SZ", sProtoKey, "URL Protocol")
        RegWrite(sCommand, "REG_SZ", sProtoKey "\shell\open\command")
    }

    ; Shows the toast; false when Windows will not show it (caller falls back).
    ;   plAlert - true: it is THE alert (replaces the previous one, kept so it can be taken down);
    ;             false: a plain info toast that leaves the alert alone.
    static flShow(psXml, plAlert := true) {
        try {
            oXml := CToast.foActivate("Windows.Data.Xml.Dom.XmlDocument")
            oXmlIo := ComObjQuery(oXml, "{6CD0E74E-EE65-4489-9EBF-CA43E87BA637}")   ; IXmlDocumentIO
            hXml := CToast.fhString(psXml)
            try ComCall(6, oXmlIo, "Ptr", hXml)                                      ; LoadXml
            finally CToast.fFreeString(hXml)
            oXmlDoc := ComObjQuery(oXml, "{F7F3A506-1E87-42D6-BCFB-B8C809FA5494}")  ; IXmlDocument

            oFactory := CToast.foFactory("Windows.UI.Notifications.ToastNotification", "{04124B20-82C6-4229-B109-FD9ED4662B53}")
            ComCall(6, oFactory, "Ptr", oXmlDoc, "Ptr*", &iToastPtr := 0)             ; CreateToastNotification
            oToast := ComValue(13, iToastPtr)

            oManager := CToast.foFactory("Windows.UI.Notifications.ToastNotificationManager", "{50AC103F-D235-4598-BBEF-98FE4D1A3AD4}")
            hId := CToast.fhString(CToast.sAppId)
            try ComCall(7, oManager, "Ptr", hId, "Ptr*", &iNotifierPtr := 0)         ; CreateToastNotifierWithId
            finally CToast.fFreeString(hId)
            oNotifier := ComValue(13, iNotifierPtr)

            ComCall(8, oNotifier, "Int*", &iSetting := 0)                            ; get_Setting
            if (iSetting != 0)                                                       ; 0 = Enabled
                return false
            if (plAlert)
                CToast.fHideLast()                                                   ; one alert at a time
            ComCall(6, oNotifier, "Ptr", oToast)                                     ; Show
            if (plAlert)
                CToast.oLastToast := oToast, CToast.oLastNotifier := oNotifier
            return true
        } catch {
            return false
        }
    }

    static foActivate(psClass) {
        hClass := CToast.fhString(psClass)
        try DllCall("combase\RoActivateInstance", "Ptr", hClass, "Ptr*", &iObjPtr := 0, "HRESULT")
        finally CToast.fFreeString(hClass)
        return ComValue(13, iObjPtr)
    }

    static foFactory(psClass, psIid) {
        oIid := Buffer(16, 0)
        DllCall("ole32\CLSIDFromString", "WStr", psIid, "Ptr", oIid, "HRESULT")
        hClass := CToast.fhString(psClass)
        try DllCall("combase\RoGetActivationFactory", "Ptr", hClass, "Ptr", oIid, "Ptr*", &iFactoryPtr := 0, "HRESULT")
        finally CToast.fFreeString(hClass)
        return ComValue(13, iFactoryPtr)
    }

    static fhString(psText) {
        DllCall("combase\WindowsCreateString", "WStr", psText, "UInt", StrLen(psText), "Ptr*", &hString := 0, "HRESULT")
        return hString
    }

    static fFreeString(phString) {
        DllCall("combase\WindowsDeleteString", "Ptr", phString)
    }
}

; -----------------------------------------------------------------------------
;  One running instance + "punysher:" actions
;  (#SingleInstance Off: a second start either hands a toast action to the running
;  instance, or replaces it like #SingleInstance Force did.)
; -----------------------------------------------------------------------------
sIpcTitle := "Punysher IPC window"
iIpcMsg := 0x8000 + 0x5D1      ; WM_APP + n
oIpcGui := ""

; Returns the HWND of the running instance's IPC window, or 0.
fiFindRunning() {
    global sIpcTitle
    return WinExist(sIpcTitle " ahk_class AutoHotkeyGUI")      ; hidden window: DetectHiddenWindows is on
}

; Called first at start. psAction: "open", "fix" or "" (plain start).
; Returns true when the action went to the running instance (this one must exit).
flForwardToRunning(psAction) {
    global iIpcMsg
    hRunning := fiFindRunning()
    if (!hRunning)
        return false
    if (psAction = "") {             ; plain second start: ask the old one to quit, then carry on
        try PostMessage(iIpcMsg, 3, 0, , "ahk_id " hRunning)
        try WinWaitClose("ahk_id " hRunning, , 3)
        return false
    }
    try PostMessage(iIpcMsg, psAction = "fix" ? 1 : 2, 0, , "ahk_id " hRunning)
    return true
}

fCreateIpcWindow() {
    global oIpcGui, sIpcTitle, iIpcMsg
    oIpcGui := Gui("+ToolWindow", sIpcTitle)      ; never shown
    OnMessage(iIpcMsg, fOnIpc)
}

fOnIpc(pwParam, plParam, piMsg, phWnd) {
    switch pwParam {
        case 1: SetTimer(fAlertFix, -10)
        case 2: SetTimer(fShowMain, -10)
        case 3: ExitApp()
    }
    return 1
}

; "punysher:fix" / "punysher:open" from the command line -> "fix" / "open", else "".
fsProtocolAction() {
    for iPos, sArg in A_Args {
        sArgLower := StrLower(Trim(sArg, ' "/'))
        if (SubStr(sArgLower, 1, 9) = "punysher:")
            return InStr(sArgLower, "fix") ? "fix" : "open"
    }
    return ""
}


; =============================================================================
;  GUI
; -----------------------------------------------------------------------------
;  Layout (client units, margins 10, 6 between controls), everything resized in fOnSize:
;    label / input box (full width)
;    4 action buttons sharing the full width
;    label / result box (full width, takes the remaining height)
;    bottom row: Copy result, Clear ... language selector in the bottom-right corner
;    status bar: messages | version (right-aligned) | empty part under the size grip
; =============================================================================
oGui := ""
oInputLbl := ""
oInputEdit := ""
aActionBtns := []
oResultLbl := ""
oResultEdit := ""
oCopyBtn := ""
oClearBtn := ""
oLangList := ""
oStatusBar := ""
sCurMsg := ""
lGuiShown := false

iGuiMargin := 10
iGuiGap := 6
iBtnH := 26
iInputH := 48
iFooterH := 32          ; bottom button row (button + gap above the status bar)
iStatusH := 23

fBuildGui() {
    global oGui, oInputLbl, oInputEdit, aActionBtns, oResultLbl, oResultEdit
    global oCopyBtn, oClearBtn, oLangList, oStatusBar, sAppName, sLang
    global iGuiMargin, iGuiGap, iBtnH, iInputH
    oGui := Gui("+Resize +MinSize560x380", sAppName)
    oGui.SetFont("s9", "Segoe UI")
    oGui.OnEvent("Size", fOnSize)
    oGui.OnEvent("Close", fOnClose)

    ; positions here are only the starting point: fOnSize places everything
    oInputLbl := oGui.AddText("x10 y10 w300 h18")
    oGui.SetFont("s10", "Consolas")                  ; fixed font: look-alike letters easier to compare
    oInputEdit := oGui.AddEdit("x10 y30 w620 h" iInputH " +Multi +WantReturn -VScroll")
    oGui.SetFont("s9", "Segoe UI")

    aActionBtns := []
    for sOp in ["puny", "uni", "look", "inspect"] {
        oBtn := oGui.AddButton("x10 y84 w150 h" iBtnH)
        oBtn.OnEvent("Click", fRun.Bind(sOp))
        aActionBtns.Push(oBtn)
    }

    oResultLbl := oGui.AddText("x10 y120 w300 h18")
    oGui.SetFont("s10", "Consolas")
    oResultEdit := oGui.AddEdit("x10 y140 w620 h200 +Multi +ReadOnly +Wrap +VScroll")
    oGui.SetFont("s9", "Segoe UI")

    oCopyBtn := oGui.AddButton("x10 y350 w130 h" iBtnH)
    oCopyBtn.OnEvent("Click", (*) => fCopy())
    oClearBtn := oGui.AddButton("x146 y350 w90 h" iBtnH)
    oClearBtn.OnEvent("Click", (*) => fClear())
    ; language selector in the bottom-right corner, no label (same as the other scripts)
    oLangList := oGui.AddDropDownList("x520 y351 w110", ["English", "Português"])
    oLangList.Value := (sLang = "pt") ? 2 : 1
    oLangList.OnEvent("Change", fOnLang)

    oStatusBar := oGui.AddStatusBar()
    CStatusVersion.fSetup(oStatusBar)
    fApplyTexts()
    fSetStatus(fsLoc("ready"))
}

; Sets every text of the window (and the tray menu) in the current language.
fApplyTexts() {
    global oGui, oInputLbl, aActionBtns, oResultLbl, oCopyBtn, oClearBtn
    oGui.Title := fsLoc("title")
    oInputLbl.Text := fsLoc("inputLbl")
    for iPos, sKey in ["toPuny", "toUni", "makeLook", "inspect"]
        aActionBtns[iPos].Text := fsLoc(sKey)
    oResultLbl.Text := fsLoc("resultLbl")
    oCopyBtn.Text := fsLoc("copyBtn")
    oClearBtn.Text := fsLoc("clearBtn")
}

; Open (build if needed). The input box is filled ONLY when the clipboard holds a Punycode
; (xn--) or look-alike domain: then just that domain goes in, already inspected. Any other
; clipboard text is left alone (the box stays as it was, empty on the first open).
fShowMain() {
    global oGui, oInputEdit, oResultEdit, lGuiShown
    if (!oGui)
        fBuildGui()
    sClip := ""
    try sClip := A_Clipboard
    sHit := ""
    if (sClip != "" && StrLen(sClip) <= 4000)
        sHit := fsDetectSuspicious(sClip)
    if (sHit != "") {
        oInputEdit.Value := sHit
        oResultEdit.Value := fsOpInspect(sHit)
    }
    if (!lGuiShown) {
        oGui.Show("w660 h440")
        lGuiShown := true
    } else {
        oGui.Show()          ; keep the size/position the user left it at
    }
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

fRun(psOp, *) {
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

; Language change: relabel in place (no rebuild, so size, position and texts stay).
fOnLang(poCtrl, *) {
    global sLang
    sLang := (poCtrl.Value = 2) ? "pt" : "en"
    fBuildTray()
    fApplyTexts()
    fSetStatus(fsLoc("ready"))
}

fOnSize(poGui, piMinMax, piWidth, piHeight) {
    global oInputLbl, oInputEdit, aActionBtns, oResultLbl, oResultEdit
    global oCopyBtn, oClearBtn, oLangList, oStatusBar
    global iGuiMargin, iGuiGap, iBtnH, iInputH, iFooterH, iStatusH
    if (piMinMax = -1)
        return
    iInnerW := piWidth - 2 * iGuiMargin
    iY := iGuiMargin
    oInputLbl.Move(iGuiMargin, iY, iInnerW)
    iY += 20
    oInputEdit.Move(iGuiMargin, iY, iInnerW, iInputH)
    iY += iInputH + iGuiGap + 2

    ; 4 action buttons share the full width; the last one absorbs the rounding
    iBtnCount := aActionBtns.Length
    iBtnW := (iInnerW - (iBtnCount - 1) * iGuiGap) // iBtnCount
    iX := iGuiMargin
    for iPos, oBtn in aActionBtns {
        iThisW := (iPos = iBtnCount) ? (iGuiMargin + iInnerW - iX) : iBtnW
        oBtn.Move(iX, iY, iThisW, iBtnH)
        iX += iThisW + iGuiGap
    }
    iY += iBtnH + iGuiGap + 4

    oResultLbl.Move(iGuiMargin, iY, iInnerW)
    iY += 20
    iFootY := piHeight - iStatusH - iFooterH    ; bottom button row, just above the status bar
    oResultEdit.Move(iGuiMargin, iY, iInnerW, Max(60, iFootY - iGuiGap - iY))

    oCopyBtn.Move(iGuiMargin, iFootY)
    oCopyBtn.GetPos(, , &iCopyW)
    oClearBtn.Move(iGuiMargin + iCopyW + iGuiGap, iFootY)
    ; dropdown in the corner, vertically centred on the button row
    oLangList.GetPos(, , &iLangW, &iLangH)
    oLangList.Move(piWidth - iGuiMargin - iLangW, iFootY + (iBtnH - iLangH) // 2)

    CStatusVersion.fLayout(oStatusBar, piWidth)
}

fSetStatus(psText) {
    global oStatusBar, sCurMsg
    sCurMsg := psText
    if (oStatusBar)
        oStatusBar.SetText(" " psText, 1)
}

; --- Status bar version (copied from FileNameNormalizer 1.0.6 CStatusVersion) ------------------
; Parts: messages | version (right-aligned, as wide as its text) | empty part under the size grip.
; Mouse over the version text: tooltip "Punysher x.y.z - date"; click ON the text: copy it.
class CStatusVersion {
    static oSb := ""

    static fsInfo() => sAppName " " sAppVersion " - " sAppDate

    ; Hooks the status bar (call once, right after creating it).
    static fSetup(poStatusBar) {
        CStatusVersion.oSb := poStatusBar
        poStatusBar.OnEvent("Click", (poCtrl, piPart) => CStatusVersion.fOnClick(piPart))
        OnMessage(0x200, (pwParam, plParam, piMsg, phWnd) => (phWnd = CStatusVersion.oSb.Hwnd ? CStatusVersion.fUpdateTip() : ""))   ; WM_MOUSEMOVE
    }

    ;   poStatusBar - the status bar; piWidth - client width in GUI units (as the Size event gives it).
    static fLayout(poStatusBar, piWidth) {
        CStatusVersion.oSb := poStatusBar
        nScale := A_ScreenDPI / 96
        iVersion := Round((CStatusVersion.fiTextWidth(sAppVersion) + 16) / nScale)
        iGrip := Round((DllCall("GetSystemMetrics", "Int", 2) + 4) / nScale)   ; SM_CXVSCROLL: the size grip
        poStatusBar.SetParts(Max(50, piWidth - iVersion - iGrip), iVersion)   ; 3rd part: empty, under the size grip
        poStatusBar.SetText(" " sCurMsg, 1)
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

    ; True when the mouse pointer is over the version text itself (not elsewhere, not the size grip).
    static flOverText() {
        hWnd := CStatusVersion.oSb.Hwnd
        oPoint := Buffer(8, 0)
        DllCall("GetCursorPos", "Ptr", oPoint)
        if (DllCall("WindowFromPoint", "Int64", NumGet(oPoint, 0, "Int64"), "Ptr") != hWnd)
            return false
        DllCall("ScreenToClient", "Ptr", hWnd, "Ptr", oPoint)
        iPointX := NumGet(oPoint, 0, "Int"), iPointY := NumGet(oPoint, 4, "Int")
        oRect := Buffer(16, 0)
        DllCall("GetClientRect", "Ptr", hWnd, "Ptr", oRect)
        iGripLeft := NumGet(oRect, 8, "Int") - DllCall("GetSystemMetrics", "Int", 2)
        if !SendMessage(0x40A, 1, oRect, hWnd)   ; SB_GETRECT, part 2 (0-based 1)
            return false
        iRight := Min(NumGet(oRect, 8, "Int"), iGripLeft) - 2
        iLeft := iRight - CStatusVersion.fiTextWidth(sAppVersion) - 6
        return iPointX >= iLeft && iPointX < iRight && iPointY >= NumGet(oRect, 4, "Int") && iPointY < NumGet(oRect, 12, "Int")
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

    ; Status bar click (button released over the bar, so a drag on the size grip never gets here):
    ; copies the version text when the click is over it.
    static fOnClick(piPart) {
        global lIgnoreClip
        if (piPart != 2 || !CStatusVersion.flOverText())
            return
        lIgnoreClip := true      ; our own copy must not trigger the clipboard watchdog
        A_Clipboard := CStatusVersion.fsInfo()
        ToolTip(CStatusVersion.fsInfo() "  ✓ " fsLoc("versionCopied"), , , 19)
    }
}

; =============================================================================
;  Startup - run in the tray, watch the clipboard
; =============================================================================
fInit() {
    global sAppName
    DetectHiddenWindows(true)   ; finds the (never shown) IPC window of a running instance
    sAction := fsProtocolAction()
    if (flForwardToRunning(sAction))
        ExitApp()
    Persistent(true)
    fCreateIpcWindow()
    fPrepareToastLogo()
    try CToast.fRegister()
    if (!A_IsCompiled && FileExist(A_ScriptDir "\Punysher.ico"))
        TraySetIcon(A_ScriptDir "\Punysher.ico")
    fBuildTray()
    fBuildGui()                 ; built hidden; shown on tray click
    OnClipboardChange(fOnClip)
    if (sAction = "open")
        fShowMain()             ; started by a toast while not running
    else
        fNotify(sAppName, fsLoc("trayTipRun"))
}

fInit()
