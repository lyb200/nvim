-- 补全后端开关：同时装着 nvim-cmp 和 blink.cmp，用这里决定启用哪一个。
--   "blink" —— blink.cmp（当前默认）。
--   "cmp"   —— nvim-cmp（备用，配置原样保留，一行切回）。
-- 也可以不改文件，用环境变量临时覆盖：
--   $env:NVIM_CMP = "cmp"; nvim-qt
-- 2026-12-24：曾 A/B 固化 cmp，实测仍不快，按用户要求切回 blink。
--
-- 回退到 "cmp" 前必须先补齐插件（2027-01-01 补注）：
--   nvim-cmp 链路共 6 个插件（nvim-cmp 本体 + cmp-nvim-lsp / cmp-buffer /
--   cmp-path / cmp-cmdline / cmp_luasnip），受 plugins/lsp.lua 的 cond 控制，
--   默认（blink）不计入 lazy-lock.json，版本也未固定。:Lazy restore 或新机
--   部署不会安装它们；切到 "cmp" 后先执行一次 :Lazy install（需网络），
--   装齐后再重启。GUI 单实例下环境变量只对新启动的进程生效，须先关光窗口。
--   详见 README「回退 → 切回 nvim-cmp 补全后端（回退链）」。
local default = "blink"

local backend = vim.env.NVIM_CMP
if backend ~= "blink" and backend ~= "cmp" then
  backend = default
end
return backend
