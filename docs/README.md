# D:\neovim —— Neovim 0.13 独立配置

与 C 盘旧配置（`C:\Users\Sameul\AppData\Local\nvim`，Neovim 0.9-dev）**完全隔离**，
两套可以同时存在、互不影响。旧的没动过，随时可以回退。

> **接手/新会话先读 `D:\neovim\docs\STATUS.md`**：当前状态、启动链路、输入法与输入指示器的分工、踩过的坑与未决事项都在那里。

## 怎么启动

| 方式 | 命令 | 说明 |
|---|---|---|
| Neovide（推荐，桌面/任务栏/热键都指向它） | `D:\neovim\launchers\neovidefocus.exe` | 单实例 GUI 桩：已有窗口就置前，没有才冷启动；冷启动经 ps1 设 XDG 变量并传 `--neovim-bin D:\neovim\bin\nvim.exe` |
| 终端 | `D:\neovim\launchers\nvim.cmd` （或 `D:\neovim\launchers\nvim.cmd 文件路径`） | Windows Terminal 里跑 |
| nvim-qt（旧式 GUI，备选） | `D:\neovim\launchers\nvimfocus.exe` | 单实例 GUI 桩：只聚焦**本版**窗口（按进程 exe 路径 / `--nvim` 目标认，旧版窗口不会被抢），冷启动用自己的 `D:\neovim\nvim-qt\nvim-qt.exe`；`nvim-qt.vbs` 仍是兜底 |
| Neovide 底层包装脚本 | `D:\neovim\launchers\neovide.cmd` | 封装 4 个 XDG 变量 + PATH 前置 + `--neovim-bin`；注册表「打开方式」与手动终端调用走它，桌面/任务栏快捷方式不再直连它（避免 .cmd 控制台闪一下） |
| 直接用 nvim.exe | 必须先设 4 个 XDG 变量，见下面「路径」 | |

三个 `.cmd` 都把 4 个 XDG 变量封装好了，双击 / 从命令行调用即可。

### 旧版 0.9.0-dev（独立隔离）

旧版内核 `C:\nvim\bin\nvim.exe`、旧配置 `C:\Users\Sameul\AppData\Local\nvim`，与新版完全隔离。桌面快捷方式 **`Neovim 0.9 旧版.lnk`** → `C:\nvim\start-nvim-old.vbs`：脚本在会话内删掉指向 `D:\neovim` 的五个 XDG 变量，让 0.9 走默认旧配置路径，再启动 `C:\nvim\bin\nvim-qt.exe --nvim C:\nvim\bin\nvim.exe`。启动器、图标、快捷方式都在 `C:\nvim\` 与桌面，不进本仓库。终端版手动开：先 `Remove-Item Env:XDG_CONFIG_HOME,Env:XDG_DATA_HOME,Env:XDG_STATE_HOME,Env:XDG_CACHE_HOME,Env:XDG_RUNTIME_DIR`，再 `& C:\nvim\bin\nvim.exe`。

桌面 / 任务栏快捷方式：

- `Neovim 0.12.lnk`（桌面）与任务栏 `neovide.lnk` → `D:\neovim\launchers\neovidefocus.exe`（主入口，无控制台）
- `Neovim 0.12 终端.lnk` → `D:\neovim\launchers\nvim.cmd`（终端版）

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
├── config\nvim\            ★ 配置文件全在这里（进 git）
│   ├── init.lua
│   ├── lua\config\         options / keymaps / autocmds / lazy / whichkey_spec
│   │                       livepreview / runner / functions
│   ├── lua\plugins\        ui / editor / files / lsp / treesitter / markdown / tools
│   ├── mkdp-theme.css      markdown-preview 浏览器预览主题覆盖（引用竖线/分割线灰色；表格横向占满规则）
│   └── scripts\live-server.js
├── docs\                   ★ 交接文档（进 git）
│   ├── README.md           本文件
│   ├── STATUS.md           项目状态交接（新会话先读）
│   └── 工作记录.md         跨领域操作日志（倒序置顶）
├── launchers\              外部可直接点到的入口（进 git）
│   ├── neovidefocus.exe    Neovide 单实例聚焦/启动入口（桌面/任务栏/热键调它）
│   ├── nvimfocus.exe       nvim-qt 单实例聚焦/启动入口（热键调它）
│   ├── neovide.cmd         Neovide 底层包装脚本（XDG 变量 + PATH + --neovim-bin）
│   ├── nvim.cmd            终端启动器
│   ├── nvim-qt.cmd         nvim-qt 批处理启动器
│   ├── nvim-qt.vbs         nvim-qt 旧式 GUI 兜底启动器（wscript 无窗口，备选）
│   ├── win-n.vbs           Win+N 薄包装，转交 nvimfocus.exe（与 exe 同目录）
│   ├── 输入法.ahk          豆包输入法 + 编辑器配套脚本（AHK v2，启动项加载）
│   ├── myHotKeyP.htk       HotkeyP 热键配置备份（本机绝对路径，新系统部署时按实际安装位置调整）
│   └── neovim.ico          文件关联图标
├── scripts\                内部辅助脚本（进 git）
│   ├── focus-or-launch-neovide.ps1  Neovide 聚焦/冷启动回退
│   ├── focus-or-launch.ps1           qt 聚焦/冷启动回退
│   ├── gui-window-fix.ps1           窗口跑到屏幕外时的后台补救（正常自己退出）
│   ├── ime-check.vbs                 开编辑器前拉起输入法脚本（不在就静默启动）
│   ├── ime-indicator-fix.ps1/.vbs    输入指示器缺失时的登录自检（配合启动项）
│   ├── launch-helper.vbs / launch-focus.vbs  nvim-qt.cmd 的无窗口后台助手
│   ├── install-plugins.ps1   插件并行安装脚本（含镜像轮换）
│   ├── shot.ps1              DPI 感知截图工具（见「截图与 DPI」）
│   ├── neovide-frame.ahk      无边框窗口助手 v2（已停用，保留备用）
│   └── .gitconfig-mirror    git 镜像 insteadOf 参考样本
├── build\                  两个聚焦 exe 的 C# 源码 + lnk 备份（进 git）
├── fonts\AgaveNFMono-Regular.ttf  规范化 agave 字体源文件（进 git）
├── local\vim-deus\         复用的 deus 配色插件（本地目录，不在 lazy；运行文件进 git，截图剔除）
│
├── bin\nvim.exe            Neovim 0.13.0 内核 + 工具 dll（活动目录，git 忽略）
├── neovide\neovide.exe     Neovide 0.17.7 图形前端 26 MB（二进制，git 忽略）
├── nvim-qt\nvim-qt.exe     nvim-qt 0.2.20 + 它自己的 Qt6 运行库/插件（本版独立副本，git 忽略；
│                          从 C:\nvim\bin 复制 exe + Qt6*.dll + libgcc/libstdc++/libwinpthread + 各插件目录，
│                          45.7 MB、64 个文件。旧版仍用 C:\nvim\bin\nvim-qt.exe，两边从此互不影响）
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

## 启动耗时（2026-12-23 复测，含 GUI 前端；0.12.6 数字仅历史留档）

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

## 实测性能（2026-12-13，本机）

> 注意：这一节的新配置数字是用 `--cmd "qa!"` 测的，那个 `qa!` 在读配置**之前**就执行了，
> 所以 48–56 ms 实际只是 nvim 内核启动，不含配置与插件。真实完整加载见上面 2026-12-18 那一节。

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
| 浏览器 Markdown 预览 | `<leader>mp` 浏览器预览；就地渲染（render-markdown.nvim）2026-12-24 已停用，颜色宏 `\color{COLOR}{TEXT}` 仍由独立模块上色 |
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
| 就地渲染 markdown | render-markdown 已停用（2026-12-24）；仅颜色宏 `\color{COLOR}{TEXT}` 由独立 extmark 模块上色 |
| 浏览器预览 | `<leader>mp` |
| 按 `,` 看 markdown 片段 | 插入模式按 `,` 停一下，会弹提示（标题、表格、颜色、居中图片等） |

`,1`..`,6`（标题）、`,t2`..`,t6`（表格）、`,C`+颜色字母，这些只在
markdown / text / gitcommit / pandoc 里生效，而且是 buffer 局部，不影响别的文件打字。

## 出问题怎么查

```powershell
# 1. 配置有没有报错
D:\neovim\bin\nvim.exe --headless -c "lua print('ok')" -c "qa!"
# 2. 启动耗时明细
D:\neovim\bin\nvim.exe --headless --startuptime %TEMP%\st.txt -c "qa!"
# 3. 健康检查
#    在 nvim 里执行 :checkhealth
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

**内核路径收口（解耦）**：所有启动器（`nvim.cmd`、`nvim-qt.cmd`、`nvim-qt.vbs`、`neovide.cmd`、两个 focus ps1）与 `config/runner.lua` 一律先读环境变量 `NEOVIM_BIN`，缺省才回落 `D:\neovim\bin\nvim.exe`；脚本内其余路径由 `D:\neovim` 根目录推导。换内核二进制时活动目录位置不变，启动器无需改路径。

**ABI 绑定与升级后复核（重要）**

- `lib\nvim\parser\*.dll`（treesitter 解析器）、blink.cmp 的 Rust 预编译库等二进制随内核 ABI 编译，**大版本换内核后必须重编译/重装**，不能跨版本直接复用。
- `dist\0.12.6` 归档含其自带 `lib\` parser dll，回滚到 0.12.6 可直接复用；切换脚本在目标归档**缺** lib 时才告警、不镜像删除活动 lib（防未来归档漏 lib）。
- 活动 0.13 内核的 `lib\` 已对齐 0.13 官方包（含 `diff.dll`）；历史上 0.12.6 自带 parser 在 0.13 切换时曾漏更新，现已纠正。
- 大版本升级后，需对照新 runtime 复核整体替换的查询文件 `config\nvim\queries\markdown_inline\highlights.scm`（它不会自动跟新）；详情见 `STATUS.md` 第 19 条。
- 升级内核前先备份当前活动 `bin\share\lib`，或直接跑切换脚本让它自动归档；升级后先跑 `scripts\config-check.ps1` 回归，再在真实使用中观察补全、TS 高亮、中文输入上屏与 `:messages` 红字告警。

## 回退

### 整目录回退

```
ren D:\neovim D:\neovim_old
```

C 盘旧配置完全没动，删掉 `D:\neovim` 也不影响它继续用。

### 修改前备份与回滚规范（硬性要求）

**原则：在动任何文件之前，先留好可回滚的副本；改完能随时按备份还原，出了问题才知道是哪一处改动引起的。**

**哪些改动必须先备份**
- `config\nvim\` 下所有 `.lua` / `.vim` / 配置文件；
- `launchers\` 与 `scripts\`、`build\`、`data` 下的 `.ahk` / `.ps1` / `.vbs` / `.cmd` / 启动脚本；
- 桌面/任务栏快捷方式（`.lnk`）、聚焦桩 `.exe`、注册表「打开方式」命令、`lazy-lock.json`；
- 第三方 lazy 插件源码里的改动（同样先备份；重要配置尽量落在 `config`，不要改插件源码）。

**备份规则（沿用本项目既有惯例）**
- **文本配置 / 脚本**：同目录留改动前副本，命名 `<原名>.bak-MMDD`（例：`options.lua.bak-1220`）；同一天同一文件改多次，加序号或字母后缀（`.bak-1220b`）。
- **快捷方式 / exe / 注册表项 / 启动器**：归档到 `D:\neovim\archive\<类别>-MMDD\`（例：`archive\lnk-backup\lnk-1219\`），并在备注或工作记录里写清原始路径。
- 备份必须是**改动前的原始内容**；覆盖旧文件前先确认已有备份，不拿改后版本当回滚副本。
- **不删用户原有文件**；删除、覆盖、移动属高风险动作，需先说明并经确认。

**改动后必做**
- 无头或启动校验一次，确认无报错（`nvim.exe --headless -c "lua print('ok')" -c "qa!"`）；
- 在 `工作记录.md` 记一条：改了哪个文件、备份放在哪、改动前后要点、回滚方法；
- 若一次改多处，按文件分别留备份，便于逐项回退、定位是哪一处引入的问题。

**回滚方法**：用对应 `.bak` 副本覆盖回去，或从 `archive\<类别>-MMDD\` 还原；配置/脚本改动回退一般无需重装插件。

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
- `docs\` 三份交接文档
- `launchers\` 外部入口（cmd / vbs / ahk / htk / ico；桩 exe 不进仓库，见下）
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
3. 从 `build\` 源码重编译两个聚焦桩 exe 到 `launchers\`（桩 exe 不进仓库；用 .NET Framework 的 csc）：
   ```
   C:\Windows\Microsoft.NET\Framework64\v4.0.30319\csc.exe /target:winexe /nologo /out:launchers\neovidefocus.exe build\neovidefocus.cs
   C:\Windows\Microsoft.NET\Framework64\v4.0.30319\csc.exe /target:winexe /nologo /out:launchers\nvimfocus.exe build\nvimfocus.cs
   ```
4. 安装 `fonts\` 里的字体。
5. 首次启动：lazy 自动装插件，`:Mason` 补 LSP 服务端。
6. 注册表文件关联、桌面/任务栏快捷方式、启动项（输入法 ahk、指示器自检）不随仓库走，需在新系统重新建立；原始注册表导出在 `archive\rollback-1220\reg-orig\`，快捷方式原始副本在 `archive\rollback-1220\lnk-orig\`。
7. `launchers\myHotKeyP.htk` 是 HotkeyP 热键配置的备份（HotkeyP 程序本身不在仓库）。新系统装好 HotkeyP 后，把该 htk 放回 HotkeyP 配置位置；文件内都是本机绝对路径（`C:\Program Files\…`、`D:\neovim\…`、`N:\tools\…`），需按新系统实际安装位置逐条核对，Neovide 热键目标应指 `launchers\neovidefocus.exe` 单实例桩。
