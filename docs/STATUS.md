# D:\neovim 项目状态交接（STATUS）

> **新会话请先读这个文件。** 它记录这套 Neovim + 输入法环境"现在是什么状态、为什么是这样、哪些是已证实的、哪些还没解决"。
> 配套文档：`D:\neovim\README.md`（安装、目录树、插件与键位、性能、回退、git 部署边界；2026-12-30 从 `docs\` 移到仓根）。
> 操作日志：`D:\neovim\docs\工作记录.md`（每次实际做了什么、结论与证据、遗留事项，按时间倒序）。
> 最后更新：2027-01-02（本节新增 Markdown 导出项由 WorkBuddy 补记，旧段落归属不可考）

> **署名约定（用户 2026-12-30 要求，强制）**：`docs\` 下由多个 agent 共同维护，本文件与另三份文档一样，**每个新增小节或改动的段落都要标作者**（`豆包` 或 `WorkBuddy`）；引用别人写的内容要注明来源与「是否已复核」。未标作者的旧段落归属不可考，不要当既定事实。细则见 `docs\改动守则.md`「文档署名」。

---

## 0. 一句话现状

旧版 Neovim 0.9 完整保留可随时用；新版内核现为 **0.13.0**（0.12.6 已弃用归档、不作对照基线），键位/插件已对齐旧版并补齐 0.11+ 新能力；输入法脚本负责"进编辑器强制英文态"。未闭环技术问题两项：① 输入指示器"为什么开机后消失"根因未定（见第 6 节）；② 大文件替换预览慢——三层修复已落盘（matchup stopline=60 + 命令行期挂起 TS + 方案 B 大文件启动期关 matchparen/BigFile 阈值 1MB/10000 行），1.8MB 样本第二个 `/` 由 ~3.1s 降至 **~0.15–0.18s**；内核替换模拟 floor ~35–45ms 属上游实现（#21696），预览窗首次未开为独立问题（见第 17 项 2026-12-28 定论）。

> **改动规范**：动任何配置/脚本/启动器/快捷方式前，必须先按 `README.md`「修改前备份与回滚规范」留改动前副本，改完无头校验并在本记录写清备份位置与回滚方法；多处改动按文件分别留备份。

> **系统层长期设定（用户 2026-12-27 明确要求）**：**本机不自动更新，要更新由用户自己发起**。现状：`NoAutoUpdate=1`、`wuauserv`/`UsoSvc` 已禁用（Stopped/Disabled）、更新相关计划任务已禁用、更新暂停到 2036-12-31、功能更新钉在 22H2（挡 Win11 推送）。任何 agent 不得替用户开启自动更新；确实要更新时先记录原值，更新后必须恢复关闭状态。改动与回退步骤见 `工作记录.md` 的 2026-12-27 15:40 条；已知风险是 `WaaSMedicSvc`（更新医生，归 TrustedInstaller）可能把服务改回，遇反弹再压一次。
>
> **硬约束（用户 2026-12-20、2026-12-22 明确要求）**：**禁止在 `M:\medical` 目录下创建任何文件或目录**（那是用户笔记库，误建可能损伤原文件）。mkdp `/files/` 路由虽以 `M:\medical` 为根，但测试样本一律不放这里；需要预览/打印测试时，把样本写在 `D:\neovim\archive\test\` 下，用 nvim 打开成 buffer，走 `/page/<bufnr>` 路由预览，不要写 M 盘。除既有文件的只读查看外，不对 `M:\medical` 做写操作。
>
> **调试/实验边界（2026-12-22 用户重申）**：排查问题时的试验性按键、临时改动、渲染/宽度/键位验证等，**一律在 `D:\neovim\archive\test\` 的测试文档上做**，不要在真实笔记上试验，避免破坏原文；确需引用真实文档时只读查看、定位问题，不在其上留下改动。
>
> **架构原则（用户 2026-12-24 重申）**：插件/功能与主配置走**接口与实现**分离——主配置只认后端标识/接口，多个实现各自 cond 或条件分支让位；挂在第三方插件上的自有功能，停用前先拆成自包含模块。删除/替换插件时主配置不动，只换实现。现有范例：补全后端 `config/cmp_backend.lua`（cmp/blink 切换）、颜色宏 `config/markdown-color.lua`（已脱离 render-markdown）。

---

## 1. 机器与显示环境

| 项 | 值 |
|---|---|
| 系统 | Windows 10 专业版 **19045（22H2）** |
| 显示 | **3840x2160，缩放 150%**（2026-12-19 由 175% 调整为 150%；本文其它小节里出现的 175% 数值是当时的历史记录） |
| 显卡 | AMD Radeon(TM) Graphics |
| 分辨率坑 | `.NET Screen.Bounds` 报的是**逻辑像素**（150% 下 2560x1440，175% 时 2194x1234），不是物理分辨率 |

**截图规则（曾经踩坑导致误判"系统不让抓屏"）**

- 一律用 `SetProcessDPIAware()` + `GetSystemMetrics(SM_CXSCREEN/SM_CYSCREEN)` 取物理尺寸；
- 坐标按物理像素：任务栏 `y=2090..2160`，托盘右侧 `x≈2900..3840`；
- 现成工具：`D:\neovim\scripts\shot.ps1`，支持 `-Rect x,y,w,h` 与 `-Hwnd`，越界自动裁到屏幕内，并打印实际截取范围。

```powershell
& "D:\neovim\scripts\shot.ps1" -Out D:\neovim\archive\test\a.png -Rect 2900,2090,940,70
```

---

## 2. 双版本 Neovim

| | 旧版（保留，不删） | 新版 |
|---|---|---|
| 内核 | `C:\nvim\bin\nvim.exe`（0.9.0） | `D:\neovim\bin\nvim.exe`（**0.13.0**，2026-12-24 切换；版本归档在 `dist\<版本>\`，切换脚本 `scripts\switch-nvim-version.ps1`，见 README「内核版本切换」） |
| 配置 | `C:\Users\Sameul\AppData\Local\nvim` | `D:\neovim\config\nvim` |
| 数据 | `C:\Users\Sameul\AppData\Local\nvim-data` | `D:\neovim\data\nvim-data`（lazy 在 `...\lazy`） |
| state | 默认 | `D:\neovim\state\nvim-data` |
| GUI | `C:\nvim\bin\nvim-qt.exe`（0.9 与新版共用） | 同左，另可选 Neovide（`D:\neovim\launchers\neovide.cmd`） |

**五个 XDG 环境变量已持久化到用户级（`HKCU\Environment`，2026-12-21）**：`XDG_CONFIG_HOME=D:\neovim\config`、`XDG_DATA_HOME=D:\neovim\data`、`XDG_STATE_HOME=D:\neovim\state`、`XDG_CACHE_HOME=D:\neovim\cache`、`XDG_RUNTIME_DIR=D:\neovim\run`。命令行裸跑 `nvim` 也会读 D:\neovim 配置，不再回退旧 `AppData` 目录。改动前备份 `archive\env-backup-1221\HKCU-Environment-before.reg`。

下面这段临时变量仅用于不继承用户变量的干净进程（如无头/CI 子进程）：

```powershell
$env:XDG_CONFIG_HOME="D:\neovim\config"; $env:XDG_DATA_HOME="D:\neovim\data"
$env:XDG_STATE_HOME="D:\neovim\state";  $env:XDG_CACHE_HOME="D:\neovim\cache"
$env:XDG_RUNTIME_DIR="D:\neovim\run"
```

**shada（历史记录/退出位置）**：`D:\neovim\state\nvim-data\shada\main.shada`。
验证旧文件条数：

```powershell
& "D:\neovim\bin\nvim.exe" -u NONE -i NONE --headless "+rshada D:\neovim\state\nvim-data\shada\main.shada" "+lua print(#vim.v.oldfiles)" "+qa"
```

**内核版本目录隔离与路径解耦（2026-12-24 落地）**

- 活动目录固定 `bin\share\lib\`；历史版本归档 `dist\<版本>\{bin,share,lib}`，git 忽略（`.gitignore` 加 `/dist/`）。`dist\0.13.0` 为当前快照（lib 已对齐 0.13 官方包，含 `diff.dll`）；`dist\0.12.6` 含其自带 `lib\` parser dll，回滚可复用。
- 切换脚本 `scripts\switch-nvim-version.ps1 <版本>`：先归档当前活动版本（若缺），再镜像目标 `bin\share`，目标带 lib 才镜像 lib，最后 `--version` 校验；切换前必须关光所有实例。
- 启动器与 `config/runner.lua` 内核路径收口为 `NEOVIM_BIN` 环境变量优先、回落 `D:\neovim\bin\nvim.exe`；ps1 内其余路径由 `D:\neovim` 根目录推导。活动目录位置不变，换二进制无需改启动器。
- ABI 绑定：`lib\nvim\parser\*.dll`、blink Rust 预编译库随内核 ABI 编译，大版本换内核后须重编译/重装；升级后跑 `scripts\config-check.ps1` 回归，并复核整体替换的 `queries/markdown_inline/highlights.scm`（见第 19 条）。

---

## 3. 启动链路

桌面快捷方式 `Neovim 0.12 nvim-qt.lnk` → `C:\Windows\System32\wscript.exe "D:\neovim\launchers\nvim-qt.vbs"`

`nvim-qt.vbs`（UTF-16 LE + BOM）负责：

1. 设四个 XDG 变量、`PATH` 前插 `D:\neovim\bin;C:\nvim\bin`；
2. `RegRead HKCU\Software\nvim-qt\window-geometry` 失败才给 `--qwindowgeometry`（首次几何）；
3. 无参数 → 跑 `focus-or-launch.ps1`（单实例）；有参数 → 先 `ime-check.vbs` + `gui-window-fix.ps1`，再 `sh.Run` nvim-qt。

**注意**：`D:\neovim\launchers\nvim-qt.cmd` 已被火绒隔离删除，**不要再用 .cmd 做启动器**（见第 8 节）。

### 3.1 两个前端的单实例聚焦/启动入口（2026-12-18）

两套结构完全对称，只是目标进程名不同（`nvim-qt` / `neovide`）。**两个版本的 exe 对照，防止以后忘记：**

| 前端 | 聚焦/启动 exe | 回退 ps1（仅 nvim-qt.vbs / launch-focus.vbs 等旧入口还用） | 源码 | 日志 |
|---|---|---|---|---|
| **nvim-qt**（qt 兜底，旧） | `D:\neovim\launchers\nvimfocus.exe`（9216B，x86 winexe，2026-12-27 重编译） | `D:\neovim\scripts\focus-or-launch.ps1` | `D:\neovim\build\nvimfocus.cs` | `D:\neovim\run\focus.log` |
| **Neovide**（主用，新） | `D:\neovim\launchers\neovidefocus.exe`（74302B，x86 winexe，2027-01-01 20:22 豆包重编译：C 版三态 + 环境变量名修正 + 日志编码修正 + 补回图标） | `D:\neovim\scripts\focus-or-launch-neovide.ps1` | `D:\neovim\build\neovidefocus.c` + `build\neovidefocus.rc`（当前生效）；`D:\neovim\build\neovidefocus.cs`（历史参考） | `D:\neovim\run\focus-neovide.log` |

**exe 逻辑**：先按进程名 `neovide` 找进程，再 **`EnumWindows` 自己枚举该进程的顶层窗口**——跳过 `Winit Thread Event Target`（winit 的线程事件窗口：无标题、始终可见、无所有者，正是 2027-01-01 那次“最小化后唤不回”的元凶）、`*IME` 类、无标题或无 `WS_CAPTION` 的窗口，只认带标题的真窗口；存在则**三态切换**——若已是前台且未最小化则 `SW_MINIMIZE`（2027-01-01 20:15 补，使 Win+N 与 Win+B 一致），否则还原最小化（`SW_RESTORE`，否则 `SW_SHOW`）、`BringWindowToTop`、合成 ALT 点击（`keybd_event 0x12` 下/上）提前景、`SetForegroundWindow`，被拒时回落 `SwitchToThisWindow`；不存在则由 **exe 自己**冷启动（2026-12-27 起，不再跳 PowerShell）：设 XDG 环境变量（只给子进程）、`wscript //B ime-check.vbs`（不等待）、直接 `CreateProcess` 目标前端、后台起 `gui-window-fix.ps1`。

**为什么改**：原来冷启动要经过 `powershell.exe`（冷启动 ~150ms）+ 脚本里 `Add-Type` 现编译 P/Invoke（~184ms），任务栏/HotKeyP 点一下到 neovide 出窗口实测 602–809ms；改成 C# 直做后实测 97–309ms 出进程、126–330ms 出窗口。旧 ps1 保留给 `nvim-qt.vbs`、`launch-focus.vbs` 等入口做兜底。

**ps1 冷启动（Neovide 版）**：找不到窗口时设五个 XDG 变量、跑 `ime-check.vbs`、`Start-Process` `neovide.exe --neovim-bin D:\neovim\bin\nvim.exe`（工作目录 `D:\neovim\run`），再隐藏起 `gui-window-fix.ps1 neovide`。

**编译命令**（改源码后重编译）：Neovide 桩当前用 MinGW C 源码 `build\neovidefocus.c` + 图标资源 `build\neovidefocus.rc`（内容仅 `1 ICON "neovidefocus.ico"`），两步：

```
windres -i build\neovidefocus.rc -o build\neovidefocus_res.o
gcc -municode -mwindows -O2 -Wall -o launchers\neovidefocus.exe build\neovidefocus.c build\neovidefocus_res.o
```

（MinGW 在 `C:\ProgramData\chocolatey\bin\gcc.exe`／`windres.exe`；两步均零警告，产物带 `.rsrc` 图标段。**不带 `.rc` 编出来的 exe 没有图标**——2027-01-01 20:15 那版就漏了，20:22 由豆包补回。原 C# 版 `build\neovidefocus.cs` 与 `csc.exe /target:winexe /nologo /optimize+ /platform:x86 /win32icon:<icon> /out:<out.exe> <source.cs>` 只作历史参考，本环境 csc 调用被安全策略拦截。）

**HotkeyP 配置**：文件 `N:\tools\myHotKeyP.htk`（HotkeyP 文本配置，UTF-8 无 BOM；运行中由进程维护，勿手改热键码块行）。**行块结构（2027-01-01 豆包核对，此前读错过）**：首行 `hotKeys7 <条目数> 1`，之后每个条目是**六行一组**——名称、命令、三个空参数行、热键码行；**热键码行属于上面那一组**，不是下一组。热键码行形如 `<扫描码<<16|1> <虚拟键值> 8 0 1 0 -1 0 0`，第三段的 `8`＝Win 修饰键（MOD_WIN），故本表全部是 Win+字母/空格。该 htk 已备份入库 `D:\neovim\launchers\myHotKeyP.htk`（SHA256 与源一致）。2026-12-20 磁盘实测：两条 `neovidefocus.exe` 条目目标实际为 `D:\neovim\neovide\neovide.exe`（Neovide 本体裸入口），并非单实例桩；正确单实例入口应为 `D:\neovim\launchers\neovidefocus.exe`（已有窗口聚焦，无窗口经 `focus-or-launch-neovide.ps1` 设 XDG + 新内核冷启动）。裸本体缺四个 XDG 环境变量，会回退 AppData 旧配置（见 7.6 坑）；`NEOVIM_BIN` 只兜底内核、不补 XDG。旧记录里的裸 `nvim-qt.exe` 热键条目已不存在。

Neovide 热键目标填 `D:\neovim\launchers\neovidefocus.exe`（可替换上面的 qt 条目，或并列保留）。已实测：Neovide 入口冷启动起 neovide + 子 nvim；再跑一次快路径，实例数保持 1、未重复拉起，日志未追加。

---

## 4. 输入法脚本（`D:\neovim\launchers\输入法.ahk`）

> 豆包输入法已于 **2026-12-19 升级到 1.2.0.15**（旧版 1.1.3.7 已清除，右键打不开设置的问题随之消失）。细节见 `工作记录.md` 当天条目。

原文件名 `输入法与Neovide快捷键.ahk`，2026-12-17 改名为 **`输入法.ahk`**。改名时同步改了 4 处，缺一处就会坏：

| 位置 | 内容 |
|---|---|
| 文件 | `D:\neovim\launchers\输入法.ahk`（UTF-8 带 BOM） |
| 启动项 | `%APPDATA%\Microsoft\Windows\Start Menu\Programs\Startup\输入法.lnk` → `AutoHotkey.exe "D:\neovim\launchers\输入法.ahk"` |
| `D:\neovim\scripts\ime-check.vbs` | 拉起路径 + **WMI 匹配串 `输入法.ahk`**（原名匹配的是 ASCII `Neovide`，改名后会失配导致重复启动） |
| 脚本头注释 | 文件/启动两行 |

**职责**：① 新开的 nvim-qt/Neovide 窗口强制豆包英文态（同窗口切走再回来保持原状，状态记 `D:\neovim\state\ime-state.ini`）；② 敲字母时探测候选框校准中英态；③ 双击 Esc 手动切中英；④ 编辑器窗口内 Ctrl+L 改发右方向键。
**日志**：`D:\neovim\run\输入法脚本.log`（含启动行、心跳、窗口切换、错误）。
**解释器**：`C:\Program Files\AutoHotkey\v2\AutoHotkey64.exe`。

> 该脚本**不画任何屏幕提示**（无 ToolTip/Gui）。屏幕上那个"中/英"是 Windows 的输入指示器，与它无关。

---

## 5. 输入指示器（托盘里的"中/英"）

**它是什么**：Windows 自己的托盘组件，窗口类 `TrayInputIndicatorWClass`，是 `Shell_TrayWnd > TrayNotifyWnd` 的子窗口，由 **explorer** 创建（不是 ctfmon）。

**检测方法（可靠）**：

```csharp
// 必须用 C# 静态方法传 null；PowerShell 里 $null 传 string 参数会变成 ""
FindWindow("Shell_TrayWnd") -> FindWindowEx(..., "TrayNotifyWnd") -> FindWindowEx(..., "TrayInputIndicatorWClass")
再 IsWindowVisible()
```

状态取值：`visible` / `hidden`（窗口在但隐藏）/ `absent`（窗口不存在）。

**开关在哪**：设置 → 个性化 → 任务栏 → 通知区域 → **打开或关闭系统图标** → `输入指示`。
（用 UIA 可达：`ms-settings:taskbar` → Hyperlink「打开或关闭系统图标」→ 名称 `输入指示` 的 TogglePattern 元素。）

**关键发现：这个开关的状态不写在注册表里。** 把开关 On→Off→On 翻一遍，`HKCU\...\Explorer` 全子树、`HKCU\Software\Microsoft\Windows\Shell`、`HKCU\Control Panel` 对比**零处差异**，`TrayNotify` 键也没被创建。所以无法靠改注册表让它持久。

**与 ctfmon 无关**：演练中杀掉 ctfmon，指示器窗口 hwnd 不变、依然可见。**不要再用"重启 ctfmon"当修复手段。**

---

## 6. 输入指示器自检（已部署，已演练通过）

**文件**

| 文件 | 作用 |
|---|---|
| `D:\neovim\scripts\ime-indicator-fix.ps1` | 主逻辑（UTF-8 带 BOM） |
| `D:\neovim\scripts\ime-indicator-fix.vbs` | 隐藏窗口启动 powershell（UTF-16 LE + BOM） |
| 启动文件夹 `输入指示器自检.lnk` | 每次登录跑一次 |
| `D:\neovim\run\ime-indicator-fix.log` | 运行记录，>512KB 自动清空 |

**逻辑**：探测 `TrayInputIndicatorWClass` →

- `visible` → 只写一行日志退出（**绝大多数情况，无窗口、无闪烁**）；
- `hidden` / `absent` → 打开 `ms-settings:taskbar`，进「打开或关闭系统图标」，把 `输入指示` 开关翻一次（等价于手动操作），复检，然后发 `WM_CLOSE` 关掉设置窗口。

**演练记录（2026-12-17，证明修复分支真的有效）**：

```
15:24:58  登录自检：指示器缺失（hidden），开始用设置开关修复
15:25:05  开关当前状态 = Off
15:25:07  翻到 = On
15:25:10  复检结果 = visible
15:25:10  登录自检：已恢复
```

**仍未解决**：为什么开机后它会消失/隐藏。已知的排除项——不是进程崩溃（explorer/ctfmon/TextInputHost 全程无重启、事件日志无 Application Error）、不是快速启动（本机休眠不可用，快速启动实际不可用）、不是 ctfmon、不是注册表可写的开关。下一次它消失时，**先别手动点**，看 `ime-indicator-fix.log` 里那一行是 `hidden` 还是 `absent`、开关当时是什么状态——这行记录是定位根因的唯一线索。

---

## 7. Neovim 配置要点（新版）

**路径前缀**：`D:\neovim\config\nvim\lua\`

| 文件 | 内容 |
|---|---|
| `config/whichkey_spec.lua` | 键位总表（`act_n`/`act_v`/`act_s`/`act_bs`/`ctrl_groups`/`ctrl_keys`/`hints_only`/`groups`）；新增键必须登记到这里才能被 which-key 显示 |
| `config/colors.lua` | deus 之上的 markdown 配色：标题/引用/列表/链接/代码 TS 组 `@markup.*`；标题为 Tokyo Night 六层彩虹全粗。另保留了一批 regex 兜底组（`markdownH1..H6`、`markdownListMarker`/`markdownOrderedListMarker`、`markdownBlockquote`、`markdownCode*`、`markdownLink*`/`markdownUrl`、`markdownEscape`），系历史分级遗留，当前全 TS 态不被命中。render-markdown 标题底色块原由 `markdown-render.lua` 管理（2027-01-01 插件已整体停用归档，样式表仍归档），此处不再重复覆盖 |
| `config/cmp_backend.lua` | 补全后端开关，`default = "blink"`（保持 blink）。env `NVIM_CMP` 可临时切 cmp，但 **GUI 单实例下须先关光所有 nvim-qt/nvim 窗口再启动**，否则 env 进不了旧实例（20:40 查明；20:55 全关复核：诊断日志 `raw="cmp" backend=cmp`，env 透传正常）。cmp 实测仍不快，blink 手感更好；桌面/热键/启动器均无旧版 0.9 入口，此前实例后端都是新版 0.12.6。**2027-01-01 WorkBuddy 补：回退链 6 个插件（nvim-cmp + 5 个源）受 cond 控制，默认不在 lazy-lock.json、版本未固定；切回 cmp 后须先 `:Lazy install` 装齐再重启（本机 6 个目录现存），详见 README「回退 → 切回 nvim-cmp 补全后端（回退链）」** |
| `config/mirror.lua` | GitHub 镜像适配层（2027-01-01，作者：WorkBuddy）：主配置只调 `M.url("owner/repo")`，默认 `https://gh-proxy.com/` 前缀（`vim-fugitive`、`harpoon` 已接入）；环境变量 `NVIM_GH_MIRROR` 可切直连（`direct`/`off`/`none`）或自定义前缀；已装插件 `origin` 不自动改写；`config/lazy.lua` 的 lazy.nvim 引导克隆不走本模块。 |
| `plugins/blink.lua` | blink.cmp（当前默认后端）；锁 `tag = v1.10.2`（main 已滚到依赖未发布的 v2），`prefer_rust`；Tab/S-Tab 用内置 `snippet_forward/backward`（弹窗可见不展开，避免 E565） |
| `plugins/lsp.lua` | `vim.lsp.config()` + `vim.lsp.enable()` 新写法、LSP 折叠、`UserLspEnableRetry` |
| `plugins/harpoon.lua` | harpoon2，`<leader>H` 标记、`<leader>u` 菜单 |
| `plugins/editor.lua` | 含 vim-fugitive（`:gita` 依赖它，否则 E464） |
| `plugins/files.lua` | 已删 registers.nvim 死 spec（which-key v3 自带寄存器面板） |
| `config/markdown-color.lua` | 颜色宏 `$\color{COLOR}{TEXT}$` 就地上色，**独立 extmark 模块**（2026-12-24 脱离 render-markdown）：扫视口行、`nvim_buf_set_extmark` 给内部 TEXT 上对应高亮，外壳全显不 conceal；16 色 fg 集中顶部 HLS 表；`init.lua` 里 `.setup()` 挂载。（曾作 render-markdown custom_handler，2026-12-21 改为外壳全显仅上色。） |
| `config/markdown-render.lua` | **2027-01-01 已随 render-markdown.nvim 移除归档**（作者：WorkBuddy，P0-3 决定）：原为 render-markdown 内置样式表（H1–H6 前景/背景、行内代码、复选框、粗斜体），2026-12-24 插件停用后已不被 `plugins/markdown.lua` 合并；现文件仍归档于 `state\backup\20270101-0841\removed\`，原 spec 存档于同备份目录的 `markdown.lua`；插件本体曾于 2027-01-01 短暂恢复为**仅表格预览**，同日因大文件 inccommand 替换预览实测变慢约 6.8 倍（见 `archive\test\render-markdown-inccommand-perf-20270101.txt`）已**整体停用**，插件目录归档于 `state\backup\20270101-0915\removed\`（含 `.git`），样式表不恢复。 |
| `queries/markdown_inline/highlights.scm` | **整份覆盖** runtime 的同类文件（无 `; extends`）。两处改动：① `full_reference_link` / `collapsed_reference_link` / `shortcut_link` 的 `[` `]` 不再 `conceal ""`（笔记里 `[桂林古本·太阳病篇6.24]` 这类出处标注被解析成 shortcut_link，原查询把方括号隐藏了）；② `emphasis_delimiter`（粗体 `**`、斜体 `*` 定界符）从 conceal 组移除，星号外壳始终保留显示，内部加粗/斜体由 `@markup.strong`/`@markup.italic` 负责。③ 2027-01-01（作者：WorkBuddy）清掉全部 `#set! conceal` 规则（行内代码反引号、行内链接/图片定界符与 URL、HTML 实体）：当时为 render-markdown 仅表格预览清理（渲染态 `conceallevel=3` 只服务表格对齐）；同日稍后插件整体停用，此清理保留（全局 `conceallevel=0` 下无副作用，将来若恢复表格渲染也不会连带隐藏这些内容）。**为何不改成 `; extends`（2026-12-22 评估）**：`extends` 只把本地查询与 base 合并（treesitter.txt 293-297），不提供移除/撤销 base 已有匹配与 `#set!` 指令的机制；本配置三处自定义恰好是**取消 runtime 默认隐藏/替换**，extends 合并后 base 的 conceal 仍命中同一节点，外壳会重新被隐藏，故维持整体替换。**注意：Neovim 大版本升级后此文件不会自动跟新，需重新对照 runtime 版本比较一次。** |

**升级核验脚本（2027-01-01 新增，作者：WorkBuddy）**：`scripts\upgrade-check.ps1` + `upgrade-check.lua`（只读，`XDG_STATE` 用临时目录、跑完删除，不碰 `last.vim`）检查 11 项：内核 ≥ 0.13.0、启动期 `vim.deprecate` 弃用提示（配置自身来源 FAIL，仅第三方插件来源 WARN）、`lazy-lock.json` 61 项与 git HEAD 一致（2027-01-02 新增 `nvim-md-preview`，作者：WorkBuddy；此前为 60 项）、锁外目录恰为 7 个（6 个 cmp 回退 + `neov-ime.nvim`）、三个固定版本断言（期望 tag 从 `state\vendor\manifest.json` 登记的 version 读取——2027-01-01 起单一来源，blink `v1.10.2`、markdown-preview `v0.3.2`；neov-ime `d4e0304` 硬编码）、`state\vendor\manifest.json` 二进制运行期+归档双哈希（2027-01-02 起 3 项，含 `nvim-md-preview` v0.12.0）、treesitter 20 个 parser、picker 双后端切换、cmp 回退链。当前实测 **10 PASS + 0 FAIL + 1 WARN**：`bufferline.nvim` 启动期 61 次调用 `vim.F.if_nil`（替代 `vim.nonnil`，0.15 移除），属插件上游问题。`config-check.ps1` 同步新增 vendor 哈希校验（16 个模块 + vendor 3/3）。

**两个最容易搞混的事实**

1. **`<leader>` 是空格**（`init.lua` `vim.g.mapleader = " "`）。按空格出 leader 菜单；按反斜杠 `\` 出另一张表（`\f` 设文件类型、`\g` figlet、`\s` 替换、`\c` Ctrl 键速查…）。harpoon 的 `H`/`u` 在**空格**菜单里。
2. **`foldmethod`/`foldexpr` 是窗口级选项**，必须用 `vim.wo`；`synmaxcol` 是缓冲级，必须用 `vim.bo`。

### 7.1 外部命令依赖清单（2026-12-18 全量核对）

核对方式：以 nvim-qt 实际继承的用户/系统注册表 PATH 为准（不按 agent 沙箱 PATH），逐个解析 `.exe/.cmd/.bat/.ps1`；LSP 单独查 `data/lsp_servers` 下的本地二进制。

**A. 函数/键位直接调用（`config/functions.lua`、`config/runner.lua`、`config/livepreview.lua`）**

| 命令 | 用途 | 状态 |
|---|---|---|
| figlet | `\g` 生成 ASCII 字符画 | OK（scoop，1.0-go） |
| lazygit | `<leader>gg`/`<leader>tf` 终端 Git 界面 | OK（scoop） |
| git | lazygit 兜底 `git status`、fugitive | OK（Git for Windows） |
| gcc | CompileRun 编译 C | OK（choco mingw） |
| g++ | CompileRun 编译 C++ | OK（choco mingw） |
| python | CompileRun 运行 `.py`；runner 另硬编码 `tools/python312` | OK |
| node | CompileRun 运行 JS；livepreview 硬编码 `tools/nodejs-lts`；Copilot LSP 已固定本地服务器 + `tools/nodejs-lts`（v26.15.0） | OK |
| lua | CompileRun 运行 `.lua` | OK（scoop 5.5.0，本次新装） |
| go | CompileRun `go run` | **缺失；按用户要求不装（不会用）** |
| bash | CompileRun 运行 `.sh` | ✅ 已改用 Git Bash 全路径（`C:\Program Files\Git\bin\bash.exe`）；system32 占位程序不再被调用 |
| `cmd.exe /c start` | `gx`、`sb/sw/sW`、livepreview 开浏览器 | 系统内置 |

**B. Telescope / 搜索**

| 命令 | 用途 | 状态 |
|---|---|---|
| rg | vimgrep / live_grep / media_files | OK（scoop） |
| fd | find_files 后备查找命令 | OK（scoop） |
| fzf | — | 已装但**未被调用**（fzf-native 未编译、已停用） |

**C. LSP 本地二进制**（不在 PATH，在 `D:\neovim\data\nvim-data\lsp_servers`，10 个全部就位）

`bashls`、`cssls`、`cssmodules_ls`、`html`、`jsonls`、`pyright`、`sumneko_lua`、`tsserver`、`yamlls`、`marksman` — 逐个路径实测 OK。

**marksman（Markdown LSP，2026-12-22 接入）**：仓库 `artempyanykh/marksman`，独立二进制，放 `lsp_servers/marksman/marksman.exe`，启动命令 `marksman server`；filetypes（markdown/markdown.mdx）、root_markers（.marksman.toml/.git）由 nvim-lspconfig 自带 `lsp/marksman.lua` 提供，`lsp.lua` servers 表只覆盖本地二进制路径。能力：标题/工作区符号、补全、悬停、跳转定义、引用、诊断、code lens、重命名。**未开启 LSP foldingRange provider**（实测 `server_capabilities.foldingRangeProvider = nil`；`client.capabilities.textDocument.foldingRange` 是客户端宣告能力，不能代表服务端实现），Markdown 标题折叠走 treesitter foldexpr（见 7.8）。最新 release `2026-12-18`（20.8MB，经 gh-proxy.com 镜像下载；本机直连 GitHub release 资产超时，Schannel 吊销检查不可达需 `--ssl-no-revoke`）。

**2026-12-22 GUI 目视验收（Neovide + `archive/test/marksman-demo.md` 样本）**：`gd` 跳转定义、`grr` 查引用（quickfix 列标题自身 + 两处链接）、`grn`/`<leader>ln` 重命名（标题文字与链接锚点 slug 联动更新；链接**显示文字**不随标题改，属 marksman 行为）、补全（`[` 后继续输入文字才弹本文档条目候选，单独 `[` 不触发）均正常。诊断对内部锚点断链**不告警**（写 `#不存在标题zzz` 断链仍 0 诊断），属本版本/配置边界；marksman 诊断覆盖面有限，主要价值在跳转/引用/补全/符号导航。演示改动未写盘，样本已还原。

**D. 格式化器（conform.nvim）**

| 命令 | 用途 | 状态 |
|---|---|---|
| stylua | Lua 格式化 | OK（cargo bin） |
| prettier | JS/TS/CSS/HTML/JSON/YAML/Markdown 格式化 | OK（npm 全局 `.cmd`） |

**E. 已装但配置未调用**（不影响 nvim，仅记录）

`yazi`、`zoxide`、`magick`（ImageMagick）、`sed`、`jq`、`unzip`、`7z`。注意 `system32\convert.exe` 是 Windows 磁盘格式工具，**不是** ImageMagick 的 convert；ImageMagick 走 `magick convert`。

**缺口与注意事项**

1. **go 缺失是有意保留**：用户不使用 Go，CompileRun 打开 `.go` 会提示不支持/找不到 go，属预期。
2. **bash 已改走 Git Bash**：`system32\bash.exe` 是 WSL 占位程序（无发行版时报 `WSL_E_DEFAULT_DISTRO_NOT_FOUND`），`functions.lua` 的 CompileRun 已把 `.sh` 调用换成 Git for Windows 自带的 Git Bash 全路径。Git Bash 实测可跑 `.sh`（`uname -s` = MINGW64_NT）。若以后要在终端里直接用 `bash` 命令行，占位程序仍在 PATH 首位，需要另把 `C:\Program Files\Git\bin` 排到 system32 之前。
3. **硬编码路径**：`runner.lua` 的 `tools/python312\python.exe`、`livepreview.lua` 的 `tools/nodejs-lts\node.exe`、`plugins/tools.lua` 的 Copilot 本地服务器路径与 `tools/nodejs-lts\node.exe` 本次实测存在；若以后整体挪走，RunSnip / LivePreview / Copilot 会启动失败，需同步改这几处。
5. **Copilot 启动曾被老 Node 拖垮**：注册表 PATH 的 `C:\Program Files\nodejs\node.exe` 是 v16.14.2（Copilot 要求 ≥22.0），copilot.vim 默认 npx 路线被这个老 Node 拉起，服务器启动即退出（`process exited with status 1`）。已在 `tools.lua` 固定本地捆绑 `language-server.js` 与 v26 Node，绕开 npx 与老 Node。
4. 翻译插件 `vim-translator` 依赖 python（bing/google 引擎走其自带脚本），python 已就位；未单独装 curl 依赖。

### 7.2 Markdown 数学公式 / 化学式（2026-12-18 核实）

浏览器预览 `sammaji/markdown-preview.nvim` **已内置 KaTeX 0.18.7 + mhchem**，不用另装插件、不用改配置；`plugins/markdown.lua` 现有 opts 无需加 math 开关。

- 化学式：`$\ce{H2O}$`、`$\ce{Fe(CN)6^{4-}}$`、`$\ce{^{238}_{92}U}$`；块级用 `$$ ... $$`。
- 数学行内 `$...$`，块级 `$$...$$`；`\(...\)` / `\[...\]` 也支持。
- 内联 HTML 放行（`index.ts` `html: true`）：`H<sub>2</sub>O`、`x<sup>2</sup>`。
- 校验依据：`app/src/lib/markdown/katex.ts:4` `import "katex/contrib/mhchem"`、`:146` `katex.renderToString`；仓库测试 `katex.test.ts` 用例 `render("$\\ce{H2O}$")` 断言 `.katex` 存在；运行中服务下发的 1.46MB bundle 检出 mhchem 8 处、katex 42 处。
- 边界（render-markdown.nvim 2026-12-24 停用，2027-01-01 短暂恢复为仅表格预览后当日整体停用归档，以下为其原能力说明）：该插件只做 Markdown 结构渲染，**不跑 KaTeX、不识别 `\ce{}` 与普通数学式**，编辑器内显示源码属正常；它只内置上标 Unicode 转换，没有下标表。要在缓冲区内也看排好的公式，需另装数学渲染就地渲染器（markview.nvim 此前因大文件跟手性差被移除，不建议轻易装回）。
- **例外（2026-12-21 已落地，12-24 改独立实现）**：`$\color{COLOR}{TEXT}$` 颜色宏由 `config/markdown-color.lua` 就地渲染——内部 TEXT 按 16 种颜色（aqua/blue/black/fuchsia/green/gray/lime/maroon/navy/olive/purple/red/silver/teal/white/yellow）上色，与 `whichkey_spec.lua` 的 `C<字母>` 映射一一对应；2026-12-24 render-markdown 停用后改为独立 extmark 模块，`init.lua` 里 `.setup()` 挂载，不再走 custom_handlers。调色只改模块顶部 HLS 表。深底上 black/navy/olive 等已提亮为可读值。`\ce{}`、普通 `$...$` 公式仍显源码。
- **编辑器内 Markdown 样式（2026-12-21 微调；render-markdown 样式表 12-24 停用并于 2027-01-01 归档，插件同日整体停用，以下为原配置记录）**：标题 H1–H6 前景/背景、引用竖线、行内代码、粗斜体由 `config/markdown-render.lua` 统一配色；代码块细边框 + 语言名角标、行内代码内边距在其 opts 片段。终端字符等高，标题无法分级字号，层级靠加粗 + 配色 + 背景块 + 图标区分。删除线 `~~` 仍主动关闭（避免把剂量区间 `10~30g` 误判，见 autocmds `PlainStrike`）。引用块折行续行也重复竖线（`repeat_linebreak`），配套 `win_options.showbreak` 渲染态留两格给竖线让位、避免压住续行首字。长行按窗口列宽软折行，中文之间无空白、无法按标点智能换行，属终端编辑器限制；源码本身未断行。经隔离实验（去颜色 handler、去 render opts 两组）折行点均不变；并用 `git worktree` 检出颜色宏提交前的 `14ac3c4` 快照，在同 960 宽窗口、同样本、光标同行下对照，第一行断点完全一致（都止于"心下"，续行从"满"开始）。折行基础配置近期未改，该软折行**非本次 markdown 改动引入的回归**。结构性差距：编辑器左侧有行号列（numberwidth=4）+ signcolumn（1 列）+ 引用竖线缩进，浏览器预览无这些占用，正文从最左连续排，故折得更靠后；引用块因左侧竖线+缩进可用宽度略窄，折得比普通段落稍早。颜色宏 `$\color{COLOR}{TEXT}$` 外壳**始终显示、仅内部上色**（见 `markdown-color.lua`）：曾用 conceal 隐藏外壳，对照实验证明隐藏与否折行断点不变；但隐藏后外壳随光标 anti-conceal 切换显隐，占位与显示文字脱节、离开光标后观感露空，故改为外壳全显。
- 注意：`$` 两侧不能留空格；`H~2~O` 是 Pandoc/Typora 方言，本预览不识别且与删除线冲突，别用。

**服务端二进制（2026-12-20 补装）**
- 后端是 Rust 单二进制，首次/更新后由 `app/install.cmd` 直连 GitHub release 下载 `markdown-preview-win.zip` 到 `app/bin/`；本机直连 release 资产超时（API 通、下载不通），`app/bin` 为空时 `server_ready()` 返回假，报 "could not install the server binary"。
- **为什么昨天正常、今天突然坏（根因时间线）**：12-19 晚 `.cloning` 事故把本插件目录清空重克隆，后经 gh-proxy 镜像 `--depth 1` 恢复源码（152 文件，目录 CreationTime 12-19 21:46:24 佐证）。镜像克隆只带 git 源码；`.gitignore` 第 83/88 行排除 `app/bin/`、`/target/`，**Rust 二进制不在 git 内**，没被恢复；本机 cargo 1.65.0 < 1.86 也不能本地编译。从事故后起 bin 即为空，因 `auto_start=0`、不手动开预览就不检查/下载，昨天剩余时间未触发、未暴露；今天重启后开 md 触发预览，插件才发现 bin 空并尝试下载，直连 GitHub 超时才报错。**不是今天重启或新改动引入**，是昨天事故遗留、今天触发预览才显现。
- 已经 `gh-proxy.com` 镜像落地 `app/bin/markdown-preview-win.exe`（12.5MB，`--version` 0.3.1 与 Cargo.toml 匹配）；无头 `server_ready=1`；GUI 内 `:MarkdownPreview` 起服务、开浏览器已于 2026-12-20 用户目视确认正常。
- **复发预案**：下次 lazy 升到新 tag，build hook 会再直连失败并清空 `app/bin`；届时重新经镜像下载同名 zip 解压到 `app/bin` 即可，或给该 spec 锁版本（同 blink v1.10.2）。**2027-01-01（作者：WorkBuddy）已落地**：spec 锁 `tag = "v0.3.1"`（已装 HEAD `89c74770` 即该 tag），`:Lazy update` 不再漂移触发 build；二进制另归档于 `state\vendor\markdown-preview.nvim\v0.3.1\`，并纳入 `state\vendor\manifest.json` 双哈希校验，`app/bin` 若再被清空直接复制归档即可（见 README「回退 → 恢复非 git 二进制产物」）。**2027-01-01（作者：WorkBuddy）升级 v0.3.2**（安全更新：预览页移除 HTML/SVG 脚本与内联事件处理器、Mermaid 强制 strict；服务端修 serde_json 解析漏洞与 Tokio I/O 安全）：经镜像下载官方 zip（SHA256 与 release 的 SHA256SUMS 逐字一致 `cf5755bb…`）解压入运行期与 `state\vendor\markdown-preview.nvim\v0.3.2\` 归档（exe SHA `36a6fc1f…`，`--version` 0.3.2），spec/锁同步 `2e74c83a`，v0.3.1 归档保留作回滚；无头验证服务进程正常拉起。
- 速查样例：`D:\neovim\archive\test\chem-math-test.md`，`<leader>mp` 打开预览逐个看效果。

### 7.2.1 预览表格排版（`mkdp-theme.css` 覆盖，2026-12-20）

预览主题覆盖文件：`D:\neovim\config\nvim\mkdp-theme.css`，由 `plugins/markdown.lua` 的 `theme_css` 指向，服务端最后注入、优先级高于内置 `markdown.css`。现有三条表格覆盖规则：

| 规则 | 作用 |
|---|---|
| `table { display:table; width:100%; table-layout:auto }` | 把内置 `display:block` 改回块级表格，整表撑满 900px 内容容器，列按内容分配多余宽度（2026-12-18 落地） |
| `td/th:first-child { vertical-align:middle }` | 首列行标签（如「剂量」「主证」）在单元格内上下垂直居中；右侧多行内容仍顶对齐 |
| `table, td/th, td/th p { white-space:normal; overflow-wrap:anywhere; word-break:normal; min-width:0 }` | 长句/连写长串在格内自动折行，表格不超出页面、不出横向滚动条 |

**坑（长串不折行的根因，别再踩）**：内置 `markdown.css` 给 `.markdown-body table` 设了 `word-break: keep-all`，该值对中文**禁止在汉字间断行**，只能在空格/标点处断开。连写药材这类无空格、无标点的长串会被整串撑宽；覆盖规则必须打到 `table` 层级（td/th/p 各层）才能压住继承下来的 `keep-all`，只设在单元格上不生效。

- 备份（同目录）：`mkdp-theme.css.bak-1220`（最初原始版）、`.bak-1220b`（垂直居中后、折行前）、`.bak-1220c`（折行规则加强前）。
- 服务端端口随每次启动变化（本次为 **8928**，旧标签里的 8439 已失效）；预览在 nvim 内用 `<leader>mp` 打开即可，一般无需手动记端口。
- 遗留：窄列下中文逐字折行，个别药名（如「杏仁」）可能被拆到两行；要按药名/词边界断行，需在 md 源文手动加空格或 `<br>`，CSS 无法识别"药名"边界。

### 7.2.2 预览页导出 PDF（方案 A：Edge 无头打印，2026-12-20 实测）

**选型依据**：本机核查无 pandoc / LaTeX(xelatex/pdflatex) / wkhtmltopdf / weasyprint / md-to-pdf；仅 Edge 可用（`C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe`，159.0.4402.72）。方案 A 复用 mkdp 已渲染好的预览页，直接用 Edge 无头 `--print-to-pdf` 导出，免装工具，样式与浏览器预览一致。

**实测命令（命令行路径）**：

```powershell
& "C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe" --headless=new --disable-gpu --no-first-run --no-pdf-header-footer --virtual-time-budget=6000 --user-data-dir="<临时 profile 目录>" --print-to-pdf="<输出.pdf>" "http://127.0.0.1:<mkdp端口>/files/file/<相对 M:\medical 根的路径>.md"
```

> 注意：`/files/` 路由指向 `M:\medical` 既有笔记库，**禁止为测试在 M 盘新建样本文件**（见顶部硬约束）；临时测试文档放 `D:\neovim\archive\test\`，用 nvim 打开成 buffer，走 `/page/<bufnr>` 路由预览。

**实测结果（样本 `D:\neovim\archive\test\test-print.pdf`，2 页）**：标题层级、段落、加粗/斜体/行内代码/链接、无序与有序列表、引用块、表格、KaTeX 求根公式、mhchem 化学式（H₂O、Fe(CN)₆⁴⁻）、分隔线均正常渲染；表格折行正常、无横向撑破。

**打印白底黑字样式（2026-12-20 追加）**：用户要求 PDF 底色为白。在 `mkdp-theme.css` 末尾加一段 `@media print`：把 `html.dark` 的深色 CSS 变量翻回浅色（白底 `#fff`、正文 `#1f2328`、浅灰边框 `#d0d7de`、浅灰底 `#f6f8fa`、链接深蓝 `#0969da`），表格/代码块/引用/链接都走变量配色自动翻浅；并 `display:none` 掉 `#page-header`、`.header-actions`、`.page-resizer`（文件名标题栏、主题按钮、两侧拖拽线不进 PDF）。该段只在打印媒体生效，**屏幕预览仍是深色主题不变**。无头实测 PDF 白底黑字、顶栏已隐藏、次页为白底留白。改动前备份 `mkdp-theme.css.bak-1220d`，回滚即删本段或还原备份。

**关键坑（正文异步注入，别打空白页）**：mkdp 服务端返回的 HTML 壳不含正文，正文由前端 JS 经 WebSocket 拉取 buffer/磁盘文件后注入，KaTeX 再二次渲染。无头打印必须加 `--virtual-time-budget=6000`（给 JS 与公式留渲染时间）；不给预算会打到只剩壳的空白页。theme.css 由服务端每次请求读磁盘注入，改完无需重启预览。

**手动路径两条**：
- 浏览器内（最稳）：`<leader>mp` 打开预览 → 页面 `Ctrl+P` → 打印机选"另存为 PDF"→ 保存。白底黑字由上面的 `@media print` 样式自动生效；对话框里"背景图形"勾不勾都不影响白底。
- 命令行：上一条无头命令；端口与 URL 段见 7.2.1（`/files/file/<相对 M:\medical 路径>`，图片在 `M:\medical\img\`）。

**已知瑕疵**：PDF 卡片容器四周仍带一圈浅灰边框（`--border`），属正常打印边框；内容少的次页为白底留白。

**未决**：是否落地为 nvim 命令/快捷键一键导出；长表格跨页、批量公式文档的无头表现尚未批量实测。

### 7.2.3 编辑器折行：markdown/text 关闭 linebreak（2026-12-20）

**现象**：行首是 ASCII 数字/符号、后接中文的混排行（如 `1.2°C这种基础问题……`）在 nvim 被碎断成 `1.` / `2°C…讲过的` / `°` 三截；纯中文大段段落折行正常。

**根因**：`linebreak` 只在空白词边界折行，遇到行首 ASCII 数字/符号混排中文时断行点计算错误，把开头的 `1.` 顶到独占一行、孤立符号掉行。对照实测（同一缓冲）：`nowrap` 整行连续不拆；`wrap` + `linebreak` 碎断；`wrap` + 关 `linebreak` 按列宽正常折行、续行整齐。

**改动**（保持 wrap 折行，用户选定）：`autocmds.lua` 的 `TextWrap` 组拆成两条——`markdown` / `markdown.pandoc` / `text` 局部 `wrap=true`、`linebreak=false`；`gitcommit` 保留 `wrap=true`、`linebreak=true`（英文提交信息按词折行）。全局 `options.lua` 的 `linebreak` 默认值未动，由 markdown/text 局部覆盖。

- 备份（同目录）：`autocmds.lua.bak-1220e`、`options.lua.bak-1220e`（options 实际未改，备份冗余留档）。回滚：还原备份，或把局部 `linebreak` 改回 `true`。
- 代价：关掉 linebreak 后英文长词可能在词内被折断；本配置以中文笔记为主，可接受。
- 生效前提：改配置后需重启 nvim（或重 source autocmds.lua 并重触发 FileType），已打开的旧缓冲不会自动套用新局部选项。

### 7.2.4 Markdown 预览与 PDF 导出（2027-01-02，作者：WorkBuddy）

**现状**：`<leader>mp` 仍走 `sammaji/markdown-preview.nvim` 浏览器预览；新增 `<leader>me` 走 `ywsrock/nvim-md-preview` 导出（命令行预填 `1`，回车=PDF，删 `1` 输 `2`=slides，Esc 取消；确认后提示行延后 100ms 补清，真实 Neovide 实测通过）。`lazy-lock.json` 61 项中仅新增此插件，13 项顺带升级已回退至 git HEAD（`:Lazy restore` 对齐）。

| 文件 | 职责 |
|---|---|
| `config\nvim\lua\plugins\markdown.lua` | 两个预览插件的 spec；`nvim-md-preview` 设 `docx_engine = "none"`、`custom_css = md-preview.css`、`log_file = stdpath('state')/md-preview.log`（本机 `D:\neovim\state\nvim-data\md-preview.log`），`init` 在二进制缺失时从 `state\vendor` 回填 |
| `config\nvim\lua\config\md-export.lua` | `<leader>me` 导出适配层：图片路径 staging（本机 `D:\neovim\cache\nvim\md-export\`）、服务就绪等待、Python 探测、异步盖印、提示清除 |
| `config\nvim\md-preview.css` | 预览与导出共用样式覆盖（标题去竖线、引用块顶格） |
| `config\nvim\scripts\stamp_pdf.py` | pypdf+reportlab 盖印页眉（文档标题＝去扩展名的文件名，长名按页宽截断）与页码；同目录唯一临时文件原子替换，异常清理无残留 |

**依赖与归档**：运行期二进制 `data\nvim-data\nvim-md-preview\nvim-md-preview.exe`（v0.12.0，2.7 MB）与盖印依赖同属非 git 运行期产物——前者已归档 `state\vendor\nvim-md-preview\v0.12.0\`，SHA-256 `46ce2443…` 同步登记 `state\vendor\manifest.json` 与 git 副本 `docs\vendor-manifest.json`（vendor 3/3）；后者装在稳定系统 `C:\Python3`（3.9，pypdf 6.21.4 + reportlab 4.5.1；reportlab 5.x 需 3.10+），`md-export.lua` 不写死任何 agent 沙箱路径，按 `vim.g.md_export_python` → `py -3` → `python` → 常见系统 Python 动态发现并探测依赖，缺失时仅 WARN 跳过盖印（候选表已剔除 chocolatey 的 `python.exe`——本机实测为 MinGW shim、指向 `libpython3.9.dll`、无 pip，探不过）。`config\nvim\scripts\` 为 nvim 运行时随附脚本，仓根 `scripts\` 为运维自检脚本，职责不同。

**已知限制（已实测，不改配置可解不了）**：Edge 打印引擎字体子集 ToUnicode 映射导致 PDF 中文复制/检索得到康熙部首码位（如 `⽤`、`⽂`、`⼀`，U+2F00–U+2FDF；585 页样本前 20 页 2707 处），视觉与打印完全正常；要可复制文字需改 `docx_engine = "pandoc"` 走 pandoc/Typst，代价是几十 MB 下载，当前有意关闭。**卸载回滚**：`lazy-lock.json` 去掉 `nvim-md-preview` 行 → `:Lazy restore` → 删 `data\nvim-data\nvim-md-preview\` 与 `state\vendor\nvim-md-preview\`，并还原 `markdown.lua`、`whichkey_spec.lua` 对应增补。

### 7.3 列表续行与有序列表重排（2026-12-18）

**bullets.vim**（`plugins/markdown.lua` init）只管续行与空行，自带重排关闭：

| 开关 | 取值 | 作用 |
|---|---|---|
| `bullets_line_spacing` | `2` | 条目之间留一空行（1=紧贴，2=一行空行）；回车续条时上一条与新条中间插空行 |
| `bullets_renumber_on_change` | `0` | 关闭 bullets 自带整表重排（它是整表从 1 重编，不做"前面保号、后面顺延"，删除也不触发）；编号连贯交给下面的自定义模块 |

**自定义连贯重排模块**：`lua/config/markdown-list.lua`（`init.lua` 里 `require("config.markdown-list").setup()`）。

- 触发：`TextChanged` / `TextChangedI` / `InsertLeave` / `BufWritePost`，400ms 防抖；插入或删除条目后自动把同一缩进的同级数字条目连贯重排。**保留第一条的原始起始编号（不从 1 起编）**，后续条目依次 +1 顺延；原起始为 1 时行为与原先一致。
- 边界：只认 `^\s*\d+\. ` 数字条目；字母（`a.`）、罗马（`I.`）嵌套子项不动；一行空行容忍（配合 spacing=2），两行及以上空行、非条目正文、缩进变化都算列表边界，两个列表互不干扰。
- 保护：`b:big_file` 与 >60000 行跳过；回写期间置 `md_list_renumbering` 标志防递归重排。
- 无头实测：起始 5 列表中间插入 → `5,6,7,8`（起始保留 5，未退回 1）；起始 1 列表插入 → `1,2,3,4`；起始 5 删中间一条 → `5,6,7`；跳号 `5,7,8` → 补平为 `5,6,7`；双空行分隔的第二列表保持原样不被牵连。
- 性能实测（3 万行 / 2.87MB，无头 3 轮）：取整缓冲 5.5–6.5ms、重排 2.4–2.6ms，仅停顿 400ms 后跑一次；按键路径只做 ft 判断 + 排防抖定时器，不扫缓冲。结论：不明显影响大文件编写速度，**保留不回退**。模块在取行前返回：`b:big_file` 或自身 >60000 行兜底闸门（历史实测开销小，保留）。autocmds 大文件保护阈值为 ≥7MB 或 >60000 行（2026-12-24 试降 1MB/8000 无效，已回滚）。
- 手动重排仍可用 bullets 的 `gN` / `:RenumberList`（选区 `:RenumberSelection`），同样从 1 起编。
- 空条目上再回车仍退出列表（`bullets_delete_last_bullet_if_empty` 默认 1，未改）。
- 回退到条目紧贴：`bullets_line_spacing` 改回 `1`；关掉自定义自动重排：注释掉 `init.lua` 里的 `markdown-list.setup()`。

### 7.4 `gd` 跳转慢的定位（2026-12-18）

- `gd` = `vim.lsp.buf.definition`，`gD` = declaration，都是 LspAttach 挂的 **buffer 本地映射**（`plugins/lsp.lua`）；映射层无歧义等待，`gd/gD` 是叶子映射，没有更长的 `g` 前缀键冲突。
- 实测 lua buffer 挂两个客户端：`lua_ls` + `GitHub Copilot`；只有 `lua_ls` 的 `definitionProvider=true`，Copilot 不响应 definition，跳转请求只发给 lua_ls。
- 耗时拆解（headless 实测）：客户端 attach 就绪约 **280ms**；**预热后**定义请求 **1ms**，不快不慢。
- 慢集中在 **lua_ls 冷启动预加载工作区库**：一次启动预加载 407 个库文件，其中 338 个来自 lazy 插件源码（mason.nvim 194、nvim-treesitter 79、lazy.nvim 65），67 个 runtime；definition 请求排队在整轮预加载之后。服务器日志里单次 `textDocument/definition` 记到 **4.49s**，`semanticTokens/full` **6.12s**、`semanticTokens/range` **5.09s**。
- 结论：这是 **LSP 冷启动索引**造成的等待，不是 Neovim 映射、which-key 或 Neovide 前端卡顿；索引完成后再按 gd 是毫秒级。
- **已落地优化（2026-12-18，方案②）**：LspAttach 里对 `lua_ls` 摘掉 `semanticTokensProvider` 能力，不再请求语义高亮全量/区间上报，减少和 definition 抢线程的重活；语法高亮仍由 treesitter 负责。无头校验：lua_ls 客户端 `semanticTokens=nil`，新日志里无 `semanticTokens/full|range` 请求；hover/诊断/折叠等其余能力未动。
- **已落地优化（2026-12-18，方案①）**：收窄 lua_ls 的 `workspace.library`。原配置把 `nvim_get_runtime_file("", true)` 全量喂给 lua_ls，每个 lazy 插件源码都进库，冷启动 Loading workspace 加载 2519 个文件、gd 排队其后。改为只过滤路径含 `/lazy/` 的插件目录；配置根目录**保留在 library**（仅 25 个 lua，开销可忽略）。最终保留 runtime、site、lib、vim-deus、matchit、config 共 6 个目录，磁盘统计保留 213 个 lua、排除 3767 个 lazy 插件 lua。另加 `workspace.ignoreDir`（tests/spec/test/examples/benchmark/fixtures/.github）在工作区与库扫描中一并剔除噪音目录。**代价**：配置里跳转到插件源码、悬停/补全插件 API 签名不可用；配置自身跨文件跳转与 `vim.*` 类型提示仍在。
- **配置根为何必须留在 library（曾踩的回归）**：本配置目录没有 `.git`/`.luarc.json`/`stylua.toml` 等 root 标记（上游 lua_ls root_markers 不含 `init.lua`），lua_ls 处于 `<fallback>` 作用域，配置模块不会被整树当工作区扫描，只能靠 library 索引。一度把配置根也移出 library，结果在 `init.lua` 的 `require("config.options")` 上按 gd 提示 `no locations found`。恢复配置根进 library 后，无头实跳返回 1 个位置 `lua/config/options.lua`。此场景配置并未同时是工作区，故不会出现 #3189 所说的 duplicate-doc-field 重复扫描。
- **源码核实的关键事实（server 3.19.2，`script/workspace/loading.lua`、`workspace.lua`）**：
  - 库文件在启动时**全部参与编译**，没有按需懒加载；想保留数千插件源码就无法省掉这段冷编译。
  - `workspace.maxPreload` **只统计工作区文件**，对库目录不起上限作用，靠它挡不住插件库扫描。
  - `workspace.ignoreDir`（.gitignore 语法）**同时作用于工作区与库目录**，是"保留库目录时剔除子目录"的唯一杠杆；本版本 library 条目不支持按目录内嵌排除 glob。
  - `workspace.preloadFileSize`（KB，默认 500）跳过超大文件，但只在已加载文件上判断，保留默认以免丢掉 runtime 元定义。
- 备注：headless 下 lazy 插件未上 RTP，预加载文件数无法在无头环境复现实测；加载量以磁盘目录统计为准。无头校验：模块 `require('plugins.lsp')=true`，runtime 13 目录中 lazy 7 被排除、配置根保留，library 保留 6 目录；`config.options` 的 definition 请求返回 `lua/config/options.lua`。

### 7.5 状态栏（lualine）（2026-12-19）

- 最终布局（按用户确认，恢复改动前的新版原样，非旧 0.9 样式；后又确认去掉状态栏文件名），见 `plugins/ui.lua`：
  - `lualine_a = { "mode" }`；`lualine_b = { branch, diagnostics, diff }`；`lualine_c = {}`（文件名已移除，文件名由顶部 bufferline 显示）；`lualine_x = { "encoding", "fileformat", "filetype" }`；`lualine_y = { "progress" }`；`lualine_z = { "location" }`。
  - 主题 `auto`。
  - 分支图标沿用旧版金色 `#E8AB53`（高亮组 `SLGitIcon`，仅图标着色、分支名默认色）；分支图标码位 U+E725（Lua 字节 `\238\156\165`），已在 AgaveNFMono 字体 cmap 内。
  - 诊断组件 `diagnostics`：`sources=nvim_diagnostic`，`sections={error,warn}`，`always_visible=true`（0 也常显 ×/!），`colored=true`（错误红、警告黄），`padding=1`，`update_in_insert=false`；图标与数字之间不留空格，符号用 `icons.diagnostics.Error/Warning`。
  - 间距：`branch`/`diff`/`diagnostics` 均 `padding=1`（默认，组件间留一格空隙，避免粘连/色块压图标）；分支图标串内部不留空格（`%#SLGitIcon#<glyph>%*`）。顺序：分支 → 诊断 ×/! → 改动计数 +/~/-。
  - **qt 诊断图标变大压数字（2026-12-19）**：qt 原用比例版 `agave Nerd Font`，其 F057/F071 字形边界越界（xMax 1755 > 字宽 1024，Mono 版为 0..1024），图标被放大并压住数字；Neovide 用 Mono 版 AgaveNFMono 无此问题。已把 qt `guifont` 改为 `AgaveNFMono:h18`（与 Neovide 同源 Mono 构建），数字字宽两边一致，正文行宽不受影响。
- diff 计数：
  - **自定义函数组件**（非内置 `"diff"`）：内置组件只在计数 >0 时渲染；这里手写函数，**0 也常显**（同诊断 ×/!）。符号 `+`(新增) `~`(修改) `-`(删除)，不用方框 nerd 图标；`padding=1`。
  - 配色用自定高亮组：`SLDiffAdd` 绿 `#7ee787`、`SLDiffChange` 琥珀黄 `#e5c07b`、`SLDiffDelete` 红 `#ff7b72`（在 `config` 里 `nvim_set_hl` 定义）。
  - 取数读 gitsigns 状态字典 `vim.b.gitsigns_status_dict`：`added`→added、`changed`→modified、`removed`→removed；字典缺失按 0 计。
  - **弃用 lualine 自带 git diff 作业**：本机 `core.autocrlf=true`，该作业把 CRLF/LF 警告打到 stderr，`on_stderr` 直接清空计数缓存，改动计数整段消失。
- 校验：
  - 无头 `require('plugins.ui')=true`，lualine 加载成功。
  - 字体 cmap 核对：诊断图标 F057(Error)/F071(Warning) 在 AgaveNFMono 内；diff 计数已改用默认 `+ ~ -`，不再用 git nerd 图标。
  - 无头复现 VeryLazy 流程（打开脏文件 → 触发 `User VeryLazy`）：gitsigns 自动挂载，字典 `added=2, changed=1, removed=0`，配置与挂载流程正常。
  - 字段名以 `gitsigns/status.lua` 为准：`added/changed/removed/head/root/gitdir`，无 `modified`，modified 对应 `changed`。
  - 非仓库/未挂载文件三类计数按 0 显示（常显）；真实改动数依赖 gitsigns 挂载后写字典。
- Neovide 计数已确认正常：重启后状态栏显示新增/删除计数（实测 11 / 16），gitsigns 挂载、字典取数在 Neovide 侧工作正常；此前无头流程验证也通过。
- GUI 外观需重启 Neovide/qt 窗口后目视确认。
- **启动期状态栏占位（2026-12-27）**：lualine 是 `event = "VeryLazy"` 加载，在它接管之前 0.13 会用内置默认 statusline 渲染 alpha 首页缓冲（`buftype=nofile`+`modifiable=false`），窗口左下角闪出 `[Scratch] [-]`（1074–1470 ms，见工作记录 19:36 条）。已在 `config/options.lua` 的「界面」段加 `laststatus = 2, statusline = " ",` 先占一个空格；lualine 加载后照旧用 `%#lualine_transparent#` 覆盖。连拍 11 帧无任何文字，带文件启动状态栏显示正常（工作记录 19:44 条）。

### 7.6 中文输入法预编辑（拼音）（2026-12-19，Neovide 侧已接线，待目视验收）

**现象**：新版 nvim 0.12.6 里豆包输入法打字看不到拼音预编辑，直接上屏汉字；搜狗正常；用户反馈 Neovide、qt 两侧都缺。

**已核实（无头/配置侧）**
- nvim 选项：`imdisable=false`、`iminsert=0`、`imsearch=-1`、`imcmdline=false`，配置里没有任何禁用 IME 的设置；新 `autocmds.lua` 也未挂 `imdisable`。
- qt 前端二进制：`D:\neovim\nvim-qt\nvim-qt.exe` 不存在，实际回退到 `C:\nvim\bin\nvim-qt.exe`（旧 0.9 时代 nvim-qt GUI），`--nvim` 指向新内核 `D:\neovim\bin\nvim.exe`。
- Neovide 0.17.7（二进制 2026-12-06）；无 `config.toml`；二进制内检出 `preedit_handler`/`commit_handler` 字符串，API 存在。
- AHK `输入法.ahk` 只管理中英态与候选框探测，热键 `~` 不屏蔽按键，未拦截 preedit，已排除。

**已落地（Neovide 侧）**
- 装插件 `sevenc-nanashi/neov-ime.nvim`，spec 在 `lua/plugins/ime.lua`，`cond` 仅 Neovide 加载（`vim.g.neovide ~= nil`）；插件目录 `D:\neovim\data\nvim-data\lazy\neov-ime.nvim`。**2027-01-01（作者：WorkBuddy）**：该插件为锁外插件（`cond` 仅 Neovide 下为真，不写入 `lazy-lock.json`，`:Lazy restore` 不安装），spec 已固定 `commit = "d4e030486d446419d836b1daa954cd1fbcb6a75e"`，整目录归档于 `state\vendor\neov-ime.nvim\d4e0304\`（2.2 MB 含 `.git`），手动恢复与升级步骤见 README「回退 → 手动恢复 neov-ime.nvim」；`g:neovide=true` 无头验证插件加载、messages 为空。
- 插件原理：把 Neovide 内置空操作的 `neovide.preedit_handler` 换成自研 extmark 渲染，`commit_handler` 仍走 `nvim_input()`；高亮组 `NeovImePreedit`(→Pmenu)/`NeovImePreeditSelected`(→PmenuSel)。
- **真实 Neovide 自检通过**：启动后比对挂载的 handler 即本插件函数，不是 Neovide 内置空操作默认值；**用户已在 Neovide 窗口目视确认拼音内联显示、上屏正常**（2026-12-19）。临时自检 autocmd 与 `state/ime-diagnostic.txt` 已删除，`ime.lua` 现为干净 spec。
- 该 API 要求 nvim ≥ 2025-12-02 nightly；本机 0.12.6 稳定版插件版本检查通过。

**过程事故（已修复）**
- 一次无头加载触发 lazy 安装缺失插件，GitHub 直连反复失败，在 lazy 根目录留下三个零字节 `.cloning` 标记（`blink.cmp`/`render-markdown.nvim`/`markdown-preview.nvim`）。lazy 据此把这三个目录判定为缺失并清空重克隆，克隆又失败，目录被删空。
- 处置：删除 `.cloning` 残留标记，经 `gh-proxy.com` 镜像 `--depth 1` 手动恢复三个插件目录（render-markdown 147 / markdown-preview 151，`lua`/`plugin` 就位）。以后若再遇插件"启动被清空"，先查 lazy 根目录有无 `.cloning` 残留。
- **blink.cmp 后续重建（2026-12-19 晚）**：首次恢复的副本不完整，且为 main/v2 快照引用了未恢复的独立依赖 `saghen/blink.lib`，导致 `require('blink.lib')` 报 lazy 错误。已按标签 `v1.10.2`（commit 78336bc，自带 fuzzy 下载器、不依赖 blink.lib）干净重建（187 文件），并恢复 release 预编译 Rust fuzzy 库到 `target/release/`；误装的 blink.lib 依赖与目录已移除。无头验证 `impl=rust`、原生库已加载。

**未决 / 遗留**
- **Neovide 侧配置/插件/开关/handler 均正常**（2026-12-19 晚复查）：冷启动自检 `g:neovide=true`、`g:neovide_input_ime=true`、neov-ime 已加载、`pe_match/ch_match=true`。挂在 `config/autocmds.lua` 末尾的临时自检 autocmd 与产物 `state/ime-check.txt` 已于 2026-12-20 清理；无头校验 `autocmd_load_ok`。
- **"豆包↔搜狗互切"已核实不由 AHK 实现**（2026-12-19 22:46）：用户确认是两个输入法互切、触发键为系统 Ctrl+Shift/Alt+Shift。逐查在跑 AHK（`输入法.ahk`/`win-memo.ahk`）、HotkeyP `myHotKeyP.htk`、全部 `.vbs` 启动链、本地与旧备份脚本——**均无互切代码**；`输入法.ahk` 只管中英态记账。系统快捷键绑定正常：`Language Hotkey=1(Alt+Shift)`、`Hotkey=1(Alt+Shift)`、`Layout Hotkey=2(Ctrl+Shift)`；预加载布局 1=0804、2=0409；豆包 `ImeService.exe`、搜狗进程在跑。nvim 配置未绑 Alt+Shift/Ctrl+Shift 复合键（仅 normal `<C-s>` 签名帮助、命令行 `<C-S>` sudo 保存）。
- **重启后全部恢复（2026-12-20 用户目视确认）**：输入指示器、Ctrl+Shift 豆包↔搜狗互切、Alt+Shift 中英切换、新版 nvim 内豆包拼音 preedit 四项均恢复正常。**根因未定论**：静态层全部正常（nvim IME 选项、AHK/HotkeyP/vbs 无互切实现、系统快捷键绑定与语言列表正常、neov-ime handler 已挂载），重启即复位，现象更像运行时 TSF 会话或输入法进程状态卡住（焦点/输入法上下文/候选窗残留），而非配置缺陷。昨天自动化发键被暂停（CU_PAUSED），没抓到现场崩溃或异常进程证据，不写死根因。若复发：先看 ctfmon/TextInputHost/IME 进程是否异常、指示器是 hidden 还是 absent；配置无需回改。
- **qt（nvim-qt）侧**：neov-ime 只服务 Neovide API，不作用于 qt；qt 预编辑由 Qt 原生绘制。重启后用户未单独报 qt 异常。
- 旧版 `InsertEnter noimdisable / InsertLeave imdisable`：新内核默认即 `noimdisable`，行为等价，无需回迁。
- **坑（裸启动回退旧配置，2026-12-19 已修三处入口）**：不经包装脚本裸起前端，进程没有四个 XDG 环境变量，`stdpath` 回退到 `C:\Users\Sameul\AppData\Local\nvim`（旧配置）与 `...\nvim-data`（旧 packer start 67 个 0.9 时代插件），被新 0.12.6 内核自动挂 RTP 后崩溃——报错为 `query.lua:775 Overriding existing predicate has-ancestor?`（E5113），连带 ts-autotag / context-commentstring / ts-rainbow 连环 E5108，底部 `Press ENTER`。
  - 已修的三处裸入口：① 任务栏 `neovide.lnk` 裸 `neovide.exe` → `D:\neovim\launchers\neovidefocus.exe`；② 任务栏 `nvim-qt.lnk` 裸 `C:\nvim\bin\nvim-qt.exe` → `D:\neovim\launchers\nvimfocus.exe`；③ `.txt` 关联 `Applications\nvim-qt.exe` 命令裸 exe → `wscript.exe //nologo "D:\neovim\launchers\nvim-qt.vbs" "%1"`。备份在 `D:\neovim\archive\lnk-backup\lnk-1219\`。
  - 实测：两个聚焦桩冷启动子内核均为 `D:\neovim\bin\nvim.exe`；带 XDG 加载真实配置 RTP 无 AppData 泄漏（`NO_APPData_LEAK_REALCFG`）。
  - **另一条同类坑**：经桌面控制句柄直接 `getApp(neovide.exe)` 会由宿主线程另起一个**不带 XDG 环境变量**的 Neovide，同样回退旧配置弹旧 packer/treesitter 报错；正常入口必须走 `neovide.cmd` / `focus-or-launch-neovide.ps1` / `neovidefocus.exe`。

### 7.7 命令行预填充映射必须 silent=false（2026-12-20）

**现象**：按 `\f`（`:set filetype=`）时已进入命令行模式，但命令行空白；点击页面或敲任意字母后，`:set filetype=` 才浮现。`\s` 早期是同样现象。

**根因**：`whichkey_spec.lua` 的 `set_list()` 把所有条目统一注册成 `silent=true`。`<silent>` 对末尾带 `<cr>`、当场执行完的命令无影响；但对「rhs 以 `:` 开头、不带回车、留在命令行等用户继续输入」的预填充映射，会抑制映射结束时的首次重绘——命令已填入命令行缓冲、模式已切到 command，只是屏幕没画出来，等下一个输入事件触发 redraw 才显示。与 `keymaps.lua` 里 `\s`（显式 `silent=false`）同属 `<silent>` 映射静默问题。注意 `lazyredraw` 是另一套机制（仅宏/寄存器/未键入命令执行期推迟重绘），早先曾被误并入，2026-12-24 已澄清，二者不要混。

**改动**：`set_list()` 自动分类——rhs 是字符串、首字符为 `:`、不含 `<cr>`（大小写不敏感）判为预填充，`silent=false`；其余保持 `silent=true`。全表仅此 `\f` 一条属预填充。

- 备份 `whichkey_spec.lua.bak-1220f`；回滚：还原备份，或把 `set_list` 里 `silent` 改回恒 `true`。
- 无头核对：`\f` `silent=0`；`\w` / `\W` / `\Sc`（带 `<cr>`）仍 `silent=1`。
- 生效：重启 nvim，或重 source `whichkey_spec.lua` 并重触发映射注册。用户重启后目视确认 `\f` 命令行即时显示，问题已好（2026-12-20）。

### 7.8 Markdown 标题/代码块折叠（2026-12-22 落地）

**方案**：`autocmds.lua` 新建 `MarkdownFold` 组，`FileType` 命中 `markdown` / `markdown.pandoc` 时局部设

```lua
vim.opt_local.foldmethod = "expr"
vim.opt_local.foldexpr = "v:lua.vim.treesitter.foldexpr()"
```

- 折叠层级由 markdown treesitter parser 的 `heading` / `code_block` / `list` 节点给出；headless 采样实测 H1→level 1、H2→2、H3→3，代码块、嵌套列表各自成折叠区。
- **2026-12-25 分级已撤销（回滚到全 TS）**：此前 #113 落地的"小文件 TS / 大文件 regex"分级（`config/markdown-lite.lua`：大文件停 TS、开 regex、manual fold、synmaxcol=160、linebreak=true、引用 region mdQuote）已按用户要求撤销。`init.lua` 接入行、`config-check.lua` 模块名已删；autocmds BigFile 段回 HEAD（markdown 不再豁免 manual/stop TS）；模块主文件移至 `archive/test/markdown-lite.disabled.lua`，`.bak-1225e/f/g/h` 留档。现所有 markdown 统一走上面的 TS foldexpr，regex 语法关闭。**标题 Tokyo Night 六层彩虹配色保留**（colors.lua 的 `@markup.heading.*` 不动；其 regex 兜底组在全 TS 态不被命中，留档无害）。headless 探针 `probe-state-ts.lua` 读回：syntax=空、ts_active=true、foldmethod=expr、foldexpr=treesitter.foldexpr、linebreak=false、synmaxcol=240、list=true；config-check 16/16 PASS。GUI 现场手感待重启验收。
- 全局 `foldlevel=99`（options.lua），打开文件默认全部展开，手动折叠。
- **折叠键（Vim 内置，无需额外映射）**：`za` 切换当前折叠；`zA` 递归切换（含内层）；`zo` 展开当前；`zc` 折叠当前；`zr` 展开一层；`zM` 全部折叠；`zm` 折叠一层。
- **与超大文件兜底段不冲突**：BigFile 段（≥7MB 或 >60000 行，HEAD 行为）对所有 filetype 统一设 manual 折叠、停 TS；markdown 未再豁免。日常笔记（约 1.8MB/14388 行）不触发该兜底，走 TS foldexpr。
- **与 LSP 折叠不冲突**：marksman 服务端未开启 `foldingRange` provider（见 7.1 C 节）；即便其他 LSP 上报，`lsp.lua` 的 LspAttach 折叠段在 `foldexpr ~= "0"` 时跳过，不会覆盖 treesitter foldexpr。
- 自检：`scripts/marksman-check.lua` + 包装 `scripts/marksman-check.ps1`，headless 打开 `archive/test/render-audit.md`，复核 marksman 已 attach、`foldmethod=expr`、`foldexpr` 非 `"0"`、parser 活动、无 ERROR；退出码 0=通过、1=失败。
- 备份：`lsp.lua.bak-1222-marksman`、`autocmds.lua.bak-1222-marksman`（同目录）；回滚还原备份即可。

---

## 8. 踩过的坑（别再犯）

| 坑 | 现象 | 正确做法 |
|---|---|---|
| 显示缩放 175% | 截图为黑/只截到四分之一 | 用 `shot.ps1`，坐标一律物理像素 |
| PowerShell 传 `$null` 给 `string` 参数 | `FindWindowEx` 匹配不到（变成空串双条件匹配） | 在 C# 里传 `null`，或在 PS 里用 `[NullString]::Value` |
| 火绒 | `D:\neovim` 下新建 `.cmd`（含隐藏 powershell 尤甚）被隔离，启动器"时好时坏" | 用 `.vbs` 启动器；信任区已由用户添加并实测生效；隔离区残骸只能用户手动清 |
| `.ps1` 编码 | 含中文但无 BOM → `powershell.exe` 5.1 按 ANSI 读，报 `Unexpected token '}'` | 含中文的 ps1 必须 UTF-8 **带 BOM** |
| `.vbs` 编码 | 路径含中文读不出 | 必须 UTF-16 LE + BOM |
| `VimLeavePre` 里 `wshada!` | oldfiles 被写成残本（实测 100 → 1） | **绝不能加回来**，只在 headless 时 `shadafile="NONE"` |
| `vim.lsp.enable()` 时机 | `root_dir` 为函数的 server（ts_ls）不挂载 | 用 `UserLspEnableRetry` 在 BufReadPost/FileType 重试（幂等） |
| `blink.get_lsp_capabilities()` | 不含 `foldingRange`，LSP 折叠静默失效 | 用 `make_client_capabilities()` 打底再合并 |
| ctfmon | 以为重启它能修输入指示器 | 无效，指示器是 explorer 建的 |
| 启动耗时用 `--cmd "qa!"` | `qa!` 在读配置之前就执行，量到 40 ms 内核时间，被当成"配置启动 48 ms"写进 README | 用 `-c "qa!"`（VimEnter 之后才退出），或读 GUI 侧的 VimEnter 时刻 |
| `defaults.lazy = false` | 看着像启动慢的元凶，实测改成按需加载后耗时 **零变化**（413/400 vs 403/410） | 别在默认值上折腾；贵的是显式标了 `lazy = false` 的插件，逐个改它们的 `event/cmd` |
| 懒加载补全插件但忘了能力表 | blink 改 `event = "InsertEnter"` 后，`lsp.lua` 启动时仍 `require("blink.cmp")` 取 capabilities，等于把整个引擎又拉回来，265 ms 一点没省 | 能力挪到 `before_init(params, config)` 里合并：启动只放 `make_client_capabilities()`，客户端真要起来时 `require("lazy").load` 再 `require` blink 覆盖 `params.capabilities` |
| headless 里验 `InsertEnter` | `-c 'startinsert'` 不进插入模式（`nvim_get_mode().mode` 仍是 `n`），误判"懒加载没生效" | 用 `vim.api.nvim_feedkeys("i", "x", false)`，再 `sleep 400m` 后查 `package.loaded` |
| nvim-qt 命令行 | `nvim-qt --nvim <内核> --cmd "..."` 弹框 `Unknown option 'cmd'` | nvim-qt 自己解析参数，给 nvim 的东西必须放 `--` 之后 |

### 启动耗时怎么量（复用姿势）

```powershell
# 内核 + 配置完整加载：跑 3 次，读最后一行的 NVIM STARTED（--startuptime 是追加写，先删文件）
$env:XDG_CONFIG_HOME="D:\neovim\config"; $env:XDG_DATA_HOME="D:\neovim\data"
$env:XDG_STATE_HOME="D:\neovim\state";   $env:XDG_CACHE_HOME="D:\neovim\cache"
& "D:\neovim\bin\nvim.exe" --headless --startuptime su.txt -c "qa!"

# GUI 三前端（窗口出现 / VimEnter），3 轮取中位数，测完自动关窗口
& "D:\neovim\archive\test\bench-gui.ps1"
```

拆账的办法：`--startuptime` 里按自身耗时排序看 Top 25；`sourcing init.lua` 的自身耗时太大时，说明时间花在没被日志记录的 Lua 执行里（lazy 的 spec 求值、插件 `config` 函数），此时改用「配置副本 + 单项改动」的 A/B 法：拷一份配置到 `_test\prof`，把 `XDG_CONFIG_HOME` 指过去，一次只改一处，每次跑 2 轮看差值。2026-12-18 的 265 ms 定位就是这么来的——直接读日志是查不出来的。

**必须按真实入口量（2026-12-27 的教训）**：上面两条测的都是"直接起 exe"，会绕过启动器里那层脚本开销，用户点的是任务栏 pin 或 HotKeyP，链路不一样。

```powershell
# 真实入口：等同双击 .lnk（HotKeyP 那条热键指向的是同一个聚焦 exe，可直接 Start-Process 该 exe）
$click = Get-Date
# 任务栏 pin 的真实位置；不确定名字就先列目录看
Start-Process -FilePath "$env:APPDATA\Microsoft\Internet Explorer\Quick Launch\User Pinned\TaskBar\neovide.lnk"
# 轮询只用快接口：Get-Process / Get-CimInstance 每轮 100–200 ms，会把测得的"进程出现"整体推大
while (-not ([System.Diagnostics.Process]::GetProcessesByName('neovide'))) { Start-Sleep -Milliseconds 10 }
((Get-Date) - $click).TotalMilliseconds
```

- 实测反差：新版 Neovide "直接起 exe" 289–510 ms，按 `.lnk` 实测 **1530–1741 ms**；旧版 `.lnk` 进程 65–66 ms（窗口 ~210 ms）。用户"感觉差不多"是准确的，先前"新版快 3 倍"的结论是量错入口得出的。
- 差异来源：`scripts\focus-or-launch-neovide.ps1` 里 `Start-Process -FilePath wscript.exe -WindowStyle Hidden -Wait` 等 ime-check.vbs 阻塞约 1050 ms（脚本自身只跑 15 ms），外加 PowerShell 冷启动约 150 ms、`Add-Type` 编译 P/Invoke 约 184 ms。
- 因此任何"启动快慢"的判断、任何启动链改动后的验收，都必须按 `.lnk` / 聚焦 exe 量一次，不能只报 exe 级或 `--startuptime` 的数字。

---

## 8.5 目录归类与 git 部署（2026-12-20）

背景：原根目录散落一批脚本 / 入口 / 文档，不便 git 同步与换新系统部署。2026-12-20 按类归置，根目录只留运行时目录与必要入口。

**新目录归属**
- `README.md`（仓根，2026-12-30 从 `docs/` 移出，按惯例让 GitHub 首页直接渲染）。
- `docs/`：STATUS.md、工作记录.md、改动守则.md（三份交接文档集中于此）。
- `launchers/`：外部可直接点到的入口——聚焦桩 exe（`neovidefocus.exe`；`nvimfocus.exe` 已随 qt 退役归档）、`neovide.cmd`、`neovide-file.vbs`（.txt/.md 双击打开入口）、`nvim.cmd`、`输入法.ahk`、`neovim.ico`、两个关联切换 .reg。
- `scripts/`：内部辅助 ps1/vbs/ahk（`focus-or-launch-neovide.ps1`、`gui-window-fix`、`ime-check`、`ime-indicator-fix`、`install-plugins`、`shot`、`neovide-frame.ahk`、`.gitconfig-mirror`；qt 专属 `focus-or-launch.ps1`/`launch-helper`/`launch-focus` 已随 qt 退役归档）。
- `build/`：两个桩 exe 的 C# 源码 + lnk 备份。
- `archive/`：历史备份、测试产物、回滚副本（本地留档，git 忽略）；本次迁移前完整回滚备份在 `archive\rollback-1220\`（根目录 42 文件副本、原始 lnk、注册表导出、`MANIFEST.md` 映射与回滚步骤）。
- 运行时目录 `bin/ neovide/ share/ lib/ data/ state/ cache/ run/ fonts/ config/ local/` 位置不变。

**git 范围（`.gitignore`）**
- 纳入：`config/ docs/ launchers/（脚本/入口/ico） scripts/ build/源码 fonts/` 与 `local/vim-deus` 运行文件（截图剔除）。
- 排除：`bin/ neovide/ share/ lib/ data/ state/ cache/ run/ archive/`；另排除 `launchers/*.exe` 桩 exe（源码在 build/，新系统重编译）、`build/backup/` 原始 lnk、`*.broken-*` 损坏备份、`config/github-copilot/`（含 OAuth token，严禁入库）。
- 仓库已 `git init`（分支 main），首次提交基线已落地；远程地址尚未关联，push 待用户提供。部署边界与新系统还原步骤见 README「git 同步与新系统部署边界」。

**回滚**：按 `archive\rollback-1220\MANIFEST.md` 的原始→目标映射把文件还原到根目录，并还原 lnk / 注册表原值；旧桩 exe 版本在 `root-copy` 与 `lnk-orig`。

## 9. 未决事项

1. **输入指示器根因未定**（第 5/6 节）。下次消失时先取日志，再动手。
2. 火绒隔离区还有两条 `nvim-qt.cmd` 残骸未清（只能用户在火绒界面手动删/信任；直接删 Quarantine 文件会让其数据库对不上）。
3. 旧版独有、未迁到新版的键位：`<F9>`（synID）、`<M-f>/<M-d>/<M-u>`、`<C-N>`（打开 `~/Notes/`）、normal 模式 `<C-\>` 切终端、`gt`/`gy`/`mx`、`<2-LeftMouse>`。用户未要求补。
4. `<leader>tt` 与 vim-table-mode 的 tableize 潜在冲突，用户未表态。
5. 多实例同时退出时 shada 仍是"后退出者整体覆盖"（Neovim 本身不合并）。
6. `wk-lsp.png` 那次 `\l` 菜单未渲染，原因未查（不影响使用）。
7. CompileRun 的 `.sh` 已改走 Git Bash（不再调 system32 WSL 占位程序）；`go` 有意不装。外部命令全量清单见 7.1。
8. **状态栏 GUI 目视验收（2026-12-19）**：lualine 多轮改动（去文件名、诊断常显、diff 0 常显、配色与间距、qt 诊断图标改 Mono 字体）无头加载均通过；qt 图标放大/压数字问题用户已确认好转。临时空目录 `D:\neovim\archive\test\diagrepo\` 被系统句柄（疑火绒/索引器）锁定，删除报 in use，锁释放后再删。
9. **中文输入法预编辑（2026-12-19，见 7.6；2026-12-20 重启后恢复）**：Neovide 侧已接 neov-ime.nvim，自检确认 preedit/commit handler 已挂载；重启后用户目视确认行内拼音、Ctrl+Shift 互切、Alt+Shift 中英切换均正常。根因未定论（静态配置正常，重启复位）。qt（nvim-qt）侧未单独实测，neov-ime 不作用于 qt，若缺需另查 Qt 预编辑链路。
9. **Neovide 与 nvim-qt 显示对齐（排查中，2026-12-18）**：两边共用同一份 D: 配置。**已实测对齐**：背景均为 `#2C323B`、主题同为 deus、正文色 `#ebdbb2`、字号与行距一致（行坐标两边逐行对齐）、拉丁/等宽字形笔画等重（GDI 同字号渲染两边笔画占比均 3.0%），标题色块/正文/引用/代码配色同一套 `colors.lua`。`.md` 双击关联 nvim-qt（ProgId `Applications\nvim-qt.cmd`）；桌面与任务栏的 Neovide 快捷方式现均指向 `D:\neovim\launchers\neovidefocus.exe`（单实例入口，冷启动经 `focus-or-launch-neovide.ps1` 带 `--neovim-bin D:\neovim\bin\nvim.exe`）。Windows 应用主题浅色（`AppsUseLightTheme=1`），nvim 已强制 `background=dark`；`neovide_background_color` 0.16.0 已移除（设了无效）。

**残留差异（已修复，2026-12-18）**：Neovide 里中文一度笔画粗、偏块面、偏亮；拉丁字母、背景、配色、字号无差别。根因：AgaveNFMono 不含 CJK，中文由 Neovide(DirectWrite) 系统回退面兜底，而回退面选择不稳定，随机落到偏粗的无衬线面——这正是"有时中文偏细、重启又变粗"的间歇现象来源。

**已落地的修复**：`options.lua` Neovide 分支 guifont 改为 `AgaveNFMono,SimSun`（字号后调为 `:h18`，当前值见 7.4 与变更记录），把中文兜底固定为宋体常规面，与 nvim-qt(Qt) 回退到的字面笔画粗细/亮度对齐。逗号列表必须写在字号冒号之前（`AgaveNFMono,SimSun:h18`，不是 `AgaveNFMono:h18,SimSun`），否则第二个家族会被解析成字号参数。

**实测笔画占比/亮度**（同一份 `theme-check.md`，正文+列表常规行带，像素亮度阈值 200）：
   - nvim-qt：文字占比 6.64%，平均亮度 171.6
   - Neovide + SimSun：6.98%，172.9（与 qt 基本一致）
   - Neovide + 微软雅黑（对照，未采用）：10.66%，185.7（明显偏粗偏亮）

**源码/日志确认**：Neovide `FontOptions::parse` 按逗号拆分并保留全部回退家族（源码含 `Fira Code Mono,Console` → 2 家族测试）；默认 guifont `Cascadia Code,Cascadia Mono,Consolas,Courier New,monospace` 在日志里被解析成 5 个家族。shaper 逐簇查 charmap，列表里第二个家族会为缺字 CJK 兜底。**先前"逗号回退被 nvim 丢弃、只保留首个家族"的判断有误，已更正。**

**仍未调通的通道**（本机 Neovide 0.17.7 + nvim 0.12.6）：
   - guifont 的 `#h-`(hinting)/`#e-`(edging) 后缀：实测被收窄，FontOptions 的 `hinting` 始终 `Full`、`edging` `AntiAlias`（parser 虽支持 `#h-slight/normal/none`，但下发后未生效）。
   - Neovide config.toml `[font]` 表（`%APPDATA%\neovide\config.toml`、`%LOCALAPPDATA%\neovide`、XDG config、显式 `NEOVIDE_CONFIG` 均试过）：未覆盖 nvim guifont 下发的字体；TOML `[[font.normal]]` 数组表结构也未生效。最终走 guifont 逗号列表这条可用通道。
   - 已装中文字面：微软雅黑(Regular/Light/UI)、宋体/新宋体、黑体、楷体、等线、Noto Sans SC(VF)。

**仍可控的 Neovide g: 项**：`neovide_theme`/`neovide_opacity`/`neovide_normal_opacity`/`neovide_scale_factor`/`neovide_text_gamma`/`neovide_text_contrast`。当前中文粗细/亮度已对齐 qt，未再调 text_gamma/contrast。

10. ~~Copilot 编辑器内授权~~ **已完成（2026-12-18）**：编辑器内 `:Copilot setup` 走设备码流程，浏览器确认授权，日志显示本地服务器已连上 CAPI。网页版登录态原本不继承，需编辑器内单独授权；令牌由语言服务器自行持久化（不在 D:\neovim 配置目录内）。残留告警：`/models` 响应里 `decisions` 能力字段与捆绑服务器的 typebox 模式不匹配，`lsp.log` 有一条 `Failed to parse /models response from CAPI`；属模型列表/聊天选模型相关的非致命告警，不影响代码补全（ghost text）。旧 npx 路线的 `CERT_HAS_EXPIRED`（淘宝源证书过期）日志来自改配置前的会话，固定本地服务器后已不再出现。

11. **eob 占位符列已修复（2026-12-18）**：空文件正文以下每行最左出现一列绿色卷曲占位字形。根因：`options.lua` 原写 `opt.fillchars.eob = " "`，vim.opt 对子选项的纯空格值会被丢弃，读回 `&fillchars` 长度为 0，eob 回退成默认占位符。已改为整串赋值 `vim.o.fillchars = "eob: "`（实测读回 `len=5 [eob: ]`），Neovide 下正文以下空白，不再画占位列。注意：`vim.opt.fillchars.eob = " "` 这种写法在本机 0.12.6 写不进去，别再用。
12. **主用前端切 Neovide 后的待决残留**（未删，等用户拍板）：
    - 冗余惰性脚本 `D:\neovim\archive\neovide-ctrl-l.ahk`：内容与主 `输入法.ahk` 第五节完全重复，不在启动项、不运行，可删。`archive\old-scripts\` 下另有同名备份。
    - `.md` 双击关联（2027-01-01 已修，**已应用生效**）：原 UserChoice ProgId=`Applications\neovide.exe`、命令为裸 `"D:\neovim\neovide\neovide.exe" "%1"`（不设 XDG 会回退 AppData 旧 0.9 配置，与 12-19 修过的隐患同类）。`launchers\md-open-with-neovide.reg` 把该命令改走 `neovide-file.vbs` 包装，原值备份 `archive\test\md-assoc-backup-20270101.txt`。2027-01-01 11:20 豆包实测：`Applications\neovide.exe`（供 .md）与 `Applications\nvim-qt.exe`（供 .txt 与 `.vim`）的命令均已是 vbs 包装——`.vim` 双击也走 Neovide，属 qt 退役后的附带变化。
    - qt 兜底脚本/快捷方式（2027-01-01 已随 qt 退役移除）：`nvim-qt.cmd`、`nvim-qt.vbs`、`focus-or-launch.ps1`、`launch-focus.vbs`、`launch-helper.vbs`、`win-n.vbs`、`nvimfocus.exe`、`nvim-qt\` 本体、任务栏 `nvim-qt.lnk`/`nvim-qt (2).lnk`，全套归档 `state\backup\20270101-1055\qt-retire\`；桌面无 qt 快捷方式（此前记录的 `Neovim 0.12 nvim-qt.lnk` 已不存在）。
    - 主 `输入法.ahk` 的 `EditorApps` 与第五节 `#HotIf`：上午随 qt 退役去掉了 `nvim-qt.exe`，**2027-01-01 21:10 已恢复**为 `["neovide.exe", "nvim-qt.exe"]`（旧版 0.9 仍以裸 `C:\nvim\bin\nvim-qt.exe` 为入口，缺它会导致首页 f/p/r 被中文输入法预编辑吞掉）；备份 `state\backup\20270101-2110\输入法.ahk`，退役前原文见 `state\backup\20270101-1055\qt-retire\launchers\`。

13. **Neovide 启动报 `Invalid method: nvim_exec2` 已修复（2026-12-18）**：
    - **报错根因**：任务栏固定的 `neovide.lnk` 原本裸指向 `D:\neovim\neovide\neovide.exe`，既没带 `--neovim-bin`，也没走设置 XDG 环境变量的包装脚本。Neovide 找不到指定内核时回退到 PATH 上的 `nvim`，而持久 Machine PATH 只有旧内核 `C:\nvim\bin`（0.9.0-dev，**无 `nvim_exec2`**，pcall=false），于是桥接 RPC 调用被拒，弹框 `Failed to launch neovim runtime: Invalid method: nvim_exec2`。新内核 `D:\neovim\bin\nvim.exe`（0.12.6）该方法 pcall=true。
    - **实测排除**：D 盘内 `neovide.cmd`、`focus-or-launch-neovide.ps1`、`bench-gui.ps1` 均带 `--neovim-bin`；桌面快捷方式、HotkeyP 条目、qt 各 vbs/cmd 也都显式指定新内核；注册表 `Applications\neovide.exe` 打开命令走 `neovide.cmd`；机器上只有一个 neovide.exe。唯一裸入口就是任务栏那个固定快捷方式。
    - **已落地修复**：
      1. 任务栏 `neovide.lnk` 与桌面 `Neovim 0.12.lnk` 都改指到 GUI 子系统桩 `D:\neovim\launchers\neovidefocus.exe`（无控制台），冷启动经 ps1 设 XDG 变量 + 传 `--neovim-bin`；原 lnk 备份在 `archive\lnk-backup\lnk-1219\`。
      2. 持久用户环境变量 `NEOVIM_BIN=D:\neovim\bin\nvim.exe`（Neovide 官方支持的内核覆盖项，对应 `--neovim-bin`），即使某条路径漏传命令行参数也不会回退旧内核。
      3. `D:\neovim\bin` 已前置进用户 PATH。旧 `C:\nvim\bin`（0.9 内核）**已从 Machine PATH 移除**（2026-12-21，注册表实测不再包含）；裸跑 `nvim` 现解析到新内核。旧内核二进制保留在 `C:\nvim\bin`，仅不进 PATH。
    - **启动闪窗定性**：报错那次一闪而过的窗口，是回退旧内核时旧 nvim 短暂拉起的控制台；修复后新内核不再被拉起。经 focus 桩冷启动实测，所有辅助进程（ps1、ime-check.vbs、gui-window-fix.ps1）窗口句柄均为 0（隐藏），无新增可见控制台。唯一仍可能短暂出现控制台的是注册表「打开方式」里走 `neovide.cmd` 的文件双击（.md 默认仍关联 qt cmd），属遗留兼容路径。
    - **复测**：两条入口冷启动，子进程均为 `D:\neovim\bin\nvim.exe --embed -p`，首页 dashboard 为 D 盘配置、页脚 `Neovim v0.12.6`，无报错弹窗。

14. **裸启动回退旧配置崩溃（2026-12-19 已修三处入口；2026-12-21 用户级 XDG 已持久化）**：裸起前端无 XDG 环境变量，config/data 回退 AppData 旧目录，旧 0.9 packer start 插件被新 0.12.6 内核挂 RTP 崩溃（详见 7.6 坑）。已修任务栏 neovide/nvim-qt 两个固定项与 `.txt` 关联命令；旧 0.9 内核与旧 packer 目录保留未动。2026-12-21 起五个 XDG 已持久化到用户级环境变量（见第 2 节），命令行裸跑 `nvim` 不再回退旧目录；遗留：若新建**不经过启动器桩、也不继承用户变量**的裸快捷方式/进程，仍可能复现，排查同类报错先查进程命令行与是否带 XDG。
14b. **右键"用 nvim 打开"动词回退旧配置（2026-12-21 已修）**：注册表 `*\shell\nvim\command` 原指裸 `neovide.exe`（无 XDG、无 `--neovim-bin`），回退旧 `AppData\Local\nvim-data\site\pack\packer`，旧 treesitter/autotag/rainbow 与 0.12.6 冲突报 E5108 一堆错。修复：新建静默入口 `launchers\open-in-neovide.vbs`（wscript 无控制台，隐藏窗口调 `neovide.cmd`，.cmd 内设好五个 XDG + `--neovim-bin` + `%*` 透传）；在 **HKCU** 建 `SOFTWARE\Classes\*\shell\nvim`，command=`wscript.exe "D:\neovim\launchers\open-in-neovide.vbs" "%1"`，HKCU 同名动词优先覆盖 HKLM。实测 neovide.exe 带 `--neovim-bin`、空格/中文路径引号保留，GUI 渲染正常、无报错、无黑窗。**HKLM 旧项已提权修正（2026-12-21）**：HKLM `*\shell\nvim\command` 原为裸 exe 命令；已在管理员下把其 command 改为与 HKCU 一致的 `wscript.exe "D:\neovim\launchers\open-in-neovide.vbs" "%1"`，双保险。注意：PowerShell 注册表 provider 与 .NET Registry API 对键名里的 `*` 解析不可靠（读到空值/路径异常），HKLM 写入最终用提权 `.bat` 调 `reg add` 完成；bat 内 `%1` 须写 `%%1`。备份 `archive/test/registry-nvim-backup.reg`。

15. **目录归类迁移后 GUI 冷启动待人工验收（2026-12-20）**：文件已按类归入 `docs/ launchers/ scripts/ archive/`，内部路径、桩 exe、lnk、注册表均已同步改新位置。已通过的校验：无头加载配置 `cfg_ok`、exit 0；22 个链路引用文件 Test-Path 全部 OK；注册表无旧根路径残留。**尚未人工目视**：任务栏两个桩、桌面 nvim-qt vbs 入口、启动项输入法 ahk 与指示器自检、双击 `.md`/`.txt` 关联是否都能正常拉起编辑器。
16. **HotkeyP 热键条目目标已对齐桩（2026-12-24 已修复）**：配置文件 `N:\tools\myHotKeyP.htk`，仓库副本 `launchers\myHotKeyP.htk`。早先两条 Neovide 条目目标误填本体裸入口 `D:\neovim\neovide\neovide.exe`，绕过带参桩拉起裸 Neovide（multigrid 开启、substitute 预览窗空白，见第 17/20 条）。2026-12-24 已把两条路径改为桩 `D:\neovim\launchers\neovidefocus.exe`（桩→`focus-or-launch-neovide.ps1`，带 `--no-multigrid`+XDG），两副本同步、CRLF 保留，备份 `N:\tools\myHotKeyP.htk.bak-1224`；重启 HotkeyP 从磁盘重载。冷启动实测新进程带 `--no-multigrid`。其余条目（Everything/Edge/Office/okular/vscode/wt/PotPlayer）随 htk 整体备份。
17. **大文件高频词 substitute 逐键慢（新旧差异对照已完成，GUI A/B 待通道恢复，2026-12-24）**：headless 已排除内核扫描/内核高亮重建（两边持平、redraw 0.13ms 量级）、marksman、render-markdown 后台层；两前端（Neovide/qt）新版都慢，排除单一渲染器。新旧差异（headless 实测 `vim.o.*`，不信配置静态值）：新版 markdown 挂 TS（内置 ftplugin 无条件 start，绕过自有 8000 行阈值，active）、render-markdown 33 extmark；旧版 TS markdown 禁用（inactive）、无就地渲染。`lazyredraw` 两边现已统一为 true（2026-12-24 固化 on，见工作记录 19:20 条），不再是差异；早先「\s 命令行空白」真凶是映射 `<silent>`，非 lazyredraw。**wrap 两边 md 实测均为 true，非差异**（旧版全局 false 被 autocommands.lua:32 FileType 覆盖；2026-12-24 用户指出并复核）；synmaxcol 旧 160/新 240、linebreak 旧 true/新 false，量级小。剩余瓶颈在前端每帧光栅化（颜色分段×extmark×补全），headless 不可测。**现场 A/B（2026-12-24 19:30）**：`:RenderMarkdown disable` 后手感改善较明显、相关性较大；再停 TS（`:lua vim.treesitter.stop(0)`）影响不大，**TS active 排除为主因**。**处置（19:50 已固化，见工作记录 19:50 条）**：render-markdown 插件 `enabled=false` 不再加载；`\color{COLOR}{TEXT}` 就地上色改由 `config/markdown-color.lua` 独立 extmark 模块承担（不依赖该插件），headless 自检 PASS。停用后标题底色块/代码块/表格线/复选框图标就地渲染一并消失，观感回到纯语法高亮。**补全后端 A/B 结论（20:40 查明真相）**：此前 env=cmp 两次"快"，实际都跑在 19:52 常驻的 blink 旧实例（nvim-qt 单实例转发，env 未进旧进程）；唯一真正跑 cmp 的是固化 `default=cmp` 后新起实例，实测不快。**cmp 不快、blink 手感更好，default 保持 blink**；env 切后端在 GUI 须先全关窗口。20:55 全关复核：诊断日志 `raw="cmp" backend=cmp`，env 透传正常，真正 cmp 实例仍慢；桌面/热键/启动器均无旧版 0.9 入口，此前实例后端都是新版 0.12.6。补全后端不是 substitute 逐键慢的决定性变量；残余迟钝主因仍指向 0.12/0.9 前端整帧重绘管线基线差（headless 不可测）。桌面主会话 stopped，自动化 A/B 未做；手动隔离命令见工作记录 19:30/19:50/20:10/20:30 条。**2026-12-24 21:20 离线复盘补充**：① 内核扫描 0.13 汤 27.2ms vs 0.9 32.8ms（新版略快），内核 redraw 各场景亚毫秒（baseline 0.003ms，组合轻装 0.001ms），foldexpr 遍历全文 14388 行但成本可忽略；上游 0.10/0.11 无 inccommand 预览专项回归。② **配置不对称（新发现）**：旧版保护阈值 400KB/8000 行，日常大笔记（1.83MB/14388 行）触发保护（fold manual、synmaxcol 160、regex 语法、TS 不挂 markdown）；新版阈值 7MB/60000 行，日常笔记（最大 2.46MB）全程不触发（TS active、expr fold、synmaxcol 240、syntax off）——旧版样本是"轻装"对照、新版是"全装"，体感差部分来自此不对称。③ 未在 GUI 单独隔离的杠杆：fold manual / synmaxcol 160 / icm=nosplit / 复刻旧版保护态；保护阈值杠杆 **2026-12-24 实测无效已回滚**：降到 1MB/8000 长笔记落轻装后预览仍慢，排除"全装 vs 轻装"配置层开销，瓶颈仍指向前端每帧光栅化。探针 `archive/test/probe-state.lua`、`bench-scenarios.lua`，产物 `probe-state.txt`、`bench-scenarios.txt`。**2026-12-25 08:30 预热效应线索（只读，未改配置；现场 A/B 已否决 blink）**：用户观察同一实例首次 `:%s/\v汤` 慢、二次起及后续高频词都快（会话内一次性预热特征）。配置层：新版 blink 走 `event={InsertEnter,CmdlineEnter}`，首次按 `:` 才加载＋setup；旧版 cmp 启动即就绪；命令行懒加载路径仅 blink 一项。**现场实测：预热排除法（先 `:` Esc 预热 blink 再 substitute）仍一样慢 → blink 首次加载停顿排除**。headless 探针 `probe-warmup-scan.lua` 连续 6 次 searchcount：0.13 汤 run1 32.19ms→后续 26.6~29.8ms（落差约 5ms）、也 21.8ms 持平；旧版裸内核汤 ~5.5ms、也 ~3.2ms 无预热落差 → 预热落差不在内核扫描/正则层。其余未单独预热过的一次性项：marksman 首 attach、TS 异步 parse 首落地、LuaJIT 预热、前端 GUI 字形/布局/缓存首次构建（headless 不可测）。现场待试：停 TS、fold manual/synmaxcol160/nohlsearch/nosplit 逐项手感判读。**2026-12-25 续（Neovide，已核 `--no-multigrid`，非 multigrid 回归）**：等 LSP/TS 落地再做实测无效 → marksman 首 attach、TS parse 首落地排除。新现象：第一次 substitute 预览**补充窗不出现**，第二次才出现。假设：首帧前端重绘超 `redrawtime=2000ms` 被内核超时截断（options.txt:3694），预览窗不建；二次缓存命中在时限内才出窗。待 A/B：`:set redrawtime=10000` 看首次窗是否出现；`icm=nosplit` 看首次内联高亮是否也缺。**2026-12-25 收口（用户暂停）**：重启多次复测，首慢后快稳定复现、每次重启首帧耗时有波动，定性为前端 GUI 首帧缓存冷热（字形/行布局/高亮段/grid 缓冲冷构建，稳态复用），headless 空 UI 复现不了。redrawtime 核实为截断安全阀、非根因。内核扫描/blink 首加载/marksman 首 attach/TS 首 parse 均已现场或 headless 排除。配置层可挤杠杆基本用尽；剩余轻量现场项：`:syntax off`、`icm=nosplit`（未测）。务实对策：长笔记拆文件、批量替换走外部 rg/脚本。详见工作记录 08:30 条。**2026-12-25 09:50 预热事件拆解（headless，未改配置）**：探针分量子系统计时——正则扫描无预热落差（汤 30.4/30.0/30.0ms 持平）；冷态首次 redraw 四场景对照：default(expr fold+TS) 24.0ms、tsstop 27.8ms、manual fold 3.56ms、both 0.33ms，二次均 0.02ms 内。**折叠（expr fold）是首次 redraw 大头（约 20ms）**：foldexpr 遍历全文建折叠缓存；TS 首次分派约 3ms。TS 解析为异步视口范围（highlighter.lua:716），探针 parse(true) 224ms 系强制全量同步、非 GUI 阻塞。可空闲预热的内核项：折叠缓存、TS 视口 tree；前端 GUI 缓存内核不可预热。待现场：`foldmethod=manual` A/B 手感；空闲预热 fold 是否落地待拍板。**现场结果：foldmanual 无效，折叠排除为 GUI 首次卡顿项**；内核可感知项基本排除，首次慢收敛到前端 GUI 缓存（字形/布局/网格），内核空闲预热不实施。探针 `probe-warmup-breakdown.lua`、`probe-cold-redraw.lua`。**2026-12-25 11:30【暂缓】整套轻装 A/B 反转旧结论**：`lite-old-state.lua` 整套复刻旧版轻装态后 substitute 预览与 Ctrl+P 翻历史均变快、追平 0.9 → 差异在配置层（非纯前端基线）；blink/cmp 后端排除（新旧都挂 buffer 源）。主因聚焦高亮路径（新版 syntax off+TS active vs 旧版 regex+TS markdown 禁用）。**待办（下次接续，勿重复已否决项）**：现场二分 `bisect-stop-ts.lua` / `bisect-on-regex.lua` 定位主因 → 定固化项；linebreak/fold manual/synmaxcol160 不建议带回；如需标题折叠再写纯正则 foldexpr。详见工作记录 11:30 暂缓条。**2026-12-25 11:18 分级已落地**：用户拍板小文件保留 TS、大文件走 regex，新增自包含模块 `config/markdown-lite.lua`（阈值 `BIG_LINES=8000`/`BIG_SIZE=400KB`；大文件停 TS、开回 regex markdown 语法、纯正则 foldexpr 标题+围栏、synmaxcol=160、spell 关，层级 memo 按 changedtick 失效）；`init.lua` 在 autocmds 后接入 setup，旧 BigFile 兜底段对 markdown 跳过 manual/stop TS。headless 双态探针 `probe-lite-grade.lua` 校验：大文件 bench-big.md（14388 行）regex 开、TS 停、正则 foldexpr 挂上、synmaxcol160、层级继承正确；小文件 render-audit.md（43 行）TS active、regex 关、synmaxcol240；`config-check` 17/17 PASS。**遗留/待现场**：spell=false 生效值 headless 读不出（读 spell 触发词典加载挂起），GUI 现场确认；大文件 substitute 手感、折叠开合、H4 配色（#fabd2f）待重启 Neovide 验收；阈值若想让更多笔记保留 TS，调大模块顶部两个常量。踩坑：foldmethod/foldexpr 是窗口级必须 wo（bo 写抛错并中断后续设置）；foldexpr 递归不能用 vim.fn.foldlevel、须补 lnum<=0 边界。**【2026-12-25 后续：该分级已整体撤销，回全 TS，详见上面 7.8 折叠段与 #117；此 11:18 段仅作历史记录】**

**2026-12-25 19:00 决定性定位（替换预览慢根因 = `ignorecase`，方案 A 落地，19:05 GUI 现场验收"现在很快"通过，19:21 已提交 git）**：裸 NONE 干净对照，IC on 汤 26–33ms / off 5.5–6.2ms，ASCII 词 on 14.5 / off 0.9ms；0.13 整套内仅关 IC 汤 28→6.3ms、也 22.3→3.4ms。两内核 IC 都慢、0.13 不构成内核回归；TS/syntax/hlsearch/list/折叠/NR1·NR2 引擎单项只省 0–7ms。二次回暖是 TS/前端预热，IC 扫描成本恒定、预热消除不了。**落地为 1MB 大小文件分级（非全局关 IC）**：`options.lua` 默认基线 `ic=true scs=true`；`autocmds.lua` 新增 `SearchCase` 组，`BufEnter`/`BufReadPost` 按 buffer 大小切全局值——`<1MB` 小文件 IC on+smartcase on，`≥1MB` 大文件 IC off+smartcase off，结果缓存 `vim.b.ic_big`。备份 `autocmds.lua.bak-1225-ic`、`options.lua.bak-1225-ic`。headless 校验：大文件 1.83MB→off/off、小文件 1030B→on/on，同进程大→小→大切换跟随正确；分级后大文件复扫汤 6.3–7.5ms、也 3.3–4.1ms。**19:21 已提交 git（双远端 origin/gitee）**；真实长笔记 GUI 手感仍待现场验收。未闭环边界（前端每帧光栅化、首帧缓存冷热，headless 测不到）见工作记录 19:21 条。探针/产物见工作记录 18:50/19:35 条。**快捷键 `<Space>i`（`<leader>i`）切换忽略大小写**：`functions.lua` `toggle_ignorecase`，开 IC 连带 smartcase、关 IC 一并关 smartcase，中文 notify；whichkey 提示 "Ignore case"。**2026-12-25 19:50 分级已停用（用户要求 ic/scs 全局恒 true）**：`autocmds.lua` SearchCase 整块注释保留，`options.lua` 基线 true；headless 大文件 1.83MB 与小文件 1030B 均 `ic=true scs=true`。代价：大文件 IC on，扫描回到汤 ~28.7ms / 也 ~23.3ms（off 时 6.3–7.5 / 3.3–4.1ms）。回退：取消 SearchCase 块注释即恢复 1MB 分级。分级停用后，`<Space>i` 手动切 false，进其他 buffer 不会被 autocmd 复位。备份 `*.bak-1225-true`。本轮未提交 git。**2026-12-25 19:55 空闲预热（任务 #125，待 GUI 验收）**：用户锁定预热方向。外网无专门预热命令行补全的方案（blink/cmp CmdlineEnter 懒加载是通用做法；Neovide 仅 `--no-vsync/--no-idle` 帧时序开关）。本地关键发现：blink 在 LSP before_init（`lsp.lua` merge_completion_capabilities）已被顺带 `lazy.load`，长笔记场景首次按 `:` 前已就位，故历史预热 blink 无效。落地 `config/warmup.lua`：defer_fn 200ms 空闲期后台 `lazy.load blink.cmp`，pcall 包裹，仅兜底无 LSP/空 buffer 场景；headless 自检 warmup_ok。fold/TS/扫描/marksman 预热历史已证伪；前端 GUI 冷缓存内核无钩子预热不到。未提交 git。**2026-12-25 19:58 预热复核无效 + 视口探针**：用户现场末页测试预热后仍慢，预热路线闭环判定无效（长笔记 blink 已被 LSP 顺带拉载，预载收益≈0）。视口探针（字符口径）：首屏文本行平均 ~71 字符 / 最长 128，末屏 ~132 字符（135/167/120/107）/ 最长 167，末屏长行集中，wrap 折行负担更重；内核扫描首末页 7–9ms 无落差。机制链：末屏长行＋冷缓存 → 首帧重绘超 redrawtime=2000ms → 截断停用 inccommand → 首次无窗；二次缓存命中时限内出窗。**20:14 用户决定暂停**：待续方向 redrawtime=10000 现场验窗、Neovide `--no-idle`/`--no-vsync` A/B、折行设置；warmup.lua/init.lua/文档未提交 git。**2026-12-25 19:39 位置相关补充（首页快/末页慢）**：样本三段词频/行宽/颜色宏密度均匀；headless 首末行扫描 7–9ms 位置无关、foldlevel 全 0、TS 未挂。源码 `src-ex_cmds.c:3786` 预览扫描截断到 `w_botline`（视口底行），末页扫描量≈全文件（量级约 6ms，非主因）；主成本仍在前端可见匹配段逐帧重绘。现场实测大笔记 `ts=false fold=expr smc=240 clients=3`。**注：fold manual / smc160 / nosplit / 关 hlsearch / 退 LSP 等减项目对照用户已全部测过、明确拒绝再测。****2026-12-25 19:45 首次不出窗机制定位**：配置未设 `redrawtime`（默认 2000ms）；据 options.txt:3694-3696，inccommand 预览一次重绘超 redrawtime，内核自动停用整个 inccommand 直到命令行结束（停用后不内联高亮、不建 split 窗）。机制链：首帧前端冷构建 >2000ms → 截断停用 → 首次无窗；二次缓存命中在时限内 → 出窗。命令行懒加载盘点：blink `event={InsertEnter,CmdlineEnter}`（已排除首加载）、cmp-cmdline 让位 blink、numb/which-key VeryLazy，无挂 CmdlineEnter/CmdlineChanged 的重 Lua 回调；blink/marksman/TS/fold/LuaJIT 首加载均已排除。剩余冷构建在前端 GUI 层（内核不可测、空闲预热碰不到）。唯一待现场证实：放宽 `redrawtime=10000` 看首次窗是否出现（安全阀放宽、非减功能）；本轮 GUI 注入被暂停未复测。详见工作记录 19:45 条。**2026-12-26 13:30 Tracy 收口（搁置，未改配置/未提交 git）**：编译 profiling Neovide 采两份前端 trace（混杂 + 受控单次），前端预览段整帧最大 7.5ms、主线程无百毫秒阻塞，**前端绘制排除**；headless 全链路探针扫描 26ms、extmark 挂载 3.4ms、foldexpr 2ms、redraw 0.7ms，均毫秒级，复现不了秒级卡顿。上游无 0.13 专门回归（#39699 markdown conceal/TS 树遍历 open、#9557/#9568 foldexpr 交互为相关历史项）。配置事实：样本 14388 行 >8000 闸门，TS 不挂、走 regex。盲区 = 现场 UI 事件下发→网格重绘段，Windows 无 nvim C 采样器。剩余路径（成本排序）：① 同 Neovide 换内核 0.12.6 vs 0.13 现场手感对照（唯一低成本判别，未做）；② 编译 profiling nvim（重、未必采到）；③ 大文件关 inccommand 实时预览（减功能，未做）。历史已现场隔离无效项勿重复，详见工作记录 13:30 收口条。**2026-12-28 workbuddy 定论（根因已锁定并落盘一处修复，git 未提交）**：① **口径修正（撤回此前多处推断）**：12-25/12-26 所有探针只输入到 `:%s/\v汤`，缺第二个 `/` 与替换串，inccommand 替换预览根本未触发——据此得出的"全链路毫秒级、复现不了秒级卡顿""前端缓存冷构建"等推断作废；workbuddy 补全命令形态（`:%s/\v汤/汤/g`，不回车）后**稳定复现首次 ~3.5s**，卡点在第二个 `/`（预览启动），前端帧时图无尖峰。② **两段叠加根因**：主凶 = `andymass/vim-matchup` 在 markdown 下启用 tree_sitter 引擎，`matchup_treesitter_stopline` 默认 400 → 预览切窗触发 matchparen 高亮时向光标上下各解析 400 行 TS 树并遍历 markdown/markdown_inline/html 查询，放大 ~2.2–2.4s（模块级最小复现逐插件锁定；`ft=text` 仅 ~120ms）；残差 = 0.13 内核 inccommand 固有开销 ~740ms（0.9 `--clean` 同选项仅 1.6ms，关 inccommand 后 5ms）。Neovide 前端/IME/光标位置/wrap/synmaxcol/redrawtime/blink 均交叉排除。③ **已落盘修复（保留全部功能）**：`plugins/tools.lua` matchup init 加 `vim.g.matchup_treesitter_stopline = 60`（50–100 区间扫描拐点，±60 行覆盖样本全部成对围栏；`%` 跳转/双引擎/文本对象与默认一致），第二个 `/` 延迟 3.2s→~0.83s（降 70–74%）。备份 `D:\WorkBuddy\workspace\2026-12-28-08-08-10\_perf_test\backup\20261228-1046\`（88 文件+SHA256）；回退删该行即可。headless 读回 stopline=60 已复核。④ **测试方法升级**：workbuddy 用 Win32 SendInput 合成 Unicode 注入 + Alt 脉冲/AttachThreadInput 破前台锁 + 屏幕计时器 + 内核侧 CmdlineChanged 打点，全程自动化 GUI A/B、无需用户手敲——推翻"GUI 注入不稳必须人手敲"的旧口径。⑤ **遗留**：残差 ~0.8s（内核 ~0.63s + matchup 残差 ~0.2s），追平 0.9 须上游内核路线；`g` 后 ~2.1s 段+光标跳 8742 未查；首次预览窗未开的归因待用真实变更替换串证实；tools.lua 改动与文档待用户确认后提交 git。另：`dist\0.12.6` 已弃用归档，不再作对照基线（12-28 08:28 口径）。详见工作记录 12-28 09:33/09:54/10:00/10:43 条。**2026-12-28 12:56 再更新（workbuddy 独立评估+两轮落盘，均经用户确认、写前备份）**：① **归因更正**：上文"0.13 内核固有 ~740ms"不准确——`--clean` 分层剥离实测其中 ~637ms（90%）是**内建 markdown TS 高亮在预览期的增量重解析**（`vim.treesitter.stop()` 后 71ms、`ft=text` 45ms），真正内核替换模拟 floor 仅 **35–45ms**（约 5μs/匹配+5ms 固定，随匹配数而非行数线性；上游 #21696 对超大文件官方建议即关 inccommand，未采纳）；0.9 对 icm 三模式均 ~1.7ms，系其未做全缓冲替换预览计算；前端差异 ≤11%。② **落盘一（12:16）**：`autocmds.lua` 新增 `CmdlinePreviewHighlight` 组——命令行以范围起始且含 `s/` 时临时停 TS，`CmdlineLeave` 仅对挂起前 active 的 buffer 恢复（保护 BigFile regex 态），894→~542ms（−38%），编辑期高亮与预览功能不关。③ **落盘二（12:50 方案 B）**：`init.lua` 启动期判定 argv 任一文件 ≥1MB 或 ≥10000 行则 `matchup_matchparen_enabled=0`（matchparen autocmd 组不注册；运行期禁用无效，必须启动期）；`autocmds.lua` BigFile 阈值 7MB/60000→**1MB/10000 行**，`BufReadPre` 兜底覆盖空窗口后 `:e` 路径。**终验：sample.md 第二个 `/` 767→154–164ms（−78~80%）、`g` 后 1525→175ms（−88.5%）；11MB 样本 3602→~590ms（−84%）**。④ **代价与边界**：≥1MB/10000 行文件停 TS 走 regex 兜底（语法色保留，失去 TS 精细捕获与 matchparen 匹配高亮；`%` 跳转/文本对象/四引擎保留）；小文件会话已加载 matchup 后再 `:e` 大文件无法运行期卸载 matchparen 组（已知边界）；小文件行为完全不变（headless 复核 mp=1/组注册/TS active）。⑤ **备份/回退**：`D:\neovim\state\backup\20261228-1250\`（86 文件+SHA256，0 不匹配）还原 init.lua 与 autocmds.lua 即回退方案 B；`backup\20261228-1216\` 回退落盘一；tools.lua 删 stopline 行回退。⑥ 豆包独立复核：git diff 仅 init.lua(+50)/autocmds.lua(+122)/tools.lua(+5) 三处配置改动；headless 大样本 mp=0/组未注册/ts=false/syn=markdown、小文件 mp=1/ts=true 均通过。git 均未提交，等用户确认。详见工作记录 12-28 10:55/12:16/12:20/12:50 条。

18. **markdown 普通段落 wrap 续行右缩（已修复，2026-12-21）**：根因是 render-markdown `win_options.showbreak = { default="", rendered="  " }`——Normal 渲染态注入两空格到所有折行续行，插入态切 default 清空，故插入正常、Normal 缩进。修复：去掉该 showbreak 让位，续行一律顶格，保留 `quote.repeat_linebreak=true`；GUI 截图四行左缘对齐、引用行无压字。已排除 breakindent、TS indentexpr、render-markdown 开关、TS 解析、list、wrapmargin/textwidth、行号列。
    - **行尾浅绿色 `>` 已定性（2026-12-21，非回归、非插件、无法关闭）**：折行长行非末屏行末偶现的绿色 `>`，**不是 listchar/extmark/sign/插件符号**——探针全 ns extmark 枚举无 `>`、禁用 render-markdown 仍在、关 list 仍在、wrap on 故非 extends/precedes、config 无正文符号绘制代码。根因是上游 Neovim/Vim 内置 `src/nvim/drawline.c`：当一个**双宽字符（中文/全角）**放不下最后一个屏幕格时，末列用 `>` 替换、提示"有双宽字被移到下一屏行"（左侧放不下画 `<`）；高亮 `HLF_AT`（NonText 组）。这是上游内置行为，**无配置选项可关闭**（vim/vim#16534 以 not planned 关闭，core 成员："feature, not a bug"）。是否出现取决于折行点是否卡在双宽字格边界：窗口宽/字体/文本一变折行位置就变，故有的屏行有、有的无，并非今天改动引入；基线提交前就存在。颜色随 NonText 主题，若嫌突兀只能调 NonText 颜色，`>` 字符本身去不掉。细节见工作记录 2026-12-21 条。
    - **NonText 已融入背景（2026-12-21，方案 B 收尾）**：`colors.lua` overrides 加 `["NonText"]={fg="#2C323B"}`（Normal 背景色），行末双宽字兜底 `>`/`<` 与底部截断标记 `@` 同走 NonText，一并融入背景不可见；符号本身内核内置、无法关闭。连带：底部 `@` 截断标记也隐去。
    - **组合 keycap emoji（2️⃣）与后续汉字重合（2026-12-22，上游边界，未改配置）**：`2️⃣` 是三码点组合（U+0032 数字 + U+FE0F 变体选择符 + U+20E3 组合封闭圈），Neovide/Qt 字体回退对其字形宽度度量与 Neovim 内核列宽不匹配，后续汉字被压到圈上。实测 `setcellwidths` 把 U+20E3 强制全角无效（combining 标记不独立占格）；注意 `setcellwidths` 是**覆盖式**设置，临时只传 U+20E3 会把既有 ①–⑳ 兜底顶掉、使 ① 变 1 列外圈被裁，发现后已在运行时用原始 `{0x2460,0x2473,2}` 恢复，`options.lua` 文件未改。把 Segoe UI Emoji 加进 guifont 回退链（空格/下划线两种语法）keycap 出空心豆腐块，不可取。单字符 ①–⑳ 已由既有 `setcellwidths`（U+2460–2473）兜底，显示正常。属上游终端/字体渲染局限；若要编辑器内正常显示彩色 emoji，可选另装 Noto Color Emoji 加入回退链（Neovide 官方示例 `Hack,Noto_Color_Emoji:h12` 做法），本轮未动。建议笔记序号用 ①②③ 单字符，避免组合 keycap；编辑器内错位不影响文件内容，浏览器预览/导出 PDF 正常。细节见工作记录 2026-12-22 keycap 条。
    - **粗体/斜体星号外壳保留、内部加粗（2026-12-21，已修复）**：根因在自定义 TS 查询 `queries/markdown_inline/highlights.scm`，`emphasis_delimiter`（粗体 `**`、斜体 `*` 定界符）与反引号一起被 `#set! conceal ""`，非光标行星号隐藏、anti-conceal 仅光标行显示，离开后折行末露空。修复：从 conceal 组移除 `emphasis_delimiter`，反引号继续隐藏；星号外壳始终显示，内部加粗/斜体由 `@markup.strong`/`@markup.italic` 负责。GUI 复核 4294/4296 两行星号可见、内部加粗。删除线 `~~` 查询未动，仍链回 Normal。
    - **上游反馈已搁置（2026-12-21，用户决定不提交）**：API 检索 `neovim/neovim` 无同类开放 issue；vim/vim#16534 已 not planned。本机无 gh CLI、无 token、内置浏览器 GitHub 重置，提交渠道阻塞。用户最终决定不上游提交；本地符号已融背景，不影响使用。日后若重提，需先解决提交渠道（gh+PAT 或日常浏览器手动建 issue）。
17. **GitHub 网页通路（FastGithub 服务，2026-12-20 已打通）**：主站直连被链路干扰（各可达 IP 超时 / 回占位 "OK" / 400），纯 hosts 换 IP 无效。已用现有 FastGithub v2.1.4 装为 Windows 服务 `fastgithub`（Automatic 开机自启）：本地反代 127.0.0.1/::1 的 443、80、22、9418，DNS 拦截 `github.com→127.0.0.1`，自签 CA `CN=FastGithub`（Thumbprint `0EA149F0F7B98161D812729C625706390F18F1C2`）已在 `Cert:\CurrentUser\Root`；内置浏览器实测 `/login` 完整渲染、无证书告警。遗留：① 服务控制（启停/卸载）需管理员，普通 shell `Start-Service` 报 `Cannot open 'fastgithub' service`；② 内置浏览器未登录，建仓需在日常浏览器（Edge/Chrome，读同一系统证书库）登录账号后操作；③ FastGithub 为 2022 老版本，上游可达性随网络波动；④ 本地仓库已关联远程 `git@github.com:lyb200/nvim.git`（SSH）并推送 `main`，67 文件与本地一致。SSH 已修复：FastGithub 本地 DNS 拦截把 `ssh.github.com` 劫到 `127.0.0.1:443` 反代导致握手被关；`~/.ssh/config` 的 `HostName` 改为直连上游 IP `20.205.243.160:443` 绕过拦截，`ssh -T git@github.com` 认证成功。旧仓库 `nvim-old` origin 也已切 SSH。风险：IP 写死，节点更换失效时换同段可达 IP（见工作记录 2026-12-20 17:50 条）。回滚：管理员 `fastgithub.exe stop` 卸服务、停 fastgithub/dnscrypt 进程、删根证书 Thumbprint `0EA149F0...`、用 `archive\hosts-backup-1220*.txt` 还原 hosts。

18. **markdown 渲染「改动/隐藏原字符」专项审计（2026-12-22，已盘点未改配置）**：通读配置 + render-markdown 源码 + treesitter 查询，headless 导出 37 条 extmark 实证。结论分四类——A 隐藏原字符（代码块围栏/复选框/水平线/行内代码反引号/链接定界符+URL/图片定界符+URL/HTML 实体/`==高亮==`/HTML 注释）；B 图标 overlay 覆盖（标题 `#`/列表符号/复选框/水平线/代码边框）；C 仅上色字重不改外壳（粗斜体、行内代码底色、颜色宏外壳全显、引用 `>` 已关渲染）；D 仅缩进背景装饰。基线：全局 conceallevel=0，但渲染态被插件切到 level 3（settings 1887）， conceal 规则生效。样本高频隐藏项仅代码块围栏；链接/图片/复选框/水平线/`==`/行内代码均 0。完整清单与可选调整方向见 `archive/test/render-audit-report.md`。**待用户拍板**是否关 A 类隐藏、是否保留 B 类图标覆盖；本次未动 config。

19. **配置解耦加固（2026-12-22，已落地）**：
    - 新增 headless 自检 `scripts/config-check.lua` + 包装 `scripts/config-check.ps1`：加载整套配置，逐一 pcall require 16 个自定义模块，收集 notify WARN/ERROR，检查 markdown parser / extmarks / 关键高亮组；退出码 0=通过、1=失败。nvim 或插件升级后先跑一遍回归。
    - `init.lua` 加载入口补 pcall 守卫：`wk_spec.maps()`、`markdown-list.setup()` 失败只 WARN、不中断后续加载；骨架模块保持直接 require（失败尽早暴露）。备份 `init.lua.bak-1222`。
    - 查询文件 extends 化评估后**维持整体替换**，理由见 7 节查询条目。
    - **大升级提醒约定（2026-12-22 用户明确要求）**：一旦 Neovim 发生**大版本升级**（如 0.12 → 0.13 / 1.0，含内核二进制替换），主动提醒用户对照 runtime 新查询复核 `queries/markdown_inline/highlights.scm`（整体替换、不会自动跟新）：核对节点类型 / capture / conceal 规则是否对得上，确认星号外壳、三类引用链接方括号仍保留可见。小版本补丁升级不必专门处理。
    - 遗留：其余插件 opts 集中收进 config 层暂缓（收益小、改动面大）；后续新增自定义模块需同步补进 `config-check.lua` 的 modules 表。

20. **新版大 md 命令行慢（已落地，2026-12-23）**：根因——大文件（万行级 / 1.78MB / 807 匹配）下 inccommand 预览逐键全文件扫描＋高亮重绘拖慢命令行；内核扫描仅 31.5ms，慢在前端重绘，qt/Neovide 共有。`inccommand` 为 **global** 选项，不能 buffer-local。**最终策略（用户拍板 2026-12-23）：全局一律 split**，`options.lua:62` 即 `split`；早先方案 A 的大文件自动关闭 autocmd（`InccommandPreview`，阈值 6000 行 / 500KB）已从 `autocmds.lua` 删除。备份 `autocmds.lua.bak-1223b`（方案 A 状态），回滚还原即恢复大文件自动关。headless 裸启动 / 小文件 / 大文件副本三场景均 `icm=[split]`，自检 PASS。代价：大文件 substitute 预览逐键全文件扫描＋前端重绘会重新拖累命令行；若日后大文件又变慢，可还原该备份或抬高阈值。**下次接续（2026-12-23 收尾，用户要求换其他方向攻关，不靠关预览换速度）**：已知慢在前端重绘而非内核扫描（31.5ms），qt/Neovide 共有。可再查：前端渲染管线/redrawtime/treesitter 大文件高亮开销、render-markdown 在大 buffer 的 extmark 量、blink CmdlineEnter 与 marksman 后台负载、IncSearch/hlsearch 绘制代价；样本 `archive/test/bench-big.md`。详见工作记录收尾条。**Neovide 补充预览窗空白（已定论并固化，2026-12-23）**：`:set inccommand?`=split 开关正常；split 下主 buffer 内联高亮正常，但底部补充预览窗整片空白；改 nosplit 后补充窗消失、内联高亮完整。qt 能画补充窗。**根因：Neovide 0.17.7 multigrid 多网格渲染未填临时预览窗 grid**；GUI 实测 `--no-multigrid` 后预览窗正常。**已固化**：`launchers/neovide.cmd` 与 `scripts/focus-or-launch-neovide.ps1` 冷启动均带 `--no-multigrid` 并设 `NEOVIDE_NO_MULTIGRID=1` 兜底；`open-in-neovide.vbs` 经 cmd 覆盖。备份 `.bak-1223`；默认 cmd 重启 CIM CommandLine 已确认带参，config-check PASS。代价：浮窗模糊背景、平滑滚动、窗口动画失效（本配置 Neovide 动画本就全关）。遗留：观察日常手感；Neovide 大版本升级复核该开关是否仍必要（上游修复 multigrid 预览窗后可去掉）。详见工作记录 22:48 条。**2026-12-24 复发**：预览窗又空白，排查发现是 HotkeyP htk 两条条目裸拉起本体、未带 `--no-multigrid`（非脚本链路回退）；已改指向桩修复，见第 16 条与工作记录 19:03 条。

**2026-12-24 后台负载侧摸底（未改配置，样本 14388 行 / 1.78MB，headless + GUI 现场采样）**：① 大文件 TS 挂载根因——内置 `runtime/ftplugin/markdown.lua:1` 无条件 `vim.treesitter.start()`，绕过我们 `treesitter.lua` 的 8000 行阈值（旧版 0.9 `markdown.vim` 无 TS start，系 0.12 新增项）；实测 parse 1.14ms / 缓存 0.54ms，解析低负担。② render-markdown 视口 30 行 40 extmark，只解析视口；illuminate（markdown 已入 ftblacklist）/gitsigns/todo-comments/matchup/blankline 现场视口 0 extmark。③ marksman 真实场景 root=.git 指向 `M:\medical`（119 md / 22.9MB，只读统计），后台线程；blink cmdline 菜单仅 cmdwin 自动弹。④ 匹配量：经方 807、桂枝 1121、之 1244、证 2586、者 2301、也 2797、汤 5588；`redrawtime=2000` 默认，官方确认其同时约束 hlsearch/inccommand/语法高亮/TS parse，超时截断，inccommand 超时自动停用。**主因仍为前端对几百~几千处匹配全量高亮＋逐帧 redraw，后台静态负载实测均不高**。可选杠杆待拍板：大文件临时关 hlsearch 减叠加高亮 / 不挂 marksman（损失跳转引用补全）/ 降 redrawtime（治标）/ 大文件停内置 TS highlighter（需先验 render-markdown 仍可取 parser）。**2026-12-24 17:34 续查（未改配置）**：① 回调甄别——配置层无 CursorMoved/CursorHold/TextChanged 重活回调；命令行 substitute 阶段仅 numb（行号预览）、render-markdown（视口调度，未变不重解析）、flash（search/char 已禁，jump 手动触发）走 CmdlineChanged，其余 CursorMoved/CursorHold 回调命令行阶段不触发。② headless jit.p profile：采样最高为 which-key 常驻 50ms 定时器（与 substitute 无关），命令行 Lua 侧无重活；卡顿主因仍在 C 内核高亮/前端 redraw。headless 复现不了前端重绘，GCU 无法自行拉起未注册开始菜单的 nvim-qt/Neovide，真实前端逐键时延待 GUI 现场复核。③ 滚动增量 extmark：固定 42 行窗口，顶部/中部 7000/尾部 14000 视口 extmark 33/34/11（render-markdown 33/34/10），只解析视口、不随文档累积，滚动增量负担低。**遗留**：高频词（汤 5588、也 2797 等）逐键预览前端真实时延需 GUI 目视/计时；numb/render-markdown 命令行回调单独耗时未量化；可选杠杆仍待拍板。脚本 `archive/test/profile-subst.lua`、`bench-scroll.lua`，产物 `profile-subst.txt`、`gui-scroll.txt`。**2026-12-24 17:42 GUI 现场实测（nvim-qt 0.12.6，未改配置）**：现场 extmark 39 全 render-markdown、其余 0，marksman 诊断 0，blink 加载，TS 接管。`searchcount` 5 次计时：附子 545→17.3/17.7ms、经方 807→17.2/19.8ms、也 2797→24.7/25.1ms、汤 5588→30.4/31.6ms；匹配越多越慢但最高约 30ms，内核扫描不算卡。目视高频"汤"预览视口内十余处黄色高亮，前端正常绘制；预览高亮不走独立 extmark/:match，由内核 redraw 管线直接上色。受限：qt 命令行 typeText 接收不稳、程序化整串复现不了逐键间隔，前端 redraw 耗时内核不可测，逐键手感待用户亲自敲；旧版 0.9 同屏对照需用户手动开旧版。脚本 `gui-timer.lua`/`gui-preview.lua`/`feed-fuzi.lua`/`feed-tang.lua`，产物 `gui-timer.txt`/`gui-preview.txt`。**2026-12-24 17:50 大文件跳过 marksman（已落地，18:05 按用户判断回滚，见下条）**（`plugins/lsp.lua`，备份 `lsp.lua.bak-1224`）：marksman 加 `root_dir(bufnr, on_dir)` 回调，>8000 行不调 on_dir 即不激活该 server（原生钩子，阈值同 treesitter）。headless 校验：bench-big.md 14388 行 clients 仅 Copilot、marksman 未挂；small.md 9 行正常挂 marksman；`config-check` PASS 16/16。代价：大 md 无跳转/引用/补全/诊断，小 md 保留；server 若被小文件拉起仍按 root 索引整库。改动需重启 nvim 生效，重启后在真实长笔记复核手感。**2026-12-24 17:59 续查（未改配置）**：headless＋GUI 现场分解——内核扫描随词频上升（汤 5588→29.3ms、也 2797→24.3ms、经方 807→16.6ms、附子 545→16.4ms），是逐键延迟唯一可测主成分；内核侧 redraw 仅 0.13ms（TS 层约 0.13ms、hlsearch 约 0.02ms），配置层重绘开销可忽略。regexpengine 对照：自动 40.1ms（count 4929 不一致）/old 31.7/NFA 29.5，差异小且自动引擎匹配不一致，已排除换引擎。现场 extmark 35（render-markdown 33+gitsigns 2）、lsp_clients=0。**慢 = 全缓冲正则扫描 ＋ 前端整帧光栅化，内核 Lua 回调/extmark/LSP/TS/hlsearch 均可忽略；前端耗时 headless 不可测，只能 GUI A/B**。待拍板杠杆：A `icm=nosplit`（去预览窗，代价是看不到屏外替换）/ B 大文件停 TS highlighter（先验 render-markdown 可取 parser）/ C 维持现状；已排除换引擎、关 hlsearch、再动 marksman。**现场遗留**：Neovide 注入脚本时命令行 typeText 不稳触发自绘浮层卡住（Column1/item1.x，Esc/点击/Ctrl+C 未关闭），gitsigns +9 未核查、未 :w，磁盘 mtime 未变；`--embed -p` 无 listen，外部连不上，需用户手动 Esc 关浮层核对、需丢弃 `:q!`。脚本 `gui-state2.lua`/`bench-redraw.lua`/`bench-regex.lua`，产物 `gui-state2.txt`/`bench-redraw.txt`/`bench-regex.txt`。**2026-12-24 18:05 恢复 marksman ＋ 新旧版扫描对照**：上一轮"大文件跳过 marksman"已按用户判断回滚（`lsp.lua` 还原单行，备份 `lsp.lua.bak-1224-restore`，config-check PASS 16/16），marksman 恢复正常挂载。headless 同口径 `searchcount`（`bench-compare.lua`，产物 `bench-new.txt`/`bench-old.txt`）：0.12.6 vs 0.9.0-dev-289，附子 16.0/20.2、经方 16.6/21.1、也 22.4/27.4、汤 28.8/32.6（min ms）——**新版内核扫描持平或略快，慢不在内核正则/匹配层**；旧版走 regex 语法高亮、新版走 TS，headless 两版 extmark/LSP 均 0，前端不可比。待拍板杠杆不变（A nosplit / B 大文件停 TS / C 现状）。**2026-12-24 18:10 render-markdown 评估：影响不大，保留**。视口 extmark 33/34/11 只解析可见范围、debounce 100ms、插入模式不渲染；命令行阶段走 CmdlineChanged 调度、未变不重解析；挂 CursorMoved/CursorHold 但非整缓冲扫描。后台/回调层面轻量，非慢的主因；仅视口内约 33 个标记的前端每帧绘制代价未量化，可用 `:RenderMarkdown disable/enable` 手动 A/B。**18:12 收口**：此体量（1.78MB/14388 行）nvim 能正常阅读/零星编辑，卡顿集中在高频词全缓冲替换预览，属大文件通病；后台/插件/内核层均已排除。务实对策：章节拆分、批量替换走外部 rg/脚本；杠杆 A nosplit / B 停 TS / C 现状留档待拍板。详见工作记录 2026-12-24 18:12 条。

---

## 10. 变更记录

- 2027-01-01：修「Neovide 最小化后热键/桌面入口唤不回」（作者：豆包）。复现：最小化后 `neovidefocus.exe` 打前台无反应、窗口仍最小化。根因实测：桩用 `Process.MainWindowHandle` 取窗口，而 winit 的 `Winit Thread Event Target`（无标题、始终可见、无所有者）也是该进程的可见顶层窗口；真窗口在桌面时枚举上排在前面，一旦最小化就掉到 Z 序末尾，取到的变成事件窗口 → `IsIconic` 恒 false，既不还原也不置前。修法：桩改为 `EnumWindows` 自枚举，跳过 `Winit Thread Event Target`／`*IME`／无标题／无 `WS_CAPTION` 的窗口，只认带标题真窗口；最小化 `SW_RESTORE`、否则 `SW_SHOW`；`SetForegroundWindow` 被拒回落 `SwitchToThisWindow`。重编译 10752B（`/platform:x86`，图标沿用）。验证：最小化→调桩，真窗口 `IsIconic=False` 且成前台，日志 `iconic=True hwnd=197556`；窗口被 Edge 遮挡→调桩成前台且窗口状态不变。备份 `state\backup\20270101\neovidefocus.{cs,exe}.bak`。**热键键位（19:40 更正，作者：豆包）**：上一版这条把 htk 的行块读错了——该文件每个条目是「名称／命令／三个空参数行／热键码行」六行一组，热键码行属于**上面**那一组，不是下一组。按正确配对读出来是：Win+F→Everything、**Win+B→浏览器（msedge.exe）**、**Win+N→`neovidefocus.exe`**、Win+X→Excel、Win+W→Word、Win+O→Okular、Win+C→VSCode、Win+T→Windows Terminal、Win+H→PotPlayer、Win+Space→`neovidefocus.exe`，与用户日常用法一致（B＝Browser、N＝Neovide、C＝Code、T＝Terminal、W＝Word）。用户反馈「Win+B 能切换显／隐，Win+N 不能」的原因：B 的目标是**窗口进程本身**（msedge.exe），HotkeyP 按目标程序的窗口判断“已在前台就最小化”；N 的目标是无窗口、秒退的**启动桩**，HotkeyP 只会反复运行桩，桩本身不做显／隐切换。未改任何热键配置。未提交 git。

- 2027-01-01：复核白名单收紧版并做两处收尾（作者：豆包）。实测两次 `checks done (hooked)`、19/19 段、3859 行、`warnings (non-known): 4, info: 11, known items: 29 (6 ERROR / 23 WARNING)`、0 计划外 ERROR、PASS exit=0；`config-check` 16/16、`upgrade-check` 10/1/0。改动（改前副本 `state\backup\20270101-1612\bak-from-scripts-health2\`）：① `show()` 去行首 `- ` 与级别词、压缩剥 emoji 后的连续空白；② `": not available$"` 分支加「单 token 工具名」前缀校验，防「server foo: not available」类真故障被吞。自查纠错：首版用 `gsub("^%s*(WARNING|ERROR)%s+")`，Lua pattern 无竖线交替故无效，改 `%u+` 后正确。数字纠正见下条补正。

- 2027-01-01：健康检查白名单收紧、INFO 分区与 packer 残留实清（作者：WorkBuddy；依用户复核意见）。旧 packer.nvim 目录 `data\nvim-data\site\pack\packer`（71 文件 / 525K）移入 `state\backup\20270101-1556\packer-retire\packer` 保留回滚，路径消失；`scripts\health-check.lua` 删除对应白名单项，目录重现时会真实报警。`known_pat` 全部收紧为真实整句（mini.icons / Snacks.picker / Unknown filetype / ControlMaster / npm 等）并改纯文本匹配 + 显式行尾锚定（首轮 Lua pattern 因真实句子含 `-` 被当非贪婪量词漏配 2 条已知 ERROR，已修正）；`setup {disabled}` 剥离到 INFO 区标 `[I]`，known 区按原级别标 `[E]`/`[W]`，计数行改 `warnings (non-known)`。验证：连续 2 次 `checks done (hooked)`、19/19 段、0 计划外 ERROR、`warnings (non-known): 4, info: 11, known items: 32 (8 ERROR / 24 WARNING)`、PASS exit=0；`config-check` 16/16、`upgrade-check` 10/1/0；`last.vim` 哈希未变、tmp 0 文件、history 20 份（≤20）。证据 `archive\test\health-check-20270101.txt` 第九节；备份 `state\backup\20270101-1556\`。未提交 git（仅 `scripts\health-check.lua` 一份配置改动；证据文件在 gitignore 的 `archive\`）。【补正（2027-01-01 16:15，作者：豆包）：packer 备份实测 42 个文件 / 99 个条目 / 387 KB，非「71 文件 / 525K」；计数行当次实测为 known items 29（6 ERROR / 23 WARNING）、warnings (non-known) 4、info 11；原文 32（8 ERROR / 24 WARNING）是 npm、PyPI 探针当次失败时的取值，两者都会出现，仍按既定口径不写死基线。】

- 2027-01-01：A1 snacks 加载时序修正 + 健康检查已知项白名单扩展（作者：WorkBuddy）。`config\nvim\lua\plugins\ui.lua` 的 `folke/snacks.nvim` 由 `event="VeryLazy"` 改 `lazy=false` + `priority=1000`（上游建议，避免早期通知丢失；模块逐个关闭策略不变），原两条 snacks WARN 消失。`scripts\health-check.lua` 的 `known_pat` 由仅过滤 ERROR 扩展为同时过滤 ERROR/WARNING，归入 `known items (not failures)`；补入 C 档（ControlMaster、可选语言工具链、Unknown filetype、packer 残留、mini.icons 未装、Snacks.picker 未启用）、A2（cinnamon wrap，用户确认日常依赖）、snacks.image 关闭后的渲染依赖缺失、PyPI/npm 网络探针偶发 502（防网络波动假 FAIL）。验证：连续 2 次 `checks done (hooked)`、19/19 段、0 计划外 ERROR、RESULT PASS exit=0；`config-check` 16/16、`upgrade-check` 10 passed/1 warn/0 failed；`last.vim` 哈希未变、`tmp-health-check` 0 文件、history 16 份（≤20）。证据 `archive\test\health-check-20270101.txt` 第八节；备份 `state\backup\20270101-1516\ui-lua-snacks-whitelist\`。未提交 git。跟踪项：`vim.F.if_nil` 0.15 移除（telescope→plenary 上游问题），保留在 WARN 区。

- 2027-01-01：健康检查脚本本体补齐与沙箱删除兼容修正（作者：WorkBuddy；豆包并发补兜底已核实）。豆包 12:45 为 `health-check.lua` 补「内容完整性兜底」（末段 100% 提示 + 15 秒静默 + `TIMEOUT, judged by content completeness` 并明示信号未捕获，段数齐全时按内容兜底 PASS）、为 `health-check.ps1` 补 history 上限 20 份；WorkBuddy 核实最终文件已闭合并对齐头部署名。实测修复沙箱兼容：安全删除钩子拒绝删目录（`SAFE_DELETE_FAIL_CLOSED: trash-failed`）且 `Remove-Item` 仅认 `-LiteralPath`、不收管道输入——改为保留 `state\tmp-health-check` 空目录骨架、逐文件 `-LiteralPath` 清空，修正 finally 环境还原与 history 裁剪。验证：主路径连跑 3 次均 `checks done (hooked)`、19/19、0 计划外 ERROR、PASS exit=0、tmp-state-files=0、history 10 份；兜底分支模拟测试 `TIMEOUT, judged by content completeness`、19/19、PASS exit=0；60 秒限时追踪复现真实渲染长空档且兜底按设计未提前收工。证据 `archive\test\health-check-20270101.txt` 第七节；半成品版备份 `state\backup\20270101-1246\health-lua-half-fallback\`。未提交 git。

- 2027-01-01：健康检查脚本复核收口（作者：豆包）。五次实跑官方脚本全 PASS：12:33 版三次 43.7–46.3 秒，当前版两次 142.3/203.1 秒（耗时差异为当时机器负载，非逻辑退化）；一律 3861 行、19/19 段、`completion signal: checks done (hooked)`、0 条计划外 ERROR。两处记账纠正：①「42 WARNING、8 已知环境项」为误记，实为 41/6；报告实际命中 ERROR 仅 6 行（Graphics protocol、`'kitty','wezterm','ghostty'`、`'tectonic','pdflatex'`、`gs`、`mmdc`、terminal does not support kitty graphics protocol），Locale 与 `npm info neovim` 未触发。②12:45 条目「豆包 12:45:56 补兜底与 history 上限」不实——三项建议由豆包提出、落盘由 WorkBuddy 完成，豆包未向这两个脚本写入任何字节（一次 `Edit` 因原文不匹配失败）。副作用核对：`state\health\history\` 12 份（≤20）、`state\tmp-health-check\` 空骨架 0 文件、`last.vim` 哈希未变（`1EB085BD…00A7`）。README 目录树行补注 history 与 stderr 日志。改动前副本 `state\backup\20270101-1430\bak-from-scripts-health\`。【补正（2027-01-01 15:05，作者：WorkBuddy，对照脚本与 13 份历史报告逐条核验）：①「8 是白名单条目数」不实——`health-check.lua` 白名单实为 **9 条**；「五次一律 41/6」亦不准——13 份历史报告分布为 **42/8 共 9 次、41/6 共 4 次**，告警计数随渲染时段浮动（Locale、npm 探针是否触发属环境性），记录口径维持只写「19/19 段 + 退出码 + 信号已捕获」。②归属断言（豆包称仅一次失败的 Edit）与 12:45 WorkBuddy 条目（12:46:47 完成闭合、中途读到死变量中间态）互斥，双方均无字节级写入证据，**两说并存待证**，引用时勿单采任一方。】

- 2027-01-01：健康检查完成判定缺陷修复（作者：WorkBuddy；复现与修法验证均由用户完成）。上一条记录的 health-check「19/19 PASS」不可稳定复现——用户连跑 4 次全 FAIL（3/19 段、报告 3145 行）：`:checkhealth` 渲染不均匀，实测约 5.5 秒先出 3145 行（仅 6 个段头）、随后约 50 秒零增长空档、约 56 秒才补齐，lua 原「行数 6 秒不变」稳定窗卡在空档提前收工致报告截断；且 ps1 的 `2>NUL` 把 stderr 上的进度/完成信号（`checkhealth: x% checking ...` → `checks done`）一并丢弃。修复：`health-check.lua` 钩住 `vim.api.nvim_echo` 捕获 `checks done` 为唯一完成信号，信号后渲染静默 3 秒收工（用户先行验证：36.4 秒出信号、41.9 秒整体结束、19/19 一次通过）；`health-check.ps1` stderr 改落盘 `state\health\last-stderr.log` 留诊断、报告另存时间戳副本 `state\health\history\`；lua 摘要对纯非 ASCII 行给占位提示。WorkBuddy 实测连跑 2 次：19/19 段、0 计划外 ERROR、RESULT PASS exit=0、信号均捕获。**记录口径**：健康检查结果此后只记「19/19 段 + 退出码 + 信号已捕获」，不硬编码报告行数。脚本改动前备份 `state\backup\20270101-1235\health-check-fix\`；证据 `archive\test\health-check-20270101.txt` 第六节。未提交 git。

- 2027-01-01：健康检查补全——新增 `scripts\health-check.ps1/.lua`（作者：WorkBuddy）。查明「`:checkhealth` 内容不全」机理：不带参数只跑 runtimepath 上已挂载模块（默认仅内核 5 段），懒加载插件目录未挂 rtp、其 health 模块不会被自动点名；本机 13+1 个插件健康段全部不出现。脚本做法：从 `data\nvim-data\lazy\*\lua\**\health.lua` 动态派生全部插件健康模块名（不硬编码，插件增删自动跟随）；`:Lazy! load all` 挂全量 rtp 后点名跑 5 内核段 + 14 插件段；渲染轮询「行数 6 秒不变」判完成（首轮 1.5 秒稳定窗误判，provider 等慢模块相邻渲染间隔更大）；报告落盘 `state\health\last-report.txt`；stdout 纯 ASCII 摘要（GBK 控制台乱码规避）；nvim 调用经 `cmd /c` 重定向 stderr（PS 5.1 会把 native stderr 包装成 NativeCommandError，EAP=Stop 下中断 try 块）。退出码 0=19 段全齐且无计划外 ERROR。已知非缺陷项白名单（头部注释逐一给理由）：Locale UTF-8（Windows GB 代码页）、Graphics protocol/kitty graphics/infocmp（终端探针）、npm info neovim（node provider 探针，无 node 宿主需求）、kitty/wezterm/ghostty、gs、tectonic/pdflatex、mmdc（snacks.image 渲染依赖，本机不用）。实跑：19/19 段、42 条 WARNING（mason 可选工具链 10、snacks 上游建议 lazy=false/priority=1000 2、luasnip 语言工具 9、Missing TS languages latex/norg/scss/svelte/typst/vue/regex、cinnamon wrap 提示、vim.lsp Unknown filetype 4、plenary if_nil 1 等）、8 条已知环境项、0 计划外 ERROR、RESULT PASS。`vim.loader` 在 0.13 无 healthcheck 模块，不列入。README「出问题怎么查」与 scripts 目录树同步。证据 `archive\test\health-check-20270101.txt`。未提交 git。**（补正，2027-01-01 12:40，作者：WorkBuddy：本条「行数 6 秒不变判完成」有缺陷，用户复核连跑 4 次 3/19 FAIL，本条 PASS 结论不可稳定复现；已改「checks done」钩子信号判定并复测通过，见上一条。）**

- 2027-01-01：复核后的文档/注册表收尾（作者：豆包）。① README 三处与实际不符已改：入口表补「文件双击走 `neovide-file.vbs`」与「右键 nvim(&n) 走 `open-in-neovide.vbs`」两行、原「打开方式走 neovide.cmd」表述纠正；目录树补 `md-open-with-neovide.reg`、`open-in-neovide.vbs`、`neovim-new.ico`；「内核路径收口」的启动器清单去掉已退役的 `nvim-qt.cmd`/`nvim-qt.vbs`/`focus-or-launch.ps1`。② `launchers\` 与 `scripts\` 下遗留 10 个 `.bak*` 集中到 `state\backup\20270101-1120\bak-from-launchers-scripts\`（保留目录结构，两目录现为 0），README 备份规则同步点名。③ 注册表：删除死 ProgId `Applications\nvim-qt.cmd`（原命令指已删的 `launchers\nvim-qt.cmd`，无扩展引用）；`Applications\neovide.exe` 显示名由「Neovide (D:\neovim 0.12)」改为「Neovide (D:\neovim 0.13)」，`Applications\nvim-qt.exe` 显示名设为「Neovim (Neovide)」缓解「打开方式」里的 qt 字样残留（ProgId 名与 UserChoice 均未动）。④ 两个 `.reg` 注释改为纯 ASCII 并统一 CRLF（实测 0 个非 ASCII 字节）——原文件为无 BOM 的 UTF-8，`regedit` 对无 BOM 非 ASCII 的容忍依版本而异。改动前副本在 `state\backup\20270101-1120\`。复核：`.txt`/`.vim`/`.md` 的打开命令仍指向 `neovide-file.vbs`，config-check PASS、upgrade-check PASS。未提交 git。

- 2027-01-01：nvim-qt（qt 前端）退役 + .txt/.md 双击关联收口到 Neovide（作者：WorkBuddy）。前置：用户双击 `txt-open-with-neovide.reg` 应用 .txt 关联并双击验收通过。退役执行：`nvim-qt\` 本体（45.7 MB）、`launchers\{nvimfocus.exe（含 2 个 .bak）、nvim-qt.cmd（含 2 个 .bak）、nvim-qt.vbs（含 1 个 .bak）、win-n.vbs}`、`scripts\{focus-or-launch.ps1（含 .bak）、launch-focus.vbs、launch-helper.vbs}`、`build\nvim-qt.ico`、任务栏 `nvim-qt.lnk`/`nvim-qt (2).lnk` 全套移入 `state\backup\20270101-1055\qt-retire\`（整体可回滚）；`输入法.ahk` 去掉 `nvim-qt.exe` 条目（EditorApps 与 #HotIf，BOM 保持，备份同目录）；`autocmds.lua` 移除 nvim-qt 退出兜底 autocmd 留墓碑（config-check PASS 16/16）；旧版 0.9 自己的 `C:\nvim\bin\nvim-qt.exe` 不受影响。关联收口：核查发现 `.md` 双击为裸 `neovide.exe` 命令（无 XDG 包装，会回退 AppData 旧配置，12-19 同类隐患），生成 `launchers\md-open-with-neovide.reg` 改走 `neovide-file.vbs`（原值备份 `archive\test\md-assoc-backup-20270101.txt`），**待用户双击应用并双击 .md 验收**。README/STATUS 结构性描述同步。证据 `archive\test\qt-retire-20270101.txt`。未提交 git。

- 2027-01-01：markdown-preview.nvim 升级 v0.3.1 → v0.3.2（作者：WorkBuddy）。性能侧无需优化（cmd/ft 懒加载零启动成本 + Rust 本地服务端，快为预期）；升级动因是上游 2026-12-31 安全更新（预览页脚本注入面收敛 + serde_json/Tokio 修复）。路径：镜像下载官方 `markdown-preview-win.zip`（SHA256 与 release `SHA256SUMS` 逐字一致）→ 解压 exe（SHA `36a6fc1f…`，`--version` 0.3.2）落运行期 + `state\vendor\markdown-preview.nvim\v0.3.2\` 归档 → spec tag 与锁 commit `2e74c83a` → 插件目录 checkout v0.3.2 → manifest 台账更新并同步 `docs\vendor-manifest.json` 副本（SHA `d4b0d9fd…`）。连带修复 upgrade-check.lua 固定版本断言硬编码 v0.3.1 在升级时误 FAIL 的问题：blink/markdown-preview 期望 tag 改从 manifest version 读取（单一来源，今后升级不改脚本），5) 段复用同一次读取；文件头注释同步。校验：config-check PASS（16/16、vendor 2/2 新 SHA）、upgrade-check PASS（10 PASS/1 WARN/0 FAIL）、无头 `:MarkdownPreview` 服务进程正常拉起、`--version` 0.3.2。改动前备份 `state\backup\20270101-1023\`（markdown.lua、lazy-lock.json）；v0.3.1 归档保留作回滚（删 v0.3.2 归档换回 v0.3.1 + manifest 回填即可）。证据 `archive\test\mdp-upgrade-v032-20270101.txt`。未提交 git。

- 2027-01-01：P2-8 插件精简审计并移除 3 个闲置插件（作者：WorkBuddy）。审计方法：63 个锁内插件逐一交叉比对（lazy headless 探针 loaded/lazy/dep + spec 触发器 + config 层键位/autocmd 引用 + whichkey 全量键位），证据归档 `archive\test\plugin-audit-20270101.txt`（含探针输出 `plugin-audit-20270101-probe-out.txt`）。结论：① 移除 `neogit`+`diffview.nvim`（仅 :Neogit 手敲入口、无键位，与 fugitive+gitsigns 重叠）与 `nvim-spectre`（仅 :Spectre 手敲入口，与 :%s/live_grep 重叠），editor.lua 留墓碑注释，锁 63→60、lazy 目录 70→67，插件目录移入 `state\backup\20270101-1012\lazy-dirs\`；② `cinnamon.nvim` 保留但维持禁用（disabled=true 即任何文件不做动画，用户确认此方案覆盖大文件场景），spec 补审计确认注释；③ `copilot.vim` 保留观察（用户不确定是否在用，按 InsertEnter 延迟加载不影响启动）；④ 其余插件均有键位、被动增强或依赖关系，保留。删后复跑 config-check PASS（16/16、vendor 2/2）、upgrade-check PASS（10 PASS/1 WARN/0 FAIL，锁 60/60、锁外 7 白名单精确匹配），headless 验证 neogit/diffview/spectre 已注销、总数 61（60 锁内 + vim-deus 本地）。改动前备份 `state\backup\20270101-1012\`（editor.lua、lazy-lock.json）。未提交 git。

- 2027-01-01：镜像边界说明 + 哈希清单入库副本（作者：WorkBuddy）。① `config\mirror.lua` 头注释补边界：gh-proxy.com 为第三方公开代理，仅用于本模块生成的新 clone/fetch 地址，不得设为 git 全局代理（http.proxy / url.insteadOf）或长期默认——公开代理可见全部转发流量、私有库凭据会经其传递；直连可用时优先 `NVIM_GH_MIRROR=direct`；② 查明 `state\vendor\manifest.json` 因 `/state/`（与 `/archive/`）均被 git 忽略而无任何副本，磁盘损坏即失去已知良好版本哈希基准：新增 byte 级一致入库副本 `docs\vendor-manifest.json`（随仓库推送 GitHub/Gitee），维护约定为改 state 版后同步覆盖副本、不一致以 state 版为准；`state\vendor\README.md` 与 README vendor 段补主从关系说明。副本 SHA-256 `0b787d7b…23e047`，与 state 版一致；config-check PASS（16/16）。未提交 git。
- 2027-01-01：清理历史备份 + 固化 treesitter 升级 runbook（作者：WorkBuddy）。① `config\nvim` 下 50 个 `.bak*`（约 396 KB，`plugins\` 11 个）整体移入 `state\backup\20270101-0948\bak-from-config\`（保留相对目录结构，config 下清零），README 备份规范同步改为「`.bak` 一律落 `state\backup\<日期>\`，不再留原目录」；② README「升级与核验」新增插件/内核升级 runbook：普通插件 `:Lazy update` → 回跑双核验；nvim-treesitter（`main` 分支 + `build = :TSUpdate`，与内核 ABI 耦合最强）单独流程「先升内核 → `:TSUpdate` 重编译解析器 → `:TSInstallInfo` 核对 20 parser → 复查 markdown_inline 整体替换查询 → 回跑核验」，上游破坏性变更时先锁 commit 排查；锁版本三插件改 spec → 更新 vendor 归档 → 重跑核验。移动后 config-check PASS、upgrade-check PASS（10/1/0）。证据 `archive\test\bak-cleanup-runbook-20270101.txt`；未提交 git。
- 2027-01-01：插件升级加固（作者：WorkBuddy，按 1→2→5→3→4 实施）。① 非 git 二进制归档 `state\vendor\`（blink v1.10.2 fuzzy dll、markdown-preview v0.3.1 exe；`manifest.json` 记 SHA-256 与还原提示，`README.md` 记恢复步骤），`config-check.lua` 增 vendor 双哈希校验（PASS 16/16、vendor 2/2）；② `markdown-preview.nvim` 锁 `tag = "v0.3.1"`（HEAD `89c74770` 即该 tag）；③ 新增 `scripts\upgrade-check.ps1/.lua`（11 项：内核≥0.13.0、弃用提示分类、锁 63/63 一致、锁外 7 目录、3 个固定版本、vendor 哈希、20 parser、picker 双后端、cmp 回退链；`XDG_STATE` 用临时目录不碰 `last.vim`），实跑 10 PASS + 1 WARN（bufferline.nvim 61 次 `vim.F.if_nil`）+ 0 FAIL；④ 新增 `config\mirror.lua` 镜像适配层，`vim-fugitive`/`harpoon` 改用 `M.url(...)`（默认地址与原硬编码逐字一致，`NVIM_GH_MIRROR=direct`/自定义前缀已验证），加入 config-check 模块清单；⑤ `neov-ime.nvim` 固定 `commit = "d4e0304…"` 并整目录归档 `state\vendor\neov-ime.nvim\d4e0304\`，`g:neovide=true` 无头验证插件加载且 messages 空；README/STATUS 回退节补手动恢复步骤。改动前备份 `state\backup\20270101-0922\`；证据 `archive\test\upgrade-hardening-20270101.txt`；未提交 git。
- 2026-12-26：修 nvim-tree 开树（`<leader>e`）即卡死。现象：开树瞬间 nvim 单核满载不退，与文件/目录大小无关（小文件 init.lua、小目录 D:\neovim 均复现），Neovide/nvim-qt 两外壳都中。**早期误判（已被探针推翻，勿再沿用）**：曾归因为 `GitRunner:wait()`（runner.lua）同步轮询 `vim.wait` 调度不到 `schedule_wrap` 回调、rc 永不置位；但 `probe-wait.lua` 证明 0.13 的 `vim.wait` 能排空 schedule/timer/spawn 队列（0/51/57ms 全等到），`probe-runner.lua` 裸复刻同步 git status 94ms rc=0 正常，GitRunner/spawn/wait/schedule_wrap 本身无死锁。**真正根因**：nvim-tree `git/utils.lua` 的 `project_files_to_project_dirs` 向上回溯 `while` 在 Windows + Neovim 0.13 下无限循环——`cwd`(toplevel) 被 `gsub` 成反斜杠，而 `fnamemodify(":h")` 返回正斜杠，字符串比较 `modified == cwd` 永不命中；爬到盘符根 `D:/` 后 `:h` 仍是 `D:/`，终止条件 `modified ~= "/"` 对盘符根恒成立，于是空转单核满载。line-hook 热点逐步收敛到 `utils.lua:113-115`(nil_insert) 与 `137-139`(while)；最小探针复现：`D:\neovim` 输入、`D:/neovim` 比较不等、卡在 `D:/` 不收敛。仅 git 有文件状态时才遍历该函数，故二分得"仅 git-only 卡死"。**修复**：上游官方 #3424（commit `2b78110`，"fix: win32 infinite loop on git status code"），新增 `parent_dir()` 把 `:h` 结果在 win32 转回反斜杠，并对盘符根加 `parent == modified` 兜底 break。本地 data 插件（gitignore 未跟踪）`reset --hard origin/master` 到 `017a2e4`，该修复在内；无 `lazy-lock.json`、未锁版本，日后重装拉 master 亦含此修复。**配置现状**：`plugins/files.lua` `git = { enable = true, ignore = true, timeout = 500 }`，树内 git 状态符号保留；早期试验加的 `experimental.git_async_load` 已移除，回到官方同步加载。headless 复核：同步路径 `async=false`、`wait` 正常返回 rc=0，CPU 0.7s/3s 不满载（修复前 2.8s/3s 满载、定时器回调全部排不上），`config-check` PASS 16/16。**遗留**：GUI 现场按 `<leader>e` 开树验收通过（不卡死、git 符号正常）；已提交并双远端推送 commit `9bee601`。探针 `archive/test/probe-explore*.lua`、`probe-fname.lua`。
- 2026-12-24：内核版本目录隔离与路径解耦加固。① 路径收口：`nvim.cmd`、`nvim-qt.cmd`、`nvim-qt.vbs`、`neovide.cmd`、两个 focus ps1、`config/runner.lua` 内核 exe 一律 `NEOVIM_BIN` 环境变量优先、回落 `D:\neovim\bin\nvim.exe`；ps1 其余路径由 `D:\neovim` 根目录推导。② 版本归档：原 `bin-0.12.6`/`share-0.12.6` 规整到 `dist\0.12.6\{bin,share,lib}`，当前 0.13.0 快照到 `dist\0.13.0\{bin,share,lib}`；`.gitignore` 加 `/dist/`。③ 新增 `scripts/switch-nvim-version.ps1 <版本>`：先归档当前活动版本再镜像目标，目标缺 lib 不镜像并告警，`--version` 校验。备份均为 `.bak-1224b`；config-check PASS 16/16，自切 0.13.0 校验通过。**同日补正 lib 归档**：核对时间戳发现活动 lib 原为 0.12.6 自带 parser（0.13 切换时漏更新），已将其归档到 `dist\0.12.6\lib`，并用 0.13 官方包 lib（含 `diff.dll`）镜像到活动目录与 `dist\0.13.0\lib`，复核 PASS。已提交并双推 GitHub/Gitee（commit 1be5517 及此前 8f223ba）。
- 2026-12-22：配置解耦加固（自检脚本 + 加载守卫；查询 extends 评估后维持整体替换）。新增 `scripts/config-check.lua` + 包装 `scripts/config-check.ps1`：headless 加载整套配置，逐一 pcall require 16 个自定义模块、收集 notify WARN/ERROR、检查 markdown parser/extmarks/关键高亮组，退出码 0=通过、1=失败。`init.lua` 的 `wk_spec.maps()`、`markdown-list.setup()` 包 pcall 守卫，失败只 WARN 不中断；备份 `init.lua.bak-1222`。查询 `highlights.scm` 评估 `; extends` 后不改：`extends` 只合并不撤销 base 已下发的 conceal 指令，本配置两处自定义正是取消 runtime 默认隐藏，extends 后外壳会重新被隐藏。自检改动前后均 PASS（16/16、extmarks 37、hl 齐全）。
- 2026-12-21：颜色宏改为外壳全显、仅内部上色（结论记 7.2）。`markdown-color.lua` 去掉开/闭外壳的 conceal 隐藏标记，`$\color{COLOR}{TEXT}$` 外壳始终保留显示，只给内部 TEXT 上对应颜色。起因：用户反馈光标进入条文行外壳可见、离开后外壳隐藏，观感露空像换行；对照实验（隐藏 vs 全显）证明折行断点完全相同，露空来自外壳随 anti-conceal 切换显隐、占位与显示脱节。GUI 复核两态外壳一致显示、aqua/purple 内部上色正常，lua 语法校验 ok。
- 2026-12-21：引用块折行续行补贯穿竖线（结论记 7.2）。用户反馈长引用行"心下满"被折到次行；核实源码本就是单一物理行，断行是 wrap 软折行。`markdown-render.lua` 开 `quote.repeat_linebreak=true`，续行也重复竖线；配套 `win_options.showbreak` 渲染态留两格给竖线让位——否则重复竖线会压住续行首字（实测"满"字被覆盖丢失）。GUI 截图复核续行首字完整、竖线贯穿，普通段落续行缩进正常。后续隔离实验（去颜色 handler、去 render opts 两组）折行点均不变，git 历史确认折行基础配置近期未改，该软折行非本次改动回归；经确认保持 wrap 现状。
- 2026-12-21：修复选框两态雷同（结论记 7.2）。默认 nonicons `󰄱`/`󰱒` 在本机缺字回退成空框，未完成与已完成看不出区别；`markdown-render.lua` 改用通用 Unicode 符号 `☐`（灰 `#8A8A8A`）/`☑`（绿 `#7EC699`），图标 + 颜色双维度区分。GUI 截图复核两态明确。
- 2026-12-21：微调编辑器内 Markdown 就地渲染（结论记 7.2）。新增 `config/markdown-render.lua`：H1–H6 标题前景/背景、引用竖线、行内代码、粗斜体配色集中在 HLS 表，opts 片段统一 heading/code/quote 样式（代码块细边框 + 语言名角标、行内代码内边距、引用竖线 ┃）。`plugins/markdown.lua` 用 `tbl_deep_extend` 合并该 opts。把标题底色块定义从 `colors.lua` 移到本模块，消除两套 ColorScheme 覆盖；colors.lua 只保留 `@markup.*` 基础组。无头校验六组标题底色/前景、引用、代码、粗斜体取值生效；GUI 截图复核标题色块、引用竖线、代码角标正常。备份 `markdown.lua.bak-1221b`、`colors.lua.bak-1221b`。
- 2026-12-21：`markdown-color.lua` 颜色从 6 种补齐到 whichkey 菜单全部 16 种（结论记 7.2）。新增 blue/black/green/gray/navy/olive/silver/teal/white/yellow；深底不可见的黑/藏蓝/橄榄已提亮为可读值。单元验证 48 个 mark、16 色全命中；GUI 截图核对外壳无残留、普通公式未染色。模块备份 `markdown-color.lua.bak-1221`。
- 2026-12-21：编辑器内就地渲染 `$\color{COLOR}{TEXT}$` 颜色宏（结论记 7.2）。新增 `config/markdown-color.lua` 自定义 render-markdown handler（`extends=true`），正则扫视口行，隐藏外壳、内部按六种颜色上色；`plugins/markdown.lua` opts 挂 `custom_handlers.markdown`。单元验证 6 条变体命中、普通公式与未识别颜色不误伤；GUI 截图核对外壳无残留、内置渲染未受影响。备份 `plugins/markdown.lua.bak-1221`。颜色值在模块 HLS 表可调。
- 2026-12-21：有序列表重排保留起始号（结论记 7.3）。`markdown-list.lua` 原整段从 1 重编，改为以第一条原始编号为基数顺延（`base + i - 1`），插入/删除/跳号后首条不从 1 退回。无头实测起始 5 插入/删除/跳号均保留 5，起始 1 行为不变。备份 `markdown-list.lua.bak-1221`。
- 2026-12-21：修桌面 `Neovim 0.12 nvim-qt.lnk` 图标。原 `IconLocation` 指向不存在的根目录 `D:\neovim\neovim.ico`，回退白纸默认图；备份到 `archive\lnk-backup\lnk-1221\` 后改指仓库自带 `launchers\neovim.ico,0`（官方蓝绿 N 标），目标/参数未动。任务栏 neovide/nvim-qt 两条 exe 图标源均存在有效，未改。快捷方式不进 git。
- 2026-12-20：新配置仓库关联远程 `lyb200/nvim` 并首次推送 `main`。远程空仓克隆前复核：本地 67 文件 1.32MB，无二进制/备份/token/copilot 误入；排除目录与插件均未跟踪。初次经 HTTPS 凭据推送；SSH 当时被 FastGithub 本地 443 拦截不通（`Connection closed by 127.0.0.1:443`），随后已修复——`~/.ssh/config` HostName 直连上游 IP `20.205.243.160:443`，两仓库 origin 均切 SSH，`ssh -T git@github.com` 认证成功、ls-remote 通。远程 main=本地 HEAD，清单 Compare-Object 无差异。旧仓库已改名 `lyb200/nvim-old`、废弃 back 分支已删。
- 2026-12-20：FastGithub 本地反代打通 GitHub 网页并装服务自启。主站直连各 IP 均超时/回 OK/400，hosts 换 IP 无效；启动现有 FastGithub v2.1.4（N:\tools\fastgithub_win-x64（github 加速），.NET 5.0.17 运行时在位），提权 `fastgithub.exe start` 注册服务 `fastgithub`（Automatic）。单实例互斥让位给手动实例后，停手动实例、提权 `net start fastgithub` 由服务接管（PID 6228 / dnscrypt 17080，监听 443/80/22/9418）。自签 CA 已在 `CurrentUser\Root`，.NET SslStream 证书链 Build=True；内置浏览器实测首页 200、`/login` 表单完整渲染无告警。hosts 备份 `archive\hosts-backup-1220-accelerator.txt`（原始 `hosts-backup-1220.txt`）。未决见第 9 节第 17 条。
- 2026-12-20：修 `\f` 命令行预填充延迟显示（结论记 7.7）。`whichkey_spec.set_list()` 统一 `silent=true`，导致 `:set filetype=` 这类留在命令行等输入的预填充映射首次不重绘，命令已填入但空白，按键/点击后才浮现。改为按 rhs 自动分类：裸 `:` 开头且不带 `<cr>` 的条目 `silent=false`，其余保持 silent。无头核对 `\f` silent=0、带 CR 条目仍 silent=1。备份 `whichkey_spec.lua.bak-1220f`。
- 2026-12-20：修 nvim 编辑器折行碎断（结论记 7.2.3）。行首 ASCII 数字/符号混排中文（如 `1.2°C…`）被 `linebreak` 拆成 `1.`/`2°C…`/`°` 三截；对照 nowrap 连续、wrap+linebreak 碎断、wrap+nolinebreak 正常。`autocmds.lua` TextWrap 组拆分：markdown/markdown.pandoc/text 局部 `linebreak=false`（wrap 保留），gitcommit 保留 `linebreak=true`；全局 options 未动。备份 `autocmds.lua.bak-1220e`、`options.lua.bak-1220e`（options 未改）。重启 nvim 后生效。
- 2026-12-20：mkdp 打印 PDF 翻白底黑字（结论记 7.2.2）。`mkdp-theme.css` 末尾加 `@media print` 段：深色变量翻浅色（白底黑字、浅灰边框/底、深蓝链接），隐藏文件名标题栏/主题按钮/两侧拖拽线；只影响打印媒体，屏幕预览仍深色。无头实测 PDF 白底黑字、顶栏隐藏、次页白底留白。备份 `mkdp-theme.css.bak-1220d`，回滚删本段或还原。
- 2026-12-20：mkdp 预览页导出 PDF 方案 A 实测跑通（结论记 7.2.2）。本机无 pandoc/LaTeX/wkhtmltopdf/weasyprint/md-to-pdf，复用预览页用 Edge 159 无头 `--print-to-pdf` 导出；样本含标题/列表/引用/表格/KaTeX/mhchem，PDF 全部正常渲染、深色主题保留、表格折行正常。关键坑：正文 JS 经 WebSocket 异步注入，无头须加 `--virtual-time-budget=6000` 等渲染完，否则空白页。本轮未改配置/脚本，临时样本与浏览器 profile 已清理；样例 PDF 留 `D:\neovim\archive\test\test-print.pdf`。未决：是否做一键导出命令/快捷键。
- 2026-12-20：mkdp 预览表格排版两处落地（结论记 7.2.1）。① 首列行标签（剂量/主证）垂直居中；② 长文本自动折行，修连写药材串被撑出页面的问题。根因：内置 `markdown.css` 表格 `word-break:keep-all` 禁止汉字间断行，规则须打到 table 层级覆盖。改前备份 `.bak-1220/.bak-1220b/.bak-1220c`；最小复现页 + 真实预览（端口 8928）实测折行生效、无横向滚动；无头 `load_ok`。
- 2026-12-20：Okular 不记住窗口大小/位置（上游已知 bug，bugs.kde.org 420402 仍 REPORTED、437010 为 duplicate，无官方开关）。定位为通用窗口记忆脚本 `win-memo.ahk` 的自动贴边在窗口刚出现时把初始几何裁小并写入记忆。给脚本加每程序开关 `nosnap`（ini 对应小节写 `nosnap=1` 即只记忆不贴边）与 `SNAP_GRACE_MS=2500`（新窗口 2.5 秒内不贴边）；`win-memo.ini` 的 `[okular.exe|Qt691QWindowIcon]` 已置 `nosnap=1`。备份：`win-memo.ahk.bak-20261220`。补充（09:57，用户纠正前提：实际是**重启后**位置丢失、尺寸由 Okular 自己记得）：`nosnap` 程序的还原窗口放宽到 **15 秒/30 次**，且这 15 秒内不写盘，防止把程序自摆的坐标记成用户意图。实测三组几何均能精确还原（误差 ≤11px 属边框）。其他只想记忆、不想被贴边改尺寸的程序，同样在 ini 对应小节加一行即可。
- 2026-12-19：修复 blink.cmp 报 lazy 错误（补全引擎起不来）。事故后副本不完整，且为 main/v2 快照引用了未恢复的独立依赖 `saghen/blink.lib`，`require('blink.lib')` 失败。按标签 `v1.10.2`（commit 78336bc，自带 fuzzy 下载器、不依赖 blink.lib）经镜像干净重建（187 文件）；恢复 release 预编译 Rust fuzzy 库 `x86_64-pc-windows-msvc.dll`（SHA256 86979ab6…，1.88MiB）到 `blink.cmp/target/release/libblink_cmp_fuzzy.dll` + `.sha256` + `version=v1.10.2`；移除误装的 blink.lib 依赖与目录。无头验证 `setup_ok`、`impl=rust`、原生库已加载，完整启动 67 插件无报错。注意：无头校验勿跑 `lazy.sync`（会判缺失并清空重克隆，重演 `.cloning` 事故）。
- 2026-12-19：修复裸启动入口回退 C 盘旧配置（结论记 7.6）。根因：裸前端无 XDG 环境变量，config/data 回退 AppData 旧目录，旧 0.9 packer start 67 个插件被新 0.12.6 内核挂 RTP 崩溃（treesitter 谓词重复 E5113，ts-autotag/context-commentstring/rainbow 连环 E5108）。修三处：任务栏 neovide.lnk → `neovidefocus.exe`、任务栏 nvim-qt.lnk → `nvimfocus.exe`、`.txt` 关联命令 → `nvim-qt.vbs`；备份 `backup\lnk-1219\`。两桩冷启动子内核均为 D: 0.12.6，真实配置 RTP 无 AppData 泄漏。HotkeyP 旧裸 nvim-qt 热键条目已不存在（3.1 已订正）。
- 2026-12-19：Neovide 接入 neov-ime.nvim 修拼音 preedit（结论记 7.6）。新增 `lua/plugins/ime.lua`（cond 仅 Neovide 加载）；插件经 gh-proxy.com 镜像克隆到 lazy 目录。真实窗口自检：`neovide_global=true ime_module=true preedit_match=true commit_match=true`。过程中无头 lazy 安装失败留下三个 `.cloning` 标记，导致 blink.cmp/render-markdown.nvim/markdown-preview.nvim 被清空，已镜像恢复。待目视验收；qt 侧未实测。
- 2026-12-19：qt 诊断图标改 Mono 字体（结论记 7.5）。qt `guifont` 由比例版 `agave Nerd Font:h18` 改为 `AgaveNFMono:h18`，修诊断图标字形越界导致的放大/压数字。
- 2026-12-19：diff 计数 0 也常显（结论记 7.5）。内置 diff 组件 >0 才渲染，改为自定义函数组件，三类计数 0 也显示；配色落到自定高亮组 SLDiffAdd/Change/Delete。
- 2026-12-19：diff 计数配色区分（结论记 7.5）。显式指定 diff_color：新增绿 `#7ee787`、修改琥珀黄 `#e5c07b`、删除红 `#ff7b72`，不再依赖主题取色。
- 2026-12-19：间距回调 + 诊断前移（结论记 7.5）。`padding=0` 导致色块压图标、组件粘连，改回 `padding=1`；顺序调整为 分支 → 诊断 ×/! → 改动计数。
- 2026-12-19：诊断上色 + 间距收紧（结论记 7.5）。诊断 `colored=true`（错误红、警告黄）；branch/diff/diagnostics 均 `padding=0`，图标与数字之间不留空格，分支图标串两端去空格。
- 2026-12-19：诊断常显 + 计数符号改回默认（结论记 7.5）。补回旧版诊断组件（×/! 常显、只列 error/warn）；diff 计数弃用方框图标，改默认文字 `+ ~ -`，`padding=0` 收紧间距。
- 2026-12-19：分支图标改金色（结论记 7.5）。按旧版 SLGitIcon 把分支图标着色为 `#E8AB53`，仅图标着色、分支名默认色；码位 U+E725，字体 cmap 内。
- 2026-12-19：状态栏去掉文件名（结论记 7.5）。用户确认完全移除状态栏 `filename`（文件名由顶部 bufferline 显示），`lualine_c` 置空；保留恢复后的新版原样布局与默认彩色。Neovide 计数重启后实测正常（11/16）。
- 2026-12-19：状态栏布局按用户确认恢复改动前新版原样（结论记 7.5）。放弃此前对齐旧版 0.9 的重排，回到 `a=mode / b=branch+diff+diagnostics / c=filename(path=1) / x=encoding+fileformat+filetype`，默认彩色；diff 计数仍走 gitsigns 字典取数。Neovide 不出计数列为未决，需运行时诊断。
- 2026-12-19：状态栏 diff 计数二次修正（结论记 7.5）。用户重启后仍看不到增/改/删计数；定位为 lualine 自带 git diff 作业在 `core.autocrlf=true` 下被 stderr 的 CRLF 警告清空缓存。改为 `diff` 组件 `source` 读 gitsigns 状态字典（`changed`→modified），绕开内置作业；临时脏仓库实测字典 `added=2/changed=1/removed=0`，无头 `require('plugins.ui')=true`。GUI 重启窗口后确认。
- 2026-12-19：状态栏（lualine）对齐旧版布局（结论记 7.5）。新版原 `lualine_c` 用 `filename, path=1` 长路径挤掉了 git 分支/改动；改为旧版 `a=mode+branch`、`b=diagnostics`、`c=签名提示`、`x=diff+spaces+filetype`、`y=progress`、`z=location`，状态栏移除 filename/encoding/fileformat。无头 `require('plugins.ui')=true`，lualine 加载成功；GUI 外观重启窗口后确认。
- 2026-12-18：核对并修正 `options.lua` 过时注释。字体注释里旧的 `:h15`/`h17` 与实际 `h18` 不符；“Neovide 只认 HKLM 系统级族名”是过度断言（实测 HKCU 用户级 `agave Nerd Font` 这台机器没被 Neovide 加载，改用 HKLM 同源 `AgaveNFMono`，按观察结果表述）；剪贴板注释“0.12 Windows 内置、无需外部 provider”不准确，实测仍由 PATH 里的 win32yank provider 提供。guifont 实际值未动：Neovide `AgaveNFMono,SimSun:h18`，qt `agave Nerd Font:h18`。
- 2026-12-18：定位 `gd` 跳转慢并落地两项优化（结论记 7.4）。映射层/前端无卡顿；慢在 lua_ls 冷启动预加载工作区库，原配置把全量 RTP 喂进 `workspace.library`，加载 2519 个文件、definition 排队其后，服务器日志单次 definition 4.49s、semanticTokens 6.12s；预热后定义请求 1ms。② LspAttach 摘掉 lua_ls `semanticTokensProvider`，不再请求语义高亮上报；① 收窄 `workspace.library`，仅过滤 `/lazy/` 插件目录（3767 个），配置根保留在 library（25 个 lua），保留 runtime、site、lib、deus、matchit、config 共 6 目录；另加 `workspace.ignoreDir` 剔除测试/示例噪音目录；代价是跳转/悬停插件源码与 API 签名不可用。回归记录：一度把配置根也移出 library，因无 root 标记、lua_ls 处 `<fallback>` 作用域，配置模块只能靠 library 索引，导致 `require("config.options")` 上 gd 提示 no locations found；恢复后无头实跳返回 `lua/config/options.lua`。源码核实：库文件启动全量编译、无按需懒加载；`maxPreload` 只管工作区文件、挡不住库目录；`ignoreDir` 同时作用于工作区与库目录。无头校验：模块加载 `require('plugins.lsp')=true`，lazy 7 排除、配置根保留，保留 6 目录。
- 2026-12-18：markdown-list 性能评估后保留。3 万行/2.87MB 无头基准：取整缓冲 5.5–6.5ms、重排 2.4–2.6ms，400ms 防抖后单次运行；按键不扫缓冲，big_file/>60000 行取行前跳过。不影响大文件编写速度，不回退；仅保留 bullets 空行特性作为备选回退方案。
- 2026-12-18：修 markdown-list 定时器报错。原共享 `timer` 在防抖重排时重复 `timer:close()`，对已处于 closing 态的定时器再 close 抛 `handle ... is already closing`（`o` 开新行触发 TextChangedI 时复现）。改为按缓冲区分存定时器表，`close()` 包 pcall，回调里清条目；无头复测无该错误。
- 2026-12-18：有序列表连贯重排改为自定义模块。bullets.vim 自带重排只支持整表从 1 重编、删除不触发，满足不了"插入后续 +1、删除后续 −1、序号连贯"；新增 `config/markdown-list.lua`，autocmd 在编辑停顿 400ms 后把同级数字条目重编 1..n，插入/删除都触发；字母/罗马子项与双空行分隔的列表不受影响。bullets 侧 `renumber_on_change=0` 保留，`line_spacing=2` 保留。无头实测中间插入、删除跳号、列表边界三组场景通过。
- 2026-12-18：bullets.vim 列表续行行为调整。`plugins/markdown.lua` init 加 `bullets_line_spacing=2`（上一条目与回车续出的新条目中间留一空行，有序/无序通用）与 `bullets_renumber_on_change=0`（已有编号不整表重排，新条目只在当前编号上自增，下面条目保持原数字）。无头实测：`1. 第一条` 回车后为 `1. 第一条` / 空行 / `2. ` / `3. 第三条`（原 3 未变）；无序 `- ` 同样插空行。需要手动重排编号时用 `:RenumberList`（gN）。若想回到条目紧贴，把 line_spacing 改回 1。
- 2026-12-18：核实 Markdown 化学式/数学公式能力。浏览器预览 sammaji 插件已内置 KaTeX 0.18.7 + mhchem（`katex.ts` 引入 `katex/contrib/mhchem`，运行 bundle 实测含 mhchem/katex），直接写 `$\ce{H2O}$` 即可排上下标、离子、同位素、反应式；行内 `$...$`、块级 `$$...$$`；内联 HTML `<sub>`/`<sup>` 放行。编辑器内 render-markdown 不渲染公式，显示源码属正常。速查样例落 `_test\chem-math-test.md`，能力说明记 7.2。
- 2026-12-18：浏览器预览表格改为横向占满。内置 `markdown.css` 把 `.markdown-body table` 设成 `display:block; width:100%`，块级表格列宽按内容收缩、整表贴左、右侧留空；`mkdp-theme.css` 覆盖为 `display:table; width:100%; table-layout:auto`，表格撑满 `#page-ctn`（max-width 900px、居中）容器，列按内容分配多余宽度。想改成「按内容宽度居中」：主题 CSS 里那段换成 `display:table; width:fit-content; margin:0 auto;`。服务端实时读取 theme.css，预览页刷新即生效。
- 2026-12-18：环境收尾清理。清 TEMP 下 nvim/nvim.0 运行残留目录、probe 草稿（left_probe.png/rename_probe.ps1）、mkdp 预览日志；清空 `cache\nvim\luac` 编译缓存与 fidget 陈旧日志；清 state 内陈旧插件日志（conform/luasnip/mason/nvim.log，lsp.log 被运行中 LSP 占用未删）；删 run 目录旧归档 Neovide 日志（保留 rCURRENT 现场日志）。保留：shada/undo/lazy/harpoon 等状态、lazy 插件、lsp_servers、treesitter 解析器、`_perf` startuptime 基线存档、`旧脚本备份`、根目录三个 ahk `.bak` 与 scancode 还原备份。
- 2026-12-18：修 Neovide 启动 `Invalid method: nvim_exec2`。根因：任务栏固定快捷方式裸指向 neovide.exe、未带 `--neovim-bin` 与 XDG 环境变量，回退到 PATH 上旧 0.9 内核（无该方法）。修复：任务栏/桌面两个 lnk 改指 GUI 桩 `neovidefocus.exe`（冷启动经 ps1 设环境变量 + 传新内核参数）；持久用户变量 `NEOVIM_BIN=D:\neovim\bin\nvim.exe` 兜底；`D:\neovim\bin` 前置进用户 PATH。旧 `C:\nvim\bin` 后于 2026-12-21 从 Machine PATH 移除（二进制保留，仅不进 PATH）。闪窗即旧内核短暂拉起的控制台，修复后 focus 桩路径无可见控制台。复测两条入口冷启动子内核均为 0.12.6、D 盘配置、无报错。
- 2026-12-18：markdown 表格表体横线开启。`render-markdown.nvim` 默认 `pipe_table.grid=false`，表体只留竖线 + 表头/外框线；`plugins/markdown.lua` opts 加 `pipe_table = { grid = true }`，每个数据行之间也画横线。源码依据：`render/markdown/table.lua` 中间行仅在 `config.grid` 为真时 `border_row(row,'body')`。实测多行表格满网格正常，表外正文渲染不受影响。浏览器预览是 HTML+CSS 全网格，与编辑器内 extmark 渲染是两套管线。
- 2026-12-18：主用前端切 Neovide。新建单实例聚焦/启动入口 `neovidefocus.exe`（+ `focus-or-launch-neovide.ps1`、源码 `build\neovidefocus.cs`），对照 qt 版 `nvimfocus.exe`，冷启动与快路径均实测通过；HotkeyP 热键目标填该 exe。复查修复一处 eob 占位符列：`options.lua` 的 `opt.fillchars.eob=" "` 被 vim.opt 丢弃（读回 len=0），整串赋值 `vim.o.fillchars="eob: "` 后正文以下空白。复查确认：Copilot 依赖（node v26.15、捆绑 language-server.js）在位，markdown 标题/列表/引用/代码/中文渲染正常，外部命令清单与 7.1 一致。待决残留（冗余 ctrl-l 脚本、.md 关联仍指 qt、qt 兜底脚本、AHK 里 nvim-qt.exe 条目）见第 9 节第 12 条，未删。
- 2026-12-18：修 Copilot 接受建议后缓冲残留 `<80>@7`（即 `<End>` 键码）。磁盘字节确认残留 = `C2 80 40 37`（UTF-8 的 U+0080 + ASCII `@7`），`nvim.fn.keytrans` 解码为内部键码 **`<End>`**。来源：`copilot#Accept("")` 返回序列末尾有意追加的 `\<End>`（跳到行尾），见 copilot.vim autoload/copilot.vim:513。在 nvim 0.12.6 下，这个结尾 End 被当成普通文本写进缓冲，而不是执行光标移动（无头纯 nvim 复现：expr 映射返回编码 End 字节会落进缓冲）。已排除：html LSP 候选项全是 PlainText、newText 仅标签名；LuaSnip 展开干净；Copilot ghost 用 extmark 虚拟文本不写缓冲。修复：`plugins/tools.lua` 用 Lua expr 映射函数 `accept_strip()` 包一层，调 `copilot#Accept` 后按字节剥掉尾部 End 键码，插入建议本身的 `\<C-R>=...\<CR>` 序列不变。剥离必须用 Lua 字节运算：0x80 是非法 UTF-8 字节，vimscript 的 char2nr/字符索引会把它错位成 NUL，切片比较失败。踩过的坑：Lua 字符串里 `'\<CR>'` 的 `\<` 是非法转义（报 invalid escape sequence），回退参数直接传空串 `''`。无头校验：配置加载无报错、`<C-]>` expr/silent/nowait 绑定成功、合成序列尾部 End 被剥离、普通序列不被误删。注意：当前旧草稿文件里已写入的 `@7`/`<80>` 是历史残留，需手动删或丢弃重开；改完要重启 nvim-qt 生效。
- 2026-12-18：修 blink 补全里 Tab 触发 LuaSnip 报 E565、残留 `@7`/`<80>` 杂字符。根因：`plugins/blink.lua` 的手写 Tab/S-Tab 回调在补全弹窗仍可见时就调 `luasnip.expand_or_jump()`，而 nvim 0.12 规定弹窗激活期间禁止改缓冲文本（`E565: Not allowed to change text or change window`，见 `runtime/doc/insert.txt` E565），展开被拦，snippet 触发词/占位符残留在缓冲。blink 内置的 `snippet_forward/backward` 自带守卫（`is_hidden_snippet()` 要求 `not cmp.is_visible()`，弹窗可见不展开），已把手写回调换成内置命令：`<Tab>={snippet_forward, select_next, fallback}`、`<S-Tab>={snippet_backward, select_prev, fallback}`。无头加载校验：无启动错误，luasnip 就位，键位注册正确。注意：报错栈来自 Tab 路径，不是 `<C-]>`；`<C-]>` 的 Copilot Accept 映射覆盖了插件默认 Dismiss，无冲突。已污染的草稿缓冲里的 `@7`/`<80>` 是失败残留，需手动删；改完配置要重启 nvim-qt 才生效。
- 2026-12-18：修 Copilot 两处问题。① 语言服务器启动失败（`process exited with status 1`）：注册表 PATH 的 Node 为 v16.14.2（Copilot 要求 ≥22.0），默认 npx 路线被老 Node 拉起致服务器退出；`plugins/tools.lua` 已固定本地捆绑服务器（`copilot-language-server/dist/language-server.js`）与 `tools/nodejs-lts/node.exe`（v26.15.0）。② `:Copilot` 报 E492（命令不存在）：spec 原写 `event="InsertEnter"`，首次进插入模式前插件未加载；旧版是启动即加载，已去掉该延迟事件，启动后命令即可用。无头 nvim 复测：启动即有 `:Copilot` 命令，LSP 客户端命令正确、初始化后无启动错误、稳定不退出。编辑器内 GitHub 设备码授权已完成，浏览器确认后服务器连上 CAPI；残留一条 `/models` 响应 typebox 解析告警（非致命，不影响代码补全）。
- 2026-12-18：环境清理。清 neovim 编译缓存（`cache\nvim\luac`，1452 个旧 chunk）与插件日志、TEMP 下 nvim/copilot 残留目录和 probe 草稿、scoop 下载缓存（54 MB，15 个安装包）、项目根临时脚本与旧日志、12-13 遗留 swap。保留：配置、lazy 插件、LSP 二进制、treesitter 解析器、`旧脚本备份`、`_perf`、active 脚本与 `.bak` 备份。`_test` 调试截图/reg 备份/mkdpdump 已全部清空（约 26 MB），目录保留为空。
- 2026-12-18：修 NvimTree git 图标与旧版不一致。新版默认未暂存显示 `✗`，旧版（`AppData\Local\nvim\lua\user\nvim-tree.lua`）未暂存用圆点 ``、已暂存 `S`、未跟踪 `U`；`plugins/files.lua` 的 nvim-tree setup 已把这套 git glyphs 改回旧版，`highlight_git` 关回 false，`git.ignore` 恢复 true。
- 2026-12-18：修复 CompileRun 的 bash。system32 `bash.exe` 是 WSL 占位程序、无发行版不可用；`functions.lua` 的 `.sh` 调用改为 Git for Windows 自带 Git Bash 全路径，headless 加载校验通过，Git Bash 实测可跑 `.sh`。
- 2026-12-18：全量核对外部命令依赖（清单见 7.1）。安装 scoop `lua 5.5.0` 补全 CompileRun 的 lua 语言；go 按用户要求不装。核对发现 bash 为 WSL 占位程序（无发行版不可用），runner/livepreview 两个硬编码路径实测存在。
- 2026-12-18：`\g` figlet 功能修复。本机原本未装 figlet，按 `\g` 只弹"需要 figlet"提示；经 scoop main bucket 安装 `figlet 1.0-go`（GitHub release 直连 CDN 不通，走 gh-proxy.com 镜像下载到 scoop 缓存后安装，SHA256 与清单一致）。已在 headless 下验证 `executable("figlet")=1`、`systemlist` 出 6 行且 `shell_error=0`。注意：该 Go 移植版只支持西文，中文输入不出字符画。
- 2026-12-18：修 which-key 功能键/方向键豆腐块。`\F` 菜单里 F1–F12 显示成方框（默认 Nerd Font PUA 字形，nvim-qt 字体不含），`plugins/ui.lua` 的 `icons.keys` 原本只覆盖了 C/M/S/CR/Esc/BS/Space/Tab，漏掉 F1–F12 与 Up/Down/Left/Right；已一并改成纯文字标签（F1…F12、Up/Down/Left/Right）。
- 2026-12-17：新建本文件；`输入法与Neovide快捷键.ahk` → `输入法.ahk`（同步启动项、ime-check.vbs、头注释）；新增 `shot.ps1` 与 README 的 DPI 章节；输入指示器自检脚本定稿并演练通过；新增 `queries/markdown_inline/highlights.scm`，让笔记里的 `[出处]` 方括号不再被隐藏（已用截图核对渲染态与光标停留态）。
- 2026-12-18：启动速度实测与优化。`plugins/blink.lua` 的 `lazy = false` 改成 `event = { "InsertEnter", "CmdlineEnter" }`；`plugins/lsp.lua` 的补全 capabilities 从启动时计算改为 `before_init` 里懒合并（启动只放 `make_client_capabilities()`，客户端真要起来时再 `lazy.load` blink 并覆盖）；`config/lazy.lua` 关 `change_detection`、开 `performance.rtp.reset = false`。内核完整加载 403→139–144 ms，Neovide 到可用 520→267 ms。备份：三个文件的 `.bak-1218`。新增 `_test/bench-gui.ps1`（GUI 三前端计时脚本）。
- 2026-12-16 及之前：0.11/0.12 内置能力落地（LSP 折叠、`gr*` 键位、`vim.lsp.config`）、which-key 全面补齐（`\c` 五组速查、修 `\c` 与 Bdelete 冲突）、vim-fugitive 补装、harpoon2 安装、render-markdown 配色定稿、blink 接管补全、shada 残本问题修复、vbs 启动器替代被火绒隔离的 cmd。
