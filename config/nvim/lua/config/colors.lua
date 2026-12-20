-- 在 deus 之上做两件事：
--   1) 正文色温/亮度微调
--   2) 把 treesitter 的 markdown 组映射回旧版 nvim-qt 的 Vim 语法配色
--
-- 为什么要做第 2 件：deus 本身没定义任何 markdown 组，新版靠 Neovim 的
-- treesitter 默认链接，结果 @markup.raw / @markup.quote / @markup.list 全被
-- 链到 Special（deusOrange #fe8019），markdown 里代码块、引用、列表符号
-- 整片发橙。旧版走 Vim 正则语法，实测映射是：
--
--   标题 H1/H2 -> deusGreenBold  #98C379 粗
--   标题 H3/H4 -> deusYellowBold #fabd2f 粗
--   标题 H5/H6 -> deusYellow     #fabd2f
--   标题井号   -> deusOrange     #fe8019
--   代码/行内码-> deusAqua       #8ec07c
--   引用块     -> deusGray       #928374
--   无序列表符 -> deusPurple     #C678DD
--   有序列表符 -> deusGray       #928374
--   链接 URL   -> deusPurple     #C678DD
--   链接文字   -> deusGray       #928374
--
-- 下面按这张表覆盖对应的 @markup.* 组。

-- 正文色：前端改回 nvim-qt 后，deus 原值 #ebdbb2 就是旧版看到的样子，
-- 不再做色温/亮度修正，保持与旧版一字不差。
local NORMAL_FG = nil

local palette = {
  green  = "#98C379",
  yellow = "#fabd2f",
  aqua   = "#8ec07c",
  gray   = "#928374",
  purple = "#C678DD",
  orange = "#fe8019",

  -- 标题底色块：五级全部压暗，统一配浅字，靠色相区分
  h1     = "#355C7A",  -- 深蓝（比 H5 更深，否则和 H5 的灰蓝撞色）
  h2     = "#4F7A4F",  -- 绿
  h3     = "#40777A",  -- 青
  h4     = "#6B5A80",  -- 紫
  h5     = "#4A6B85",  -- 灰蓝
  h6     = "#66703A",  -- 暗橄榄（不偏红，和 H2 正绿拉开色相）
  ink    = "#EBDBA2",  -- 底色块上的文字（浅）
}

-- 组名 -> 高亮属性
local overrides = {
  -- 标题分级
  ["@markup.heading"]   = { fg = palette.green, bold = true },
  ["@markup.heading.1"] = { fg = palette.green, bold = true },
  ["@markup.heading.2"] = { fg = palette.green, bold = true },
  ["@markup.heading.3"] = { fg = palette.yellow, bold = true },
  ["@markup.heading.4"] = { fg = palette.yellow, bold = true },
  ["@markup.heading.5"] = { fg = palette.yellow },
  ["@markup.heading.6"] = { fg = palette.yellow },

  -- 代码：块、行内、围栏
  ["@markup.raw"]           = { fg = palette.aqua },
  ["@markup.raw.block"]     = { fg = palette.aqua },
  ["@markup.raw.inline"]    = { fg = palette.aqua },
  ["@markup.raw.delimiter"] = { fg = palette.aqua },

  -- 引用、列表、链接
  ["@markup.quote"]        = { fg = palette.gray },
  ["@markup.list"]         = { fg = palette.purple },
  ["@markup.list.numbered"] = { fg = palette.gray },
  ["@markup.link"]         = { fg = palette.gray },
  ["@markup.link.label"]   = { fg = palette.gray },
  ["@markup.link.url"]     = { fg = palette.purple },

  -- 行内 HTML / 转义等零散组，跟旧版 markdownEscape 一致
  ["@markup.escape"]       = { fg = palette.orange },
}

local function apply()
  if NORMAL_FG then
    local ok, cur = pcall(vim.api.nvim_get_hl, 0, { name = "Normal", link = false })
    if ok and type(cur) == "table" then
      vim.api.nvim_set_hl(0, "Normal", { fg = NORMAL_FG, bg = cur.bg })
    end
  end

  for name, spec in pairs(overrides) do
    vim.api.nvim_set_hl(0, name, spec)
  end

  -- render-markdown 的标题底色块（只对 md 生效）。默认是：
  --   H1Bg→DiffText（亮黄）、H2Bg→DiffAdd（绿）、H3Bg→DiffChange（青绿）、
  --   H4Bg→DiffDelete（正红）、H5Bg→Visual（亮黄）、H6Bg→CursorColumn。
  -- 亮黄和正红都太跳。现在五级全部压暗、统一配浅字 #EBDBA2，靠色相区分：
  --   H1 蓝 → H2 绿 → H3 青 → H4 紫 → H5 橙棕
  -- H6 保持原来的深底 + 黄字（低饱和，反而最耐看）。
  -- 写显式颜色而不是改 link：插件里 `hi def link` 的 def 语义就不会再覆盖回去。
  vim.api.nvim_set_hl(0, "RenderMarkdownH1Bg", { bg = palette.h1, fg = palette.ink })
  vim.api.nvim_set_hl(0, "RenderMarkdownH2Bg", { bg = palette.h2, fg = palette.ink })
  vim.api.nvim_set_hl(0, "RenderMarkdownH3Bg", { bg = palette.h3, fg = palette.ink })
  vim.api.nvim_set_hl(0, "RenderMarkdownH4Bg", { bg = palette.h4, fg = palette.ink })
  vim.api.nvim_set_hl(0, "RenderMarkdownH5Bg", { bg = palette.h5, fg = palette.ink })
  vim.api.nvim_set_hl(0, "RenderMarkdownH6Bg", { bg = palette.h6, fg = palette.ink })
end

local group = vim.api.nvim_create_augroup("UserColorTweak", { clear = true })

-- 配色每次重新加载都补一次（重启、切主题再切回）
vim.api.nvim_create_autocmd("ColorScheme", {
  group = group,
  callback = apply,
})

-- 启动时若 deus 已先加载完成（lazy priority 1000），立即补一次
if vim.g.colors_name then
  apply()
end