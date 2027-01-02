#Requires AutoHotkey v2.0
#SingleInstance Force
SendMode "Input"

; =====================================================================
; 豆包输入法 + Neovide 的配套脚本
;
;   一、新开的 Neovide 窗口自动切成豆包「英文态」；
;      之后你在窗口里手动切成中文，脚本不会再抢回来。每个窗口的状态记在
;      ime-state.ini，同一窗口切走再回来保持原样。
;   二、敲字母时顺手"看一眼"豆包有没有弹候选框，用来校准脚本记的中英态
;   三、双击 Esc —— 手动切换中英文
;   四、Neovide 窗口内按 Ctrl+L —— 改发右方向键
;
; 文件：D:\neovim\launchers\输入法.ahk
; 启动：启动文件夹里的「输入法.lnk」
;
; 【为什么不用英文键盘布局 0409】
;   切成 0409 会把整个输入语言换掉，任务栏显示 ENG，中文彻底打不出来。
;   现在布局始终保持 中文(简体) 0804，只动豆包自己的中英态，
;   编辑器里想打中文按一下 Shift 就行。
;
; 【为什么光靠"记账"不可靠，要多一步校准】
;   豆包是纯 TSF 输入法，系统接口拿不到它的中英态，实测过四种办法全部无效：
;     1) ImmSetOpenStatus / ImmGetContext —— 对豆包返回 0，无效
;     2) 任务栏图标名 —— 中文态和英文态都叫"单击右键打开豆包输入法设置"，看不出
;     3) 注册表和 config.json —— 只存偏好，不存当前中英态
;     4) 布局往返 0804→0409→0804、切走搜狗再切回 —— 豆包不会重置，英文进去英文出来
;   所以脚本原来只能自己记一个布尔值，一旦记反（比如在 Chromium 窗口里按 Shift
;   豆包根本没反应但脚本照样记了一笔，或者 Shift+点击选文字被当成一次切换），
;   就会全盘反过来：该中文时给英文，该英文时给中文。
;
;   现在加了一步「观察校准」：你敲字母时，如果豆包弹了候选框，说明当时是中文；
;   没弹，说明是英文。这个判断不需要发任何按键、不改你打的字，只是看一眼窗口在不在。
;   每次"新的一串"输入开始时看一次，脚本记的状态就被真实情况纠正回来。
;   代价是它只在你真正打字时才校准，所以下面第二条还留了手动兜底。
;
; 【其它注意】
;   * 判定"是编辑器"靠进程名：neovide.exe、nvim-qt.exe。
;     （2027-01-01 上午随新版 qt 退役移除过 nvim-qt.exe，同日 21:10 恢复：
;     C:\nvim\bin\nvim-qt.exe 仍是旧版 0.9 nvim 的 GUI 入口，不再自动切英文态
;     会导致首页 f/p/r/t 等字母键被中文输入法预编辑吞掉。原文备份在
;     state\backup\20270101-1055\qt-retire\launchers\）
;     在 Windows Terminal 里跑 nvim 不适用，需要的话把进程名加进 EditorApps。
;   * Chromium 内核程序（豆包客户端、Edge 等）里豆包显示"已禁用输入法"，
;     那种窗口里发 Shift 无效，相关逻辑会跳过。
;   * 本机装了豆包和搜狗两个输入法，Ctrl+Shift 在两者之间切换。
;     本脚本只认"当前输入法的中英态"，切到搜狗时按 Shift 切的是搜狗自己的中英，
;     校准看到的候选框也可能是搜狗的，属于同一套逻辑，通常不影响使用。
;   * 万一中英态反了：在编辑器外双击一次 Esc 就能拨回来。
; =====================================================================


; ------------------------- 可调参数 -------------------------
; 是否启用"进编辑器自动英文"（false = 关掉这一项）
AutoEnglishInEditor := true

; 判定为"编辑器"的进程名，可自行增删
EditorApps := ["neovide.exe", "nvim-qt.exe"]

; 中英切换键的按住时长（毫秒）。豆包对瞬时按下抬起有时不认，要按住几十毫秒
SwitchHoldMs := 60

; 两次 Esc 的间隔小于这个毫秒数，才算"双击"
DoubleTapMs := 300

; 检测窗口切换的间隔（毫秒）
PollMs := 250

; 窗口切换后等多久再动中英态（等输入法把焦点交过去）
ToggleDelay := 350

; 敲下字母后等多久去看候选框（毫秒）
AnchorDelay := 180

; 距上一次敲字母超过这么久（毫秒），才算"新的一串"，才做一次校准
BurstGapMs := 700

; 是否写调试日志（排查问题时打开，看 D:\neovim\run\输入法脚本.log）
EnableLog := true
LogFile := "D:\neovim\run\输入法脚本.log"

; 每个编辑器进程上一次已知的中英态，写在这里，重启脚本也记得
StateFile := "D:\neovim\state\ime-state.ini"
; -----------------------------------------------------------

Log(msg) {
    global EnableLog, LogFile
    if (!EnableLog)
        return
    ; 超过 1MB 就先清空：校准会每分钟写好几条，不清会一直长
    try {
        if (FileExist(LogFile) && FileGetSize(LogFile) > 1048576)
            FileDelete(LogFile)
    }
    try FileAppend(FormatTime(A_Now, "MM-dd HH:mm:ss") "  " msg "`n", LogFile, "UTF-8")
}

; 【为什么要有心跳】这个脚本在本机曾经多次"无声消失"：进程没了、日志也没留下任何
; 报错，看上去像被外部结束。为了至少能看出是哪一刻没的，每 5 分钟写一条心跳；
; 日志里两个心跳之间断了很久，就说明中途被杀了，而不是自己退出的。
Log("==== 脚本启动 pid=" DllCall("GetCurrentProcessId") " ====")
SetTimer(Heartbeat, 300000)

Heartbeat() {
    Log("心跳")
}

; 真出了未捕获异常，把内容写日志再让 AHK 弹它默认的窗口，
; 这样事后能查，不会只剩一句"进程不见了"。
OnError(LogError)

LogError(err, mode) {
    Log("!! 异常 [" mode "] " err.Message " @ " err.File ":" err.Line)
    return false          ; false = 继续交给默认处理（弹窗）
}


; 豆包输入法的配置里 defaultChinese 已改为 false，也就是开机后默认就是「英文态」。
; 所以这里初始就按"英文"打算；ModeKnown=false 表示还没被实际按键核实过。
; 没核实之前脚本不会发任何 Shift，避免一按就把英文拨成中文。
EnglishMode := true
ModeKnown := false

; 每个编辑器进程各自记住上次的中英态（zh / en），重启后仍有效
EditorState := Map()
LoadState()

LoadState() {
    global EditorState, StateFile
    try {
        Loop Read, StateFile {
            if (RegExMatch(A_LoopReadLine, "^([\w.-]+\.exe(?::\d+)?)\s*=\s*(zh|en)\s*$", &m))
                EditorState[m[1]] := m[2]
        }
    }
}

SaveState() {
    global EditorState, StateFile
    s := ""
    for k, v in EditorState {
        ; 窗口已经关掉的条目一律丢掉：窗口句柄会被系统回收再分配给新窗口，
        ; 留着这条记录，新窗口就会因为它"已经见过"而跳过自动切英文。
        ; 用 WinExist 校验句柄是否还活着，比只看进程名可靠。
        if (!RegExMatch(k, ":(\d+)$", &m) || WinExist("ahk_id " m[1]) = 0)
            continue
        s .= k "=" v "`n"
    }
    try FileDelete(StateFile)
    try FileAppend(s, StateFile, "UTF-8")
}

; 当前前台窗口若是编辑器，返回它的进程名；否则返回空串
ActiveEditorExe() {
    global EditorApps
    for name in EditorApps {
        if WinActive("ahk_exe " name)
            return name
    }
    return ""
}

; 记忆的键：进程名 + 窗口句柄。
; 用窗口而不是进程，是为了让"新开一个编辑器窗口"重新走一次"确保英文"，
; 而同一个窗口切走再回来时按记忆直接跳过，不反复按 Shift。
EditorKey() {
    exe := ActiveEditorExe()
    if (exe = "")
        return ""
    return exe ":" WinExist("A")
}

; 把"现在实际是什么中英态"写进记忆
RememberNow() {
    global EnglishMode, EditorState
    key := EditorKey()
    if (key = "")
        return
    want := EnglishMode ? "en" : "zh"
    if (EditorState.Has(key) && EditorState[key] = want)
        return
    EditorState[key] := want
    SaveState()
    Log("记忆：" key " = " want)
}

inEditor := false
lastWin := 0
lastLetterTick := 0
probeWin := 0
SelfSend := false          ; 自己发的 Shift，不让下面"只按 Shift"那段重复记账


; ============ 一、进 / 出编辑器自动切换 ============
if (AutoEnglishInEditor)
    SetTimer(WatchEditor, PollMs)

WatchEditor() {
    global inEditor, lastWin, ToggleDelay

    hwnd := WinExist("A")
    if (hwnd = lastWin)              ; 窗口没变，什么都不做
        return
    lastWin := hwnd
    was := inEditor
    inEditor := IsEditorActive()
    ; 只在"进/出编辑器"真正变化时记一笔，别把每次焦点切换都写进日志
    if (inEditor != was)
        Log("窗口切换 -> " (inEditor ? "编辑器" : "非编辑器"))
    SetTimer(SyncMode, -ToggleDelay) ; 等输入法接管新窗口后再切
}

; 新窗口第一次出现时确保是英文；已有记忆的窗口一律不动。
SyncMode() {
    global EnglishMode, ModeKnown, inEditor, AutoEnglishInEditor, EditorState

    if (!AutoEnglishInEditor)
        return

    if WinActive("ahk_class Chrome_WidgetWin_1") {
        Log("跳过：Chromium 窗口里豆包被禁用")
        return                        ; 这种窗口里豆包被禁用，发 Shift 无效，跳过
    }

    if (!inEditor) {
        Log("跳过：不在编辑器里，保持当前中英态")
        return                        ; 离开编辑器不改状态，尊重"默认英文态"
    }

    exe := ActiveEditorExe()
    if (exe = "")
        return
    key := exe ":" WinExist("A")

    ; 只有"第一次见到的窗口"才确保英文；之后这个窗口记成什么就是什么，
    ; 你手动切成中文准备打字，脚本不会再来抢。
    if (EditorState.Has(key)) {
        Log("跳过：" key " 已有记忆(" EditorState[key] ")")
        return
    }

    Log("新窗口 " key " → 首次进入，强制设为英文")
    ; 豆包/搜狗都是"按窗口"记中英态的，新窗口拿到的是默认中文，
    ; 所以只能在这里拨一次把它拉到英文 —— 这也是旧版一直好用、你习惯的行为。
    ; 记忆是"全局"的，代表不了这个新窗口的实际状态，不能拿它当"已经是英文"的依据。
    ; 已有记忆的窗口在上面就 return 了，所以同一个窗口不会被反复翻转。
    ApplyMode(true)
}

; 真的去拨一次，并把账记上
ApplyMode(want) {
    global EnglishMode, ModeKnown, SelfSend

    SelfSend := true
    TapSwitch()
    ; keybd_event 是异步投递：Shift 的 keyup 很可能在本函数跑完之后才到钩子。
    ; 若在这里立刻清 SelfSend，那次 keyup 会被 ~*LShift Up 当成"用户自己按的 Shift"
    ; 再翻转一次记账，把刚设好的英文又记成中文。所以延迟 150ms 再放开。
    SetTimer(ResetSelfSend, -150)
    EnglishMode := want
    ModeKnown := true
    Log("已发 Shift，现在是 " (want ? "英文" : "中文"))
    RememberNow()
}

ResetSelfSend() {
    global SelfSend
    SelfSend := false
}

; 按一下中英切换键（Shift）
TapSwitch() {
    global SwitchHoldMs
    ; 用 keybd_event 而不是 Send：豆包是纯 TSF 输入法，只认低层合成事件，
    ; SendInput 发出的 Shift 它不响应（实测同机对比：keybd_event 能切、Send 切不动）。
    DllCall("keybd_event", "UChar", 0xA0, "UChar", 0, "UInt", 0, "UPtr", 0)   ; LShift 按下
    Sleep(SwitchHoldMs)
    DllCall("keybd_event", "UChar", 0xA0, "UChar", 0, "UInt", 2, "UPtr", 0)   ; LShift 抬起
}

IsEditorActive() {
    global EditorApps
    for name in EditorApps {
        if WinActive("ahk_exe " name)
            return true
    }
    return false
}


; ============ 二、敲字母时校准中英态 ============
; 每敲一个字母，如果它是一串输入的开头，就等 AnchorDelay 毫秒看豆包有没有弹候选框。
; 有候选框 = 中文；没有 = 英文。只读窗口，不发按键，不改你打的字。
Loop 26 {
    key := Chr(96 + A_Index)          ; a ~ z
    Hotkey("~$" key, NoteLetter)
}

NoteLetter(*) {
    global lastLetterTick, AnchorDelay, BurstGapMs, probeWin

    now := A_TickCount
    if (now - lastLetterTick > BurstGapMs) {
        probeWin := WinExist("A")
        SetTimer(AnchorProbe, -AnchorDelay)
    }
    lastLetterTick := now
}

; 候选框探测：同时覆盖豆包（OimeDirectUIWindow）和搜狗（Sogou_TSF_UI / SoPY_UI / SoPY_Hint）。
; 只认"可见"的窗口 —— 这几类窗口平时都常驻但隐藏，隐藏时不算候选框。
HasCandidate() {
    static classes := ["OimeDirectUIWindow", "Sogou_TSF_UI", "SoPY_UI", "SoPY_Hint"]
    for cls in classes {
        ; 同一个类名可能在多个进程里各有一份，只取第一个会漏掉真正可见的那个，
        ; 所以要把同类窗口全部列出来逐个看。
        for h in WinGetList("ahk_class " cls) {
            if (h && DllCall("IsWindowVisible", "Ptr", h))
                return true
        }
    }
    return false
}

AnchorProbe() {
    global EnglishMode, ModeKnown, probeWin

    if (probeWin = 0)
        return
    if (WinExist("A") != probeWin)     ; 已经切窗口了，这次样本作废
        return
    ; 任何窗口都校准：这样才能把"离开编辑器前最后的中英文态"记下来，
    ; 下次进编辑器时才敢决定要不要拨 Shift。Chromium 例外 —— 那里豆包被禁用，
    ; 候选框不可信，维持上一次的状态不动。
    if WinActive("ahk_class Chrome_WidgetWin_1")
        return

    if HasCandidate() {
        EnglishMode := false           ; 有候选框，是中文
        ModeKnown := true
        Log("校准：看到候选框 -> 中文")
    } else {
        EnglishMode := true            ; 没候选框，是英文
        ModeKnown := true
        Log("校准：没有候选框 -> 英文")
    }
    RememberNow()
    probeWin := 0
}


; ============ 三、双击 Esc 归到英文态 ============
; ~ 表示不屏蔽 Esc 本身，Esc 照常传给当前程序（第一次按下就是普通的 Esc）。
; 双击只做一件事：确保中文变英文。已经是英文就不动 —— 所以连按多少次都还是英文，
; 不会像以前那样"再按一次又翻回中文"。

lastEsc := 0

~Esc:: {
    global lastEsc, DoubleTapMs, EnglishMode, ModeKnown
    ; 单击 Esc 退出插入模式后，如果记忆里还是中文，立刻切回英文。
    ; 理由：normal 模式下 \ 会被中文输入法换成 、，后面的字母会被吞进拼音，
    ; 于是 \s、\w、\g 这些前缀快捷键全部失效。切英文后这些键才正常。
    if (ModeKnown && !EnglishMode) {
        Log("单击 Esc：记忆为中文，切回英文")
        ApplyMode(true)
        lastEsc := 0
        return
    }
    ; 记忆不明时用双击兜底：候选框在说明是中文，切之；不在当英文，不动。
    if (A_TickCount - lastEsc < DoubleTapMs) {
        lastEsc := 0               ; 触发后清零，避免连按三次又触发一次
        if (ModeKnown) {
            Log("双击 Esc：已经是英文，不发切换键")
            return
        }
        if (!HasCandidate()) {
            Log("双击 Esc：没有候选框，按英文处理")
            return
        }
        ApplyMode(true)
    } else {
        lastEsc := A_TickCount
    }
}


; ============ 四、只按 Shift（不带别的键）时同步记账 ============
; 你自己按一下单独的 Shift，输入法会切中英，脚本跟着记一笔，免得下次判断反。
; 判断依据：抬起 Shift 时，最后一个按下的键还是左 Shift，说明中间没敲别的键。
; 带 Ctrl / Alt 的组合键不算（Ctrl+Shift 是切输入法）。

~*LShift Up:: {
    global EnglishMode, ModeKnown, SelfSend
    if (SelfSend)
        return
    if (GetKeyState("Ctrl", "P") || GetKeyState("Alt", "P"))
        return
    if (A_PriorKey = "LShift") {
        EnglishMode := !EnglishMode
        ModeKnown := true
        RememberNow()
    }
}


; ============ 五、Neovide / nvim-qt 里的 Ctrl+L ============
; 部分图形前端（Neovide、nvim-qt）在 Windows 上会把 Ctrl+L 解码成回车 0x0D 送给 Neovim，
; 于是 Neovim 收到的是 <CR>，任何 <C-l> 映射都失效。
; 这里在编辑器窗口内把 Ctrl+L 拦下，直接发一个右方向键。
; 代价：普通模式下 Ctrl+L 的"重绘屏幕"也会变成右移。
; 其它程序（记事本、浏览器等）里 Ctrl+L 保持原样。

#HotIf WinActive("ahk_exe neovide.exe") || WinActive("ahk_exe nvim-qt.exe")
^l:: Send("{Right}")
#HotIf


; ============ 六、Win+J 切换程序（自己遍历窗口）============
; 不再借系统的 Alt+Tab：那条路在这台机器上走不通 —— 合成出来的 Alt 按下状态
; 撑不住系统的切换器，每次都是「按下就抬起」，所以只能在前两个窗口之间来回。
;
; 改为自己维护一份窗口清单：
;   · 按一次 Win+J：切到"上一次用的那个窗口"，再按一次回来
;   · 等价于 Alt+Tab 只按一下的效果，但没有系统切换器的缩略图，也没有残影
;   · 要跳到第三个、第四个窗口，用系统 Alt+Tab（按住 Alt 连续按 Tab）

#j:: FocusLastWindow()

FocusLastWindow()
{
    cur := WinExist("A")
    for hwnd in WinGetList()
    {
        ; WinGetList 是 Z 序（前台排最前），跳过当前窗口后第一个就是上一次用的
        if (hwnd = cur)
            continue
        try
        {
            if !DllCall("IsWindowVisible", "Ptr", hwnd)
                continue
            if (hwnd = DllCall("GetShellWindow", "Ptr"))
                continue
            if (WinGetTitle("ahk_id " hwnd) = "")
                continue
            ex := WinGetExStyle("ahk_id " hwnd)
            if (ex & 0x00000080)          ; WS_EX_TOOLWINDOW
                continue
            if (ex & 0x00080000)          ; WS_EX_LAYERED（多半是悬浮提示窗）
                continue
        }
        catch
        {
            continue
        }
        WinActivate("ahk_id " hwnd)
        return
    }
}
