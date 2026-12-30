return {
  ---------------------------------------------------------------------
  -- AI 补全
  ---------------------------------------------------------------------
  {
    "github/copilot.vim",
    -- 2026-12-30 改为延迟加载：init 里的 vim.g.copilot_* 仍在启动期设置，
    -- 所以 :Copilot 命令（cmd 触发）与首次 InsertEnter 都能正确把插件载入，
    -- 不会像 bare lazy 那样在进插入模式前报 E492。
    event = "InsertEnter",
    cmd = "Copilot",
    init = function()
      vim.g.copilot_no_tab_map = true
      vim.g.copilot_assume_mapped = true
      vim.g.copilot_filetypes = { markdown = false, text = false, help = false }
      -- 固定用本地捆绑的语言服务器与新版 Node，绕开 npx：
      -- 注册表 PATH 里的 C:\Program Files\nodejs 是 v16.14.2（Copilot 要求 ≥22.0），
      -- 默认 npx 路线会被老 Node 拉起，服务器启动即退出（status 1）。
      vim.g.copilot_command =
        'D:/neovim/data/nvim-data/lazy/copilot.vim/copilot-language-server/dist/language-server.js'
      vim.g.copilot_node_command = 'C:/Users/Sameul/tools/nodejs-lts/node.exe'
    end,
    config = function()
      -- 不用 <C-l>：它要给插入模式「光标右移」用（见 config/keymaps.lua）。
      -- Copilot 补全只在插入模式生效，接受建议绑到 <C-]>。
      -- copilot#Accept 正常会在返回序列末尾追加一个 \<End>（跳到行尾）。在 nvim
      -- 0.12.6 里这个结尾 End 会被当成普通文本写进缓冲（残留 `<80>@7`，即 End 键
      -- 码 80 40 37），而不是执行光标移动。这里用 Lua 包一层，按字节剥掉尾部 End；
      -- 插入建议本身的 \<C-R>=...\<CR> 序列保持原样。注意不能用 vimscript 字符切片：
      -- 0x80 是非法 UTF-8 字节，vimscript char2nr/索引会把它错位成 NUL。
      local end_seq = vim.api.nvim_replace_termcodes('<End>', true, true, true)
      local function accept_strip()
        local res = vim.fn['copilot#Accept']('')
        if type(res) == 'string' and #res >= #end_seq and res:sub(-#end_seq) == end_seq then
          res = res:sub(1, #res - #end_seq)
        end
        return res
      end
      vim.keymap.set('i', '<C-]>', accept_strip, { expr = true, silent = true, nowait = true })
    end,
  },

  ---------------------------------------------------------------------
  -- 翻译
  ---------------------------------------------------------------------
  {
    "voldikss/vim-translator",
    cmd = { "Translate", "TranslateW", "TranslateR" },
    config = function()
      vim.g.translator_target_lang = "zh"
      vim.g.translator_default_engines = { "bing", "google" }
      vim.keymap.set("n", "<leader>wt", "<cmd>Translate<cr>", { desc = "Translate" })
      vim.keymap.set("v", "<leader>wt", "<cmd>Translate<cr>", { desc = "Translate range" })
    end,
  },

  ---------------------------------------------------------------------
  -- 命令行行号预览
  ---------------------------------------------------------------------
  {
    "nacro90/numb.nvim",
    event = "VeryLazy",
    -- 新版 numb 已把 show_cursor 改成 show_cursorline（默认 true），
    -- 继续传 show_cursor 会被判为未知选项并弹警告
    opts = { show_numbers = true, show_cursorline = true },
  },

  ---------------------------------------------------------------------
  -- 增强 % 匹配（if/end、HTML 标签）
  ---------------------------------------------------------------------
  {
    "andymass/vim-matchup",
    event = { "BufReadPost", "BufNewFile" },
    init = function()
      vim.g.matchup_matchparen_offscreen = { method = "popup" }
      vim.g.matchup_transmute_enabled = 0
      -- 默认 400 会让 treesitter-matchup 在光标上下各解析 400 行；在 1.4 万行
      -- markdown 笔记上，inccommand 替换预览切换窗口时触发 ~2.2 s 额外开销。
      -- 60 行窗口已覆盖常见成对围栏/标签，实测把第二个 / 延迟从 ~3.2 s 降至 ~0.83 s，
      -- 且保留 tree_sitter+classic 双引擎与 % 跳转功能。
      vim.g.matchup_treesitter_stopline = 60
    end,
  },

  ---------------------------------------------------------------------
  -- Bdelete（关 buffer 不关窗口）
  ---------------------------------------------------------------------
  { "moll/vim-bbye", cmd = { "Bdelete", "Bwipeout" } },

  ---------------------------------------------------------------------
  -- . 重复增强与 GitHub 链接
  ---------------------------------------------------------------------
  { "tpope/vim-repeat", event = "VeryLazy" },
  { "tpope/vim-rhubarb", event = "VeryLazy" },

  ---------------------------------------------------------------------
  -- 大纲
  ---------------------------------------------------------------------
  {
    "hedyhli/outline.nvim",
    cmd = { "Outline", "OutlineOpen" },
    opts = { symbols = { icons = {} }, outline_window = { width = 30, relative_width = true } },
  },

  ---------------------------------------------------------------------
  -- 启动耗时可视化（:StartupTime）：多次起内核 --startuptime 取中位，
  -- 按脚本/插件拆解耗时。2026-12-28 应用户要求安装。
  -- 注意口径：量的是「内核+配置完整加载」，不含 GUI 前端与启动器链路；
  -- 任务栏/HotKeyP 真实入口的端到端测速仍以既有口径为准，两者互补。
  ---------------------------------------------------------------------
  {
    "dstein64/vim-startuptime",
    cmd = "StartupTime",
    config = function()
      vim.g.startuptime_tries = 10
      -- 2026-12-28 实测：Windows 上插件原生的 jobstart{pty = 1} 跑不起来，
      -- 报 E903 "Process failed to start: function not implemented"（0.13 内核
      -- 也一样，不是版本低的问题）。改成 --input-file 模式：system() 同步跑一次
      -- `nvim --headless --startuptime` 生成日志，再交给插件可视化，无 pty 依赖。
      -- -i NONE 防止子进程退出时写坏用户的 shada / oldfiles。
      -- 口径偏差：子进程是 headless、不读 shada，比插件原生子进程略快；
      -- 且这是单次采样，不是多次取中位。
      vim.api.nvim_create_user_command("StartupTime", function()
        local log = vim.fn.tempname()
        vim.fn.system({
          vim.v.progpath, "--headless", "-i", "NONE",
          "--startuptime", log, "-c", "qa!",
        })
        vim.fn["startuptime#StartupTime"]("", "--input-file", log)
      end, { nargs = "*", bar = true })
    end,
  },
}