@echo off
rem ===================================================================
rem  Neovim 0.12 GUI launcher
rem  Uses C:\nvim\bin\nvim-qt.exe (Qt5 frontend) but the D:\neovim core
rem  All config / plugins / cache live on D:, C: drive is untouched
rem
rem  注意：这个批处理里刻意不出现 "powershell ... -WindowStyle Hidden"。
rem  火绒会把这种写法当成可疑脚本人为拦下并隔离整个 .cmd（12-17 实测两次）。
rem  需要后台跑 powershell 的地方，统一交给 launch-helper.vbs / launch-focus.vbs，
rem  由 wscript.exe 无窗口启动。
rem ===================================================================
set "XDG_CONFIG_HOME=D:\neovim\config"
set "XDG_DATA_HOME=D:\neovim\data"
set "XDG_STATE_HOME=D:\neovim\state"
set "XDG_CACHE_HOME=D:\neovim\cache"
if defined NEOVIM_BIN (set "NVIM_EXE=%NEOVIM_BIN%") else (set "NVIM_EXE=D:\neovim\bin\nvim.exe")
set "GEOMARG="

rem 输法脚本检查 + 窗口越界补救，都在 launch-helper.vbs 里，无窗口
if exist "D:\neovim\scripts\launch-helper.vbs" start "" /b wscript.exe //nologo //B "D:\neovim\scripts\launch-helper.vbs"

reg query "HKCU\Software\nvim-qt\window-geometry" /v window_geometry >nul 2>&1
if errorlevel 1 set "GEOMARG=--qwindowgeometry 960x1080"

rem 单实例：不带文件参数启动时（例如按 Win+N 热键），已有窗口就只切过去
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