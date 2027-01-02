# D:\neovim —— Neovim 0.13 独立配置

内核 `NVIM v0.13.0`（`D:\neovim\bin\nvim.exe`），前端 Neovide 0.17.7（nvim-qt 0.2.20 已于 2027-01-01 退役，全套资产归档 `state\backup\20270101-1055\qt-retire\`，回滚见该目录）。
与 C 盘旧配置（`C:\Users\Sameul\AppData\Local\nvim`，Neovim `0.9.0-dev-289`）**完全隔离**，两套可以同时存在、互不影响；旧版也在独立维护，各有自己的 README。

> **接手/新会话先读 `D:\neovim\docs\STATUS.md`**：当前状态、启动链路、输入法与输入指示器的分工、踩过的坑与未决事项都在那里。

> **四份文档的分工**：`D:\neovim\README.md`（本文件）＝怎么用、目录、插件、键位、性能与回退；`docs\STATUS.md`＝现在是什么状态、未决事项；`docs\工作记录.md`＝每次实际操作与证据；`docs\改动守则.md`＝动手前后的自查清单。按惯例 README 放在仓根（GitHub 首页直接渲染），其余三份留在 `docs\`。

> **署名约定（必须遵守）**：本文件与 `docs\` 下三份都由多个 agent 共同写，每个文件、每条记录都要标明作者（`豆包` 或 `WorkBuddy`）。参考某段内容时，先看作者再判断可信度与口径——两边的测量方法、术语和结论不一定一致。细则见 `docs\改动守则.md` 的「文档署名」一节。

## 怎么启动

| 方式 | 命令 | 说明 |
|---|---|---|
| Neovide（桌面快捷方式与热键） | `D:\neovim\launchers\neovidefocus.exe` | 单实例 GUI 桩：已有窗口就置前（**最小化的会先还原**，2027-01-01 修，见「Neovide 聚焦桩」），没有才冷启动并经 C# 内设 XDG 变量起 `neovide.exe --no-multigrid --neovim-bin D:\neovim\bin\nvim.exe` |
| Neovide（任务栏固定项，另有说明见「任务栏固定项」） | `D:\neovim\neovide\neovide.exe --neovim-bin D:\neovim\launchers\nvim-xdg.exe` | 固定项直指真实窗口程序，任务栏才不会出现「固定项一个图标＋运行窗口一个图标」；五个 XDG 变量由 `nvim-xdg.exe` 在起内核前注入 |
| 终端 | `D:\neovim\launchers\nvim.cmd` （或 `D:\neovim\launchers\nvim.cmd 文件路径`） | Windows Terminal 里跑 |
| Neovide 底层包装脚本 | `D:\neovim\launchers\neovide.cmd` | 封装 4 个 XDG 变量 + PATH 前置 + `--neovim-bin`；手动终端调用走它，桌面/任务栏快捷方式不再直连它（避免 .cmd 控制台闪一下） |
| 文件双击（.txt / .md / .vim） | `D:\neovim\launchers\neovide-file.vbs <文件>` | 注册表「打开方式」的命令就指它：设 5 个 XDG + `--no-multigrid --neovim-bin`，顺带起 ime-check 与 gui-window-fix，以文件参数开新窗口；无参数时转交 `neovidefocus.exe` |
| 资源管理器右键「nvim(&n)」 | `D:\neovim\launchers\open-in-neovide.vbs <文件>` | 注册表 `*\shell\nvim` 调它（HKCU 与 HKLM 双份），静默窗口调 `neovide.cmd`，五个 XDG + `--neovim-bin` 由 .cmd 负责 |
| 直接用 nvim.exe | 必须先设 4 个 XDG 变量，见下面「路径」 | |

三个 `.cmd` 都把 4 个 XDG 变量封装好了，双击 / 从命令行调用即可。

### 旧版 0.9.0-dev（独立隔离）

旧版内核 `C:\nvim\bin\nvim.exe`、旧配置 `C:\Users\Sameul\AppData\Local\nvim`，与新版完全隔离。桌面快捷方式 **`Neovim 0.9 旧版.lnk`** → `C:\nvim\start-nvim-old.vbs`：脚本在会话内删掉指向 `D:\neovim` 的五个 XDG 变量，让 0.9 走默认旧配置路径，再启动 `C:\nvim\bin\nvim-qt.exe --nvim C:\nvim\bin\nvim.exe`。启动器、图标、快捷方式都在 `C:\nvim\` 与桌面，不进本仓库。终端版手动开：先 `Remove-Item Env:XDG_CONFIG_HOME,Env:XDG_DATA_HOME,Env:XDG_STATE_HOME,Env:XDG_CACHE_HOME,Env:XDG_RUNTIME_DIR`，再 `& C:\nvim\bin\nvim.exe`。

桌面 / 任务栏快捷方式（2027-01-01 17:30 修改后的现状）：

- 任务栏固定项 `neovide.lnk` → `D:\neovim\neovide\neovide.exe`，参数 `--neovim-bin "D:\neovim\launchers\nvim-xdg.exe"`（原因见「任务栏固定项」）。**不再**指向 `neovidefocus.exe`——指向启动器会让任务栏把固定项和运行窗口当成两个应用，各占一个图标
- 任务栏固定项 `nvim-qt.lnk` → `C:\nvim\bin\nvim-qt.exe`（旧版 0.9，裸启动；全局 XDG 已撤，它自己会落到 `%LOCALAPPDATA%\nvim` 那套旧配置）
- `nvim-qt (2).lnk` 等 qt 固定项已随 qt 退役移除（2027-01-01，原件归档 `state\backup\20270101-1055\qt-retire\taskbar\`）
- 桌面只剩 `Neovim 0.9 旧版.lnk`（→ `C:\nvim\start-nvim-old.vbs`），**没有**新版快捷方式；新版入口靠任务栏与 HotkeyP 热键
- 桌面/任务栏的 `.lnk` 都不进仓库，新系统要自己重建（见「git 同步与新系统部署边界」）

## Neovide 与字体

Neovide 0.17.7 放在 `D:\neovim\neovide\neovide.exe`，底层包装脚本是 `D:\neovim\launchers\neovide.cmd`。
Neovide 没有 `--nvim` 参数，内核解析顺序：`--neovim-bin` 命令行参数 → `NEOVIM_BIN` 环境变量 → PATH 上的 `nvim`。
包装脚本把 `D:\neovim\bin` 排在最前并显式传 `--neovim-bin`；另已持久设置用户变量 `NEOVIM_BIN=D:\neovim\bin\nvim.exe` 兜底，避免任何裸调用回退到 PATH 上的旧 0.9 内核。

GUI 相关设置都在 `lua\config\options.lua` 末尾的 `if vim.g.neovide then ... end` 段：
缩放因子、padding、120 帧刷新、光标/滚动动画长度、`<C-=>` / `<C-->` / `<C-0>` 三档缩放。

**字体（踩过的坑，改字体前先读这段）**

- 在这台机器上，用户级（HKCU）安装的 `agave Nerd Font` 没被 Neovide 加载，
  实际用的是同源系统级（HKLM）构建 `AgaveNFMono`（注册在 `C:\Windows\Fonts`）。
  这是本机实测结果，不要当成"Neovide 绝对只认系统级"的通用规则；换机器先看实际加载到哪个族名。
- 原始 agave 字体（Nerd Fonts v2 时代产物）的 name 表里 style 名是 `r` 而不是 `Regular`，
  且缺 nameID 17。Neovide 的字体后端（font-kit/DirectWrite）因此整族加载失败，
  报 `No candidate fonts could be loaded` 并把窗口刷满红字——**GDI 能识别不等于 DirectWrite 能**。
- 解决办法：用 fonttools 重建 name 表（家族名 `AgaveNFMono`、style `Regular`、补 ID 16/17）
  并修正 `OS/2.fsSelection`，重新存盘后装到系统级。源文件留在 `D:\neovim\fonts\AgaveNFMono-Regular.ttf`。
- `options.lua` 里 `guifont` 按前端分两支：Neovide 用 `AgaveNFMono,SimSun:h18`，
  nvim-qt 用 `agave Nerd Font:h18`（**不是**原来的 `agave Nerd Font Mono`）；`linespace = 4`。
  Agave 不含 CJK，中文由回退面兜底；Neovide(DirectWrite) 下回退面不稳定，会随机落到偏粗的
  无衬线面，故把中文兜底固定为宋体 SimSun 常规面，与 qt 回退字面的笔画粗细/亮度对齐。
  逗号家族列表必须写在字号冒号之前（`AgaveNFMono,SimSun:h18`），第二个家族才不会被解析成字号参数。
  要换字体/字号，改 `options.lua` 这一处。

**白底问题**：Neovide 启动时 `background` 默认是 `light`，deus 这类深色主题会渲染成白底。
`options.lua` 第 5 行显式设了 `vim.o.background = "dark"`，不要删。

**窗口模式：普通窗口（默认）**

`neovide.cmd` 现在按普通窗口启动：标题栏、拖动、最大化、关闭全部交给 Windows 原生处理，
不依赖任何辅助脚本。之前的无边框方案已经停用——脚本 `neovide-frame.ahk` 保留在目录里，
但启动器不再拉起它，`--frame none` 和 `--size` 参数也已从命令行移除。

若日后还想试无边框：在 `neovide.cmd` 最后一行加回 `--frame none --size 3150x1837`，
再手动双击 `D:\neovim\neovide-frame.ahk` 启动窗口助手。以下是那套方案当年的说明，
留作参考。

**脚本是 AutoHotkey v2 语法**（`#Requires AutoHotkey v2.0`）。本机同时装了 v1.1.33 和
v2.0.21，而 `.ahk` 文件类型关联到 v2 的 `AutoHotkeyUX.exe`，所以**必须写成 v2**：
写成 v1 的话双击会报 `#NoEnv` 无法识别而根本跑不起来。启动器直接调
`C:\Program Files\AutoHotkey\v2\AutoHotkey64.exe`，两者的运行结果一致。

只有在 Neovide 窗口处于前台时生效：

| 操作 | 效果 |
| --- | --- |
| `Alt` + 左键拖动 | 移动窗口 |
| `Alt` + `F` | 最大化 / 还原切换 |
| `Alt` + `M` | 最小化 |
| `Alt` + `↑` / `↓` | 最大化 / 还原 |
| `Alt` + `F4` | 关闭（Windows 自带） |

Neovide 内部的键位（`options.lua` 末尾的 Neovide 段）：

| 操作 | 效果 |
| --- | --- |
| `Alt` + `Enter` | 全屏切换（连同任务栏一起隐藏） |
| `Alt` + `Q` | 退出 |
| `Ctrl` + `=` / `-` / `0` | 界面放大 / 缩小 / 复位 |

**踩过的坑**

- `--size` 的单位是**物理像素**，本机 175% 缩放，写 `3150x1837` 实际是 1800x1050 逻辑像素。
- 窗口位置默认落在左上角，所以 AHK 脚本启动后会把它居中一次。
- 拖动是用 `WinMove` 自己跟随光标实现的，**没有**用 `WM_NCLBUTTONDOWN`（HTCAPTION）
  那套系统移动循环——在 winit 的无装饰窗口上它时灵时不灵。
- 热键必须写成 `~!LButton`（带 `~`）。不带 `~` 时 AHK 会吞掉左键按下的原始事件，
  `GetKeyState("LButton")` 立刻变假，拖动循环第一轮就退出，表现是"完全拖不动"。
- `WinMove` 必须**显式传当前宽高**：`WinMove x, y, w, h, hwnd`。若宽高留空，winit 会
  在每次移动时重新套用 `--size`，窗口就跟不上光标（实测拖 200 px 窗口走 246 px）。
  补上宽高后位移与鼠标严格 1:1。
- 脚本是 DPI 感知的（AHK v2 默认如此，`A_ScreenDPI` = 168）。这不影响精度：只要按上面的
  方式显式传宽高，`MouseGetPos` 与 `WinMove` 就都在物理像素坐标系里，实测 1:1。
- `F11` 在旧配置里已经绑定"查找引用"（`keymaps.lua` 第 121 行），所以全屏改用 `Alt`+`Enter`，
  不要用 `F11`。
- 改 `neovide.cmd` 时保持 **CRLF + 纯 ASCII**，用 UTF-8 或 LF 写会让 cmd 解析失败。
- 启动器判断"小工具是否已在跑"用的是 `AutoHotkey64.exe`（v2 的进程名）。早先按
  `AutoHotkey.exe` 判断的版本在 v2 下永远判不到，会重复启动，已改。
- 若日后还要跑别的 AutoHotkey 脚本，启动器里"已有 AutoHotkey 进程就不再启动"的判断会误判，
  届时手动双击 `neovide-frame.ahk` 即可。

## 目录结构

```
D:\neovim\
├── README.md               ★ 本文件：怎么用、目录、插件、键位、性能与回退（仓根，GitHub 首页会直接渲染）
├── config\nvim\            ★ 配置文件全在这里（进 git）
│   ├── init.lua
│   ├── lua\config\         options / keymaps / autocmds / lazy / whichkey_spec
│   │                       livepreview / runner / functions / mirror（GitHub 镜像适配）
│   │                       md-export.lua（<leader>me 导出适配层，2027-01-02）
│   ├── lua\plugins\        ui / editor / files / lsp / treesitter / markdown / tools
│   ├── mkdp-theme.css      markdown-preview 浏览器预览主题覆盖（引用竖线/分割线灰色；表格横向占满规则）
│   ├── md-preview.css      nvim-md-preview 预览/导出样式覆盖（引用块顶格，2027-01-02）
│   └── scripts\            nvim 运行时直接调用的随附脚本（与仓根 scripts\ 运维脚本职责不同）
│       ├── live-server.js
│       └── stamp_pdf.py    PDF 页眉页脚盖印（pypdf + reportlab）
├── docs\                   ★ 交接文档（进 git）
│   ├── STATUS.md           项目状态交接（新会话先读）
│   ├── 改动守则.md         动手前/后的自查清单与文档署名规则
│   └── 工作记录.md         跨领域操作日志（倒序置顶，每条标作者）
├── launchers\              外部可直接点到的入口（进 git）
│   ├── neovidefocus.exe    Neovide 单实例聚焦/启动入口（桌面快捷方式与热键调它；任务栏固定项不调它，原因见「任务栏固定项」）
│   ├── nvim-xdg.c          只做 XDG 注入与转交内核的极小封装源码（编译出 nvim-xdg.exe，供 Neovide 的 --neovim-bin 使用）
│   ├── nvim-xdg.exe        上一行的编译产物（`.exe` 不进 git；重编命令见「新系统部署」）
│   ├── neovide.cmd         Neovide 底层包装脚本（XDG 变量 + PATH + --neovim-bin）
│   ├── neovide-file.vbs    Neovide 文件打开入口（.txt / .md / .vim 双击用，XDG + ime-check + gui-window-fix 齐套）
│   ├── open-in-neovide.vbs 资源管理器右键「nvim(&n)」入口（注册表 *\shell\nvim 调它，静默转 neovide.cmd）
│   ├── txt-open-with-neovide.reg  .txt 关联切换用注册表脚本（双击应用；回滚值见同目录说明注释）
│   ├── md-open-with-neovide.reg   .md 关联切换用注册表脚本（同上，改的是 Applications\neovide.exe 的命令）
│   ├── nvim.cmd            终端启动器
│   ├── 输入法.ahk          豆包输入法 + 编辑器配套脚本（AHK v2，启动项加载）
│   ├── myHotKeyP.htk       HotkeyP 热键配置备份（本机绝对路径，新系统部署时按实际安装位置调整）
│   ├── neovim.ico          文件关联图标
│   └── neovim-new.ico      备用图标
├── scripts\                内部辅助脚本（进 git）
│   ├── focus-or-launch-neovide.ps1  Neovide 聚焦/冷启动回退
│   ├── gui-window-fix.ps1           窗口跑到屏幕外时的后台补救（正常自己退出）
│   ├── ime-check.vbs                 开编辑器前拉起输入法脚本（不在就静默启动）
│   ├── ime-indicator-fix.ps1/.vbs    输入指示器缺失时的登录自检（配合启动项）
│   ├── install-plugins.ps1   插件并行安装脚本（含镜像轮换）
│   ├── config-check.ps1/.lua 配置自检（模块加载、markdown parser、高亮组、vendor 二进制哈希）
│   ├── upgrade-check.ps1/.lua 升级后一键核验（锁一致性、固定版本、解析器、后端切换）
│   ├── health-check.ps1/.lua 完整健康检查（:checkhealth 内核 5 段 + 全部 14 个插件健康段；报告落盘 state\health\，另存 history\ 最近 20 份、nvim 标准错误写 last-stderr.log）
│   ├── shot.ps1              DPI 感知截图工具（见「截图与 DPI」）
│   ├── neovide-frame.ahk      无边框窗口助手 v2（已停用，保留备用）
│   └── .gitconfig-mirror    git 镜像 insteadOf 参考样本
├── build\                  两个聚焦 exe 的 C# 源码 + lnk 备份（进 git）
├── fonts\AgaveNFMono-Regular.ttf  规范化 agave 字体源文件（进 git）
├── local\vim-deus\         复用的 deus 配色插件（本地目录，不在 lazy；运行文件进 git，截图剔除）
│
├── bin\nvim.exe            Neovim 0.13.0 内核 + 工具 dll（活动目录，git 忽略）
├── neovide\neovide.exe     Neovide 0.17.7 图形前端 26 MB（二进制，git 忽略）
│                          （nvim-qt\ 45.7 MB 独立副本已于 2027-01-01 退役移出，
│                           全套在 state\backup\20270101-1055\qt-retire\；旧版 0.9
│                           仍用自己的 C:\nvim\bin\nvim-qt.exe，不受影响）
├── share\  lib\            官方 runtime 与 treesitter 解析器 dll（活动目录，git 忽略）
├── dist\                   内核版本归档（本地留档，git 忽略；见「内核版本切换」）
│   ├── 0.13.0\{bin,share,lib}   当前活动版本快照
│   └── 0.12.6\{bin,share,lib}  上一版本备份（含其自带 parser dll）
├── data\nvim-data\         ★ 插件、LSP 服务端、解析器（运行时，git 忽略；lazy 自动装）
│   ├── lazy\               lazy.nvim 管理的插件
│   ├── lsp_servers\        9 个语言服务器（351 MB）
│   └── site\parser\        treesitter 解析器
├── state\  cache\  run\    会话、swap、着色缓存、日志、运行时临时目录（git 忽略）
└── archive\                历史备份 / 测试产物 / 回滚副本（本地留档，git 忽略）
```

### 路径（XDG 变量，出问题先看这里）

| 变量 | 值 |
|---|---|
| `XDG_CONFIG_HOME` | `D:\neovim\config` |
| `XDG_DATA_HOME` | `D:\neovim\data` → `stdpath('data')` 实际是 `D:\neovim\data\nvim-data` |
| `XDG_STATE_HOME` | `D:\neovim\state` |
| `XDG_CACHE_HOME` | `D:\neovim\cache` |

注意 data 那行：Neovim 会在 `XDG_DATA_HOME` 后面自己加 `nvim-data`，所以插件目录是
`D:\neovim\data\nvim-data\lazy`，不是 `D:\neovim\data\lazy`。手动拷东西别放错层。

**这五个变量只在启动器的子进程里设，不要写进「用户环境变量」持久化**（2027-01-01 定）：
所有入口（`neovidefocus.exe`、`focus-or-launch-neovide.ps1`、`neovide.cmd`、`nvim.cmd`、
`neovide-file.vbs`、`open-in-neovide.vbs`）自己都会设。持久设置的害处是污染别的东西：
旧版 0.9 内核一继承就会去读这里的配置、撞上 `init.lua` 的版本守卫；从旧版运行中的窗口
右键「固定到任务栏」得到的快捷方式只指向裸 `nvim-qt.exe`，也会继承，于是每次固定都复现
"需要 Neovim 0.10 以上，当前版本是 0.9.0"的红字。代价是：终端里裸跑
`D:\neovim\bin\nvim.exe` 不再自动读本配置（会落到旧配置并被旧仓的反向守卫拦下），
请改用 `launchers\nvim.cmd`。

### 任务栏固定项（图标重复问题，2027-01-01 定案）

**规律：任务栏固定项必须直接指向“真正创建窗口的那个 exe”，不能指向任何启动器/包装程序。** Windows 的任务栏分组看的是**窗口进程来自哪个可执行文件**，固定项上写的 `System.AppUserModel.ID` 属性在分组时不起作用（实测验证：给两个固定项写了与窗口 exe 同名的应用标识，重启资源管理器后仍是四个图标）。所以只要固定项指向 `neovidefocus.exe`、`nvim-old.exe` 这类包装，就一定会出现“固定项一个图标 + 运行窗口一个图标”的重复。

两个版本的做法：

| 版本 | 固定项目标 | 环境怎么来 |
|---|---|---|
| 新版 | `D:\neovim\neovide\neovide.exe` + `--neovim-bin "D:\neovim\launchers\nvim-xdg.exe"` | `nvim-xdg.exe` 在起内核前把五个 `XDG_*` 设进自己的环境，再原样带参数启动 `D:\neovim\bin\nvim.exe`（内核挂在作业对象上，Neovide 关窗时不留孤儿进程） |
| 旧版 | `C:\nvim\bin\nvim-qt.exe`，无参数 | 全局 `XDG_*` 已撤，nvim-qt 找不到 `D:\neovim` 的变量，自然读 `%LOCALAPPDATA%\nvim` 那套旧配置 |

代价（已与用户确认接受）：固定项不经启动器，「重复点击只聚焦已有窗口」这个自定义行为不存在了，替代它的是 Windows 原生行为——应用在运行时点固定项是激活现有窗口，要开新实例用右键菜单或中键。桌面快捷方式仍走 `neovidefocus.exe` / `start-nvim-old.vbs`，它们开的窗口会并进对应的固定项，不影响图标数量。

改法留档：两个固定项原件在 `state\backup\20270101-1730\taskbar-pins\`。以后要改，用 `WScript.Shell` 的 `CreateShortcut(...).Save()` 直接改目标与参数，再重启资源管理器（改完不重启，任务栏仍按旧缓存显示）。

### Neovide 聚焦桩（2027-01-01 修：最小化后热键唤不回，作者：豆包）

**现象**：Neovide 在桌面上时，HotkeyP 热键、桌面快捷方式都能把它拉到前台；一旦最小化，同样操作毫无反应。

**根因（实测）**：`neovidefocus.exe` 原来用 `Process.MainWindowHandle` 找窗口。这个属性返回“该进程第一个可见且无所有者的顶层窗口”，而 winit 给每个线程建了一个顶层窗口 `Winit Thread Event Target`（**无标题、始终可见、无所有者**）。真窗口在桌面上时排在它前面，取到的是真窗口；真窗口一最小化就掉到 Z 序末尾，取到的变成那个事件窗口——`IsIconic` 恒为 false，于是既不 `SW_RESTORE` 也不置前，`SetForegroundWindow` 打在一个看不见的窗口上，表现成“没反应”。

**改法**：桩内自己 `EnumWindows` 枚举该进程的顶层窗口，跳过 `Winit Thread Event Target`、`*IME` 类和没有标题/没有 `WS_CAPTION` 的窗口，只认带标题的真窗口；最小化则 `SW_RESTORE`，否则 `SW_SHOW`；`SetForegroundWindow` 被拒时回落 `SwitchToThisWindow`。

**现状（2027-01-01 20:22 起）**：源码是 MinGW C 的 `build\neovidefocus.c`，图标资源 `build\neovidefocus.rc`；已补第三态——窗口已是前台且未最小化时 `SW_MINIMIZE`，使 Win+N 与 Win+B 一样能“藏／显”。C# 版 `build\neovidefocus.cs` 只作历史参考。重编译两步（都要做，缺 `.rc` 就没有图标）：

```
windres -i build\neovidefocus.rc -o build\neovidefocus_res.o
gcc -municode -mwindows -O2 -Wall -o launchers\neovidefocus.exe build\neovidefocus.c build\neovidefocus_res.o
```

**验证（2027-01-01）**：19:16 首修——最小化后调桩，真窗口 `IsIconic` false 且成前台；被 Edge 挡住时调桩成前台且窗口状态不变。20:25 复测三态——可见且在前后台 → 最小化 → 再调还原为前台 → 再调又最小化，日志 `minimized`／`focused … iconic=1` 交替，全文 324 行均为 CRLF、无乱码字节。

**工具体提醒**：`neovidefocus.exe` 现在只服务 **HotkeyP 热键** 与 **桌面快捷方式**；任务栏固定项直连 `neovide.exe`，不走这个桩（见上一节）。

## 启动链路（`config\nvim\init.lua` 的实际顺序）

| 顺序 | 做什么 | 注意 |
|---|---|---|
| 0 | 版本守卫：`has("nvim-0.10")==0` 就打一行红字说明并 `return` | 旧内核误加载本配置时会停在这里，不是崩 |
| 1 | 大文件启动期决策：命令行文件 ≥1 MB 或 ≥10000 行时，先把 `g:matchup_matchparen_enabled` 设 0 | 阈值与 `config\autocmds.lua` 的 BigFile 块同步维护，改一处要改两处 |
| 2 | `vim.g.mapleader` / `maplocalleader` 都设为空格 | 见「键位」 |
| 3 | `config.options` | 选项、字体分前端两支、`background=dark` |
| 4 | `config.colors` | deus 之上的色温/亮度微调，须在 lazy 加载配色之后仍生效 |
| 5 | `config.markdown-heading.setup()` | 标题井号单独成组，必须在首个 markdown buffer 之前注入 |
| 6 | `config.lazy` | lazy.nvim 引导、禁用内置插件、安装缺失插件 |
| 7 | `config.workroot` | 首页 f/t 的搜索起点（启动器把 cwd 带到程序目录） |
| 8 | `config.keymaps` → `config.autocmds` | 直键与自动命令 |
| 9 | `config.cnpairs` | 中文标点配对/退格，独立于 nvim-autopairs，启动即注册 |
| 10 | `config.whichkey_spec.maps()` | 映射在 init 阶段建好；`keys()` 等 which-key 加载后再注册提示 |
| 11 | `config.mdtable` / `functions` / `livepreview` / `runner` / `markdown-list.setup()` / `markdown-color.setup()` | 都用 `pcall` 包着，哪个模块失败只告警、不中断加载 |
| 12 | 启动留痕 + shada 保护 | 每次启动往 `D:\neovim\run\startup.log` 追加一行（argc、cwd、argv），便于分辨"带文件启动"还是"窗口本来没关"；命令行含 `--headless` 时 `shadafile=NONE`，防止一次性实例写坏 history/mark |

**两条硬规矩**

- **不要在 `init.lua` 里 `require` 插件本体**。一句 `require("blink.cmp")` 就能把 event 懒加载白做（实测能把 265 ms 全还回来），而且不会报错。
- 新模块接进来用 `pcall` + `vim.notify` 告警，别让一个可选模块失败拖垮整套配置。

## 插件与懒加载（lazy.nvim）

- 锁文件 `config\nvim\lazy-lock.json` 记录 **61 个插件**（2027-01-02 新增 `ywsrock/nvim-md-preview`，由 60 增至 61；2027-01-01 P2-8 相较 2026-12-31 移除闲置的 `telescope-file-browser.nvim`、`telescope-project.nvim`，2027-01-01 整体停用 `render-markdown.nvim`——其渲染过的 buffer 会使大文件 inccommand 替换预览变慢约 6.8 倍，并于同日 P2-8 审计移除无键位入口的 `neogit`+`diffview.nvim`、`nvim-spectre`）；插件实体在 `D:\neovim\data\nvim-data\lazy\`
- 声明按用途拆成 10 个文件（`config\nvim\lua\plugins\`），配置逻辑在 `config\` 里，两边职责分开

| 声明文件 | 主要内容 |
|---|---|
| `ui.lua` | `bufferline`、`lualine`、`alpha`、`which-key`、`indent-blankline`、`snacks.nvim`（通知，替代 `nvim-notify`）、`fidget`、`navic`、`zen-mode`、`neoscroll`、`nvim-web-devicons`（+ 本地 `local\vim-deus` 配色） |
| `editor.lua` | `flash`、`Comment`、`surround`、`dial`、`numb`、`colorizer`、`illuminate`、`vim-autopairs`、`gitsigns`、`fugitive`（`<leader>gy` 走其 `:GBrowse!`）、`git-blame`、`todo-comments`、`trouble`、`bqf`、`NeoZoom`、`cinnamon`（禁用保留；`neogit`/`spectre` 已于 2027-01-01 P2-8 移除） |
| `files.lua` | `telescope` + media-files / projects / vim-bookmarks、`nvim-tree`、`project.nvim`、`persisted`、`toggleterm`、`vim-bookmarks`、`plenary`、`nvim-web-devicons`（`telescope-file-browser.nvim`、`telescope-project.nvim` 于 2027-01-01 移除） |
| `lsp.lua` | `nvim-lspconfig`、`mason`、`conform`、`nvim-cmp` + 5 个源（回退后端，默认 blink；切回前须先 `:Lazy install`，见「回退」）、`LuaSnip`、`friendly-snippets` |
| `blink.lua` | `blink.cmp`（补全后端，与 cmp 二选一，由 `config\cmp_backend.lua` 切） |
| `treesitter.lua` | `nvim-treesitter`、`rainbow-delimiters`、`ts-context-commentstring`、`ts-autotag` |
| `markdown.lua` | `markdown-preview`（锁 tag `v0.3.2`）、`nvim-md-preview`（`<leader>me` PDF 导出；二进制 v0.12.0 归档 + 启动兜底）、`vim-table-mode`、`bullets.vim`、`nvim-treesitter` |
| `tools.lua` | `vim-matchup`、`outline`、`vim-startuptime`、`copilot.vim`（`InsertEnter` 触发）、`vim-translator`、`vim-bbye`、`numb`、`vim-repeat`、`vim-rhubarb` |
| `harpoon.lua`、`ime.lua` | `harpoon`（clone 地址走 `config\mirror.lua`）、`neov-ime`（锁 commit `d4e0304`，锁外归档；仅 Neovide 加载） |

**内置插件禁用清单**（`config\lazy.lua` 的 `disabled_plugins`）：`gzip`、`tarPlugin`、`zip`、`tohtml`、`tutor`、`netrwPlugin`、`rplugin`、`osc52`、`dir`、`man`、`net`、`spellfile`、`matchit`。

- 名单必须写 **0.13 运行时的实际文件名**：`tar` 匹配不到 `tarPlugin.vim`，写错等于没禁（`zip` 的文件名是 `zip.lua`，同理）。
- `tohtml` 在 0.13 运行时已无对应文件，留着只是空条目，无害。
- `matchit` 可以禁，因为 `vim-matchup` 已接管 `%` 配对；禁用后省掉 `opt/matchit` 与 `plugin/matchit` 两处 sourcing。

**懒加载踩坑索引**：见「这类优化里踩过、别再踩的坑」。

### 升级与核验（2027-01-01 固化，作者：WorkBuddy）

**固定版本（3 个；其余插件仍跟分支最新，不搞全量锁 tag）**

| 插件 | 固定方式 | 依据 |
|---|---|---|
| `blink.cmp` | spec `tag = "v1.10.2"` | main 已滚到依赖未发布的 v2；`target/release/libblink_cmp_fuzzy.dll` 是手动放置的非 git 产物 |
| `markdown-preview.nvim` | spec `tag = "v0.3.2"`（v0.3.2 安全更新，2027-01-01 升级） | 自带 `build.lua` 安装/更新时会联网下载服务端二进制，本机直连 release 易超时 |
| `neov-ime.nvim` | spec `commit = "d4e0304…"`（锁外） | `cond` 仅 Neovide 为真，不进 `lazy-lock.json`，`:Lazy restore` 或新机部署不会安装它 |

**非 git 二进制产物归档**：`state\vendor\`（`manifest.json` 记 SHA-256，`README.md` 记恢复步骤）保存 `libblink_cmp_fuzzy.dll`、`markdown-preview-win.exe` 的原始副本；`state\vendor\neov-ime.nvim\d4e0304\` 另存锁外插件整目录（含 `.git`）。运行期文件或归档副本缺失/哈希不符时，`config-check.ps1` 与 `upgrade-check.ps1` 都会报 FAIL。注意 `state\` 不进 git，这份归档仅本机留档：新系统部署请先从旧机拷贝 `state\vendor\`，否则按固定版本重新获取二进制。哈希清单另有**入库副本** `docs\vendor-manifest.json`（2027-01-01 补，作者：WorkBuddy）：`state\` 与 `archive\` 均被 git 忽略，磁盘损坏时已知良好版本的哈希基准会随之丢失，故在 git 跟踪的 `docs\` 留一份 byte 级一致快照随仓库推送；维护约定是改 `state\vendor\manifest.json` 后同步覆盖该副本，不一致时以 `state\` 版为准。

**GitHub 镜像适配层**：`config\mirror.lua` 统一生成 `vim-fugitive` 与 `harpoon` 的 clone 地址（默认 `https://gh-proxy.com/` 前缀，与旧硬编码逐字一致）。临时切换不改文件：`$env:NVIM_GH_MIRROR = "direct"`（直连，`off`/`none` 同义）或自定义前缀（如 `"https://ghfast.top/"`，末尾 `/` 自动补）。只影响之后的新 clone/fetch，已装插件的 `origin` 不会自动改写；`config\lazy.lua` 里 lazy.nvim 自身首次引导仍直连。

**升级后核验入口（只读）**

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File D:\neovim\scripts\upgrade-check.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File D:\neovim\scripts\config-check.ps1
```

- `upgrade-check.ps1`（`upgrade-check.lua`）共 11 项：内核 ≥ 0.13.0；启动期 `vim.deprecate` 弃用提示（配置自身来源 FAIL，仅第三方插件来源 WARN）；`lazy-lock.json` 60 项与 git HEAD 一致；锁外目录恰为 7 个（6 个 cmp 回退 + `neov-ime.nvim`）；三个固定版本断言；vendor 二进制哈希；treesitter 20 个 parser；picker 双后端切换；cmp 回退链。`XDG_STATE` 指向临时目录、跑完即删，不碰会话 `last.vim`。
- `config-check.ps1` 校验 16 个自定义模块加载、markdown parser、高亮组与 vendor 哈希。
- **当前已知 WARN**：`bufferline.nvim` 启动期 61 次调用已弃用 API `vim.F.if_nil`（替代 `vim.nonnil`，Neovim 0.15 移除）；属插件上游问题，等其更新，不计入 FAIL。
- `lazy\` 目录 70 个 = 锁文件 63 + cmp 回退 6 + `neov-ime.nvim` 1（`render-markdown.nvim` 已停用归档，不在 `lazy\` 内）。

**插件 / 内核升级 runbook（2027-01-01 固化，作者：WorkBuddy）**

- **普通插件**：`:Lazy update`（可带插件名只更单个）→ `:messages` 无红字 → 回跑上面两个核验脚本 → 实际使用半天观察补全、TS 高亮、中文输入。回退用 `:Lazy restore`（以锁文件为准）。
- **nvim-treesitter（与内核 ABI 耦合最强，单独流程）**：它走 `main` 分支且 `build = ":TSUpdate"`，查询与解析器都跟 Neovim 版本联动，顺序不能乱：
  1. 先升内核（`bin\`、`share\` runtime），换内核后解析器 dll 必须重编译，不能跨版本复用；
  2. 启动 nvim 让 build 钩子跑 `:TSUpdate`（或手动执行），确认无 ABI mismatch 报错；
  3. `:TSInstallInfo` 核对 20 个语言 parser 齐全；
  4. 打开 markdown / lua / c 样例确认高亮正常——注意 `queries\markdown_inline\highlights.scm` 是对 runtime 查询的**整体替换**（非 `; extends`），treesitter 或内核升级后要复查该查询能解析、行为不变；
  5. 回跑 `upgrade-check.ps1`（含 20 parser 检查）与 `config-check.ps1`；
  6. nvim-treesitter `main` 跟随 Neovim HEAD，若 Neovim 新版引入破坏性查询变更导致高亮异常，先把 treesitter spec 锁到最近可用 commit 再排查，等上游适配再解锁。
- **锁版本插件升级**（blink.cmp / markdown-preview.nvim / neov-ime.nvim）：改 spec 固定值 → 更新 `state\vendor\` 归档 → 重跑核验；markdown-preview 升级前先读其 release notes，服务端二进制需手动经镜像下载（见上文归档小节）。

## 键位（一页看完）

- `mapleader` 与 `maplocalleader` **都是空格**（`init.lua:70-71`）
- `<Space>`、`s`、`\` 三个前缀都先映射成 `<Nop>`（`config\keymaps.lua:6-10`），which-key 才会把它们当"有子项的前缀"在按下时弹菜单
- 键位总表在 `config\nvim\lua\config\whichkey_spec.lua`（约 24 KB），是从旧版三个 which-key 文件（约 700 行 v2 写法）迁来的；which-key v3 的 `register` 不再自动建映射，所以这里用 `vim.keymap.set` 显式建、`keys()` 只负责提示文案
- `config\keymaps.lua` 另有 **91 处**直键（普通/可视/插入/终端模式）

常用直键与代表项：

| 键 | 作用 |
|---|---|
| `\m` | `:StartupTime` 启动耗时拆解屏（`\` 是速查表前缀） |
| `\s` | 全文替换（可视模式只替换选区）；`\c` / `\a` / `\F` / `\h` 是按键/Alt/功能键/常用原生键速查表 |
| `<Space>a` / `<Space>e` / `<Space>h` | 回首页 Alpha / 文件树 / 取消搜索高亮 |
| `<Space>o` / `<Space>i` | 去行尾空白 / 切换忽略大小写 |
| `<Space>/` / `<Space>z` / `<Space>P` | 注释当前行 / ZenMode / 项目列表 |
| `;` ↔ `,` | 互换（`,` 才是 `:`） |
| `j` / `k` | 折行时按屏幕行移动（带计数则按真实行） |
| `Y`（可视） | 复制到系统剪贴板 |
| `gx` | 用默认浏览器打开光标处链接/文件 |

> 键位与旧版**逐条对齐**（迁移时把 Packer→lazy、hop→flash、symbols-outline→outline、renamer→LSP rename、vim-session→persisted 都换成了等价命令），所以两套可以混着用，不用重学。

## 启动耗时

### 当前基线（2026-12-30 实测，作者：豆包）

| 口径 | 结果 |
|---|---|
| headless 完整加载（`--headless -i NONE --startuptime <log> -c "qa!"`，取末行 `--- NVIM STARTED ---`） | 133.7 / 129.5 / 131.5 ms，中位 **131.5 ms** |

这一栏和下面历史章节里的 `tWin`/`tReady` 是两套口径（内核加载完 vs GUI 事件时间戳），不能直接相减比较。GUI 侧现状要用 `archive\test\bench-params.ps1` 重跑，本文件暂未更新。

> 与 12-28 记录里"0.13 headless 完整加载约 370 ms"差约 240 ms。两次的完整命令行、是否带 `-i NONE`、当时插件与 shada 状态都没能逐项对齐，因此把这个差额记为**未解释**，两边的数字都保留原样，别用来做回归判断。

### 历史留档：2026-12-23 复测（0.12.6 内核，含 GUI 前端）

> **2026-12-28 校准**：0.12.6 已弃用并于本日连同 `dist\0.12.6` 归档一并移除，本节 0.12.6 数字仅作历史留档，**不得作为版本回归判断依据**——12-28 同版本 headless 复测约 363.9 ms，与下表 140.6–146.0 ms 相差约 220 ms，属测量时点/环境差异（见工作记录 12-28 08:15/08:25 条口径说明）。当前内核 0.13.0 headless 完整加载约 370 ms（12-28 实测）。warmup 预热模块已移除（预热路线 12-25 19:58 判定闭环无效），blink 恢复纯 event 懒加载。

**测量方法**：`nvim --headless --startuptime <log> -c "qa!"` 量"内核 + 配置完整加载"；
GUI 侧用 `D:\neovim\archive\test\bench-params.ps1` 量"进程启动 → 出现窗口"（tWin）和"进程启动 → VimEnter"（tReady，配置加载完毕），各跑 3 轮取中位数。

| 前端 + 内核 | 窗口出现 tWin | 配置加载完 tReady |
|---|---|---|
| Neovide 0.17.7 + 0.12.6 | 47 ms | **282 ms** |
| nvim-qt + 0.12.6 | 184 ms | 340 ms |
| nvim-qt + 0.9.0-dev | 171 ms | 1609 ms |

内核侧 headless：0.12.6 完整加载 140.6–146.0 ms（中位 142 ms，优化前 403–410 ms）；0.9.0-dev 旧配置 headless 被 copilot 插件拖住、未走到 STARTED 行，GUI 实测 tReady 1609 ms（12-18 headless 基线约 1290 ms）；`-u NONE` 空内核 40 ms。

**2026-12-18 做的三处优化**（`config/lazy.lua`、`plugins/blink.lua`、`plugins/lsp.lua`）：

1. blink.cmp + LuaSnip 从 `lazy = false` 改成 `event = { "InsertEnter", "CmdlineEnter" }`。这两样在旧写法下占启动时间约 265 ms（2/3）。代价：启动后**第一次**进插入模式有一次约 250 ms 的加载停顿。
2. `change_detection.enabled = false`：不再每次启动扫描插件目录是否被外部改过（省约 20 ms）。
3. `performance.rtp.reset = false`：启动时不重算 runtimepath（省约 15 ms）。

第 1 条带来的副作用要记牢：LSP 的补全能力以前在启动时算（`require("blink.cmp")`），现在挪到 `before_init` 里合并——
启动时只放 `make_client_capabilities()` 打底，等 LSP 客户端真要起来时才 `require("lazy").load` 把 blink 装进来再覆盖。
所以 `foldingRange` 仍然在，blink 的 `insertReplaceSupport` 也仍然在（2026-12-18 用 `vim.lsp.config.lua_ls.before_init` 实测两者都为 true）。
以后再动这块，先跑一遍这个检查，别让补全能力悄悄退回默认值。

**用户已确认**：首次进插入模式那一下约 250 ms 的停顿可以接受（2026-12-18，"节约 250 ms，感觉还行"）。所以别为了消掉它把 `event` 改回 `lazy = false`。

### 这类优化里踩过、别再踩的坑

- **别用 `--cmd "qa!"` 测启动**：`qa!` 在配置加载前就退出，量出来的是内核启动（40 ms），会被误当成配置启动时间。
- **别改 `defaults.lazy`**：改成本按需加载，实测耗时零变化。时间花在显式 `lazy = false` 的插件上，只能逐个给 `event`。
- **给插件加 `event` 之前，先查有没有人 `require` 它**：`lsp.lua` 里一句 `require("blink.cmp")` 就能把 265 ms 全还回来，而且人不报错、只是白忙。
- **headless 验懒加载要用 `feedkeys`**：`startinsert` 不触发，`mode` 还是 `n`，会误判成"没生效"。
- **拆账要用 A/B 副本**：`--startuptime` 只记录 `sourcing`/`require`，插件 `config` 函数和 lazy 的 spec 求值不留痕迹（2026-12-18 有 240 ms 是"看不见"的），只能拷一份配置到 `archive\test\prof`、改 `XDG_CONFIG_HOME`、一次改一处来定位。

## 实测性能（2026-12-13，本机；历史留档）

> 注意：这一节的新配置数字是用 `--cmd "qa!"` 测的，那个 `qa!` 在读配置**之前**就执行了，
> 所以 48–56 ms 实际只是 nvim 内核启动，不含配置与插件。真实完整加载见「启动耗时」的当前基线。
> 表里的"新配置"指 0.12.6，该内核已移除，这些数字只用来对比当时的优化思路。

测量方法：`nvim.exe --headless --startuptime <log> --cmd "qa!"`，读日志末行时间，各场景重复 3–4 次取范围。

| 场景 | 旧配置（0.9-dev） | 新配置（0.12.6） |
|---|---|---|
| 空启动 | ~1850 ms | **48 – 56 ms** |
| 打开 239 KB / 9101 行 markdown | ~3457 ms | **62 – 68 ms** |
| 打开 765 KB / 30801 行 markdown（触发大文件保护） | — | **68 – 74 ms** |
| 启动时加载的插件 | 77 个全部 | 按事件懒加载，常用路径 0 个 |

提速主要来自三处：
1. **关掉 regex 语法，高亮全交给 treesitter**（`options.lua` 里的 `syntax off`）。
   旧配置打开大 markdown 时 `syntax/markdown.vim` 会连带加载 `syntax/html.vim`，单项就吃掉 520 ms 以上。
2. **插件按需加载**：gitsigns、colorizer、lualine、bufferline 等只在真正用到时才起，
   gitsigns 还加了 `max_file_length = 40000`（超长笔记不挂 git 标记）。
3. 去掉 `plasticboy/vim-markdown`（它在大文件上要 700 ms）；表格和列表重编号改由
   `vim-table-mode` + `bullets.vim` 承担，命令名不变。

## 和旧配置的功能对照

功能都在，但底层插件换了几处，**键位保持一致**：

| 旧 | 新 |
|---|---|
| packer.nvim | lazy.nvim（`<leader>p` 那组 Packer 命令已删除） |
| hop.nvim（`<leader>j` 跳转） | flash.nvim（键位不变） |
| symbols-outline | outline.nvim（`:Outline`，`<leader>lo`） |
| renamer.nvim | LSP 重命名（`<leader>lr`） |
| vim-session | persisted.nvim（`<leader>qs` 保存、`<leader>ql` 载入） |
| sniprun | `config/runner.lua`（`<leader>rs` 运行选区、`<leader>rS` 运行文件） |
| null-ls | conform.nvim（`<leader>lf` 格式化，`markdown` 保存时不自动格式化） |
| 浏览器 Markdown 预览 | `<leader>mp` 浏览器预览；编辑页内不做就地渲染（`render-markdown.nvim` 于 2027-01-01 整体停用并归档）；颜色宏 `\color{COLOR}{TEXT}` 仍由独立模块上色 |
| harpoon / open-url | 未迁移（这两个没在用） |
| nvim-qt（旧 GUI） | Neovide 0.17.7，普通窗口（原生标题栏） |
| 配色 `deus` | 仍是 `deus`，直接复用旧环境的 `vim-deus` 插件目录 |
| alpha 启动页 | 与原配置一致：同一套 ASCII "neovim"、f/e/p/r/t/c/q 七个按钮 |

### 关掉 regex 语法的影响

`vim.bo.syntax` 为空，配色全部来自 treesitter。已装解析器的语言高亮正常：
markdown、markdown_inline、lua、vim、vimdoc、html、css、json、yaml、bash、python、
javascript、typescript、tsx。

没装解析器的语言（比如 PowerShell、TOML、ini）打开后**没有彩色高亮**。需要时补装：

```vim
:TSInstall pwsh toml
```

treesitter 装完要重启一下。

## 常用操作

| 想做什么 | 怎么做 |
|---|---|
| 看插件状态 / 更新 | `:Lazy` |
| 装语言服务器 | `:Mason`（网络不好时可手动 npm 装到 `data\nvim-data\lsp_servers`） |
| 看 LSP 是否挂上 | `<leader>li`（`:checkhealth vim.lsp`） |
| 诊断面板 | `<leader>ld`（Trouble） |
| 符号大纲 | `<leader>lo`（Outline） |
| 全文搜索 | `<leader>ft` |
| 就地渲染 markdown | 无（`render-markdown.nvim` 于 2027-01-01 整体停用并归档，编辑页内不渲染表格/标题等；浏览器预览见 `<leader>mp`）；颜色宏 `\color{COLOR}{TEXT}` 仍由独立 extmark 模块上色 |
| 浏览器预览 | `<leader>mp`（sammaji/markdown-preview.nvim，中文排版样式见 `mkdp-theme.css`） |
| 导出 PDF / Slides | `<leader>me`（命令行预填 `1`：回车=PDF，删 `1` 输 `2`=slides，Esc 取消；详见下方专节） |
| 按 `,` 看 markdown 片段 | 插入模式按 `,` 停一下，会弹提示（标题、表格、颜色、居中图片等） |

`,1`..`,6`（标题）、`,t2`..`,t6`（表格）、`,C`+颜色字母，这些只在
markdown / text / gitcommit / pandoc 里生效，而且是 buffer 局部，不影响别的文件打字。

### Markdown 预览与 PDF 导出（2027-01-02，作者：WorkBuddy）

| 入口 | 行为 |
|---|---|
| `<leader>mp` | `sammaji/markdown-preview.nvim` 浏览器预览；中文排版习惯（段首 2em、引用块顶格、有序列表右移等）由 `config\nvim\mkdp-theme.css` 控制 |
| `<leader>me` | `ywsrock/nvim-md-preview` 导出；命令行预填 `1`，回车即 PDF，删 `1` 输 `2` 导出 slides，Esc 取消；确认后命令行提示自动清空 |

配套文件与职责：

- `config\nvim\lua\plugins\markdown.lua`：声明两个预览插件；`nvim-md-preview` 设 `docx_engine = "none"`（PDF 走本机 Edge 无头打印，不下载 pandoc/Typst；DOCX/HTML/EPUB 需改回 `"pandoc"`），`custom_css` 指向 `md-preview.css`，`init` 负责运行期二进制缺失时从 `state\vendor` 回填。
- `config\nvim\lua\config\md-export.lua`：`md-export.lua` 导出适配层——预处理图片路径（staging 副本写到 `cache\nvim\md-export\`）、等待服务就绪、Python 解释器动态探测、回调异步盖印页眉页脚、输入提示清除。
- `config\nvim\md-preview.css`：预览与导出共用的样式覆盖（去标题竖线、引用块 `text-indent:0` 等）。
- `config\nvim\scripts\stamp_pdf.py`：用 `pypdf + reportlab` 给导出 PDF 盖印页眉（文档标题＝去扩展名的文件名，过长按页宽截断）与页脚（第 X 页 / 共 N 页），写同目录唯一临时文件并原子替换，异常时清理不留残留；缺依赖时只发 WARN、保留未盖章 PDF。依赖装在稳定系统 Python `C:\Python3`（3.9，pypdf + reportlab 4.x；reportlab 5.x 需 3.10+），探测顺序为 `vim.g.md_export_python` → `py -3` → `python` → 常见系统 Python 动态发现，不依赖任何 agent 沙箱内部路径；**不把 chocolatey 的 `C:\ProgramData\chocolatey\bin\python.exe` 当候选**（2027-01-02 实测那是 MinGW 的 shim，指向 `libpython3.9.dll`，连 pip 都没有）。
- **两处 `scripts\` 职责区分**：`config\nvim\scripts\` 放 nvim 运行时按 `stdpath("config")` 直接调用的随附脚本（`live-server.js`、`stamp_pdf.py`）；仓根 `scripts\` 放运维/自检/部署辅助脚本（`config-check`、`upgrade-check`、`install-plugins` 等，进 git）。

**已知限制（Edge 打印引擎）**：导出 PDF 视觉正常，但中文复制/检索会得到康熙部首码位（如 `⽤`、`⽂`、`⼀`，U+2F00–U+2FDF），源于字体子集 ToUnicode 映射，改 CSS 无法解决；需要可复制文字时须改用 pandoc/Typst 引擎（`docx_engine = "pandoc"`，会增加约几十 MB 下载）。

## 出问题怎么查

```powershell
# 1. 配置有没有报错
D:\neovim\bin\nvim.exe --headless -c "lua print('ok')" -c "qa!"
# 2. 启动耗时明细
D:\neovim\bin\nvim.exe --headless --startuptime %TEMP%\st.txt -c "qa!"
# 3. 健康检查
#    在 nvim 里执行 :checkhealth 只覆盖内核段——懒加载插件的 health 模块
#    不在 runtimepath 上、不会被自动点名。全量检查（5 内核段 + 14 插件段，
#    报告落盘 state\health\last-report.txt）：
powershell -NoProfile -ExecutionPolicy Bypass -File D:\neovim\scripts\health-check.ps1
# 4. 配置自检 / 升级后一键核验（只读；见「升级与核验」）
powershell -NoProfile -ExecutionPolicy Bypass -File D:\neovim\scripts\config-check.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File D:\neovim\scripts\upgrade-check.ps1
```

排查顺序：先看 `launchers\nvim.cmd` 里四个 XDG 变量对不对，再看 `data\nvim-data\lazy` 里插件在不在，
最后看 `:Lazy` 里有没有 build 失败（telescope-fzf-native 需要 cmake，已装）。

## 内核版本切换

**目录布局**：活动目录固定 `bin\`、`share\`、`lib\`；每个历史版本归档在 `dist\<版本>\{bin,share,lib}`，二进制不进 git。

**切换脚本**：`scripts\switch-nvim-version.ps1 <版本号>`

```powershell
# 先关闭所有 nvim-qt / Neovide / nvim 实例，再执行：
pwsh -File D:\neovim\scripts\switch-nvim-version.ps1 0.12.6
```

脚本流程：① 探测当前活动版本，先把活动目录归档到 `dist\<当前版本>`（若该版本目录尚缺，避免切走后无法回退）；② 把目标版本的 `bin\`、`share\` 镜像到活动目录；③ `lib\` 仅在目标版本带 lib 时镜像（见下条 ABI 注意）；④ `--version` 校验版本号。

**内核路径收口（解耦）**：所有启动器（`nvim.cmd`、`neovide.cmd`、`neovide-file.vbs`、`open-in-neovide.vbs`、`focus-or-launch-neovide.ps1`、`neovidefocus.exe` 桩）与 `config/runner.lua` 一律先读环境变量 `NEOVIM_BIN`，缺省才回落 `D:\neovim\bin\nvim.exe`；脚本内其余路径由 `D:\neovim` 根目录推导。换内核二进制时活动目录位置不变，启动器无需改路径。（qt 专属的 `nvim-qt.cmd`、`nvim-qt.vbs`、`focus-or-launch.ps1` 已于 2027-01-01 随 qt 退役，不在此列。）

**ABI 绑定与升级后复核（重要）**

- `lib\nvim\parser\*.dll`（treesitter 解析器）、blink.cmp 的 Rust 预编译库等二进制随内核 ABI 编译，**大版本换内核后必须重编译/重装**，不能跨版本直接复用。
- `dist\0.12.6` 归档含其自带 `lib\` parser dll，回滚到 0.12.6 可直接复用；切换脚本在目标归档**缺** lib 时才告警、不镜像删除活动 lib（防未来归档漏 lib）。
- 活动 0.13 内核的 `lib\` 已对齐 0.13 官方包（含 `diff.dll`）；历史上 0.12.6 自带 parser 在 0.13 切换时曾漏更新，现已纠正。
- 大版本升级后，需对照新 runtime 复核整体替换的查询文件 `config\nvim\queries\markdown_inline\highlights.scm`（它不会自动跟新）；详情见 `STATUS.md` 第 19 条。
- 升级内核前先备份当前活动 `bin\share\lib`，或直接跑切换脚本让它自动归档；升级后先跑 `scripts\upgrade-check.ps1` 与 `scripts\config-check.ps1` 回归，再在真实使用中观察补全、TS 高亮、中文输入上屏与 `:messages` 红字告警。

## 回退

### 整目录回退

```
ren D:\neovim D:\neovim_old
```

C 盘旧配置完全没动，删掉 `D:\neovim` 也不影响它继续用。

### 切回 nvim-cmp 补全后端（回退链，作者：WorkBuddy，2027-01-01 补）

补全默认用 `blink.cmp`；`nvim-cmp` 链路原样保留作回退，由 `config\cmp_backend.lua` 的 `default` 或环境变量 `NVIM_CMP` 切换。**它不是"改一行就能直接用"**：

- 回退链共 **6 个插件**：`nvim-cmp` 本体 + `cmp-nvim-lsp`、`cmp-buffer`、`cmp-path`、`cmp-cmdline`、`cmp_luasnip`（`LuaSnip`、`friendly-snippets` 与 blink 共用，不受影响）。它们挂在 `plugins\lsp.lua` 的 `cond` 上，默认（blink）不加载，**不在 `lazy-lock.json` 中，版本也没有固定**；`:Lazy restore` 或新机部署都不会安装它们。
- 本机当前 `data\nvim-data\lazy\` 下这 6 个目录都在（2027-01-01 核实），可直接切换；换机器、清理插件或 `:Lazy clean` 后需重新安装。
- 切换步骤：
  1. 把 `config\cmp_backend.lua` 的 `default` 改为 `"cmp"`，或临时设 `$env:NVIM_CMP = "cmp"`；
  2. 重启前先关掉所有 Neovide / nvim-qt / nvim 窗口（GUI 单实例会把启动转给旧实例，环境变量进不去）；
  3. 启动后执行一次 `:Lazy install` 把 6 个插件装齐（需要网络，直连 GitHub 失败时走 `scripts\install-plugins.ps1` 的镜像轮换），装齐后再重启。
- 切回 blink：把 `default` 改回 `"blink"`（或去掉 `NVIM_CMP`）即可，无需卸载。
- 若长期使用 cmp，建议把 `:Lazy install` 后 `lazy-lock.json` 产生的变更一并提交，固定这 6 个插件的版本。

### 恢复非 git 二进制产物（state/vendor，作者：WorkBuddy，2027-01-01 补）

- 台账 `state\vendor\manifest.json` 登记 3 项：`blink.cmp` v1.10.2 的 `libblink_cmp_fuzzy.dll`、`markdown-preview.nvim` v0.3.2 的 `markdown-preview-win.exe`、`nvim-md-preview` v0.12.0 的 `nvim-md-preview.exe`（运行期路径、归档路径、SHA-256、还原提示），归档副本在 `state\vendor\<插件>\<版本>\`，说明见 `state\vendor\README.md`；git 跟踪副本 `docs\vendor-manifest.json` 与台账 byte 级一致。
- 运行期文件缺失或被清空时：先 `:Lazy install`（或 `scripts\install-plugins.ps1`）把插件仓库装回并切到固定 tag，再把归档副本复制回运行期路径，最后跑 `scripts\upgrade-check.ps1` 确认哈希通过（`vendor binaries - 3/3 runtime + archive sha256 ok`）。`blink.cmp` 与 `nvim-md-preview` 另有 spec `init` 启动兜底自动回填；`markdown-preview.nvim` 的 `init` 同理。

### 手动恢复 neov-ime.nvim（锁外插件，作者：WorkBuddy，2027-01-01 补）

- 该插件 spec 带 `cond`（`vim.g.neovide ~= nil`），只在新版 Neovide 下加载；lazy 写锁文件的无界面会话不收录它，所以**不在 `lazy-lock.json`**，`:Lazy restore` 或新机部署不会安装它；版本靠 spec 内 `commit = "d4e030486d446419d836b1daa954cd1fbcb6a75e"` 固定。
- 本机已有整目录归档：`state\vendor\neov-ime.nvim\d4e0304\neov-ime.nvim`（含 `.git`，2.2 MB）。
- 恢复：把归档目录复制回 `data\nvim-data\lazy\neov-ime.nvim`，重启 Neovide；随后 `scripts\upgrade-check.ps1` 的 `pin neov-ime.nvim (outside lock)` 应 PASS。
- 升级：改 `config\nvim\lua\plugins\ime.lua` 的 `commit` 为新值 → 在 Neovide 里执行 `:Lazy update neov-ime.nvim` → 同步更新 `state\vendor\neov-ime.nvim\` 归档 → 重跑 upgrade-check。

### 修改前备份与回滚规范（硬性要求）

**原则：在动任何文件之前，先留好可回滚的副本；改完能随时按备份还原，出了问题才知道是哪一处改动引起的。**

**哪些改动必须先备份**
- `config\nvim\` 下所有 `.lua` / `.vim` / 配置文件；
- `launchers\` 与 `scripts\`、`build\`、`data` 下的 `.ahk` / `.ps1` / `.vbs` / `.cmd` / 启动脚本；
- 桌面/任务栏快捷方式（`.lnk`）、聚焦桩 `.exe`、注册表「打开方式」命令、`lazy-lock.json`；
- 第三方 lazy 插件源码里的改动（同样先备份；重要配置尽量落在 `config`，不要改插件源码）。

**备份规则（沿用本项目既有惯例；2027-01-01 起落点调整）**
- **文本配置 / 脚本**：改动前副本命名 `<原名>.bak-MMDD`（例：`options.lua.bak-1220`）；同一天同一文件改多次，加序号或字母后缀（`.bak-1220b`）。**2027-01-01 起（作者：WorkBuddy）不再留在原目录**，统一放 `state\backup\<日期>-<时刻>\`，避免混进配置目录干扰搜索与升级排障；历史遗留的 50 个 `.bak*`（原散在 `config\nvim` 各处，含 `plugins\` 11 个）已集中到 `state\backup\20270101-0948\bak-from-config\`（保留相对目录结构）。`launchers\` 与 `scripts\` 下遗留的 10 个 `.bak*`（`neovide.cmd.bak-1223/1224b/1224c`、`neovidefocus.exe.bak-1227`、`nvim.cmd.bak-1224b`、`config-check.lua.bak-1225h`、`config-check.ps1.bak-1224b`、`focus-or-launch-neovide.ps1.bak-1223/1224b`、`marksman-check.ps1.bak-1224b`）也已于同日集中到 `state\backup\20270101-1120\bak-from-launchers-scripts\`（作者：豆包）。
- **快捷方式 / exe / 注册表项 / 启动器**：归档到 `D:\neovim\archive\<类别>-MMDD\`（例：`archive\lnk-backup\lnk-1219\`），并在备注或工作记录里写清原始路径。
- 备份必须是**改动前的原始内容**；覆盖旧文件前先确认已有备份，不拿改后版本当回滚副本。
- **不删用户原有文件**；删除、覆盖、移动属高风险动作，需先说明并经确认。

**改动后必做**
- 无头或启动校验一次，确认无报错（`nvim.exe --headless -c "lua print('ok')" -c "qa!"`）；
- 在 `工作记录.md` 记一条：改了哪个文件、备份放在哪、改动前后要点、回滚方法；
- 若一次改多处，按文件分别留备份，便于逐项回退、定位是哪一处引入的问题。

**回滚方法**：从 `state\backup\<日期>\` 取对应 `.bak` 副本覆盖回去（2027-01-01 前的历史副本也在 `state\backup\20270101-0948\bak-from-config\` 按原目录结构存放），或从 `archive\<类别>-MMDD\` 还原；配置/脚本改动回退一般无需重装插件。

## 截图与 DPI（踩过的坑，别再犯）

本机显示器 **3840x2160，缩放 150%**（2026-12-19 由 175% 调整为 150%，下面 175% 相关的数值是当时的历史记录）。由此带来两个必须记住的规则：

1. `.NET` 的 `[System.Windows.Forms.Screen]::Bounds` 返回的是**逻辑像素 2194x1234**，
   不是物理分辨率。拿它当截图坐标，只会截到屏幕左上角四分之一，
   剩下的部分看起来"全黑"——曾据此误判为"系统不让抓屏"。
2. 正确做法：`SetProcessDPIAware()` 后，物理尺寸取 `GetSystemMetrics(SM_CXSCREEN/SM_CYSCREEN)`，
   坐标一律按物理像素（例如任务栏是 y=2090..2160，托盘右侧在 x≈2900..3840）。
3. 窗口坐标用 `GetWindowRect` 得到的是物理像素（DPI 感知后），可以放心裁到屏幕内使用。

现成工具：`D:\neovim\scripts\shot.ps1`

```
.\scripts\shot.ps1 -Out a.png                        # 整屏（自动用物理尺寸）
.\scripts\shot.ps1 -Out a.png -Rect 2900,2090,940,70 # 物理像素矩形
.\scripts\shot.ps1 -Out a.png -Hwnd 12345            # 按窗口截，自动裁到屏幕内
```

脚本会打印 `物理屏幕 WxH；截取 x=.. y=.. w=.. h=..`，坐标异常时一眼能看出来。

## git 同步与新系统部署边界

本目录用 git 同步到 GitHub，换新系统克隆后可快速还原配置。

**进仓库（源码 / 配置 / 脚本 / 文档 / 字体）**
- `config\nvim\` 全部配置
- `README.md`（仓根）与 `docs\` 三份交接文档
- `launchers\` 外部入口（cmd / vbs / ahk / htk / ico / `nvim-xdg.c`；桩 exe 不进仓库，见下）
- `scripts\` 内部辅助脚本
- `build\` 聚焦桩 exe 的 C# 源码
- `fonts\` 字体源文件
- `local\vim-deus\` 配色运行文件（截图剔除）

**不进仓库（`.gitignore` 排除，新系统按下表还原）**
- `bin\` Neovim 内核、`neovide\` 图形前端、`share\` runtime、`lib\` 解析器 dll —— 二进制，新系统按版本重新下载解压到对应目录。
- `data\` 插件 / LSP 服务端 / 解析器 —— 首次启动 lazy 自动装插件；LSP 用 `:Mason` 或手动装到 `data\nvim-data\lsp_servers`。
- `state\` `cache\` `run\` 会话、缓存、日志、运行时临时。
- `archive\` 历史备份、测试产物、回滚副本（仅本机留档）。
- `AGENTS.md` 本地 agent 规则（含本机路径与禁区约定，2026-12-26 用户决定不入库，经 `.git/info/exclude` 排除）——**克隆不会带回此文件**，新系统需从旧机单独拷贝；`build\perf\run-auto.ps1` 同理（本机性能采集台，绑本机路径）。

**新系统还原步骤**
1. 克隆仓库到 `D:\neovim`（路径需与启动器脚本内硬编码一致；换盘符需同步改 `launchers\` / `scripts\` 里的路径）。
2. 下载 Neovim 0.13.0 内核解压到 `bin\`，Neovide 0.17.7 放到 `neovide\`，官方 runtime 放 `share\`；treesitter 解析器可由 nvim 重新编译到 `lib\`。
3. 从源码重编译三个桩 exe 到 `launchers\`（桩 exe 不进仓库）：
   ```
   C:\Windows\Microsoft.NET\Framework64\v4.0.30319\csc.exe /target:winexe /nologo /out:launchers\neovidefocus.exe build\neovidefocus.cs
   C:\Windows\Microsoft.NET\Framework64\v4.0.30319\csc.exe /target:winexe /nologo /out:launchers\nvimfocus.exe build\nvimfocus.cs
   gcc -O2 -s -o launchers\nvim-xdg.exe launchers\nvim-xdg.c
   ```
   第三行需要 MinGW 的 gcc（本机装在 chocolatey 的 `gcc`）；`nvim-xdg.exe` 是任务栏固定项注入 XDG 变量用的极小封装，缺了它新版固定项就起不来正确配置。
4. 安装 `fonts\` 里的字体。
5. 首次启动：lazy 自动装插件，`:Mason` 补 LSP 服务端。
6. 注册表文件关联、桌面/任务栏快捷方式、启动项（输入法 ahk、指示器自检）不随仓库走，需在新系统重新建立；原始注册表导出在 `archive\rollback-1220\reg-orig\`，快捷方式原始副本在 `archive\rollback-1220\lnk-orig\`。
7. `launchers\myHotKeyP.htk` 是 HotkeyP 热键配置的备份（HotkeyP 程序本身不在仓库）。新系统装好 HotkeyP 后，把该 htk 放回 HotkeyP 配置位置；文件内都是本机绝对路径（`C:\Program Files\…`、`D:\neovim\…`、`N:\tools\…`），需按新系统实际安装位置逐条核对，Neovide 热键目标应指 `launchers\neovidefocus.exe` 单实例桩。
