-- lazy.nvim 引导：仅当缺失时才 clone（已由安装脚本预置到 D:\neovim\data\nvim-data\lazy）
local lazypath = vim.fn.stdpath("data") .. "/lazy/lazy.nvim"
if not (vim.uv or vim.loop).fs_stat(lazypath) then
  vim.fn.system({
    "git", "clone", "--filter=blob:none", "--branch=stable",
    "https://github.com/folke/lazy.nvim.git", lazypath,
  })
end
vim.opt.rtp:prepend(lazypath)

require("lazy").setup({
  spec = {
    { import = "plugins" },
  },
  defaults = {
    lazy = false,        -- 默认全量加载，个别插件在各自 spec 里指定 event/cmd/ft
    version = false,     -- 跟最新提交，不锁 tag
  },
  install = {
    colorscheme = { "deus" },
  },
  checker = { enabled = false },
  -- 关掉「每次启动扫描插件目录看有没有被外部改动」。实测省 20 ms 左右；
  -- 代价是你在外部手动 git pull 插件后，本会话不会自动感知，重开一次即可。
  change_detection = { enabled = false, notify = false },
  ui = { border = "rounded" },
  -- 没有任何插件需要 luarocks。开着它 checkhealth 会一直报
  -- 「hererocks/bin/luarocks not installed」，关掉省得每次自己吓自己。
  rocks = { enabled = false },
  performance = {
    cache = { enabled = true },
    rtp = {
      -- 不在启动时重算 runtimepath（lazy 默认会 reset 一遍，75 个插件目录的
      -- 重扫在 Windows 上约 15~25 ms）。改成 false 后 lazy 只做增量 prepend。
      reset = false,
      disabled_plugins = {
        -- 2026-12-30：修正 "tar" 命名错误（实际文件为 tarPlugin.vim，按去扩展名
        -- 匹配，"tar" 匹配不到，导致 tarPlugin 一直被加载）。并补充配置中从未引用、
        -- 与本清单既有意图一致的未用内置命令提供插件（:Tar/:Dir/:Man/:Net/:writespellfile）。
        -- 2026-12-30：已装 vim-matchup（BufReadPost 加载，接管 % 配对），
        -- 内置 matchit.vim 多余；禁用后 runtime/plugin/matchit.vim 不再 packadd，
        -- 省去 opt/matchit 与 plugin/matchit 两处 sourcing（约 2~4 ms）。
        "gzip", "tarPlugin", "zip", "tohtml", "tutor", "netrwPlugin", "rplugin", "osc52",
        "dir", "man", "net", "spellfile", "matchit",
      },
    },
  },
})

-- 2026-12-30：lazy.nvim 的 VeryLazy 挂在 UIEnter 之后，headless 无 UIEnter，
-- 导致 persisted 等 VeryLazy 插件在脚本化场景不加载（会话钩子缺失）。
-- 仅在无 UI 附着的 VimEnter 后补发 User VeryLazy；GUI 下 nvim_list_uis() 非空，
-- 完全沿用 lazy.nvim 自己的 UIEnter 触发路径，不改变首屏时序。
vim.api.nvim_create_autocmd("VimEnter", {
  once = true,
  callback = function()
    vim.schedule(function()
      if vim.g.did_very_lazy or #vim.api.nvim_list_uis() > 0 then
        return
      end
      vim.g.did_very_lazy = true
      require("lazy.core.util").track({ event = "VeryLazy" })
      vim.api.nvim_exec_autocmds("User", { pattern = "VeryLazy", modeline = false })
      require("lazy.core.util").track()
    end)
  end,
})