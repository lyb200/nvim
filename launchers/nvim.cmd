@echo off
rem ===================================================================
rem  Neovim 0.12 terminal launcher
rem  All config / plugins / cache live on D:, C: drive is untouched
rem ===================================================================
set "XDG_CONFIG_HOME=D:\neovim\config"
set "XDG_DATA_HOME=D:\neovim\data"
set "XDG_STATE_HOME=D:\neovim\state"
set "XDG_CACHE_HOME=D:\neovim\cache"
if defined NEOVIM_BIN (set "NVIM_EXE=%NEOVIM_BIN%") else (set "NVIM_EXE=D:\neovim\bin\nvim.exe")
"%NVIM_EXE%" %*