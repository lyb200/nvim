-- 空闲预热：把首次进命令行（按 `:`、Ctrl+P 翻历史）才懒加载的补全引擎，
-- 挪到启动后的空闲期提前加载，避免首次交互时撞上插件加载停顿。
--
-- 背景（见工作记录 18:50 / 19:45 条）：
--   - blink.cmp 原本 event = { InsertEnter, CmdlineEnter }，首次按 `:` 才 lazy.load，
--     连同 LuaSnip / vscode snippets 约 265ms。
--   - 打开有 LSP attach 的文件时，blink 会在 marksman/lua_ls 的 before_init 回调里
--     被顺带 lazy.load（见 plugins/lsp.lua 的 merge_completion_capabilities），那种场景
--     首次按 `:` 时它其实已就位；本预热只兜底「无 LSP、空 buffer」这类没被顺带拉载的场景。
--   - fold 树 / TS parse / 正则扫描的预热历史已现场或 headless 证伪，不在本模块处理；
--     前端 Neovide 字形/布局/grid 冷缓存由 GUI 自绘，内核 Lua 层无公开钩子，预热不到。
--
-- 全部 pcall 包裹：哪一项预热失败只静默跳过，不打断启动、不弹告警。
local M = {}

function M.setup()
  -- lazy.setup 已在 init.lua 的 config.lazy 阶段完成，VeryLazy 随即触发；
  -- 这里不挂 VeryLazy autocmd（autocmds 在 lazy 之后才注册，钩子可能已错过），
  -- 直接 defer_fn 到启动后空闲期执行。
  vim.defer_fn(function()
    pcall(function()
      if require("config.cmp_backend") ~= "blink" then
        return
      end
      require("lazy").load({ plugins = { "blink.cmp" } })
    end)
  end, 200)
end

return M
