using System;
using System.Diagnostics;
using System.IO;
using System.Runtime.InteropServices;

// 原型：把"冷启动分支"整段放进 C#，不再经 powershell + Add-Type。
// 仅用于对比计时，不替换现有启动器。
static class NeovideFast
{
    [DllImport("user32.dll")] static extern bool SetForegroundWindow(IntPtr h);
    [DllImport("user32.dll")] static extern bool ShowWindow(IntPtr h, int c);
    [DllImport("user32.dll")] static extern bool IsIconic(IntPtr h);
    [DllImport("user32.dll")] static extern bool BringWindowToTop(IntPtr h);
    [DllImport("user32.dll")] static extern void keybd_event(byte vk, byte scan, uint flags, IntPtr extra);

    [STAThread]
    static void Main()
    {
        string root = @"D:\neovim";

        // 1) 已有窗口 -> 只聚焦
        foreach (var p in Process.GetProcessesByName("neovide"))
        {
            IntPtr h = p.MainWindowHandle;
            if (h == IntPtr.Zero) continue;
            if (IsIconic(h)) ShowWindow(h, 9);
            BringWindowToTop(h);
            keybd_event(0x12, 0, 0, IntPtr.Zero);
            keybd_event(0x12, 0, 2, IntPtr.Zero);
            SetForegroundWindow(h);
            return;
        }

        // 2) 冷启动：输入法脚本检查（不等待，15ms 级任务）
        try
        {
            var vbs = new ProcessStartInfo("wscript.exe", "//nologo //B \"" + Path.Combine(root, @"scripts\ime-check.vbs") + "\"");
            vbs.UseShellExecute = false;
            vbs.CreateNoWindow = true;
            Process.Start(vbs);
        }
        catch { }

        // 3) 直接起 neovide，环境变量随子进程给
        string nvim = Environment.GetEnvironmentVariable("NEOVIM_BIN");
        if (string.IsNullOrEmpty(nvim) || !File.Exists(nvim)) nvim = Path.Combine(root, @"bin\nvim.exe");

        var psi = new ProcessStartInfo(Path.Combine(root, @"neovide\neovide.exe"));
        psi.Arguments = "--no-multigrid --neovim-bin \"" + nvim + "\"";
        psi.WorkingDirectory = Path.Combine(root, "run");
        psi.UseShellExecute = false;
        psi.EnvironmentVariables["XDG_CONFIG_HOME"] = Path.Combine(root, "config");
        psi.EnvironmentVariables["XDG_DATA_HOME"] = Path.Combine(root, "data");
        psi.EnvironmentVariables["XDG_STATE_HOME"] = Path.Combine(root, "state");
        psi.EnvironmentVariables["XDG_CACHE_HOME"] = Path.Combine(root, "cache");
        psi.EnvironmentVariables["XDG_RUNTIME_DIR"] = Path.Combine(root, "run");
        psi.EnvironmentVariables["NEOVIDE_NO_MULTIGRID"] = "1";
        string path = Environment.GetEnvironmentVariable("PATH") ?? "";
        psi.EnvironmentVariables["PATH"] = Path.Combine(root, "bin") + ";" + path;
        Process.Start(psi);

        // 4) 屏幕外窗口补救（后台，不阻塞）
        try
        {
            var fix = new ProcessStartInfo("powershell.exe",
                "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File \"" + Path.Combine(root, @"scripts\gui-window-fix.ps1") + "\" neovide");
            fix.UseShellExecute = false;
            fix.CreateNoWindow = true;
            Process.Start(fix);
        }
        catch { }
    }
}
