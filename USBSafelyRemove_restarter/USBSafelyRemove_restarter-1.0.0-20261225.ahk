#Requires AutoHotkey v2.0 64-bit
#SingleInstance Force
#NoTrayIcon              ; it runs for a moment only
;@Ahk2Exe-Base ..\v2\AutoHotkey64.exe   ; v2 Unicode 64-bit base, relative to Ahk2Exe's folder
;@Ahk2Exe-SetMainIcon USBSafelyRemove_restarter.ico
; =============================================================================
;  USBSafelyRemove_restarter - closes USB Safely Remove, refreshes the tray and
;  starts it again with /startup, without waiting for it. No window: run it and
;  it is done.
;
;  Version 1.0.0 - 2026-12-25
;    1.0.0: first version, from archive/restart_USBSafelyRemove.cmd.
;
;  Closing: WM_QUIT is posted to the main thread of the program, which leaves by
;  itself and removes its own tray icon (its windows are not closed one by one).
;  Only when it is still running after 5 seconds, the process is ended by force.
;
;  Tray: Windows has no official call to refresh it, so WM_MOUSEMOVE is posted
;  over the tray icons, including the hidden ones: Explorer then drops every icon
;  whose program is gone, also ghosts left earlier by other programs. The real
;  pointer does not move. It needs the classic tray (up to Windows 10); where
;  that does not exist, it does nothing.
; =============================================================================

sExeName := "USBSafelyRemove.exe"
sExePath := "C:\Program Files (x86)\USB Safely Remove\USBSafelyRemove.exe"

if (!A_IsCompiled && FileExist(A_ScriptDir "\USBSafelyRemove_restarter.ico"))
    TraySetIcon(A_ScriptDir "\USBSafelyRemove_restarter.ico")   ; for the error message

fCloseAll(sExeName)
fSweepGhostIcons()
try
    Run('"' sExePath '" /startup')
catch as oError
    MsgBox("Could not start:`n" sExePath "`n`n" oError.Message, "USB Safely Remove restarter", "Iconx")
ExitApp()

; Closes every process with this name. One that cannot be ended stops the loop.
fCloseAll(psExeName) {
    while (iPid := ProcessExist(psExeName)) {
        if (flQuit(iPid))
            continue
        ProcessClose(iPid)
        if (ProcessWaitClose(iPid, 3))   ; returns the PID when it is still there
            break
    }
}

; Asks a Delphi program to leave: WM_QUIT to the thread of its TApplication
; window. Returns true when the process is gone within 5 seconds.
flQuit(piPid) {
    static WM_QUIT := 0x12
    DetectHiddenWindows(true)
    hApp := WinExist("ahk_class TApplication ahk_pid " piPid)
    if (!hApp)
        return false
    iThread := DllCall("GetWindowThreadProcessId", "Ptr", hApp, "Ptr", 0, "UInt")
    if (!DllCall("PostThreadMessageW", "UInt", iThread, "UInt", WM_QUIT, "Ptr", 0, "Ptr", 0))
        return false
    return !ProcessWaitClose(piPid, 5)
}

; Posts mouse moves over both icon areas: the visible one and the hidden icons.
fSweepGhostIcons() {
    hTray := DllCall("FindWindowW", "Str", "Shell_TrayWnd", "Ptr", 0, "Ptr")
    hNotify := fhChild(hTray, "TrayNotifyWnd")
    fSweepToolbar(fhChild(fhChild(hNotify, "SysPager"), "ToolbarWindow32"))
    hOverflow := DllCall("FindWindowW", "Str", "NotifyIconOverflowWindow", "Ptr", 0, "Ptr")
    fSweepToolbar(fhChild(hOverflow, "ToolbarWindow32"))
}

; From the last icon to the first: removing one only shifts those after it.
fSweepToolbar(phToolbar) {
    static WM_MOUSEMOVE := 0x200, STEP := 8
    if (!phToolbar)
        return
    oRect := Buffer(16, 0)
    DllCall("GetClientRect", "Ptr", phToolbar, "Ptr", oRect)
    iWidth := NumGet(oRect, 8, "Int"), iHeight := NumGet(oRect, 12, "Int")
    iY := iHeight - STEP // 2
    while (iY >= 0) {
        iX := iWidth - STEP // 2
        while (iX >= 0) {
            DllCall("PostMessageW", "Ptr", phToolbar, "UInt", WM_MOUSEMOVE, "Ptr", 0, "Ptr", (iY << 16) | iX)
            iX -= STEP
        }
        iY -= STEP
    }
}

; First child window of a class; 0 when there is none or no parent.
fhChild(phParent, psClass) {
    if (!phParent)
        return 0
    return DllCall("FindWindowExW", "Ptr", phParent, "Ptr", 0, "Str", psClass, "Ptr", 0, "Ptr")
}
