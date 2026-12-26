-- 在 deus 之上做两件事：
--   1) 正文色温/亮度微调
--   2) 把 treesitter 的 markdown 组映射回旧版 nvim-qt 的 Vim 语法配色
--
-- 为什么要做第 2 件：deus 本身没定义任何 markdown 组，新版靠 Neovim 的
-- treesitter 默认链接，结果 @markup.raw / @markup.quote / @markup.list 全被
-- 链到 Special（deusOrange #fe8019），markdown 里代码块、引用、列表符号
-- 整片发橙。旧版走 Vim 正则语法，实测映射是：
--
--   标题 H1   -> 青   #7dcfff 粗
--   标题 H2   -> 浅橙 #ff9e64 粗
--   标题 H3   -> 蜜黄 #fabd2f 粗
--   标题 H4   -> 深橙 #fe8019 粗
--   标题 H5   -> 暗金黄 #bd8a4d 粗
--   标题 H6   -> 紫   #bb9af7 粗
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
  -- Tokyo Night 标题六层彩虹色（仅用于 @markup.heading.1..6），t_ 前缀避免牵连上面被代码/列表引用的键
  t_red    = "#f7768e",
  t_orange = "#ff9e64",
  t_yellow = "#e0af68",
  t_yellow_dim = "#bd8a4d",
  t_green  = "#9ece6a",
  t_blue   = "#7aa2f7",
  t_honey  = "#fabd2f",
  t_cyan   = "#7dcfff",
  t_purple = "#bb9af7",
  -- 标题底色块已移到 config/markdown-render.lua，不在此定义。
}

-- 组名 -> 高亮属性
local overrides = {
  -- 标题分级（Tokyo Night 六层彩虹，全粗）
  ["@markup.heading"]    = { fg = palette.t_red, bold = true },
  ["@markup.heading.1"]  = { fg = palette.t_cyan, bold = true },
  ["@markup.heading.2"]  = { fg = palette.t_orange, bold = true },
  ["@markup.heading.3"]  = { fg = palette.t_honey, bold = true },
  ["@markup.heading.4"] = { fg = palette.orange, bold = true },
  ["@markup.heading.5"] = { fg = palette.t_yellow_dim, bold = true },
  ["@markup.heading.6"] = { fg = palette.t_purple, bold = true },
  -- regex 语法兜底组（TS 未挂载时生效），与上面六层同色
  ["markdownH1"] = { fg = palette.t_cyan, bold = true },
  ["markdownH2"] = { fg = palette.t_orange, bold = true },
  ["markdownH3"] = { fg = palette.t_honey, bold = true },
  ["markdownH4"] = { fg = palette.orange, bold = true },
  ["markdownH5"] = { fg = palette.t_yellow_dim, bold = true },
  ["markdownH6"] = { fg = palette.t_purple, bold = true },

  -- 标题井号（# 到 ######）：旧版是 markdownHnDelimiter -> markdownHeadingDelimiter，
  -- 统一 deusOrange 单色、不加粗。新版由 after/queries/markdown/highlights.scm 把井号
  -- 单独捕获成 @markup.heading.marker，这里给它上旧版的单色（2026-12-26 对齐旧版）
  ["@markup.heading.marker"] = { fg = palette.orange },
  ["markdownHeadingDelimiter"] = { fg = palette.orange },

  -- 代码：块、行内、围栏
  ["@markup.raw"]           = { fg = palette.aqua },
  ["@markup.raw.block"]     = { fg = palette.aqua },
  ["@markup.raw.inline"]    = { fg = palette.aqua },
  ["@markup.raw.delimiter"] = { fg = palette.aqua },
  -- regex 兜底：代码块/行内码/围栏符（大文件 lite 态 TS 未挂载时生效）
  ["markdownCodeBlock"]     = { fg = palette.aqua },
  ["markdownCode"]          = { fg = palette.aqua },
  ["markdownCodeDelimiter"] = { fg = palette.aqua },

  -- 引用、列表、链接
  ["@markup.quote"]        = { fg = palette.gray },
  ["@markup.list"]         = { fg = palette.purple },
  ["@markup.list.numbered"] = { fg = palette.gray },
  ["@markup.link"]         = { fg = palette.gray },
  ["@markup.link.label"]   = { fg = palette.gray },
  ["@markup.link.url"]     = { fg = palette.purple },
  -- regex 兜底：引用块、无序/有序列表标记、链接文字/链接/URL
  ["markdownBlockquote"]     = { fg = palette.gray },
  ["markdownListMarker"]     = { fg = palette.purple },
  ["markdownOrderedListMarker"] = { fg = palette.gray },
  ["markdownLinkText"]       = { fg = palette.gray },
  ["markdownLink"]           = { fg = palette.gray },
  ["markdownUrl"]           = { fg = palette.purple },

  -- 行内 HTML / 转义等零散组，跟旧版 markdownEscape 一致
  ["@markup.escape"]       = { fg = palette.orange },
  ["markdownEscape"]       = { fg = palette.orange },

  -- NonText：行末双宽字溢出兜底的 `>` / `<`、窗口末行截断标记 `@` 都走此组
  -- （deus 原值链 deusGreen #98C379）。这些符号是内核内置、无法关闭；fg 直接取
  -- Normal 背景 #2C323B，使其融入背景不可见。注意：底部 `@` 截断标记会一并隐去。
  ["NonText"]              = { fg = "#2C323B" },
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

  -- 标题底色块（RenderMarkdownH1Bg..H6Bg）统一归 config/markdown-render.lua 管理，
  -- 这里不再重复覆盖，避免两套 ColorScheme 自动命令互相打架。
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