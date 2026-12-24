#Requires AutoHotkey v2.0
#SingleInstance Force
;@Ahk2Exe-Base ..\v2\AutoHotkey64.exe   ; v2 Unicode 64-bit base, relative to Ahk2Exe's folder
;@Ahk2Exe-SetMainIcon MouseReconnectionIndicator.ico
; =============================================================================
;  MouseReconnectionIndicator — shows a very discreet "waiting for connection" animation
;  around the mouse pointer while the mouse you were using is disconnected
;  (Bluetooth mouse asleep or switched off, USB mouse unplugged), and sends it
;  away when the mouse comes back.
;
;  Version 1.7.5 — 2026-12-24
;
;  How it works:
;    * Runs in the background (tray icon "Mouse reconnection indicator"). Double-click
;      the icon, or use "Choose mice…" in its menu, to pick which mice are
;      monitored. The window lists the pointing devices connected right now
;      (plus the monitored ones that are disconnected or absent, and the ones that
;      disconnect while the window is open), with its connection type,
;      VID:PID, connection state and address; the "Activity" column shows
;      "● moving" on the row of the device in use at the moment, which tells
;      the rows apart. The window opens by itself at the first start, while no
;      mouse has been chosen yet.
;    * The chosen mice are remembered in MouseReconnectionIndicator.ini, next to the
;      script. A mouse is identified by its connection family and its
;      VID:PID (vendor and product numbers), never by its address:
;        - Bluetooth 3.0 (classic) and Bluetooth 5.x (BLE) of the same mouse
;          share one identity "BT:vvvv:pppp" when the mouse reports the same
;          VID:PID on both, which is the usual case. So the random final part
;          of a BLE address, or a new address after pairing again, does not
;          matter. The address is stored only to be shown in the list.
;        - A USB mouse or USB receiver (RF dongle) is "USB:vvvv:pppp".
;        - When a mouse reports different numbers on each connection, each one
;          appears as its own row: tick every row that is the same mouse.
;        - A device without readable VID:PID is identified by its hardware ID.
;        - Windows does not always put the VID:PID in the IDs of a BLE mouse
;          (it depends on what it read from the mouse when it set the device
;          up), so the same mouse can change identity after Windows sets it up
;          again. A monitored Bluetooth mouse whose identity changed is
;          recognised by its address, and the INI is updated to the new
;          identity, so it does not stay as a second "not present" row.
;    * A monitored mouse is "available" when its device exists in Windows and,
;      for Bluetooth, when Windows reports the Bluetooth device as connected
;      (device property {83DA6326-97A6-4088-9453-A1923F573B29} 15 of the
;      BTHENUM\Dev_… / BTHLE\Dev_… node, read every iPollMs; when the device
;      tree gives no answer, WMI is asked instead, every iWmiPollMs). Windows keeps a
;      paired Bluetooth mouse in its device list while it sleeps, so its
;      presence alone says nothing; the connection state does.
;    * The indicator appears when ALL of these are true:
;        - a monitored mouse was available at some moment since the start;
;        - no monitored mouse is available now, for at least iShowDelayMs;
;        - the last pointer movement or click did not come from another
;          pointing device (touchpad, another mouse). A touchpad that Windows
;          lists but that is switched off with the Fn key produces no input,
;          so it does not count as "in use".
;    * The indicator follows the pointer and is drawn in a click-through
;      window that never takes the focus. Its style is chosen in the "Choose
;      mice…" window ("Indicator" list, applied and saved at once; "Preview" shows it)
;      and remembered in the INI:
;        - Dotted ring: a ring of tiny dots around the pointer with a brighter
;          dot orbiting it and a slow pulse; the dots alternate between
;          light blue and red, each with a dark edge, so it is visible on any
;          background. The ring stays for the whole wait.
;        - Dotted ring with the help pointer: the same ring, and the pointer
;          becomes the Windows help pointer (arrow with a question mark).
;        - Dotted ring with a question mark: the same ring with a question
;          mark in its centre in place of the pointer.
;        - Rainbow wheel: a small spinning colour wheel beside the pointer,
;          drawn by the script.
;        - Windows busy cursor, animated or still: the "busy" cursor of the
;          cursor scheme in use (the hourglass or the ring), loaded from
;          Windows and drawn beside the pointer.
;        - Own file: a cursor (.cur, animated .ani) or an image (.png, .gif
;          including animated, .jpg, .bmp, .ico) chosen with "File…", drawn
;          beside the pointer inside a box of iBadgeSize pixels.
;      What happens to the pointer while the indicator waits is chosen in the
;      "Pointer" list of the same window and applies to every style:
;        - Keep the pointer visible: the pointer stays as it is; the rainbow
;          wheel, busy cursor or own file are drawn beside it.
;        - Hide the pointer: only the indicator is seen; the rainbow wheel,
;          busy cursor or own file sit on the pointer position, pulsing in a
;          slow fade.
;        - Fade the pointer: the pointer pulses in a slow fade.
;      The help pointer and the question mark of the two ring styles follow
;      the same choice (shown steady, not shown, or pulsing).
;      The pointer is back to normal the moment a mouse is available again,
;      another pointing device is used or the indicator is dismissed.
;      Windows cannot fade or swap the real pointer for one program only, so
;      for everything but "visible with the normal pointer" the script hides
;      the real pointer (by replacing the Windows system cursors with an
;      empty one) and draws its own copy in the indicator window; the real
;      one is brought back by reloading the cursor scheme, which is also
;      done when the script ends and when it starts (in case an earlier run
;      was killed while the pointer was hidden). A program that draws a
;      cursor of its own keeps showing it.
;    * It goes away when:
;        - a monitored mouse is available again: the ring fades and the
;          orbiting dot rises and vanishes (the other styles rise and vanish),
;          while a thin blue circle expands from the pointer and fades;
;        - another pointing device is used: it just fades out, and stays off
;          until a monitored mouse has been available again;
;        - "Dismiss indicator" is chosen in the tray menu (same as above).
;    * Tray menu: Choose mice…, Preview animation (shows the indicator for a
;      few seconds, then the reconnection effect), Dismiss indicator, Pause
;      monitoring, Copy diagnostics (puts on the clipboard a report of the
;      pointing devices as the script sees them, for troubleshooting), Start
;      with Windows, Exit.
;    * Limits: on some systems Windows does not tell the script which device
;      each pointer input comes from (the name of the raw input device is
;      refused). There, the "Activity" column cannot mark a row, and a line
;      under the list says when such unidentified input is arriving; to find
;      which row is your mouse, switch it off and on and watch its Status.
;      The indicator then also appears when the monitored mouse disconnects
;      while another pointing device is the one in use, and fades at the
;      next movement of that device. A wireless mouse that uses a USB
;      receiver cannot be seen asleep, because the receiver stays connected;
;      for those, only unplugging the receiver counts. Input that Windows delivers without a
;      source device (some precision touchpads, input generated by programs)
;      counts as "another pointing device" unless lUnknownSourceCounts is off.
;    * Icon: MouseReconnectionIndicator.ico, next to the script, is used for
;      the tray and the windows (a mouse inside the blue and red dotted ring;
;      drawn by hand for 16x16, where the ring becomes two arcs).
;    * No elevation is needed.
;
;  Changes:
;    1.7.5 - "Start with Windows" in the tray menu: creates or deletes
;            a shortcut with a fixed name, MouseReconnectionIndicator.lnk, in
;            the user's Startup folder. A shortcut to another version or
;            folder of this script is recognized; the item then shows
;            which one it starts and a click makes it start this one.
;    1.7.4 - the window repaints itself (frame and every control) a moment
;            after each resize, maximize or restore, and once after it first
;            shows: buttons and labels no longer keep leftover fragments of
;            what was there before (seen mostly over Remote Desktop). Only
;            this window is repainted, never the whole screen.
;    1.7.3 - always compiled on the AutoHotkey v2 Unicode 64-bit base:
;            ;@Ahk2Exe-Base ..\v2\AutoHotkey64.exe (path relative to Ahk2Exe's
;            own folder, i.e. <AutoHotkey>\Compiler\). The compiler's saved
;            default base can stay on a v1 base for v1 scripts; no need to
;            change it in the Ahk2Exe window before compiling this one.
;    1.7.2 - fixed "Error: The control is destroyed" when the "Choose mice"
;            window was closed while its list was being refreshed (the close
;            ran in the middle of the refresh). The refresh and the close no
;            longer interrupt each other (Critical).
;    1.7.1 - a monitored Bluetooth mouse whose identity changed (Windows set
;            its BLE device up again without VID:PID in the IDs, e.g.
;            "BT:046D:B036" became the "ID:HID\{00001812-…}_<address>" form)
;            is matched by its Bluetooth address: the saved choice moves to
;            the new identity and the INI is rewritten. Before, the mouse
;            appeared twice in the list (the saved row "not present" and the
;            live row unticked), was not monitored any more and its movements
;            counted as "another pointing device".
;          - removed a repeated block in foDescribeDevice (no change in
;            behaviour).
;    1.7.0 - renamed from MouseReconnectionWaitIndicator to
;            MouseReconnectionIndicator (script, folder and INI). At the first
;            start, the settings of MouseReconnectionWaitIndicator.ini in the
;            same folder are copied to the new INI.
;          - own icon (MouseReconnectionIndicator.ico) for the tray and the
;            windows.
;    1.6.2 - the indicator window is put back above every other window when
;            it appears and twice a second while it is shown, so it is not
;            left behind a full-screen window that came to the front (a
;            Remote Desktop session in full screen, for instance).
;    1.6.1 - the reconnection circle grows to 256 pixels across (iSonarRadius
;            128) and its line is a little thicker.
;    1.6.0 - reconnection: besides the rise effect, a thin blue circle expands
;            from the pointer and fades, in every style (settings
;            iSonarRadius, fSonarWidth, iSonarAlpha; iSonarRadius 0 turns it
;            off);
;          - list: the rows of the devices that are disconnected or not
;            present have a light red background and lighter text in italic.
;    1.5.2 - the indicator style, its file and the pointer mode are written to
;            the INI the moment they are changed, and Cancel no longer undoes
;            them (before, they were saved only with OK). Cancel still
;            discards the changes to the ticked mice.
;    1.5.1 - dotted ring easier to see: the dots are much less faded (new
;            setting fRingMinOpacity), the pulse is shallower and the dots
;            are a little larger;
;          - if the script hits an error while the pointer is hidden, the
;            pointer is shown at once and is not hidden again in that run.
;    1.5.0 - dotted ring: the dots alternate between blue and red;
;          - two new styles: dotted ring with the Windows help pointer (arrow
;            with a question mark) and dotted ring with a question mark;
;          - "Hide the pointer" became the "Pointer" list: keep visible, hide
;            or fade. It applies to every style, the dotted rings included
;            (INI [Indicator] Pointer = visible / hidden / faded);
;          - list: a device that was connected while the "Choose mice" window
;            is open stays in the list when it disconnects or goes away,
;            marked "✕ disconnected" / "✕ not present", so it can still be
;            ticked before OK.
;    1.4.1 - fix: with "Hide the pointer" on, the Windows busy cursor styles
;            showed nothing while waiting. Hiding the pointer empties every
;            system cursor, the busy one included, and the indicator was
;            drawing that same system cursor. The script now draws a copy of
;            its own, loaded from the cursor file of the scheme in use.
;    1.4.0 - fix: the name, the address and the Bluetooth connection state of
;            the devices were not read ("present (connection state
;            unreadable)", instance ID as name), so the indicator could not
;            know that the mouse had disconnected. Cause: cfgmgr32.dll was
;            loaded and unloaded by every call, which made each device node
;            handle invalid right after it was obtained. The library is now
;            kept loaded.
;          - fix: wrong class GUID of the mouse device interfaces (that source
;            always came back empty).
;          - in case the device tree still cannot be read, the Bluetooth
;            address is taken from the instance ID and the name and the
;            connection state are asked to WMI (Win32_PnPEntity), at most
;            every iWmiPollMs.
;          - list: the "Device ID" column is gone; a device without a name
;            of its own shows a short one (connection type and VID:PID, or
;            its hardware ID) instead of the whole instance ID.
;          - "Copy diagnostics" no longer asks for confirmation: a tooltip
;            near the pointer says the report was copied.
;    1.3.3 - diagnostics only: for each known device the report shows the
;            result of every way of finding its node in the device tree.
;    1.3.2 - diagnostics only: the report also tells whether the session is a
;            remote one, the filter drivers of the Mouse class, what WMI lists
;            as pointing devices and the present devices of the HID and
;            Bluetooth enumerators.
;    1.3.1 - the list was still empty on a system where the mouse device
;            interfaces are not shown to the script either. The present
;            pointing devices are now gathered from three sources: the mouse
;            device interfaces, the device nodes of the Mouse class and, when
;            both give nothing, WMI (Win32_PointingDevice). Devices are
;            identified by their instance ID. Bluetooth devices that are
;            disconnected and not monitored are left out of the list.
;    1.3.0 - the pointing devices are now listed from the Windows device tree
;            (mouse device interfaces) instead of the raw input device list,
;            because some systems do not tell the script the name of raw
;            input devices, which left the list empty. Raw input is still
;            used to know that the pointer is being moved; when its source
;            cannot be named, the input counts as coming from the monitored
;            mouse while one is connected and from another pointing device
;            while none is (see "Limits").
;    1.2.1 - fix: no device was listed, because reading the device path failed
;            for every path longer than a few dozen characters (the size
;            Windows announced for it was not enough). The path is now read
;            into a large fixed buffer. The diagnostics report shows the
;            details of that read.
;    1.2.0 - rainbow wheel, busy cursor and own file: the pointer is hidden
;            while waiting and the indicator takes its place, pulsing in a
;            fade ("Hide the pointer" option).
;          - dotted ring in light royal blue;
;          - the Activity column of the list is refreshed faster and marks
;            the device in use with "● moving";
;          - a device that cannot be examined in the device tree is still
;            listed, by what its path tells; "Copy diagnostics" in the tray
;            menu copies what the script sees of every pointing device.
;    1.1.0 - choice of the indicator style: dotted ring, rainbow wheel, Windows
;            busy cursor (animated or still) or an own cursor/image file.
;    1.0.0 - first version.
; =============================================================================

; ----------------------------------------------------------------------------- settings
sLanguage := "en"                 ; "en" or "pt" (menu, window and messages)
iShowDelayMs := 1500              ; time without any monitored mouse before the indicator appears (ms)
iPollMs := 500                    ; interval of the Bluetooth connection check (ms)
iWmiPollMs := 1000                ; the same when the state has to be asked to WMI, which is slower (ms)
iFrameMs := 33                    ; animation frame interval (ms)
iGiveUpMinutes := 0               ; hide the indicator after this many minutes waiting (0 = never)
iUnknownGraceMs := 1000           ; input from an unnamed device while waiting: time given to the monitored
                                  ;   mouse to show up as connected before the input counts as another device
lUnknownSourceCounts := true      ; input without a source device counts as another pointing device
; indicator look (sizes in pixels at 100% scaling; they follow the scaling of the monitor under the pointer)
iRingRadius := 15                 ; radius of the dotted ring
iRingDots := 12                   ; number of dots in the ring
fDotRadius := 1.5                 ; radius of each ring dot
fRingMinOpacity := 0.70           ; opacity of the ring dots far from the orbiting dot (0 to 1); the ones
                                  ;   just behind it go up to full opacity
fRingPulseDepth := 0.15           ; how much of the ring opacity the slow pulse takes away (0 to 1)
fHeadRadius := 2.2                ; radius of the orbiting dot
iCenterOffsetX := 5               ; ring centre, relative to the pointer hot spot (the tip of the arrow)
iCenterOffsetY := 8
fOrbitSeconds := 1.6              ; time of one turn of the orbiting dot
fPulseSeconds := 2.6              ; time of one pulse of the whole ring
iMaxAlpha := 245                  ; opacity of the brightest dot (0-255)
iColorLight := 0x6FA0FF           ; dot colour (RRGGBB): a light royal blue
iColorSecond := 0xFF5252          ; colour of every other ring dot (RRGGBB): red
iColorDark := 0x1E1E1E            ; dot edge colour (RRGGBB)
iFadeInMs := 450                  ; appearing
iFadeOutMs := 250                 ; fading out when another pointing device is used
iRiseMs := 750                    ; reconnection effect
iRisePixels := 30                 ; how far the orbiting dot rises on reconnection
iSonarRadius := 128               ; final radius of the circle that expands from the pointer on reconnection
                                  ;   (0 = no circle)
iSonarStartRadius := 6            ; its first radius
fSonarWidth := 2.0                ; thickness of its line
iSonarAlpha := 200                ; its opacity when it starts (0-255); it fades to nothing as it grows
; "Choose mice" list: row of a device that is disconnected or not present (colours as RRGGBB)
iOfflineTextColor := 0x8A8A8A
iOfflineBackColor := 0xFFE6E6
iPreviewMs := 4000                ; length of "Preview animation" before the reconnection effect
; styles other than the dotted ring (rainbow wheel, Windows busy cursor, own file)
iBadgeOffsetX := 22               ; centre of the drawing, relative to the pointer hot spot, when the
iBadgeOffsetY := 24               ;   pointer stays visible (on the hot spot itself when it is hidden)
fBadgePulseDepth := 0.6           ; how much of the opacity the pulse takes away at its lowest (0 to 1)
; pointer drawn by the script ("Fade the pointer", help pointer, question mark)
fPointerFadeDepth := 0.75         ; how much of the pointer opacity the fade takes away at its lowest (0 to 1)
iPointerSize := 0                 ; side of the pointer image at 100% scaling; 0 = the Windows pointer size
iQuestionSize := 19               ; height of the question mark (font size, pixels at 100% scaling)
sQuestionFont := "Segoe UI"       ; its font (bold)
iBadgeSize := 32                  ; side of the box the cursor or image is drawn in
iWheelRadius := 9                 ; radius of the rainbow wheel
fWheelSeconds := 1.0              ; time of one turn of the rainbow wheel
iCursorStepMs := 50               ; frame time of an animated cursor when the cursor does not tell it
iImageStepMs := 100               ; frame time of an animated image

; ----------------------------------------------------------------------------- texts
mTexts := Map(
    "trayTip", ["Mouse reconnection indicator", "Indicador de reconexão do mouse"],
    "tipNone", ["no mouse chosen", "nenhum mouse escolhido"],
    "tipAvailable", ["monitored mouse connected", "mouse monitorado conectado"],
    "tipWaiting", ["waiting for the mouse", "aguardando o mouse"],
    "tipLost", ["monitored mouse disconnected", "mouse monitorado desconectado"],
    "tipPaused", ["paused", "pausado"],
    "menuChoose", ["Choose mice…", "Escolher mouses…"],
    "menuPreview", ["Preview animation", "Pré-visualizar a animação"],
    "menuDismiss", ["Dismiss indicator", "Dispensar o indicador"],
    "menuPause", ["Pause monitoring", "Pausar o monitoramento"],
    "menuDiagnostics", ["Copy diagnostics", "Copiar diagnóstico"],
    "diagCopied", ["Diagnostic report copied to the clipboard.", "Relatório de diagnóstico copiado para a área de transferência."],
    "menuExit", ["Exit", "Sair"],
    "dlgTitle", ["Mouse reconnection indicator — mice to monitor", "Indicador de reconexão do mouse — mouses monitorados"],
    "dlgHelp", ["Tick the mice to monitor. Move a mouse to see which row it is (`"moving`" in Activity). If the same mouse appears on more than one row (other connection type), tick all of them. Do not tick a USB receiver: it stays connected while the mouse sleeps."
        , "Marque os mouses a monitorar. Mexa um mouse para ver qual é a linha dele (`"movendo`" em Atividade). Se o mesmo mouse aparecer em mais de uma linha (outro tipo de conexão), marque todas. Não marque um receptor USB: ele continua conectado enquanto o mouse dorme."],
    "colName", ["Mouse", "Mouse"],
    "colBus", ["Connection", "Conexão"],
    "colIds", ["VID:PID", "VID:PID"],
    "colStatus", ["Status", "Estado"],
    "colActivity", ["Activity", "Atividade"],
    "colAddress", ["Address", "Endereço"],
    "stConnected", ["connected", "conectado"],
    "stDisconnected", ["✕ disconnected", "✕ desconectado"],
    "stUnknown", ["present (connection state unreadable)", "presente (estado da conexão ilegível)"],
    "stAbsent", ["✕ not present", "✕ ausente"],
    "actMoving", ["● moving", "● movendo"],
    "busUsb", ["USB", "USB"],
    "busBt", ["Bluetooth", "Bluetooth"],
    "busBle", ["Bluetooth LE", "Bluetooth LE"],
    "busOther", ["other", "outro"],
    "lblStyle", ["Indicator:", "Indicador:"],
    "styleRing", ["Dotted ring around the pointer", "Anel pontilhado em volta do ponteiro"],
    "styleRingHelp", ["Dotted ring + help pointer (arrow with ?)", "Anel pontilhado + ponteiro de ajuda (seta com ?)"],
    "styleRingQuestion", ["Dotted ring + question mark", "Anel pontilhado + interrogação"],
    "styleRainbow", ["Rainbow wheel", "Roda colorida"],
    "styleBusy", ["Windows busy cursor (animated)", "Cursor de ocupado do Windows (animado)"],
    "styleBusyStatic", ["Windows busy cursor (still)", "Cursor de ocupado do Windows (parado)"],
    "styleFile", ["Own file (cursor or image)", "Arquivo próprio (cursor ou imagem)"],
    "btnFile", ["File…", "Arquivo…"],
    "lblPointer", ["Pointer:", "Ponteiro:"],
    "pointerVisible", ["Keep visible", "Manter visível"],
    "pointerHidden", ["Hide", "Esconder"],
    "pointerFaded", ["Fade", "Em fade"],
    "btnPreview", ["Preview", "Pré-visualizar"],
    "pickFile", ["Choose a cursor or an image", "Escolha um cursor ou uma imagem"],
    "fileFilter", ["Cursors and images", "Cursores e imagens"],
    "unknownMoving", ["● Pointer input is arriving from a device that Windows does not identify to the script, so it cannot be matched to a row."
        , "● Está chegando entrada de ponteiro de um dispositivo que o Windows não identifica para o script, então não dá para ligar a uma linha."],
    "btnOk", ["OK", "OK"],
    "btnCancel", ["Cancel", "Cancelar"],
    "errRawInput", ["Could not register for mouse input (Raw Input). The script cannot work.", "Não foi possível registrar a entrada de mouse (Raw Input). O script não tem como funcionar."]
)

; ===========================================================================
;  CStartup — "Start with Windows": shortcut in the user's Startup folder
; ===========================================================================
; The shortcut has a fixed name, <name>.lnk. One already there is recognized by that name or by the
; script it starts (<name>-*.ahk / .exe), whatever its version or folder, even when that file is gone.
; Nothing is changed by itself: only a click creates, re-points or deletes it.
class CStartup {
    static sName := "MouseReconnectionIndicator", sFolder := A_Startup, sOther := ""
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
        TrayTip(sMessage, CStartup.sName, "Mute")
    }
}

; ----------------------------------------------------------------------------- state
fPi := 3.141592653589793
sIniFile := A_ScriptDir "\MouseReconnectionIndicator.ini"
; before 1.7.0 the script was MouseReconnectionWaitIndicator: its INI is taken over once
if (!FileExist(sIniFile) && FileExist(A_ScriptDir "\MouseReconnectionWaitIndicator.ini"))
    try FileCopy(A_ScriptDir "\MouseReconnectionWaitIndicator.ini", sIniFile)
; mDevices: device instance ID (upper case) → device record, for the pointing devices present;
; mErrors: same key → error text, for a device that could not be examined;
; mHandles: raw input handle → device record, or 0 when Windows does not name the device;
; lAvailable: a monitored mouse was available at the last evaluation;
; iLastMonitoredInputTick / iLastOtherInputTick: last pointer input known or assumed to come from a
; monitored mouse / known to come from another device; iLastUnknownInputTick: last input from an
; unnamed device; iLastUnknownLostInputTick: the same, only while no monitored mouse was available;
; mMonitored: identity key → {sName, sAddress} of the chosen mice;
; mMovedKeys: old → new identity key of the monitored mice recognised by their address (fAdoptMovedKeys);
; sPhase: "idle", "waiting" (indicator shown), "rise" (reconnected) or "fade" (dismissed);
; lArmed: a monitored mouse was available and no other pointing device took over since
oState := {mDevices: Map(), mErrors: Map(), mHandles: Map(), lRescan: false, iPollCount: 0, sEnumeration: ""
    , lAvailable: false, iLastUnknownInputTick: 0, iLastUnknownLostInputTick: 0, iUnknownSinceTick: 0
    , mMonitored: Map(), sPhase: "idle", iPhaseTick: 0, iAnimationTick: 0
    , lArmed: false, iLostTick: 0, iLastMonitoredInputTick: 0, iLastOtherInputTick: 0
    , lPaused: false, lPreview: false, fOpacity: 0.0, fFrozenAngle: 0.0, fScale: 1.0, sTip: ""
    , sStyle: "ring", sStyleFile: "", sPointerMode: "visible", lCursorHidden: false, lNeverHide: false
    , mMovedKeys: Map()}
; indicator styles, in the order of the list (text key = "style" + name with a capital)
aStyles := ["ring", "ringHelp", "ringQuestion", "rainbow", "busy", "busyStatic", "file"]
; what happens to the pointer while the indicator waits, in the order of the list (text key =
; "pointer" + name with a capital)
aPointerModes := ["visible", "hidden", "faded"]
; the pointer image the script draws itself ("arrow" or "help"): sSource says which one is loaded,
; hCursor is a cursor of its own, iNativeSize its side as loaded and iHotX / iHotY its hot spot;
; hDc / hBitmap hold it drawn once with side iSize, ready to be blended into the indicator
oPointer := {sSource: "", hCursor: 0, iNativeSize: 32, iHotX: 0, iHotY: 0, hDc: 0, hBitmap: 0, hOldBitmap: 0
    , iSize: 0}
; what the "busy", "busyStatic" and "file" styles draw: sSource says what is loaded ("" nothing,
; "busy" the Windows cursor, otherwise the file path); hCursor or hImage is set; iFrameCount and
; iStepMs describe the animation; lOwnCursor: the cursor was loaded from a file and must be destroyed
oBadge := {sSource: "", hCursor: 0, hImage: 0, iFrameCount: 1, iStepMs: 0, lOwnCursor: false}
; drawing surface of the indicator (memory DC + 32-bit bitmap + GDI+ graphics), see fEnsureSurface
oSurface := {iSize: 0, hDc: 0, hBitmap: 0, hOldBitmap: 0, hGraphics: 0, hBrush: 0, hGdiplusToken: 0}
; "Choose mice" window
oChooser := {oGui: 0, oList: 0, aKeys: [], sSignature: "", ddlStyle: 0, ddlPointer: 0, txtStatus: 0, sStatus: ""
    , mSeen: Map(), aOffline: [], hItalicFont: 0}
; device property keys (DEVPROPKEY), see foPropertyKey
oKeyConnected := foPropertyKey("{83DA6326-97A6-4088-9453-A1923F573B29}", 15)   ; Bluetooth device connected
oKeyFriendlyName := foPropertyKey("{A45C254E-DF1C-4EFD-8020-67D146A850E0}", 14) ; DEVPKEY_Device_FriendlyName
oKeyName := foPropertyKey("{B725F130-47EF-101A-A5F1-02608C9EEBAC}", 10)         ; DEVPKEY_NAME
oKeyBusDescription := foPropertyKey("{540B947E-8B40-45BC-A8A2-6A0B894CBDA2}", 4) ; DEVPKEY_Device_BusReportedDeviceDesc
; the same keys as WMI wants them (Win32_PnPEntity.GetDeviceProperties), plus the parent device
sWmiKeyConnected := "{83DA6326-97A6-4088-9453-A1923F573B29} 15"
sWmiKeyFriendlyName := "{A45C254E-DF1C-4EFD-8020-67D146A850E0} 14"
sWmiKeyName := "{B725F130-47EF-101A-A5F1-02608C9EEBAC} 10"
sWmiKeyParent := "{4340A6C5-93FA-4706-972C-7B648008A5A7} 8"                      ; DEVPKEY_Device_Parent
; WMI fallback: oService is the connection to WMI, mEntities caches the Win32_PnPEntity objects by
; instance ID (upper case), sLastError and iCalls are for diagnostics
oWmi := {oService: 0, mEntities: Map(), sLastError: "", iCalls: 0}
; cfgmgr32.dll must stay loaded: the device node handles it gives are valid only while it is. Without
; this, DllCall loads and unloads it at every call and every handle is useless at the next call.
hConfigManager := DllCall("LoadLibrary", "Str", "cfgmgr32.dll", "Ptr")

; ----------------------------------------------------------------------------- start
; per-monitor DPI awareness: pointer and window coordinates in real pixels on every monitor
try DllCall("SetThreadDpiAwarenessContext", "Ptr", -4, "Ptr")

; click-through (WS_EX_TRANSPARENT), per-pixel alpha (WS_EX_LAYERED), never activated (WS_EX_NOACTIVATE)
oOverlay := Gui("+AlwaysOnTop -Caption +ToolWindow -DPIScale +E0x80000 +E0x20 +E0x08000000")

fStartGdiplus()
OnExit(fOnExit)
OnError(fOnError)
fShowSystemCursors()                  ; in case an earlier run was killed while the pointer was hidden
fLoadSettings()
; icon (tray + windows): MouseReconnectionIndicator.ico in the same folder as the script
if (!A_IsCompiled && FileExist(A_ScriptDir "\MouseReconnectionIndicator.ico"))
    TraySetIcon(A_ScriptDir "\MouseReconnectionIndicator.ico")
fBuildTrayMenu()

OnMessage(0x00FF, fOnRawInput)        ; WM_INPUT
OnMessage(0x00FE, fOnDeviceChange)    ; WM_INPUT_DEVICE_CHANGE
if !flRegisterRawInput() {
    MsgBox(fsLoc("errRawInput"), fsLoc("trayTip"), "Iconx")
    ExitApp
}
fEnumerateDevices()
Persistent()
SetTimer(fOnPoll, iPollMs)
fOnPoll()
if (oState.mMonitored.Count = 0)
    fShowChooser()

; ----------------------------------------------------------------------------- functions: general
; Returns a text in the selected language; each "{}" is replaced by the next parameter.
;   psKey - key in mTexts; paParams - values for the "{}" placeholders.
fsLoc(psKey, paParams*) {
    sText := mTexts[psKey][sLanguage = "pt" ? 2 : 1]
    for xParam in paParams
        sText := StrReplace(sText, "{}", xParam, , , 1)
    return sText
}

; Builds the tray menu and sets the double-click action.
fBuildTrayMenu() {
    oMenu := A_TrayMenu
    oMenu.Delete()
    oMenu.Add(fsLoc("menuChoose"), (*) => fShowChooser())
    oMenu.Add(fsLoc("menuPreview"), (*) => fStartPreview())
    oMenu.Add(fsLoc("menuDismiss"), (*) => fDismiss())
    oMenu.Add(fsLoc("menuPause"), fTogglePause)
    oMenu.Add(fsLoc("menuDiagnostics"), (*) => fCopyDiagnostics())
    oMenu.Add()
    CStartupMenu.fAdd(oMenu)
    oMenu.Add()
    oMenu.Add(fsLoc("menuExit"), (*) => ExitApp())
    oMenu.Default := fsLoc("menuChoose")
    A_IconTip := fsLoc("trayTip")
}

; Tray menu: pauses or resumes the monitoring (the indicator is removed while paused).
fTogglePause(*) {
    oState.lPaused := !oState.lPaused
    if oState.lPaused {
        A_TrayMenu.Check(fsLoc("menuPause"))
        oState.lPreview := false
        fHideIndicator()
    } else {
        A_TrayMenu.Uncheck(fsLoc("menuPause"))
    }
    oState.lArmed := false
    oState.iLostTick := 0
    fUpdateTip()
}

; Shows the state in the tray icon tooltip (only when it changed).
fUpdateTip() {
    sDetail := oState.lPaused ? fsLoc("tipPaused")
        : oState.mMonitored.Count = 0 ? fsLoc("tipNone")
        : flMonitoredAvailable() ? fsLoc("tipAvailable")
        : oState.sPhase = "waiting" ? fsLoc("tipWaiting") : fsLoc("tipLost")
    sTip := fsLoc("trayTip") " — " sDetail
    if (sTip != oState.sTip) {
        oState.sTip := sTip
        A_IconTip := sTip
    }
}

; Releases the drawing resources when the script ends.
fOnExit(*) {
    if oState.lCursorHidden
        fShowSystemCursors()
    fFreeBadge()
    fFreePointer()
    fFreeSurface()
    if oSurface.hBrush
        DllCall("gdiplus\GdipDeleteBrush", "Ptr", oSurface.hBrush)
    if oSurface.hGdiplusToken
        DllCall("gdiplus\GdiplusShutdown", "Ptr", oSurface.hGdiplusToken)
}

; ----------------------------------------------------------------------------- functions: settings file
; Reads the sidecar INI: the monitored mice ([Monitored]: Count, KeyN, NameN, AddressN) and the
; indicator style ([Indicator]: Style, File).
fLoadSettings() {
    sStyle := IniRead(sIniFile, "Indicator", "Style", "ring")
    for sKnownStyle in aStyles {
        if (sKnownStyle = sStyle)
            oState.sStyle := sKnownStyle
    }
    oState.sStyleFile := IniRead(sIniFile, "Indicator", "File", "")
    ; before 1.5.0 there was only HidePointer (0 or 1), which the dotted ring ignored
    lOldHide := SubStr(oState.sStyle, 1, 4) != "ring" && IniRead(sIniFile, "Indicator", "HidePointer", "1") != "0"
    sMode := IniRead(sIniFile, "Indicator", "Pointer", lOldHide ? "hidden" : "visible")
    for sKnownMode in aPointerModes {
        if (sKnownMode = sMode)
            oState.sPointerMode := sKnownMode
    }
    oState.mMonitored := Map()
    iCount := 0
    try iCount := Integer(IniRead(sIniFile, "Monitored", "Count", "0"))
    loop iCount {
        sKey := IniRead(sIniFile, "Monitored", "Key" A_Index, "")
        if (sKey = "")
            continue
        oState.mMonitored[sKey] := {sName: IniRead(sIniFile, "Monitored", "Name" A_Index, sKey)
            , sAddress: IniRead(sIniFile, "Monitored", "Address" A_Index, "")}
    }
}

; Writes the monitored mice and the indicator style to the sidecar INI (created as UTF-16 so any
; device name or path is kept).
fSaveSettings() {
    try {
        if !FileExist(sIniFile)
            FileAppend("[Monitored]`r`n", sIniFile, "UTF-16")
        else
            IniDelete(sIniFile, "Monitored")
        IniWrite(oState.mMonitored.Count, sIniFile, "Monitored", "Count")
        iIndex := 0
        for sKey, oEntry in oState.mMonitored {
            iIndex += 1
            IniWrite(sKey, sIniFile, "Monitored", "Key" iIndex)
            IniWrite(oEntry.sName, sIniFile, "Monitored", "Name" iIndex)
            IniWrite(oEntry.sAddress, sIniFile, "Monitored", "Address" iIndex)
        }
    }
    fSaveStyle()
}

; Writes the indicator style, its file and the pointer mode to the sidecar INI ([Indicator]: Style,
; File, Pointer). Called whenever one of them is changed in the "Choose mice" window.
fSaveStyle() {
    try {
        if !FileExist(sIniFile)
            FileAppend("[Indicator]`r`n", sIniFile, "UTF-16")
        IniWrite(oState.sStyle, sIniFile, "Indicator", "Style")
        IniWrite(oState.sStyleFile, sIniFile, "Indicator", "File")
        IniWrite(oState.sPointerMode, sIniFile, "Indicator", "Pointer")
    }
}

; ----------------------------------------------------------------------------- functions: raw input
; Registers the script for mouse raw input in the background, with device arrival/removal notices.
; Returns true on success.
flRegisterRawInput() {
    oDevice := Buffer(8 + A_PtrSize, 0)           ; RAWINPUTDEVICE
    NumPut("UShort", 1, oDevice, 0)               ; usage page: generic desktop
    NumPut("UShort", 2, oDevice, 2)               ; usage: mouse
    NumPut("UInt", 0x100 | 0x2000, oDevice, 4)    ; RIDEV_INPUTSINK | RIDEV_DEVNOTIFY
    NumPut("Ptr", A_ScriptHwnd, oDevice, 8)
    return DllCall("RegisterRawInputDevices", "Ptr", oDevice, "UInt", 1, "UInt", oDevice.Size, "Int") != 0
}

; Brings mDevices up to date with the pointing devices present in Windows. Their instance IDs are
; gathered from the mouse device interfaces and from the device nodes of the Mouse class and, when
; both give nothing, from WMI (some systems hide the first two from the script). New devices are
; examined and added, the ones that are gone are removed.
fEnumerateDevices() {
    static iLastWmiTick := 0
    mPresent := Map()
    sSummary := "interfaces " fsCollectInterfaces(mPresent)
    sSummary .= " (total " mPresent.Count "), class " fsCollectClassNodes(mPresent) " (total " mPresent.Count ")"
    if (mPresent.Count = 0) {
        ; WMI is slow: asked at most every 3 seconds
        if (!iLastWmiTick || A_TickCount - iLastWmiTick >= 3000) {
            iLastWmiTick := A_TickCount
            sSummary .= ", WMI " fsCollectWmi(mPresent) " (total " mPresent.Count ")"
        } else {
            return                                ; keeps what the last WMI answer gave
        }
    }
    oState.sEnumeration := sSummary
    for sIdKey, sInstanceId in mPresent {
        if !oState.mDevices.Has(sIdKey)
            fAddDevice(sInstanceId)
    }
    aGone := []
    for sIdKey, oRecord in oState.mDevices {
        if !mPresent.Has(sIdKey)
            aGone.Push(sIdKey)
    }
    for sIdKey in aGone {
        oState.mDevices.Delete(sIdKey)
        if oState.mErrors.Has(sIdKey)
            oState.mErrors.Delete(sIdKey)
    }
    if aGone.Length
        oState.mHandles := Map()                  ; the handles are matched again at their next input
    fAdoptMovedKeys()
}

; A monitored Bluetooth mouse can change identity key while it is the same mouse: Windows may set its
; BLE device up again without the VID:PID in the IDs ("BT:046D:B036" becomes
; "ID:HID\{00001812-…}_D59F2117E278&COL01"). When a present device has the address saved with a
; monitored key, no present device has that key and the device's own key is not monitored, the saved
; choice moves to the device's key and the INI is rewritten. The old → new keys are kept in
; oState.mMovedKeys for the ticks of the open "Choose mice" window.
fAdoptMovedKeys() {
    if (oState.mMonitored.Count = 0)
        return
    mPresentKeys := Map()
    for sIdKey, oRecord in oState.mDevices {
        if oRecord
            mPresentKeys[oRecord.sKey] := true
    }
    lChanged := false
    for sIdKey, oRecord in oState.mDevices {
        if (!oRecord || oRecord.sAddress = "" || oState.mMonitored.Has(oRecord.sKey))
            continue
        for sOldKey, oSaved in oState.mMonitored {
            if (mPresentKeys.Has(sOldKey) || StrUpper(StrReplace(oSaved.sAddress, ":")) != oRecord.sAddress)
                continue
            oState.mMonitored.Delete(sOldKey)
            oState.mMonitored[oRecord.sKey] := {sName: oRecord.sName, sAddress: fsFormatAddress(oRecord.sAddress)}
            oState.mMovedKeys[sOldKey] := oRecord.sKey
            lChanged := true
            break
        }
    }
    if lChanged
        fSaveSettings()
}

; Adds to pmPresent (upper-case instance ID → instance ID) the devices that have a present device
; interface of the mouse class ({378DE44C-56EF-11D1-BC8C-00A0C91405DD}). Returns a short text with
; the results of the calls, for diagnostics.
;   pmPresent - Map to fill.
fsCollectInterfaces(pmPresent) {
    static oClass := 0
    if !oClass {
        oClass := Buffer(16, 0)
        DllCall("ole32\CLSIDFromString", "WStr", "{378DE44C-56EF-11D1-BC8C-00A0C91405DD}", "Ptr", oClass)
    }
    try {
        iLength := 0
        iResult := DllCall("cfgmgr32\CM_Get_Device_Interface_List_SizeW", "UInt*", &iLength, "Ptr", oClass
            , "Ptr", 0, "UInt", 0, "UInt")         ; 0 = only the devices present
        if (iResult != 0 || iLength < 2)
            return "size result " iResult " length " iLength
        oList := Buffer((iLength + 2) * 2, 0)
        iResult := DllCall("cfgmgr32\CM_Get_Device_Interface_ListW", "Ptr", oClass, "Ptr", 0, "Ptr", oList
            , "UInt", iLength, "UInt", 0, "UInt")
        if (iResult != 0)
            return "list result " iResult
        for sPath in faSplitStringList(oList, iLength) {
            sInstanceId := fsInstanceIdFromPath(sPath)
            pmPresent[StrUpper(sInstanceId)] := sInstanceId
        }
        return "ok length " iLength
    } catch Error as oError {
        return "error " oError.Message
    }
}

; Adds to pmPresent the present device nodes of the Mouse setup class
; ({4D36E96F-E325-11CE-BFC1-08002BE10318}). Returns a short text with the results, for diagnostics.
;   pmPresent - Map to fill (upper-case instance ID → instance ID).
fsCollectClassNodes(pmPresent) {
    sClass := "{4D36E96F-E325-11CE-BFC1-08002BE10318}"
    try {
        iLength := 0
        iResult := DllCall("cfgmgr32\CM_Get_Device_ID_List_SizeW", "UInt*", &iLength, "WStr", sClass
            , "UInt", 0x300, "UInt")               ; CM_GETIDLIST_FILTER_CLASS | CM_GETIDLIST_FILTER_PRESENT
        if (iResult != 0 || iLength < 2)
            return "size result " iResult " length " iLength
        oList := Buffer((iLength + 2) * 2, 0)
        iResult := DllCall("cfgmgr32\CM_Get_Device_ID_ListW", "WStr", sClass, "Ptr", oList, "UInt", iLength
            , "UInt", 0x300, "UInt")
        if (iResult != 0)
            return "list result " iResult
        for sInstanceId in faSplitStringList(oList, iLength)
            pmPresent[StrUpper(sInstanceId)] := sInstanceId
        return "ok length " iLength
    } catch Error as oError {
        return "error " oError.Message
    }
}

; Adds to pmPresent the pointing devices WMI knows (Win32_PointingDevice, which lists the present
; ones). Returns a short text with the result, for diagnostics.
;   pmPresent - Map to fill (upper-case instance ID → instance ID).
fsCollectWmi(pmPresent) {
    try {
        iFound := 0
        for oDevice in ComObjGet("winmgmts:").ExecQuery("SELECT PNPDeviceID FROM Win32_PointingDevice") {
            sInstanceId := oDevice.PNPDeviceID
            if (sInstanceId != "") {
                pmPresent[StrUpper(sInstanceId)] := sInstanceId
                iFound += 1
            }
        }
        return "ok " iFound
    } catch Error as oError {
        return "error " oError.Message
    }
}

; Returns the strings of a Windows string list (zero-terminated strings, ended by an empty one).
;   poList - Buffer with the list; piLength - its length in characters.
faSplitStringList(poList, piLength) {
    aStrings := []
    iOffset := 0
    while (iOffset < piLength * 2) {
        sString := StrGet(poList.Ptr + iOffset, "UTF-16")
        if (sString = "")
            break
        aStrings.Push(sString)
        iOffset += (StrLen(sString) + 1) * 2
    }
    return aStrings
}

; WM_INPUT: notes which device produced pointer input. Kept as short as possible (it runs for every
; mouse report); returning nothing lets Windows do its default processing.
fOnRawInput(pxWParam, pxLParam, piMessage, pwWindow) {
    static oHeader := Buffer(8 + 2 * A_PtrSize, 0)   ; RAWINPUTHEADER
    iSize := oHeader.Size
    if (DllCall("GetRawInputData", "Ptr", pxLParam, "UInt", 0x10000005, "Ptr", oHeader, "UInt*", &iSize
        , "UInt", oHeader.Size, "UInt") = 0xFFFFFFFF)
        return
    fNoteInput(NumGet(oHeader, 8, "Ptr"))
}

; Records pointer input: from a monitored mouse, from another pointing device or, when Windows does
; not name the source, from an unnamed device. Unnamed input is taken as the monitored mouse's while
; one is available (it cannot be told apart) and kept aside while none is (see fEvaluate).
;   phDevice - raw input handle of the source device (0 when Windows gives none).
fNoteInput(phDevice) {
    iNow := A_TickCount
    oRecord := 0
    if phDevice {
        if !oState.mHandles.Has(phDevice)
            fResolveHandle(phDevice)
        oRecord := oState.mHandles[phDevice]
    } else if !lUnknownSourceCounts {
        return
    }
    if oRecord {
        oRecord.iLastInputTick := iNow
        if oState.mMonitored.Has(oRecord.sKey) {
            oRecord.lConnected := true            ; it is talking, whatever the last connection check said
            oState.iLastMonitoredInputTick := iNow
        } else {
            oState.iLastOtherInputTick := iNow
        }
    } else {
        oState.iLastUnknownInputTick := iNow
        if oState.lAvailable
            oState.iLastMonitoredInputTick := iNow
        else
            oState.iLastUnknownLostInputTick := iNow
    }
}

; Matches a raw input handle to a device record by the device path Windows gives for it (turned
; into an instance ID), and keeps
; the answer in mHandles (0 when Windows gives no path or no present device has it).
;   phDevice - raw input handle.
fResolveHandle(phDevice) {
    oRecord := 0
    sPath := ""
    try sPath := fsRawDeviceName(phDevice)
    if (sPath != "") {
        sIdKey := StrUpper(fsInstanceIdFromPath(sPath))
        if !oState.mDevices.Has(sIdKey)
            fEnumerateDevices()
        if oState.mDevices.Has(sIdKey)
            oRecord := oState.mDevices[sIdKey]
    }
    oState.mHandles[phDevice] := oRecord
}

; WM_INPUT_DEVICE_CHANGE: a pointing device arrived (wParam 1) or was removed (wParam 2). The device
; list is brought up to date at the next poll.
fOnDeviceChange(pxWParam, pxLParam, piMessage, pwWindow) {
    oState.lRescan := true
    if (pxWParam = 2 && oState.mHandles.Has(pxLParam))
        oState.mHandles.Delete(pxLParam)
}

; Adds a present device to mDevices. When examining it fails, the error is kept in mErrors and the
; device is described by its path alone.
;   psPath - device instance ID (a device interface path is accepted too).
fAddDevice(psPath) {
    sPathKey := StrUpper(fsInstanceIdFromPath(psPath))
    oRecord := 0
    try {
        oRecord := foDescribeDevice(psPath)
    } catch Error as oError {
        oState.mErrors[sPathKey] := oError.Message " (" oError.What ", line " oError.Line ")"
        try oRecord := foFallbackRecord(psPath)
    }
    if oRecord
        oState.mDevices[sPathKey] := oRecord
}

; Builds a device record from the device path alone (no device tree, no connection state), for a
; device that foDescribeDevice could not examine.
;   psPath - device instance ID or device interface path.
foFallbackRecord(psPath) {
    sPath := psPath
    sUpperPath := StrUpper(sPath)
    sInstanceId := fsInstanceIdFromPath(sPath)
    sVendor := "", sProduct := "", sBus := "other"
    if RegExMatch(sUpperPath, "VID_([0-9A-F]{4})&PID_([0-9A-F]{4})", &oMatch)
        sVendor := oMatch[1], sProduct := oMatch[2], sBus := "usb"
    else if RegExMatch(sUpperPath, "VID&([0-9A-F]{2,8})_PID&([0-9A-F]{4})", &oMatch)
        sVendor := SubStr("0000" oMatch[1], -4), sProduct := oMatch[2], sBus := "bt"
    if InStr(sUpperPath, "{00001812-0000-1000-8000-00805F9B34FB}")
        sBus := "ble"
    else if InStr(sUpperPath, "{00001124-0000-1000-8000-00805F9B34FB}")
        sBus := "bt"
    lBluetooth := (sBus = "bt" || sBus = "ble")
    if (sVendor != "")
        sKey := (lBluetooth ? "BT" : sBus = "usb" ? "USB" : "HID") ":" sVendor ":" sProduct
    else {
        iLastSlash := InStr(sInstanceId, "\", , -1)
        sKey := "ID:" StrUpper(iLastSlash ? SubStr(sInstanceId, 1, iLastSlash - 1) : sInstanceId)
    }
    return {sPath: sPath, sInstanceId: sInstanceId, sBus: sBus, sVendor: sVendor
        , sProduct: sProduct, sKey: sKey, sName: fsShortName(sInstanceId, sBus, sVendor, sProduct)
        , sAddress: "", iConnectionNode: 0, sConnectionId: "", sStateSource: "", xWmiState: "", iLastWmiTick: 0
        , lStateKnown: false, lConnected: true, iLastInputTick: 0, sChain: ""}
}

; Tray menu: copies to the clipboard a report of what the script sees: the raw input device list and,
; for each pointing device, its path, the record built from it and any error.
fCopyDiagnostics() {
    sReport := "MouseReconnectionIndicator diagnostics`r`n"
        . "AutoHotkey " A_AhkVersion ", " (A_PtrSize * 8) "-bit, Windows " A_OSVersion ", admin " A_IsAdmin "`r`n"
        . "Style " oState.sStyle ", pointer " oState.sPointerMode ", phase " oState.sPhase
        . ", armed " oState.lArmed "`r`n"
        . "cfgmgr32 module " Format("0x{:X}", hConfigManager) "`r`n"
    for sKey, oSaved in oState.mMonitored
        sReport .= "Monitored: " sKey " | " oSaved.sName " | " oSaved.sAddress "`r`n"
    for sOldKey, sNewKey in oState.mMovedKeys
        sReport .= "Moved by address: " sOldKey " -> " sNewKey "`r`n"
    ; the raw input device list, asked again now
    iEntrySize := 2 * A_PtrSize
    iCount := 0
    iFirst := DllCall("GetRawInputDeviceList", "Ptr", 0, "UInt*", &iCount, "UInt", iEntrySize, "UInt")
    sReport .= "GetRawInputDeviceList: result " iFirst ", devices " iCount ", last error " A_LastError "`r`n"
    if (iCount > 0) {
        oList := Buffer(iCount * iEntrySize, 0)
        iFilled := DllCall("GetRawInputDeviceList", "Ptr", oList, "UInt*", &iCount, "UInt", iEntrySize, "UInt")
        sReport .= "  filled " iFilled "`r`n"
        if (iFilled != 0xFFFFFFFF) {
            loop iFilled {
                iOffset := (A_Index - 1) * iEntrySize
                hDevice := NumGet(oList, iOffset, "Ptr")
                sPath := "", sDetails := ""
                try sPath := fsRawDeviceName(hDevice, &sDetails)
                sReport .= "  [" A_Index "] handle " Format("0x{:X}", hDevice) " type "
                    . NumGet(oList, iOffset + A_PtrSize, "UInt") " matched "
                    . (oState.mHandles.Has(hDevice) ? (oState.mHandles[hDevice] ? 1 : 0) : "-")
                    . " path " sPath " (" Trim(sDetails) ")`r`n"
            }
        }
    }
    fEnumerateDevices()
    sReport .= "Device sources: " oState.sEnumeration "`r`n"
    sReport .= "Unnamed input: last " (oState.iLastUnknownInputTick ? (A_TickCount - oState.iLastUnknownInputTick) " ms ago" : "never")
        . ", monitored available " oState.lAvailable "`r`n"
    for sPathKey, sError in oState.mErrors
        sReport .= "  ERROR " sPathKey ": " sError "`r`n"
    sReport .= "Known devices: " oState.mDevices.Count "`r`n"
    for sPathKey, oRecord in oState.mDevices {
        sReport .= "  device"
        if !oRecord
            sReport .= " (unreadable)`r`n"
        else
            sReport .= "`r`n    key " oRecord.sKey " | name " oRecord.sName " | bus " oRecord.sBus " | address "
                . oRecord.sAddress "`r`n    path " oRecord.sPath "`r`n    instance " oRecord.sInstanceId
                . "`r`n    chain " oRecord.sChain "`r`n    connection node " oRecord.iConnectionNode
                . " (" (oRecord.iConnectionNode ? fsNodeId(oRecord.iConnectionNode) : "") ") connection id "
                . oRecord.sConnectionId " state source " oRecord.sStateSource " state known "
                . oRecord.lStateKnown " connected " oRecord.lConnected " last input "
                . (oRecord.iLastInputTick ? (A_TickCount - oRecord.iLastInputTick) " ms ago" : "never") "`r`n"
    }
    ; how each known device is found in the device tree: result codes of the variants of the call
    for sPathKey, oRecord in oState.mDevices {
        if !oRecord
            continue
        sReport .= "Locate " oRecord.sInstanceId ":"
        for aVariant in [["cfgmgr32\CM_Locate_DevNodeW", 0], ["cfgmgr32\CM_Locate_DevNodeW", 1]
            , ["setupapi\CM_Locate_DevNodeW", 0]] {
            iNode := 0, sResult := ""
            try {
                iCode := DllCall(aVariant[1], "UInt*", &iNode, "WStr", oRecord.sInstanceId, "UInt", aVariant[2], "UInt")
                sResult := "code " iCode " node " iNode
                if iNode
                    sResult .= " id " fsNodeId(iNode) " parent " fiParentNode(iNode) " name "
                        . fxNodeProperty(iNode, oKeyName)
            } catch Error as oError {
                sResult := "error " oError.Message
            }
            sReport .= "`r`n    " aVariant[1] " flags " aVariant[2] ": " sResult
        }
        sReport .= "`r`n"
    }
    ; what WMI answers for the Bluetooth device of each known device (the fallback of the device tree)
    for sPathKey, oRecord in oState.mDevices {
        if (!oRecord || oRecord.sConnectionId = "")
            continue
        oWmi.sLastError := ""
        sReport .= "WMI " oRecord.sConnectionId ": connected [" fxWmiProperty(oRecord.sConnectionId, sWmiKeyConnected)
            . "] friendly name [" fxWmiProperty(oRecord.sConnectionId, sWmiKeyFriendlyName) "] name ["
            . fxWmiProperty(oRecord.sConnectionId, sWmiKeyName) "] error [" oWmi.sLastError "]`r`n"
    }
    sReport .= "WMI calls so far " oWmi.iCalls ", last error [" oWmi.sLastError "]`r`n"
    ; the surroundings: remote session, filter drivers of the Mouse class, WMI, HID and Bluetooth devices
    sReport .= "Remote session " DllCall("GetSystemMetrics", "Int", 0x1000, "Int") ", session name "
        . EnvGet("SESSIONNAME") "`r`n"
    for sValueName in ["UpperFilters", "LowerFilters"] {
        sFilters := ""
        try sFilters := RegRead("HKLM\SYSTEM\CurrentControlSet\Control\Class\{4D36E96F-E325-11CE-BFC1-08002BE10318}"
            , sValueName)
        sReport .= "Mouse class " sValueName ": " StrReplace(sFilters, "`n", ", ") "`r`n"
    }
    sReport .= "WMI Win32_PointingDevice:`r`n"
    try {
        for oDevice in ComObjGet("winmgmts:").ExecQuery("SELECT * FROM Win32_PointingDevice")
            sReport .= "  " oDevice.PNPDeviceID " | " oDevice.Name " | status " oDevice.Status " | error code "
                . oDevice.ConfigManagerErrorCode "`r`n"
    } catch Error as oError {
        sReport .= "  error " oError.Message "`r`n"
    }
    for sEnumerator in ["HID", "BTHENUM", "BTHLE", "BTHLEDEVICE", "USB", "ACPI"] {
        sReport .= "Present devices of " sEnumerator ":"
        try {
            iLength := 0
            iResult := DllCall("cfgmgr32\CM_Get_Device_ID_List_SizeW", "UInt*", &iLength, "WStr", sEnumerator
                , "UInt", 0x101, "UInt")           ; CM_GETIDLIST_FILTER_ENUMERATOR | CM_GETIDLIST_FILTER_PRESENT
            sReport .= " size result " iResult " length " iLength "`r`n"
            if (iResult = 0 && iLength >= 2) {
                oIds := Buffer((iLength + 2) * 2, 0)
                if (DllCall("cfgmgr32\CM_Get_Device_ID_ListW", "WStr", sEnumerator, "Ptr", oIds, "UInt", iLength
                    , "UInt", 0x101, "UInt") = 0) {
                    for sInstanceId in faSplitStringList(oIds, iLength) {
                        iNode := fiLocateNode(sInstanceId)
                        sReport .= "  " sInstanceId " | " (iNode ? fxNodeProperty(iNode, oKeyName) : "?") "`r`n"
                    }
                }
            }
        } catch Error as oError {
            sReport .= " error " oError.Message "`r`n"
        }
    }
    A_Clipboard := sReport
    ToolTip(fsLoc("diagCopied"))                  ; no confirmation to click: a tooltip that leaves by itself
    SetTimer(() => ToolTip(), -2500)
}

; ----------------------------------------------------------------------------- functions: device description
; Builds the record of a pointing device: who it is (identity key, name, address), how it is connected
; and which device node tells its Bluetooth connection state.
;   psPath - device instance ID or device interface path.
; Record: sPath (what the device was found by), sInstanceId, sBus ("usb", "bt", "ble", "other"),
;   sVendor, sProduct (4 hex digits or ""), sKey (identity), sName, sAddress (Bluetooth address or ""),
;   sConnectionId (instance ID of the Bluetooth device that has the connection state, "" if none),
;   iConnectionNode (its devnode, 0 when the device tree cannot be read), sStateSource (where the state
;   came from: "devnode", "wmi" or "none"), xWmiState / iLastWmiTick (last WMI answer and when),
;   lStateKnown (the state could be read),
;   lConnected, iLastInputTick, sChain (the IDs of the device and its ancestors, for diagnostics).
foDescribeDevice(psPath) {
    sPath := psPath

    sUpperPath := StrUpper(sPath)
    sInstanceId := fsInstanceIdFromPath(sPath)
    ; the device and its ancestors in the device tree (node handles and IDs, upper case)
    aNodes := [], aIds := []
    iNode := fiLocateNode(sInstanceId)
    while (iNode && aNodes.Length < 8) {
        aNodes.Push(iNode)
        aIds.Push(StrUpper(fsNodeId(iNode)))
        iNode := fiParentNode(iNode)
    }

    ; connection family
    sBus := "other"
    if InStr(sUpperPath, "{00001812-0000-1000-8000-00805F9B34FB}")        ; HID over GATT
        sBus := "ble"
    else if InStr(sUpperPath, "{00001124-0000-1000-8000-00805F9B34FB}")   ; Bluetooth HID profile
        sBus := "bt"
    else {
        for sId in aIds {
            if (SubStr(sId, 1, 5) = "BTHLE") {
                sBus := "ble"
                break
            }
            if (SubStr(sId, 1, 8) = "BTHENUM\") {
                sBus := "bt"
                break
            }
            if (SubStr(sId, 1, 4) = "USB\") {
                sBus := "usb"
                break
            }
        }
    }
    lBluetooth := (sBus = "bt" || sBus = "ble")

    ; vendor and product numbers: USB "VID_046D&PID_C52B", Bluetooth "VID&0002046D_PID&B01D"
    ; (classic) or "VID&02046D_PID&B023" (BLE); the vendor is the last 4 digits
    sVendor := "", sProduct := ""
    if RegExMatch(sUpperPath, "VID_([0-9A-F]{4})&PID_([0-9A-F]{4})", &oMatch)
        sVendor := oMatch[1], sProduct := oMatch[2]
    else if RegExMatch(sUpperPath, "VID&([0-9A-F]{2,8})_PID&([0-9A-F]{4})", &oMatch)
        sVendor := SubStr("0000" oMatch[1], -4), sProduct := oMatch[2]

    ; Bluetooth: the node of the Bluetooth device itself (BTHENUM\DEV_<address> or BTHLE\DEV_<address>)
    iConnectionNode := 0, sAddress := "", sConnectionId := ""
    if lBluetooth {
        for iIndex, sId in aIds {
            if RegExMatch(sId, "^BTH(?:ENUM|LE)\\DEV_([0-9A-F]{12})", &oMatch) {
                iConnectionNode := aNodes[iIndex], sAddress := oMatch[1], sConnectionId := sId
                break
            }
        }
        if (sConnectionId = "") {
            ; the Bluetooth device is not an ancestor (classic Bluetooth) or the device tree could not
            ; be read: its address is in the instance ID (BLE) or in the ID of an ancestor (classic);
            ; without a tree, WMI is asked for the parent
            aSearch := [StrUpper(sInstanceId)]
            for sId in aIds
                aSearch.Push(sId)
            if (aIds.Length = 0) {
                sParentId := fxWmiProperty(sInstanceId, sWmiKeyParent)
                if (sParentId != "")
                    aSearch.Push(StrUpper(sParentId))
            }
            for sId in aSearch {
                if RegExMatch(sId, "(?<![0-9A-F\-])([0-9A-F]{12})(?![0-9A-F])", &oMatch) {
                    sAddress := oMatch[1]
                    break
                }
            }
            if (sAddress != "") {
                sConnectionId := fsFindBluetoothId(sAddress)
                if (sConnectionId != "")
                    iConnectionNode := fiLocateNode(sConnectionId)
            }
        }
    }

    ; name: the Bluetooth device's own name, the description a USB device reports, or the name of the
    ; pointing device node; the last one is generic ("HID-compliant mouse"), so a device without
    ; VID:PID gets its hardware ID added. Without any of them, a short name made from the IDs.
    sName := ""
    if (lBluetooth && sConnectionId != "") {
        if iConnectionNode {
            sName := fxNodeProperty(iConnectionNode, oKeyFriendlyName)
            if (sName = "")
                sName := fxNodeProperty(iConnectionNode, oKeyName)
        }
        if (sName = "") {
            sName := fxWmiProperty(sConnectionId, sWmiKeyFriendlyName)
            if (sName = "")
                sName := fxWmiProperty(sConnectionId, sWmiKeyName)
        }
    } else if (sBus = "usb") {
        for iIndex, sId in aIds {
            if (SubStr(sId, 1, 4) = "USB\") {
                sName := fxNodeProperty(aNodes[iIndex], oKeyBusDescription)
                break
            }
        }
    }
    if (sName = "" && aNodes.Length) {
        sName := fxNodeProperty(aNodes[1], oKeyName)
        if (sName != "" && sVendor = "")
            sName .= " (" fsHardwareName(sInstanceId) ")"
    }
    if (sName = "")
        sName := fsShortName(sInstanceId, sBus, sVendor, sProduct)

    ; identity: connection family + VID:PID; without them, the hardware part of the instance ID
    if (sVendor != "")
        sKey := (lBluetooth ? "BT" : sBus = "usb" ? "USB" : "HID") ":" sVendor ":" sProduct
    else {
        iLastSlash := InStr(sInstanceId, "\", , -1)
        sKey := "ID:" StrUpper(iLastSlash ? SubStr(sInstanceId, 1, iLastSlash - 1) : sInstanceId)
    }

    sChain := ""
    for sId in aIds
        sChain .= (sChain = "" ? "" : " < ") sId
    oRecord := {sPath: sPath, sInstanceId: sInstanceId, sBus: sBus, sVendor: sVendor
        , sProduct: sProduct, sKey: sKey, sName: sName, sAddress: sAddress, iConnectionNode: iConnectionNode
        , sConnectionId: sConnectionId, sStateSource: "", xWmiState: "", iLastWmiTick: 0
        , lStateKnown: false, lConnected: true, iLastInputTick: 0, sChain: sChain}
    fReadConnection(oRecord)
    return oRecord
}

; Returns the hardware part of an instance ID without the collection or interface suffix:
; "HID\HTIX5288&Col01\5&148e01a2&0&0000" → "HTIX5288".
;   psInstanceId - device instance ID.
fsHardwareName(psInstanceId) {
    aParts := StrSplit(psInstanceId, "\")
    sHardware := aParts.Length >= 2 ? aParts[2] : psInstanceId
    return RegExReplace(sHardware, "i)&(?:Col|MI_)[0-9A-F]+$")
}

; Returns a short name for a device that has no name of its own: the connection type with the
; VID:PID ("Bluetooth LE 1235:AA22"), or the hardware ID when there are no such numbers.
;   psInstanceId - device instance ID; psBus - "usb", "bt", "ble" or "other"; psVendor, psProduct -
;   4 hex digits each, or "".
fsShortName(psInstanceId, psBus, psVendor, psProduct) {
    if (psVendor = "")
        return fsHardwareName(psInstanceId)
    return (psBus = "ble" ? "Bluetooth LE" : psBus = "bt" ? "Bluetooth" : psBus = "usb" ? "USB" : "HID")
        . " " psVendor ":" psProduct
}

; Reads a device property through WMI (Win32_PnPEntity.GetDeviceProperties), for when the device tree
; gives no answer. Returns the text of a string property, 1 or 0 for a boolean one, and "" when the
; device or the property does not exist or WMI fails (the error text is kept in oWmi.sLastError).
;   psInstanceId - device instance ID; psKey - property key as "{GUID} number".
fxWmiProperty(psInstanceId, psKey) {
    sIdKey := StrUpper(psInstanceId)
    oWmi.iCalls += 1
    try {
        if !oWmi.oService
            oWmi.oService := ComObjGet("winmgmts:\\.\root\cimv2")
        if !oWmi.mEntities.Has(sIdKey)
            oWmi.mEntities[sIdKey] := oWmi.oService.Get("Win32_PnPEntity.DeviceID='"
                . StrReplace(StrReplace(psInstanceId, "\", "\\"), "'", "\'") "'")
        oEntity := oWmi.mEntities[sIdKey]
        oInput := oEntity.Methods_.Item("GetDeviceProperties").InParameters.SpawnInstance_()
        aKeys := ComObjArray(12, 1)               ; array of 1 VARIANT
        aKeys[0] := psKey
        oInput.devicePropertyKeys := aKeys
        oOutput := oEntity.ExecMethod_("GetDeviceProperties", oInput)
        for oProperty in oOutput.deviceProperties {
            iType := oProperty.Type
            if (iType = 17)                       ; DEVPROP_TYPE_BOOLEAN
                return oProperty.Data ? 1 : 0
            if (iType = 18)                       ; DEVPROP_TYPE_STRING
                return String(oProperty.Data)
        }
    } catch Error as oError {
        oWmi.sLastError := oError.Message
        if oWmi.mEntities.Has(sIdKey)
            oWmi.mEntities.Delete(sIdKey)         ; asked again from scratch next time
    }
    return ""
}

; Returns the device interface path of a raw input device ("" on failure). The path is read into a
; large fixed buffer: the size Windows announces when asked first is not reliable. Only if that fails,
; the announced size (with room to spare) is tried.
;   phDevice - raw input handle; &psDetails - receives what each attempt returned, for diagnostics.
fsRawDeviceName(phDevice, &psDetails := "") {
    psDetails := ""
    for iAttempt in [1, 2] {
        iCapacity := 4096                         ; characters
        if (iAttempt = 2) {
            iAnnounced := 0
            iQuery := DllCall("GetRawInputDeviceInfoW", "Ptr", phDevice, "UInt", 0x20000007, "Ptr", 0
                , "UInt*", &iAnnounced, "UInt")
            psDetails .= " query=" iQuery " announced=" iAnnounced " error=" A_LastError
            iCapacity := Max(iAnnounced, 1) * 2 + 260
        }
        oName := Buffer((iCapacity + 2) * 2, 0)
        iLength := iCapacity
        iResult := DllCall("GetRawInputDeviceInfoW", "Ptr", phDevice, "UInt", 0x20000007, "Ptr", oName
            , "UInt*", &iLength, "UInt")
        psDetails .= " attempt" iAttempt "=" iResult " size=" iLength " error=" A_LastError
        sName := StrGet(oName, "UTF-16")
        if (iResult != 0xFFFFFFFF && sName != "")
            return sName
    }
    return ""
}

; Converts a device interface path to a device instance ID:
; "\\?\HID#VID_046D&PID_C52B&MI_01#7&1a2b&0&0000#{378de44c-…}" → "HID\VID_046D&PID_C52B&MI_01\7&1a2b&0&0000".
;   psPath - device interface path.
fsInstanceIdFromPath(psPath) {
    sId := psPath
    if (SubStr(sId, 1, 4) = "\\?\" || SubStr(sId, 1, 4) = "\??\")
        sId := SubStr(sId, 5)
    iClassStart := InStr(sId, "#{", , -1)         ; the interface class GUID is the last part
    if iClassStart
        sId := SubStr(sId, 1, iClassStart - 1)
    return StrReplace(sId, "#", "\")
}

; Returns the device node handle of an instance ID (0 when not found); absent devices are found too.
;   psInstanceId - device instance ID.
fiLocateNode(psInstanceId) {
    iNode := 0
    if (DllCall("cfgmgr32\CM_Locate_DevNodeW", "UInt*", &iNode, "WStr", psInstanceId, "UInt", 0, "UInt") != 0) {
        iNode := 0
        if (DllCall("cfgmgr32\CM_Locate_DevNodeW", "UInt*", &iNode, "WStr", psInstanceId, "UInt", 1, "UInt") != 0)
            return 0                              ; 1 = CM_LOCATE_DEVNODE_PHANTOM
    }
    return iNode
}

; Returns the parent device node of a node (0 when there is none).
;   piNode - device node handle.
fiParentNode(piNode) {
    iParent := 0
    if (DllCall("cfgmgr32\CM_Get_Parent", "UInt*", &iParent, "UInt", piNode, "UInt", 0, "UInt") != 0)
        return 0
    return iParent
}

; Returns the instance ID of a device node ("" on failure).
;   piNode - device node handle.
fsNodeId(piNode) {
    oId := Buffer(1024, 0)
    if (DllCall("cfgmgr32\CM_Get_Device_IDW", "UInt", piNode, "Ptr", oId, "UInt", 510, "UInt", 0, "UInt") != 0)
        return ""
    return StrGet(oId, "UTF-16")
}

; Returns the instance ID of the Bluetooth device with the given address (BTHENUM\DEV_… or
; BTHLE\DEV_…), searching the devices of both Bluetooth enumerators; "" when not found.
;   psAddress - Bluetooth address, 12 hex digits, upper case.
fsFindBluetoothId(psAddress) {
    for sEnumerator in ["BTHENUM", "BTHLE"] {
        iLength := 0
        if (DllCall("cfgmgr32\CM_Get_Device_ID_List_SizeW", "UInt*", &iLength, "WStr", sEnumerator
            , "UInt", 1, "UInt") != 0 || iLength < 2)   ; 1 = CM_GETIDLIST_FILTER_ENUMERATOR
            continue
        oList := Buffer((iLength + 2) * 2, 0)
        if (DllCall("cfgmgr32\CM_Get_Device_ID_ListW", "WStr", sEnumerator, "Ptr", oList, "UInt", iLength
            , "UInt", 1, "UInt") != 0)
            continue
        sWanted := sEnumerator "\DEV_" psAddress
        for sId in faSplitStringList(oList, iLength) {
            if (StrUpper(SubStr(sId, 1, StrLen(sWanted))) = sWanted)
                return sId
        }
    }
    return ""
}

; Builds a DEVPROPKEY (property set GUID + property number) for fxNodeProperty.
;   psGuid - property set, "{…}"; piNumber - property number.
foPropertyKey(psGuid, piNumber) {
    oKey := Buffer(20, 0)
    DllCall("ole32\CLSIDFromString", "WStr", psGuid, "Ptr", oKey)
    NumPut("UInt", piNumber, oKey, 16)
    return oKey
}

; Reads a property of a device node. Returns the text of a string property, 1 or 0 for a boolean one,
; and "" when the property does not exist, cannot be read or has another type.
;   piNode - device node handle; poKey - DEVPROPKEY from foPropertyKey.
fxNodeProperty(piNode, poKey) {
    oValue := Buffer(1024, 0)
    iType := 0, iSize := oValue.Size
    if (DllCall("cfgmgr32\CM_Get_DevNode_PropertyW", "UInt", piNode, "Ptr", poKey, "UInt*", &iType
        , "Ptr", oValue, "UInt*", &iSize, "UInt", 0, "UInt") != 0)
        return ""
    if (iType = 0x12)                             ; DEVPROP_TYPE_STRING
        return StrGet(oValue, "UTF-16")
    if (iType = 0x11 && iSize >= 1)               ; DEVPROP_TYPE_BOOLEAN
        return NumGet(oValue, 0, "UChar") != 0 ? 1 : 0
    return ""
}

; Updates lConnected / lStateKnown of a Bluetooth device record from its Bluetooth device: the
; property of its device node or, when that gives nothing, WMI (asked at most every iWmiPollMs; in
; between, its last answer stands). A device that produced input in the last 3 seconds is connected
; whatever the property says.
;   poRecord - device record.
fReadConnection(poRecord) {
    if (poRecord.sConnectionId = "")
        return
    xConnected := poRecord.iConnectionNode ? fxNodeProperty(poRecord.iConnectionNode, oKeyConnected) : ""
    poRecord.sStateSource := "devnode"
    if (xConnected = "") {
        if (!poRecord.iLastWmiTick || A_TickCount - poRecord.iLastWmiTick >= iWmiPollMs) {
            poRecord.iLastWmiTick := A_TickCount
            poRecord.xWmiState := fxWmiProperty(poRecord.sConnectionId, sWmiKeyConnected)
        }
        xConnected := poRecord.xWmiState
        poRecord.sStateSource := "wmi"
    }
    if (xConnected = "") {
        poRecord.sStateSource := "none"
        poRecord.lStateKnown := false
        poRecord.lConnected := true               ; unknown: only its removal counts
        return
    }
    poRecord.lStateKnown := true
    poRecord.lConnected := xConnected || (poRecord.iLastInputTick && A_TickCount - poRecord.iLastInputTick < 3000)
}

; Returns true when at least one monitored mouse is present and connected.
flMonitoredAvailable() {
    for hDevice, oRecord in oState.mDevices {
        if (oRecord && oRecord.lConnected && oState.mMonitored.Has(oRecord.sKey))
            return true
    }
    return false
}

; ----------------------------------------------------------------------------- functions: state
; Timer: brings the device list up to date (every poll while the "Choose mice" window is open or a
; device change was announced, otherwise every fourth poll), reads the Bluetooth connection state of
; the monitored mice (all devices while that window is open), then updates the indicator state, the tray tooltip and that window.
fOnPoll() {
    lChooserOpen := oChooser.oGui != 0
    oState.iPollCount += 1
    if (oState.lRescan || lChooserOpen || Mod(oState.iPollCount, 4) = 0) {
        oState.lRescan := false
        fEnumerateDevices()
    }
    fReadConnections(lChooserOpen)
    if (oState.sPhase != "idle")
        oState.fScale := ffScaleAtPointer()
    fEvaluate()
    fUpdateTip()
    if lChooserOpen
        fRefreshChooser()
}

; Reads the Bluetooth connection state of the monitored mice, or of every device.
;   plAll - true to read every device.
fReadConnections(plAll) {
    for sPathKey, oRecord in oState.mDevices {
        if (oRecord && oRecord.sConnectionId != "" && (plAll || oState.mMonitored.Has(oRecord.sKey)))
            fReadConnection(oRecord)
    }
}

; Decides whether the indicator must appear, leave by the reconnection effect or fade out (see the
; header for the rules). Cheap: called by the poll timer and by every animation frame.
fEvaluate() {
    iNow := A_TickCount
    if oState.lPreview {
        if (oState.sPhase = "waiting" && iNow - oState.iPhaseTick >= iPreviewMs)
            fStartPhase("rise")
        return
    }
    if (oState.lPaused || oState.mMonitored.Count = 0) {
        if (oState.sPhase = "waiting")
            fStartPhase("fade")
        return
    }
    lAvailable := flMonitoredAvailable()
    oState.lAvailable := lAvailable
    if (oState.sPhase = "idle") {
        if lAvailable {
            oState.lArmed := true
            oState.iLostTick := 0
            return
        }
        if !oState.lArmed
            return
        if (Max(oState.iLastOtherInputTick, oState.iLastUnknownLostInputTick) > oState.iLastMonitoredInputTick) {
            ; another pointing device is in use
            oState.lArmed := false
            return
        }
        if !oState.iLostTick
            oState.iLostTick := iNow
        if (iNow - oState.iLostTick >= iShowDelayMs)
            fStartPhase("waiting")
    } else if (oState.sPhase = "waiting") {
        if lAvailable {
            oState.lArmed := true
            fStartPhase("rise")
        } else if (oState.iLastOtherInputTick > oState.iPhaseTick
            || (iGiveUpMinutes > 0 && iNow - oState.iPhaseTick >= iGiveUpMinutes * 60000)) {
            oState.lArmed := false
            fStartPhase("fade")
        } else if (oState.iLastUnknownLostInputTick > oState.iPhaseTick) {
            ; input from an unnamed device: the monitored mouse waking up, or another device. The
            ; connection is read at once and again by the polls; without a reconnection within the
            ; grace time it was another device
            if !oState.iUnknownSinceTick {
                oState.iUnknownSinceTick := iNow
                fReadConnections(false)
                if flMonitoredAvailable() {
                    oState.lArmed := true
                    fStartPhase("rise")
                }
            } else if (iNow - oState.iUnknownSinceTick >= iUnknownGraceMs) {
                oState.lArmed := false
                fStartPhase("fade")
            }
        }
    }
}

; Starts a phase of the indicator: "waiting" shows it, "rise" and "fade" animate it away.
;   psPhase - "waiting", "rise" or "fade".
fStartPhase(psPhase) {
    iNow := A_TickCount
    if (psPhase = "waiting") {
        oState.iAnimationTick := iNow
        oState.iUnknownSinceTick := 0
        oState.fOpacity := 0.0
        oState.fScale := ffScaleAtPointer()
        oState.sPhase := psPhase
        oState.iPhaseTick := iNow
        fOnFrame()                                ; draws the first frame before the window is shown
        DllCall("ShowWindow", "Ptr", oOverlay.Hwnd, "Int", 4)   ; SW_SHOWNOACTIVATE (Gui.Show would move it)
        fKeepOnTop(true)
        SetTimer(fOnFrame, iFrameMs)
        return
    }
    if (oState.sPhase != "waiting")               ; nothing on screen to animate away
        return
    oState.fFrozenAngle := ffOrbitAngle(iNow)
    oState.sPhase := psPhase
    oState.iPhaseTick := iNow
}

; Removes the indicator at once and goes back to the idle phase.
fHideIndicator() {
    SetTimer(fOnFrame, 0)
    try oOverlay.Hide()
    oState.sPhase := "idle"
    fSyncCursor()
    oState.iLostTick := 0
    oState.lPreview := false
}

; Tray menu: fades the indicator out; it stays off until a monitored mouse has been available again.
fDismiss() {
    oState.lArmed := false
    oState.iLostTick := 0
    if (oState.sPhase = "waiting") {
        oState.lPreview := false
        fStartPhase("fade")
    }
}

; Tray menu: shows the indicator for iPreviewMs and then the reconnection effect.
fStartPreview() {
    if (oState.sPhase != "idle")
        fHideIndicator()
    oState.lPreview := true
    fStartPhase("waiting")
}

; ----------------------------------------------------------------------------- functions: animation
; Returns the angle of the orbiting dot at a moment, in radians (0 = right, growing clockwise; the
; orbit starts at the top).
;   piTick - A_TickCount of the moment.
ffOrbitAngle(piTick) {
    fTurns := (piTick - oState.iAnimationTick) / (fOrbitSeconds * 1000)
    return (fTurns - Floor(fTurns)) * 2 * fPi - fPi / 2
}

; Timer while the indicator is on screen: computes the opacities of the current phase and draws.
fOnFrame() {
    fEvaluate()
    fSyncCursor()
    iNow := A_TickCount
    iElapsed := iNow - oState.iPhaseTick
    fLift := 0.0
    if (oState.sPhase = "waiting") {
        oState.fOpacity := Min(1.0, iElapsed / Max(1, iFadeInMs))
        fRingOpacity := oState.fOpacity, fHeadOpacity := oState.fOpacity
        fAngle := ffOrbitAngle(iNow)
    } else if (oState.sPhase = "fade") {
        fProgress := iElapsed / Max(1, iFadeOutMs)
        if (fProgress >= 1)
            return fHideIndicator()
        fRingOpacity := oState.fOpacity * (1 - fProgress), fHeadOpacity := fRingOpacity
        fAngle := oState.fFrozenAngle
    } else if (oState.sPhase = "rise") {
        fProgress := iElapsed / Max(1, iRiseMs)
        if (fProgress >= 1)
            return fHideIndicator()
        fRingOpacity := oState.fOpacity * Max(0.0, 1 - fProgress * 2.5)   ; the ring leaves first
        fHeadOpacity := oState.fOpacity * (1 - fProgress ** 2)
        fLift := iRisePixels * (1 - (1 - fProgress) ** 3)                 ; fast at first, slowing down
        fAngle := oState.fFrozenAngle
    } else {
        return fHideIndicator()
    }
    fDrawFrame(fRingOpacity, fHeadOpacity, fLift, fAngle, iNow)
}

; Draws one frame of the indicator around the pointer and puts it on screen.
;   pfRingOpacity - opacity of the dotted ring, 0 to 1; pfHeadOpacity - opacity of the orbiting dot;
;   pfLift - how far the orbiting dot is above its orbit (pixels at 100%); pfAngle - its angle on the
;   orbit, radians; piTick - A_TickCount of the frame (for the pulse).
fDrawFrame(pfRingOpacity, pfHeadOpacity, pfLift, pfAngle, piTick) {
    static oPoint := Buffer(8, 0), oTarget := Buffer(8, 0), oSize := Buffer(8, 0), oSource := Buffer(8, 0)
        , oBlend := Buffer(4, 0)
    fScale := oState.fScale
    iSize := Ceil(Max(Max(iRingRadius + fHeadRadius, iBadgeSize / 2, iWheelRadius) + Max(iRisePixels, 0) + 6
        , iSonarRadius + Max(Abs(iBadgeOffsetX), Abs(iBadgeOffsetY), Abs(iCenterOffsetX), Abs(iCenterOffsetY)) + 4) * 2 * fScale)
    if !flEnsureSurface(iSize)
        return
    DllCall("gdiplus\GdipGraphicsClear", "Ptr", oSurface.hGraphics, "UInt", 0)

    fCenter := iSize / 2
    iConstantAlpha := 255
    lRing := SubStr(oState.sStyle, 1, 4) = "ring"
    lWaiting := oState.sPhase = "waiting"
    fPointerOpacity := 1.0                        ; of the pointer image the script draws itself
    if lRing {
        fRadius := iRingRadius * fScale
        fPulse := 1 - fRingPulseDepth * (0.5 - 0.5 * Sin(2 * fPi * (piTick - oState.iAnimationTick) / (fPulseSeconds * 1000)))
        fTrailLength := fPi * 1.25                ; the ring dots just behind the orbiting dot are brighter
        if (pfRingOpacity > 0.004) {
            loop iRingDots {
                fDotAngle := (A_Index - 1) * 2 * fPi / iRingDots - fPi / 2
                fBehind := Mod(pfAngle - fDotAngle, 2 * fPi)
                if (fBehind < 0)
                    fBehind += 2 * fPi
                fTrail := Max(0.0, 1 - fBehind / fTrailLength)
                fAlpha := pfRingOpacity * fPulse * (fRingMinOpacity + (1 - fRingMinOpacity) * fTrail)
                fFillDot(fCenter + fRadius * Cos(fDotAngle), fCenter + fRadius * Sin(fDotAngle), fDotRadius * fScale
                    , fAlpha, fScale, Mod(A_Index, 2) ? iColorLight : iColorSecond)
            }
        }
        if (pfHeadOpacity > 0.004)
            fFillDot(fCenter + fRadius * Cos(pfAngle), fCenter + fRadius * Sin(pfAngle) - pfLift * fScale
                , fHeadRadius * fScale, pfHeadOpacity, fScale, iColorLight)
        if (oState.sPointerMode = "faded")
            fPointerOpacity := 1 - fPointerFadeDepth * (0.5 - 0.5 * Cos(2 * fPi * (piTick - oState.iAnimationTick) / (fPulseSeconds * 1000)))
    } else {
        ; drawn fully opaque; the opacity of the phase and a slight pulse go in the window's constant alpha
        fPulse := 1 - fBadgePulseDepth * (0.5 - 0.5 * Cos(2 * fPi * (piTick - oState.iAnimationTick) / (fPulseSeconds * 1000)))
        iConstantAlpha := Round(255 * Max(0.0, Min(1.0, pfHeadOpacity * fPulse)))
        iElapsed := piTick - oState.iAnimationTick
        if (oState.sStyle = "rainbow")
            fDrawWheel(fCenter, fCenter - pfLift * fScale, iWheelRadius * fScale, iElapsed, fScale)
        else
            fDrawBadge(fCenter, fCenter - pfLift * fScale, iBadgeSize * fScale, iElapsed)
    }

    ; the ring goes around the pointer; the other styles beside it, or on its place when it is hidden
    lInPlace := !lRing && oState.sPointerMode = "hidden"
    iOffsetX := lRing ? iCenterOffsetX : lInPlace ? 0 : iBadgeOffsetX
    iOffsetY := lRing ? iCenterOffsetY : lInPlace ? 0 : iBadgeOffsetY
    ; the pointer image the script draws while the real pointer is hidden (only while waiting: the real
    ; one is back for the leaving effects). In the styles other than the rings its opacity comes from
    ; the window's constant alpha, like the rest of the drawing.
    sImage := lWaiting ? fsPointerImage() : ""
    if (sImage = "question")
        fDrawQuestion(fCenter, fCenter, fPointerOpacity, fScale)
    else if (sImage != "")
        fDrawPointer(sImage, fCenter - iOffsetX * fScale, fCenter - iOffsetY * fScale, fPointerOpacity, fScale)
    ; reconnection: a thin circle expanding from the pointer
    if (oState.sPhase = "rise" && iSonarRadius > 0)
        fDrawSonar(fCenter - iOffsetX * fScale, fCenter - iOffsetY * fScale
            , Min(1.0, (piTick - oState.iPhaseTick) / Max(1, iRiseMs)), fScale)

    if !DllCall("GetCursorPos", "Ptr", oPoint)
        return
    NumPut("Int", Round(NumGet(oPoint, 0, "Int") + iOffsetX * fScale - fCenter)
        , "Int", Round(NumGet(oPoint, 4, "Int") + iOffsetY * fScale - fCenter), oTarget)
    NumPut("Int", iSize, "Int", iSize, oSize)
    NumPut("UChar", 0, "UChar", 0, "UChar", iConstantAlpha, "UChar", 1, oBlend)   ; AC_SRC_OVER, alpha, AC_SRC_ALPHA
    DllCall("UpdateLayeredWindow", "Ptr", oOverlay.Hwnd, "Ptr", 0, "Ptr", oTarget, "Ptr", oSize
        , "Ptr", oSurface.hDc, "Ptr", oSource, "UInt", 0, "Ptr", oBlend, "UInt", 2)   ; ULW_ALPHA
    fKeepOnTop(false)
}

; Unhandled error: brings the pointer back before the error is shown and keeps it visible for the
; rest of this run, so an error can never leave the screen without a pointer. The error is then
; reported as usual.
fOnError(poError, psMode) {
    oState.lNeverHide := true
    if oState.lCursorHidden
        fShowSystemCursors()
    return 0
}

; Puts the indicator window above every other window again, without activating it: a full-screen
; window that comes to the front (a Remote Desktop session, a video) can end up above it. Done at
; most every 500 ms unless forced.
;   plNow - true to do it at once.
fKeepOnTop(plNow) {
    static iLastTick := 0
    if (!plNow && A_TickCount - iLastTick < 500)
        return
    iLastTick := A_TickCount
    ; HWND_TOPMOST; SWP_NOSIZE | SWP_NOMOVE | SWP_NOACTIVATE
    DllCall("SetWindowPos", "Ptr", oOverlay.Hwnd, "Ptr", -1, "Int", 0, "Int", 0, "Int", 0, "Int", 0, "UInt", 0x13)
}

; Draws the circle of the reconnection effect: thin, in the dot colour, growing from the pointer and
; fading as it grows.
;   pfX, pfY - centre (the pointer hot spot), surface pixels; pfProgress - 0 (start) to 1 (end);
;   pfScale - monitor scaling.
fDrawSonar(pfX, pfY, pfProgress, pfScale) {
    iAlpha := Round(iSonarAlpha * (1 - pfProgress))
    if (iAlpha < 1)
        return
    fEased := 1 - (1 - pfProgress) ** 2           ; fast at first, slowing down
    fRadius := (iSonarStartRadius + (iSonarRadius - iSonarStartRadius) * fEased) * pfScale
    hPen := 0
    DllCall("gdiplus\GdipCreatePen1", "UInt", (iAlpha << 24) | iColorLight, "Float", fSonarWidth * pfScale
        , "Int", 2, "Ptr*", &hPen)                ; unit: pixel
    if !hPen
        return
    DllCall("gdiplus\GdipDrawEllipse", "Ptr", oSurface.hGraphics, "Ptr", hPen, "Float", pfX - fRadius
        , "Float", pfY - fRadius, "Float", fRadius * 2, "Float", fRadius * 2)
    DllCall("gdiplus\GdipDeletePen", "Ptr", hPen)
}

; Returns which pointer image the script must draw itself while the indicator waits: "" (none: the
; real pointer stays, or the pointer is hidden), "arrow" (the normal pointer, to fade it), "help"
; (the Windows help pointer) or "question" (a question mark in the centre of the ring).
fsPointerImage() {
    if (oState.sPointerMode = "hidden")
        return ""
    if (oState.sStyle = "ringHelp")
        return "help"
    if (oState.sStyle = "ringQuestion")
        return "question"
    return oState.sPointerMode = "faded" ? "arrow" : ""
}

; Hides the real pointer while the indicator waits and the pointer must be hidden, faded or swapped
; for another image (the script then draws its own, see fsPointerImage), and shows it again
; otherwise; does nothing when it is already as it must be.
fSyncCursor() {
    lWanted := !oState.lNeverHide && oState.sPhase = "waiting" && (oState.sPointerMode != "visible" || oState.sStyle = "ringHelp"
        || oState.sStyle = "ringQuestion")
    if (lWanted = oState.lCursorHidden)
        return
    if lWanted {
        ; whatever is drawn from a cursor is loaded before the system cursors are emptied
        if (SubStr(oState.sStyle, 1, 4) != "ring")
            fLoadBadge()
        sImage := fsPointerImage()
        if (sImage = "arrow" || sImage = "help")
            fLoadPointer(sImage)
        fHideSystemCursors()
    } else
        fShowSystemCursors()
}

; Loads a cursor of the cursor scheme in use as a cursor of its own (not the shared system one, which
; is emptied while the pointer is hidden): first the file the scheme names, then the standard Windows
; file, then a copy of the system cursor. Returns its handle (to be destroyed), 0 on failure.
;   psSchemeValue - value name under HKCU\Control Panel\Cursors ("Arrow", "Help", "Wait");
;   psStandardFile - file name in %SystemRoot%\Cursors; piSystemId - system cursor ID (IDC_…).
fhLoadSchemeCursor(psSchemeValue, psStandardFile, piSystemId) {
    sSchemeFile := ""
    try sSchemeFile := RegRead("HKCU\Control Panel\Cursors", psSchemeValue)
    for sFile in [sSchemeFile, "%SystemRoot%\Cursors\" psStandardFile] {
        if (sFile = "")
            continue
        oExpanded := Buffer(4096, 0)
        DllCall("ExpandEnvironmentStringsW", "WStr", sFile, "Ptr", oExpanded, "UInt", 2047)
        hCursor := DllCall("LoadCursorFromFileW", "WStr", StrGet(oExpanded, "UTF-16"), "Ptr")
        if hCursor
            return hCursor
    }
    return DllCall("CopyImage", "Ptr", DllCall("LoadCursorW", "Ptr", 0, "Ptr", piSystemId, "Ptr")
        , "UInt", 2, "Int", 0, "Int", 0, "UInt", 0, "Ptr")   ; IMAGE_CURSOR
}

; Loads the pointer image the script draws itself, when it is not loaded yet, with its size and hot
; spot.
;   psImage - "arrow" or "help".
fLoadPointer(psImage) {
    if (oPointer.sSource = psImage)
        return
    fFreePointer()
    oPointer.sSource := psImage
    oPointer.hCursor := psImage = "help" ? fhLoadSchemeCursor("Help", "aero_helpsel.cur", 32651)
        : fhLoadSchemeCursor("Arrow", "aero_arrow.cur", 32512)
    if !oPointer.hCursor
        return
    ; ICONINFO: fIcon, xHotspot, yHotspot, hbmMask, hbmColor; the bitmaps are copies to be deleted
    oInfo := Buffer(8 + 4 + (A_PtrSize = 8 ? 4 : 0) + 2 * A_PtrSize, 0)
    if DllCall("GetIconInfo", "Ptr", oPointer.hCursor, "Ptr", oInfo) {
        oPointer.iHotX := NumGet(oInfo, 4, "UInt"), oPointer.iHotY := NumGet(oInfo, 8, "UInt")
        hMask := NumGet(oInfo, A_PtrSize = 8 ? 16 : 12, "Ptr"), hColor := NumGet(oInfo, A_PtrSize = 8 ? 24 : 16, "Ptr")
        oBitmap := Buffer(32, 0)                  ; BITMAP: bmType, bmWidth, …
        if (DllCall("GetObjectW", "Ptr", hColor ? hColor : hMask, "Int", oBitmap.Size, "Ptr", oBitmap) && NumGet(oBitmap, 4, "Int") > 0)
            oPointer.iNativeSize := NumGet(oBitmap, 4, "Int")
        if hMask
            DllCall("DeleteObject", "Ptr", hMask)
        if hColor
            DllCall("DeleteObject", "Ptr", hColor)
    }
}

; Releases the pointer image loaded by fLoadPointer and its drawn copy.
fFreePointer() {
    if oPointer.hDc {
        if oPointer.hOldBitmap
            DllCall("SelectObject", "Ptr", oPointer.hDc, "Ptr", oPointer.hOldBitmap, "Ptr")
        if oPointer.hBitmap
            DllCall("DeleteObject", "Ptr", oPointer.hBitmap)
        DllCall("DeleteDC", "Ptr", oPointer.hDc)
    }
    if oPointer.hCursor
        DllCall("DestroyCursor", "Ptr", oPointer.hCursor)
    oPointer.sSource := "", oPointer.hCursor := 0, oPointer.iNativeSize := 32, oPointer.iHotX := 0, oPointer.iHotY := 0
    oPointer.hDc := 0, oPointer.hBitmap := 0, oPointer.hOldBitmap := 0, oPointer.iSize := 0
}

; Draws the pointer image of the script (normal or help pointer) with its hot spot on a point of the
; surface, with the given opacity. The cursor is drawn once into a bitmap of its own and blended from
; there, because a cursor cannot be drawn half transparent directly.
;   psImage - "arrow" or "help"; pfHotX, pfHotY - where the hot spot goes, surface pixels;
;   pfOpacity - 0 to 1; pfScale - monitor scaling.
fDrawPointer(psImage, pfHotX, pfHotY, pfOpacity, pfScale) {
    static iWindowsSize := 0
    fLoadPointer(psImage)
    if !oPointer.hCursor
        return
    if !iWindowsSize {
        iWindowsSize := 32                        ; the pointer size chosen in the Windows settings
        try iWindowsSize := Integer(RegRead("HKCU\Control Panel\Cursors", "CursorBaseSize"))
        if (iWindowsSize < 16 || iWindowsSize > 256)
            iWindowsSize := 32
    }
    iSize := Round((iPointerSize > 0 ? iPointerSize : iWindowsSize) * pfScale)
    if (oPointer.iSize != iSize || !oPointer.hDc) {
        ; (re)draw the cursor into its own 32-bit bitmap with this size
        if oPointer.hDc {
            DllCall("SelectObject", "Ptr", oPointer.hDc, "Ptr", oPointer.hOldBitmap, "Ptr")
            DllCall("DeleteObject", "Ptr", oPointer.hBitmap)
            DllCall("DeleteDC", "Ptr", oPointer.hDc)
            oPointer.hDc := 0, oPointer.hBitmap := 0, oPointer.hOldBitmap := 0, oPointer.iSize := 0
        }
        hDc := DllCall("CreateCompatibleDC", "Ptr", oSurface.hDc, "Ptr")
        if !hDc
            return
        oHeader := Buffer(40, 0)                  ; BITMAPINFOHEADER
        NumPut("UInt", 40, "Int", iSize, "Int", -iSize, "UShort", 1, "UShort", 32, oHeader)
        hBits := 0
        hBitmap := DllCall("CreateDIBSection", "Ptr", hDc, "Ptr", oHeader, "UInt", 0, "Ptr*", &hBits, "Ptr", 0
            , "UInt", 0, "Ptr")
        if !hBitmap {
            DllCall("DeleteDC", "Ptr", hDc)
            return
        }
        oPointer.hOldBitmap := DllCall("SelectObject", "Ptr", hDc, "Ptr", hBitmap, "Ptr")
        oPointer.hDc := hDc, oPointer.hBitmap := hBitmap, oPointer.iSize := iSize
        DllCall("DrawIconEx", "Ptr", hDc, "Int", 0, "Int", 0, "Ptr", oPointer.hCursor, "Int", iSize, "Int", iSize
            , "UInt", 0, "Ptr", 0, "UInt", 3)     ; DI_NORMAL
    }
    iAlpha := Round(255 * Max(0.0, Min(1.0, pfOpacity)))
    if (iAlpha < 1)
        return
    fRatio := iSize / oPointer.iNativeSize
    DllCall("gdiplus\GdipFlush", "Ptr", oSurface.hGraphics, "Int", 1)   ; the blend is done with GDI
    ; BLENDFUNCTION: AC_SRC_OVER, 0, constant alpha, AC_SRC_ALPHA
    DllCall("gdi32\GdiAlphaBlend", "Ptr", oSurface.hDc, "Int", Round(pfHotX - oPointer.iHotX * fRatio)
        , "Int", Round(pfHotY - oPointer.iHotY * fRatio), "Int", iSize, "Int", iSize
        , "Ptr", oPointer.hDc, "Int", 0, "Int", 0, "Int", iSize, "Int", iSize, "UInt", (iAlpha << 16) | (1 << 24))
}

; Draws a question mark centred on a point of the surface: light blue with a dark edge, like the dots.
;   pfX, pfY - centre, surface pixels; pfOpacity - 0 to 1; pfScale - monitor scaling.
fDrawQuestion(pfX, pfY, pfOpacity, pfScale) {
    static hFamily := 0, hFormat := 0
    iAlpha := Round(Max(0.0, Min(1.0, pfOpacity)) * 255)
    if (iAlpha < 1)
        return
    if !hFamily {
        DllCall("gdiplus\GdipCreateFontFamilyFromName", "WStr", sQuestionFont, "Ptr", 0, "Ptr*", &hFamily)
        if !hFamily
            DllCall("gdiplus\GdipGetGenericFontFamilySansSerif", "Ptr*", &hFamily)
        DllCall("gdiplus\GdipCreateStringFormat", "Int", 0, "Int", 0, "Ptr*", &hFormat)
        if hFormat {
            DllCall("gdiplus\GdipSetStringFormatAlign", "Ptr", hFormat, "Int", 1)       ; centred
            DllCall("gdiplus\GdipSetStringFormatLineAlign", "Ptr", hFormat, "Int", 1)
        }
    }
    if (!hFamily || !hFormat)
        return
    hPath := 0, hPen := 0
    DllCall("gdiplus\GdipCreatePath", "Int", 0, "Ptr*", &hPath)
    if !hPath
        return
    fBox := iQuestionSize * 3 * pfScale           ; layout box around the centre, larger than the glyph
    oBox := Buffer(16, 0)                         ; RectF
    NumPut("Float", pfX - fBox / 2, "Float", pfY - fBox / 2, "Float", fBox, "Float", fBox, oBox)
    DllCall("gdiplus\GdipAddPathString", "Ptr", hPath, "WStr", "?", "Int", -1, "Ptr", hFamily, "Int", 1   ; bold
        , "Float", iQuestionSize * pfScale, "Ptr", oBox, "Ptr", hFormat)
    DllCall("gdiplus\GdipCreatePen1", "UInt", (Round(iAlpha * 0.75) << 24) | iColorDark, "Float", 2.4 * pfScale
        , "Int", 2, "Ptr*", &hPen)                ; unit: pixel
    if hPen {
        DllCall("gdiplus\GdipSetPenLineJoin", "Ptr", hPen, "Int", 2)   ; round
        DllCall("gdiplus\GdipDrawPath", "Ptr", oSurface.hGraphics, "Ptr", hPen, "Ptr", hPath)
        DllCall("gdiplus\GdipDeletePen", "Ptr", hPen)
    }
    DllCall("gdiplus\GdipSetSolidFillColor", "Ptr", oSurface.hBrush, "UInt", (iAlpha << 24) | iColorLight)
    DllCall("gdiplus\GdipFillPath", "Ptr", oSurface.hGraphics, "Ptr", oSurface.hBrush, "Ptr", hPath)
    DllCall("gdiplus\GdipDeletePath", "Ptr", hPath)
}

; Hides the pointer everywhere by replacing every Windows system cursor with an empty one.
fHideSystemCursors() {
    oAndMask := Buffer(128, 0xFF), oXorMask := Buffer(128, 0)   ; 32x32, 1 bit per pixel: all transparent
    ; arrow, I-beam, wait, cross, up arrow, the four sizes, size all, no, hand, app starting, help, pin, person
    for iCursorId in [32512, 32513, 32514, 32515, 32516, 32642, 32643, 32644, 32645, 32646, 32648, 32649
        , 32650, 32651, 32671, 32672] {
        hBlank := DllCall("CreateCursor", "Ptr", 0, "Int", 0, "Int", 0, "Int", 32, "Int", 32, "Ptr", oAndMask
            , "Ptr", oXorMask, "Ptr")
        if hBlank
            DllCall("SetSystemCursor", "Ptr", hBlank, "UInt", iCursorId)   ; Windows takes over the cursor
    }
    oState.lCursorHidden := true
}

; Brings the pointer back by reloading the system cursors of the scheme in use (SPI_SETCURSORS).
fShowSystemCursors() {
    DllCall("SystemParametersInfoW", "UInt", 0x57, "UInt", 0, "Ptr", 0, "UInt", 0)
    oState.lCursorHidden := false
}

; Draws the rainbow wheel: colour wedges going round the whole hue circle, spinning, over a dark edge.
;   pfX, pfY - centre, in surface pixels; pfRadius - radius, pixels; piElapsed - time since the indicator
;   appeared (ms); pfScale - monitor scaling (edge thickness).
fDrawWheel(pfX, pfY, pfRadius, piElapsed, pfScale) {
    hGraphics := oSurface.hGraphics, hBrush := oSurface.hBrush
    fEdgeRadius := pfRadius + 1.0 * pfScale
    DllCall("gdiplus\GdipSetSolidFillColor", "Ptr", hBrush, "UInt", 0x8C000000 | iColorDark)
    DllCall("gdiplus\GdipFillEllipse", "Ptr", hGraphics, "Ptr", hBrush, "Float", pfX - fEdgeRadius
        , "Float", pfY - fEdgeRadius, "Float", fEdgeRadius * 2, "Float", fEdgeRadius * 2)
    iWedges := 36
    fTurn := piElapsed / (fWheelSeconds * 1000)
    fRotation := (fTurn - Floor(fTurn)) * 360
    fSweep := 360 / iWedges
    loop iWedges {
        DllCall("gdiplus\GdipSetSolidFillColor", "Ptr", hBrush, "UInt", 0xFF000000 | fiHueColor((A_Index - 1) / iWedges))
        DllCall("gdiplus\GdipFillPie", "Ptr", hGraphics, "Ptr", hBrush, "Float", pfX - pfRadius, "Float", pfY - pfRadius
            , "Float", pfRadius * 2, "Float", pfRadius * 2, "Float", fRotation + (A_Index - 1) * fSweep
            , "Float", fSweep + 1.5)              ; a little overlap hides the seams
    }
    ; soft light spot in the middle
    fSpotRadius := pfRadius * 0.28
    DllCall("gdiplus\GdipSetSolidFillColor", "Ptr", hBrush, "UInt", 0x66FFFFFF)
    DllCall("gdiplus\GdipFillEllipse", "Ptr", hGraphics, "Ptr", hBrush, "Float", pfX - fSpotRadius
        , "Float", pfY - fSpotRadius, "Float", fSpotRadius * 2, "Float", fSpotRadius * 2)
}

; Returns the RRGGBB colour of a hue at full brightness and slightly reduced saturation.
;   pfHue - position on the hue circle, 0 to 1 (0 red, 1/3 green, 2/3 blue).
fiHueColor(pfHue) {
    fSector := (pfHue - Floor(pfHue)) * 6
    fRise := fSector - Floor(fSector), fLow := 0.12
    fUp := fLow + (1 - fLow) * fRise, fDown := fLow + (1 - fLow) * (1 - fRise)
    switch Floor(fSector) {
        case 0: fRed := 1, fGreen := fUp, fBlue := fLow
        case 1: fRed := fDown, fGreen := 1, fBlue := fLow
        case 2: fRed := fLow, fGreen := 1, fBlue := fUp
        case 3: fRed := fLow, fGreen := fDown, fBlue := 1
        case 4: fRed := fUp, fGreen := fLow, fBlue := 1
        default: fRed := 1, fGreen := fLow, fBlue := fDown
    }
    return (Round(fRed * 255) << 16) | (Round(fGreen * 255) << 8) | Round(fBlue * 255)
}

; Draws the cursor or image of the "busy", "busyStatic" and "file" styles, centred, at its current
; animation frame. Draws nothing when it cannot be loaded.
;   pfX, pfY - centre, in surface pixels; pfBox - side of the box it must fit in, pixels;
;   piElapsed - time since the indicator appeared (ms).
fDrawBadge(pfX, pfY, pfBox, piElapsed) {
    fLoadBadge()
    lAnimated := oState.sStyle != "busyStatic" && oBadge.iFrameCount > 1 && oBadge.iStepMs > 0
    iFrame := lAnimated ? Mod(piElapsed // oBadge.iStepMs, oBadge.iFrameCount) : 0
    if oBadge.hCursor {
        DllCall("gdiplus\GdipFlush", "Ptr", oSurface.hGraphics, "Int", 1)   ; the cursor is drawn with GDI
        iBox := Round(pfBox)
        if (!DllCall("DrawIconEx", "Ptr", oSurface.hDc, "Int", Round(pfX - iBox / 2), "Int", Round(pfY - iBox / 2)
            , "Ptr", oBadge.hCursor, "Int", iBox, "Int", iBox, "UInt", iFrame, "Ptr", 0, "UInt", 3) && iFrame > 0) {
            oBadge.iFrameCount := iFrame          ; fewer frames than expected: start over from here on
            DllCall("DrawIconEx", "Ptr", oSurface.hDc, "Int", Round(pfX - iBox / 2), "Int", Round(pfY - iBox / 2)
                , "Ptr", oBadge.hCursor, "Int", iBox, "Int", iBox, "UInt", 0, "Ptr", 0, "UInt", 3)
        }
    } else if oBadge.hImage {
        static oTimeDimension := 0
        if !oTimeDimension {
            oTimeDimension := Buffer(16, 0)       ; FrameDimensionTime
            DllCall("ole32\CLSIDFromString", "WStr", "{6AEDBD6D-3FB5-418A-83A6-7F45229DC872}", "Ptr", oTimeDimension)
        }
        if (oBadge.iFrameCount > 1)
            DllCall("gdiplus\GdipImageSelectActiveFrame", "Ptr", oBadge.hImage, "Ptr", oTimeDimension, "UInt", iFrame)
        iWidth := 0, iHeight := 0
        DllCall("gdiplus\GdipGetImageWidth", "Ptr", oBadge.hImage, "UInt*", &iWidth)
        DllCall("gdiplus\GdipGetImageHeight", "Ptr", oBadge.hImage, "UInt*", &iHeight)
        if (iWidth < 1 || iHeight < 1)
            return
        fFit := pfBox / Max(iWidth, iHeight)      ; keeps the proportions
        DllCall("gdiplus\GdipDrawImageRect", "Ptr", oSurface.hGraphics, "Ptr", oBadge.hImage
            , "Float", pfX - iWidth * fFit / 2, "Float", pfY - iHeight * fFit / 2
            , "Float", iWidth * fFit, "Float", iHeight * fFit)
    }
}

; Loads what the current style draws beside the pointer, when it is not loaded yet: the Windows busy
; cursor, or the chosen file (.cur / .ani as a cursor, anything else as an image).
fLoadBadge() {
    sSource := oState.sStyle = "file" ? oState.sStyleFile : "busy"
    if (sSource = oBadge.sSource)
        return
    fFreeBadge()
    oBadge.sSource := sSource
    if (sSource = "")
        return
    if (sSource = "busy") {
        ; a cursor of its own, not the system one: hiding the pointer empties every system cursor
        oBadge.hCursor := fhLoadSchemeCursor("Wait", "aero_busy.ani", 32514)   ; IDC_WAIT
        oBadge.lOwnCursor := oBadge.hCursor != 0
    } else if RegExMatch(sSource, "i)\.(cur|ani)$") {
        oBadge.hCursor := DllCall("LoadCursorFromFileW", "WStr", sSource, "Ptr")
        oBadge.lOwnCursor := oBadge.hCursor != 0
    } else {
        hImage := 0
        DllCall("gdiplus\GdipLoadImageFromFile", "WStr", sSource, "Ptr*", &hImage)
        oBadge.hImage := hImage
        if hImage {
            oTimeDimension := Buffer(16, 0)       ; FrameDimensionTime
            DllCall("ole32\CLSIDFromString", "WStr", "{6AEDBD6D-3FB5-418A-83A6-7F45229DC872}", "Ptr", oTimeDimension)
            iFrames := 0
            try DllCall("gdiplus\GdipImageGetFrameCount", "Ptr", hImage, "Ptr", oTimeDimension, "UInt*", &iFrames)
            oBadge.iFrameCount := Max(1, iFrames)
            oBadge.iStepMs := iImageStepMs
        }
    }
    if oBadge.hCursor {
        ; number of frames and frame time (in 1/60 s) of an animated cursor
        iRate := 0, iSteps := 0
        try DllCall("GetCursorFrameInfo", "Ptr", oBadge.hCursor, "Ptr", 0, "Int", 0, "UInt*", &iRate, "UInt*", &iSteps, "Ptr")
        oBadge.iFrameCount := iSteps > 0 ? iSteps : 64   ; unknown: fDrawBadge finds the end by itself
        oBadge.iStepMs := iRate > 0 ? Round(iRate * 1000 / 60) : iCursorStepMs
    }
}

; Releases the cursor or image loaded by fLoadBadge.
fFreeBadge() {
    if (oBadge.hCursor && oBadge.lOwnCursor)
        DllCall("DestroyCursor", "Ptr", oBadge.hCursor)
    if oBadge.hImage
        DllCall("gdiplus\GdipDisposeImage", "Ptr", oBadge.hImage)
    oBadge.sSource := "", oBadge.hCursor := 0, oBadge.hImage := 0, oBadge.iFrameCount := 1, oBadge.iStepMs := 0
    oBadge.lOwnCursor := false
}

; Fills one dot: a slightly larger dark disc under a light one, so it shows on any background.
;   pfX, pfY - centre, in surface pixels; pfRadius - radius of the light disc, pixels; pfOpacity - 0 to 1;
;   pfScale - monitor scaling (edge thickness); piColor - colour of the light disc (RRGGBB).
fFillDot(pfX, pfY, pfRadius, pfOpacity, pfScale, piColor) {
    iAlpha := Round(Max(0.0, Min(1.0, pfOpacity)) * iMaxAlpha)
    if (iAlpha < 1)
        return
    fEdgeRadius := pfRadius + 0.9 * pfScale
    DllCall("gdiplus\GdipSetSolidFillColor", "Ptr", oSurface.hBrush, "UInt", (Round(iAlpha * 0.55) << 24) | iColorDark)
    DllCall("gdiplus\GdipFillEllipse", "Ptr", oSurface.hGraphics, "Ptr", oSurface.hBrush
        , "Float", pfX - fEdgeRadius, "Float", pfY - fEdgeRadius, "Float", fEdgeRadius * 2, "Float", fEdgeRadius * 2)
    DllCall("gdiplus\GdipSetSolidFillColor", "Ptr", oSurface.hBrush, "UInt", (iAlpha << 24) | piColor)
    DllCall("gdiplus\GdipFillEllipse", "Ptr", oSurface.hGraphics, "Ptr", oSurface.hBrush
        , "Float", pfX - pfRadius, "Float", pfY - pfRadius, "Float", pfRadius * 2, "Float", pfRadius * 2)
}

; Returns the scaling of the monitor under the pointer (1.0 = 100%).
ffScaleAtPointer() {
    static oPoint := Buffer(8, 0)
    iDpiX := 0, iDpiY := 0
    try {
        if DllCall("GetCursorPos", "Ptr", oPoint) {
            if (A_PtrSize = 8)
                hMonitor := DllCall("MonitorFromPoint", "Int64", NumGet(oPoint, 0, "Int64"), "UInt", 2, "Ptr")
            else
                hMonitor := DllCall("MonitorFromPoint", "Int", NumGet(oPoint, 0, "Int")
                    , "Int", NumGet(oPoint, 4, "Int"), "UInt", 2, "Ptr")
            if (hMonitor && DllCall("shcore\GetDpiForMonitor", "Ptr", hMonitor, "Int", 0, "UInt*", &iDpiX
                , "UInt*", &iDpiY, "Int") != 0)
                iDpiX := 0
        }
    }
    if (iDpiX < 48)
        iDpiX := A_ScreenDPI
    return iDpiX / 96
}

; Starts GDI+ and creates the brush used for every dot.
fStartGdiplus() {
    DllCall("LoadLibrary", "Str", "gdiplus", "Ptr")
    oInput := Buffer(A_PtrSize = 8 ? 24 : 16, 0)  ; GdiplusStartupInput
    NumPut("UInt", 1, oInput, 0)
    hToken := 0
    DllCall("gdiplus\GdiplusStartup", "Ptr*", &hToken, "Ptr", oInput, "Ptr", 0)
    oSurface.hGdiplusToken := hToken
    hBrush := 0
    DllCall("gdiplus\GdipCreateSolidFill", "UInt", 0xFFFFFFFF, "Ptr*", &hBrush)
    oSurface.hBrush := hBrush
}

; Makes sure the drawing surface exists with the given size (a square 32-bit bitmap with alpha in a
; memory DC, plus a GDI+ graphics over it). Returns true when it is ready.
;   piSize - side of the square, pixels.
flEnsureSurface(piSize) {
    if (oSurface.iSize = piSize && oSurface.hGraphics)
        return true
    fFreeSurface()
    hScreenDc := DllCall("GetDC", "Ptr", 0, "Ptr")
    hDc := DllCall("CreateCompatibleDC", "Ptr", hScreenDc, "Ptr")
    DllCall("ReleaseDC", "Ptr", 0, "Ptr", hScreenDc)
    if !hDc
        return false
    oHeader := Buffer(40, 0)                      ; BITMAPINFOHEADER
    NumPut("UInt", 40, "Int", piSize, "Int", -piSize, "UShort", 1, "UShort", 32, oHeader)   ; top-down
    hBits := 0
    hBitmap := DllCall("CreateDIBSection", "Ptr", hDc, "Ptr", oHeader, "UInt", 0, "Ptr*", &hBits, "Ptr", 0
        , "UInt", 0, "Ptr")
    if !hBitmap {
        DllCall("DeleteDC", "Ptr", hDc)
        return false
    }
    oSurface.hOldBitmap := DllCall("SelectObject", "Ptr", hDc, "Ptr", hBitmap, "Ptr")
    oSurface.hDc := hDc, oSurface.hBitmap := hBitmap
    hGraphics := 0
    DllCall("gdiplus\GdipCreateFromHDC", "Ptr", hDc, "Ptr*", &hGraphics)
    if !hGraphics {
        fFreeSurface()
        return false
    }
    DllCall("gdiplus\GdipSetSmoothingMode", "Ptr", hGraphics, "Int", 4)   ; anti-alias
    oSurface.hGraphics := hGraphics
    oSurface.iSize := piSize
    return true
}

; Releases the drawing surface.
fFreeSurface() {
    if oSurface.hGraphics
        DllCall("gdiplus\GdipDeleteGraphics", "Ptr", oSurface.hGraphics)
    if oSurface.hDc {
        if oSurface.hOldBitmap
            DllCall("SelectObject", "Ptr", oSurface.hDc, "Ptr", oSurface.hOldBitmap, "Ptr")
        if oSurface.hBitmap
            DllCall("DeleteObject", "Ptr", oSurface.hBitmap)
        DllCall("DeleteDC", "Ptr", oSurface.hDc)
    }
    oSurface.hGraphics := 0, oSurface.hDc := 0, oSurface.hBitmap := 0, oSurface.hOldBitmap := 0
    oSurface.iSize := 0
}

; ----------------------------------------------------------------------------- functions: "Choose mice" window
; Opens the window that lists the pointing devices and lets the user tick the monitored ones (or
; brings it to the front when it is already open).
fShowChooser() {
    if oChooser.oGui {
        oChooser.oGui.Show()
        return
    }
    oGui := Gui("+Resize +MinSize990x260", fsLoc("dlgTitle"))
    oGui.SetFont("s9", "Segoe UI")
    oGui.AddText("x10 y10 w970", fsLoc("dlgHelp"))
    oList := oGui.AddListView("x10 y+8 w970 r10 Checked -Multi", [fsLoc("colName"), fsLoc("colBus"), fsLoc("colIds")
        , fsLoc("colStatus"), fsLoc("colActivity"), fsLoc("colAddress")])
    oList.OnNotify(-12, fOnListCustomDraw)       ; NM_CUSTOMDRAW: colours of the offline rows
    btnOk := oGui.AddButton("x10 y+8 w90 Default", fsLoc("btnOk"))
    btnCancel := oGui.AddButton("x+8 yp w90", fsLoc("btnCancel"))
    lblStyle := oGui.AddText("x+24 yp+5", fsLoc("lblStyle"))
    aStyleNames := []
    iChosen := 1
    for iIndex, sStyle in aStyles {
        aStyleNames.Push(fsLoc("style" StrUpper(SubStr(sStyle, 1, 1)) SubStr(sStyle, 2)))
        if (sStyle = oState.sStyle)
            iChosen := iIndex
    }
    ddlStyle := oGui.AddDropDownList("x+6 yp-4 w290 Choose" iChosen, aStyleNames)
    btnFile := oGui.AddButton("x+6 yp-1 w80", fsLoc("btnFile"))
    btnPreview := oGui.AddButton("x+6 yp w100", fsLoc("btnPreview"))
    lblPointer := oGui.AddText("x+16 yp+5", fsLoc("lblPointer"))
    aModeNames := []
    iChosenMode := 1
    for iIndex, sMode in aPointerModes {
        aModeNames.Push(fsLoc("pointer" StrUpper(SubStr(sMode, 1, 1)) SubStr(sMode, 2)))
        if (sMode = oState.sPointerMode)
            iChosenMode := iIndex
    }
    ddlPointer := oGui.AddDropDownList("x+6 yp-4 w120 Choose" iChosenMode, aModeNames)
    ddlPointer.OnEvent("Change", (*) => fOnPointerChange())
    txtStatus := oGui.AddText("x10 y+12 w970")    ; says when unnamed input is arriving (fRefreshChooser)
    ddlStyle.OnEvent("Change", (*) => fOnStyleChange())
    btnFile.OnEvent("Click", (*) => fPickStyleFile())
    btnPreview.OnEvent("Click", (*) => fStartPreview())
    btnOk.OnEvent("Click", (*) => fCloseChooser(true))
    btnCancel.OnEvent("Click", (*) => fCloseChooser(false))
    oGui.OnEvent("Close", (*) => fCloseChooser(false))
    oGui.OnEvent("Escape", (*) => fCloseChooser(false))
    ; controls of the bottom row with their vertical shift relative to the buttons
    oGui.OnEvent("Size", fOnChooserSize.Bind(oList, [[btnOk, 0], [btnCancel, 0], [lblStyle, 5], [ddlStyle, 1]
        , [btnFile, 0], [btnPreview, 0], [lblPointer, 5], [ddlPointer, 1]], txtStatus))
    oChooser.oGui := oGui, oChooser.oList := oList, oChooser.aKeys := [], oChooser.sSignature := ""
    oChooser.aOffline := []
    oChooser.ddlStyle := ddlStyle, oChooser.ddlPointer := ddlPointer
    oChooser.mSeen := Map()
    oChooser.txtStatus := txtStatus, oChooser.sStatus := ""
    fOnPoll()                                     ; reads every connection state and fills the list
    oGui.Show()
    fScheduleRepaint(oGui.Hwnd)   ; first paint after the window shows
    SetTimer(fRefreshChooser, 150)                ; keeps the Activity column live
}

; Keeps the list, the bottom row and the status line in place when the "Choose mice" window is resized.
;   poList - the list; paBottomRow - array of [control, vertical shift relative to the buttons], the
;   first one being a button; ptxtStatus - the status line under that row; the rest comes from the
;   Size event.
fOnChooserSize(poList, paBottomRow, ptxtStatus, poGui, piMinMax, piWidth, piHeight) {
    if (piMinMax = -1)
        return
    poList.GetPos(&iListX, &iListY)
    paBottomRow[1][1].GetPos(, , , &iButtonHeight)
    ptxtStatus.GetPos(, , , &iStatusHeight)
    iRowY := piHeight - iButtonHeight - iStatusHeight - 15
    poList.Move(, , Max(100, piWidth - 2 * iListX), Max(60, iRowY - iListY - 9))
    for aControl in paBottomRow
        aControl[1].Move(, iRowY + aControl[2])
    ptxtStatus.Move(, piHeight - iStatusHeight - 6, Max(100, piWidth - 2 * iListX))
    fScheduleRepaint(poGui.Hwnd)   ; clear leftover fragments of moved controls
}

; ----------------------------------------------------------------------------- repaint after resize
; Repaints a whole window (frame and every child control) a moment after its last size change, so moved
; buttons and labels leave no stale fragments behind (seen after maximize/restore, mostly over RDP).
; Debounced per window: each call restarts a 60 ms one-shot timer, so a drag-resize repaints once when it
; pauses. Only that window is repainted, never the whole screen.
;   piHwnd - the window's handle (Gui.Hwnd).
fScheduleRepaint(piHwnd) {
    static mTimers := Map()
    if !mTimers.Has(piHwnd)
        mTimers[piHwnd] := fRepaintWindow.Bind(piHwnd)
    SetTimer(mTimers[piHwnd], -60)
}

; Timer target of fScheduleRepaint: RedrawWindow with RDW_INVALIDATE|RDW_ERASE|RDW_ALLCHILDREN|
; RDW_UPDATENOW|RDW_FRAME (0x585). Skipped when the window is gone, hidden or minimized.
;   piHwnd - the window's handle.
fRepaintWindow(piHwnd) {
    if !DllCall("IsWindow", "Ptr", piHwnd) || !DllCall("IsWindowVisible", "Ptr", piHwnd) || DllCall("IsIconic", "Ptr", piHwnd)
        return
    DllCall("RedrawWindow", "Ptr", piHwnd, "Ptr", 0, "Ptr", 0, "UInt", 0x585)
}

; "Indicator" list of the "Choose mice" window: applies and saves the chosen style at once. "Own
; file" without a file asks for one.
fOnStyleChange() {
    sStyle := aStyles[oChooser.ddlStyle.Value]
    if (sStyle = "file" && oState.sStyleFile = "")
        return fPickStyleFile()
    oState.sStyle := sStyle
    fSaveStyle()
}

; "Pointer" list of the "Choose mice" window: applies and saves the chosen pointer mode at once.
fOnPointerChange() {
    oState.sPointerMode := aPointerModes[oChooser.ddlPointer.Value]
    fSaveStyle()
}

; "File…" button: asks for the cursor or image of the "Own file" style and selects that style. When
; nothing is chosen, the list goes back to the style in use.
fPickStyleFile() {
    oChooser.oGui.Opt("+OwnDialogs")
    sFile := FileSelect(1, oState.sStyleFile, fsLoc("pickFile")
        , fsLoc("fileFilter") " (*.cur; *.ani; *.png; *.gif; *.jpg; *.jpeg; *.bmp; *.ico)")
    if !oChooser.oGui
        return
    if (sFile != "") {
        oState.sStyleFile := sFile
        oState.sStyle := "file"
        fSaveStyle()
    }
    for iIndex, sStyle in aStyles {
        if (sStyle = oState.sStyle)
            oChooser.ddlStyle.Choose(iIndex)
    }
}

; Collects what the "Choose mice" list must show: one entry per identity key, from the devices that
; exist now, from the remembered mice that are absent and from the ones seen connected since the
; window was opened (oChooser.mSeen) that are gone. Returns a Map key → {sName, sBuses, sIds,
; sAddress, lPresent, lConnected, lStateKnown, lMoving}.
foChooserEntries() {
    mEntries := Map()
    iNow := A_TickCount
    for hDevice, oRecord in oState.mDevices {
        if !oRecord
            continue
        if (!oRecord.lConnected && !oState.mMonitored.Has(oRecord.sKey) && !oChooser.mSeen.Has(oRecord.sKey))
            continue          ; disconnected: listed only when monitored or seen connected in this window
        sBus := fsLoc(oRecord.sBus = "usb" ? "busUsb" : oRecord.sBus = "bt" ? "busBt"
            : oRecord.sBus = "ble" ? "busBle" : "busOther")
        lMoving := oRecord.iLastInputTick && iNow - oRecord.iLastInputTick < 600
        if !mEntries.Has(oRecord.sKey) {
            mEntries[oRecord.sKey] := {sName: oRecord.sName, sBuses: sBus
                , sIds: oRecord.sVendor != "" ? oRecord.sVendor ":" oRecord.sProduct : ""
                , sAddress: fsFormatAddress(oRecord.sAddress), lPresent: true
                , lConnected: oRecord.lConnected, lStateKnown: oRecord.lStateKnown || oRecord.sConnectionId = ""
                    && oRecord.sBus != "bt" && oRecord.sBus != "ble"
                , lMoving: lMoving}
            continue
        }
        oEntry := mEntries[oRecord.sKey]          ; same mouse on another connection or another collection
        if !InStr(oEntry.sBuses, sBus)
            oEntry.sBuses .= ", " sBus
        if oRecord.lConnected {
            if (!oEntry.lConnected || oEntry.sAddress = "")
                oEntry.sName := oRecord.sName
            if (oRecord.sAddress != "")
                oEntry.sAddress := fsFormatAddress(oRecord.sAddress)
            oEntry.lConnected := true
        } else if (oEntry.sAddress = "") {
            oEntry.sAddress := fsFormatAddress(oRecord.sAddress)
        }
        oEntry.lStateKnown := oEntry.lStateKnown || oRecord.lStateKnown
        oEntry.lMoving := oEntry.lMoving || lMoving
    }
    for sKey, oSaved in oState.mMonitored {
        if !mEntries.Has(sKey)
            mEntries[sKey] := {sName: oSaved.sName, sBuses: "", sIds: RegExReplace(sKey, "^[A-Z]+:(?=[0-9A-F]{4}:)")
                , sAddress: oSaved.sAddress, lPresent: false, lConnected: false, lStateKnown: true
                , lMoving: false}
    }
    ; remember what is connected now; what was connected earlier in this window and is gone stays listed
    for sKey, oEntry in mEntries {
        if (oEntry.lPresent && oEntry.lConnected)
            oChooser.mSeen[sKey] := {sName: oEntry.sName, sBuses: oEntry.sBuses, sIds: oEntry.sIds
                , sAddress: oEntry.sAddress}
    }
    for sKey, oSeen in oChooser.mSeen {
        if !mEntries.Has(sKey)
            mEntries[sKey] := {sName: oSeen.sName, sBuses: oSeen.sBuses, sIds: oSeen.sIds
                , sAddress: oSeen.sAddress, lPresent: false, lConnected: false, lStateKnown: true
                , lMoving: false}
    }
    return mEntries
}

; Formats a Bluetooth address as AA:BB:CC:DD:EE:FF ("" stays "").
;   psAddress - 12 hex digits.
fsFormatAddress(psAddress) {
    return psAddress = "" ? "" : RegExReplace(psAddress, "(..)(?=.)", "$1:")
}

; Returns true when an entry of foChooserEntries is a device that is disconnected or not present
; (its row is drawn differently).
;   poEntry - the entry.
flEntryOffline(poEntry) {
    return !poEntry.lPresent || (poEntry.lStateKnown && !poEntry.lConnected)
}

; NM_CUSTOMDRAW of the list: the rows of oChooser.aOffline get a light red background and lighter
; text in italic. Returns the reply the list expects at each drawing stage.
;   poList - the ListView; pxLParam - address of its NMLVCUSTOMDRAW.
fOnListCustomDraw(poList, pxLParam) {
    iStageOffset := 2 * A_PtrSize + (A_PtrSize = 8 ? 8 : 4)         ; after the NMHDR
    iStage := NumGet(pxLParam, iStageOffset, "UInt")
    if (iStage = 0x1)                             ; CDDS_PREPAINT
        return 0x20                               ; CDRF_NOTIFYITEMDRAW
    if (iStage != 0x10001)                        ; CDDS_ITEMPREPAINT
        return 0
    iDcOffset := iStageOffset + A_PtrSize         ; hdc (4 bytes of padding before it on 64-bit)
    iItemOffset := iDcOffset + A_PtrSize + 16     ; dwItemSpec, after the RECT
    iRow := NumGet(pxLParam, iItemOffset, "UPtr") + 1
    if (iRow > oChooser.aOffline.Length || !oChooser.aOffline[iRow])
        return 0
    iColorOffset := iItemOffset + 3 * A_PtrSize   ; clrText, after uItemState and lItemlParam
    ; COLORREF is BBGGRR
    NumPut("UInt", ((iOfflineTextColor & 0xFF) << 16) | (iOfflineTextColor & 0xFF00) | (iOfflineTextColor >> 16)
        , pxLParam, iColorOffset)
    NumPut("UInt", ((iOfflineBackColor & 0xFF) << 16) | (iOfflineBackColor & 0xFF00) | (iOfflineBackColor >> 16)
        , pxLParam, iColorOffset + 4)
    if !oChooser.hItalicFont {
        ; the font of the list, in italic (kept for the life of the script)
        hFont := SendMessage(0x31, 0, 0, poList)  ; WM_GETFONT
        oLogFont := Buffer(92, 0)                 ; LOGFONTW
        if (hFont && DllCall("GetObjectW", "Ptr", hFont, "Int", oLogFont.Size, "Ptr", oLogFont)) {
            NumPut("UChar", 1, oLogFont, 20)      ; lfItalic
            oChooser.hItalicFont := DllCall("CreateFontIndirectW", "Ptr", oLogFont, "Ptr")
        }
    }
    if !oChooser.hItalicFont
        return 0
    DllCall("SelectObject", "Ptr", NumGet(pxLParam, iDcOffset, "Ptr"), "Ptr", oChooser.hItalicFont, "Ptr")
    return 0x2                                    ; CDRF_NEWFONT
}

; Returns the text of the Status column for an entry of foChooserEntries.
;   poEntry - the entry.
fsStatusText(poEntry) {
    return !poEntry.lPresent ? fsLoc("stAbsent") : !poEntry.lStateKnown ? fsLoc("stUnknown")
        : poEntry.lConnected ? fsLoc("stConnected") : fsLoc("stDisconnected")
}

; Updates the "Choose mice" list: rebuilt (keeping the ticks) when the set of devices changed,
; otherwise only the Status and Activity cells that changed are rewritten.
fRefreshChooser() {
    Critical("On")                                ; the window must not be closed in the middle (OK, Cancel, Esc)
    oList := oChooser.oList
    if !oList
        return
    mEntries := foChooserEntries()
    sSignature := ""
    for sKey, oEntry in mEntries
        sSignature .= sKey "|" oEntry.sName "|" oEntry.sBuses "|" oEntry.sAddress "`n"
    if (sSignature != oChooser.sSignature) {
        ; ticks: the ones on screen, or the saved choice when the list is being filled for the first time
        mTicked := Map()
        if (oChooser.sSignature = "") {
            for sKey, oSaved in oState.mMonitored
                mTicked[sKey] := true
        } else {
            iRow := 0
            while (iRow := oList.GetNext(iRow, "Checked"))
                mTicked[oChooser.aKeys[iRow]] := true
            for sOldKey, sNewKey in oState.mMovedKeys {   ; a ticked mouse that changed identity stays ticked
                if mTicked.Has(sOldKey)
                    mTicked[sNewKey] := true
            }
        }
        oList.Opt("-Redraw")
        oList.Delete()
        oChooser.aKeys := [], oChooser.aOffline := []
        for sKey, oEntry in mEntries {
            oList.Add(mTicked.Has(sKey) ? "Check" : "", oEntry.sName, oEntry.sBuses, oEntry.sIds
                , fsStatusText(oEntry), oEntry.lMoving ? fsLoc("actMoving") : "", oEntry.sAddress)
            oChooser.aKeys.Push(sKey)
            oChooser.aOffline.Push(flEntryOffline(oEntry))
        }
        loop 6
            oList.ModifyCol(A_Index, "AutoHdr")
        oList.ModifyCol(4, 210)
        oList.ModifyCol(5, 90)
        oList.Opt("+Redraw")
        oChooser.sSignature := sSignature
        return
    }
    sStatus := oState.iLastUnknownInputTick && A_TickCount - oState.iLastUnknownInputTick < 600
        ? fsLoc("unknownMoving") : ""
    if (sStatus != oChooser.sStatus) {
        oChooser.sStatus := sStatus
        oChooser.txtStatus.Text := sStatus
    }
    for iRow, sKey in oChooser.aKeys {
        oEntry := mEntries[sKey]
        sStatus := fsStatusText(oEntry), sActivity := oEntry.lMoving ? fsLoc("actMoving") : ""
        if (oList.GetText(iRow, 4) != sStatus)
            oList.Modify(iRow, "Col4", sStatus)
        if (oList.GetText(iRow, 5) != sActivity)
            oList.Modify(iRow, "Col5", sActivity)
        if (flEntryOffline(oEntry) != oChooser.aOffline[iRow]) {
            oChooser.aOffline[iRow] := flEntryOffline(oEntry)
            DllCall("InvalidateRect", "Ptr", oList.Hwnd, "Ptr", 0, "Int", 1)   ; the row changes its look
        }
    }
}

; Closes the "Choose mice" window; with OK, the ticked rows become the monitored mice and are saved
; otherwise the ticks are discarded (the indicator style and pointer mode were saved when changed).
;   plSave - true for OK, false for Cancel / close.
fCloseChooser(plSave) {
    Critical("On")                                ; no list refresh may start while the window is closed
    if !oChooser.oGui
        return
    SetTimer(fRefreshChooser, 0)
    if plSave {
        mEntries := foChooserEntries()
        mChosen := Map()
        iRow := 0
        while (iRow := oChooser.oList.GetNext(iRow, "Checked")) {
            sKey := oChooser.aKeys[iRow]
            sName := oChooser.oList.GetText(iRow, 1), sAddress := oChooser.oList.GetText(iRow, 6)
            if (mEntries.Has(sKey) && mEntries[sKey].lPresent)
                sName := mEntries[sKey].sName, sAddress := mEntries[sKey].sAddress
            mChosen[sKey] := {sName: sName, sAddress: sAddress}
        }
        oState.mMonitored := mChosen
        fSaveSettings()
        ; start over: the indicator waits until one of the chosen mice has been seen available
        oState.lArmed := false
        oState.iLostTick := 0
        if (oState.sPhase = "waiting" && !oState.lPreview)
            fStartPhase("fade")
    }
    oChooser.oGui.Destroy()
    oChooser.oGui := 0, oChooser.oList := 0, oChooser.aKeys := [], oChooser.sSignature := "", oChooser.ddlStyle := 0
    oChooser.ddlPointer := 0, oChooser.txtStatus := 0, oChooser.mSeen := Map(), oChooser.aOffline := []
    fSyncCursor()
    fOnPoll()
}
