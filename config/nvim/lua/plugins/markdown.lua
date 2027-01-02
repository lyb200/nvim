return {
  ---------------------------------------------------------------------
  -- 就地渲染已整体停用：render-markdown.nvim（2027-01-01，作者：WorkBuddy）
  -- 原因：GUI 实测只要该 buffer 被渲染过，大文件 inccommand 替换预览
  -- 逐键由约 130–190 ms 升至 0.47–1.65 s（约 6.8×）；且渲染后删 autocmd、
  -- 清 extmark、conceallevel=0、运行时禁用均回不到基线，3000 行中等文件
  -- 也有约 1.55× 放大。用户拍板整体停用（选项 b）。
  -- 现状：spec 已删除，lazy-lock.json 无此条目；插件目录归档于
  --   state\backup\20270101-0915\removed\render-markdown.nvim（含 .git）
  -- 证据：archive\test\render-markdown-inccommand-perf-20270101.txt
  -- 颜色宏 \color{COLOR}{TEXT} 仍由独立模块 config/markdown-color.lua 上色，
  -- 不依赖本插件；queries 中 conceal 规则的清理保留（全局 conceallevel=0
  -- 下无副作用）。
  -- 回滚：把归档目录移回 data\nvim-data\lazy\，恢复备份的 markdown.lua
  -- 与 lazy-lock.json 中 render-markdown.nvim 条目即可离线还原。
  ---------------------------------------------------------------------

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
    -- 2027-01-01（WorkBuddy）：锁定 v0.3.2（commit 2e74c83a，安全更新——预览页
    -- 移除 HTML/SVG 脚本与内联事件处理器、Mermaid 强制 strict，服务端修
    -- serde_json 解析漏洞与 Tokio I/O 安全问题；官方 SHA256SUMS 校验通过）。
    -- 插件自带 build.lua，每次安装/更新都会联网下载服务端二进制，本机直连
    -- GitHub release 易超时；锁 tag 后 :Lazy update 不会无意触发构建，二进制
    -- 已归档于 state/vendor/markdown-preview.nvim/v0.3.2/ 可按需离线恢复
    -- （v0.3.1 归档保留作回滚）。
    -- 升级：显式改 tag → 经镜像下载 exe 校验入归档 → 跑 scripts/upgrade-check.ps1。
    tag = "v0.3.2",
    cmd = { "MarkdownPreview", "MarkdownPreviewToggle", "MarkdownPreviewStop" },
    ft = { "markdown" },
    -- 不需要 build：插件自带 build.lua，lazy 会在安装/更新时自动跑
    -- 兜底（2027-01-02）：:Lazy sync 的 git clean 会把未跟踪的服务端二进制
    -- app/bin/markdown-preview-win.exe 洗掉，:MarkdownPreview 随即尝试联网
    -- 下载（直连 GitHub 必失败，预览失效）。每次启动前从离线归档回填。
    init = function()
      local exe = vim.fn.stdpath("data") .. "/lazy/markdown-preview.nvim/app/bin/markdown-preview-win.exe"
      if vim.fn.filereadable(exe) == 0 then
        local src = "D:/neovim/state/vendor/markdown-preview.nvim/v0.3.2/markdown-preview-win.exe"
        if vim.fn.filereadable(src) == 1 then
          vim.fn.mkdir(vim.fn.fnamemodify(exe, ":h"), "p")
          vim.fn.writefile(vim.fn.readfile(src, "b"), exe, "b")
        end
      end
    end,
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
  -- Markdown 导出 PDF/预览：ywsrock/nvim-md-preview（2027-01-02，作者：WorkBuddy）
  -- 试用期安装，验证"md → PDF"效果；不行则卸载，恢复 markdown.lua.bak-0102-mdpreview。
  -- 安装方式：仓库经 gh-proxy 预克隆；二进制 v0.12.0 经 gh-proxy 预下载至
  --   data\nvim-data\nvim-md-preview\nvim-md-preview.exe（直连 GitHub 会超时，
  --   故不设 build 钩子，避免 :Lazy 更新时无意直连下载）。
  -- docx_engine="none"：暂不下载 pandoc/Typst（约几十 MB），PDF 走 Edge 无头
  --   打印（browser 引擎，Windows 自带 Edge）；DOCX/HTML/EPUB 导出需改回
  --   docx_engine="pandoc" 才可用。
  ---------------------------------------------------------------------
  {
    "ywsrock/nvim-md-preview",
    -- 只列 MdPreview* 原生命令：MarkdownPreview 系别名不再作为 lazy 触发器，
    -- 避免 <leader>mp（:MarkdownPreview）把本插件和 sammaji 一起加载（2027-01-02）
    cmd = {
      "MdPreview", "MdPreviewStop", "MdPreviewDiff",
      "MdPreviewExport", "MdPreviewInfo", "MdPreviewInstall",
    },
    -- 兜底（2027-01-02）：运行期二进制不在 git 跟踪范围，换机/清理后可能缺失；
    -- 启动时从 state/vendor 离线归档回填（归档与 SHA-256 见 manifest.json）。
    init = function()
      local exe = vim.fn.stdpath("data") .. "/nvim-md-preview/nvim-md-preview.exe"
      if vim.fn.filereadable(exe) == 0 then
        local vendor = vim.fn.fnamemodify(vim.fn.stdpath("state"), ":h") .. "/vendor"
        local src = vendor .. "/nvim-md-preview/v0.12.0/nvim-md-preview.exe"
        if vim.fn.filereadable(src) == 1 then
          vim.fn.mkdir(vim.fn.fnamemodify(exe, ":h"), "p")
          vim.fn.writefile(vim.fn.readfile(src, "b"), exe, "b")
        end
      end
    end,
    config = function()
      require("md_preview").setup({
        -- 显式带 .exe：默认值无扩展名，Windows 下依赖 CreateProcess 兜底，写明更稳
        binary = vim.fn.stdpath("data") .. "/nvim-md-preview/nvim-md-preview.exe",
        -- 兼容 markdown-preview.nvim 惯例：g:md_preview_auto_open=0 时不自动开浏览器
        auto_open = vim.g.md_preview_auto_open ~= 0,
        -- 去掉标题左侧竖线 + 段首缩进两字符的覆盖样式（见 md-preview.css）
        custom_css = vim.fn.stdpath("config") .. "/md-preview.css",
        -- 诊断日志（2027-01-02）：记录启动/停止/导出成败与二进制 stderr。
        -- 导出失败的技术详情只经 _on_export_done 一闪而过，落盘才能离线排查
        -- 本机展开：D:/neovim/state/nvim-data/md-preview.log（stdpath('state')
        -- 自带 nvim-data 层，不是 D:/neovim/state/md-preview.log）
        log_file = vim.fn.stdpath("state") .. "/md-preview.log",
        export = {
          docx_engine = "none", -- 试用期不下载 pandoc，见上方注释
        },
      })
      -- 删除本插件在 plugin/*.lua 里无条件注册的全局别名命令，把
      -- :MarkdownPreview/:MarkdownPreviewStop/:MarkdownPreviewToggle 让回给
      -- sammaji/markdown-preview.nvim（它的同名命令是 buffer-local，仅作用于
      -- markdown buffer，不受这里的全局删除影响）。
      -- 本插件的预览/导出一律走 MdPreview 系命令（md-export.lua 适配层同）。
      -- 若删除时不读本注释：全局命令删除只影响"非 markdown buffer 里直接
      -- 敲 :MarkdownPreview"的场景，行为可接受（本插件也不支持非 md 文件）。
      for _, name in ipairs({ "MarkdownPreview", "MarkdownPreviewStop", "MarkdownPreviewToggle" }) do
        pcall(vim.api.nvim_del_user_command, name)
      end
    end,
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