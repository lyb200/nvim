-- <leader>gy 适配层：把当前行 / 选区的远端永久链接复制到剪贴板。
--
-- 原本用 ruifm/gitlinker.nvim：2023-02 停更，且 require plenary.job / plenary.path，
-- 以 VeryLazy 挂启动期会连带加载 5 个 plenary 模块。停更后的维护分支
-- (linrongbin16/gitlinker.nvim) 实测在本机不适用：它用 `ssh -ttG <host>` 解析主机名，
-- 本机 ~/.ssh/config 把 github.com 的 HostName 指向 IP，解析后 host 成了 IP，
-- 默认的 ^github%.com 路由匹配不到，报 "not support"；多 remote 时还会弹选择框。
--
-- 改用 vim-fugitive 内置的 :GBrowse（vim-rhubarb 提供 GitHub handler，两者本来就装、
-- 且 tools.lua 里是 VeryLazy）：
--   :NGBrowse!   复制第 N 行的永久链接（钉到远端已有提交 + #LN）
--   :N,MGBrowse! 复制第 N~M 行范围链接（#LN-LM）
--   :GBrowse     在浏览器打开
-- 与旧版一致：复制到剪贴板并把 URL 显示出来。
local M = {}

local function notify(msg, level)
  vim.notify("Gitlink: " .. msg, level or vim.log.levels.WARN)
end

-- 确保 fugitive / rhubarb 已加载。正常 GUI 下 VeryLazy 早已完成；这里兜底
-- 无 UI 脚本等 VeryLazy 尚未触发的场景，否则会报 no GBrowse handler installed。
local function ensure_loaded()
  local ok, lazy = pcall(require, "lazy")
  if ok then
    pcall(lazy.load, { plugins = { "vim-fugitive", "vim-rhubarb" } })
  end
end

-- 用 `:N,MGBrowse!` 复制 [lstart, lend] 的永久链接。
local function browse(lstart, lend)
  if vim.fn.executable("git") ~= 1 then
    notify("未找到 git 可执行文件", vim.log.levels.ERROR)
    return
  end
  local buf = vim.api.nvim_get_current_buf()
  local file = vim.api.nvim_buf_get_name(buf)
  if file == "" then
    notify("当前 buffer 没有文件名，先保存再复制链接")
    return
  end
  local dir = vim.fn.fnamemodify(file, ":h")
  local name = vim.fn.fnamemodify(file, ":t")

  -- 先确认文件在 git 仓库里；不在仓库与「在仓库但没提交」要分开提示。
  local inside = vim.fn.systemlist({ "git", "-C", dir, "rev-parse", "--is-inside-work-tree" })
  if vim.v.shell_error ~= 0 or inside[1] ~= "true" then
    notify(("'%s' 不在 git 仓库里，无法生成永久链接"):format(name), vim.log.levels.WARN)
    return
  end
  -- fugitive 的链接钉在当前 HEAD 提交上；文件没进 HEAD（未跟踪或只 git add
  -- 未提交）时它照样给链接，点开是 404，先在 HEAD 里核实文件存在。
  vim.fn.systemlist({ "git", "-C", dir, "cat-file", "-e", "HEAD:./" .. name })
  if vim.v.shell_error ~= 0 then
    notify(("'%s' 还没提交到当前分支（HEAD），先提交再复制永久链接"):format(name), vim.log.levels.WARN)
    return
  end
  -- 相对 HEAD 有改动时行号可能偏移（不阻断，只提示）。
  local dirty = vim.fn.systemlist({ "git", "-C", dir, "diff", "--name-only", "HEAD", "--", name })
  if vim.v.shell_error == 0 and #dirty > 0 then
    notify(("'%s' 相对 HEAD 有未提交改动，链接里的行号可能已偏移"):format(name), vim.log.levels.WARN)
  end

  ensure_loaded()
  -- 加 silent：:GBrowse! 会 echo 整条 URL，长 URL 在 GUI 触发「Press ENTER」命中提示；
  -- URL 改由下面的 notify 显示（snacks 通知不占命令行）。
  local ok, err = pcall(vim.cmd, ("silent %d,%dGBrowse!"):format(lstart, lend))
  if not ok then
    -- fugitive 的错误是 Vim(echoerr)，只取 fugitive: 开头那句，别把 traceback 弹给用户
    local msg = tostring(err):gsub("\n", " ")
    notify(msg:match("(fugitive:.-)$") or msg, vim.log.levels.ERROR)
    return
  end
  local url = vim.fn.getreg("+")
  if url ~= "" then
    vim.notify(url, vim.log.levels.INFO)
  end
end

--- 普通模式 <leader>gy：当前行。
function M.copy()
  local line = vim.fn.line(".")
  browse(line, line)
end

--- 可视模式 <leader>gy：选区（<cmd> 映射不传 range，从 '< '> 标记取）。
function M.copy_visual()
  local l1 = vim.fn.getpos("'<")[2]
  local l2 = vim.fn.getpos("'>")[2]
  if l1 == 0 or l2 == 0 then
    local line = vim.fn.line(".")
    browse(line, line)
    return
  end
  browse(math.min(l1, l2), math.max(l1, l2))
end

return M
