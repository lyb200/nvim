-- 探针：逐层打印 markdown 六级标题在「井号列」与「正文首列」上的 treesitter 捕获组，
-- 以及这些组解析出的最终颜色。headless 下用 vim.inspect_pos 取，不依赖界面。
local buf = vim.api.nvim_get_current_buf()
vim.bo[buf].filetype = 'markdown'
pcall(vim.treesitter.start, buf)

local function groups_at(row, col)
  local pos = vim.inspect_pos(buf, row, col, {
    treesitter = true, syntax = false, extmarks = false, semantic_tokens = false,
  })
  local t = {}
  for _, hl in ipairs(pos.treesitter or {}) do
    t[#t + 1] = hl.capture
  end
  return table.concat(t, ',')
end

local out = {}
for row = 0, 5 do
  local line = vim.api.nvim_buf_get_lines(buf, row, row + 1, false)[1] or ''
  local hashes = line:match('^(#+)') or ''
  out[#out + 1] = string.format('L%d %-7s 井号列[%s]  正文列[%s]',
    row + 1, hashes, groups_at(row, 0), groups_at(row, #hashes + 1))
end

out[#out + 1] = '--- 组颜色 ---'
for _, name in ipairs({ '@markup.heading.marker', '@markup.heading.1', '@markup.heading.2',
  '@markup.heading.3', '@markup.heading.4', '@markup.heading.5', '@markup.heading.6' }) do
  local hl = vim.api.nvim_get_hl(0, { name = name, link = false })
  out[#out + 1] = string.format('%-24s fg=%s bold=%s', name,
    hl.fg and string.format('#%06x', hl.fg) or 'nil', tostring(hl.bold or false))
end

print(table.concat(out, '\n'))
