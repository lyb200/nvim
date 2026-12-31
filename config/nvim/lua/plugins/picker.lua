return {
  ---------------------------------------------------------------------
  -- plenary.nvim：上游 README 已声明不再活跃维护，关键修复只到 2026-06-30。
  -- 本配置有 9+ 插件强依赖（telescope v0.2.2 核心仍 require plenary.*），
  -- 因此不能移除，只能钉在最后一个上游提交，避免未来 :Lazy update 漂移。
  -- 主链路的收敛方向是 config/picker_backend.lua + fzf-lua 并行 A/B。
  ---------------------------------------------------------------------
  {
    "nvim-lua/plenary.nvim",
    commit = "74b06c6c75e4eeb3108ec01852001636d85a932b",
  },

  ---------------------------------------------------------------------
  -- fzf-lua：并行备选实现。不依赖 plenary.nvim；用 NVIM_PICKER=fzf 启用。
  -- keys = {}：不注册任何自有快捷键，所有入口由 which-key 统一表驱动，
  -- 保证与 telescope 后端键位、描述完全一致。
  ---------------------------------------------------------------------
  {
    "ibhagwan/fzf-lua",
    -- 与 telescope 同在锁文件中、同为 cmd 懒加载；运行时只由 config/picker.lua
    -- 按 NVIM_PICKER 载入其中一个，故两套命令共存也不会产生键位冲突。
    cmd = "FzfLua",
    keys = {},
    dependencies = { "nvim-tree/nvim-web-devicons" },
    config = function()
      local actions = require("fzf-lua.actions")
      require("fzf-lua").setup({
        winopts = { height = 0.55, width = 0.75 },
        globals = {
          actions = {
            -- 与 telescope.setup 的 <C-q> 发送到 quickfix 保持一致
            files = { ["ctrl-q"] = actions.file_sel_to_qf },
            buffers = { ["ctrl-q"] = actions.buf_sel_to_qf },
          },
        },
      })
    end,
  },
}
