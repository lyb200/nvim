-- 0.9 起内置 Lua 模块缓存，功能等同已归档的 impatient.nvim，无需额外插件
-- 用 if 判断而不是直接 pcall：旧版 Neovim 里 vim.loader 是 nil，
-- `pcall(vim.loader.enable)` 会在求值参数时就抛出 "attempt to index field 'loader'"
if vim.loader then
  pcall(vim.loader.enable)
end

-- 深色底：Neovide/终端默认是 light，会让 deus 等深色主题变白底
vim.o.background = "dark"

local opt = vim.opt
local has = function(x)
  return vim.fn.has(x) == 1
end

local options = {
  -------------------------------------------------------------------
  -- 通用
  -------------------------------------------------------------------
  mouse = "a",
  clipboard = "unnamedplus",         -- 走系统剪贴板；Windows 下由 PATH 里的 win32yank provider 提供
  completeopt = { "menu", "menuone", "noselect" },
  scrolloff = 5,
  sidescrolloff = 5,
  conceallevel = 0,
  fileencoding = "utf-8",
  backspace = "indent,eol,start",
  textwidth = 0,
  startofline = true,
  autochdir = true,
  history = 1000,
  foldlevel = 99,
  foldenable = true,
  virtualedit = "block",
  belloff = "all",

  -------------------------------------------------------------------
  -- 界面
  -------------------------------------------------------------------
  number = true,
  relativenumber = true,
  showmode = true,
  showcmd = true,
  ruler = true,
  -- 初始不画标签栏：bufferline.nvim 是 VeryLazy 加载，且本配置设了
  -- always_show_bufferline = false（auto_toggle_bufferline 默认 true），
  -- 它接管后会在 buffer 数 > 1 时自己把 showtabline 设回 2。
  -- 若这里初始给 2，启动到 VeryLazy 之间会先闪出一条空白标签栏。
  showtabline = 0,
  cmdheight = 1,
  -- 启动期状态栏占位：lualine 是 event = "VeryLazy" 加载，在它接管之前，0.13 会
  -- 用内置默认 statusline 渲染 alpha 首页缓冲（buftype=nofile + modifiable=false），
  -- 窗口左下角就闪出 "[Scratch] [-]"（见工作记录 19:36 条）。先占一个空格把这行
  -- 变空；lualine 加载后会用 "%#lualine_transparent#" 覆盖全局 statusline。
  laststatus = 2,
  statusline = " ",
  shiftround = true,
  signcolumn = "yes",
  list = true,
  listchars = { tab = "| ", trail = "▫" },
  colorcolumn = "120",
  splitbelow = true,
  splitright = true,
  -- 全局忽略大小写（smartcase：全小写忽略大小写、含大写则大小写敏感）。
  -- 原 ≥1MB 大文件自动关 IC 的分级已停用（2026-12-25），见 autocmds.lua SearchCase 块注释。
  -- IC 开启会让全缓冲正则扫描慢 5–6 倍（见工作记录 18:50 条）。
  ignorecase = true,
  smartcase = true,
  hlsearch = true,
  incsearch = true,
  cursorline = true,
  numberwidth = 4,
  wildmode = { "list:longest", "full" },
  wildmenu = true,
  inccommand = "split",
  breakindent = true,
  wrap = true,
  pumheight = 10,
  termguicolors = true,
  -- 字体：nvim-qt 与 Neovide 的 guifont 语法不同，按前端分开写。
  --   nvim-qt：家族名可带空格，字号 :h18
  --   Neovide：所用族名均不含空格；逗号分隔的回退列表必须写在字号冒号之前
  --   （AgaveNFMono,SimSun:h18），否则第二个家族会被解析成字号参数。
  -- 等宽主字体：原始 `agave Nerd Font` 装在用户级（HKCU），这台机器上 Neovide
  -- 没能加载它；`AgaveNFMono` 是同源的系统级（HKLM）构建，注册在
  -- C:\Windows\Fonts，Neovide 改用它。
  -- 中文兜底：AgaveNFMono 不含 CJK，中文由回退面 SimSun 兜底。实测 SimSun（宋体）
  -- 常规面与 nvim-qt 回退到的字面笔画粗细/亮度一致；雅黑在 Neovide(DirectWrite)
  -- 下会偏粗偏亮，所以不用雅黑。qt 侧中文仍走系统回退。
  -- qt 也用 Mono 版 AgaveNFMono：比例版 `agave Nerd Font` 的诊断图标字形边界
  -- 越界（xMax 1755 > 字宽 1024），图标被放大并压住数字；Mono 版字形在字宽内。
  -- 键帽 emoji（1️⃣ = '1'+VS16+U+20E3）的兜底：内核对这个组合序列只算 1 格，
  --   而 Segoe UI Emoji 的彩色键帽字形宽于 1 格，DirectWrite 直接画到下一格上，
  --   压住后面的字（内核格宽改不动：ambiwidth / setcellwidths 实测都无效）。
  --   所以改字形：KeycapBlank2 是自制极简字体，只含 0-9 # * 的数字轮廓
  --   （从 AgaveNFMono 复制、等比缩放，字形与主字体一致）+ 两个零宽空字形（VS16、U+20E3）。
  --   放进回退链后该组合被整簇用它渲染 → 数字照常显示、键帽框不画，不溢出也不压字
  --   （代价：没有彩色键帽，表现与旧版一致——2026-12-26 用户两次改主意后最终选这个）。
  --   字体文件：D:\neovim\fonts\KeycapBlank2.ttf（生成脚本 build\perf\make-keycap-blank-font.py），
  --   已装到用户级 %LOCALAPPDATA%\Microsoft\Windows\Fonts 并注册 HKCU 字体项（换机需重装）。
  guifont = vim.g.neovide and "AgaveNFMono,SimSun,KeycapBlank2:h18" or "AgaveNFMono:h18",
  -- 行距与旧版一致（nvim-qt 的 linespace 单位是像素）
  linespace = 4,
  winborder = "rounded",            -- 0.11+ 浮窗圆角

  -------------------------------------------------------------------
  -- 缩进
  -------------------------------------------------------------------
  expandtab = true,
  shiftwidth = 2,
  tabstop = 2,
  smartindent = true,
  autoindent = true,

  -------------------------------------------------------------------
  -- 性能
  -------------------------------------------------------------------
  timeoutlen = 500,
  undolevels = 5000,
  updatetime = 300,
  synmaxcol = 240,
  ttimeoutlen = 50,
  -- lazyredraw 开启：仅在宏/寄存器/尚未键入的命令执行期推迟重绘，进入交互等待
  -- 输入即恢复。早先「按 \s 命令行空白、再按一键才出」的真凶是映射 <silent>，
  -- 不是本选项；\s 等预填充映射已用 silent=false（keymaps.lua:17），which-key 预填
  -- 条目同样自动 silent=false（whichkey_spec.lua:425），故开 lazyredraw 不影响命令行
  -- 即时刷新。注意：它压不到 substitute 逐键的交互式重绘，对大文件前端光栅化卡顿提速有限。
  lazyredraw = true,
  grepprg = "rg --vimgrep --follow",

  -------------------------------------------------------------------
  -- 文件
  -------------------------------------------------------------------
  backup = false,
  writebackup = false,
  undofile = true,
  swapfile = false,
}

for k, v in pairs(options) do
  opt[k] = v
end

-- 基准快照：首页（alpha）会临时关掉行号、符号列、120 列线等窗口选项，
-- 而且实测有插件连全局值一起改了（1500ms 时 go:number 变 false）。
-- 在插件加载之前把正确值记一份，离开首页时用它还原，而不是现读 vim.o。
vim.g.base_win_opts = {
  number = vim.go.number,
  relativenumber = vim.go.relativenumber,
  signcolumn = vim.go.signcolumn,
  colorcolumn = vim.go.colorcolumn,
  scrolloff = vim.go.scrolloff,
  sidescrolloff = vim.go.sidescrolloff,
  wrap = vim.go.wrap,
}

-- 禁用 netrw，交给 nvim-tree
vim.g.loaded_netrw = 1
vim.g.loaded_netrwPlugin = 1

-- 注意：不能写成 opt.fillchars.eob = " "，vim.opt 对子选项的空格值会被丢弃，
-- 整串赋值才会保留（实测前者读回 len=0，eob 仍回退成默认占位符）。
-- 2026-12-30：lastline 由默认 '@' 改为空格，真正去掉窗口末行截断的 "@@@"
-- （不是靠 NonText 融背景遮盖）；折行末双宽字溢出的 '>' 属 drawline.c 硬编码，不受此项影响。
vim.o.fillchars = "eob: ,lastline: "
-- 带圈数字 ①-⑳（U+2460-2473）在内核里属 Ambiguous 宽度，默认只占 1 列；
-- 回退宋体的全角字形被左右裁，外圈显示不全。这里显式按全角 2 列覆盖。
vim.fn.setcellwidths({
  { 0x2460, 0x2473, 2 },
})
opt.shortmess:append("c")            -- 补全菜单不输出多余消息
opt.iskeyword:append("-")
opt.whichwrap:append("<,>,[,]")
opt.formatoptions:remove({ "c", "r", "o" })
opt.diffopt:append("vertical")
opt.matchpairs:append("<:>,«:»")
-- 中文标点配对：让 % 能在中文引号、书名号、括号之间来回跳，
-- 同时 matchparen（内置 matchparen 走 matchpairs）会高亮成对的中文符号。
-- matchpairs 的每一对必须是单字符，这些全角符号都满足。
opt.matchpairs:append("“:”,‘:’,「:」,『:』,《:》,【:】,（:）")
opt.errorformat:append("%f:%l:%c%p%m")

vim.filetype.add({
  extension = { conf = "dosini" },
})

-- 终端光标形状与颜色深度。
-- 这一段是 vimscript，无法改写成 Lua：t_xx 属于 termcap 选项，Neovim 没有
-- 对应的 Lua 接口（实测 vim.o.t_CO 抛 "Invalid option name"，
-- nvim_set_option_value 设 t_SI 同样失败，只有 :let / :set 能写）。
-- 另外 GUI（Neovide / nvim-qt）根本不解析这些终端转义序列，
-- 所以用 vim.g.neovide 判断，只在终端里执行。
if not vim.g.neovide then
  vim.cmd([[
    let &t_CO = 256
    let &t_ut = ''
    let &t_SI = "\<Esc>]50;CursorShape=1\x7"
    let &t_SR = "\<Esc>]50;CursorShape=2\x7"
    let &t_EI = "\<Esc>]50;CursorShape=0\x7"
  ]])
end

-- filetype/indent 保留，但 regex 语法整体关闭：高亮全部交给 treesitter。
-- 实测 markdown buffer 加载 syntax/markdown.vim + 内嵌 html.vim 要 520ms 以上，
-- 且与 treesitter 的高亮范围重叠。没有 parser 的语言后续 :TSInstall 补上即可。
-- 这两条是 Neovim 的内建命令，没有 Lua 等价写法（filetype/indent/syntax 的
-- 总开关只能由 :filetype、:syntax 触发），因此保留 vim.cmd 调用。
vim.cmd("filetype plugin indent on")
vim.cmd("syntax off")

opt.keywordprg = ":help"

if has("linebreak") then
  opt.linebreak = true
end

-- provider：只保留真正会用到的 Python / Node
vim.g.loaded_perl_provider = 0
vim.g.loaded_ruby_provider = 0
vim.g.python3_host_prog = "C:/Users/Sameul/tools/python312/python.exe"
vim.env.PATH = "C:/Users/Sameul/tools/nodejs-lts;" .. (vim.env.PATH or "")

vim.g.vimsyn_embed = "lpj"

-- ---------------------------------------------------------------------
-- Neovide 专属设置：只有 Neovide 才会设 vim.g.neovide，终端和 nvim-qt 下整段跳过
-- ---------------------------------------------------------------------
if vim.g.neovide then
  vim.g.neovide_scale_factor = 1.0
  vim.g.neovide_padding_top = 0
  vim.g.neovide_padding_bottom = 0
  vim.g.neovide_padding_right = 0
  vim.g.neovide_padding_left = 0
  -- 这台机器是 4K 120Hz，按 120 帧刷新，光标和滚动动画保持短促不拖沓
  vim.g.neovide_refresh_rate = 120
  vim.g.neovide_refresh_rate_idle = 5
  -- 光标 / 滚动动画全部关闭：
  -- 旧版 nvim-qt 没有这类动画，光标是"瞬移"的；Neovide 默认平滑插值，
  -- 大文件里每次移动都要动画 80-200ms，手感上就表现为"比旧版慢"。
  -- 关掉后行为与旧版一致：按下即到位。
  vim.g.neovide_cursor_animation_length = 0
  vim.g.neovide_cursor_trail_size = 0
  vim.g.neovide_cursor_animate_in_insert_mode = false
  vim.g.neovide_cursor_animate_command_line = false
  vim.g.neovide_scroll_animation_length = 0
  vim.g.neovide_scroll_animation_far_lines = 0
  vim.g.neovide_cursor_vfx_mode = ""
  vim.g.neovide_hide_mouse_when_typing = true
  vim.g.neovide_underline_automatic_scaling = true
  vim.g.neovide_opacity = 1.0
  vim.g.neovide_floating_blur_amount_x = 0.0
  vim.g.neovide_floating_blur_amount_y = 0.0
  vim.g.neovide_show_border = true

  -- 文字渲染：gamma 保持默认 1.0（实测 1.2 与 1.0 像素级几乎无差别，
  -- Neovide 只把它作用在字形边缘的抗锯齿过渡上，改不动主体笔画）
  vim.g.neovide_text_gamma = 1.0
  vim.g.neovide_text_contrast = 0.0

  -- Ctrl+滚轮 / Ctrl+= 缩放
  local function nv_scale(delta)
    return function()
      vim.g.neovide_scale_factor = math.max(0.5, math.min(3.0, vim.g.neovide_scale_factor + delta))
    end
  end
  vim.keymap.set("n", "<C-=>", nv_scale(0.1), { desc = "放大界面" })
  vim.keymap.set("n", "<C-->", nv_scale(-0.1), { desc = "缩小界面" })
  vim.keymap.set("n", "<C-0>", function() vim.g.neovide_scale_factor = 1.0 end, { desc = "界面缩放复位" })

  -- 无边框模式（--frame none）配套：窗口没有标题栏，拖动/最小化由
  -- D:\neovim\scripts\neovide-frame.ahk 负责（Alt+左键拖动、Alt+F 最大化、Alt+M 最小化）。
  -- 这里补全屏切换与退出。F11 已用于"查找引用"，故全屏改用 Alt+Enter。
  vim.keymap.set({ "n", "v" }, "<M-CR>", function()
    vim.g.neovide_fullscreen = not vim.g.neovide_fullscreen
  end, { desc = "全屏切换（含任务栏）" })
  vim.keymap.set({ "n", "v" }, "<M-q>", "<cmd>qa<cr>", { desc = "退出 Neovide" })
end


