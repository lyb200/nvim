-- 补全后端开关：同时装着 nvim-cmp 和 blink.cmp，用这里决定启用哪一个。
--   "blink" —— blink.cmp（当前默认）。
--   "cmp"   —— nvim-cmp（备用，配置原样保留，一行切回）。
-- 也可以不改文件，用环境变量临时覆盖：
--   $env:NVIM_CMP = "cmp"; nvim-qt
-- 2026-12-24：曾 A/B 固化 cmp，实测仍不快，按用户要求切回 blink。
local default = "blink"

local backend = vim.env.NVIM_CMP
if backend ~= "blink" and backend ~= "cmp" then
  backend = default
end
return backend
