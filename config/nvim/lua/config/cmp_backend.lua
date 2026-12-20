-- 补全后端开关：同时装着 nvim-cmp 和 blink.cmp，用这里决定启用哪一个。
--   "blink" —— blink.cmp（当前默认，试用中）
--   "cmp"   —— nvim-cmp（原来的配置，一行改回来即可，什么都没删）
-- 也可以不改文件，用环境变量临时覆盖：
--   $env:NVIM_CMP = "cmp"; nvim-qt
local default = "blink"

local backend = vim.env.NVIM_CMP
if backend ~= "blink" and backend ~= "cmp" then
  backend = default
end
return backend