-- =====================================================================
-- Neovide 中文输入法预编辑（inline preedit）
--
-- 背景：新版 Neovide 默认不渲染内联 preedit，打字时看不到正在打的拼音，
-- 只弹候选浮窗；本插件把 Neovide 的 preedit_handler / commit_handler 接上，
-- 把拼音内联显示在光标处。
--
-- 版本要求：Neovide ≥ 0.16.0、Neovim ≥ 0.12.0-dev-1724（本机 0.17.7 / 0.12.6 满足）。
-- 只在 Neovide 下启用；nvim-qt 走 Qt 原生预编辑，不经过这套 API。
-- 插件自带 plugin/neov-ime.lua：检测到 g:neovide==true 后自动 require("neov-ime").setup()。
-- =====================================================================
return {
  {
    "sevenc-nanashi/neov-ime.nvim",
    cond = function()
      return vim.g.neovide ~= nil
    end,
  },
}
