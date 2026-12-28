-- =====================================================================
--  Neovim 0.13 独立配置
--  位置：D:\neovim\config\nvim
--  启动：D:\neovim\launchers\nvim.cmd
--  与 C 盘旧配置（Neovim 0.9-dev）完全隔离，互不影响
-- =====================================================================

-- 版本守卫：这套配置是给 Neovim 0.10+ 写的。如果用旧版（例如 C 盘那套
-- 0.9.0-dev）通过 XDG 变量误加载了 D 盘配置，就在这里停下并说明原因，
-- 而不是抛出一串 Lua 堆栈让人摸不着头脑。
if vim.fn.has("nvim-0.10") == 0 then
  local v = vim.version()
  vim.api.nvim_echo({
    { ("这套配置需要 Neovim 0.10 以上，当前版本是 %d.%d.%d\n"):format(v.major, v.minor, v.patch), "ErrorMsg" },
    { "请用 D:\\neovim\\launchers\\neovide.cmd（图形）或 D:\\neovim\\launchers\\nvim.cmd（终端）启动。\n", "WarningMsg" },
  }, true, {})
  return
end

-- =====================================================================
--  大文件启动期 matchparen 决策（2026-12-28 方案 B）
--  vim-matchup 的 matchparen 组在插件加载时由
--  autoload/matchup/matchparen.vim:13 读取 g:matchup_matchparen_enabled
--  决定是否注册；运行期改 g 变量或 :NoMatchParen 都无法卸载已注册的
--  autocmd。实测 1.8 MB / 14394 行 / 5593 处「汤」替换预览中，该组
--  autocmd 与 TS 高亮是两层独立开销，单独贡献约 0.4–0.73 s。
--  因此仅当本次启动的文件参数中有 ≥1 MB 或 ≥10000 行的大文件时，
--  在 lazy 加载 matchup 之前关掉 matchparen 高亮注册；% 跳转、文本对象、
--  四引擎与其余插件功能全部保留，小文件完全不受影响。
--  阈值与 config/autocmds.lua 的 BigFile 块保持一致（两处同步维护）。
-- =====================================================================
do
  local BIG_SIZE = 1024 * 1024
  local BIG_LINES = 10000
  local function is_big_arg(path)
    local ok, st = pcall(vim.uv.fs_stat, path)
    if not (ok and st and st.type == "file") then
      return false
    end
    if st.size >= BIG_SIZE then
      return true
    end
    local fh = vim.uv.fs_open(path, "r", 438)
    if not fh then
      return false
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
    return lines >= BIG_LINES
  end
  for i = 1, vim.fn.argc() do
    if is_big_arg(vim.fn.argv(i)) then
      vim.g.matchup_matchparen_enabled = 0
      break
    end
  end
end

vim.g.mapleader = " "
vim.g.maplocalleader = " "

require("config.options")
require("config.colors")   -- deus 之上的色温/亮度微调，必须在 lazy 加载配色后仍然生效
-- markdown 标题井号单独成组（对齐旧版单色）；必须在首个 markdown buffer 之前注入
local ok_hd, err_hd = pcall(function()
  require("config.markdown-heading").setup()
end)
if not ok_hd then
  vim.notify("markdown-heading.setup 失败：" .. tostring(err_hd), vim.log.levels.WARN)
end
require("config.lazy")
require("config.workroot")  -- 首页 f/t 的搜索起点（启动器把 cwd 带到程序目录）
require("config.keymaps")
require("config.autocmds")
-- warmup 已于 2026-12-28 移除：预热路线 12-25 19:58 判定闭环无效，
-- 强制预载 blink 反而抵消 event 懒加载（见工作记录该条与 README 启动耗时节）。
require("config.cnpairs")   -- 中文标点配对/退格：独立于 nvim-autopairs，启动即注册

-- 键位总表：映射在 init 阶段建好，提示在 which-key 加载后注册
-- 注册过程包 pcall：哪一组映射注册失败只告警，不中断后续配置加载
local wk_spec = require("config.whichkey_spec")
local ok_maps, err_maps = pcall(wk_spec.maps)
if not ok_maps then
  vim.notify("whichkey_spec.maps 注册失败：" .. tostring(err_maps), vim.log.levels.WARN)
end

-- 自定义模块
pcall(require, "config.mdtable")   -- 任意尺寸表格：:MkTable 9x9
pcall(require, "config.functions")
pcall(require, "config.livepreview")
pcall(require, "config.runner")
-- 有序列表自动连贯重排：同样包 pcall，失败不中断加载
local ok_list, err_list = pcall(function()
  require("config.markdown-list").setup()
end)
if not ok_list then
  vim.notify("markdown-list.setup 失败：" .. tostring(err_list), vim.log.levels.WARN)
end

-- 颜色宏 \color{COLOR}{TEXT} 就地高亮：独立 extmark 实现，不依赖 render-markdown
local ok_color, err_color = pcall(function()
  require("config.markdown-color").setup()
end)
if not ok_color then
  vim.notify("markdown-color.setup 失败：" .. tostring(err_color), vim.log.levels.WARN)
end

-- =====================================================================
--  启动参数留痕 + 退出前强制写 shada
-- =====================================================================
-- 留痕：每次启动把「怎么启动的、带了几个文件」追加一行到 startup.log。
-- 目的是排查「明明双击快捷方式，怎么直接进了某个文件」这类说不清的现象 ——
-- 有这行就能立刻分辨是「带文件参数启动」（argc>0）还是「窗口本来就没关」。
pcall(function()
  local argv = table.concat(vim.v.argv or {}, " ")
  if #argv > 300 then argv = argv:sub(1, 300) .. "…" end
  vim.fn.writefile({
    string.format("%s  argc=%d  cwd=%s  argv=%s",
      os.date("%Y-%m-%d %H:%M:%S"), vim.fn.argc(), vim.fn.getcwd(), argv),
  }, "D:/neovim/run/startup.log", "a")
end)

-- 关于强制写 shada：**不要**在 VimLeavePre 里调 `wshada!`。
--
-- 2026-12-16 实测（这是「历史记录和 mark 隔三差五丢光」的真正原因）：
--   纯净环境 `-u NONE` 打开文件后退出  → oldfiles 100 条完好
--   走本配置、VimLeavePre 里 wshada! → 退出后 oldfiles 只剩 1 条（当前文件）
--   走本配置、跳过 wshada!          → oldfiles 100 条完好
-- 也就是说 wshada! 在这个阶段写出来的 oldfiles 是被过滤过的残本，每退出一次
-- 就把上一份好的覆盖掉，于是「又没了」。默认的 VimLeave 写入完全正常，交给它。
--
-- 唯一要挡的是 --headless 的一次性实例（跑脚本、:checkhealth、外部工具起的），
-- 它们不该碰用户的 history / mark。判断用命令行参数而不是「有没有 UI」：
-- nvim-qt 是 --embed 启动的，init.lua 执行时 UI 可能还没附加，用 UI 判断会误伤。
do
  local headless = false
  for _, a in ipairs(vim.v.argv or {}) do
    if a == "--headless" then
      headless = true
      break
    end
  end
  if headless then
    vim.o.shadafile = "NONE"
  end
end

