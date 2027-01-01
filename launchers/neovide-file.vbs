' Neovide file-open entry (Explorer double-click, e.g. .txt association).
' Same role as nvim-qt.vbs but for the Neovide frontend. ASCII-only on
' purpose: wscript reads .vbs in system codepage when no BOM is present.
'
' Behavior (mirrors nvim-qt.vbs):
'   1) Set 5 XDG vars so config/data/state/cache/run stay on D:
'   2) Fire ime-check.vbs (one-shot, no waiting) + gui-window-fix.ps1
'   3) Launch neovide.exe with the given file arguments -> new window,
'      same as nvim-qt.vbs did for file arguments.
'   No file args: hand over to neovidefocus.exe (focus-or-launch).

Option Explicit

Dim sh, fso, env, args, argCount, i, fileArgs, neovideExe, nvimExe, cmd
Set sh  = CreateObject("WScript.Shell")
Set fso = CreateObject("Scripting.FileSystemObject")
Set env = sh.Environment("PROCESS")

env("XDG_CONFIG_HOME") = "D:\neovim\config"
env("XDG_DATA_HOME")   = "D:\neovim\data"
env("XDG_STATE_HOME")  = "D:\neovim\state"
env("XDG_CACHE_HOME")  = "D:\neovim\cache"
env("XDG_RUNTIME_DIR") = "D:\neovim\run"
env("NEOVIDE_NO_MULTIGRID") = "1"
env("PATH") = "D:\neovim\bin;" & env("PATH")

nvimExe = env("NEOVIM_BIN")
If nvimExe = "" Then nvimExe = "D:\neovim\bin\nvim.exe"

Set args = WScript.Arguments
argCount = args.Count
If argCount = 0 Then
    sh.Run """D:\neovim\launchers\neovidefocus.exe""", 1, False
    WScript.Quit 0
End If

fileArgs = ""
For i = 0 To argCount - 1
    fileArgs = fileArgs & " """ & args(i) & """"
Next

If fso.FileExists("D:\neovim\scripts\ime-check.vbs") Then
    sh.Run "wscript.exe //nologo //B ""D:\neovim\scripts\ime-check.vbs""", 0, False
End If
sh.Run "powershell.exe -NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File ""D:\neovim\scripts\gui-window-fix.ps1"" neovide", 0, False

If fso.FileExists("D:\neovim\neovide\neovide.exe") Then
    neovideExe = "D:\neovim\neovide\neovide.exe"
Else
    ' GUI missing: fall back to terminal nvim with the same files.
    sh.Run """" & nvimExe & """" & fileArgs, 1, False
    WScript.Quit 0
End If

cmd = """" & neovideExe & """ --no-multigrid --neovim-bin """ & nvimExe & """" & fileArgs
sh.CurrentDirectory = "D:\neovim"
sh.Run cmd, 1, False
