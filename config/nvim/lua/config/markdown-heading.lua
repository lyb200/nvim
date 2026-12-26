-- 让 markdown 标题的井号（# 到 ######）单独成组，不再跟着标题文字分级变色。
--
-- 背景（实测，2026-12-26）：
--   旧版走 Vim 正则语法，井号是 matchgroup=markdownHnDelimiter ->
--   markdownHeadingDelimiter，deus 给它 deusOrange(#fe8019) 单色；标题文字才分级。
--   新版 Neovim 0.13 内置 queries/markdown/highlights.scm 里写的是
--   `(atx_heading (atx_h1_marker)) @markup.heading.1` —— 捕获挂在整行节点上，
--   于是六个层级的井号跟着文字一起变六种颜色。
--
-- 为什么不用 after/queries/markdown/highlights.scm：
--   本机 0.13 实测 `vim.treesitter.query.get_files("markdown","highlights")`
--   只返回一个文件（XDG_DATA 下的 site/queries/…，nvim-treesitter 装的那份），
--   after/ 目录里的同名文件根本没被合并进去，写了也不生效。所以改成运行时用
--   vim.treesitter.query.set 把「原查询 + 井号捕获」一起塞回去。
--
-- 井号颜色由 config/colors.lua 的 @markup.heading.marker 决定（= deusOrange）。

local M = {}

local PATTERNS = table.concat({
  '',
  '; ---- 井号单独成组（对齐旧版 delimit 单色，priority 压过整行的 @markup.heading.N）----',
  '((atx_h1_marker) @markup.heading.marker (#set! priority 105))',
  '((atx_h2_marker) @markup.heading.marker (#set! priority 105))',
  '((atx_h3_marker) @markup.heading.marker (#set! priority 105))',
  '((atx_h4_marker) @markup.heading.marker (#set! priority 105))',
  '((atx_h5_marker) @markup.heading.marker (#set! priority 105))',
  '((atx_h6_marker) @markup.heading.marker (#set! priority 105))',
  '',
}, '\n')

--- 把井号捕获并进 markdown 的 highlights 查询；失败只告警，不影响启动。
function M.setup()
  local ok_files, files = pcall(vim.treesitter.query.get_files, "markdown", "highlights")
  if not ok_files or type(files) ~= "table" or #files == 0 then
    vim.notify("markdown-heading：找不到 markdown highlights 查询，跳过井号单色补丁",
      vim.log.levels.WARN)
    return
  end

  local parts = {}
  for _, f in ipairs(files) do
    local fd = io.open(f, "r")
    if fd then
      parts[#parts + 1] = fd:read("*a")
      fd:close()
    end
  end
  local text = table.concat(parts, "\n")
  if text:find("markup.heading.marker", 1, true) then
    return -- 已经带上了（例如插件自己更新过），不重复追加
  end

  local ok_set, err = pcall(vim.treesitter.query.set, "markdown", "highlights", text .. PATTERNS)
  if not ok_set then
    vim.notify("markdown-heading：井号捕获注入失败：" .. tostring(err), vim.log.levels.WARN)
  end
end

return M
