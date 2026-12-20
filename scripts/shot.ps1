<#
  统一截图脚本（本机 DPI 已修正版）
  ---------------------------------------------------------------
  为什么要有这个文件：本机显示器 3840x2160，缩放 175%，
  .NET 的 Screen.Bounds 报的是逻辑像素 2194x1234，
  直接用它当坐标截图只会截到左上角四分之一，看起来"全黑"。
  规则：坐标一律用物理像素，物理尺寸一律取 GetSystemMetrics(SM_CXSCREEN/SM_CYSCREEN)。

  用法：
    .\shot.ps1 -Out a.png                        # 整屏
    .\shot.ps1 -Out a.png -Rect 2900,2090,940,70 # 物理像素矩形
    .\shot.ps1 -Out a.png -Hwnd 12345            # 按窗口（自动裁到屏幕内）
#>
param(
  [Parameter(Mandatory=$true)][string]$Out,
  [int[]]$Rect,
  [int64]$Hwnd = 0
)
Add-Type -AssemblyName System.Drawing
Add-Type @"
using System;using System.Runtime.InteropServices;
public class ShotApi {
  [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
  [DllImport("user32.dll")] public static extern int GetSystemMetrics(int i);
  [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT r);
  [StructLayout(LayoutKind.Sequential)] public struct RECT { public int L,T,R,B; }
  public static int[] Screen(){ return new int[]{ GetSystemMetrics(0), GetSystemMetrics(1) }; }
  public static int[] WinRect(long h){
    RECT r; GetWindowRect((IntPtr)h, out r);
    return new int[]{ r.L, r.T, r.R-r.L, r.B-r.T };
  }
}
"@
[ShotApi]::SetProcessDPIAware() | Out-Null

$sw,$sh = [ShotApi]::Screen()
if ($Hwnd -ne 0) {
  $r = [ShotApi]::WinRect($Hwnd)
  $Rect = @($r[0], $r[1], $r[2], $r[3])
} elseif (-not $Rect) {
  $Rect = @(0, 0, $sw, $sh)
}
# 裁到屏幕范围内，避免越界得到黑边
$x = [Math]::Max(0, $Rect[0]); $y = [Math]::Max(0, $Rect[1])
$w = [Math]::Min($Rect[2], $sw - $x); $h = [Math]::Min($Rect[3], $sh - $y)

$bmp = New-Object System.Drawing.Bitmap $w, $h
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.CopyFromScreen($x, $y, 0, 0, (New-Object System.Drawing.Size($w, $h)))
$g.Dispose()
$bmp.Save($Out, [System.Drawing.Imaging.ImageFormat]::Png)
$bmp.Dispose()
"物理屏幕 ${sw}x${sh}；截取 x=$x y=$y w=$w h=$h -> $Out"