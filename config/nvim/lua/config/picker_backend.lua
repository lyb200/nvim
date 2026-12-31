-- 模糊查找后端开关（与 config/cmp_backend.lua 同风格：主配置只认后端标识）
--   "telescope" —— 当前默认；核心 picker 仍依赖已停止维护的 plenary.nvim。
--   "fzf"       —— ibhagwan/fzf-lua 并行备选，核心 picker 不依赖 plenary.nvim。
-- 临时切换（不改文件）：
--   $env:NVIM_PICKER = "fzf"; & "D:\neovim\launchers\neovide.cmd"
-- 所有 <leader>f* / <C-p> / <F4> / <F6> / 首页 f,t 的键位与 which-key 描述
-- 由 config/picker.lua 统一适配，两种后端完全一致。
local default = "telescope"

local backend = vim.env.NVIM_PICKER
if backend ~= "telescope" and backend ~= "fzf" then
  backend = default
end
return backend
