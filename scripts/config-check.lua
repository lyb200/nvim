-- =====================================================================
-- 配置自检脚本（headless）
-- 用途：Neovim 内核或插件升级后，一键加载整套配置并收集：
--   1) 各自定义模块 require 是否成功；
--   2) 运行期 notify 的 WARN / ERROR；
--   3) markdown treesitter parser 是否可用、关键高亮组是否已定义（extmarks 计数）；
--   4) state/vendor/manifest.json 登记的非 git 二进制产物是否存在且 SHA-256 一致。
-- 退出码：0 = 通过；1 = 有模块加载失败或出现 ERROR 级通知。
-- 本脚本只读检查，不修改任何配置与文档。
-- 用法（由 scripts/config-check.ps1 包装调用，也可手动）：
--   nvim --headless -u <config>/init.lua -c "luafile <this file>"
-- =====================================================================

local results = {} -- { name, ok, err }
local notices = {} -- { level, msg }

-- 对照 init.lua 的加载清单，逐一复核 require（缓存命中，不会重复注册副作用）
local modules = {
  "config.options",
  "config.colors",
  "config.lazy",
  "config.keymaps",
  "config.autocmds",
  "config.cnpairs",
  "config.whichkey_spec",
  "config.mdtable",
  "config.functions",
  "config.livepreview",
  "config.runner",
  "config.markdown-list",
  "config.markdown-color",
  "config.mdsnippets",
  "config.cmp_backend",
  "config.mirror",
}

-- 二进制安全读取并计算 SHA-256（readfile('b') 会吞换行，改用 uv 原始读）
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

-- 包一层 notify，收集 WARN/ERROR，同时原样转发给原生通知
local orig_notify = vim.notify
vim.notify = function(msg, level, opts)
  notices[#notices + 1] = { level = level or vim.log.levels.INFO, msg = msg }
  return orig_notify(msg, level, opts)
end

for _, m in ipairs(modules) do
  local ok, err = pcall(require, m)
  results[#results + 1] = { name = m, ok = ok, err = ok and nil or tostring(err) }
end

-- 打开一份覆盖各类 markdown 标记的测试文档，触发解析与颜色宏上色
local root = vim.fn.fnamemodify(vim.fn.stdpath("config"), ":h") -- .../config
local proj = vim.fn.fnamemodify(root, ":h") -- D:/neovim
local test_file = proj .. "/archive/test/render-audit.md"
if vim.fn.filereadable(test_file) == 1 then
  vim.cmd("edit " .. vim.fn.fnameescape(test_file))
end

vim.defer_fn(function()
  local failed = {}
  for _, r in ipairs(results) do
    if not r.ok then
      failed[#failed + 1] = r
    end
  end

  local warn, err = {}, {}
  for _, n in ipairs(notices) do
    if n.level == vim.log.levels.ERROR then
      err[#err + 1] = n.msg
    elseif n.level == vim.log.levels.WARN then
      warn[#warn + 1] = n.msg
    end
  end

  -- treesitter markdown parser 状态
  local parser_ok = false
  local parser_err = "-"
  local ok, parser = pcall(vim.treesitter.get_parser, 0, "markdown")
  if ok and parser then
    parser_ok = true
  else
    parser_err = tostring(parser)
  end

  -- 就地渲染 extmark 数量（render-markdown 已于 2027-01-01 整体停用；
  -- 此处仅计数，预期 0 或仅剩颜色宏等独立模块标记）
  local extmarks = #vim.api.nvim_buf_get_extmarks(0, -1, 0, -1, {})

  -- 关键高亮组是否已定义（颜色组来自独立 markdown-color）
  local hl_check = {
    "RenderMarkdownColorRed",
  }
  local hl_missing = {}
  for _, name in ipairs(hl_check) do
    if vim.tbl_isempty(vim.api.nvim_get_hl(0, { name = name })) then
      hl_missing[#hl_missing + 1] = name
    end
  end

  -- 非 git 二进制产物校验（state/vendor/manifest.json）：
  -- 运行期文件（lazy 插件目录内）与归档副本都必须存在，且 SHA-256 与台账一致
  local vendor_total, vendor_ok, vendor_bad = 0, 0, {}
  local mpath = proj .. "/state/vendor/manifest.json"
  local mf = io.open(mpath, "r")
  if not mf then
    vendor_bad[#vendor_bad + 1] = "manifest missing: " .. mpath
  else
    local raw = mf:read("*a")
    mf:close()
    local okm, manifest = pcall(vim.json.decode, raw)
    if not okm or type(manifest) ~= "table" or type(manifest.items) ~= "table" then
      vendor_bad[#vendor_bad + 1] = "manifest invalid JSON: " .. mpath
    else
      for _, it in ipairs(manifest.items) do
        vendor_total = vendor_total + 1
        local errs = {}
        for _, key in ipairs({ "runtime_path", "archive_path" }) do
          local rel = it[key]
          local sha = rel and file_sha256(proj .. "/" .. rel) or nil
          if not sha then
            errs[#errs + 1] = "missing " .. tostring(rel)
          elseif sha ~= it.sha256 then
            errs[#errs + 1] = "sha256 mismatch " .. rel .. " (see " .. mpath .. " restore hint)"
          end
        end
        if #errs > 0 then
          vendor_bad[#vendor_bad + 1] = tostring(it.plugin or "?") .. ": " .. table.concat(errs, "; ")
        else
          vendor_ok = vendor_ok + 1
        end
      end
    end
  end

  print("=== config check ===")
  local v = vim.version()
  print(string.format("nvim: %d.%d.%d", v.major, v.minor, v.patch))
  print("modules: " .. (#results - #failed) .. "/" .. #results .. " ok")
  for _, r in ipairs(failed) do
    print("  FAIL " .. r.name .. " -> " .. r.err)
  end
  print("parser markdown: " .. (parser_ok and "ok" or "MISSING (" .. parser_err .. ")"))
  print("extmarks: " .. extmarks)
  if #hl_missing > 0 then
    print("hl missing: " .. table.concat(hl_missing, ", "))
  else
    print("hl: all present")
  end
  print("vendor binaries: " .. vendor_ok .. "/" .. vendor_total .. " ok")
  for _, b in ipairs(vendor_bad) do
    print("  FAIL " .. b)
  end
  if #warn > 0 then
    print("--- WARN ---")
    for _, w in ipairs(warn) do
      print("  " .. w)
    end
  end
  if #err > 0 then
    print("--- ERROR ---")
    for _, e in ipairs(err) do
      print("  " .. e)
    end
  end

  if #failed > 0 or #err > 0 or #vendor_bad > 0 then
    print("RESULT: FAIL")
    vim.cmd("cq!") -- 退出码 1
  else
    print("RESULT: PASS")
    vim.cmd("qa!") -- 退出码 0
  end
end, 600)
