-- =====================================================================
-- marksman LSP + Markdown 折叠自检（headless）
-- 用途：接入 marksman 后，复核
--   1) marksman 客户端是否启动并 attach 到当前 markdown buffer；
--   2) markdown treesitter parser 是否活动；
--   3) 折叠是否走 treesitter foldexpr（foldmethod=expr，foldexpr 非 "0"）；
--   4) 运行期是否出现 ERROR 级通知。
-- 退出码：0 = 通过；1 = 有任一项不满足或出现 ERROR。
-- 只读检查，不修改配置与文档。
-- 用法（由 scripts/marksman-check.ps1 包装调用，也可手动）：
--   nvim --headless -u <config>/init.lua -c "luafile <this file>"
-- =====================================================================

local notices = {}
local orig_notify = vim.notify
vim.notify = function(msg, level, opts)
  notices[#notices + 1] = { level = level or vim.log.levels.INFO, msg = msg }
  return orig_notify(msg, level, opts)
end

local root = vim.fn.fnamemodify(vim.fn.stdpath("config"), ":h")
local test_file = root .. "/../archive/test/render-audit.md"
vim.cmd("edit " .. vim.fn.fnameescape(test_file))

-- LSP 启动与 attach 是异步的，留出等待窗口让 marksman 起来
vim.defer_fn(function()
  local buf = vim.api.nvim_get_current_buf()

  local clients = vim.lsp.get_clients({ name = "marksman" })
  local attached = false
  local marksman = nil
  for _, c in ipairs(clients) do
    if vim.lsp.buf_is_attached(buf, c.id) then
      attached = true
      marksman = c
      break
    end
  end

  local parser_ok = false
  local ok, parser = pcall(vim.treesitter.get_parser, buf, "markdown")
  if ok and parser then
    parser_ok = true
  end

  local fm = vim.wo.foldmethod
  local fe = vim.wo.foldexpr

  local err = {}
  for _, n in ipairs(notices) do
    if n.level == vim.log.levels.ERROR then
      err[#err + 1] = n.msg
    end
  end

  print("=== marksman check ===")
  print("marksman client: " .. (#clients > 0 and "started" or "NONE"))
  print("marksman attached to buf: " .. tostring(attached))
  print("foldmethod: " .. fm)
  print("foldexpr: " .. fe)
  print("parser markdown: " .. (parser_ok and "ok" or "MISSING"))
  if marksman then
    -- 服务端是否开启 foldingRange provider（server_capabilities）；
    -- 注意 client.capabilities 是客户端宣告的能力，不能代表服务端实现。
    local sc = marksman.server_capabilities or {}
    local fr = sc.foldingRangeProvider ~= nil
    print("foldingRange provider: " .. tostring(fr))
  end
  if #err > 0 then
    print("--- ERROR ---")
    for _, e in ipairs(err) do
      print("  " .. e)
    end
  end

  local fail = #clients == 0 or not attached or fm ~= "expr"
    or fe == "0" or not parser_ok or #err > 0

  if fail then
    print("RESULT: FAIL")
    vim.cmd("cq!")
  else
    print("RESULT: PASS")
    vim.cmd("qa!")
  end
end, 1500)
