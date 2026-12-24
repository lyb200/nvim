@echo off
rem ===================================================================
rem  Neovide launcher for the D:\neovim standalone config (normal window).
rem  Native title bar: drag / close / maximize all handled by Windows.
rem  --startup-message-capture: buffer startup notices until first frame
rem  To go frameless again, append: --frame none --size 3150x1837
rem  and start the helper D:\neovim\scripts\neovide-frame.ahk (AutoHotkey v2).
rem ===================================================================
set "XDG_CONFIG_HOME=D:\neovim\config"
set "XDG_DATA_HOME=D:\neovim\data"
set "XDG_STATE_HOME=D:\neovim\state"
set "XDG_CACHE_HOME=D:\neovim\cache"
set "XDG_RUNTIME_DIR=D:\neovim\run"
set "PATH=D:\neovim\bin;%PATH%"
if defined NEOVIM_BIN (set "NVIM_EXE=%NEOVIM_BIN%") else (set "NVIM_EXE=D:\neovim\bin\nvim.exe")
rem  Disable multigrid: fixes the empty substitute preview split window in Neovide 0.17.7
rem  Cost: blurred floating background, smooth scroll and window animations are off
rem  (this config already disables all Neovide animations).
set "NEOVIDE_NO_MULTIGRID=1"

rem  Neovide writes window position and size to
rem  %LOCALAPPDATA%\neovide\neovide-settings.json and restores them next launch;
rem  that is exactly the remembered exit state we want, so do not delete it.
rem  If a remembered window lands off-screen, gui-window-fix.ps1 brings it back
rem  (it only acts on invisible windows and never moves a normal window to center).

rem  --startup-message-capture is intentionally omitted: it buffers startup notices
rem  until the first frame, so any prompt sticks at Press ENTER until Enter is hit
rem  a few times. Without it startup messages show normally.
rem  --size is also omitted: with it Neovide ignores the remembered size and goes
rem  back to a fixed size every launch. Position and size are left entirely to
rem  neovide-settings.json (the last exit state); the Neovide default size is only
rem  used when that file does not exist yet on first run.
start "" "D:\neovim\neovide\neovide.exe" --no-multigrid --neovim-bin "%NVIM_EXE%" %*

rem  Only acts when a window runs off-screen / out of bounds; leaves normal windows alone
start "" /min powershell -NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File "D:\neovim\scripts\gui-window-fix.ps1" neovide
