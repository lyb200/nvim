using System;
using System.Diagnostics;
using System.IO;
using System.Runtime.InteropServices;
using System.Text;

// 任务栏 pin 与 HotKeyP 热键共用的 Neovide 入口。
// 2026-12-27：冷启动分支从 PowerShell 改成 C# 直做——原来
// neovidefocus.exe → powershell.exe（冷启动 ~150ms）→ 脚本 Add-Type（~184ms）→ 起 neovide，
// 实测点击到窗口 602–809ms；改为本文件内直接设环境变量起 neovide 后，实测 125–204ms。
//
// 2027-01-01：修「Neovide 最小化后热键/入口点不动它」。
// 根因：winit 给每个线程建了一个顶层窗口 "Winit Thread Event Target"（无标题、始终可见、无所有者），
// 而 Process.MainWindowHandle 取的是"该进程第一个可见且无所有者的顶层窗口"。窗口正常在桌面时
// 真窗口排在前面，取到的是真窗口；一旦真窗口被最小化，它掉到 Z 序末尾，取到的就变成那个
// 事件窗口 —— 于是 IsIconic 恒为 false，既不还原也不置前，表现为「最小化后按热键没反应」。
// 现在改为自己枚举该进程的顶层窗口，跳过 Winit 事件窗口与 IME 窗口，只认带标题的真窗口。
static class NeovideFocus
{
    [DllImport("user32.dll")] static extern bool SetForegroundWindow(IntPtr h);
    [DllImport("user32.dll")] static extern bool ShowWindow(IntPtr h, int c);
    [DllImport("user32.dll")] static extern bool IsIconic(IntPtr h);
    [DllImport("user32.dll")] static extern bool BringWindowToTop(IntPtr h);
    [DllImport("user32.dll")] static extern void SwitchToThisWindow(IntPtr h, bool alt);
    [DllImport("user32.dll")] static extern void keybd_event(byte vk, byte scan, uint flags, IntPtr extra);
    [DllImport("user32.dll")] static extern bool SetProcessDPIAware();
    [DllImport("user32.dll")] static extern bool EnumWindows(EnumProc cb, IntPtr l);
    [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
    [DllImport("user32.dll")] static extern int GetWindowLong(IntPtr h, int i);
    [DllImport("user32.dll")] static extern IntPtr GetWindow(IntPtr h, uint cmd);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetWindowTextW(IntPtr h, StringBuilder s, int n);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetClassNameW(IntPtr h, StringBuilder s, int n);

    delegate bool EnumProc(IntPtr h, IntPtr l);

    const string Root = @"D:\neovim";
    static readonly string LogPath = Path.Combine(Root, @"run\focus-neovide.log");

    const int GWL_STYLE = -16;
    const int WS_CAPTION = 0x00C00000;
    const uint GW_OWNER = 4;
    const int SW_MINIMIZE = 6;
    const int SW_RESTORE = 9;

    // 真窗口判定：有标题、带标题栏、无所有者、不是 winit 的内部窗口
    static IntPtr FindRealWindow(int pid, out string title, out bool iconic)
    {
        IntPtr found = IntPtr.Zero;
        string foundTitle = "";
        bool foundIconic = false;

        EnumWindows((h, l) =>
        {
            uint p; GetWindowThreadProcessId(h, out p);
            if (p != (uint)pid) return true;
            if (GetWindow(h, GW_OWNER) != IntPtr.Zero) return true;

            var cls = new StringBuilder(256);
            GetClassNameW(h, cls, 256);
            if (cls.ToString() == "Winit Thread Event Target") return true;
            if (cls.ToString().EndsWith("IME")) return true;

            var sb = new StringBuilder(512);
            int len = GetWindowTextW(h, sb, 512);
            if (len <= 0) return true;
            if ((GetWindowLong(h, GWL_STYLE) & WS_CAPTION) == 0) return true;

            // 先遇到已还原的就优先用；都最小化则取第一个
            if (found == IntPtr.Zero || (foundIconic && !IsIconic(h)))
            {
                found = h;
                foundTitle = sb.ToString();
                foundIconic = IsIconic(h);
            }
            return true;
        }, IntPtr.Zero);

        title = foundTitle;
        iconic = foundIconic;
        return found;
    }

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
            string title;
            bool iconic;
            IntPtr h = FindRealWindow(p.Id, out title, out iconic);
            if (h == IntPtr.Zero) continue;

            if (iconic) ShowWindow(h, SW_RESTORE);
            else ShowWindow(h, 5);              // SW_SHOW：藏在托盘/被遮挡时也能拉出来

            BringWindowToTop(h);
            // 合成一次 ALT 抬起前台锁定，否则 SetForegroundWindow 可能被拒
            keybd_event(0x12, 0, 0, IntPtr.Zero);
            keybd_event(0x12, 0, 2, IntPtr.Zero);

            if (!SetForegroundWindow(h))
            {
                Log("SetForegroundWindow 被拒，改用 SwitchToThisWindow");
                SwitchToThisWindow(h, true);
            }

            Log("focused pid=" + p.Id + " hwnd=" + h + " iconic=" + iconic + " title=" + title);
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
