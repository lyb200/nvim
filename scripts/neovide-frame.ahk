; ===================================================================
;  Neovide frameless helpers  (AutoHotkey v2)
;
;  Neovide started with --frame none has no title bar, so Windows gives it
;  no way to move, minimize or maximize it with the mouse. This script
;  puts that back. It only acts while a Neovide window is focused:
;
;    Alt + left drag  -> move the window
;    Alt + F          -> toggle maximize / restore
;    Alt + M          -> minimize
;    Alt + Up/Down    -> maximize / restore
;
;  Closing: Alt + F4 (Windows built-in) or Alt + Q inside Neovide.
;  Fullscreen inside Neovide: Alt + Enter.
;
;  Written for AutoHotkey v2.0 because .ahk is associated with the v2
;  launcher on this machine; a v1 script fails to start on double-click.
;
;  Notes on the drag implementation (all learned the hard way):
;   - ~ (passthrough) is required. Without it AHK swallows the button-down
;     event, GetKeyState("LButton") turns false at once and the loop exits
;     on its first pass, so dragging does nothing.
;   - WinMove must be given the current width/height explicitly. Passing
;     empty width/height makes winit re-apply --size on every move and the
;     window drifts away from the cursor (~46 px over 200 px).
;   - The WM_NCLBUTTONDOWN (HTCAPTION) move loop is NOT used; it is
;     unreliable on a decoration-less winit window.
; ===================================================================
#Requires AutoHotkey v2.0
#SingleInstance Force
SendMode "Input"
SetWinDelay -1
SetTitleMatchMode 2
CoordMode "Mouse", "Screen"
Persistent

; Center the window once, shortly after Neovide shows up.
SetTimer CenterNeovide, -500

#HotIf WinActive("ahk_exe neovide.exe")

~!LButton:: {
    MouseGetPos &mx0, &my0
    hwnd := WinExist("A")
    if !hwnd
        return
    WinGetPos &wx0, &wy0, &ww0, &wh0, hwnd
    while GetKeyState("LButton")
    {
        MouseGetPos &mx, &my
        WinMove wx0 + (mx - mx0), wy0 + (my - my0), ww0, wh0, hwnd
        Sleep 12
    }
}

!f:: {
    if (WinGetMinMax("A") = 1)
        WinRestore "A"
    else
        WinMaximize "A"
}

!m::WinMinimize "A"

!Up::WinMaximize "A"
!Down::WinRestore "A"

#HotIf

CenterNeovide() {
    if !WinWait("ahk_exe neovide.exe", , 25)
        return
    Sleep 1500
    if (WinGetMinMax("ahk_exe neovide.exe") != 0)
        return
    WinGetPos &wx, &wy, &ww, &wh, "ahk_exe neovide.exe"
    monW := SysGet(0)
    monH := SysGet(1)
    if (ww <= 0 || wh <= 0)
        return
    nx := (monW - ww) // 2
    ny := (monH - wh) // 2
    if (nx < 0)
        nx := 0
    if (ny < 0)
        ny := 0
    WinMove nx, ny, ww, wh, "ahk_exe neovide.exe"
}