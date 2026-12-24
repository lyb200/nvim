@echo off
rem ===================================================================
rem  Neovide launcher for the D:\neovim standalone config (normal window)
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
rem 禁用 multigrid：修复 Neovide 下 substitute 预览的临时 split 窗整片空白（0.17.7 渲染问题）
rem 代价：浮窗模糊背景、平滑滚动、窗口动画失效（本配置 Neovide 动画本就全关）
set "NEOVIDE_NO_MULTIGRID=1"

rem Neovide 会把窗口位置和尺寸写进 %LOCALAPPDATA%\neovide\neovide-settings.json，
rem 下次启动照搬 —— 这正是「记住上次退出时的窗口状态」所需要的，所以不要删。
rem 万记下的位置真的在屏幕外，由 gui-window-fix.ps1 兜底拉回（它只处理不可见
rem 的窗口，不会把正常的窗口挪到中间）。

rem 不再带 --startup-message-capture：它把启动消息压到第一帧，一旦有提示
rem 就卡在 Press ENTER，必须按几次 Enter 才进得去。去掉后启动消息正常显示。
rem 也不再带 --size：带它会让 Neovide 忽略记忆里的尺寸，每次回到固定大小。
rem 位置和尺寸完全交给 neovide-settings.json（即上次退出时的样子）；
rem 首次运行没有该文件时才用 Neovide 自己的默认尺寸。
start "" "D:\neovim\neovide\neovide.exe" --no-multigrid --neovim-bin "%NVIM_EXE%" %*

rem 只在窗口跑到屏幕外/超出屏幕时才动手，正常情况下完全不动
start "" /min powershell -NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File "D:\neovim\scripts\gui-window-fix.ps1" neovide