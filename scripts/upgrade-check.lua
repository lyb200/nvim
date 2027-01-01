-- =====================================================================
-- 升级后一键核验脚本（headless），由 scripts/upgrade-check.ps1 包装调用。
-- 用途：Neovim 内核或插件升级/更新后，快速判断“是否可以收工”：
--   1) 内核版本下限（配置基线 0.13.0）；
--   2) 启动期 vim.deprecate 弃用提示（ps1 用 --cmd 预装钩子写 _G.__UC_DEPR）：
--      来自本配置 → FAIL；仅来自第三方插件 → WARN（提示跟插件更新）；
--   3) lazy-lock.json 与各插件目录 git HEAD 一致，且无未登记目录
--      （例外：cmp 回退链 6 个 + 锁外 neov-ime.nvim，共 7 个）；
--   4) 固定版本断言：blink.cmp、markdown-preview.nvim 的期望 tag 从
--      state/vendor/manifest.json 登记 version 读取（2027-01-01 起单一来源，
--      升级只改 spec + manifest，不必改本脚本）；neov-ime.nvim d4e0304
--      （spec 声明与已装 HEAD 同时核对）；
--   5) state/vendor/manifest.json 登记的非 git 二进制产物：运行期与归档副本
--      均存在且 SHA-256 一致；
--   6) treesitter 解析器：plugins/treesitter.lua 的 ensure 清单全部可找到；
--   7) picker 双后端与 cmp 回退链快速验证（模块加载、环境变量切换、目录齐备）。
-- 退出码：0 = 全部 PASS（允许 SKIP）；1 = 存在 FAIL。
-- 只读检查，不改配置与文档；XDG_STATE 由 ps1 指向临时目录并在结束后删除，
-- 不会碰用户会话 last.vim。
-- =====================================================================

local config_dir = vim.fn.stdpath("config") -- D:/neovim/config/nvim
local proj = vim.fn.fnamemodify(config_dir, ":h:h") -- D:/neovim
local lazy_dir = proj .. "/data/nvim-data/lazy"

local results = {}
local function add(name, status, detail)
  results[#results + 1] = { name = name, status = status, detail = detail or "" }
end
local function pass(name, detail) add(name, "PASS", detail) end
local function warn(name, detail) add(name, "WARN", detail) end
local function fail(name, detail) add(name, "FAIL", detail) end
local function skip(name, detail) add(name, "SKIP", detail) end

local function read_file(path)
  local f = io.open(path, "r")
  if not f then
    return nil
  end
  local s = f:read("*a")
  f:close()
  return s
end

local function is_dir(path)
  return vim.fn.isdirectory(path) == 1
end

-- 二进制安全 SHA-256（uv 原始读；readfile('b') 会吞换行导致哈希不符）
local function file_sha256(path)
  local fh = vim.uv.fs_open(path, "r", 438)
  if not fh then
    return nil
  end
  local chunks = {}
  while true do
    local chunk = vim.uv.fs_read(fh, 1024 * 1024)
    if not chunk or #chunk == 0 then
      break
    end
    chunks[#chunks + 1] = chunk
  end
  vim.uv.fs_close(fh)
  return vim.fn.sha256(#chunks > 0 and table.concat(chunks) or "")
end

local function git(dir, args, timeout)
  if vim.fn.executable("git") ~= 1 then
    return nil, "git not found"
  end
  local cmd = { "git", "-C", dir }
  for _, a in ipairs(args) do
    cmd[#cmd + 1] = a
  end
  local ok, proc = pcall(vim.system, cmd, { text = true }, nil)
  if not ok then
    return nil, tostring(proc)
  end
  local res = proc:wait(timeout or 4000)
  if res.code ~= 0 then
    return nil, vim.trim(((res.stderr or ""):gsub("\r?\n", " ")))
  end
  return vim.trim(res.stdout or "")
end

vim.defer_fn(function()
  ---------------------------------------------------------------------
  -- 1) 内核版本下限
  ---------------------------------------------------------------------
  local v = vim.version()
  local vstr = string.format("%d.%d.%d", v.major, v.minor, v.patch)
  local ver_ok = (v.major > 0) or (v.minor > 13) or (v.minor == 13 and v.patch >= 0)
  if ver_ok then
    pass("nvim >= 0.13.0", vstr)
  else
    fail("nvim >= 0.13.0", "current " .. vstr)
  end

  ---------------------------------------------------------------------
  -- 2) 启动期弃用提示：来自配置自身 → FAIL；仅来自第三方插件 → WARN（提示跟插件更新）
  ---------------------------------------------------------------------
  if type(_G.__UC_DEPR) ~= "table" then
    skip("startup deprecations", "hook not installed; run via scripts/upgrade-check.ps1")
  elseif #_G.__UC_DEPR == 0 then
    pass("startup deprecations", "none")
  else
    local cfg_hits, groups = {}, {}
    local function find_src(trace)
      if type(trace) ~= "string" then
        return nil
      end
      for line in trace:gmatch("[^\n]+") do
        local plug = line:match("/lazy/([^/]+)/") or line:match("\\lazy\\([^\\]+)\\")
        if plug then
          return "plugin:" .. plug
        end
        if line:find("/config/nvim/", 1, true) or line:find("\\config\\nvim\\", 1, true) then
          return "config"
        end
      end
      return nil
    end
    for _, e in ipairs(_G.__UC_DEPR) do
      local msg, alt, since, trace = tostring(e), "", "", nil
      if type(e) == "table" then
        msg = tostring(e.msg or "?")
        alt = tostring(e.alt or "")
        since = tostring(e.since or "")
        trace = e.trace
      end
      local src = find_src(trace) or (type(e) == "table" and e.plugin and ("plugin:" .. tostring(e.plugin))) or "unknown"
      local key = string.format("%s: %s%s%s", src, msg,
        alt ~= "" and (" -> " .. alt) or "",
        since ~= "" and (" (since " .. since .. ")") or "")
      groups[key] = (groups[key] or 0) + 1
      if src == "config" then
        cfg_hits[#cfg_hits + 1] = msg
      end
    end
    local keys = vim.tbl_keys(groups)
    table.sort(keys)
    local parts = {}
    for _, k in ipairs(keys) do
      parts[#parts + 1] = groups[k] .. "x " .. k
    end
    local summary = table.concat(parts, "; ")
    if #cfg_hits > 0 then
      fail("startup deprecations", "from config: " .. table.concat(cfg_hits, " | ") .. "; all: " .. summary)
    else
      warn("startup deprecations", ("%d third-party call(s): "):format(#_G.__UC_DEPR) .. summary)
    end
  end

  ---------------------------------------------------------------------
  -- 3) lazy-lock.json 与已装 HEAD 一致性
  ---------------------------------------------------------------------
  local lock = nil
  local lock_raw = read_file(config_dir .. "/lazy-lock.json")
  if lock_raw then
    local ok, data = pcall(vim.json.decode, lock_raw)
    if ok and type(data) == "table" then
      lock = data
    end
  end

  if not lock then
    fail("lazy-lock.json vs git HEAD", "lock file unreadable or invalid JSON")
  else
    local lock_total, mismatches, missing = 0, {}, {}
    for name, info in pairs(lock) do
      lock_total = lock_total + 1
      local dir = lazy_dir .. "/" .. name
      if not is_dir(dir) then
        missing[#missing + 1] = name
      else
        local head, gerr = git(dir, { "rev-parse", "HEAD" })
        if not head then
          mismatches[#mismatches + 1] = name .. " (git: " .. tostring(gerr) .. ")"
        elseif head ~= info.commit then
          mismatches[#mismatches + 1] = name .. " lock=" .. tostring(info.commit):sub(1, 10)
            .. " HEAD=" .. head:sub(1, 10)
        end
      end
    end
    table.sort(mismatches)
    table.sort(missing)
    if #missing == 0 and #mismatches == 0 then
      pass("lazy-lock.json vs git HEAD", ("%d/%d match"):format(lock_total, lock_total))
    else
      local parts = {}
      if #missing > 0 then
        parts[#parts + 1] = "missing dir: " .. table.concat(missing, ", ")
      end
      if #mismatches > 0 then
        parts[#parts + 1] = "mismatch: " .. table.concat(mismatches, ", ")
      end
      fail("lazy-lock.json vs git HEAD", ("%d entries; "):format(lock_total) .. table.concat(parts, "; "))
    end
  end

  -- 未写入锁文件的目录只允许两类：nvim-cmp 回退链 6 个 + 锁外 neov-ime.nvim
  local EXPECT_OUTSIDE = {
    "cmp-buffer", "cmp-cmdline", "cmp-path", "cmp_luasnip", "cmp-nvim-lsp",
    "neov-ime.nvim", "nvim-cmp",
  }
  local outside, outside_missing = {}, {}
  if is_dir(lazy_dir) then
    local present = {}
    for _, name in ipairs(vim.fn.readdir(lazy_dir)) do
      if is_dir(lazy_dir .. "/" .. name) then
        present[name] = true
        if not (lock and lock[name]) then
          outside[#outside + 1] = name
        end
      end
    end
    for _, name in ipairs(EXPECT_OUTSIDE) do
      if not present[name] then
        outside_missing[#outside_missing + 1] = name
      end
    end
  end
  table.sort(outside)
  local expect_sorted = vim.deepcopy(EXPECT_OUTSIDE)
  table.sort(expect_sorted)
  if #outside_missing == 0 and vim.deep_equal(outside, expect_sorted) then
    pass("dirs outside lazy-lock", (#outside) .. " expected (6 cmp fallback + neov-ime.nvim)")
  else
    fail("dirs outside lazy-lock",
      "outside=[" .. table.concat(outside, ", ") .. "] missing_expected=["
      .. table.concat(outside_missing, ", ") .. "]")
  end

  ---------------------------------------------------------------------
  -- 4) 固定版本断言（期望版本单一来源：state/vendor/manifest.json 台账。
  --    2027-01-01 改造：原硬编码版本号在升级时漏同步导致误 FAIL，
  --    现从 manifest items[].version 读取，升级只需改 spec + manifest）
  ---------------------------------------------------------------------
  local manifest = nil
  do
    local mpath = proj .. "/state/vendor/manifest.json"
    local raw = read_file(mpath)
    if raw then
      local ok, data = pcall(vim.json.decode, raw)
      if ok and type(data) == "table" and type(data.items) == "table" then
        manifest = data
      end
    end
  end
  -- 取某插件在台账里登记的版本；manifest 缺失/未登记返回 nil（此时断言 FAIL）
  local function pin_version(plugin)
    if manifest then
      for _, it in ipairs(manifest.items) do
        if it.plugin == plugin and it.version then return it.version end
      end
    end
    return nil
  end

  -- blink.cmp：tag 取 manifest 登记
  do
    local ver = pin_version("blink.cmp")
    local dir = lazy_dir .. "/blink.cmp"
    local tag, terr = git(dir, { "describe", "--tags", "--exact-match", "HEAD" })
    local spec = read_file(config_dir .. "/lua/plugins/blink.lua") or ""
    local spec_ok = (ver ~= nil) and spec:find('tag = "' .. ver .. '"', 1, true) ~= nil or false
    if ver and tag == ver and spec_ok then
      pass("pin blink.cmp", "HEAD tag " .. ver .. "; spec tag = " .. ver)
    else
      fail("pin blink.cmp", ("expected=%s; HEAD tag=%s; spec has tag=%s"):format(
        tostring(ver), tostring(tag or terr), tostring(spec_ok)))
    end
  end

  -- markdown-preview.nvim：tag 取 manifest 登记
  do
    local ver = pin_version("markdown-preview.nvim")
    local dir = lazy_dir .. "/markdown-preview.nvim"
    local tag, terr = git(dir, { "describe", "--tags", "--exact-match", "HEAD" })
    local spec = read_file(config_dir .. "/lua/plugins/markdown.lua") or ""
    local spec_ok = (ver ~= nil) and spec:find('tag = "' .. ver .. '"', 1, true) ~= nil or false
    if ver and tag == ver and spec_ok then
      pass("pin markdown-preview.nvim", "HEAD tag " .. ver .. "; spec tag = " .. ver)
    else
      fail("pin markdown-preview.nvim", ("expected=%s; HEAD tag=%s; spec has tag=%s"):format(
        tostring(ver), tostring(tag or terr), tostring(spec_ok)))
    end
  end

  -- neov-ime.nvim：锁外插件，固定 commit d4e0304 且有归档副本
  do
    local PIN = "d4e030486d446419d836b1daa954cd1fbcb6a75e"
    local dir = lazy_dir .. "/neov-ime.nvim"
    local head, herr = git(dir, { "rev-parse", "HEAD" })
    local spec = read_file(config_dir .. "/lua/plugins/ime.lua") or ""
    local spec_ok = spec:find('commit = "' .. PIN .. '"', 1, true) ~= nil
    local arch = proj .. "/state/vendor/neov-ime.nvim/d4e0304/neov-ime.nvim"
    local arch_head = is_dir(arch) and git(arch, { "rev-parse", "HEAD" }) or nil
    local in_lock = lock ~= nil and lock["neov-ime.nvim"] ~= nil
    if head == PIN and spec_ok and arch_head == PIN and not in_lock then
      pass("pin neov-ime.nvim (outside lock)", "HEAD/commit/archive = d4e0304")
    else
      fail("pin neov-ime.nvim (outside lock)", table.concat({
        "HEAD=" .. tostring(head or herr),
        "spec_commit=" .. tostring(spec_ok),
        "archive=" .. tostring(arch_head),
        "in_lock=" .. tostring(in_lock),
      }, "; "))
    end
  end

  ---------------------------------------------------------------------
  -- 5) 非 git 二进制产物（state/vendor/manifest.json）
  ---------------------------------------------------------------------
  do
    -- manifest 已在 4) 段读取，此处直接复用
    if not manifest then
      fail("vendor binaries", "manifest missing/invalid: state/vendor/manifest.json")
    else
      local total, bad = 0, {}
      for _, it in ipairs(manifest.items) do
        total = total + 1
        local errs = {}
        for _, key in ipairs({ "runtime_path", "archive_path" }) do
          local rel = it[key]
          local sha = rel and file_sha256(proj .. "/" .. rel) or nil
          if not sha then
            errs[#errs + 1] = "missing " .. tostring(rel)
          elseif sha ~= it.sha256 then
            errs[#errs + 1] = "sha256 mismatch " .. rel
          end
        end
        if #errs > 0 then
          bad[#bad + 1] = tostring(it.plugin or "?") .. ": " .. table.concat(errs, "; ")
        end
      end
      if #bad == 0 then
        pass("vendor binaries", ("%d/%d runtime + archive sha256 ok"):format(total, total))
      else
        fail("vendor binaries", table.concat(bad, " | "))
      end
    end
  end

  ---------------------------------------------------------------------
  -- 6) treesitter 解析器（清单从 plugins/treesitter.lua 解析，避免两处维护）
  ---------------------------------------------------------------------
  do
    local src = read_file(config_dir .. "/lua/plugins/treesitter.lua")
    local langs = {}
    if src then
      local block = src:match("local ensure = (%b{})")
      if block then
        for lang in block:gmatch('"([%w_]+)"') do
          langs[#langs + 1] = lang
        end
      end
    end
    if #langs == 0 then
      fail("treesitter parsers", "cannot parse ensure list from plugins/treesitter.lua")
    else
      local missing = {}
      for _, lang in ipairs(langs) do
        local found = vim.api.nvim_get_runtime_file("parser/" .. lang .. ".so", true)
        if #found == 0 then
          found = vim.api.nvim_get_runtime_file("parser/" .. lang .. ".dll", true)
        end
        if #found == 0 then
          missing[#missing + 1] = lang
        end
      end
      if #missing == 0 then
        pass("treesitter parsers", ("%d/%d present"):format(#langs, #langs))
      else
        fail("treesitter parsers",
          ("%d/%d; missing: "):format(#langs - #missing, #langs) .. table.concat(missing, ", "))
      end
    end
  end

  ---------------------------------------------------------------------
  -- 7) picker 双后端与 cmp 回退链快速验证
  ---------------------------------------------------------------------
  -- 临时清模块缓存/改环境变量，看适配层是否按预期选后端；结束后原样恢复
  local function probe_backend(env_name, value, module)
    local saved_env = vim.env[env_name]
    local saved = {
      picker_backend = package.loaded["config.picker_backend"],
      picker = package.loaded["config.picker"],
      cmp_backend = package.loaded["config.cmp_backend"],
    }
    vim.env[env_name] = value
    package.loaded["config.picker_backend"] = nil
    package.loaded["config.picker"] = nil
    package.loaded["config.cmp_backend"] = nil
    local ok, res = pcall(function()
      if module == "picker" then
        return require("config.picker").backend
      end
      return require("config.cmp_backend")
    end)
    vim.env[env_name] = saved_env
    package.loaded["config.picker_backend"] = saved.picker_backend
    package.loaded["config.picker"] = saved.picker
    package.loaded["config.cmp_backend"] = saved.cmp_backend
    if not ok then
      return nil, tostring(res)
    end
    return res, nil
  end

  do
    local errs = {}
    local ok_p, picker = pcall(require, "config.picker")
    if not ok_p then
      errs[#errs + 1] = "config.picker load failed: " .. tostring(picker)
    else
      for _, fn in ipairs({ "oldfiles", "projects", "vim_bookmarks", "media_files", "find_files", "live_grep" }) do
        if type(picker[fn]) ~= "function" then
          errs[#errs + 1] = "missing picker." .. fn
        end
      end
      local fzf_res, fzf_err = probe_backend("NVIM_PICKER", "fzf", "picker")
      if fzf_res ~= "fzf" then
        errs[#errs + 1] = "NVIM_PICKER=fzf -> " .. tostring(fzf_res or fzf_err)
      end
      local tel_res, tel_err = probe_backend("NVIM_PICKER", "telescope", "picker")
      if tel_res ~= "telescope" then
        errs[#errs + 1] = "NVIM_PICKER=telescope -> " .. tostring(tel_res or tel_err)
      end
    end
    for _, dir in ipairs({ "telescope.nvim", "fzf-lua" }) do
      if not is_dir(lazy_dir .. "/" .. dir) then
        errs[#errs + 1] = "missing plugin dir " .. dir
      end
    end
    if #errs == 0 then
      pass("picker dual backend", "telescope + fzf selectable; API complete")
    else
      fail("picker dual backend", table.concat(errs, "; "))
    end
  end

  do
    local errs = {}
    local cmp_spec = read_file(config_dir .. "/lua/config/cmp_backend.lua") or ""
    if not cmp_spec:find('local default = "blink"', 1, true) then
      errs[#errs + 1] = "config/cmp_backend.lua default is not blink"
    end
    local cur, cur_err = probe_backend("NVIM_CMP", nil, "cmp")
    -- probe_backend 传 nil 会删除变量，这里显式验证默认值与两侧切换
    if cur_err then
      errs[#errs + 1] = "config.cmp_backend load failed: " .. cur_err
    elseif cur ~= "blink" then
      errs[#errs + 1] = "default backend = " .. tostring(cur)
    end
    local cmp_res, cmp_err = probe_backend("NVIM_CMP", "cmp", "cmp")
    if cmp_res ~= "cmp" then
      errs[#errs + 1] = "NVIM_CMP=cmp -> " .. tostring(cmp_res or cmp_err)
    end
    local blink_res, blink_err = probe_backend("NVIM_CMP", "blink", "cmp")
    if blink_res ~= "blink" then
      errs[#errs + 1] = "NVIM_CMP=blink -> " .. tostring(blink_res or blink_err)
    end
    for _, dir in ipairs({
      "nvim-cmp", "cmp-nvim-lsp", "cmp-buffer", "cmp-path", "cmp-cmdline", "cmp_luasnip",
    }) do
      if not is_dir(lazy_dir .. "/" .. dir) then
        errs[#errs + 1] = "missing fallback dir " .. dir
      elseif lock and lock[dir] then
        errs[#errs + 1] = "fallback dir unexpectedly in lock: " .. dir
      end
    end
    if not is_dir(lazy_dir .. "/blink.cmp") then
      errs[#errs + 1] = "missing plugin dir blink.cmp"
    end
    if #errs == 0 then
      pass("cmp fallback chain", "blink default; cmp switchable; 6 fallback dirs present")
    else
      fail("cmp fallback chain", table.concat(errs, "; "))
    end
  end

  ---------------------------------------------------------------------
  -- 输出汇总
  ---------------------------------------------------------------------
  local failed, passed, skipped, warned = 0, 0, 0, 0
  print("=== upgrade check ===")
  for _, r in ipairs(results) do
    if r.status == "PASS" then
      passed = passed + 1
    elseif r.status == "FAIL" then
      failed = failed + 1
    elseif r.status == "WARN" then
      warned = warned + 1
    else
      skipped = skipped + 1
    end
    print(("[%s] %s%s"):format(r.status, r.name, r.detail ~= "" and (" - " .. r.detail) or ""))
  end
  print(("summary: %d passed, %d warn, %d skipped, %d failed"):format(passed, warned, skipped, failed))
  if failed > 0 then
    print("RESULT: FAIL")
    vim.cmd("cq!")
  else
    print("RESULT: PASS")
    vim.cmd("qa!")
  end
end, 300)
