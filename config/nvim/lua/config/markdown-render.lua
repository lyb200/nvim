-- render-markdown.nvim 的样式微调：标题层级背景、代码块、粗斜体。
--
-- 背景主题 deus 为深底（约 #2C323B，前景 #EBD2B2）。这里把插件内置高亮组
-- 显式覆盖成一套协调、深底可读的取值；颜色集中在下面 HLS 表，要调色只改这里。
-- 标题字号在终端里无法分级（字符等高），层级靠「加粗 + 配色 + 背景块 + 图标」区分。
--
-- 注意：删除线 ~~ 不在此开启——笔记里 ~ 是剂量区间（如 10~30g），会被误判，
-- 相关抑制保留在 autocmds.lua 的 PlainStrike 段。

local M = {}

--- 高亮组 -> 属性（fg / bg / bold / italic）
local HLS = {
  -- 标题 H1-H6：前景 + 图标
  RenderMarkdownH1 = { fg = "#B5E0A0", bold = true },
  RenderMarkdownH2 = { fg = "#8ECFC9", bold = true },
  RenderMarkdownH3 = { fg = "#C69BE0", bold = true },
  RenderMarkdownH4 = { fg = "#E08A80", bold = true },
  RenderMarkdownH5 = { fg = "#D8C07A", bold = true },
  RenderMarkdownH6 = { fg = "#9FB6C9", bold = true },
  -- 标题 H1-H6：整行背景（逐级一套低饱和深底，H1 也补底色，避免层级断层）
  RenderMarkdownH1Bg = { bg = "#42543C" },
  RenderMarkdownH2Bg = { bg = "#33414A" },
  RenderMarkdownH3Bg = { bg = "#3E3A4B" },
  RenderMarkdownH4Bg = { bg = "#473B38" },
  RenderMarkdownH5Bg = { bg = "#403D33" },
  RenderMarkdownH6Bg = { bg = "#34383F" },
  -- 引用竖线
  RenderMarkdownQuote = { fg = "#8FA88B" },
  -- 行内代码
  RenderMarkdownCodeInline = { bg = "#242A32", fg = "#8EC07C" },
  -- 复选框：未完成灰、已完成绿，状态不靠图标单维分辨
  RenderMarkdownUnchecked = { fg = "#8A8A8A" },
  RenderMarkdownChecked = { fg = "#7EC699" },
  -- 粗体 / 斜体（提亮前景，保留字重属性）
  ["@markup.strong"] = { fg = "#EBD2B2", bold = true },
  ["@markup.italic"] = { fg = "#C9B9A8", italic = true },
}

local function set_hl()
  for name, attrs in pairs(HLS) do
    pcall(vim.api.nvim_set_hl, 0, name, attrs)
  end
end

set_hl()
-- 切主题后重设一次（与 markdown-color.lua、插件 colors.lua 的做法一致）
vim.api.nvim_create_autocmd("ColorScheme", {
  group = vim.api.nvim_create_augroup("MarkdownRenderHl", { clear = true }),
  callback = set_hl,
})

--- render-markdown opts 片段，由 plugins/markdown.lua 合并进插件配置
M.opts = {
  heading = {
    -- 背景只铺内容宽度，不铺满整行
    width = "block",
    -- 图标内联在左侧，隐藏 # 外壳
    position = "overlay",
  },
  code = {
    width = "block",
    -- 代码块上下用细边框线（默认 hide，轮廓太弱）
    border = "thin",
    language_name = true,
    language_icon = true,
    -- 行内代码左右各留一格内边距
    inline_pad = 1,
  },
  quote = {
    -- 关闭块引用竖线渲染：行首始终保留原文 `>`，不再用 overlay 图标覆盖
    -- （旧配置 icon="┃"、repeat_linebreak=true 已移除）
    enabled = false,
  },
  -- 注意：不在此设 win_options.showbreak。repeat_linebreak 官方配套的
  -- showbreak='  ' 会被所有折行续行继承，普通段落也被缩进两格（normal 渲染态、
  -- 插入态切回 default 时正常）。笔记以普通段落/条文为主，故续行一律顶格，
  -- 不给引用竖线做全局让位；引用续行若竖线贴首字，再按需单独评估。
  checkbox = {
    -- 通用 Unicode 符号，不依赖 Nerd Font nonicons（默认 󰄱/󰱒 在本机缺字回退成空框）
    unchecked = { icon = "☐ ", highlight = "RenderMarkdownUnchecked" },
    checked = { icon = "☑ ", highlight = "RenderMarkdownChecked" },
  },
}

return M
