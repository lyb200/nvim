-- N×M Markdown 表格 snippet
-- 格式严格对齐 friendly-snippets 的 table 系列：
--   | Column1 | Column2 |
--   | ------------- | ------------- |
--   | Item1.1 | Item2.1 |
-- 每格都是真实的 Tab 停点，Tab 前进、Shift-Tab 后退
local M = {}

local function build_nodes(ls, cols, rows)
  local t, i = ls.text_node, ls.insert_node
  local nodes = {}
  local idx = 1

  local function push(node)
    nodes[#nodes + 1] = node
  end

  -- 表头：| Column1 | Column2 | …
  -- 注意：空格必须放在 tabstop 外面，否则用户打字替换占位时会把空格一起吃掉，
  -- 表格会被压成 |a1|b1| 的样子
  push(t("| "))
  for c = 1, cols do
    if c > 1 then
      push(t(" | "))
    end
    push(i(idx, "Column" .. c))
    idx = idx + 1
  end
  push(t(" |"))

  -- 分隔行：| ------------- | ------------- |
  push(t({ "", "|" .. string.rep(" ------------- |", cols) }))

  -- 数据行：占位 Item{列}.{行}，空格同样在 tabstop 之外
  for r = 1, rows do
    push(t({ "", "| " }))
    for c = 1, cols do
      if c > 1 then
        push(t(" | "))
      end
      push(i(idx, "Item" .. c .. "." .. r))
      idx = idx + 1
    end
    push(t(" |"))
  end

  -- 末尾留空行，最终光标停 0 号位
  push(t({ "", "" }))
  push(i(0))

  return nodes
end

function M.setup(ls)
  local snips = {}
  for c = 1, 9 do
    for r = 1, 9 do
      -- 5x5 以内 friendly-snippets 已提供，这里只补更大的
      if c > 5 or r > 5 then
        snips[#snips + 1] = ls.snippet({
          trig = c .. "x" .. r .. "table",
          dscr = c .. " 列 × " .. r .. " 行表格，Tab 逐格填写",
        }, build_nodes(ls, c, r))
      end
    end
  end
  ls.add_snippets("markdown", snips)
  return #snips
end

return M