# 输入指示器 登录自检：登录后运行一次。
# 正常 -> 只写一行日志退出；缺失 -> 用 UI 自动化把"设置>个性化>任务栏>打开或关闭系统图标>
# 输入指示"这个开关重新翻一次（等价于手动操作），再复检。不常驻、不轮询。
$ErrorActionPreference = "Continue"
$log = "D:\neovim\run\ime-indicator-fix.log"
if ((Test-Path $log) -and ((Get-Item $log).Length -gt 512KB)) { Remove-Item $log -Force }
function Log($m) { "$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')  $m" | Add-Content -LiteralPath $log -Encoding UTF8 }

Add-Type @"
using System;using System.Runtime.InteropServices;
public class IInd {
  [DllImport("user32.dll",CharSet=CharSet.Unicode)] static extern IntPtr FindWindow(string c,string n);
  [DllImport("user32.dll",CharSet=CharSet.Unicode)] static extern IntPtr FindWindowEx(IntPtr p,IntPtr a,string c,string n);
  [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h);
  [DllImport("user32.dll")] public static extern bool PostMessage(IntPtr h,uint m,IntPtr w,IntPtr l);
  public static string Probe(){
    IntPtr tray = FindWindow("Shell_TrayWnd", null);
    if (tray == IntPtr.Zero) return "no-tray";
    IntPtr tn = FindWindowEx(tray, IntPtr.Zero, "TrayNotifyWnd", null);
    if (tn == IntPtr.Zero) return "no-tnw";
    IntPtr ind = FindWindowEx(tn, IntPtr.Zero, "TrayInputIndicatorWClass", null);
    if (ind == IntPtr.Zero) return "absent";
    return IsWindowVisible(ind) ? "visible" : "hidden";
  }
}
"@
Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes

$s = "no-tray"
for ($i = 0; $i -lt 45; $i++) {
  $s = [IInd]::Probe()
  if ($s -eq "visible") { Log "登录自检：输入指示器正常"; exit 0 }
  if ($s -eq "absent" -or $s -eq "hidden") { break }
  Start-Sleep -Seconds 2
}
Log "登录自检：指示器缺失（$s），开始用设置开关修复"

function Find-SettingsWin {
  $root = [System.Windows.Automation.AutomationElement]::RootElement
  $cond = New-Object System.Windows.Automation.PropertyCondition([System.Windows.Automation.AutomationElement]::ClassNameProperty,"ApplicationFrameWindow")
  foreach ($w in $root.FindAll([System.Windows.Automation.TreeScope]::Children,$cond)) {
    if ($w.Current.Name -match "设置|Settings") { return $w }
  }
  return $null
}

Start-Process "ms-settings:taskbar" -ErrorAction SilentlyContinue
$win = $null
for ($i = 0; $i -lt 15; $i++) { Start-Sleep -Seconds 1; $win = Find-SettingsWin; if ($win) { break } }
if (-not $win) { Log "修复失败：设置窗口没起来"; exit 1 }
Start-Sleep -Seconds 2

# 进入"打开或关闭系统图标"
$lc = New-Object System.Windows.Automation.AndCondition(
  (New-Object System.Windows.Automation.PropertyCondition([System.Windows.Automation.AutomationElement]::NameProperty,"打开或关闭系统图标")),
  (New-Object System.Windows.Automation.PropertyCondition([System.Windows.Automation.AutomationElement]::ControlTypeProperty,[System.Windows.Automation.ControlType]::Hyperlink)))
$link = $win.FindFirst([System.Windows.Automation.TreeScope]::Descendants,$lc)
if ($link) { $link.GetCurrentPattern([System.Windows.Automation.InvokePattern]::Pattern).Invoke(); Start-Sleep -Seconds 3 }

# 找到"输入指示"开关
$tg = $null
foreach ($e in $win.FindAll([System.Windows.Automation.TreeScope]::Descendants,[System.Windows.Automation.Condition]::TrueCondition)) {
  $o = $null
  if ($e.Current.Name -eq "输入指示" -and $e.TryGetCurrentPattern([System.Windows.Automation.TogglePattern]::Pattern,[ref]$o)) { $tg = $e; break }
}
if (-not $tg) {
  Log "修复失败：设置页里没找到'输入指示'开关"
  [IInd]::PostMessage([IntPtr]$win.Current.NativeWindowHandle, 0x0010, [IntPtr]::Zero, [IntPtr]::Zero) | Out-Null
  exit 1
}
$p = $tg.GetCurrentPattern([System.Windows.Automation.TogglePattern]::Pattern)
Log "开关当前状态 = $($p.Current.ToggleState)"
$p.Toggle(); Start-Sleep -Seconds 2
Log "翻到 = $($p.Current.ToggleState)"
if ($p.Current.ToggleState -eq "Off") { $p.Toggle(); Start-Sleep -Seconds 2; Log "再翻回 = $($p.Current.ToggleState)" }

Start-Sleep -Seconds 3
$s = [IInd]::Probe()
Log "复检结果 = $s"
[IInd]::PostMessage([IntPtr]$win.Current.NativeWindowHandle, 0x0010, [IntPtr]::Zero, [IntPtr]::Zero) | Out-Null
if ($s -eq "visible") { Log "登录自检：已恢复" } else { Log "登录自检：仍未恢复" }