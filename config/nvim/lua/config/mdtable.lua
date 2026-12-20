-- N×M Markdown 表格生成器
-- 补齐 friendly-snippets 只到 5x5 的缺口，支持任意尺寸
-- 用法：:MkTable 9x9   或   :MkTable 9 9
local M = {}

-- 生成表格行（不含缩进），cols 列 × rows 数据行，表头自动加
function M.build(cols, rows)
  cols = math.min(math.max(tonumber(cols) or 3, 1), 30)
  rows = math.min(math.max(tonumber(rows) or 3, 1), 50)

  local lines = {}

  -- 表头
  local head, sep = {}, {}
  for c = 1, cols do
    head[#head + 1] = " Column" .. c .. " "
    sep[#sep + 1] = "--------"
  end
  lines[#lines + 1] = "|" .. table.concat(head, "|") .. "|"
  lines[#lines + 1] = "|" .. table.concat(sep, "|") .. "|"

  -- 数据行
  for r = 1, rows do
    local row = {}
    for c = 1, cols do
      row[#row + 1] = " Item" .. r .. "." .. c .. " "
    end
    lines[#lines + 1] = "|" .. table.concat(row, "|") .. "|"
  end

  return lines
end

-- 解析 "9x9" / "9X9" / "9*9" / "9 9"，解析失败回落到 3x3
function M.parse(spec)
  local s = tostring(spec or "")
  local c, r = s:match("(%d+)%s*[xX×*]%s*(%d+)")
  if not c then
    c, r = s:match("(%d+)%s+(%d+)")
  end
  return tonumber(c) or 3, tonumber(r) or 3
end

-- 在当前行下方插入表格
function M.insert(cols, rows)
  local lines = M.build(cols, rows)
  local row = vim.api.nvim_win_get_cursor(0)[1]
  vim.api.nvim_buf_set_lines(0, row, row, false, lines)
  vim.api.nvim_win_set_cursor(0, { row + 1, 0 })
end

vim.api.nvim_create_user_command("MkTable", function(opts)
  local cols, rows
  if opts.args == "" then
    cols, rows = 3, 3
  else
    cols, rows = M.parse(opts.args)
  end
  M.insert(cols, rows)
end, { nargs = "?", desc = "生成表格，如 :MkTable 9x9" })

return M