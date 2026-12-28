-- 键位总表：从旧配置 whichkey.lua / whichkey_other.lua / whichkey_comma.lua
-- （约 700 行 which-key v2 写法）迁移而来，并做了三件事：
--   1. v2 的 register 会顺带创建 keymap，v3 不会 —— 这里用 vim.keymap.set 显式建映射
--   2. 旧命令里指向已废弃插件的一律换成新环境的等价命令（Packer→lazy、hop→flash、
--      symbols-outline→outline、renamer→LSP rename、vim-session→persisted）
--   3. 已不存在且无对应功能的（harpoon、open-url、sniprun 之外的 RunSelection）直接去掉
--
-- 提示文案沿用旧版的英文短标签（Alpha / Explorer / Find files / Next Hunk …），
-- 与旧配置逐条对齐；只有旧版本身就是中文的两条（重排有序编号、切换勾选框）保持中文。
--
-- 拆分原因：映射要在 init 阶段就生效，提示表只在 which-key 加载后注册。
-- 所以 M.maps() 由 init.lua 调用，M.keys() 由 which-key 的 config 调用。

local M = {}

-- Telescope 的 picker 一律用 lua 调用，不用 <cmd>Telescope xxx<cr>。
-- 原因：telescope 靠 plugin/telescope.lua 建 :Telescope 命令，而 lazy 的 cmd 懒加载
-- 会在插件加载后把这个命令一起清掉 —— 实测第一次能用、第二次就 E492。
-- 走 require('telescope.builtin') 不依赖那条命令，随时可用。
local function T(name)
  return ('<cmd>lua require("telescope.builtin").%s()<cr>'):format(name)
end

-- ---------------------------------------------------------------- 普通模式动作
-- 每项 { lhs, rhs, desc }
local act_n = {
  -- <leader> 单个键
  { "<leader>a", "<cmd>Alpha<cr>", "Alpha" },
  { "<leader>e", "<cmd>NvimTreeToggle<cr>", "Explorer" },
  { "<leader>h", "<cmd>nohlsearch<cr>", "No hlsearch" },
  { "<leader>i", "<cmd>lua require('config.functions').toggle_ignorecase()<cr>", "切换忽略大小写（smartcase）" },
  { "<leader>o", "<cmd>TrimSpace<cr>", "Trim space" },
  -- 启动耗时拆解屏（dstein64/vim-startuptime，tools.lua 里 cmd 懒加载）。
  -- 用反斜杠前缀：<leader>m 已是 markdown 分组，不能再占。
  { "\\m", "<cmd>StartupTime<cr>", "启动耗时" },
  { "<leader>/", '<cmd>lua require("Comment.api").toggle_current_linewise()<cr>', "Comment" },
  -- 关闭 buffer 走 sc（config/keymaps.lua 里已有），<leader>c 让给 \c 速查表，
  -- 两者原来是同一个键：\c 既被映射成 Bdelete，又被注册成「Ctrl keys」分组，
  -- 结果按下就关 buffer，那张表从来没显示过。
  { "<leader>P", "<cmd>lua require('telescope').extensions.projects.projects()<cr>", "Projects" },
  { "<leader>z", "<cmd>ZenMode<cr>", "Zen" },
  { "<leader>gy", '<cmd>lua require("gitlinker").get_buf_url()<cr>', "Gitlinker" },
  { "<leader>k", "K", "keywordprg" },
  -- <leader>H 原来是提示「按 H 本身就是 H」，现在让给 harpoon 标记当前文件
  -- （映射定义在 plugins/harpoon.lua 的 keys 里，which-key 会自动读到 desc）。
  { "<leader>L", "L", "original L" },

  -- f：Telescope 查找
  { "<leader>ff", "<cmd>lua require('telescope.builtin').find_files(require('telescope.themes').get_dropdown{previewer = false})<cr>", "Find files" },
  { "<leader>fb", "<cmd>lua require('telescope.builtin').buffers(require('telescope.themes').get_dropdown{previewer = false})<cr>", "Buffers" },
  { "<leader>ft", '<cmd>lua require("telescope.builtin").live_grep(require("telescope.themes").get_ivy({}))<cr>', "Find Text" },
  { "<leader>fh", T("help_tags"), "Help" },
  { "<leader>fi", "<cmd>lua require('telescope').extensions.media_files.media_files()<cr>", "Media" },
  { "<leader>fl", T("resume"), "Last Search" },
  { "<leader>fM", T("man_pages"), "Man Pages" },
  { "<leader>fr", T("oldfiles"), "Recent File" },
  { "<leader>fR", T("registers"), "Registers" },
  { "<leader>fk", T("keymaps"), "Keymaps list" },
  { "<leader>fc", T("commands"), "Commands list" },
  { "<leader>fs", T("treesitter"), "Symbols in buffer" },
  { "<leader>fC", T("colorscheme"), "Colorscheme" },

  -- g：Git
  { "<leader>gg", '<cmd>lua require("config.functions").lazygit()<cr>', "Lazygit" },
  { "<leader>gj", "<cmd>lua require('gitsigns').next_hunk()<cr>", "Next Hunk" },
  { "<leader>gk", "<cmd>lua require('gitsigns').prev_hunk()<cr>", "Prev Hunk" },
  { "<leader>gl", "<cmd>GitBlameToggle<cr>", "Blame" },
  { "<leader>gp", "<cmd>lua require('gitsigns').preview_hunk()<cr>", "Preview Hunk" },
  { "<leader>gr", "<cmd>lua require('gitsigns').reset_hunk()<cr>", "Reset Hunk" },
  { "<leader>gR", "<cmd>lua require('gitsigns').reset_buffer()<cr>", "Reset Buffer" },
  { "<leader>gs", "<cmd>lua require('gitsigns').stage_hunk()<cr>", "Stage Hunk" },
  { "<leader>gu", "<cmd>lua require('gitsigns').undo_stage_hunk()<cr>", "Undo Stage Hunk" },
  { "<leader>go", T("git_status"), "Open changed file" },
  { "<leader>gb", T("git_branches"), "Checkout branch" },
  { "<leader>gc", T("git_commits"), "Checkout commit" },
  { "<leader>gd", "<cmd>Gitsigns diffthis HEAD<cr>", "Diff" },

  -- l：LSP
  { "<leader>la", "<cmd>lua vim.lsp.buf.code_action()<cr>", "Code Action" },
  { "<leader>ld", "<cmd>Trouble diagnostics toggle<cr>", "Diagnostics" },
  { "<leader>lw", T("diagnostics"), "Workspace Diagnostics" },
  { "<leader>ln", "<cmd>lua vim.lsp.buf.rename()<cr>", "Rename" },
  { "<leader>lf", "<cmd>lua vim.lsp.buf.format({async = true})<cr>", "Format" },
  { "<leader>li", "<cmd>checkhealth vim.lsp<cr>", "Info" },
  { "<leader>lj", "<cmd>lua vim.diagnostic.jump({count = 1})<cr>", "Next Diagnostic" },
  { "<leader>lk", "<cmd>lua vim.diagnostic.jump({count = -1})<cr>", "Prev Diagnostic" },
  { "<leader>lo", "<cmd>Outline<cr>", "Outline" },
  { "<leader>lq", "<cmd>lua vim.diagnostic.setloclist()<cr>", "Quickfix" },
  { "<leader>lR", T("lsp_references"), "References" },
  { "<leader>ls", T("lsp_document_symbols"), "Document Symbols" },
  { "<leader>lS", T("lsp_dynamic_workspace_symbols"), "Workspace Symbols" },

  -- m：Markdown
  { "<leader>mp", "<cmd>MarkdownPreview<cr>", "MarkdownPreview" },
  { "<leader>mT", "<cmd>MarkdownPreviewToggle<cr>", "MarkdownPreviewToggle" },
  { "<leader>ms", "<cmd>MarkdownPreviewStop<cr>", "MarkdownPreviewStop" },
  { "<leader>mt", "<cmd>TableModeToggle<cr>", "tab mode toggle" },
  { "<leader>mr", "<cmd>RenumberList<cr>", "重排有序编号" },
  { "<leader>mx", "<cmd>ToggleCheckbox<cr>", "切换勾选框" },

  -- r：替换 / 运行
  { "<leader>rp", "<cmd>lua require('spectre').open()<cr>", "Replace" },
  { "<leader>rw", "<cmd>lua require('spectre').open_visual({select_word=true})<cr>", "Replace Word" },
  { "<leader>rf", "<cmd>lua require('spectre').open_file_search()<cr>", "Replace Buffer" },
  { "<leader>ru", "<cmd>CompileRun<cr>", "run code" },
  { "<leader>rS", "<cmd>RunSnip<cr>", "Run File" },
  { "<leader>rv", "<cmd>LivePreview<cr>", "Preview HTML/CSS" },

  -- t：终端（只有 ToggleTerm，Floaterm 那套已移除）
  { "<leader>tt", "<cmd>ToggleTerm<cr>", "Toggle" },
  { "<leader>tf", '<cmd>lua require("config.functions").lazygit()<cr>', "Lazygit" },

  -- T：Treesitter
  { "<leader>Th", "<cmd>Inspect<cr>", "Highlight" },
}

-- ---------------------------------------------------------------- 可视模式动作
local act_v = {
  { "<leader>/", '<esc><cmd>lua require("Comment.api").toggle_linewise_op(vim.fn.visualmode())<cr>', "Comment" },
  { "<leader>rs", "<esc><cmd>RunSnip<cr>", "Run range" },
  { "<leader>mr", "<cmd>RenumberSelection<cr>", "重排选区编号" },
  { "<leader>y", ":<c-u>GetSelection<cr>gv", "selected text in register" },
  { "<leader>Y", ":<c-u>GetSelection<cr>:set hlsearch<cr>", "selected text in register" },
}

-- ---------------------------------------------------------------- s 前缀：窗口 / 会话 / 标签页
local act_s = {
  { "sl", ":set splitright<cr>:vnew<cr>", "Vertical splitright" },
  { "sh", ":set nosplitright<cr>:vnew<cr>", "Vertical splitleft" },
  { "sj", ":set splitright<cr>:new<cr>", "SplitBelow" },
  { "sk", ":set nosplitright<cr>:new<cr>", "SplitTop" },
  { "sV", "<c-w>t<c-w>H<c-w>l", "To vertical" },
  { "sH", "<c-w>t<c-w>K<c-w>j", "To horizontal" },
  { "so", ":source %<cr>", "Source curfile" },
  { "sq", "<c-w>j:q<cr>", "Close window below" },
  { "srh", "<c-w>b<c-w>K", "Rotate up" },
  { "srv", "<c-w>b<c-w>H", "Rotate down" },
  { "sSs", "<cmd>SessionSaveLast<cr>", "Save session" },
  { "sSl", "<cmd>SessionLoadLast<cr>", "Load Last" },
  { "sTc", ":tabedit<cr>", "New tab" },
  { "sTp", ":-tabmove<cr>", "Move prev" },
  { "sTn", ":+tabmove<cr>", "Move next" },
  { "sTf", ":0tabmove<cr>", "Move first" },
  { "sTl", ":$tabmove<cr>", "Move last" },
  { "sd", "/\\v(<\\w+>)\\_s*<\\1><cr>", "Adjacent duplicate words" },
  { "sp", '"+p', "system copyboard" },
  -- 旧版这四条靠 open-url 插件，新版没装它，改成纯函数打开浏览器
  { "sb", "<cmd>lua require('config.functions').web_search('baidu')<cr>", "Baidu search" },
  { "sw", "<cmd>lua require('config.functions').web_search('bing')<cr>", "Bing search" },
  { "sW", "<cmd>lua require('config.functions').web_search('wiki')<cr>", "Wikipedia search" },
  { "sB", "gx", "Open url" },
  { "stc", "<Plug>Translate", "In cmdline" },
  { "stf", "<Plug>TranslateW", "In float window" },
  { "str", "<Plug>TranslateR", "Replace with" },
  { "stx", "<Plug>TranslateX", "In clipboard" },
}

-- ---------------------------------------------------------------- \ 前缀
local act_bs = {
  { "\\Sc", ":set spell!<cr>", "Spelling_check" },
  { "\\Sg", "ea<C-x><C-s>", "Spell_suggestion" },
  { "\\g", "<cmd>lua require('config.functions').figlet()<cr>", "Get_picture" },
  { "\\f", ":set filetype=", "Set filetype" },
  -- \s（替换）在 keymaps.lua 里定义，normal 与 visual 各一条，这里不重复
  { "\\w", ":set wrap<cr>", "wrap" },
  { "\\W", ":set nowrap<cr>", "nowrap" },
  -- \c 本身做成 <Nop>：它只是个速查表入口，按下不执行命令，也不会误触后面那个字母
  { "\\c", "<Nop>", "Ctrl keys" },
}

-- ---------------------------------------------------------------- m 前缀：书签
local act_m = {
  { "ma", "<cmd>BookmarkAnnotate<cr>", "Annotate" },
  { "mc", "<cmd>BookmarkClear<cr>", "Clear" },
  { "mm", "<cmd>BookmarkToggle<cr>", "Toggle" },
  { "mj", "<cmd>BookmarkNext<cr>", "Next" },
  { "mk", "<cmd>BookmarkPrev<cr>", "Prev" },
  { "ms", '<cmd>lua require("telescope").extensions.vim_bookmarks.all({ hide_filename = false, prompt_title = "bookmarks", shorten_path = false })<cr>', "Show" },
  { "mx", "<cmd>BookmarkClearAll<cr>", "Clear All" },
}

-- ---------------------------------------------------------------- , 前缀（插入模式，markdown 片段）
-- 只在 markdown / text / gitcommit 里生效，且是 buffer 局部，避免影响其他文件打字
local act_comma = {
  { ";", '<esc>/<++><cr>:nohlsearch<cr>"_c4l', "find->edit<++>" },
  { "/", '<esc>/ <++><cr>:nohlsearch<cr>"_c5l', "/  <++> insert" },
  { " ", ", ", "do nothing" },
  { "a", "[](<++>) <++><esc>F[a", "link [](<++>" },
  { "b", "```<cr><++><cr>```<cr><cr><++><esc>4kA", "block code ``````" },
  { "c", "`` <++><esc>F`i", "Inline code ``" },
  { "D", "- [x] ", "Done - [x]" },
  { "e", "<p align='center'></p><esc>F<h", "text center" },
  { "E", "<div align='center'><font size='7'></font></div><esc>2F<i", "Head center" },
  { "h", "<++>", "placeholder" },
  { "i", "** <++><esc>F*i", "italic **" },
  { "l", "--------<cr>", "line ------" },
  { "m", "@[TOC](目录) <++><esc>F(a", "Menu [TOC]" },
  { "n", "---<cr><cr>", "line ---<cr><cr>" },
  { "o", "**** <++><esc>2F*i", "bold ****" },
  { "P", "![](<++>) <++><esc>F[a", "picture ![](<++>)" },
  { "p", "<div align='center'><img src='../img/' alt='<++>' width='<++>' height='<++>'></div><br><esc>Fa3h", "picture center" },
  { "s", "~~~~ <++><esc>2F~i", "strike ~~~~" },
  { "T", "- [ ] ", "TODO - [ ]" },
  { "1", "# <cr><cr><++><esc>2kA", "heading1" },
  { "2", "## <cr><cr><++><esc>2kA", "heading2" },
  { "3", "### <cr><cr><++><esc>2kA", "heading3" },
  { "4", "#### <cr><cr><++><esc>2kA", "heading4" },
  { "5", "##### <cr><cr><++><esc>2kA", "heading5" },
  { "6", "###### <cr><cr><++><esc>2kA", "heading6" },
  -- 表格
  { "t2", "| <++> | <center><++></center> |<cr>| ---  | :---  |<cr>| <++> | <++> |<esc>yy10p3k", "table 2 cols" },
  { "t3", "| <++> | <++> | <++> |<cr>| ---  | ---  | ---  |<cr>| <++> | <++> | <++> |<esc>yy10p3k", "table 3 cols" },
  { "t4", "| <++> | <++> | <++> | <++> |<cr>| ---  | ---  | ---  | ---  |<cr>| <++> | <++> | <++> | <++> |<esc>yy10p3k", "table 4 cols" },
  { "t5", "| <++> | <++> | <++> | <++> | <++> |<cr>| ---  | ---  | ---  | ---  | ---  |<cr>| <++> | <++> | <++> | <++> | <++> |<esc>yy10p3k", "table 5 cols" },
  { "t6", "| <++> | <++> | <++> | <++> | <++> | <++> |<cr>| ---  | ---  | ---  | ---  | ---  | ---  |<cr>| <++> | <++> | <++> | <++> | <++> | <++> |<esc>yy10p3k", "table 6 cols" },
  -- 颜色
  { "Cr", "$\\color{red}{}$<esc>2h", "color red" },
  { "Cb", "$\\color{blue}{}$<esc>2h", "color blue" },
  { "Cg", "$\\color{green}{}$<esc>2h", "color green" },
  { "CB", "$\\color{black}{}$<esc>2h", "color black" },
  { "CG", "$\\color{gray}{}$<esc>2h", "color gray" },
  { "Cs", "$\\color{silver}{}$<esc>2h", "color silver" },
  { "Cw", "$\\color{white}{}$<esc>2h", "color white" },
  { "Cm", "$\\color{maroon}{}$<esc>2h", "color maroon" },
  { "Cy", "$\\color{yellow}{}$<esc>2h", "color yellow" },
  { "Cl", "$\\color{lime}{}$<esc>2h", "color lime" },
  { "Co", "$\\color{olive}{}$<esc>2h", "color olive" },
  { "Ct", "$\\color{teal}{}$<esc>2h", "color teal" },
  { "Ca", "$\\color{aqua}{}$<esc>2h", "color aqua" },
  { "Cn", "$\\color{navy}{}$<esc>2h", "color navy" },
  { "Cp", "$\\color{purple}{}$<esc>2h", "color purple" },
  { "Cf", "$\\color{fuchsia}{}$<esc>2h", "color fuchsia" },
}

-- ---------------------------------------------------------------- 分组与纯提示
local groups = {
  { "<leader>f", "Telescope find" },
  { "<leader>g", "Git" },
  { "<leader>l", "LSP" },
  { "<leader>m", "Markdown" },
  { "<leader>r", "Replace rename Run" },
  -- <leader>b 下是 BufferLine 的 <leader>bd / <leader>bo（plugins/ui.lua），
  -- <leader>w 下是 vim-translator 的 <leader>wt，这两组原来没组名，
  -- which-key 里只会显示成裸的 b / w 节点。
  { "<leader>b", "Buffer" },
  { "<leader>w", "Translate" },
  -- <leader>ql / <leader>qs 由 persisted.nvim 提供（Load Last / Save session），
  -- 这里只补组名，否则菜单里 q 是个没标题的前缀
  { "<leader>q", "Session" },
  { "<leader>t", "Terminal" },
  { "<leader>T", "Treesitter" },
  { "s", "Window / Session / Tab" },
  { "sS", "Session" },
  { "sT", "tab" },
  { "st", "Translate" },
  { "\\", "Backslash" },
  { "\\S", "Spell" },
  { "\\c", "Ctrl keys" },
  { "\\a", "Alt keys" },
  { "\\F", "F1-F12" },
  { "\\h", "Handy" },
  { "m", "Bookmarks" },
  { ",", "Markdown snippets" },
  { ",t", "table" },
  { ",C", "color" },
  { "[", "Prev" },
  { "]", "Next" },
  { "g", "Comment / goto" },
  { "gr", "LSP (built-in)" },
  { "c", "Change surround" },
  { "d", "Delete surround" },
  { "y", "You surround" },
}

-- 只做提示、映射由别的插件提供的
local hints_only = {
  { "gc", "linewise comment" },
  { "gb", "blockwise comments" },
  { "gD", "Buffer declaration" },
  { "gd", "Buffer definition" },

  -- gr 是 0.11 起的内置 LSP 前缀（真映射，按了会执行），不是单个键。
  -- 原来这里写的「gr = Buffer references」是旧版残留：那时 gr 是单键，现在按 gr 只会等超时。
  { "grn", "改名（同 <leader>ln）" },
  { "gra", "Code action（同 <leader>la）" },
  { "grr", "查引用" },
  { "gri", "跳实现" },
  { "grt", "类型定义" },
  { "grx", "运行 code lens" },
  { "gO", "文档符号 / 大纲" },

  -- harpoon（harpoon2）：映射由 plugins/harpoon.lua 的 keys 建，
  -- 这里登记一遍，保证 \ 菜单里一定看得到。
  -- 注意 <leader>h 仍是「取消搜索高亮」，标记用大写 H。
  { "<leader>H", "Harpoon 标记当前文件" },
  { "<leader>u", "Harpoon 文件菜单（1~4 跳转）" },

  { "cs", "Change surround" },
  { "ds", "Delete surround" },
  { "ys", "You surround" },
  { "[d", "上一个诊断（需 LSP）" },
  { "]d", "下一个诊断（需 LSP）" },
  { "[c", "上一处 git 改动（需 git 仓库）" },
  { "]c", "下一处 git 改动（需 git 仓库）" },

  -- \a / \F / \h 三张速查表：只列说明，不创建映射。
  -- 条目里的键都是本机实测存在的，按真实的键才有效果。

  -- \a：Alt 键
  { "\\a<A-n>", "Next reference" },
  { "\\a<A-p>", "Prev reference" },

  -- \F：功能键
  { "\\F<F2>", "Rename file" },
  { "\\F<F3>", "Explorer" },
  { "\\F<F4>", "Resume last search" },
  { "\\F<F5>", "Redraw screen" },
  { "\\F<F6>", "Command list" },
  { "\\F<F7>", "Inspect highlight" },
  { "\\F<F11>", "References" },
  { "\\F<F12>", "Definition" },

  -- \h：原生键里最容易忘的几个（无映射，全是内置命令）
  { "\\hgv", "Reselect last visual" },
  { "\\hgi", "Back to last insert" },
  { "\\hg;", "Jump to last change" },
  { "\\hg,", "Jump to next change" },
  { "\\hzz", "Center cursor line" },
  { "\\h%", "Matching bracket" },
  { "\\h''", "Jump back to line" },
  { "\\hgJ", "Join lines without space" },
  -- 下面几条是本配置自己做的单键映射（config/keymaps.lua），
  -- 单键不是前缀，which-key 平时不会弹，只能靠这里查
  { "\\hS", "保存 :w" },
  { "\\hQ", "退出 :q" },
  { "\\hjk", "插入模式退出（jk）" },
  { "\\hse", "行首 / 行尾切换" },
  { "\\hgx", "打开光标下的链接" },
}

-- ---------------------------------------------------------------- \c：Ctrl 键速查
-- 只做提示，不创建映射。\c 本身是 <Nop>，按下去什么都不做，也不会误触后面那个字母。
-- 每条都能在下面标注的来源里找到对应的 keymap，改键时请同步这张表：
--   config/keymaps.lua    窗口移动 / 窗口尺寸 / 插入方向 / 命令行光标 / <C-s> 签名帮助
--                          / <C-p> <C-t> <C-z>
--   plugins/files.lua     <C-\> 开关浮动终端（ToggleTerm open_mapping）
--   plugins/editor.lua    <C-a> <C-x> 数字增减（dial）
--   plugins/ui.lua        <C-u> <C-d> <C-b> <C-f> <C-y> <C-e> 平滑滚动（neoscroll）
--   plugins/blink.lua     插入模式补全那一组
--   plugins/tools.lua     <C-]> Copilot 接受
-- 注意 <C-=> <C--> <C-0> 是 Neovide 的界面缩放，nvim-qt 下写 neovide_scale_factor 无效，
-- 所以不列进来，免得看着有、按了没反应。
local ctrl_groups = {
  { "\\cn", "Normal" },
  { "\\ci", "Insert" },
  { "\\cc", "Cmdline" },
  { "\\ct", "Terminal" },
  { "\\cs", "Scroll" },
}

local ctrl_keys = {
  -- ── 普通模式
  { "\\cn<C-h>", "窗口：左" },
  { "\\cn<C-j>", "窗口：下" },
  { "\\cn<C-k>", "窗口：上" },
  { "\\cn<C-l>", "窗口：右" },
  { "\\cn<C-Up>", "高度 +2" },
  { "\\cn<C-Down>", "高度 -2" },
  { "\\cn<C-Left>", "宽度 -2" },
  { "\\cn<C-Right>", "宽度 +2" },
  { "\\cn<C-s>", "签名帮助（LSP）" },
  { "\\cn<C-p>", "找文件" },
  { "\\cn<C-t>", "当前文件符号" },
  { "\\cn<C-z>", "Zen 模式" },
  { "\\cn<C-a>", "数字 +1" },
  { "\\cn<C-x>", "数字 -1" },
  { "\\cn<C-\\>", "开关浮动终端" },

  -- ── 插入模式
  { "\\ci<C-h>", "光标左移（不是退格）" },
  { "\\ci<C-j>", "光标下移" },
  { "\\ci<C-k>", "光标上移" },
  { "\\ci<C-l>", "光标右移" },
  { "\\ci<A-h>", "光标左移（备用）" },
  { "\\ci<A-j>", "光标下移（备用）" },
  { "\\ci<A-k>", "光标上移（备用）" },
  { "\\ci<A-l>", "光标右移（备用）" },
  { "\\ci<C-y>", "唤出补全" },
  { "\\ci<CR>", "接受补全" },
  { "\\ci<C-e>", "关掉补全菜单" },
  { "\\ci<C-n>", "下一个候选" },
  { "\\ci<C-p>", "上一个候选" },
  { "\\ci<C-b>", "补全文档：上一页" },
  { "\\ci<C-f>", "补全文档：下一页" },
  { "\\ci<C-]>", "Copilot 接受" },
  { "\\ci<C-u>", "删到行首（保留撤销点）" },
  { "\\ci<C-w>", "删前一个词（保留撤销点）" },

  -- ── 命令行
  { "\\cc<C-A>", "行首" },
  { "\\cc<C-E>", "行尾" },
  { "\\cc<C-P>", "上一条历史" },
  { "\\cc<C-N>", "下一条历史" },
  { "\\cc<C-H>", "左移一个字符" },
  { "\\cc<C-L>", "右移一个字符" },
  { "\\cc<M-H>", "左移一个词" },
  { "\\cc<M-L>", "右移一个词" },
  { "\\cc<C-S>", "sudo 保存" },

  -- ── 终端
  { "\\ct<C-h>", "跳到左边窗口" },
  { "\\ct<C-j>", "跳到下边窗口" },
  { "\\ct<C-k>", "跳到上边窗口" },
  { "\\ct<C-l>", "跳到右边窗口" },

  -- ── 平滑滚动
  { "\\cs<C-u>", "上半页" },
  { "\\cs<C-d>", "下半页" },
  { "\\cs<C-b>", "上一页" },
  { "\\cs<C-f>", "下一页" },
  { "\\cs<C-y>", "上滚一行" },
  { "\\cs<C-e>", "下滚一行" },
}

-- ---------------------------------------------------------------- 公开接口

local function set_list(list, mode)
  for _, it in ipairs(list) do
    -- 预填充命令行、留待继续输入的条目（rhs 以 : 开头且不带 <cr>）必须允许重绘：
    -- silent 会抑制映射结束时的首次刷新，表现为已进入命令行、命令已填入，
    -- 但屏幕空白，直到下一次按键/点击才把内容画出来（同 \s 旧坑，见 keymaps.lua 注释）。
    local rhs = it[2]
    local prefill = type(rhs) == "string"
      and rhs:sub(1, 1) == ":"
      and rhs:lower():find("<cr>", 1, true) == nil
    vim.keymap.set(mode, it[1], rhs, {
      desc = it[3],
      silent = not prefill,
      noremap = true,
      nowait = true,
    })
  end
end

-- 自检用：把各张表暴露出来，方便脚本核对「表里写的」和「最终生效的」是否一致。
-- 之前 <leader>o 就是被插件配置在后面覆盖掉的，光看这个文件看不出来。
M.tables = {
  { name = "act_n", mode = "n", list = act_n },
  { name = "act_v", mode = "v", list = act_v },
  { name = "act_s", mode = "n", list = act_s },
  { name = "act_bs", mode = "n", list = act_bs },
  { name = "act_m", mode = "n", list = act_m },
}

-- init 阶段调用：把映射真正建起来
function M.maps()
  set_list(act_n, "n")
  set_list(act_v, "v")
  set_list(act_s, "n")
  set_list(act_bs, "n")
  set_list(act_m, "n")

  -- , 前缀只在写作类 buffer 里，buffer 局部
  vim.api.nvim_create_autocmd("FileType", {
    group = vim.api.nvim_create_augroup("CommaSnippets", { clear = true }),
    pattern = { "markdown", "text", "gitcommit", "pandoc" },
    callback = function(args)
      for _, it in ipairs(act_comma) do
        vim.keymap.set("i", "," .. it[1], it[2], {
          desc = it[3],
          silent = true,
          noremap = true,
          nowait = true,
          buffer = args.buf,
        })
      end
      -- which-key 若已加载，补上本 buffer 的提示
      pcall(function()
        local wk = require("which-key")
        local specs = {}
        for _, it in ipairs(act_comma) do
          specs[#specs + 1] = { "," .. it[1], desc = it[3], mode = "i" }
        end
        wk.add(specs, { buffer = args.buf })
        wk.add({
          { ",t", group = "table", mode = "i", buffer = args.buf },
          { ",C", group = "color", mode = "i", buffer = args.buf },
        })
      end)
    end,
  })
end

-- which-key 加载后调用：注册提示
function M.keys()
  local wk = require("which-key")

  for _, g in ipairs(groups) do
    wk.add({ { g[1], group = g[2] } })
  end
  for _, it in ipairs(hints_only) do
    wk.add({ { it[1], desc = it[2] } })
  end
  for _, g in ipairs(ctrl_groups) do
    wk.add({ { g[1], group = g[2] } })
  end
  for _, it in ipairs(ctrl_keys) do
    wk.add({ { it[1], desc = it[2] } })
  end

  local function hint(list, mode)
    for _, it in ipairs(list) do
      wk.add({ { it[1], desc = it[3], mode = mode } })
    end
  end
  hint(act_n, "n")
  hint(act_v, "v")
  hint(act_s, "n")
  hint(act_bs, "n")
  hint(act_m, "n")
end

return M