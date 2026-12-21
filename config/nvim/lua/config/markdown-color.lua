-- 源码里的 LaTeX 颜色宏：$\color{COLOR}{TEXT}$
--
-- 浏览器预览（KaTeX）会把外壳 $、\color{COLOR}、花括号全部去掉，只把 TEXT
-- 按颜色显示。本模块在 Neovim 就地渲染里做同样的事：隐藏开/闭外壳，内部
-- TEXT 上对应颜色高亮。由 render-markdown.nvim 的 custom_handlers 挂载到
-- markdown 语言，extends=true，不影响插件内置的标题/表格/代码等渲染。
--
-- 颜色名与 whichkey_spec.lua 的 C<字母> 映射一一对应，共 16 种：
-- aqua / blue / black / fuchsia / green / gray / lime / maroon / navy / olive /
-- purple / red / silver / teal / white / yellow。
-- 取值为深底可读的折中色，集中在下面 HLS 表里，要调色只改这里。

local M = {}

--- 颜色名 -> 高亮组名（与 whichkey_spec.lua 的 16 条 C<字母> 映射一一对应）
local COLORS = {
  aqua = "RenderMarkdownColorAqua",
  blue = "RenderMarkdownColorBlue",
  black = "RenderMarkdownColorBlack",
  fuchsia = "RenderMarkdownColorFuchsia",
  green = "RenderMarkdownColorGreen",
  gray = "RenderMarkdownColorGray",
  lime = "RenderMarkdownColorLime",
  maroon = "RenderMarkdownColorMaroon",
  navy = "RenderMarkdownColorNavy",
  olive = "RenderMarkdownColorOlive",
  purple = "RenderMarkdownColorPurple",
  red = "RenderMarkdownColorRed",
  silver = "RenderMarkdownColorSilver",
  teal = "RenderMarkdownColorTeal",
  white = "RenderMarkdownColorWhite",
  yellow = "RenderMarkdownColorYellow",
}

--- 高亮组 -> 前景色（深底可读的折中值；纯黑/深蓝等在深底上不可见，已提亮）
local HLS = {
  RenderMarkdownColorAqua = "#4EC9B0",
  RenderMarkdownColorBlue = "#5EA8FF",
  RenderMarkdownColorBlack = "#9E9E9E",
  RenderMarkdownColorFuchsia = "#E579D6",
  RenderMarkdownColorGreen = "#7EC699",
  RenderMarkdownColorGray = "#8A8A8A",
  RenderMarkdownColorLime = "#A6E22E",
  RenderMarkdownColorMaroon = "#E06C6C",
  RenderMarkdownColorNavy = "#7AA2F7",
  RenderMarkdownColorOlive = "#B5B35C",
  RenderMarkdownColorPurple = "#C678DD",
  RenderMarkdownColorRed = "#FF6B6B",
  RenderMarkdownColorSilver = "#C8C8C8",
  RenderMarkdownColorTeal = "#4DB6AC",
  RenderMarkdownColorWhite = "#F0F0F0",
  RenderMarkdownColorYellow = "#E5C07B",
}

-- 模式：$\color{颜色}{文本}$
-- 捕获 1=颜色名，捕获 2=内部文本；文本内不含右花括号
local PAT = [[%$\color{([a-z]+)}{([^}]*)}%$]]

local function set_hl()
  for name, fg in pairs(HLS) do
    pcall(vim.api.nvim_set_hl, 0, name, { fg = fg })
  end
end

set_hl()
-- 切主题后重设一次（与 colors.lua 的做法一致）
vim.api.nvim_create_autocmd("ColorScheme", {
  group = vim.api.nvim_create_augroup("MarkdownColorHl", { clear = true }),
  callback = set_hl,
})

--- 取视口覆盖的行范围（0-based，闭区间）；拿不到 context 时回退全 buffer
---@param buf integer
---@return integer row_min, integer row_max
local function view_rows(buf)
  local ok, context = pcall(require, "render-markdown.request.context")
  if ok and context and context.get then
    local ok2, c = pcall(context.get, buf)
    if ok2 and c and c.view and c.view.ranges and #c.view.ranges > 0 then
      local min, max = math.huge, -1
      for _, r in ipairs(c.view.ranges) do
        min = math.min(min, r[1])
        max = math.max(max, r[2])
      end
      return min, max
    end
  end
  return 0, vim.api.nvim_buf_line_count(buf) - 1
end

-- 保留插件内置 markdown 渲染，本 handler 只叠加颜色宏处理
M.extends = true

---@param ctx render.md.handler.Context
---@return render.md.Mark[]
function M.parse(ctx)
  local marks = {}
  local buf = ctx.buf
  local row_min, row_max = view_rows(buf)

  for row = row_min, row_max do
    local line = vim.api.nvim_buf_get_lines(buf, row, row + 1, false)[1]
    if line and line:find("\\color") then
      local init = 1
      while true do
        -- find 捕获返回的是文本值（颜色、内部文本），不是边界列
        local s, e, color, text = line:find(PAT, init)
        if not s then break end

        local hl = COLORS[color]
        if hl and text then
          -- plain 查找内部文本在本行的起止列（1-based）
          local ts, te = line:find(text, s, true)
          if ts and te then
            -- 开外壳：$ \color{COLOR}{ （文本之前），隐藏，光标进入时反隐藏
            marks[#marks + 1] = {
              conceal = true,
              start_row = row,
              start_col = s - 1,
              opts = { end_col = ts - 1, conceal = "" },
            }
            -- 内部 TEXT：上对应颜色
            marks[#marks + 1] = {
              conceal = false,
              start_row = row,
              start_col = ts - 1,
              opts = { end_col = te, hl_group = hl },
            }
            -- 闭外壳：}$ （文本之后），隐藏
            marks[#marks + 1] = {
              conceal = true,
              start_row = row,
              start_col = te,
              opts = { end_col = e, conceal = "" },
            }
          end
        end

        init = e + 1
      end
    end
  end

  return marks
end

return M
