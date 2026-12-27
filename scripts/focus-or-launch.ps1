# Activate an already running nvim-qt window; only launch a new one if none exists.
#
# Started from win-n.vbs (wscript is a GUI subsystem host, so nothing flashes),
# which is why this script launches nvim-qt.exe directly instead of going through
# nvim-qt.cmd: a batch file would open a console window for a split second.
Add-Type @"
using System;
using System.Runtime.InteropServices;
public class FocusWin {
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int c);
  [DllImport("user32.dll")] public static extern bool IsIconic(IntPtr h);
  [DllImport("user32.dll")] public static extern void keybd_event(byte vk, byte scan, uint flags, IntPtr extra);
  [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
  [DllImport("user32.dll")] public static extern bool BringWindowToTop(IntPtr h);
  [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
}
"@
[FocusWin]::SetProcessDPIAware() | Out-Null
$log = "D:\neovim\run\focus.log"
if (Test-Path $log) { Remove-Item $log -Force -ErrorAction SilentlyContinue }
function Write-Log($m) { "$(Get-Date -Format 'HH:mm:ss') $m" | Add-Content $log }

$p = Get-Process nvim-qt -ErrorAction SilentlyContinue |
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

# ---- nothing running: start it, mirroring nvim-qt.cmd ----
Write-Log "no window, launching"

$root = "D:\neovim"
$env:XDG_CONFIG_HOME = "$root\config"
$env:XDG_DATA_HOME   = "$root\data"
$env:XDG_STATE_HOME  = "$root\state"
$env:XDG_CACHE_HOME  = "$root\cache"
$env:PATH = "$root\bin;C:\nvim\bin;$env:PATH"

$qtexe = "C:\nvim\bin\nvim-qt.exe"
$nvimexe = $env:NEOVIM_BIN
if (-not $nvimexe -or -not (Test-Path $nvimexe)) { $nvimexe = "$root\bin\nvim.exe" }
if (Test-Path "$root\nvim-qt\nvim-qt.exe") { $qtexe = "$root\nvim-qt\nvim-qt.exe" }

$args = @("--nvim", $nvimexe)
# Only when nvim-qt has no remembered geometry yet (first ever run).
reg query "HKCU\Software\nvim-qt\window-geometry" /v window_geometry > $null 2>&1
if ($LASTEXITCODE -ne 0) { $args += @("--qwindowgeometry", "960x1080") }

# 开编辑器前检查一次输入法脚本（不在就静默拉起）。只在启动这一刻跑，不驻留。
# 放在启动之前，保证窗口一出现脚本就已经在监听。
if (Test-Path "$root\scripts\ime-check.vbs") {
    # 2026-12-27：原来是 Start-Process ... -WindowStyle Hidden -Wait，实测这一行阻塞约 1050 ms
    # （vbs 自身 15 ms），改成直接调用宿主，实测只多约 50 ms。
    & wscript.exe //nologo //B "$root\scripts\ime-check.vbs" 2>&1 | Out-Null
}

Start-Process -FilePath $qtexe -ArgumentList $args -WorkingDirectory $root
Start-Process -FilePath "powershell.exe" `
    -ArgumentList "-NoProfile","-ExecutionPolicy","Bypass","-File","$root\scripts\gui-window-fix.ps1","nvim-qt" `
    -WindowStyle Hidden
Write-Log "launched $qtexe"