# Activate an already running neovide window; only launch a new one if none exists.
# Mirrors focus-or-launch.ps1, but for the Neovide frontend.
# Invoked from neovidefocus.exe (or directly via wscript, so nothing flashes).

Add-Type @"
using System;
using System.Runtime.InteropServices;
public class FocusWin {
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int c);
  [DllImport("user32.dll")] public static extern bool IsIconic(IntPtr h);
  [DllImport("user32.dll")] public static extern void keybd_event(byte vk, byte scan, uint flags, IntPtr extra);
  [DllImport("user32.dll")] public static extern bool BringWindowToTop(IntPtr h);
  [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
}
"@
[FocusWin]::SetProcessDPIAware() | Out-Null
$log = "D:\neovim\run\focus-neovide.log"
if (Test-Path $log) { Remove-Item $log -Force -ErrorAction SilentlyContinue }
function Write-Log($m) { "$(Get-Date -Format 'HH:mm:ss') $m" | Add-Content $log }

$p = Get-Process neovide -ErrorAction SilentlyContinue |
    Where-Object { $_.MainWindowHandle -ne 0 } |
    Sort-Object StartTime | Select-Object -First 1

if ($p) {
    $h = $p.MainWindowHandle
    Write-Log "found pid=$($p.Id) hwnd=$h"
    if ([FocusWin]::IsIconic($h)) {
        [FocusWin]::ShowWindow($h, 9) | Out-Null   # SW_RESTORE
        Write-Log "was minimized -> restored"
    }
    [FocusWin]::BringWindowToTop($h) | Out-Null
    # A synthetic ALT tap lifts the foreground lock so SetForegroundWindow wins.
    [FocusWin]::keybd_event(0x12, 0, 0, [IntPtr]::Zero)
    [FocusWin]::keybd_event(0x12, 0, 2, [IntPtr]::Zero)
    [FocusWin]::SetForegroundWindow($h) | Out-Null
    Write-Log "foreground set"
    exit 0
}

# ---- nothing running: start neovide, mirroring neovide.cmd ----
Write-Log "no window, launching"

$env:XDG_CONFIG_HOME = "D:\neovim\config"
$env:XDG_DATA_HOME   = "D:\neovim\data"
$env:XDG_STATE_HOME  = "D:\neovim\state"
$env:XDG_CACHE_HOME  = "D:\neovim\cache"
$env:XDG_RUNTIME_DIR = "D:\neovim\run"
$env:PATH = "D:\neovim\bin;$env:PATH"

# 开编辑器前检查一次输入法脚本（不在就静默拉起），只在启动这一刻跑，不驻留。
if (Test-Path "D:\neovim\scripts\ime-check.vbs") {
    Start-Process -FilePath "wscript.exe" -ArgumentList "//nologo", "//B", "D:\neovim\scripts\ime-check.vbs" -WindowStyle Hidden -Wait
}

Start-Process -FilePath "D:\neovim\neovide\neovide.exe" `
    -ArgumentList "--neovim-bin", "D:\neovim\bin\nvim.exe" `
    -WorkingDirectory "D:\neovim\run"

# 窗口若跑到屏幕外由后台补救（正常情况自己就退出）。
Start-Process -FilePath "powershell.exe" `
    -ArgumentList "-NoProfile", "-ExecutionPolicy", "Bypass", "-File", "D:\neovim\scripts\gui-window-fix.ps1", "neovide" `
    -WindowStyle Hidden
Write-Log "launched neovide.exe"
