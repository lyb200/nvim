return {
  ---------------------------------------------------------------------
  -- 括号自动配对
  ---------------------------------------------------------------------
  {
    "windwp/nvim-autopairs",
    event = "InsertEnter",
    opts = {
      check_ts = true,
      ts_config = { lua = { "string", "source" }, javascript = { "string", "template_string" } },
      fast_wrap = {},
      -- 退格键由 config/cnpairs.lua 统一接管（中文全角配对也归它判断），
      -- 关掉插件自带的 <BS> 映射，否则插件加载时会覆盖掉那一层
      map_bs = false,
    },
  },

  ---------------------------------------------------------------------
  -- 包围/删除成对符号
  ---------------------------------------------------------------------
  {
    "kylechui/nvim-surround",
    version = "*",
    event = "VeryLazy",
    opts = {
      -- 曾经给中文符号配过别名（C/Q/W/L/J/K/F）来 ys 包裹，后来撤掉了：
      -- 中文没有词边界，ysiw 会把一整串中文当成一个词，实际用不上。
      -- 中文的成对符号不走这里，另有 lua/config/cnpairs.lua 单独处理
    },
  },

  ---------------------------------------------------------------------
  -- 快速注释
  ---------------------------------------------------------------------
  {
    "numToStr/Comment.nvim",
    event = "VeryLazy",
    opts = {},
  },

  ---------------------------------------------------------------------
  -- 数字增减（日期、布尔、大小写等）
  ---------------------------------------------------------------------
  {
    "monaqa/dial.nvim",
    event = "VeryLazy",
    config = function()
      local augend = require("dial.augend")
      require("dial.config").augends:register_group({
        default = {
          -- 新版 dial 删掉了 integer.aliphanum（拼写有误的老名字），
          -- 普通整数增减改用 integer.alias.decimal
          augend.integer.alias.decimal,
          augend.date.alias["%Y/%m/%d"],
          augend.date.alias["%Y-%m-%d"],
          augend.constant.alias.bool,
          augend.semver.alias.semver,
          augend.constant.new({ elements = { "and", "or" } }),
          augend.constant.new({ elements = { "true", "false" } }),
          augend.constant.new({ elements = { "yes", "no" } }),
        },
      })
      -- 注意：inc_normal()/dec_normal() 返回的是命令序列字符串，必须用
      -- manipulate() 在函数内执行；包进函数却丢弃返回值会导致按键无效。
      vim.keymap.set("n", "<C-a>", function() require("dial.map").manipulate("increment", "normal") end, { desc = "增加" })
      vim.keymap.set("n", "<C-x>", function() require("dial.map").manipulate("decrement", "normal") end, { desc = "减少" })
      vim.keymap.set("v", "<C-a>", function() require("dial.map").manipulate("increment", "visual") end, { desc = "增加" })
      vim.keymap.set("v", "<C-x>", function() require("dial.map").manipulate("decrement", "visual") end, { desc = "减少" })
    end,
  },

  ---------------------------------------------------------------------
  -- 快速跳转（替代已停维护的 hop.nvim）
  ---------------------------------------------------------------------
  {
    "folke/flash.nvim",
    event = "VeryLazy",
    opts = {
      modes = {
        search = { enabled = false },
        char = { enabled = false },
      },
      jump = { nohlsearch = true },
    },
    keys = {
      { "<leader>j", mode = { "n", "x", "o" }, function() require("flash").jump() end, desc = "Jump" },
      { "<leader>J", mode = { "n", "x", "o" }, function() require("flash").treesitter() end, desc = "Jump treesitter" },
    },
  },

  ---------------------------------------------------------------------
  -- 同词高亮（markdown/text 排除，避免大文档卡顿）
  ---------------------------------------------------------------------
  {
    "RRethy/vim-illuminate",
    event = { "CursorHold", "CursorHoldI" },
    opts = {
      delay = 200,
      large_file_cutoff = 2000,
      large_file_overrides = { providers = { "lsp" } },
      filetypes = { "lua", "python", "javascript", "typescript", "css", "html", "yaml", "json", "vim", "sh", "markdown" },
    },
    config = function(_, opts)
      require("illuminate").configure(opts)
      -- markdown 排除
      vim.g.Illuminate_ftblacklist = { "alpha", "NvimTree", "markdown", "markdown.pandoc", "text" }
      -- 旧版有这两个键位，新版原来只搬了插件没搬键，导致 \a 速查表里两条按不出来
      vim.keymap.set("n", "<A-n>", function() require("illuminate").goto_next_reference(false) end,
        { desc = "下一个同名引用" })
      vim.keymap.set("n", "<A-p>", function() require("illuminate").goto_prev_reference(false) end,
        { desc = "上一个同名引用" })
    end,
  },

  ---------------------------------------------------------------------
  -- 颜色值预览
  ---------------------------------------------------------------------
  {
    "NvChad/nvim-colorizer.lua",
    ft = { "css", "scss", "sass", "less", "html", "javascript", "javascriptreact", "typescript", "typescriptreact", "lua", "json", "jsonc", "yaml", "toml" },
    opts = {
      user_default_options = {
        RGB = true,
        RRGGBB = true,
        names = false,
        RRGGBBAA = true,
        AARRGGBB = true,
        tailwind = true,
        css_fn = true,
      },
    },
  },

  ---------------------------------------------------------------------
  -- TODO / FIXME 高亮与检索
  ---------------------------------------------------------------------
  {
    "folke/todo-comments.nvim",
    event = { "BufReadPost", "BufNewFile" },
    dependencies = "nvim-lua/plenary.nvim",
    opts = { signs = true, keywords = { FIX = {}, TODO = {}, HACK = {}, WARN = {}, PERF = {}, NOTE = {}, TEST = {} } },
  },

  ---------------------------------------------------------------------
  -- 诊断/引用列表
  ---------------------------------------------------------------------
  {
    "folke/trouble.nvim",
    cmd = { "Trouble" },   -- trouble v3 只有 :Trouble（:TroubleToggle 已废弃）
    opts = { use_diagnostic_signs = true },
  },

  ---------------------------------------------------------------------
  -- Git
  ---------------------------------------------------------------------
  {
    "lewis6991/gitsigns.nvim",
    event = "VeryLazy",          -- 不在打开文件的关键路径上加载（单次 require 约 385ms）
    cmd = "Gitsigns",            -- <leader>gd 走 :Gitsigns diffthis，需命令触发加载
    opts = {
      -- 旧版用 40000，跟旧版对齐：3000 会让《经方江湖》那类一万多行的笔记
      -- 完全不挂 git 标记，看起来就像「新版没有 gitsigns」
      max_file_length = 40000,
      signs = {
        add = { text = "▎" },
        change = { text = "▎" },
        delete = { text = "_" },
        topdelete = { text = "‾" },
        changedelete = { text = "▎" },
        untracked = { text = "┆" },
      },
      signcolumn = true,
      numhl = false,
      linehl = false,
      word_diff = false,
      current_line_blame = false,
      preview_config = { border = "rounded" },
      on_attach = function(bufnr)
        local gs = require("gitsigns")
        local map = function(mode, l, r, desc)
          vim.keymap.set(mode, l, r, { buffer = bufnr, desc = desc })
        end
        map("n", "]c", function() gs.nav_hunk("next") end, "下一个改动")
        map("n", "[c", function() gs.nav_hunk("prev") end, "上一个改动")
        map("n", "<leader>hs", gs.stage_hunk, "暂存块")
        map("n", "<leader>hr", gs.reset_hunk, "撤销块")
        map("n", "<leader>hp", gs.preview_hunk, "预览块")
        map("n", "<leader>hb", function() gs.blame_line({ full = true }) end, "blame 行")
        map("n", "<leader>hd", gs.diffthis, "本文件 diff")
      end,
    },
  },
  {
    "f-person/git-blame.nvim",
    event = "VeryLazy",
    cmd = { "GitBlameToggle", "GitBlameEnable", "GitBlameDisable", "GitBlameOpenCommitURL", "GitBlameCopyCommitURL" },
    opts = { enabled = false, message_when_none = "no blame", date_format = "%Y-%m-%d" },
    config = function(_, opts)
      require("gitblame").setup(opts)
      -- <leader>gl = Blame 在 whichkey_spec.lua，gb 留给 git_branches，不在这里抢
    end,
  },
  -- 2027-01-01（作者：WorkBuddy，P2-8 精简审计）移除 NeogitOrg/neogit 与
  -- sindrets/diffview.nvim（后者仅作前者依赖）：只有 :Neogit 手敲入口，无键位；
  -- git 操作已由 fugitive(:Git / :GBrowse!)+gitsigns 覆盖。回滚：恢复本块 +
  -- lazy-lock.json 两目录条目 + data/nvim-data/lazy 两目录（备份在
  -- state/backup/20270101-1012/，editor.lua 与 lazy-lock.json 原文、lazy-dirs/）。

  ---------------------------------------------------------------------
  -- vim-fugitive：旧版一直装着，新版漏了，导致 :Git 命令不存在。
  -- 连带影响：keymaps.lua 里 `cnoreabbrev gita Git add .` 展开成 :Git add .，
  -- 而 gitsigns 定义了 GitBlame* 一串命令，「Git」成了它们的前缀 →
  -- 报 E464 Ambiguous use of user-defined command。
  -- 另外 vim-rhubarb（GBrowse）本来就依赖 fugitive，属于必须补上的依赖。
  ---------------------------------------------------------------------
  -- 另外 <leader>gy「复制永久链接」走本插件的 :GBrowse!（config/gitlink.lua 包装）：
  -- 2026-12-31 移除 ruifm/gitlinker.nvim（停更且拖 plenary）。维护分支实测在本机
  -- 不适用（ssh -ttG 把 github.com 解析成 ~/.ssh/config 里的 IP，默认路由不匹配）。
  {
    "tpope/vim-fugitive",
    -- 镜像前缀统一由 config/mirror.lua 管理（默认 gh-proxy.com；NVIM_GH_MIRROR=direct 切直连）
    url = require("config.mirror").url("tpope/vim-fugitive"),
    cmd = { "Git", "G", "Gdiffsplit", "Gread", "Gwrite", "Ggrep", "GMove", "GDelete", "GRename", "Glcd", "Glog", "GBrowse" },
  },

  ---------------------------------------------------------------------
  -- 全局搜索替换：2027-01-01（作者：WorkBuddy，P2-8 精简审计）移除
  -- nvim-pack/nvim-spectre：只有 :Spectre 手敲入口，无键位；跨文件替换
  -- 用内置 :%s 与 <leader>fg(live_grep) 已覆盖。回滚备份同上
  -- （state/backup/20270101-1012/）。
  ---------------------------------------------------------------------

  ---------------------------------------------------------------------
  -- quickfix 增强
  ---------------------------------------------------------------------
  {
    "kevinhwang91/nvim-bqf",
    ft = "qf",
    opts = { auto_enable = true },
  },

  ---------------------------------------------------------------------
  -- 窗口最大化
  ---------------------------------------------------------------------
  {
    "declancm/cinnamon.nvim",
    event = "VeryLazy",
    -- 平滑滚动已关闭：滚动/光标移动完全走 nvim 原生行为，零延迟、瞬间到位。
    -- 之前试过 4ms/3 行，但远距离跳转仍能看到光标在爬，干脆关掉。
    -- 想要回来就把 disabled 改回 false（参数见下）。
    -- 2027-01-01（P2-8 审计，用户确认）保留插件但维持禁用：现有 disabled=true
    -- 即「任何文件都不做动画」，比按文件大小禁用更彻底，大文件场景天然覆盖。
    opts = {
      disabled = true,
      keymaps = { basic = false, extra = false },
      options = {
        delay = 4,
        step_size = { vertical = 3, horizontal = 4 },
      },
    },
  },
  {
    "nyngwang/NeoZoom.lua",
    cmd = { "NeoZoomToggle" },
    opts = { winopts = { border = "single" } },
  },
}