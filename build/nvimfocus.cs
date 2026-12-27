using System;
using System.Diagnostics;
using System.IO;
using System.Management;
using System.Runtime.InteropServices;
using Microsoft.Win32;

// 任务栏 pin 与 HotKeyP 热键共用的 nvim-qt 入口（新版配置）。
// 2026-12-27：冷启动分支从 PowerShell 改成 C# 直做，逻辑与 scripts/focus-or-launch.ps1 一致：
//   nvim-qt.exe（优先 D:\neovim\nvim-qt\，否则 C:\nvim\bin\）--nvim <内核>
//   没有记过窗口几何时补 --qwindowgeometry 960x1080
// 2026-12-27（晚）：快路径收紧。新版和旧版用的是同一个 nvim-qt.exe（0.2.20）、窗口标题也一样，
//   原来"抓第一个 nvim-qt"会把旧版窗口也当成自己的，点新版固定项反而跳到旧版窗口里。
//   现在用 WMI 读进程命令行，只认 --nvim 指向本版内核（D:\neovim\bin\nvim.exe）的实例；
//   没带 --nvim 的裸 nvim-qt 也按本版处理，避免那种情况永远开新窗口。
static class NvimFocus
{
    [DllImport("user32.dll")] static extern bool SetForegroundWindow(IntPtr h);
    [DllImport("user32.dll")] static extern bool ShowWindow(IntPtr h, int c);
    [DllImport("user32.dll")] static extern bool IsIconic(IntPtr h);
    [DllImport("user32.dll")] static extern bool BringWindowToTop(IntPtr h);
    [DllImport("user32.dll")] static extern void keybd_event(byte vk, byte scan, uint flags, IntPtr extra);
    [DllImport("user32.dll")] static extern bool SetProcessDPIAware();

    const string Root = @"D:\neovim";
    const string OldNvim = @"C:\nvim\bin\nvim.exe";
    static readonly string LogPath = Path.Combine(Root, @"run\focus.log");

    static void Log(string msg)
    {
        try
        {
            File.AppendAllText(LogPath, DateTime.Now.ToString("HH:mm:ss.fff") + " " + msg + Environment.NewLine);
        }
        catch { }
    }

    static string ResolveNvim()
    {
        string nvim = Environment.GetEnvironmentVariable("NEOVIM_BIN");
        if (string.IsNullOrEmpty(nvim) || !File.Exists(nvim)) nvim = Path.Combine(Root, @"bin\nvim.exe");
        return nvim;
    }

    // 快路径：已有属于本版的 nvim-qt 窗口 -> 只聚焦
    // 归属判定优先看进程 exe 路径（本版已独立部署一份 D:\neovim\nvim-qt\nvim-qt.exe），
    // 老实例（从共用 C:\nvim\bin 起的）再按命令行 --nvim 目标兜底。
    static bool FocusExisting()
    {
        string newNvim = ResolveNvim();
        string myQt = Path.Combine(Root, @"nvim-qt\nvim-qt.exe");
        try
        {
            using (var searcher = new ManagementObjectSearcher(
                "SELECT ProcessId, CommandLine, ExecutablePath FROM Win32_Process WHERE Name='nvim-qt.exe'"))
            {
                foreach (ManagementBaseObject mo in searcher.Get())
                {
                    string cmd = Convert.ToString(mo["CommandLine"]) ?? "";
                    string exe = Convert.ToString(mo["ExecutablePath"]) ?? "";
                    bool isMine = exe.Equals(myQt, StringComparison.OrdinalIgnoreCase);
                    if (!isMine) isMine = cmd.IndexOf(newNvim, StringComparison.OrdinalIgnoreCase) >= 0;
                    if (!isMine
                        && cmd.IndexOf("--nvim", StringComparison.OrdinalIgnoreCase) < 0
                        && cmd.IndexOf(OldNvim, StringComparison.OrdinalIgnoreCase) < 0)
                    {
                        isMine = true; // 裸 nvim-qt（没给 --nvim），按本版处理
                    }
                    if (!isMine) continue;

                    int pid = Convert.ToInt32(mo["ProcessId"]);
                    Process p;
                    try { p = Process.GetProcessById(pid); } catch { continue; }
                    IntPtr h = p.MainWindowHandle;
                    if (h == IntPtr.Zero) continue;

                    if (IsIconic(h)) ShowWindow(h, 9);      // SW_RESTORE
                    BringWindowToTop(h);
                    keybd_event(0x12, 0, 0, IntPtr.Zero);
                    keybd_event(0x12, 0, 2, IntPtr.Zero);
                    SetForegroundWindow(h);
                    Log("focused pid=" + pid);
                    return true;
                }
            }
        }
        catch (Exception e)
        {
            // WMI 不可用时退回"直接冷启动"，不影响原行为
            Log("focus check failed: " + e.Message);
        }
        return false;
    }

    [STAThread]
    static void Main()
    {
        SetProcessDPIAware();

        if (FocusExisting()) return;

        // 冷启动：输入法脚本检查（不等待）
        try
        {
            string vbs = Path.Combine(Root, @"scripts\ime-check.vbs");
            if (File.Exists(vbs))
            {
                var ip = new ProcessStartInfo("wscript.exe", "//nologo //B \"" + vbs + "\"");
                ip.UseShellExecute = false;
                ip.CreateNoWindow = true;
                Process.Start(ip);
            }
        }
        catch { }

        string nvim = ResolveNvim();

        string qt = Path.Combine(Root, @"nvim-qt\nvim-qt.exe");
        if (!File.Exists(qt)) qt = @"C:\nvim\bin\nvim-qt.exe";

        string args = "--nvim \"" + nvim + "\"";
        // 只有 nvim-qt 还没记住窗口几何（首次运行）时才指定尺寸
        object geom = null;
        try { geom = Registry.GetValue(@"HKEY_CURRENT_USER\Software\nvim-qt\window-geometry", "window_geometry", null); }
        catch { }
        if (geom == null) args += " --qwindowgeometry 960x1080";

        try
        {
            var psi = new ProcessStartInfo(qt, args);
            psi.WorkingDirectory = Root;
            psi.UseShellExecute = false;
            psi.EnvironmentVariables["XDG_CONFIG_HOME"] = Path.Combine(Root, "config");
            psi.EnvironmentVariables["XDG_DATA_HOME"] = Path.Combine(Root, "data");
            psi.EnvironmentVariables["XDG_STATE_HOME"] = Path.Combine(Root, "state");
            psi.EnvironmentVariables["XDG_CACHE_HOME"] = Path.Combine(Root, "cache");
            // Qt5 的 dll 就在 C:\nvim\bin 旁边，必须留在 PATH 上
            string path = Environment.GetEnvironmentVariable("PATH") ?? "";
            psi.EnvironmentVariables["PATH"] = Path.Combine(Root, "bin") + @";C:\nvim\bin;" + path;
            Process.Start(psi);
            Log("launched " + qt + " nvim=" + nvim);
        }
        catch (Exception e)
        {
            Log("launch failed: " + e.Message);
        }

        try
        {
            var fix = new ProcessStartInfo("powershell.exe",
                "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File \"" +
                Path.Combine(Root, @"scripts\gui-window-fix.ps1") + "\" nvim-qt");
            fix.UseShellExecute = false;
            fix.CreateNoWindow = true;
            Process.Start(fix);
        }
        catch { }
    }
}
