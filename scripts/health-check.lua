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
--     (Mermaid)、Missing Treesitter languages / Image rendering in docs：均为
--     snacks.image 的 PDF/LaTeX/图片渲染依赖，本配置已显式 image.enabled=false，
--     这些缺失不产生实际功能影响。
--   - mason / luasnip 的「X: not available」可选语言工具链、vim.lsp「Unknown
--     filetype '...'」、Win32-OpenSSH ControlMaster、mini.icons 未装、
--     Snacks.picker 未启用：配置固有或平台限制，均不影响判定。
--     历史 site/pack/packer 残留已于 2027-01-01 15:56 移入 state\backup\
--     20270101-1556\packer-retire\，故不再列入白名单（目录重现时应报警）。
--   - cinnamon「'wrap' is enabled」与动画冲突提示：用户日常编辑依赖 wrap，
--     属已知无害项（2027-01-01 用户确认）。
-- 已知项过滤范围（2027-01-01 15:16 引入、15:56 收紧）：
--   - known_pat 同时作用于 ERROR 与 WARNING 两级，命中项归入「known items」
--     并按原级别标 [E] / [W]，不计 FAIL；模式一律贴近真实整句、避免宽泛子串
--     误吞未来真正的故障（用户 15:55 复核意见）。
--   - 主动关闭模块产生的「setup {disabled}」属 INFO 而非警告，剥离至 INFO 区
--     标 [I]，让 WARN 区只保留需要留意的项（如 vim.F.if_nil 0.15 移除跟踪）。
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

-- 已知环境/配置项过滤（理由见文件头注释）
-- 模式一律纯文本匹配（不解释 Lua pattern 特殊字符，免得 "-"/"(" 等真实
-- 句子字符被误当量词）；末尾 "$" 表示行尾锚定，单独按后缀比较实现。
-- 模式贴近真实整句，避免宽泛子串放过未来真实故障。
local known_pat = {
  -- 环境类（headless / GUI 前端无终端，探针必然失败）
  "Locale does not support UTF-8",
  "Graphics protocol: not supported by this terminal",
  "your terminal does not support the kitty graphics protocol",
  "infocmp",
  "Failed to run: npm info neovim --json",
  "unable to get pypi response",  -- PyPI 网络探针偶发 502，同 npm 探针
  "Could not contact PyPI",
  "None of the tools found: 'kitty', 'wezterm', 'ghostty'",
  "Tool not found: 'gs'",
  "None of the tools found: 'tectonic', 'pdflatex'",
  "Tool not found: 'mmdc'",
  -- snacks.image 已显式关闭，以下渲染依赖缺失无功能影响
  "Missing Treesitter languages:",
  "Image rendering in docs with missing treesitter parsers won't work",
  "`gs` is required to render PDF files",
  "`tectonic` or `pdflatex` is required to render LaTeX math expressions",
  "`mmdc` is required to render Mermaid diagrams",
  -- C 档：配置固有 / 功能未启用，不影响判定（2027-01-01 用户确认）
  "Win32-OpenSSH lacks ControlMaster",
  ": not available$",             -- mason/luasnip 可选语言工具链未装（锚定行尾，防误吞）
  "Unknown filetype '",           -- vim.lsp 对 mdx/yaml.docker-compose 等的外观性提示
  "|mini.icons| is not installed",
  "`vim.ui.select` for `Snacks.picker` is not enabled",
  -- A2：cinnamon wrap 与动画冲突提示，日常依赖 wrap，已知无害（2027-01-01 用户确认）
  "'wrap' is enabled",
}
local function is_known(s)
  for _, pat in ipairs(known_pat) do
    local anchor = pat:sub(-1) == "$"
    local needle = anchor and pat:sub(1, -2) or pat
    if anchor then
      if s:sub(-#needle) == needle then
        -- ": not available" 只认「单 token 工具名」前缀：既能容纳新语言工具，
        -- 又不会把「server foo: not available」这类真故障一并放过（2027-01-01 豆包）
        if needle == ": not available" then
          local head = s:sub(1, #s - #needle)
          if head:match("^%s*%-?%s*WARNING%s+[%w%._%-%+]+%s*$") then return true end
        else
          return true
        end
      end
    elseif s:find(needle, 1, true) then
      return true
    end
  end
  return false
end
-- INFO：主动关闭某模块产生的 "setup {disabled}" 信息行，不是警告
local function is_info(s)
  return s:find("WARNING setup {disabled}", 1, true) ~= nil
end
local real_errors, kerrs = {}, {}
for _, e in ipairs(errors) do
  if is_known(e) then kerrs[#kerrs + 1] = e else real_errors[#real_errors + 1] = e end
end
-- WARN 先剥离 INFO，再过白名单：已知归入 known，剩余留在 WARN 区
local real_warns, kwarns, infos = {}, {}, {}
for _, w in ipairs(warns) do
  if is_info(w) then infos[#infos + 1] = w
  elseif is_known(w) then kwarns[#kwarns + 1] = w
  else real_warns[#real_warns + 1] = w end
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
  -- 打印前去掉行首 "- " 与级别词：调用方已用 [E]/[W]/[I] 标注级别，原文再重复
  -- 一次是噪声；顺带把剥离 emoji 留下的连续空白压成单个空格（2027-01-01 豆包）
  -- Lua pattern 没有 "|" 交替，级别词用 %u+ 匹配全大写单词（WARNING / ERROR）
  a = a:gsub("^%s*%-%s*", ""):gsub("^%u+%s+", "")
  a = a:gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", "")
  return a
end
for _, s in ipairs(order) do print("  " .. s) end
for _, m in ipairs(missing) do print("  MISSING: " .. show(m)) end
print(("warnings (non-known): %d, info: %d, known items: %d (%d ERROR / %d WARNING), unexpected errors: %d")
  :format(#real_warns, #infos, #kerrs + #kwarns, #kerrs, #kwarns, #real_errors))
if #real_warns > 0 then
  print("-- WARN (non-known) --")
  for _, w in ipairs(real_warns) do print("  [W] " .. show(w:gsub("^%s+", ""))) end
end
if #infos > 0 then
  print("-- INFO (disabled modules, not warnings) --")
  for _, i in ipairs(infos) do print("  [I] " .. show(i:gsub("^%s+", ""))) end
end
if #kerrs + #kwarns > 0 then
  print("-- known items (not failures) --")
  for _, k in ipairs(kerrs) do print("  [E] " .. show(k:gsub("^%s+", ""))) end
  for _, k in ipairs(kwarns) do print("  [W] " .. show(k:gsub("^%s+", ""))) end
end
if #real_errors > 0 then
  print("-- UNEXPECTED ERROR --")
  for _, e in ipairs(real_errors) do print("  [E] " .. show(e:gsub("^%s+", ""))) end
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
