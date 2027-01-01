-- =====================================================================
-- 完整健康检查脚本（headless，只读诊断）
-- 背景（2027-01-01 查明，作者：WorkBuddy）：
--   :checkhealth 不带参数只跑 runtimepath 上「已挂载」的模块。懒加载插件的
--   目录要等插件加载后才挂进 rtp，其 health 模块更不会被自动点名——默认输出
--   因此只有内核 5 段（deprecated/health/lsp/pack/provider…），「内容不全」。
-- 本脚本做法：
--   1) 从 data/nvim-data/lazy/*/lua/**/health.lua 动态派生全部插件健康模块名
--      （不硬编码，插件增删自动跟随，吸取 install-plugins 名单腐烂的教训）；
--   2) :Lazy! load all 把全部插件挂上 rtp（XDG_STATE 指临时目录，不碰 last.vim）；
--   3) 钩住 vim.api.nvim_echo 捕获「checks done」完成信号（runtime lua/vim/
--      health.lua:394 进度经 nvim_echo 输出，:489/:553 发 checking %s 与
--      checks done），点名跑「内核段 + 全部插件段」；
--   4) 信号到达后渲染再静默 3 秒才收工；完整报告写 state/health/last-report.txt，
--      stdout 打纯 ASCII 摘要（避免 GBK 控制台下 emoji/中文变乱码）。
--   5) 信号兜底（2027-01-01 豆包补，WorkBuddy 复核头部说明并实测）：完成信号依赖文案
--      字符串，将来内核改写就失效。故未捕获信号时不直接 FAIL，而走「内容完整性」
--      兜底——末段进度 100% 出现且渲染静默 15 秒即停止空等，最终按「段数全齐 +
--      无模块缺失 + 无计划外 ERROR」判定；摘要里明写
--      「TIMEOUT, judged by content completeness」，不冒充捕获到信号。
--      既无完成信号也无 100% 进度提示时，空等至 300 秒硬上限后 FAIL。
-- 完成判定演变（2027-01-01）：初版用「行数 6 秒不变」判完成——checkhealth 的
-- 渲染并非均匀进行，实测存在约 50 秒零增长空档（行数先到 3145 即只有 6 个段头，
-- ~56 秒才补齐 3861 行），稳定窗正好卡在空档里就提前收工，报告截断成 3/19 段
-- FAIL（用户连跑 4 次复现）。故改为「checks done 钩子信号 + 3 秒渲染静默」主路径，
-- 配以上述内容完整性兜底，不再单纯凭静默猜完成。
-- 退出码：0 = 段数全齐、无模块缺失与计划外 ERROR（主信号或内容完整性兜底）；
--         1 = 模块缺失 / 渲染超时（无任何完成提示）/ 计划外 ERROR。
-- 已知非缺陷项（不算计划外、不算 FAIL）：
--   环境类（headless / GUI 前端无终端，探针必然失败）：
--   - vim.health「Locale does not support UTF-8」：Windows 中文系统 GB 代码页
--     固有提示，Neovide GUI 渲染不走控制台代码页，实际显示正常。
--   - 「Graphics protocol」「kitty graphics protocol」「infocmp」：终端探针。
--   可选外部工具类（本机未装且不使用对应功能，2027-01-01 逐一核对）：
--   - 「npm info neovim」：node provider 探针，本配置无 node 脚本宿主需求
--     （markdown-preview 用自带 exe，不经 node）。
--   - kitty/wezterm/ghostty、「gs」(Ghostscript)、tectonic/pdflatex、mmdc
--     (Mermaid)：均为 snacks.image 的 PDF/LaTeX/图片渲染依赖，本机不用该功能。
-- 用法（由 scripts/health-check.ps1 包装，也可手动）：
--   nvim --headless -u <config>/init.lua -c "luafile <this file>"
-- =====================================================================

local function project_root()
  -- 由 nvim 可执行路径反推工程根：D:/neovim/bin/nvim.exe → D:/neovim
  local p = (vim.v.progpath or ""):gsub("\\", "/")
  local root = p:match("^(.+)/bin/nvim%.exe$") or p:match("^(.+)/bin/nvim$")
  return root or "D:/neovim"
end

local function ascii(s)
  -- 剥离非 ASCII（emoji 等），GBK 控制台下打印不乱码；摘要只走 ASCII
  return (s:gsub("[^\x20-\x7e]", ""))
end

local root = project_root()
local lazy_dir = root .. "/data/nvim-data/lazy"

-- 1) 从磁盘派生插件健康模块名（lua/<a>/health.lua → a；lua/<a>/<b>/health.lua → a.b）
local names, name_src = {}, {}
for _, pat in ipairs({
  lazy_dir .. "/*/lua/*/health.lua",
  lazy_dir .. "/*/lua/*/*/health.lua",
  lazy_dir .. "/*/lua/*/*/*/health.lua",
}) do
  for _, f in ipairs(vim.fn.glob(pat, true, true)) do
    local rel = f:gsub("\\", "/"):match("/lua/(.+)/health%.lua$")
    if rel and not rel:find("/health/") then
      local name = rel:gsub("/", ".")
      if not name_src[name] then
        name_src[name] = f
        names[#names + 1] = name
      end
    end
  end
end
table.sort(names)

-- 内核段（0.13 在运行的固定集；vim.loader 无 healthcheck 模块，0.13 下点名
-- 会报「No healthcheck found」，故不列入）
local core = { "vim.deprecated", "vim.health", "vim.lsp", "vim.provider", "vim.treesitter" }
local all = {}
for _, n in ipairs(core) do all[#all + 1] = n end
for _, n in ipairs(names) do all[#all + 1] = n end
print(("health modules: %d core + %d plugin = %d"):format(#core, #names, #all))
for _, n in ipairs(names) do print("  plugin: " .. n) end

-- 2) 全量加载（挂 rtp）后点名跑
vim.cmd("Lazy! load all")
local loaded_n = 0
for _, p in pairs(require("lazy.core.config").plugins) do
  if p._.loaded then loaded_n = loaded_n + 1 end
end
print(("lazy loaded: %d plugins"):format(loaded_n))
-- 2.5) 钩住 nvim_echo 捕获完成信号。checkhealth 的进度行（checking %s /
--      checks done，health.lua:489/:553）走 nvim_echo 通道，headless 下同时
--      落到 stderr；完成判定以钩子为准，stderr 只留作诊断（ps1 落盘）。
local echo_done, echo_hint = false, false
local real_echo = vim.api.nvim_echo
vim.api.nvim_echo = function(chunks, hist, opts)
  local s = ""
  -- chunks 可能为 nil（别的通知路径），兜底成空表，免得钩子抛错把整轮检查带崩
  for _, c in ipairs(chunks or {}) do s = s .. tostring(c[1]) end
  if s:find("checks done", 1, true) then echo_done = true
  elseif s:find("100%", 1, true) and s:find("checking", 1, true) then echo_hint = true end
  return real_echo(chunks, hist, opts)
end
vim.cmd("checkhealth " .. table.concat(all, " "))

-- 3) 等完成信号 + 渲染静默：信号（checks done）到达后，渲染再静默 3 秒才收工；
--    不再凭「行数不变」单独判完成（渲染长空档会误判，见文件头）。300 秒无信号
--    且段数不齐按渲染不完整 FAIL；段数齐全则按内容兜底 PASS 并明示信号未捕获。
local buf = vim.api.nvim_get_current_buf()
local signal_at, last, stable_at = nil, -1, nil
local deadline = vim.uv.now() + 300000
while vim.uv.now() < deadline do
  vim.wait(300)
  if echo_done and not signal_at then signal_at = vim.uv.now() end
  local n = vim.api.nvim_buf_line_count(buf)
  local stable = (n == last)
  if stable then stable_at = stable_at or vim.uv.now() else last, stable_at = n, nil end
  if signal_at then
    if vim.uv.now() - signal_at >= 3000 and stable
      and vim.uv.now() - stable_at >= 3000 then break end
  elseif echo_hint and stable and vim.uv.now() - stable_at >= 15000 then
    -- 没拿到 checks done（例如内核换了文案）：末段 100% 已开始且渲染静默 15 秒，
    -- 不再干等满 300 秒；收工与否交给下面「段数齐全」的内容兜底判定
    break
  end
end
local timed_out = signal_at == nil

-- 4) 解析汇总（buffer 是 UTF-8 + emoji，统一转 ASCII 后按英文关键词分类）
local raw = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
local missing, errors, warns, order, seen = {}, {}, {}, {}, {}
for _, l in ipairs(raw) do
  local al = ascii(l)
  -- 模块缺失只认 ERROR 级；telescope 段「Extension: x — No healthcheck
  -- provided」等信息行以「- 」开头，不属缺失
  if (al:find("No healthcheck found") or al:find("Cannot find module"))
    and al:find("ERROR") then missing[#missing + 1] = al end
  if al:find("%f[%a]ERROR%f[%A]") then errors[#errors + 1] = al end
  if al:find("%f[%a]WARNING%f[%A]") then warns[#warns + 1] = al end
  local sec = l:match("^(%S+):%s+%d*%s*[✅⚠❌]")
  if sec and not seen[sec] then seen[sec] = true; order[#order + 1] = sec end
end

-- 已知环境项过滤（理由见文件头注释）
local known_pat = {
  "Locale does not support",
  "Graphics protocol",
  "kitty graphics protocol",
  "infocmp",
  "npm info neovim",
  "'kitty', 'wezterm', 'ghostty'",
  "Tool not found: 'gs'",
  "'tectonic', 'pdflatex'",
  "Tool not found: 'mmdc'",
}
local function is_known(s)
  for _, pat in ipairs(known_pat) do
    if s:find(pat) then return true end
  end
  return false
end
local real_errors, kerrs = {}, {}
for _, e in ipairs(errors) do
  if is_known(e) then kerrs[#kerrs + 1] = e else real_errors[#real_errors + 1] = e end
end

-- 报告落盘（state/health/，git 忽略，留本机对比用）
pcall(vim.fn.mkdir, root .. "/state/health", "p")
local f = io.open(root .. "/state/health/last-report.txt", "w")
if f then
  f:write(table.concat(raw, "\n"))
  f:close()
end

print(("report lines: %d -> state/health/last-report.txt"):format(#raw))
-- 内容兜底：信号没捕获到时，只有「19 段全齐 + 无模块缺失」才算内容完整
local content_ok = (#order >= #all and #missing == 0)
print(("completion signal: %s"):format(
  (not timed_out and "checks done (hooked)")
  or (content_ok and "TIMEOUT, judged by content completeness")
  or "TIMEOUT (not captured)"))
print(("sections found: %d/%d"):format(#order, #all))
-- 摘要展示用：剥掉非 ASCII 后若整行为空（纯中文/emoji 行），给占位提示而非空白
local function show(l)
  local a = ascii(l)
  if a:match("^%s*$") and #l > 0 then return "(non-ASCII line, see report file)" end
  return a
end
for _, s in ipairs(order) do print("  " .. s) end
for _, m in ipairs(missing) do print("  MISSING: " .. show(m)) end
print(("warnings: %d, known-env errors: %d, unexpected errors: %d"):format(#warns, #kerrs, #real_errors))
if #warns > 0 then
  print("-- WARN --")
  for _, w in ipairs(warns) do print("  " .. show(w:gsub("^%s+", ""))) end
end
if #kerrs > 0 then
  print("-- known env items (not failures) --")
  for _, k in ipairs(kerrs) do print("  " .. show(k:gsub("^%s+", ""))) end
end
if #real_errors > 0 then
  print("-- UNEXPECTED ERROR --")
  for _, e in ipairs(real_errors) do print("  " .. show(e:gsub("^%s+", ""))) end
end

if (timed_out and not content_ok) or #missing > 0 or #order < #all then
  print("RESULT: FAIL (render incomplete or modules missing)")
  vim.cmd("cq!")
elseif #real_errors > 0 then
  print("RESULT: FAIL (unexpected errors)")
  vim.cmd("cq!")
else
  if timed_out then
    print("NOTE: completion signal not captured (nvim wording changed?)")
    print("NOTE: verdict by content completeness -- all sections rendered")
  end
  print("RESULT: PASS")
  vim.cmd("qa!")
end
