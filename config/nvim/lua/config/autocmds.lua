local augroup = vim.api.nvim_create_augroup
local autocmd = vim.api.nvim_create_autocmd

-- 预置空组 FileExplorer：telescope-file-browser 已于 2027-01-01 移除，现已无调用方。
-- 保留仅为防止第三方文件浏览器插件执行 nvim_clear_autocmds({group="FileExplorer"})
-- 时组不存在抛 E216（对方自己 pcall 住了，但 v:errmsg 会一直挂着这条，
-- 排查问题时容易被误导）。
pcall(vim.api.nvim_create_augroup, "FileExplorer", { clear = false })

-- =====================================================================
-- shada 备份：命令历史、跳转标记（mark）、寄存器都在这一个文件里，
-- 它只在退出时整体写出 —— 任何一次异常退出、或者别的 nvim 进程也在用
-- 同一份 shada，就会把你原来的历史覆盖掉，而且没有回滚余地。
-- 每次启动时（这时本实例还没动过它）先把上一版复制成 main.prev.shada，
-- 需要时把 main.prev.shada 改回 main.shada 就能恢复。
-- =====================================================================
augroup("ShadaBackup", { clear = true })
autocmd("VimEnter", {
  group = "ShadaBackup",
  callback = function()
    local dir = vim.fn.stdpath("state") .. "/shada"
    local src = dir .. "/main.shada"
    if vim.fn.filereadable(src) == 0 then
      return
    end
    local ok, stats = pcall(vim.uv.fs_stat, src)
    -- 太小的文件说明本来就没什么内容，不要用它盖掉一份好的备份
    if not ok or not stats or stats.size < 512 then
      return
    end

    -- 单份「上一版」：改回 main.shada 就能立刻回滚
    pcall(vim.uv.fs_copyfile, src, dir .. "/main.prev.shada")

    -- 带时间戳的多份快照：同一个文件被反复覆盖时（比如同时开两个实例、
    -- 或者某个一次性实例退出时写入了自己的 mark），单份备份会被连续覆盖到
    -- 全是坏数据，多留几份才有得挑。只保留最近 5 个。
    local bdir = dir .. "/backup"
    pcall(vim.fn.mkdir, bdir, "p")
    local dst = bdir .. "/main-" .. os.date("%Y%m%d-%H%M%S") .. ".shada"
    if vim.fn.filereadable(dst) == 0 then
      pcall(vim.uv.fs_copyfile, src, dst)
    end
    local snaps = vim.fn.glob(bdir .. "/main-*.shada", false, true)
    table.sort(snaps)
    while #snaps > 5 do
      pcall(vim.fn.delete, table.remove(snaps, 1))
    end
  end,
})

-- =====================================================================
-- 大文件保护：保留语法高亮（观感优先），砍掉真正昂贵的功能
-- 阈值 1 MB 或 10000 行（2026-12-28 方案 B，原 7 MB / 60000 行）。
-- 注意：这里不再关闭软换行——用户要求任何文件打开都默认 wrap，
-- 覆盖 wrap 会让大笔记失去折行。
-- 2026-12-15 曾从 2MB/40000 提到 7MB/60000 以便编辑约 6MB 的笔记；
-- 2026-12-28 按替换预览实测（1.8 MB 样本在 TS 高亮下约 0.12–0.20 ms/匹配）
-- 下调回 1MB/10000 行：命中后停 TS 并走 regex 语法兜底，颜色仍在，
-- 同时消除命令行期 TS 重解析；与 init.lua 的启动期 matchparen 决策配套。
-- =====================================================================
local BIG_SIZE = 1 * 1024 * 1024
local BIG_LINES = 10000

local function is_big_buffer(buf)
  local name = vim.api.nvim_buf_get_name(buf)
  if name == "" then
    return false, 0
  end
  local ok, stats = pcall(vim.uv.fs_stat, name)
  local size = ok and stats and stats.size or 0
  if size >= BIG_SIZE then
    return true, size
  end
  if ok and stats and stats.type ~= "file" then
    return false, size
  end
  local fh = vim.uv.fs_open(name, "r", 438)
  if not fh then
    return false, size
  end
  local lines = 0
  while true do
    local chunk = vim.uv.fs_read(fh, 65536)
    if not chunk or #chunk == 0 then
      break
    end
    local _, n = chunk:gsub("\n", "\n")
    lines = lines + n
    if lines >= BIG_LINES then
      break
    end
  end
  vim.uv.fs_close(fh)
  return lines >= BIG_LINES, size
end

augroup("BigFile", { clear = true })
autocmd({ "BufReadPre", "BufNewFile" }, {
  group = "BigFile",
  callback = function(args)
    local big, size = is_big_buffer(args.buf)
    if not big then
      return
    end
    vim.b[args.buf].big_file = true
    vim.b[args.buf].big_file_size = size
    -- 空窗口启动后再 :e 打开大文件时，这里仍是 matchup 加载前关停
    -- matchparen 注册的最后时机；已在小文件会话中加载 matchup 的情况
    -- 无法运行期卸载（方案 B 的已知边界）。
    if vim.g.loaded_matchup == nil then
      vim.g.matchup_matchparen_enabled = 0
    end
  end,
})

autocmd("BufWinEnter", {
  group = "BigFile",
  callback = function(args)
    local lines = vim.api.nvim_buf_line_count(args.buf)
    if not (vim.b[args.buf].big_file or lines > BIG_LINES) then
      return
    end

    -- 逐条设置并各自 pcall，任何一条失败不影响其余
    local function try(fn)
      pcall(fn)
    end
    -- 2026-12-27 按用户要求与旧版一致：大文件保留跨会话 undo（不写 undofile=false），
    -- 也保留折叠（foldenable 沿用全局 true）。撤销历史是大笔记最重要的保险。
    try(function() vim.bo[args.buf].undofile = true end)
    try(function() vim.bo[args.buf].swapfile = false end)
    -- foldmethod 保持 manual：markdown 的 TS foldexpr 在 treesitter 停掉后取不到折叠，
    -- 而 expr 方式会对整条缓冲反复求值。旧版本来也没有自动折叠（foldmethod 默认 manual），
    -- 所以这里与旧版行为一致；只是不再像以前那样把 foldenable 一并关掉。
    try(function() vim.wo.foldmethod = "manual" end)
    try(function() vim.wo.foldenable = true end)
    try(function() vim.bo[args.buf].spell = false end)
    -- synmaxcol 是 buffer-local，用 vim.wo 写会抛 E5113（被 pcall 吞掉 = 从未生效），必须用 vim.bo
    -- 2026-12-30 引用块后半截仍掉回正文色的根因就在这里：synmaxcol=500 表示第 501 个字节以后
    -- 不再跑语法，而经方笔记的引用病历一条就 1100 字节量级（本仓实测最长引用行 1118、最长行 1635），
    -- 后 600 多个字必然没有引用色。markdown 单独放到 20000：比实测最长行还大一个数量级，
    -- 又仍留了上限，避免「一行几十万字节」的病态内容把语法拖慢。其他文件类型维持 500。
    local smc = 500
    local ft_now = vim.bo[args.buf].filetype
    if ft_now == "markdown" or ft_now == "markdown.pandoc" then
      smc = 20000
    end
    try(function() vim.bo[args.buf].synmaxcol = smc end)
    try(function() vim.wo.list = false end)
    -- 刻意不动 wrap：大笔记也要折行，否则阅读时得左右横移
    -- 大文件关掉 treesitter 增量解析，改走 regex 语法，滚动更跟手
    try(function() vim.treesitter.stop(args.buf) end)
    -- 2026-12-27 regex 兜底：新配置全局 `syntax off`，markdown 又有 MarkdownSyntax 组
    -- 故意写 b:current_syntax 让 synload 跳过加载。于是 treesitter 一停，整篇 markdown
    -- （标题、引用、代码块）全无颜色。这里针对大文件单独清标记并 source 一次 runtime 语法，
    -- 只影响该 buffer，不动全局 :syntax 开关。
    try(function()
      local ft = vim.bo[args.buf].filetype
      if ft == "" then
        return
      end
      vim.bo[args.buf].syntax = ft
      vim.b[args.buf].current_syntax = nil
      vim.api.nvim_buf_call(args.buf, function()
        vim.cmd("runtime! syntax/" .. ft .. ".vim")
        -- runtime markdown.vim 只给 `>` 这一个标记上色（markdownBlockquote ">…"），
        -- 引用正文仍是正文色。旧版靠 after/syntax/markdown.vim 里的
        -- `syn region mkdBlockquote start=/^\s*>/ end=/$/` 把整行刷成引用灰，
        -- 这里补同样的区域，颜色取 treesitter 的 @markup.quote，保证与新版观感一致
        if ft == "markdown" then
          local ok, hl = pcall(vim.api.nvim_get_hl, 0, { name = "@markup.quote", link = false })
          if ok and hl and hl.fg then
            vim.api.nvim_set_hl(0, "MarkdownQuoteFallback", { fg = hl.fg })
          else
            vim.cmd("hi def link MarkdownQuoteFallback Comment")
          end
          -- 用 syn match 而不是 syn region：`end=/$/` 单行收尾在 0.13 实测会漏到下一行，
          -- 整段正文都被刷成引用色；`^\s*>.*` 一行一条，不会越界
          vim.cmd("syntax match MarkdownQuoteFallback /^\\s*>.*/")
        end
      end)
    end)
    try(function() vim.b[args.buf].big_file = false end)
  end,
})

-- =====================================================================
-- 搜索大小写分级（2026-12-25 停用）：按用户要求 ignorecase / smartcase 全局恒为 true，
-- 不再按 buffer 大小自动关闭 IC。原 1MB 分级见本块注释历史；大文件开 IC 全缓冲正则
-- 扫描会慢 5–6 倍（见工作记录 18:50 条），如需恢复提速，把本块取消注释即可。
-- ignorecase / smartcase 是 global 选项（不能 buffer-local）。
-- =====================================================================
-- local IC_BIG_SIZE = 1 * 1024 * 1024
-- augroup("SearchCase", { clear = true })
-- autocmd({ "BufEnter", "BufReadPost" }, {
--   group = "SearchCase",
--   callback = function(args)
--     local buf = args.buf
--     local big = vim.b[buf].ic_big
--     if big == nil then
--       local name = vim.api.nvim_buf_get_name(buf)
--       local ok, stats = pcall(vim.uv.fs_stat, name)
--       big = (name ~= "" and ok and stats and stats.size >= IC_BIG_SIZE) or false
--       vim.b[buf].ic_big = big
--     end
--     vim.o.ignorecase = not big
--     vim.o.smartcase = not big
--   end,
-- })

-- =====================================================================
-- 复制时高亮
-- =====================================================================
-- 0.13 起 vim.hl.on_yank 已弃用（runtime/lua/vim/hl.lua:231-234：
--   vim.deprecate('vim.hl.on_yank', 'vim.hl.hl_op', '0.14')），
-- 而删除行也会触发 TextYankPost，于是每删一次就在命令行打一条 "vim.hl.on_yank
-- is deprecated. Run :checkhealth vim.deprecated"。
-- 新接口 vim.hl.hl_op 只对 operator 为 y / p / P 的事件出手（hl.lua:193-197），
-- 删除时直接 return，既不再刷提示，也不会给删除动作加高亮。
-- 0.12.x 内核没有 hl_op，回退到旧的 on_yank（那个版本里它还没弃用）。
augroup("YankHighlight", { clear = true })
autocmd("TextYankPost", {
  group = "YankHighlight",
  callback = function()
    local highlight = vim.hl.hl_op or vim.hl.on_yank
    highlight({ higroup = "IncSearch", timeout = 150 })
  end,
})

-- =====================================================================
-- 恢复上次光标位置
-- =====================================================================
-- 只在“真正初次打开”时归位：该缓冲区还没归过位，且光标仍停在首行首列。
-- 起因（2026-12-27）：旧版那边复现出“保存后执行 :git add . 光标跳到别处”——
-- 命令让文件被重读、再次触发 BufReadPost，恢复逻辑就把光标拽到 '" 标记
-- （上次离开文件的位置）。新版 fugitive 目前不重读该文件，所以暂时不现形，
-- 但同一逻辑同样没有守卫（:doautocmd BufReadPost 即可复现跳到旧标记），
-- 因此与旧版保持一致：重读、:e 之类的再次读入一律不动光标。
augroup("LastPlace", { clear = true })
autocmd("BufReadPost", {
  group = "LastPlace",
  callback = function(args)
    local buf = args.buf
    if vim.b[buf].lastplace_done then
      return -- 同一缓冲区再次读入（临时缓冲区返回、:e 重读）：不动光标
    end
    vim.b[buf].lastplace_done = true
    if vim.api.nvim_get_current_buf() ~= buf then
      return
    end
    local pos = vim.api.nvim_win_get_cursor(0)
    if pos[1] ~= 1 or pos[2] ~= 0 then
      return -- 光标已在别处，说明不是刚打开，别抢
    end
    local mark = vim.api.nvim_buf_get_mark(buf, '"')
    if mark[1] > 0 and mark[1] <= vim.api.nvim_buf_line_count(buf) then
      pcall(vim.api.nvim_win_set_cursor, 0, mark)
    end
  end,
})

-- =====================================================================
-- 保存时自动创建缺失目录
-- =====================================================================
augroup("AutoMkdir", { clear = true })
autocmd("BufWritePre", {
  group = "AutoMkdir",
  callback = function(args)
    local dir = vim.fn.fnamemodify(args.file, ":p:h")
    if vim.fn.isdirectory(dir) == 0 then
      vim.fn.mkdir(dir, "p")
    end
  end,
})

-- =====================================================================
-- 关掉不需要的自动续注释，避免粘贴时被干扰
-- =====================================================================
augroup("NoAutoComment", { clear = true })
autocmd("BufEnter", {
  group = "NoAutoComment",
  callback = function()
    pcall(function() vim.opt_local.formatoptions:remove({ "o", "c", "r" }) end)
  end,
})

-- =====================================================================
-- markdown 只用 treesitter 出高亮，关掉 regex 语法
-- 内置 syntax/markdown.vim 会 runtime! syntax/html.vim，单次打开 280KB
-- 文档实测要 780 ms，而 treesitter 已覆盖同样的高亮范围
-- =====================================================================
augroup("MarkdownSyntax", { clear = true })
-- 在 BufReadPre 就写入 b:current_syntax，synload 会看到它已存在而跳过加载
autocmd({ "BufReadPre", "BufNewFile" }, {
  group = "MarkdownSyntax",
  pattern = { "*.md", "*.markdown" },
  callback = function(args)
    pcall(function() vim.b[args.buf].current_syntax = "markdown" end)
  end,
})
autocmd("FileType", {
  group = "MarkdownSyntax",
  pattern = { "markdown", "markdown.pandoc" },
  callback = function(args)
    pcall(function() vim.bo[args.buf].syntax = "" end)
    pcall(function() vim.b[args.buf].current_syntax = "markdown" end)
  end,
})

-- =====================================================================
-- 长文本文档自动换行（对齐旧配置行为）
-- markdown / text 打开即 wrap，breakindent 让续行缩进对齐；
-- gitcommit 同样 wrap，但保留 linebreak（英文提交信息按词边界折行）
-- =====================================================================
augroup("TextWrap", { clear = true })
autocmd("FileType", {
  group = "TextWrap",
  pattern = { "markdown", "markdown.pandoc", "text" },
  callback = function()
    vim.opt_local.wrap = true
    -- 中文为主，关闭 linebreak：它只在空白词边界折行，遇到行首 ASCII
    -- 数字/符号（如 "1.2°C"）混排中文时，会把开头的 "1." 顶到独占
    -- 一行、孤立符号掉行（2026-12-20 实测）。关掉后按列宽正常折行。
    vim.opt_local.linebreak = false
  end,
})
autocmd("FileType", {
  group = "TextWrap",
  pattern = "gitcommit",
  callback = function()
    vim.opt_local.wrap = true
    vim.opt_local.linebreak = true
  end,
})

-- =====================================================================
-- Markdown 标题/代码块折叠：走 treesitter foldexpr（0.9+ 内置）
-- foldmethod/foldexpr 是窗口级选项，用 opt_local 设当前窗口；
-- 大文件保护在 BufWinEnter 会把大文件改回 manual，不会被这里覆盖。
-- 折叠层级由 markdown parser 的 heading / code_block / list 节点给出。
-- =====================================================================
augroup("MarkdownFold", { clear = true })
autocmd("FileType", {
  group = "MarkdownFold",
  pattern = { "markdown", "markdown.pandoc" },
  callback = function()
    vim.opt_local.foldmethod = "expr"
    vim.opt_local.foldexpr = "v:lua.vim.treesitter.foldexpr()"
  end,
})

-- =====================================================================
-- 窗口尺寸调整时自动平衡
-- =====================================================================
augroup("ResizeSplit", { clear = true })
autocmd("VimResized", {
  group = "ResizeSplit",
  command = "tabdo wincmd =",
})

-- =====================================================================
-- markdown 里的 ~ 是「区间」，不是删除线
-- 笔记里写「黄芪10~30g」，treesitter 的 markdown parser 一见到成对的 ~ 就把
-- 中间整段标成 @markup.strikethrough，结果文字被划掉、颜色还变了。
-- 这里把这个 capture 直接还原成正文样式。颜色方案切换时要重设一次，
-- 否则新方案一加载又把 Strikethrough 装回来。
-- =====================================================================
local function plain_strikethrough()
  pcall(vim.api.nvim_set_hl, 0, "@markup.strikethrough", { link = "Normal" })
  pcall(vim.api.nvim_set_hl, 0, "@markup.strikethrough.markdown", { link = "Normal" })
  pcall(vim.api.nvim_set_hl, 0, "markdownStrike", { link = "Normal" })
end
plain_strikethrough()
augroup("PlainStrike", { clear = true })
autocmd("ColorScheme", {
  group = "PlainStrike",
  callback = plain_strikethrough,
})

-- =====================================================================
-- 120 列参考线只在代码类文件里画
-- markdown 是中文长行笔记，一屏动辄几百列，那条竖线会一直压在正文中间挡字。
-- =====================================================================
augroup("ColumnGuide", { clear = true })
autocmd("FileType", {
  group = "ColumnGuide",
  callback = function(args)
    local ft = vim.bo[args.buf].filetype
    local no_guide = {
      markdown = true,
      ["markdown.pandoc"] = true,
      text = true,
      help = true,
      alpha = true,
      qf = true,
      lazy = true,
      lazygit = true,
    }
    if no_guide[ft] then
      vim.wo.colorcolumn = ""
    else
      vim.wo.colorcolumn = "120"
    end
  end,
})

-- =====================================================================
-- 大文件 :%s/ 替换预览提速：命令行输入期间临时挂起 treesitter 高亮
-- 0.13 内建 markdown treesitter 高亮在 inccommand=split 替换预览期间会按
-- 命中数增量重解析：1.8 MB / 14394 行 / 5593 处「汤」实测第二个 `/`
-- 延迟约 708 ms（--clean），剥离 TS 高亮后仅 35–45 ms。
-- 因此仅在命令行以范围起始（%、$、'、<、>、,、数字）且含 `s/` 时临时
-- vim.treesitter.stop()，离开命令行再按挂起前的状态恢复：
--   * 正常编辑期高亮完全保留，不关闭 inccommand 预览；
--   * 只恢复挂起前确实开启 TS 高亮的 buffer，避免把 BigFile 已切换为
--     regex 语法的大文件重新拉回 treesitter（见本文件 BigFile 块，
--     2026-12-28 起阈值为 1 MB / 10000 行）。
-- 配合 lua/plugins/tools.lua 的 matchup_treesitter_stopline = 60，
-- 2026-12-28 真实配置实测 817–924 ms → 535–540 ms（约 −37~42%）。
-- =====================================================================
augroup("CmdlinePreviewHighlight", { clear = true })
local suspended_ts = {}
autocmd("CmdlineChanged", {
  group = "CmdlinePreviewHighlight",
  callback = function(args)
    if vim.fn.getcmdtype() ~= ":" then
      return
    end
    local buf = args.buf
    if suspended_ts[buf] ~= nil then
      return
    end
    local line = vim.fn.getcmdline()
    local first = line:sub(1, 1)
    local is_range = first == "%" or first == "$" or first == "'" or first == "<"
      or first == ">" or first == "," or (first >= "0" and first <= "9")
    if not (is_range and line:find("s/", 1, true)) then
      return
    end
    local ok, active = pcall(function()
      return vim.treesitter.highlighter.active[buf] ~= nil
    end)
    if not (ok and active) then
      return
    end
    pcall(vim.treesitter.stop, buf)
    suspended_ts[buf] = true
  end,
})
autocmd("CmdlineLeave", {
  group = "CmdlinePreviewHighlight",
  callback = function(args)
    local buf = args.buf
    if not suspended_ts[buf] then
      return
    end
    suspended_ts[buf] = nil
    if vim.api.nvim_buf_is_valid(buf) and vim.bo[buf].filetype ~= "" then
      pcall(vim.treesitter.start, buf, vim.bo[buf].filetype)
    end
    for b in pairs(suspended_ts) do
      if not vim.api.nvim_buf_is_valid(b) then
        suspended_ts[b] = nil
      end
    end
  end,
})

-- =====================================================================
-- nvim-qt 退出兜底（2026-12-30）
--
-- 现象：新版 qt 前端（D:\neovim\nvim-qt）里按 Q 之后 nvim 已经退出，前端却只留一个
-- 白色空框，任务管理器里能看到一个没有子进程的 nvim-qt.exe。
--
-- 实测结论：同一份 nvim-qt.exe（哈希、文件清单、Qt6 依赖、DPI 感知全部一致）
-- 放在 C:\nvim\bin 里退出时会自己关窗；复制到 D:\neovim\nvim-qt、D:\...\qt-copy，
-- 甚至 C:\nvim\bin 自己的子目录里，nvim 一退出就只剩白框，等 30 秒也不关。
-- 注册表兼容性图层、AppCompat Store、渲染后端（software / desktop）、
-- 同目录放不放 nvim.exe、nvim 版本（0.9 与 0.13）都排除了，根因没找到。
--
-- 兜底做法：退出前先查父进程的映像名，确认是 nvim-qt.exe 才给它发一次 WM_CLOSE
-- （taskkill 不带 /F 就是 WM_CLOSE）。实测前置窗口在 4.4 秒左右干净退出、不留白框。
-- 之所以在退出前同步发、而不是派个后台脚本等 nvim 死掉再收：实测派出去的游离进程
-- 会跟着 nvim 一起被杀（前端把它挂在同一个作业里），所以只能趁 nvim 还没死动手。
-- 顺序：先发关闭信号，nvim-qt 的关闭流程和 nvim 自身的退出互不阻塞，不会被拖住。
-- 旧版（0.9 + C:\nvim\bin）本来自己会关窗，收到这个信号也只是提前走关闭流程。
-- =====================================================================
vim.api.nvim_create_autocmd("VimLeavePre", {
  callback = function()
    local ppid = vim.uv.os_getppid()
    if not ppid or ppid <= 0 then
      return
    end
    local probe = vim.fn.system({
      "tasklist",
      "/NH",
      "/FI",
      "PID eq " .. tostring(ppid),
      "/FI",
      "IMAGENAME eq nvim-qt.exe",
    })
    if type(probe) ~= "string" or not probe:lower():find("nvim%-qt%.exe") then
      return -- 父进程不是 nvim-qt（终端、neovide、其它宿主），不动它
    end
    pcall(vim.fn.system, { "taskkill", "/PID", tostring(ppid) })
  end,
})