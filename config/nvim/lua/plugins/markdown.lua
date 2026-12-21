local render = require("config.markdown-render")

return {
  ---------------------------------------------------------------------
  -- 就地渲染：render-markdown.nvim
  -- 之前试过 markview.nvim，因为它在 Normal 模式挂 CursorMoved/CursorHold、
  -- 大文件下每次移动光标都要扫一遍缓冲区，拖慢了跟手性，所以移除了（见下）。
  -- 这个是同类功能，但机制不一样：
  --   · 只解析视口范围，不做全缓冲区扫描；
  --   · debounce 100ms，滚动/输入停下之后才更新标记；
  --   · anti-conceal，光标所在行始终显示原文，不用退出渲染也能直接改。
  -- 如果还是觉得光标发钝：把 enabled 改成 false，改完用 :RenderMarkdown enable
  -- 手动开，用完 :RenderMarkdown disable 关。
  ---------------------------------------------------------------------
  {
    "MeanderingProgrammer/render-markdown.nvim",
    ft = { "markdown" },
    dependencies = {
      "nvim-treesitter/nvim-treesitter",
      "nvim-tree/nvim-web-devicons",
    },
    -- heading / code / quote 样式来自 render.opts（见 config/markdown-render.lua）；
    -- 这里只覆盖运行行为与表格、颜色宏挂载。
    opts = vim.tbl_deep_extend("force", render.opts, {
      enabled = true,
      -- ready 状态下渲染，插入模式保持原始文本，避免边写边跳
      render_modes = { "n", "c", "t" },
      debounce = 100,
      -- 超过 10MB 整个不挂（经方那个 1.8MB 的文件在范围内）
      max_file_size = 10.0,
      -- 表体每个数据行之间也画横线（默认 false，只留竖线 + 表头/外框线）
      pipe_table = { grid = true },
      -- 叠加 $\color{COLOR}{TEXT}$ 颜色宏的就地渲染：隐藏外壳、内部按色上色。
      -- extends=true，不影响上面内置的标题/表格/代码等渲染。
      custom_handlers = {
        markdown = require("config.markdown-color"),
      },
    }),
  },

  ---------------------------------------------------------------------
  -- 就地渲染已移除（markview.nvim）
  -- 原因：它在 Normal 模式挂了 CursorMoved/CursorHold 回调，大文件下
  -- 每次光标移动都要检查缓冲区，实测是光标跟手性变差的主因之一；
  -- 且此前一直是"默认关闭、按 <leader>mv 手动开启"的用法，使用频率低。
  -- 需要时再装回即可（OXY2DEV/markview.nvim）。
  ---------------------------------------------------------------------

  ---------------------------------------------------------------------
  -- 浏览器预览：sammaji/markdown-preview.nvim
  -- 2026-12-15 从 iamcco/markdown-preview.nvim 切换过来。
  -- 原因：iamcco 最后提交 2024-07，261 个 issue 未处理；
  -- sammaji 是活跃 fork，服务端由 Node 换成 Rust 单二进制，
  -- 不再依赖 node_modules/yarn，Windows x64 有官方预编译。
  -- 命令名与 g:mkdp_* 变量名基本兼容，配置改成 opts = {} 形式。
  -- 回滚：备份见 markdown.lua.bak-1215-mkdp
  ---------------------------------------------------------------------
  {
    "sammaji/markdown-preview.nvim",
    cmd = { "MarkdownPreview", "MarkdownPreviewToggle", "MarkdownPreviewStop" },
    ft = { "markdown" },
    -- 不需要 build：插件自带 build.lua，lazy 会在安装/更新时自动跑
    opts = {
      theme = "dark",
      -- 覆盖官方默认主题里偏红的边线（引用竖线 / 分割线 / 页面边缘指示线），
      -- 改成中性灰，与旧版观感一致。文件里同时写了兜底的 !important 规则。
      theme_css = vim.fn.stdpath("config") .. "/mkdp-theme.css",
      -- 只在保存/离开插入模式/光标停顿时刷新，避免边打字边全量重渲染
      refresh_slow = 1,
      auto_start = 0,
      auto_close = 1,
      page_title = "${name}",
      preview_options = {
        disable_sync_scroll = 0,
        sync_scroll_type = "middle",
        front_matter = "hide",
        hide_yaml_meta = 1,
        content_editable = false,
        disable_filename = 0,
        -- Lua 空表会被当成 list，toc 这类选项表要用 vim.empty_dict()
        toc = vim.empty_dict(),
      },
    },
    -- <leader>mp / <leader>mT 由 whichkey_spec.lua 统一建
  },

  ---------------------------------------------------------------------
  -- 表格编辑（命令触发，不做 ft 懒加载以免重复触发 FileType）
  ---------------------------------------------------------------------
  {
    "dhruvasagar/vim-table-mode",
    cmd = { "TableModeToggle", "TableModeEnable", "TableModeDisable" },
    init = function()
      vim.g.table_mode_corner = "|"
      -- 这个插件有一堆默认映射挂在 <Leader>t 上：
      --   <Leader>tt → tableize（顶掉 ToggleTerm）
      --   <Leader>T  → tableize delimiter（顶掉 Treesitter 组）
      -- 两个开关都要关：disable_mappings 只管 <Leader>tm 那条，
      -- tableize 那两条由 disable_tableize_mappings 管，漏一个就还是会占键。
      -- 表格开关我们只用 <Leader>mt。
      vim.g.table_mode_disable_mappings = 1
      vim.g.table_mode_disable_tableize_mappings = 1
    end,
    config = function()
      -- <leader>mt 由 whichkey_spec.lua 统一建
    end,
  },

  ---------------------------------------------------------------------
  -- 列表自动续写
  ---------------------------------------------------------------------
  {
    "dkarter/bullets.vim",
    ft = { "markdown", "text", "gitcommit" },
    -- 显式声明命令：否则在非 markdown buffer 里按 <leader>mr/mx 会报 E492
    cmd = { "RenumberList", "RenumberSelection", "ToggleCheckbox" },
    init = function()
      vim.g.bullets_enabled_file_types = { "markdown", "text", "gitcommit", "scratch" }
      vim.g.bullets_checkbox_markers = " .ox"
      vim.g.bullets_outline_levels = { "num", "abc", "num", "abc" }
      -- 项目之间留一个空行（1=不留空行，2=一行空行）：回车续写下一条目时，
      -- 上一条目与新条目中间插一空行。
      vim.g.bullets_line_spacing = 2
      -- 关掉 bullets 自带的整表重排（它从 1 起编、删除不触发）；
      -- 有序列表的连贯编号由 config/markdown-list.lua 自定义模块负责。
      vim.g.bullets_renumber_on_change = 0
    end,
  },

  ---------------------------------------------------------------------
  -- 说明：不再使用 plasticboy/vim-markdown
  -- 它的 syntax/markdown.vim 会 runtime! syntax/html.vim 并嵌入 TeX/YAML，
  -- 实测单次打开 280KB 文档要 900 ms。内置 markdown 语法 + treesitter 已足够。
  ---------------------------------------------------------------------
}