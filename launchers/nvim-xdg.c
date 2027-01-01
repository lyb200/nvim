/*
 * nvim-xdg.exe —— 只做一件事：把新版 XDG 变量设进自己的环境，然后把
 * D:\neovim\bin\nvim.exe 原样带参数启起来并等它结束。
 *
 * 为什么要它：Neovide 支持 --neovim-bin 指定内核程序，但它的子进程只继承
 * Neovide 自己的环境；而新版配置要靠 XDG_* 指向 D:\neovim。把注入动作放进
 * 这个独立可执行文件，就能让任务栏固定项直接指向 neovide.exe 本体（固定项
 * 与窗口同一个 exe 路径，任务栏才会合并成一个按钮，不再出现四个图标）。
 *
 * 用法：neovide.exe --neovim-bin D:\neovim\launchers\nvim-xdg.exe
 */
#include <windows.h>

static WCHAR *rest_args(void) {
    WCHAR *c = GetCommandLineW();
    WCHAR *p = c;
    if (*p == L'"') {
        p++;
        while (*p && *p != L'"') p++;
        if (*p) p++;
    } else {
        while (*p && *p != L' ' && *p != L'\t') p++;
    }
    while (*p == L' ' || *p == L'\t') p++;
    return p;
}

int main(void) {
    SetEnvironmentVariableW(L"XDG_CONFIG_HOME", L"D:\\neovim\\config");
    SetEnvironmentVariableW(L"XDG_DATA_HOME",   L"D:\\neovim\\data");
    SetEnvironmentVariableW(L"XDG_STATE_HOME",  L"D:\\neovim\\state");
    SetEnvironmentVariableW(L"XDG_CACHE_HOME",  L"D:\\neovim\\cache");
    SetEnvironmentVariableW(L"XDG_RUNTIME_DIR", L"D:\\neovim\\run");

    const WCHAR *exe = L"D:\\neovim\\bin\\nvim.exe";
    WCHAR *rest = rest_args();
    size_t need = (wcslen(exe) + wcslen(rest) + 8) * sizeof(WCHAR);
    WCHAR *cmd = (WCHAR *)HeapAlloc(GetProcessHeap(), HEAP_ZERO_MEMORY, need);
    if (!cmd) return 3;
    lstrcpyW(cmd, L"\"");
    lstrcatW(cmd, exe);
    lstrcatW(cmd, L"\" ");
    lstrcatW(cmd, rest);

    STARTUPINFOW si;
    PROCESS_INFORMATION pi;
    ZeroMemory(&si, sizeof(si));
    si.cb = sizeof(si);
    ZeroMemory(&pi, sizeof(pi));

    if (!CreateProcessW(NULL, cmd, NULL, NULL, TRUE, 0, NULL, NULL, &si, &pi)) {
        MessageBoxW(NULL, L"无法启动 D:\\neovim\\bin\\nvim.exe", L"nvim-xdg", MB_ICONERROR);
        return 2;
    }

    /* 让内核挂在作业对象上：本进程若被较强硬地结束（Neovide 关窗杀子进程），
       作业句柄随进程消失而关闭，内核一并被终结，不留孤儿进程。 */
    HANDLE job = CreateJobObjectW(NULL, NULL);
    if (job) {
        JOBOBJECT_EXTENDED_LIMIT_INFORMATION li;
        ZeroMemory(&li, sizeof(li));
        li.BasicLimitInformation.LimitFlags = JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE;
        SetInformationJobObject(job, JobObjectExtendedLimitInformation, &li, sizeof(li));
        AssignProcessToJobObject(job, pi.hProcess);
    }

    WaitForSingleObject(pi.hProcess, INFINITE);
    DWORD code = 0;
    GetExitCodeProcess(pi.hProcess, &code);
    if (job) CloseHandle(job);
    CloseHandle(pi.hThread);
    CloseHandle(pi.hProcess);
    return (int)code;
}
