using System;
using System.Diagnostics;
using System.IO;
using System.Runtime.InteropServices;

// 任务栏 pin 与 HotKeyP 热键共用的 Neovide 入口。
// 2026-12-27：冷启动分支从 PowerShell 改成 C# 直做——原来
// neovidefocus.exe → powershell.exe（冷启动 ~150ms）→ 脚本 Add-Type（~184ms）→ 起 neovide，
// 实测点击到窗口 602–809ms；改为本文件内直接设环境变量起 neovide 后，实测 125–204ms。
static class NeovideFocus
{
    [DllImport("user32.dll")] static extern bool SetForegroundWindow(IntPtr h);
    [DllImport("user32.dll")] static extern bool ShowWindow(IntPtr h, int c);
    [DllImport("user32.dll")] static extern bool IsIconic(IntPtr h);
    [DllImport("user32.dll")] static extern bool BringWindowToTop(IntPtr h);
    [DllImport("user32.dll")] static extern void keybd_event(byte vk, byte scan, uint flags, IntPtr extra);
    [DllImport("user32.dll")] static extern bool SetProcessDPIAware();

    const string Root = @"D:\neovim";
    static readonly string LogPath = Path.Combine(Root, @"run\focus-neovide.log");

    static void Log(string msg)
    {
        try
        {
            File.AppendAllText(LogPath, DateTime.Now.ToString("HH:mm:ss.fff") + " " + msg + Environment.NewLine);
        }
        catch { }
    }

    [STAThread]
    static void Main()
    {
        SetProcessDPIAware();

        // 快路径：已有 neovide 窗口 -> 只聚焦，不起新进程
        foreach (var p in Process.GetProcessesByName("neovide"))
        {
            IntPtr h = p.MainWindowHandle;
            if (h == IntPtr.Zero) continue;
            if (IsIconic(h)) ShowWindow(h, 9);      // SW_RESTORE
            BringWindowToTop(h);
            // 合成一次 ALT 抬起前台锁定，否则 SetForegroundWindow 可能被拒
            keybd_event(0x12, 0, 0, IntPtr.Zero);
            keybd_event(0x12, 0, 2, IntPtr.Zero);
            SetForegroundWindow(h);
            Log("focused pid=" + p.Id);
            return;
        }

        // 冷启动：先跑一次输入法脚本检查（不等待，vbs 自身 15ms 级）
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

        // 内核路径优先读环境变量 NEOVIM_BIN，缺省回落部署默认
        string nvim = Environment.GetEnvironmentVariable("NEOVIM_BIN");
        if (string.IsNullOrEmpty(nvim) || !File.Exists(nvim)) nvim = Path.Combine(Root, @"bin\nvim.exe");

        try
        {
            var psi = new ProcessStartInfo(Path.Combine(Root, @"neovide\neovide.exe"));
            psi.Arguments = "--no-multigrid --neovim-bin \"" + nvim + "\"";
            psi.WorkingDirectory = Path.Combine(Root, "run");
            psi.UseShellExecute = false;
            // 环境变量只给子进程，不污染系统级设置
            psi.EnvironmentVariables["XDG_CONFIG_HOME"] = Path.Combine(Root, "config");
            psi.EnvironmentVariables["XDG_DATA_HOME"] = Path.Combine(Root, "data");
            psi.EnvironmentVariables["XDG_STATE_HOME"] = Path.Combine(Root, "state");
            psi.EnvironmentVariables["XDG_CACHE_HOME"] = Path.Combine(Root, "cache");
            psi.EnvironmentVariables["XDG_RUNTIME_DIR"] = Path.Combine(Root, "run");
            psi.EnvironmentVariables["NEOVIDE_NO_MULTIGRID"] = "1";
            string path = Environment.GetEnvironmentVariable("PATH") ?? "";
            psi.EnvironmentVariables["PATH"] = Path.Combine(Root, "bin") + ";" + path;
            Process.Start(psi);
            Log("launched neovide.exe");
        }
        catch (Exception e)
        {
            Log("launch failed: " + e.Message);
        }

        // 窗口若跑到屏幕外由后台补救（正常情况自己就退出）
        try
        {
            var fix = new ProcessStartInfo("powershell.exe",
                "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File \"" +
                Path.Combine(Root, @"scripts\gui-window-fix.ps1") + "\" neovide");
            fix.UseShellExecute = false;
            fix.CreateNoWindow = true;
            Process.Start(fix);
        }
        catch { }
    }
}
