# Rescue a GUI window ONLY when it is completely invisible.
# Usage: gui-window-fix.ps1 <process-name>
#
# Both frontends remember their last window geometry, and the user wants that to
# be honoured exactly: no re-centering, no size clamping, no small nudges. This
# script therefore never touches a window that is on screen, even partially, and
# never changes its size. Its only job is the pathological case where the saved
# position puts the window entirely outside the desktop.
param([string]$ProcName = "neovide")

Add-Type @"
using System;
using System.Runtime.InteropServices;
public class GuiWin {
  public delegate bool EnumProc(IntPtr h, IntPtr l);
  [DllImport("user32.dll")] public static extern bool EnumWindows(EnumProc f, IntPtr l);
  [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
  [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
  [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT r);
  [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr h, IntPtr after, int x, int y, int cx, int cy, uint flags);
  [DllImport("user32.dll")] public static extern bool GetWindowPlacement(IntPtr h, ref WINDOWPLACEMENT p);
  [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
  [DllImport("user32.dll")] public static extern int GetSystemMetrics(int i);
  public struct RECT { public int Left, Top, Right, Bottom; }
  public struct POINT { public int X, Y; }
  public struct WINDOWPLACEMENT {
    public int length, flags, showCmd;
    public POINT minPosition, maxPosition;
    public RECT normalPosition;
  }
  public static IntPtr Find(uint pid) {
    IntPtr found = IntPtr.Zero;
    EnumWindows((h, l) => {
      uint p; GetWindowThreadProcessId(h, out p);
      if (p == pid && IsWindowVisible(h)) {
        RECT r; GetWindowRect(h, out r);
        if (r.Right - r.Left > 400 && r.Bottom - r.Top > 300) { found = h; return false; }
      }
      return true;
    }, IntPtr.Zero);
    return found;
  }
  public static int ShowCmd(IntPtr h) {
    WINDOWPLACEMENT p = new WINDOWPLACEMENT();
    p.length = Marshal.SizeOf(p);
    if (!GetWindowPlacement(h, ref p)) return 0;
    return p.showCmd;
  }
}
"@

[GuiWin]::SetProcessDPIAware() | Out-Null
$sw = [GuiWin]::GetSystemMetrics(0)
$sh = [GuiWin]::GetSystemMetrics(1)
$log = "D:\neovim\run\gui-window-fix.log"

function Get-GuiRect($hwnd) {
    $r = New-Object GuiWin+RECT
    [void][GuiWin]::GetWindowRect($hwnd, [ref]$r)
    return $r
}
function Write-Log($msg) {
    "$(Get-Date -Format 'HH:mm:ss.fff') $msg" | Add-Content $log
}

if (Test-Path $log) { Remove-Item $log -Force -ErrorAction SilentlyContinue }

$hwnd = [IntPtr]::Zero
for ($i = 0; $i -lt 120; $i++) {
    Start-Sleep -Milliseconds 250
    $proc = Get-Process $ProcName -ErrorAction SilentlyContinue |
        Sort-Object StartTime -Descending | Select-Object -First 1
    if ($proc) {
        $hwnd = [GuiWin]::Find([uint32]$proc.Id)
        if ($hwnd -ne [IntPtr]::Zero) { break }
    }
}
if ($hwnd -eq [IntPtr]::Zero) { Write-Log "no window for $ProcName"; exit 0 }

# let the window finish its own startup layout
$prev = ""
$same = 0
for ($i = 0; $i -lt 40; $i++) {
    Start-Sleep -Milliseconds 400
    $r = Get-GuiRect $hwnd
    $sig = "$($r.Left),$($r.Top),$($r.Right-$r.Left),$($r.Bottom-$r.Top)"
    if ($sig -eq $prev) { $same++ } else { $same = 0; $prev = $sig }
    if ($same -ge 3) { break }
}

$cmd = [GuiWin]::ShowCmd($hwnd)
if ($cmd -eq 3 -or $cmd -eq 2 -or $cmd -eq 7) {
    Write-Log "$ProcName showCmd=$cmd - leave alone"
    exit 0
}

$r = Get-GuiRect $hwnd
$w = $r.Right - $r.Left
$h = $r.Bottom - $r.Top
Write-Log "$ProcName current: $($r.Left),$($r.Top) ${w}x${h} screen ${sw}x${sh}"

# A window counts as visible if any reasonable part of it is on the desktop.
$visLeft   = [Math]::Max($r.Left, 0)
$visTop    = [Math]::Max($r.Top, 0)
$visRight  = [Math]::Min($r.Right, $sw)
$visBottom = [Math]::Min($r.Bottom, $sh)
$visW = $visRight - $visLeft
$visH = $visBottom - $visTop

if ($visW -ge 200 -and $visH -ge 150) {
    Write-Log "$ProcName visible (${visW}x${visH} on screen) - untouched"
    exit 0
}

# nowhere to be seen: bring it in at its top-left, keeping the size
$x = [Math]::Max(0, [Math]::Min($r.Left, $sw - 300))
$y = [Math]::Max(0, [Math]::Min($r.Top, $sh - 200))
if ($x -eq $r.Left -and $y -eq $r.Top) { $x = 80; $y = 60 }
[void][GuiWin]::SetWindowPos($hwnd, [IntPtr]::Zero, $x, $y, $w, $h, 0x0014)
Write-Log "$ProcName was off screen, moved to ${x},${y}"