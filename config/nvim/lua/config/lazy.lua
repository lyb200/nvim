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
        "gzip", "tar", "zip", "tohtml", "tutor", "netrwPlugin", "rplugin", "osc52",
      },
    },
  },
})