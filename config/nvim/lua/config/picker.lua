-- 模糊查找适配层（接口与实现分离）
-- 主配置（whichkey_spec.lua / keymaps.lua / workroot.lua / ui.lua）只调用这里
-- 暴露的逻辑动作；切换 NVIM_PICKER 时键位、which-key 描述均不变。
--
-- 后端隔离：
--   telescope：默认后端，使用 telescope 及其扩展。
--   fzf：全部走 fzf-lua 原生实现；projects / vim_bookmarks / Windows 上的
--        man_pages 也不再回退 telescope，整条路径不加载 telescope 与 plenary。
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

-- fzf 原生实现：projects（替代 telescope 扩展 projects）。
-- 只读取 project.nvim 自带的历史接口，不加载 telescope / plenary。
local function fzf_projects()
  ensure("project.nvim")
  local history = require("project_nvim.utils.history")
  -- 历史文件由 project.nvim 异步读取；若插件刚加载完尚未读完，这里补一次短等待。
  if history.recent_projects == nil then
    history.read_projects_from_history()
    vim.wait(200, function() return history.recent_projects ~= nil end, 10)
  end
  local projects = history.get_recent_projects()
  ensure("fzf-lua")
  require("fzf-lua").fzf_exec(projects, {
    prompt = "Projects> ",
    actions = {
      ["default"] = function(selected)
        if selected[1] then
          require("project_nvim.project").set_pwd(selected[1], "fzf")
        end
      end,
    },
  })
end

-- fzf 原生实现：vim_bookmarks（替代 telescope-vim-bookmarks 扩展）。
-- 直接遍历 vim-bookmarks 全局书签表，不加载 telescope / plenary。
local function fzf_vim_bookmarks()
  ensure("vim-bookmarks")
  local entries = {}
  for _, file in ipairs(vim.fn["bm#all_files"]()) do
    local path = tostring(file):gsub("\\", "/")
    for _, line in ipairs(vim.fn["bm#all_lines"](file)) do
      local bm = vim.fn["bm#get_bookmark_by_line"](file, line)
      local text = bm.annotation ~= "" and ("Annotation: " .. bm.annotation)
        or (bm.content ~= "" and bm.content or "(empty line)")
      text = text:gsub("[\r\n]+", " ")
      entries[#entries + 1] = ("%s:%d:%s"):format(path, tonumber(line), text)
    end
  end
  if #entries == 0 then
    vim.notify("No bookmarks!", vim.log.levels.INFO)
    return
  end
  ensure("fzf-lua")
  local actions = require("fzf-lua.actions")
  require("fzf-lua").fzf_exec(entries, {
    prompt = "Bookmarks> ",
    previewer = "builtin",
    actions = {
      ["default"] = actions.file_edit_or_qf,
    },
  })
end

-- Windows 上 fzf-lua 的 manpages 会直接拒绝（"man is not supported on Windows."），
-- 且 Windows 通常没有 man/apropos。这里用 fzf_exec 开空面板并给出提示，
-- 与 telescope 侧的空结果语义一致，同时保持 fzf 路径不触碰 plenary。
local function fzf_man_pages(opts)
  ensure("fzf-lua")
  local fzf = require("fzf-lua")
  if vim.fn.has("win32") == 1 then
    local o = fzf_opts("man_pages", opts)
    o.prompt = "Man Pages> "
    o.fzf_opts = { ["--header"] = "man/apropos not available on Windows: no man pages" }
    return fzf.fzf_exec({}, o)
  end
  return fzf.manpages(fzf_opts("man_pages", opts))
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
      if action == "man_pages" then
        return fzf_man_pages(opts)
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

-- telescope 专属扩展：fzf 后端改为原生实现，不再回退 telescope。
-- 注意：extensions.<扩展名>.<导出名>。projects 扩展来自 project.nvim（ahmedkhalf），
-- 不是 telescope-project.nvim（后者扩展名为 project）。该扩展原本靠 :Telescope 命令的
-- cmd 懒加载；现在直接调 Lua，必须先 ensure 对应插件，否则 require 不到扩展模块。
function M.projects()
  if backend == "fzf" then
    return fzf_projects()
  end
  ensure("project.nvim")
  ensure("telescope.nvim")
  -- 2027-01-01（WorkBuddy）：projects 扩展原在 project.nvim 的 VeryLazy 配置里
  -- load_extension，会把 telescope + plenary 拉进启动期；改为首次调用时按需加载。
  pcall(require("telescope").load_extension, "projects")
  return call_telescope("projects", "projects", {})
end

function M.vim_bookmarks(opts)
  if backend == "fzf" then
    return fzf_vim_bookmarks()
  end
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
