' Win+N hotkey entry point.
' Thin wrapper: hands over to nvimfocus.exe, a tiny native GUI-subsystem
' executable that focuses the running nvim-qt window (or launches it).
' Nothing here creates a console window.
Dim sh, fso, base
Set sh = CreateObject("WScript.Shell")
Set fso = CreateObject("Scripting.FileSystemObject")
base = fso.GetParentFolderName(WScript.ScriptFullName)
sh.Run """" & base & "\nvimfocus.exe""", 0, False