-- 折行位置探针：在指定宽度下把整屏内容读出来，用于对比 linebreak 开/关的断行位置
-- 用法：nvim --headless -u <config> -c "luafile wrap-probe.lua" <file>
local out = vim.env.WRAP_PROBE_OUT or "D:\\neovim\\build\\perf\\wrap-probe.txt"
local width = tonumber(vim.env.WRAP_PROBE_COLS or "60")

vim.o.columns = width
vim.o.lines = 40
vim.cmd("normal! gg")
vim.cmd("redraw")

local rows = {}
for r = 1, vim.o.lines do
  local cells = {}
  for c = 0, width - 1 do
    local ok, s = pcall(vim.fn.screenstring, r, c)
    cells[#cells + 1] = ok and s or ""
  end
  rows[#rows + 1] = string.format("%02d|%s|", r, table.concat(cells))
end

local info = {
  "nvim=" .. tostring(vim.version()),
  "filetype=" .. vim.bo.filetype,
  "wrap=" .. tostring(vim.wo.wrap) .. " linebreak=" .. tostring(vim.wo.linebreak) .. " breakindent=" .. tostring(vim.wo.breakindent),
  "breakat=" .. vim.o.breakat,
  "columns=" .. vim.o.columns,
}
vim.fn.writefile(info, out)
vim.fn.writefile(rows, out, "a")
vim.cmd("qa!")
