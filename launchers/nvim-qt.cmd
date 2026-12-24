@echo off
rem ===================================================================
rem  Neovim Qt5 GUI launcher for the D:\neovim standalone config.
rem  Uses the Qt5 frontend but the D:\neovim core; all config / plugins
rem  / cache live on D:, C: drive is untouched.
rem
rem  Note: this batch deliberately avoids "powershell ... -WindowStyle Hidden".
rem  Huorong treats that pattern as a suspicious script and quarantines the
rem  whole .cmd (verified twice on 12-17). Any background powershell work is
rem  delegated to launch-helper.vbs / launch-focus.vbs, started by wscript.exe
rem  without a window.
rem ===================================================================
set "XDG_CONFIG_HOME=D:\neovim\config"
set "XDG_DATA_HOME=D:\neovim\data"
set "XDG_STATE_HOME=D:\neovim\state"
set "XDG_CACHE_HOME=D:\neovim\cache"
if defined NEOVIM_BIN (set "NVIM_EXE=%NEOVIM_BIN%") else (set "NVIM_EXE=D:\neovim\bin\nvim.exe")
set "GEOMARG="

rem  IME check + off-screen window recovery run inside launch-helper.vbs, no window
if exist "D:\neovim\scripts\launch-helper.vbs" start "" /b wscript.exe //nologo //B "D:\neovim\scripts\launch-helper.vbs"

reg query "HKCU\Software\nvim-qt\window-geometry" /v window_geometry >nul 2>&1
if errorlevel 1 set "GEOMARG=--qwindowgeometry 960x1080"

rem  Single instance: with no file argument (e.g. Win+N hotkey), focus the existing window
if "%~1"=="" if not defined NVIM_SKIP_SINGLE (
  set "NVIM_SKIP_SINGLE=1"
  if exist "D:\neovim\scripts\launch-focus.vbs" start "" /b wscript.exe //nologo //B "D:\neovim\scripts\launch-focus.vbs"
  exit /b 0
)

if exist "D:\neovim\nvim-qt\nvim-qt.exe" goto :useown
if exist "C:\nvim\bin\nvim-qt.exe" goto :usecterm
goto :fallback

:useown
start "" "D:\neovim\nvim-qt\nvim-qt.exe" --nvim "%NVIM_EXE%" %GEOMARG% %*
exit /b 0

:usecterm
rem Qt5 dlls sit next to nvim-qt.exe, so put that folder on PATH first
set "PATH=D:\neovim\bin;C:\nvim\bin;%PATH%"
start "" "C:\nvim\bin\nvim-qt.exe" --nvim "%NVIM_EXE%" %GEOMARG% %*
exit /b 0

:fallback
"%NVIM_EXE%" %*
