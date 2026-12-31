-- 模糊查找适配层（接口与实现分离）
-- 主配置（whichkey_spec.lua / keymaps.lua / workroot.lua / ui.lua）只调用这里
-- 暴露的逻辑动作；切换 NVIM_PICKER 时键位、which-key 描述均不变。
--
-- 已知边界：projects / bookmarks 两个 telescope 扩展在 fzf 后端下仍走 telescope；
-- Windows 上 man_pages（fzf-lua 明确不支持）也回退 telescope（同样按需加载 plenary）。
-- 其余动作在 fzf 后端下不触碰 plenary。
local M = {}
local backend = require("config.picker_backend")

local function ensure(plugin)
  local ok = pcall(require, "lazy")
  if ok then
    require("lazy").load({ plugins = { plugin } })
  end
end

-- 把调用方的语义选项转成 fzf-lua 选项；过滤 telescope 专有字段
local function fzf_opts(action, opts)
  opts = opts or {}
  local o = {}
  if opts.cwd then o.cwd = opts.cwd end
  if opts.cmd then o.cmd = opts.cmd end
  -- 与 telescope vimgrep_arguments 搜索语义对齐：搜隐藏文件但排除 .git / .jj；
  -- fzf-lua 默认 rg_opts 不带 --hidden，切换后端时若不补齐会漏搜隐藏文件。
  if action == "live_grep" and not opts.cmd then
    o.hidden = true
    o.rg_opts = '--column --line-number --no-heading --color=always --smart-case -g "!.git" -g "!.jj"'
  end
  if opts.dropdown then
    o.winopts = { height = 0.45, width = 0.6, preview = { hidden = true } }
  elseif opts.ivy then
    o.winopts = { height = 0.5, width = 0.85 }
  end
  return o
end

local function call_telescope(mod, name, opts)
  ensure("telescope.nvim")
  if mod == "builtin" then
    return require("telescope.builtin")[name](opts)
  end
  return require("telescope").extensions[mod][name](opts)
end

local function call_fzf(name, opts)
  ensure("fzf-lua")
  return require("fzf-lua")[name](fzf_opts(name, opts))
end

-- 1:1 映射表：逻辑动作 -> { telescope, fzf_lua }
local map = {
  find_files                     = { "builtin:find_files",  "files" },
  live_grep                      = { "builtin:live_grep",   "live_grep" },
  buffers                        = { "builtin:buffers",     "buffers" },
  help_tags                      = { "builtin:help_tags",   "helptags" },
  resume                         = { "builtin:resume",      "resume" },
  man_pages                      = { "builtin:man_pages",   "manpages" },
  oldfiles                       = { "builtin:oldfiles",    "oldfiles" },
  registers                      = { "builtin:registers",   "registers" },
  keymaps                        = { "builtin:keymaps",     "keymaps" },
  commands                       = { "builtin:commands",    "commands" },
  treesitter                     = { "builtin:treesitter",  "treesitter" },
  colorscheme                    = { "builtin:colorscheme", "colorschemes" },
  git_status                     = { "builtin:git_status",  "git_status" },
  git_branches                   = { "builtin:git_branches", "git_branches" },
  git_commits                    = { "builtin:git_commits", "git_commits" },
  diagnostics                    = { "builtin:diagnostics", "diagnostics_workspace" },
  lsp_references                 = { "builtin:lsp_references", "lsp_references" },
  lsp_document_symbols           = { "builtin:lsp_document_symbols", "lsp_document_symbols" },
  lsp_dynamic_workspace_symbols  = { "builtin:lsp_dynamic_workspace_symbols", "lsp_live_workspace_symbols" },
}

for action, targets in pairs(map) do
  M[action] = function(opts)
    if backend == "fzf" then
      -- fzf-lua 的 manpages 在 Windows 上不支持（直接提示后不开面板），
      -- 与 projects / vim_bookmarks 相同策略：该动作按需回退 telescope。
      if action == "man_pages" and vim.fn.has("win32") == 1 then
        return call_telescope("builtin", "man_pages", opts or {})
      end
      return call_fzf(targets[2], opts)
    end
    local tel_opts = opts or {}
    if backend == "telescope" then
      -- telescope 的主题语义在这里落地，调用方不直接依赖 telescope.themes
      if opts and opts.dropdown then
        tel_opts = require("telescope.themes").get_dropdown({ previewer = false })
      elseif opts and opts.ivy then
        tel_opts = require("telescope.themes").get_ivy({})
      end
      if opts and opts.cwd then tel_opts.cwd = opts.cwd end
    end
    local mod, name = targets[1]:match("^(.-):(.+)$")
    return call_telescope(mod, name, tel_opts)
  end
end

-- telescope 专有扩展：fzf 后端下按需回退，保证键位不失效
-- 注意：extensions.<扩展名>.<导出名>。projects 扩展来自 project.nvim（ahmedkhalf），
-- 不是 telescope-project.nvim（后者扩展名为 project）。该扩展原本靠 :Telescope 命令的
-- cmd 懒加载；现在直接调 Lua，必须先 ensure 对应插件，否则 require 不到扩展模块。
function M.projects()
  ensure("project.nvim")
  return call_telescope("projects", "projects", {})
end

function M.vim_bookmarks(opts)
  ensure("telescope-vim-bookmarks.nvim")
  return call_telescope("vim_bookmarks", "vim_bookmarks", opts or {
    hide_filename = false, prompt_title = "bookmarks", shorten_path = false,
  })
end

function M.media_files()
  if backend == "fzf" then
    return call_fzf("files", {
      cmd = "rg --files --hidden --glob '*.png' --glob '*.webp' --glob '*.jpg' --glob '*.jpeg'",
    })
  end
  ensure("telescope-media-files.nvim")
  return call_telescope("media_files", "media_files", {})
end

M.backend = backend
return M
