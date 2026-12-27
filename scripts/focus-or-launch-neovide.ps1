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

$root = "D:\neovim"
$env:XDG_CONFIG_HOME = "$root\config"
$env:XDG_DATA_HOME   = "$root\data"
$env:XDG_STATE_HOME  = "$root\state"
$env:XDG_CACHE_HOME  = "$root\cache"
$env:XDG_RUNTIME_DIR = "$root\run"
$env:PATH = "$root\bin;$env:PATH"
# 禁用 multigrid：修复 substitute 预览临时 split 窗空白（与 neovide.cmd 保持一致）
$env:NEOVIDE_NO_MULTIGRID = "1"

# 内核路径优先读持久用户变量 NEOVIM_BIN，缺省回落部署默认。
$nvimexe = $env:NEOVIM_BIN
if (-not $nvimexe -or -not (Test-Path $nvimexe)) { $nvimexe = "$root\bin\nvim.exe" }

# 开编辑器前检查一次输入法脚本（不在就静默拉起），只在启动这一刻跑，不驻留。
if (Test-Path "$root\scripts\ime-check.vbs") {
    # 2026-12-27：原来是 Start-Process ... -WindowStyle Hidden -Wait，实测这一行阻塞约 1050 ms。
    # vbs 自身只跑 15 ms，贵的是"隐藏窗口 + 等待"这种调用形态（同一脚本实测：带 Hidden+Wait 1029 ms，
    # 直接调用 17 ms）。改成直接调用宿主，顺便避开安全软件对"隐藏窗口脚本宿主"的拦截形态。
    & wscript.exe //nologo //B "$root\scripts\ime-check.vbs" 2>&1 | Out-Null
}

Start-Process -FilePath "$root\neovide\neovide.exe" `
    -ArgumentList "--no-multigrid", "--neovim-bin", $nvimexe `
    -WorkingDirectory "$root\run"

# 窗口若跑到屏幕外由后台补救（正常情况自己就退出）。
Start-Process -FilePath "powershell.exe" `
    -ArgumentList "-NoProfile", "-ExecutionPolicy", "Bypass", "-File", "$root\scripts\gui-window-fix.ps1", "neovide" `
    -WindowStyle Hidden
Write-Log "launched neovide.exe"
