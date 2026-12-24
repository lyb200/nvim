-- =====================================================================
-- 颜色宏就地高亮（独立实现，不依赖 render-markdown.nvim）
--
-- 源码里的 LaTeX 颜色宏：$\color{COLOR}{TEXT}$
-- 浏览器预览（KaTeX）会把外壳 $、\color{COLOR}、花括号全部去掉，只把 TEXT
-- 按颜色显示。本模块在 Neovim 就地渲染里**保留外壳**，只给内部 TEXT 上
-- 对应颜色高亮；外壳不做 conceal。
--
-- 2026-12-24：原先是挂在 render-markdown.nvim 的 custom_handlers 上，随该
-- 插件停用，改为这里的独立 extmark 实现：自己扫视口行、自己上高亮，不再
-- require render-markdown 的任何 context / handler 框架。
--
-- 触发：BufEnter / WinScrolled / CursorMoved / TextChanged(I) / InsertLeave，
-- 防抖 120ms；只扫当前视口行，不做全缓冲扫描；仅 markdown 生效。
--
-- 颜色名与 whichkey_spec.lua 的 C<字母> 映射一一对应，共 16 种：
-- aqua / blue / black / fuchsia / green / gray / lime / maroon / navy /
-- olive / purple / red / silver / teal / white / yellow。
-- 高亮组名沿用原 RenderMarkdownColor* 前缀（只是组名，不依赖该插件）。
-- =====================================================================

local M = {}

--- 颜色名 -> 高亮组名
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

local ns = vim.api.nvim_create_namespace("markdown_color_macro")

local function set_hl()
  for name, fg in pairs(HLS) do
    pcall(vim.api.nvim_set_hl, 0, name, { fg = fg })
  end
end

--- 给 buf 视口内的颜色宏内部文本上高亮
local function highlight(buf)
  buf = buf or 0
  if not vim.api.nvim_buf_is_valid(buf) then return end
  local ft = vim.bo[buf].filetype
  if ft ~= "markdown" and ft ~= "markdown.pandoc" then return end

  vim.api.nvim_buf_clear_namespace(buf, ns, 0, -1)

  local win = vim.fn.bufwinid(buf)
  if win == -1 then win = vim.api.nvim_get_current_win() end
  local top = vim.fn.line("w0", win)
  local bot = vim.fn.line("w$", win)

  for row = top, bot do
    local line = vim.api.nvim_buf_get_lines(buf, row - 1, row, false)[1]
    if line and line:find("\\color") then
      local init = 1
      while true do
        -- find 捕获返回的是文本值（颜色、内部文本），不是边界列
        local s, e, color, text = line:find(PAT, init)
        if not s then break end

        local hl = COLORS[color]
        if hl and text and #text > 0 then
          -- plain 查找内部文本在本行的起止列（1-based）
          local ts, te = line:find(text, s, true)
          if ts and te then
            vim.api.nvim_buf_set_extmark(buf, ns, row - 1, ts - 1, {
              end_col = te,
              hl_group = hl,
            })
          end
        end

        init = e + 1
      end
    end
  end
end

local timers = {}

local function schedule(buf)
  local old = timers[buf]
  if old then pcall(function() old:close() end) end
  timers[buf] = vim.defer_fn(function()
    timers[buf] = nil
    pcall(highlight, buf)
  end, 120)
end

function M.setup()
  set_hl()
  vim.api.nvim_create_autocmd("ColorScheme", {
    group = vim.api.nvim_create_augroup("MarkdownColorHl", { clear = true }),
    callback = set_hl,
  })

  local group = vim.api.nvim_create_augroup("MarkdownColorMacro", { clear = true })
  vim.api.nvim_create_autocmd(
    { "BufEnter", "WinScrolled", "CursorMoved", "TextChanged", "TextChangedI", "InsertLeave" },
    {
      group = group,
      pattern = { "*.md", "*.markdown" },
      callback = function(args)
        schedule(args.buf)
      end,
    }
  )
end

return M
