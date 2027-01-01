/* 任务栏 pin 与 HotKeyP Win+N / Win+Space 共用的无参数 Neovide 入口（C 实现）。
 * 语义对齐 build/neovidefocus.cs，并补齐第三态：
 *   真窗口已在前台且未最小化 -> ShowWindow(SW_MINIMIZE)，与 Win+B 的三态切换一致。
 * 冷启动分支保持原逻辑：ime-check.vbs、XDG 五变量、NEOVIDE_NO_MULTIGRID、PATH 前置、
 * --no-multigrid --neovim-bin、gui-window-fix.ps1。
 */
#include <windows.h>
#include <tlhelp32.h>
#include <stdio.h>
#include <stdlib.h>
#include <wchar.h>

static const wchar_t *LOG_PATH = L"D:\\neovim\\run\\focus-neovide.log";

static void append_utf8(FILE *f, const wchar_t *s) {
    int n = WideCharToMultiByte(CP_UTF8, 0, s, -1, NULL, 0, NULL, NULL);
    if (n <= 1) return;
    char *buf = (char *)malloc((size_t)n);
    if (!buf) return;
    WideCharToMultiByte(CP_UTF8, 0, s, -1, buf, n, NULL, NULL);
    fputs(buf, f);
    free(buf);
}

static void log_line(const wchar_t *msg) {
    FILE *f = _wfopen(LOG_PATH, L"ab");
    if (!f) return;
    SYSTEMTIME st;
    GetLocalTime(&st);
    fprintf(f, "%02d:%02d:%02d.%03d ", st.wHour, st.wMinute, st.wSecond, st.wMilliseconds);
    append_utf8(f, msg);
    fwrite("\r\n", 1, 2, f);
    fclose(f);
}

typedef struct {
    DWORD pid;
    HWND found;
    wchar_t title[512];
    BOOL iconic;
} WinCtx;

static BOOL CALLBACK enum_cb(HWND h, LPARAM lp) {
    WinCtx *c = (WinCtx *)lp;
    DWORD p = 0;
    GetWindowThreadProcessId(h, &p);
    if (p != c->pid) return TRUE;
    if (GetWindow(h, GW_OWNER) != NULL) return TRUE;

    wchar_t cls[256] = {0};
    GetClassNameW(h, cls, 256);
    if (wcscmp(cls, L"Winit Thread Event Target") == 0) return TRUE;
    size_t cl = wcslen(cls);
    if (cl >= 3 && _wcsicmp(cls + cl - 3, L"IME") == 0) return TRUE;

    wchar_t title[512] = {0};
    if (GetWindowTextW(h, title, 512) <= 0) return TRUE;
    if ((GetWindowLongW(h, GWL_STYLE) & WS_CAPTION) == 0) return TRUE;

    BOOL ic = IsIconic(h);
    if (c->found == NULL || (c->iconic && !ic)) {
        c->found = h;
        wcsncpy(c->title, title, 511);
        c->title[511] = 0;
        c->iconic = ic;
    }
    return TRUE;
}

static WinCtx find_real_window(DWORD pid) {
    WinCtx c;
    ZeroMemory(&c, sizeof(c));
    c.pid = pid;
    EnumWindows(enum_cb, (LPARAM)&c);
    return c;
}

int WINAPI wWinMain(HINSTANCE hInst, HINSTANCE hPrev, PWSTR lpCmdLine, int nCmdShow) {
    (void)hInst; (void)hPrev; (void)lpCmdLine; (void)nCmdShow;

    /* 快路径：已有 Neovide 真窗口 -> 三态切换 */
    HANDLE snap = CreateToolhelp32Snapshot(TH32CS_SNAPPROCESS, 0);
    if (snap != INVALID_HANDLE_VALUE) {
        PROCESSENTRY32W pe;
        pe.dwSize = sizeof(pe);
        if (Process32FirstW(snap, &pe)) {
            do {
                if (_wcsicmp(pe.szExeFile, L"neovide.exe") != 0) continue;
                WinCtx c = find_real_window(pe.th32ProcessID);
                if (c.found == NULL) continue;

                wchar_t msg[1024];
                HWND fg = GetForegroundWindow();
                if (fg == c.found && !c.iconic) {
                    ShowWindow(c.found, SW_MINIMIZE);
                    swprintf(msg, 1024, L"minimized pid=%lu hwnd=%lu title=%s",
                             (unsigned long)c.pid, (unsigned long)(size_t)c.found, c.title);
                    log_line(msg);
                } else {
                    if (c.iconic) ShowWindow(c.found, SW_RESTORE);
                    else ShowWindow(c.found, SW_SHOW);
                    BringWindowToTop(c.found);
                    keybd_event(VK_MENU, 0, 0, 0);
                    keybd_event(VK_MENU, 0, KEYEVENTF_KEYUP, 0);
                    if (!SetForegroundWindow(c.found)) SwitchToThisWindow(c.found, TRUE);
                    swprintf(msg, 1024, L"focused pid=%lu hwnd=%lu iconic=%d title=%s",
                             (unsigned long)c.pid, (unsigned long)(size_t)c.found, (int)c.iconic, c.title);
                    log_line(msg);
                }
                CloseHandle(snap);
                return 0;
            } while (Process32NextW(snap, &pe));
        }
        CloseHandle(snap);
    }

    /* 冷启动：输入法自检（不等待） */
    {
        wchar_t vbs[1024];
        swprintf(vbs, 1024, L"\"D:\\neovim\\scripts\\ime-check.vbs\"");
        STARTUPINFOW si; PROCESS_INFORMATION pi;
        ZeroMemory(&si, sizeof(si)); ZeroMemory(&pi, sizeof(pi));
        si.cb = sizeof(si);
        wchar_t cmd[2048];
        swprintf(cmd, 2048, L"wscript.exe //nologo //B %s", vbs);
        CreateProcessW(L"wscript.exe", cmd, NULL, NULL, FALSE, CREATE_NO_WINDOW, NULL, NULL, &si, &pi);
        if (pi.hProcess) CloseHandle(pi.hProcess);
        if (pi.hThread) CloseHandle(pi.hThread);
    }

    /* 环境变量仅作用于本进程及其子进程 */
    SetEnvironmentVariableW(L"XDG_CONFIG_HOME", L"D:\\neovim\\config");
    SetEnvironmentVariableW(L"XDG_DATA_HOME", L"D:\\neovim\\data");
    SetEnvironmentVariableW(L"XDG_STATE_HOME", L"D:\\neovim\\state");
    SetEnvironmentVariableW(L"XDG_CACHE_HOME", L"D:\\neovim\\cache");
    SetEnvironmentVariableW(L"XDG_RUNTIME_DIR", L"D:\\neovim\\run");
    SetEnvironmentVariableW(L"NEOVIDE_NO_MULTIGRID", L"1");

    wchar_t nvim[MAX_PATH] = {0};
    DWORD n = GetEnvironmentVariableW(L"NEOVIM_BIN", nvim, MAX_PATH);
    if (n == 0 || n >= MAX_PATH || GetFileAttributesW(nvim) == INVALID_FILE_ATTRIBUTES)
        wcscpy(nvim, L"D:\\neovim\\bin\\nvim.exe");

    wchar_t oldpath[32768] = {0};
    GetEnvironmentVariableW(L"PATH", oldpath, 32768);
    wchar_t *newpath = (wchar_t *)malloc((32768 + 64) * sizeof(wchar_t));
    if (newpath) {
        swprintf(newpath, 32768 + 64, L"D:\\neovim\\bin;%s", oldpath);
        SetEnvironmentVariableW(L"PATH", newpath);
        free(newpath);
    }

    wchar_t cmdline[4096];
    swprintf(cmdline, 4096,
             L"\"D:\\neovim\\neovide\\neovide.exe\" --no-multigrid --neovim-bin \"%s\"", nvim);
    STARTUPINFOW si; PROCESS_INFORMATION pi;
    ZeroMemory(&si, sizeof(si)); ZeroMemory(&pi, sizeof(pi));
    si.cb = sizeof(si);
    BOOL ok = CreateProcessW(L"D:\\neovim\\neovide\\neovide.exe", cmdline,
                             NULL, NULL, FALSE, 0, NULL, L"D:\\neovim\\run", &si, &pi);
    if (ok) {
        log_line(L"launched neovide.exe");
        CloseHandle(pi.hProcess);
        CloseHandle(pi.hThread);
    } else {
        wchar_t msg[512];
        swprintf(msg, 512, L"launch failed: %lu", (unsigned long)GetLastError());
        log_line(msg);
    }

    /* 窗口跑到屏幕外时由后台补救 */
    {
        STARTUPINFOW si2; PROCESS_INFORMATION pi2;
        ZeroMemory(&si2, sizeof(si2)); ZeroMemory(&pi2, sizeof(pi2));
        si2.cb = sizeof(si2);
        wchar_t c2[2048];
        swprintf(c2, 2048,
                 L"powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File \"D:\\neovim\\scripts\\gui-window-fix.ps1\" neovide");
        CreateProcessW(L"powershell.exe", c2, NULL, NULL, FALSE, CREATE_NO_WINDOW,
                       NULL, NULL, &si2, &pi2);
        if (pi2.hProcess) CloseHandle(pi2.hProcess);
        if (pi2.hThread) CloseHandle(pi2.hThread);
    }
    return 0;
}
