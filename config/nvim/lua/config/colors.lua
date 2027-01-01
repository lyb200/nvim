-- 在 deus 之上做两件事：
--   1) 正文色温/亮度微调
--   2) 把 treesitter 的 markdown 组映射回旧版 nvim-qt 的 Vim 语法配色
--
-- 为什么要做第 2 件：deus 本身只定义了旧版沿用的 Vim 语法组（markdownH1..H6、
-- markdownCode 等），没定义 treesitter 的 @markup.* 组；新版靠 Neovim 的
-- treesitter 默认链接，结果 @markup.raw / @markup.quote / @markup.list 全被
-- 链到 Special（deusOrange #fe8019），markdown 里代码块、引用、列表符号整片发橙。
-- 旧配置 nvim-treesitter 里 markdown 是 disable 的，旧版走 Vim 正则语法，实测为准：
--
--   标题 H1   -> deusGreenBold   #98c379 粗   (deus.vim L1154)
--   标题 H2   -> deusGreenBold   #98c379 粗   (L1155)
--   标题 H3   -> deusYellowBold  #fabd2f 粗   (L1156)
--   标题 H4   -> deusYellowBold  #fabd2f 粗   (L1157)
--   标题 H5   -> deusYellow      #fabd2f 不粗 (L1158)
--   标题 H6   -> deusYellow      #fabd2f 不粗 (L1159)
--   标题井号   -> deusOrange      #fe8019 不粗 (L1175)
--   代码/行内码-> deusAqua        #8ec07c      (L1161-1163)
--   引用块     -> deusGray        #928374      (L1165)
--   无序列表符 -> deusPurple      #C678DD      (L1166)
--   有序列表符 -> deusGray        #928374      (L1167)
--   链接 URL   -> deusPurple      #C678DD      (L1176)
--   链接文字   -> deusGray+下划线  #928374      (L1179)
--
-- 下面按这张表覆盖对应的 @markup.* 组。
-- 注：2026-12-20 这里曾写过一版"六层彩虹"的标题配色（青/浅橙/蜜黄/深橙/暗金/紫），
-- 那组十六进制值是 Tokyo Night 的，不是 deus 的，与旧版对不上；2026-12-26 按
-- deus.vim 原定义 + 0.9 实测更正为上面四档。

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
  -- 标题底色块原由 render-markdown 样式表管理（样式表与插件均已归档，插件 2027-01-01 整体停用），不在此定义。
}

-- 组名 -> 高亮属性
local overrides = {
  -- 标题分级：完全照 deus 对旧版遗留组的定义，一个字没改。
  -- 依据（deus.vim L1154-1159，实测 0.9+deus 解析结果一致）：
  --   markdownH1/H2 -> deusGreenBold  #98c379 粗
  --   markdownH3/H4 -> deusYellowBold #fabd2f 粗
  --   markdownH5/H6 -> deusYellow     #fabd2f 不粗
  --   markdownHeadingDelimiter -> deusOrange #fe8019 不粗（井号，见下）
  -- 旧配置 nvim-treesitter 里 markdown 是 disable 的，所以旧版走 Vim 正则语法，
  -- 看到的就是这四档颜色 + 单色井号。新版 TS 用 @markup.heading.N，故在此一一映射。
  ["@markup.heading"]   = { fg = palette.green, bold = true },
  ["@markup.heading.1"] = { fg = palette.green, bold = true },
  ["@markup.heading.2"] = { fg = palette.green, bold = true },
  ["@markup.heading.3"] = { fg = palette.yellow, bold = true },
  ["@markup.heading.4"] = { fg = palette.yellow, bold = true },
  ["@markup.heading.5"] = { fg = palette.yellow },
  ["@markup.heading.6"] = { fg = palette.yellow },
  -- regex 语法兜底组（TS 未挂载时生效）：直接与 deus 原定义一致
  ["markdownH1"] = { fg = palette.green, bold = true },
  ["markdownH2"] = { fg = palette.green, bold = true },
  ["markdownH3"] = { fg = palette.yellow, bold = true },
  ["markdownH4"] = { fg = palette.yellow, bold = true },
  ["markdownH5"] = { fg = palette.yellow },
  ["markdownH6"] = { fg = palette.yellow },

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

  -- 标题底色块（RenderMarkdownH1Bg..H6Bg）原由 render-markdown 样式表管理，
  -- 该样式表仍归档（插件 2027-01-01 整体停用并归档，见 plugins/markdown.lua）；这里仍不重复覆盖。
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