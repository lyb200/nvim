-- =====================================================================
-- Neovide 中文输入法预编辑（inline preedit）
--
-- 背景：新版 Neovide 默认不渲染内联 preedit，打字时看不到正在打的拼音，
-- 只弹候选浮窗；本插件把 Neovide 的 preedit_handler / commit_handler 接上，
-- 把拼音内联显示在光标处。
--
-- 版本要求：Neovide ≥ 0.16.0、Neovim ≥ 0.12.0-dev-1724（本机 0.17.7 / 0.13.0 满足）。
-- 只在 Neovide 下启用；nvim-qt 走 Qt 原生预编辑，不经过这套 API。
-- 插件自带 plugin/neov-ime.lua：检测到 g:neovide==true 后自动 require("neov-ime").setup()。
-- =====================================================================
return {
  {
    "sevenc-nanashi/neov-ime.nvim",
    -- 2027-01-01（WorkBuddy）：锁外插件，显式固定 commit。
    -- cond 只在 Neovide 下为真，lazy 写锁文件时无界面会话不收录，故它不出现
    -- 在 lazy-lock.json；若无界面会话执行 :Lazy restore/新机部署都不会安装它。
    -- 归档副本（含 .git）：state/vendor/neov-ime.nvim/d4e0304/neov-ime.nvim
    -- 升级：改下面的 commit → Neovide 里 :Lazy update → 跑 scripts/upgrade-check.ps1。
    commit = "d4e030486d446419d836b1daa954cd1fbcb6a75e",
    cond = function()
      return vim.g.neovide ~= nil
    end,
  },
}
