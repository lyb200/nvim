return {
  ---------------------------------------------------------------------
  -- 主题：与旧环境完全一致（deus），插件目录直接复用旧环境的 vim-deus
  ---------------------------------------------------------------------
  {
    -- 本地目录插件必须放在 lazy 的 root（data/nvim-data/lazy）之外。
    -- 放在里面时 lazy 会把它当成自己管理的远程插件，而它没有 .git，
    -- 写 lazy-lock.json 时 Git.info 返回 nil，assert 直接崩（E5113），
    -- 顺带把 lock 文件写成半截 "{" —— 之前那次崩溃就是这么来的。
    dir = "D:/neovim/local/vim-deus",
    name = "vim-deus",
    priority = 1000,
    lazy = false,
    config = function()
      vim.o.background = "dark"
      pcall(vim.cmd.colorscheme, "deus")
    end,
  },

  ---------------------------------------------------------------------
  -- 图标
  ---------------------------------------------------------------------
  { "nvim-tree/nvim-web-devicons", lazy = true },

  ---------------------------------------------------------------------
  -- 状态栏
  ---------------------------------------------------------------------
  {
    "nvim-lualine/lualine.nvim",
    event = "VeryLazy",
    config = function()
      local icons = require("config.icons")

      -- 分支图标用旧版金色 #E8AB53（旧版 SLGitIcon），仅图标着色，分支名用默认色。
      -- 注意：这些自定义组必须自带 bg，否则 %#X# 处是透明底，会透出编辑区 #2C323B
      -- （实测过：只给 fg 时 main / +0~0-0 那几段比栏底色亮一档，很明显）。
      vim.api.nvim_set_hl(0, "SLGitIcon", { fg = "#E8AB53", bg = "#1e1e1e" })
      -- 改动计数配色：新增绿 / 修改琥珀黄 / 删除红。
      vim.api.nvim_set_hl(0, "SLDiffAdd", { fg = "#7ee787", bg = "#1e1e1e" })
      vim.api.nvim_set_hl(0, "SLDiffChange", { fg = "#e5c07b", bg = "#1e1e1e" })
      vim.api.nvim_set_hl(0, "SLDiffDelete", { fg = "#ff7b72", bg = "#1e1e1e" })
      -- 栏体默认组：自定义组结束后用它复位，不用 %*（%* 复位到全局默认，那个是透明的）。
      vim.api.nvim_set_hl(0, "SLBar", { fg = "#ebdbb2", bg = "#1e1e1e" })

      -- 分隔线：旧版不是用 lualine 的 component_separators，而是手工把
      -- "%#SLSeparator#│%*" 塞进组件；颜色 #808080 也照旧版 SLSeparator。
      local SEP_FG = "#808080"
      vim.api.nvim_set_hl(0, "SLSeparator", { fg = SEP_FG })

      -- 整条状态栏统一底色：旧版实测就是 #1E1E1E（拿旧版截图逐行取色得到，
      -- 不是猜的：旧栏带 y=3..44 全是 #1E1E1E，上下才是编辑区 #2C323B），
      -- 比编辑区更暗一档，栏和编辑区自然分界。旧版各区同底色、只靠竖线分区。
      local BAR_BG = "#1e1e1e"
      local BAR_FG = "#ebdbb2"
      local function section(fg, bg)
        return { fg = fg or BAR_FG, bg = bg or BAR_BG }
      end
      local theme = {
        normal   = { a = section(), b = section(), c = section(), x = section(), y = section(), z = section() },
        insert   = { a = section(), b = section(), c = section(), x = section(), y = section(), z = section() },
        visual   = { a = section(), b = section(), c = section(), x = section(), y = section(), z = section() },
        replace  = { a = section(), b = section(), c = section(), x = section(), y = section(), z = section() },
        command  = { a = section(), b = section(), c = section(), x = section(), y = section(), z = section() },
        terminal = { a = section(), b = section(), c = section(), x = section(), y = section(), z = section() },
        inactive = { a = section(), b = section(), c = section(), x = section(), y = section(), z = section() },
      }

      -- 旧版各模式的色块颜色（nvim-qt 时的 mode_color 表），模式块与行号块共用。
      local mode_color = {
        n = "#569cd6", i = "#6a9955", v = "#c586c0", V = "#c586c0", ["\22"] = "#c586c0",
        c = "#4ec9b0", s = "#ce9178", S = "#ce9178", ic = "#dcdcaa",
        R = "#d16969", Rv = "#d16969", r = "#d16969",
        rm = "#4ec9b0", ["r?"] = "#4ec9b0", ["!"] = "#4ec9b0", t = "#d7ba7d",
      }
      local function mode_bg()
        return mode_color[vim.fn.mode()] or "#569cd6"
      end
      local function mode_block()
        return { fg = "#252525", bg = mode_bg(), gui = "bold" }
      end

      -- 窗口宽度门槛（列）：状态栏装不下时按重要性逐级让步，
      -- 先摘文件类型，再摘缩进指示和改动计数；模式/分支/诊断/进度/行列始终保留。
      -- 门槛贴着实际需要定，不是随手取整：整条栏的可见内容约 55 列
      -- （左段模式+分支+诊断+计数约 32，右段缩进+文件类型+进度+行列约 24），
      -- 所以 100 列还远没到装不下的程度，只有 ≤70 列才开始挤。
      local MIN_DIFF = 80      -- 改动计数：与旧版一致的门槛
      local MIN_SPACES = 60    -- 缩进指示：窄于此连它一起摘
      local MIN_FILETYPE = 70  -- 文件类型：最先让步
      local function wider_than(n)
        return vim.fn.winwidth(0) > n
      end
      local function show_filetype()
        return wider_than(MIN_FILETYPE)
      end
      local function show_spaces()
        return wider_than(MIN_SPACES)
      end
      local function show_diff()
        return wider_than(MIN_DIFF)
      end

      -- 竖线分隔组件：padding 为 0，靠左右邻居各自的 1 格 padding 撑出空隙，
      -- 效果与旧版一样是"│"两侧各一格（之前自己再加 1+1 会显得过宽）。
      -- 传 cond 时跟隔壁组件同进退，否则邻居隐藏后会剩一根悬空竖线贴在中间。
      local function sep(opts)
        local comp = { function() return "│" end, color = { fg = SEP_FG, bg = BAR_BG }, padding = 0 }
        if opts and opts.cond then
          comp.cond = opts.cond
        end
        return comp
      end

      local branch = {
        "branch",
        icons_enabled = true,
        -- 图标组结束后用 %#SLBar# 复位（%* 会复位到透明的全局默认组）。
        icon = "%#SLGitIcon#\238\156\165%#SLBar#",
        colored = false,
        padding = 1,
      }

      -- 诊断：常显 ×(error 红) / !(warn 黄)，只列 error/warn，0 也显示。
      local diagnostics = {
        "diagnostics",
        sources = { "nvim_diagnostic" },
        sections = { "error", "warn" },
        symbols = {
          error = icons.diagnostics.Error .. " ",
          warn = icons.diagnostics.Warning .. " ",
        },
        colored = true,
        padding = 1,
        update_in_insert = false,
        always_visible = true,
      }

      -- 改动计数：自定义函数组件，0 也常显（同诊断）。
      -- 符号 +(新增) ~(修改) -(删除)，取数读 gitsigns 状态字典；
      -- 字典字段 added/changed/removed，modified 对应 changed；字典缺失按 0 计。
      -- 窗口窄于 MIN_DIFF 列时整段隐藏（与旧版一致）：挂 cond，函数里再判一次做双保险
      -- （headless 实测：winwidth=60 不出现 +0，120 则出现）。
      local diff = {
        function()
          if not show_diff() then
            return ""
          end
          local dict = vim.b.gitsigns_status_dict
          local added = (dict and dict.added) or 0
          local modified = (dict and dict.changed) or 0
          local removed = (dict and dict.removed) or 0
          local items = {
            { hl = "SLDiffAdd", sym = "+", n = added },
            { hl = "SLDiffChange", sym = "~", n = modified },
            { hl = "SLDiffDelete", sym = "-", n = removed },
          }
          local out = {}
          for _, it in ipairs(items) do
            -- 每个符号用 %#组# 上色后回 %#SLBar# 复位；不要用 %*（见文件头注释）。
            out[#out + 1] = string.format("%%#%s#%s%d%%#SLBar#", it.hl, it.sym, it.n)
          end
          return table.concat(out, " ")
        end,
        cond = show_diff,
        padding = 1,
      }

      -- 缩进宽度：旧版这里是 "spaces: N"（取 shiftwidth），用来顶替新版的
      -- encoding(utf-8) 和 fileformat(windows 图标)——那两个对这本笔记没用，
      -- 而 tabstop/shiftwidth 不一致时缩进层级会错，看得见才有意义。
      -- "spaces: N" 占 9 格，窗口一窄就被截，改成图标 + 数字只占 3 格。
      -- 图标用 nerd-font 的 U+F03C（indent 缩进符号），比 U+21E5 ⇥ 顺眼；
      -- 字形覆盖已用 fontTools 扫 cmap 确认 AgaveNFMono 含此码位（SimSun 不含，故不靠回退）。
      local spaces = {
        function()
          if not show_spaces() then
            return ""
          end
          local sw = vim.bo.shiftwidth
          if sw == 0 then
            sw = vim.bo.tabstop
          end
          return vim.fn.nr2char(0xF03C) .. " " .. sw
        end,
        cond = show_spaces,
        padding = 1,
      }

      -- 文件类型（图标 + 名字）：窄窗口第一个让步，连图标一起隐藏。
      local filetype = {
        "filetype",
        icons_enabled = true,
        cond = show_filetype,
        padding = 1,
      }

      -- 进度：旧版是裸百分数，lualine 内置 progress 组件会把首行/末行换成
      -- "Top"/"Bot"（components/progress.lua 里写死的），所以自己算百分比。
      -- 注意：% 在 statusline 里是转义符，必须输出 "70%%"，直接写 "70%" 会让
      -- lualine 写 statusline 选项时报 E539（% 后面是空格属于非法项），整条栏变空。
      local progress = {
        function()
          local cur = vim.fn.line(".")
          local total = vim.fn.line("$")
          if total <= 0 then
            return "0%%"
          end
          return string.format("%d%%%%", math.floor(cur / total * 100))
        end,
        padding = 1,
      }

      require("lualine").setup({
        options = {
          theme = theme,
          component_separators = { left = "", right = "" },
          section_separators = { left = "", right = "" },
          globalstatus = true,
          disabled_filetypes = { statusline = { "alpha", "dashboard" } },
        },
        sections = {
          -- 左：模式(色块)、分支、诊断、改动 —— 旧版这四项之间没有竖线，
          -- 是连成一片的（用户明确要求 main 与 ×0 !0 之间不要分隔）。
          lualine_a = { { "mode", color = mode_block } },
          lualine_b = { branch, diagnostics, sep({ cond = show_diff }), diff },
          lualine_c = {},
          -- 右：缩进 │ 文件类型 │ 进度 │ 行:列(色块)
          -- 竖线只留这一处，与旧版一致（spaces: 4 │ markdown）。
          -- 去掉 encoding / fileformat：旧版没有，且会画出 utf-8 和一个 Windows 图标。
          -- 窄窗口：文件类型先隐藏，竖线跟着一起走；再窄则缩进也隐藏。
          lualine_x = { spaces, sep({ cond = show_filetype }), filetype },
          -- 进度：旧版是裸百分数，见上面 progress 组件的说明。
          lualine_y = { progress },
          lualine_z = { { "location", color = mode_block } },
        },
        extensions = { "nvim-tree", "quickfix" },
      })
    end,
  },

  ---------------------------------------------------------------------
  -- buffer 标签栏
  ---------------------------------------------------------------------
  {
    "akinsho/bufferline.nvim",
    event = "VeryLazy",
    dependencies = "nvim-tree/nvim-web-devicons",
    config = function()
      require("bufferline").setup({
        options = {
          mode = "buffers",
          numbers = "none",
          indicator = { style = "underline" },
          buffer_close_icon = "",
          modified_icon = "●",
          close_icon = "",
          show_buffer_icons = true,
          show_buffer_close_icons = true,
          separator_style = "thin",
          always_show_bufferline = false,
          offsets = {
            { filetype = "NvimTree", text = "EXPLORER", highlight = "Directory", text_align = "left" },
          },
        },
      })
      -- 关闭单个 buffer，不破坏窗口布局
      vim.keymap.set("n", "<leader>bd", "<cmd>Bdelete!<cr>", { silent = true, desc = "Close buffer" })
      vim.keymap.set("n", "<leader>bo", "<cmd>BufferLineCloseOthers<cr>", { silent = true, desc = "Close others" })
    end,
  },

  ---------------------------------------------------------------------
  -- 启动页
  ---------------------------------------------------------------------
  {
    "goolord/alpha-nvim",
    -- 启动即加载：alpha 自己在 setup 里注册了 VimEnter 自动启动，
    -- 如果插件等到 VimEnter 才加载，那个 autocmd 还没注册，就错过了。
    -- 所以这里不能懒加载，否则开始页面永远不出现。
    lazy = false,
    dependencies = { "nvim-tree/nvim-web-devicons" },
    config = function()
      local alpha = require("alpha")
      local dashboard = require("alpha.themes.dashboard")
      local icons = require("config.icons")

      -- nvim-qt 0.2.20 在 175% 缩放屏上，上报给 nvim 的列数虚高约 1.73 倍：
      -- 窗口 871px 报 84 列、1111px 报 107 列，而实际只画得出约 48 / 62 列
      -- （每列固定约 17.9px）。直接按上报列数居中，left 会多算一倍多，
      -- 整块内容被推出右边界 —— 这就是"首页偏左/被裁"的成因。
      -- 折回真实列数后再交给 alpha 居中，各尺寸窗口都能居中。
      -- Neovide 同样虚高：1299px 窗口下 &columns 报 73，但 alpha 读到的
      -- win_width 是 126，按 126 算 left≈32 列，整块被推到右侧越界。
      -- 说明两个前端在这台 175% 缩放的机器上都要折回 1.73。
      -- 实测两个前端上报的列数都是准的，不需要折回：
      --   nvim-qt 窗口 1944px 报 106 列（18.34px/列）
      --   Neovide 窗口 1600px 报 91 列（17.58px/列）
      -- 此前按 1.73 折回，是因为当时只在 1111px 左右的小窗口里校对过，
      -- 把窗口自身尺寸造成的溢出误判成了列数虚高。折回后 win_width 只剩
      -- 61 列，居中偏移被压到 6 列，整块内容就贴到了左边。
      local DPI_COMP = 1.0
      local orig_align_center = alpha.align_center
      alpha.align_center = function(tbl, state)
        local saved = state.win_width
        state.win_width = math.max(1, math.floor(saved / DPI_COMP))
        local centered, left = orig_align_center(tbl, state)
        state.win_width = saved
        return centered, left
      end

      -- 与旧配置完全相同的 ASCII 标题
      -- 注意：每行末尾的空格必须去掉。alpha 的居中是按「最长行」算的，
      -- 若各行尾部补满空格，最长行会被撑到同一宽度，图形本身却靠左，
      -- 居中后左留白明显少于右留白，看起来就是"没居中"。
      dashboard.section.header.val = vim.tbl_map(function(s)
        return (s:gsub("%s+$", ""))
      end, {
        [[                               __                ]],
        [[  ___     ___    ___   __  __ /\_\    ___ ___    ]],
        [[ / _ `\  / __`\ / __`\/\ \/\ \\/\ \  / __` __`\  ]],
        [[/\ \/\ \/\  __//\ \_\ \ \ \_/ |\ \ \/\ \/\ \/\ \ ]],
        [[\ \_\ \_\ \____\ \____/\ \___/  \ \_\ \_\ \_\ \_\]],
        [[ \/_/\/_/\/____/\/___/  \/__/    \/_/\/_/\/_/\/_/]],
      })

      dashboard.section.buttons.val = {
        -- 2026-12-27：f / t 不直接调 :Telescope（它按 cwd 搜，而任务栏启动时
        -- cwd 是 D:\neovim\launchers，结果只列出几个 exe、grep 永远 0 条）。
        -- 改走 config/workroot.lua 算出的工作根。
        dashboard.button("f", icons.documents.Files .. "   Find file", "<cmd>lua require('config.workroot').find_files()<cr>"),
        dashboard.button("e", icons.ui.NewFile .. "   New file", "<cmd>enew<cr>"),
        dashboard.button("p", icons.git.Repo .. "   Find project", "<cmd>lua require('config.picker').projects()<cr>"),
        -- 2027-01-01（WorkBuddy）：r 原为 <cmd>Telescope oldfiles<cr>，绕过了 picker
        -- 适配层（fzf 后端下会拉起 telescope+plenary）；改走同一适配层。
        dashboard.button("r", icons.ui.History .. "   Recent files", "<cmd>lua require('config.picker').oldfiles()<cr>"),
        dashboard.button("t", icons.ui.List .. "   Find text", "<cmd>lua require('config.workroot').live_grep()<cr>"),
        dashboard.button("c", icons.ui.Gear .. "   Config", "<cmd>e D:/neovim/config/nvim/init.lua<cr>"),
        dashboard.button("q", icons.diagnostics.Error .. "   Quit", "<cmd>qa<cr>"),
      }

      local function footer()
        local version = vim.version()
        local print_version = "v" .. version.major .. "." .. version.minor .. "." .. version.patch
        local datetime = os.date("%Y/%m/%d %H:%M:%S")
        return "\n\nNeovim " .. print_version .. " " .. datetime
      end

      dashboard.section.footer.val = footer()
      dashboard.section.footer.opts.hl = "Type"
      dashboard.section.header.opts.hl = "Include"
      dashboard.section.buttons.opts.hl = "Keyword"
      dashboard.opts.opts.noautocmd = true

      -- 各区块按（折回后的）真实列数居中。
      dashboard.section.header.opts.position = "center"
      dashboard.section.buttons.opts.position = "center"
      dashboard.section.footer.opts.position = "center"

      alpha.setup(dashboard.opts)
      vim.cmd([[autocmd FileType alpha setlocal nofoldenable]])

      -- 首页别横向滚动：alpha 的 buttons 行比 header 长，nowrap 时视口会
      -- 自动横向跟光标，整块内容就被推歪。这里固定住视口。
      --
      -- 注意：下面这些全是「窗口局部」选项，而 alpha 用的就是启动时那唯一的
      -- 窗口，之后 :e 打开正文会复用同一个窗口、继承这里的值。所以关掉行号
      -- 和符号列之后，正文左侧就没有 gutter 了，文字直接贴到窗口边上。
      -- 因此离开 alpha buffer 时必须还原成全局值，见下方 BufLeave。
      local alpha_opts = {
        wrap = true,
        sidescrolloff = 0,
        scrolloff = 0,
        -- 首页不该带行号/符号列/120 列竖线
        number = false,
        relativenumber = false,
        signcolumn = "no",
        colorcolumn = "",
        -- eob / lastline 必须是单个字符；Lua 里直接写空格，不能写 "\\ "（那是两个字符）
        fillchars = "eob: ,lastline: ",
      }
      local alpha_opt_keys = {
        "wrap", "sidescrolloff", "scrolloff", "number",
        "relativenumber", "signcolumn", "colorcolumn", "fillchars",
      }

      local function apply_alpha_opts()
        for k, v in pairs(alpha_opts) do
          vim.wo[k] = v
        end
      end

      local function restore_win_opts()
        -- 用启动时的基准值还原，而不是 vim.o[k]：实测首页显示后全局值
        -- 也被改了（go:number=false），现读只会把错误值再抄一遍。
        local base = vim.g.base_win_opts or {}
        local ft = vim.bo.filetype
        -- 120 列竖线只给代码类文件。markdown 是中文长行笔记，一屏几百列，
        -- 那条线会一直压在正文中间挡字，所以这类文件一律不画。
        local no_guide = {
          markdown = true, ["markdown.pandoc"] = true,
          text = true, gitcommit = true,
        }
        for _, k in ipairs(alpha_opt_keys) do
          if base[k] ~= nil then
            local v = base[k]
            if k == "colorcolumn" then
              v = no_guide[ft] and "" or v
              -- 只设窗口局部：全局值来回改会波及其它还没有自己窗口的文件
              pcall(function()
                vim.wo[k] = v
              end)
            else
              pcall(function()
                vim.go[k] = v
              end)
              pcall(function()
                vim.wo[k] = v
              end)
            end
          end
        end
      end

      local function reset_view()
        if vim.bo.filetype ~= "alpha" then
          return
        end
        apply_alpha_opts()
        pcall(vim.fn.winrestview, { leftcol = 0, topline = 1 })
      end

      -- 从首页切到正文时把窗口选项交还基准值，否则正文会丢掉行号列、
      -- 符号列、scrolloff、colorcolumn，看起来就是左右没了边距。
      --
      -- 不依赖「离开 alpha」这个事件：alpha 的 FileType 在本文件注册 autocmd
      -- 之前就触发了，标记法会漏；从首页点「Find file」还要经过 Telescope
      -- 浮窗，BufLeave 那一刻的窗口也不是最终显示文件的窗口。
      -- 所以直接按当前 buffer 类型判断，进普通文件就校正一次（幂等，开销可忽略）。
      local no_restore_ft = {
        alpha = true, help = true, terminal = true,
        qf = true, quickfix = true, lazy = true, mason = true,
        noice = true, NvimTree = true, oil = true,
        TelescopePrompt = true, TelescopeResults = true, TelescopePreview = true,
      }

      vim.api.nvim_create_autocmd({ "BufEnter", "BufWinEnter" }, {
        callback = function()
          local ft = vim.bo.filetype
          if ft == "alpha" then
            -- 切回首页时重新收起 gutter
            apply_alpha_opts()
          elseif not no_restore_ft[ft] then
            restore_win_opts()
          end
        end,
      })

      vim.api.nvim_create_autocmd("FileType", {
        pattern = "alpha",
        callback = function()
          reset_view()
          -- 左下角那串占位符由 apply_alpha_opts 里的 fillchars 处理，
          -- 这里不再重复设置（nvim-qt 0.2.20 前端固定画 "~"，改不动）。
          vim.schedule(reset_view)
          -- 启动瞬间前端还没把窗口尺寸报准，alpha 首帧会按错的宽度排版
          -- （Neovide 下首页被推到右侧、要按几次 Enter 才回正）。
          -- 这里在尺寸稳定后的几个时间点各重绘一次，首帧就该是正的。
          for _, delay in ipairs({ 60, 240, 700, 1500 }) do
            vim.defer_fn(function()
              if vim.bo.filetype ~= "alpha" then
                return
              end
              pcall(function()
                require("alpha").redraw()
              end)
              reset_view()
            end, delay)
          end
        end,
      })

      -- 窗口尺寸变化时重算布局。
      -- alpha 自带 redraw_on_resize，但在这套配置下没生效（画面停在旧尺寸
      -- 算出来的位置，窗口拖大就显得靠左）。这里显式监听 VimResized，
      -- 节流后调 alpha.redraw()。它走 alpha.draw()，重设 buffer 行内容，
      -- 不会像 :AlphaRedraw 那样把首页清成空白。
      local resize_timer = nil
      vim.api.nvim_create_autocmd("VimResized", {
        callback = function()
          if vim.bo.filetype ~= "alpha" then
            return
          end
          if resize_timer then
            pcall(function()
              resize_timer:stop()
              resize_timer:close()
            end)
          end
          resize_timer = (vim.uv or vim.loop).new_timer()
          resize_timer:start(120, 0, vim.schedule_wrap(function()
            if vim.bo.filetype == "alpha" then
              pcall(function()
                require("alpha").redraw()
              end)
              reset_view()
            end
          end))
        end,
      })

      -- 首页在 nvim-qt 下为什么需要换算见文件开头的 SCALE 说明。
      -- 换算之后标题/按钮/页脚会一起按真实可见列数居中，视觉上是对齐的；
      -- 窗口缩放时 alpha 会重新计算，不需要额外重绘。
    end,
  },

  ---------------------------------------------------------------------
  -- 缩进参考线
  ---------------------------------------------------------------------
  {
    "lukas-reineke/indent-blankline.nvim",
    main = "ibl",
    event = { "BufReadPost", "BufNewFile" },
    opts = {
      indent = { char = "│", tab_char = "│" },
      scope = { enabled = false },
      exclude = {
        filetypes = {
          "alpha", "help", "dashboard", "neo-tree", "TelescopePrompt",
          "NvimTree", "lazy", "mason", "markdown", "markdown.pandoc", "text",
          "terminal", "toggleterm",
        },
      },
    },
  },

  ---------------------------------------------------------------------
  -- 通知：snacks.notifier 实现（接口仍是 vim.notify，主配置不动）
  -- 2026-12-31 替换已停滞的 rcarriga/nvim-notify（最后推送 2025-09-06）。
  -- snacks 默认启用 12 个模块，这里仅留 notifier，其余逐个显式关闭，
  -- 避免与 alpha / nvim-tree / ibl / neoscroll 及既有键位冲突。
  -- 2027-01-01：按上游建议改 lazy=false + priority=1000，避免 VeryLazy 导致
  -- 早期通知（启动报错/异步任务完成）在 notifier 就绪前丢失。
  ---------------------------------------------------------------------
  {
    "folke/snacks.nvim",
    lazy = false,
    priority = 1000,
    opts = {
      bigfile = { enabled = false },
      dashboard = { enabled = false },
      explorer = { enabled = false },
      indent = { enabled = false },
      image = { enabled = false },
      input = { enabled = false },
      picker = { enabled = false },
      quickfile = { enabled = false },
      scope = { enabled = false },
      scroll = { enabled = false },
      statuscolumn = { enabled = false },
      words = { enabled = false },
      notifier = {
        enabled = true,
        timeout = 2000,
        width = { min = 30, max = 50 },
        style = "fancy",
        -- 当前等宽字体不含 Nerd Font 私有码位，统一用纯文字标签避免豆腐块
        icons = {
          error = "[E] ",
          warn = "[W] ",
          info = "[I] ",
          debug = "[D] ",
          trace = "[T] ",
        },
      },
    },
  },

  ---------------------------------------------------------------------
  -- which-key：按键提示
  ---------------------------------------------------------------------
  {
    "folke/which-key.nvim",
    event = "VeryLazy",
    opts = {
      -- 原来用 "helix"：强制单列、靠左、窄而高。换成 classic 的多列布局后，
      -- 条目横向铺开，宽高比是「宽 > 高」，跟旧版看着一致。
      preset = "classic",
      delay = 300,
      icons = {
        breadcrumb = "",
        separator = "->",
        -- 默认的修饰键 / 功能键 / 方向键图标是 Nerd Font 私有码位，当前等宽字体里
        -- 渲染成豆腐块方框（方框+字母，认不出是 <C-a>）。全部改成纯文字标签。
        keys = {
          C = "Ctrl-",
          M = "Alt-",
          S = "Shift-",
          CR = "Enter",
          Esc = "Esc",
          BS = "BS",
          Space = "Space",
          Tab = "Tab",
          Up = "Up",
          Down = "Down",
          Left = "Left",
          Right = "Right",
          F1 = "F1",
          F2 = "F2",
          F3 = "F3",
          F4 = "F4",
          F5 = "F5",
          F6 = "F6",
          F7 = "F7",
          F8 = "F8",
          F9 = "F9",
          F10 = "F10",
          F11 = "F11",
          F12 = "F12",
        },
      },
      win = { border = "rounded", padding = { 0, 1 } },
      layout = {
        align = "center",
        spacing = 3,
        -- 不限制宽度：which-key 按终端可用宽度自动分列，条目平铺成「宽 > 高」的块。
        -- 一旦写死 max，就只排得下一列，又变成又窄又高的竖条。
        width = { min = 30 },
      },
      -- 单键前缀（空格、s、\）默认不在 which-key 的自动触发器里：它的规则是
      -- 「单字母前缀只对 g / z 自动弹窗」，否则每次按 c、d、y 都会卡一下。
      -- 结果是按空格、s、\ 都不弹菜单。下面把要弹的单键前缀显式声明出来。
      triggers = {
        { "<auto>", mode = "nxso" },
        { "<leader>", mode = "n" },
        { "s", mode = "n" },
        { "\\", mode = "n" },
        { ",", mode = "i" },
      },
      spec = {},
    },
    config = function(_, opts)
      local wk = require("which-key")
      wk.setup(opts)
      require("config.whichkey_spec").keys()
    end,
  },

  ---------------------------------------------------------------------
  -- 跳转计数（f/t 提示）
  ---------------------------------------------------------------------
  {
    "j-hui/fidget.nvim",
    event = "LspAttach",
    opts = { notification = { window = { winblend = 0 } } },
  },

  ---------------------------------------------------------------------
  -- 滚动动画
  ---------------------------------------------------------------------
  {
    "karb94/neoscroll.nvim",
    event = "VeryLazy",
    opts = {
      mappings = { "<C-u>", "<C-d>", "<C-b>", "<C-f>", "<C-y>", "<C-e>", "zt", "zz", "zb" },
      hide_cursor = true,
      stop_eof = true,
      respect_scrolloff = false,
      cursor_scrolls_alone = true,
      easing_function = nil,
      pre_hook = nil,
      post_hook = nil,
    },
  },

  ---------------------------------------------------------------------
  -- 全屏专注
  ---------------------------------------------------------------------
  {
    "folke/zen-mode.nvim",
    cmd = { "ZenMode" },
    opts = {
      window = { backdrop = 95, width = 120, options = { signcolumn = "no", number = false, relativenumber = false } },
      plugins = { gitsigns = { enabled = true }, twilight = { enabled = false }, kitty = { enabled = false } },
    },
  },

  ---------------------------------------------------------------------
  -- 顶部上下文条（替代 nvim-gps + 自制 winbar）
  ---------------------------------------------------------------------
  {
    "SmiteshP/nvim-navic",
    event = "LspAttach",
    opts = {
      separator = " > ",
      highlight = true,
      depth_limit = 5,
      icons = { File = "", Module = "", Namespace = "", Package = "", Class = "", Method = "", Property = "", Field = "", Constructor = "", Enum = "", Interface = "", Function = "", Variable = "", Constant = "", String = "", Number = "", Boolean = "", Array = "", Object = "", Key = "", Null = "", EnumMember = "", Struct = "", Event = "", Operator = "", TypeParameter = "" },
    },
    config = function(_, opts)
      require("nvim-navic").setup(opts)
      -- 有 LSP 上下文时显示在 winbar
      vim.api.nvim_create_autocmd("LspAttach", {
        callback = function(args)
          local client = vim.lsp.get_client_by_id(args.data.client_id)
          if client and client.server_capabilities.documentSymbolProvider then
            require("nvim-navic").attach(client, args.buf)
            vim.wo.winbar = "%{%v:lua.require'nvim-navic'.get_location()%}"
          end
        end,
      })
    end,
  },
}
