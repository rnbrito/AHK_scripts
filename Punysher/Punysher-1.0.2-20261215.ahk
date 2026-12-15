#Requires AutoHotkey v2.0
#SingleInstance Force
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
;                         Input text turns red while it shows a readable
;                         look-alike domain (not for "xn--", already visible),
;                         black otherwise; typing shows the Inspect report live.
;                         Opening from an alert puts the WHOLE copied text in the
;                         box (the domain may be in the middle), selects the
;                         domain and flashes it readable <-> Punycode twice so
;                         the user sees where it is; the alert says when only
;                         that part of a longer text would be replaced.
;                         Long domains in the popups are broken into lines (max 4,
;                         then "…"), never running under the cop icon, now
;                         48 px so the balloon shows the full "xn--#@$%!".
;                         Alerts and messages: one own Punysher popup (white
;                         box at the bottom-right, above the taskbar, no focus
;                         steal, cop icon 32 px top-right) instead of TrayTip /
;                         Windows toasts (Rafael's choice). Alert: copied /
;                         displayed / safe text + SOURCE of the copy (program
;                         that wrote the clipboard via GetClipboardOwner, and
;                         the active window program + title; both when they
;                         differ); Yes = replace the domain in the clipboard
;                         with the safe ASCII text, No, Open Punysher; click on
;                         the text = Open. No timeout: it closes by itself only
;                         when the alerted text leaves the clipboard. Info
;                         messages (start, "replaced", "clipboard changed")
;                         close after 6 s.
;                         Detection also splits URLs (/ \ ? # @ = & |), so the
;                         host of "https://xn--...com/path" is found by itself.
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
    "alAsk",       ["I found this possibly spoofed domain in what you copied. Replace it with the safe text? (Open Punysher for the details.)", "Achei esse domínio possivelmente falso no que você copiou. Troco pelo texto seguro? (Abra o Punysher para ver os detalhes.)"],
    "alAskInText", ["I found this possibly spoofed domain inside the text you copied. Replace just that part with the safe text? (Open Punysher to see where it is.)", "Achei esse domínio possivelmente falso dentro do texto que você copiou. Troco só essa parte pelo texto seguro? (Abra o Punysher para ver onde ele está.)"],
    "flashing",    ["Here it is in the copied text: shown as Punycode and back", "Aqui está ele no texto copiado: mostrado em Punycode e de volta"],
    "alYes",       ["Yes", "Sim"],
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
; plLookAlikeOnly: skip "xn--" tokens (already visibly encoded), report only readable look-alikes.
fsDetectSuspicious(psText, plLookAlikeOnly := false) {
    oDeconfuse := foDeconfuse()
    ; separators also cut URLs into host parts ("https://xn--x.com/login?a=b" -> "xn--x.com")
    sNorm := RegExReplace(psText, "[\s,;:<>()\[\]{}/\\?#@=&|" . Chr(34) . "']+", "`n")
    for iPos, sTok in StrSplit(sNorm, "`n") {
        if (sTok = "")
            continue
        if (InStr(StrLower(sTok), "xn--")) {
            if (plLookAlikeOnly)
                continue
            return sTok
        }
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
    fClearAlertIfStale(sText)       ; the alerted text left the clipboard: take the alert down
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
;  Punysher popups - own window, the same look for EVERY message (Rafael's
;  choice over the Windows toast): white box at the bottom-right corner, above
;  the taskbar, never steals focus, cop icon (32 px frame of Punysher.ico / of
;  the .exe) in the top-right corner.
;    Alert (fShowAlert): no timeout - it stays while the alerted text is in the
;      clipboard and closes by itself once the clipboard changes
;      (fClearAlertIfStale). Yes = replace the domain in the clipboard with its
;      safe ASCII text; No = close; Open Punysher = open the converter (same
;      rule as the tray click); click on the text = Open.
;    Info (fNotify): title + text; closes after iInfoSeconds; click = Open.
; -----------------------------------------------------------------------------
oAlertGui := ""
oInfoGui := ""
iInfoSeconds := 6
iPopupW := 340          ; inner width of the popups
iCopIcon := 48          ; cop icon size in the popups' top-right corner
sAlertClip := ""        ; clipboard text the alert is about
sAlertHit := ""         ; the suspicious domain in it
sAlertSafe := ""        ; its safe ASCII text

; Where the cop icon comes from: the compiled .exe itself, else Punysher.ico next to the script.
fsIconSource() {
    return A_IsCompiled ? A_ScriptFullPath : A_ScriptDir "\Punysher.ico"
}

; New empty popup with its title line (red with a warning sign for alerts).
foNewPopup(psTitle, plWarning) {
    global iPopupW, iCopIcon
    oPopup := Gui("+AlwaysOnTop -Caption +ToolWindow +Border +Owner", "Punysher popup")
    oPopup.BackColor := "FFFFFF"
    oPopup.MarginX := 12
    oPopup.MarginY := 10
    oPopup.SetFont("s10 Bold", "Segoe UI")
    oPopup.AddText("vTitle xm ym h26 w" (iPopupW - iCopIcon - 8) " " (plWarning ? "cB00000" : "c1F3A60"), (plWarning ? "⚠ " : "") psTitle)
    oPopup.SetFont("s9 Norm", "Segoe UI")
    return oPopup
}

; Adds the cop icon (last, so it never shifts the layout) and shows the popup at the bottom-right
; of the primary monitor's work area, or just above poBelow when that popup is on screen.
fShowPopup(poPopup, poBelow := "") {
    global iPopupW, iCopIcon
    ; 48 px frame of the .ico: the cop with the full "xn--#@$%!" balloon (32 px shows only "xn--!")
    try poPopup.AddPicture("x" (12 + iPopupW - iCopIcon) " y6 w" iCopIcon " h" iCopIcon " Icon1", fsIconSource())
    poPopup.Show("Hide AutoSize")
    iPopupWpx := 0, iPopupHpx := 0
    fGetWindowSize(poPopup.Hwnd, &iPopupWpx, &iPopupHpx)
    MonitorGetWorkArea(MonitorGetPrimary(), , , &iWorkRight, &iWorkBottom)
    iBottom := iWorkBottom - 12
    if (IsObject(poBelow)) {
        try {
            WinGetPos(, &iBelowY, , , poBelow.Hwnd)
            iBottom := iBelowY - 8
        }
    }
    poPopup.Show("NoActivate x" (iWorkRight - iPopupWpx - 12) " y" (iBottom - iPopupHpx))
}

; Window size in real pixels (works while the window is hidden).
fGetWindowSize(phWnd, &piWidth, &piHeight) {
    oRect := Buffer(16, 0)
    DllCall("GetWindowRect", "Ptr", phWnd, "Ptr", oRect)
    piWidth := NumGet(oRect, 8, "Int") - NumGet(oRect, 0, "Int")
    piHeight := NumGet(oRect, 12, "Int") - NumGet(oRect, 4, "Int")
}

; Breaks a long unbroken string (Punycode has no spaces, so the label can't wrap it) into lines
; of piPerLine characters, preferring a break right after "." or "-"; at most piMaxLines lines,
; the rest cut with "…". Keeps every popup row inside its column, never under the cop icon.
fsWrapLong(psText, piPerLine, piMaxLines := 4) {
    sOut := ""
    sRest := psText
    iLines := 0
    while (StrLen(sRest) > piPerLine) {
        if (++iLines >= piMaxLines)
            return sOut SubStr(sRest, 1, piPerLine - 1) "…"
        iCut := piPerLine
        loop piPerLine // 3 {                       ; look back a little for a nicer break point
            sCh := SubStr(sRest, piPerLine - A_Index + 1, 1)
            if (sCh = "." || sCh = "-") {
                iCut := piPerLine - A_Index + 1
                break
            }
        }
        sOut .= SubStr(sRest, 1, iCut) "`n"
        sRest := SubStr(sRest, iCut + 1)
    }
    return sOut sRest
}

fShowAlert(psClipText, psHit, psSource := "") {
    global oAlertGui, iPopupW, iCopIcon, sAlertClip, sAlertHit, sAlertSafe
    fCloseAlert()
    sAlertClip := psClipText
    sAlertHit := psHit
    sAlertSafe := fsSafeText(psHit)
    sUni := fsToUnicode(psHit)
    lCanFix := (sAlertSafe != psHit)
    iValueW := iPopupW - 94
    iValueChars := 26           ; Consolas 10 pt chars that stay left of the cop icon (DPI-scaled alike)

    oAlertGui := foNewPopup(fsLoc("toastTitle"), true)
    aClickables := [oAlertGui["Title"]]
    aClickables.Push(oAlertGui.AddText("xm y+8 w90", fsLoc("alCopied")))
    oAlertGui.SetFont("s10", "Consolas")
    aClickables.Push(oAlertGui.AddText("x+4 yp-1 w" iValueW, fsWrapLong(psHit, iValueChars)))
    if (sUni != psHit) {
        oAlertGui.SetFont("s9", "Segoe UI")
        aClickables.Push(oAlertGui.AddText("xm y+4 w90", fsLoc("alShows")))
        oAlertGui.SetFont("s10", "Consolas")
        aClickables.Push(oAlertGui.AddText("x+4 yp-1 w" iValueW, fsWrapLong(sUni, iValueChars)))
    }
    if (lCanFix) {
        oAlertGui.SetFont("s9", "Segoe UI")
        aClickables.Push(oAlertGui.AddText("xm y+4 w90", fsLoc("alSafe")))
        oAlertGui.SetFont("s10 Bold", "Consolas")
        aClickables.Push(oAlertGui.AddText("x+4 yp-1 w" iValueW " c006000", fsWrapLong(sAlertSafe, iValueChars)))
    }
    oAlertGui.SetFont("s9 Norm", "Segoe UI")
    if (psSource != "") {
        aClickables.Push(oAlertGui.AddText("xm y+4 w90", fsLoc("alSource")))
        aClickables.Push(oAlertGui.AddText("x+4 yp w" iValueW " c606060", psSource))
    }
    if (lCanFix) {
        ; the domain may sit inside a longer copied text: say that only that part is replaced
        sAskKey := (Trim(psClipText, " `t`r`n") = psHit) ? "alAsk" : "alAskInText"
        aClickables.Push(oAlertGui.AddText("xm y+8 w" iPopupW, fsLoc(sAskKey)))
        oYesBtn := oAlertGui.AddButton("xm y+8 w84 h26 Default", fsLoc("alYes"))
        oYesBtn.OnEvent("Click", (*) => fAlertFix())
        oNoBtn := oAlertGui.AddButton("x+6 w84 h26", fsLoc("alNo"))
    } else {
        oNoBtn := oAlertGui.AddButton("xm y+10 w84 h26", fsLoc("alClose"))
    }
    oNoBtn.OnEvent("Click", (*) => fCloseAlert())
    oOpenBtn := oAlertGui.AddButton("x+6 w120 h26", fsLoc("alOpen"))
    oOpenBtn.OnEvent("Click", (*) => (fCloseAlert(), fShowMain()))
    for iPos, oCtrl in aClickables
        oCtrl.OnEvent("Click", (*) => (fCloseAlert(), fShowMain()))
    oAlertGui.OnEvent("Escape", (*) => fCloseAlert())
    fShowPopup(oAlertGui)
    SoundPlay("*48")     ; the system "exclamation" sound
}

fCloseAlert(*) {
    global oAlertGui
    if (IsObject(oAlertGui)) {
        try oAlertGui.Destroy()
        oAlertGui := ""
    }
}

; A plain info message in the Punysher popup (no buttons; closes by itself; click opens the window).
fNotify(psTitle, psBody) {
    global oInfoGui, oAlertGui, iPopupW, iCopIcon, iInfoSeconds
    fCloseInfo()
    oInfoGui := foNewPopup(psTitle, false)
    oBody := oInfoGui.AddText("xm y+8 w" (iPopupW - iCopIcon - 8), psBody)
    for iPos, oCtrl in [oInfoGui["Title"], oBody]
        oCtrl.OnEvent("Click", (*) => (fCloseInfo(), fShowMain()))
    oInfoGui.OnEvent("Escape", (*) => fCloseInfo())
    fShowPopup(oInfoGui, oAlertGui)
    SetTimer(fCloseInfo, -iInfoSeconds * 1000)
}

fCloseInfo(*) {
    global oInfoGui
    SetTimer(fCloseInfo, 0)
    if (IsObject(oInfoGui)) {
        try oInfoGui.Destroy()
        oInfoGui := ""
    }
}

; Takes the alert down and forgets it, so the same domain alerts again if copied again.
fClearAlert() {
    global sLastDetected, sAlertClip, sAlertHit, sAlertSafe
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

; Where the clipboard text came from, read at the moment of the change:
;   - the clipboard OWNER (GetClipboardOwner: the window that put the data there) -> its program;
;   - the ACTIVE window (what the user was operating) -> its program + title.
; Same program: "chrome.exe - <title>". Different (a program wrote the clipboard by itself, or in
; the background): "set by X.exe · active window: Y.exe - <title>". "" when nothing is known.
fsClipSource() {
    DetectHiddenWindows(true)       ; clipboard owners are often hidden windows
    sOwnerExe := ""
    hOwner := DllCall("GetClipboardOwner", "Ptr")
    if (hOwner)
        try sOwnerExe := WinGetProcessName("ahk_id " hOwner)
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

; "Yes": put the safe ASCII text in place of the suspicious domain in the clipboard, but only
; while the clipboard still holds the text the alert was about.
fAlertFix() {
    global lIgnoreClip, sAlertClip, sAlertHit, sAlertSafe
    fCloseAlert()
    sNow := ""
    try sNow := A_Clipboard
    if (sAlertHit = "" || sNow != sAlertClip) {
        fNotify(sAppName, fsLoc("alStale"))
        return
    }
    sFixed := StrReplace(sAlertClip, sAlertHit, sAlertSafe)
    sMsg := fsWrapLong(sAlertHit, 38, 3) "`n→ " fsWrapLong(sAlertSafe, 36, 3)
    fClearAlert()
    lIgnoreClip := true            ; our own clipboard change must not re-trigger the alert
    A_Clipboard := sFixed
    fNotify(fsLoc("alFixed"), sMsg)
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
iInputH := 64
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
    oInputEdit := oGui.AddEdit("x10 y30 w620 h" iInputH " +Multi +WantReturn +VScroll")
    oInputEdit.OnEvent("Change", (*) => SetTimer(fOnInputChange, -250))   ; act after a short typing pause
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
; (xn--) or look-alike domain: then the copied text goes in WHOLE (the domain may sit in the
; middle of a longer text), the domain is selected, inspected below, and flashed between its
; readable and Punycode forms (fFlashHit) so the user sees where it is. Any other clipboard
; text is left alone (the box stays as it was, empty on the first open).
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
        oInputEdit.Value := sClip
        oResultEdit.Value := fsOpInspect(sHit)
    }
    fUpdateInputColor()
    if (!lGuiShown) {
        oGui.Show("w660 h440")
        lGuiShown := true
    } else {
        oGui.Show()          ; keep the size/position the user left it at
    }
    try oInputEdit.Focus()
    if (sHit != "") {
        fSelectInInput(sHit)
        fFlashHit(sHit)
    } else {
        fSetStatus(fsLoc("ready"))
    }
}

; Shows where the suspicious domain is: swaps it in place to its other form (readable <->
; Punycode) and back, twice, ~0.7 s each, with the box read-only meanwhile; then the box is
; released with the original text and the domain selected.
fFlashHit(psHit) {
    global oInputEdit
    static aForms := [], iStep := 0, iStart := 0
    if (psHit = "") {                                   ; timer tick
        iStep += 1
        if (iStep > aForms.Length) {
            SetTimer(fFlashTick, 0)
            try {
                oInputEdit.Opt("-ReadOnly")
                fUpdateInputColor()
                fSetStatus(fsLoc("yes"))
            }
            return
        }
        try {
            sOld := aForms[iStep = 1 ? aForms.Length : iStep - 1]
            sNew := aForms[iStep]
            sText := oInputEdit.Value
            if (SubStr(sText, iStart, StrLen(sOld)) != sOld)
                return
            oInputEdit.Value := SubStr(sText, 1, iStart - 1) sNew SubStr(sText, iStart + StrLen(sOld))
            SendMessage(0x00B1, iStart - 1, iStart - 1 + StrLen(sNew), oInputEdit)   ; EM_SETSEL
            SendMessage(0x00B7, 0, 0, oInputEdit)                                    ; EM_SCROLLCARET
        }
        return
    }
    sOther := InStr(StrLower(psHit), "xn--") ? fsToUnicode(psHit) : fsToPunycode(psHit)
    iStart := InStr(oInputEdit.Value, psHit, true)
    if (sOther = psHit || !iStart) {
        fSetStatus(fsLoc("yes"))
        return
    }
    aForms := [sOther, psHit, sOther, psHit]        ; last one restores the original text
    iStep := 0
    oInputEdit.Opt("+ReadOnly")
    fSetStatus(fsLoc("flashing"))
    SetTimer(fFlashTick, 700)
}

fFlashTick() {
    fFlashHit("")
}

; Typing in the input box (debounced): recolor it and show the Inspect report live below.
fOnInputChange() {
    global oInputEdit, oResultEdit
    fUpdateInputColor()
    sInputText := Trim(oInputEdit.Value, " `t`r`n")
    if (sInputText = "" || StrLen(sInputText) > 2000)
        return
    try oResultEdit.Value := fsOpInspect(sInputText)
}

; Input text red while it shows a READABLE look-alike domain (Unicode letters posing as Latin),
; the whole text, not only that part; "xn--" Punycode is visibly encoded already, so it stays
; default black, as does plain text. Called on typing (debounced) and after the script sets it.
fUpdateInputColor() {
    global oInputEdit
    static lIsRed := false
    if (!oInputEdit)
        return
    sText := oInputEdit.Value
    lSuspicious := (sText != "" && StrLen(sText) <= 20000 && fsDetectSuspicious(sText, true) != "")
    if (lSuspicious = lIsRed)
        return
    lIsRed := lSuspicious
    oInputEdit.SetFont(lIsRed ? "cC00000" : "cDefault")
}

fSelectInInput(psSub) {
    global oInputEdit
    iPos := InStr(oInputEdit.Value, psSub, true)
    if (!iPos)
        return
    try {
        oInputEdit.Focus()
        SendMessage(0x00B1, iPos - 1, iPos - 1 + StrLen(psSub), oInputEdit)   ; EM_SETSEL
        SendMessage(0x00B7, 0, 0, oInputEdit)                                 ; EM_SCROLLCARET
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
    lIgnoreClip := true      ; don't let our own copy trigger an alert
    A_Clipboard := oResultEdit.Value
    fSetStatus(fsLoc("copied"))
}

fClear() {
    global oInputEdit, oResultEdit
    oInputEdit.Value := ""
    oResultEdit.Value := ""
    fUpdateInputColor()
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
    Persistent(true)
    if (!A_IsCompiled && FileExist(A_ScriptDir "\Punysher.ico"))
        TraySetIcon(A_ScriptDir "\Punysher.ico")
    fBuildTray()
    fBuildGui()                 ; built hidden; shown on tray click
    OnClipboardChange(fOnClip)
    fNotify(sAppName, fsLoc("trayTipRun"))
}

fInit()
