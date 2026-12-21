-- =====================================================================
-- Markdown 有序列表自动连贯重排
--
-- 插入/删除条目后，把同一缩进的同级数字条目连贯重排：
-- 保留第一条的原始起始编号（不从 1 起编），后续条目依次 +1 顺延。
-- 只重排数字条目；字母（a.）、罗马（I.）嵌套子项不动。
-- 列表内部允许一行空行（配合 bullets.vim 的 line_spacing=2），
-- 两行及以上空行、或非条目正文行、或缩进变化，都视为列表边界。
-- =====================================================================

local M = {}

-- 解析一行是否为有序条目：返回 {indent, number, sep, text}，否则 nil
local function parse_item(line)
  local indent, num, dot, sep, text = line:match([[^(%s*)(%d+)(%.)(%s+)(.*)$]])
  if not indent then
    return nil
  end
  return { indent = indent, number = tonumber(num), sep = sep, text = text }
end

local function is_item(line)
  return parse_item(line) ~= nil
end

-- 在 buf 里找离 lnum 最近的有序条目（先上后下，最多扫 search 行）
-- 返回 anchor 行号（1-based）与缓存的整缓冲行表
local function nearest_item(buf, lnum, search)
  local lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
  local n = #lines
  for d = 0, search do
    local up = lnum - d
    if up >= 1 and up <= n and is_item(lines[up]) then
      return up, lines
    end
    local down = lnum + d
    if d > 0 and down >= 1 and down <= n and is_item(lines[down]) then
      return down, lines
    end
  end
  return nil, lines
end

-- 从锚点行向上下收集同级有序条目行号（1-based，按顺序）
local function collect(lines, anchor)
  local n = #lines
  local anchor_item = parse_item(lines[anchor])
  local target_indent = anchor_item.indent
  local items = { anchor }

  -- 向上
  local blank = 0
  local l = anchor - 1
  while l >= 1 do
    local line = lines[l]
    if line:match("^%s*$") then
      blank = blank + 1
      if blank >= 2 then break end
    elseif is_item(line) and parse_item(line).indent == target_indent then
      table.insert(items, 1, l)
      blank = 0
    else
      break
    end
    l = l - 1
  end

  -- 向下
  blank = 0
  l = anchor + 1
  while l <= n do
    local line = lines[l]
    if line:match("^%s*$") then
      blank = blank + 1
      if blank >= 2 then break end
    elseif is_item(line) and parse_item(line).indent == target_indent then
      items[#items + 1] = l
      blank = 0
    else
      break
    end
    l = l + 1
  end

  return items
end

-- 重排当前缓冲里光标所在的有序列表；返回是否改过内容
function M.renumber(buf)
  buf = buf or 0
  if vim.b[buf].big_file then return false end
  if vim.api.nvim_buf_line_count(buf) > 60000 then return false end
  local ft = vim.bo[buf].filetype
  if ft ~= "markdown" and ft ~= "markdown.pandoc" then return false end
  -- 重排回写会再次触发 TextChanged，加标志避免递归
  if vim.b[buf].md_list_renumbering then return false end

  local cur = vim.api.nvim_win_get_cursor(0)[1]
  local anchor, lines = nearest_item(buf, cur, 6)
  if not anchor then return false end

  local items = collect(lines, anchor)
  if #items == 0 then return false end

  vim.b[buf].md_list_renumbering = true
  local changed = false
  -- 保留列表第一条的原始起始编号，不从 1 起编；后续条目依次 +1 顺延
  local base = parse_item(lines[items[1]]).number
  for i, lnum in ipairs(items) do
    local item = parse_item(lines[lnum])
    local new_num = base + i - 1
    local new_line = item.indent .. new_num .. "." .. item.sep .. item.text
    if new_line ~= lines[lnum] then
      vim.api.nvim_buf_set_lines(buf, lnum - 1, lnum, false, { new_line })
      changed = true
    end
  end
  vim.b[buf].md_list_renumbering = false
  return changed
end

local timers = {}

local function schedule(buf)
  local old = timers[buf]
  if old then
    -- 定时器触发后处于 closing 态，再 close 会抛 "already closing"，包 pcall
    pcall(function() old:close() end)
  end
  timers[buf] = vim.defer_fn(function()
    timers[buf] = nil
    pcall(M.renumber, buf)
  end, 400)
end

function M.setup()
  local group = vim.api.nvim_create_augroup("MarkdownListRenumber", { clear = true })
  vim.api.nvim_create_autocmd(
    { "TextChanged", "TextChangedI", "InsertLeave", "BufWritePost" },
    {
      group = group,
      pattern = { "*.md", "*.markdown" },
      callback = function(args)
        local buf = args.buf
        local ft = vim.bo[buf].filetype
        if ft ~= "markdown" and ft ~= "markdown.pandoc" then return end
        schedule(buf)
      end,
    }
  )
end

return M
