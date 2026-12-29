-- 在真实 bench-big.md 上检查：14387 行那句里 "1.2°C" 有没有被折断
local width = tonumber(vim.env.WRAP_PROBE_COLS or "120")
vim.o.columns = width
vim.o.lines = 60
vim.cmd("normal! " .. (vim.env.WRAP_LINE or "14387") .. "Gzz")
vim.cmd("redraw")

local rows = {}
for r = 1, vim.o.lines do
  local cells = {}
  for c = 0, width - 1 do
    local ok, s = pcall(vim.fn.screenstring, r, c)
    cells[#cells + 1] = ok and s or ""
  end
  local line = table.concat(cells)
  if line:find("%S") then rows[#rows + 1] = line end
end

local out = vim.env.WRAP_PROBE_OUT or "D:\\neovim\\build\\perf\\wrap-big.txt"
vim.fn.writefile({
  "linebreak=" .. tostring(vim.wo.linebreak) .. " wrap=" .. tostring(vim.wo.wrap) .. " columns=" .. vim.o.columns,
}, out)
vim.fn.writefile(rows, out, "a")
vim.cmd("qa!")
