return {
  ---------------------------------------------------------------------
  -- 模糊查找
  ---------------------------------------------------------------------
  {
    "nvim-telescope/telescope.nvim",
    -- 2026-12-31：钉到最新正式 tag（v0.2.2，5255aa2），跟 0.12/0.13 弃用 API
    -- 的修复同步，避免 master 提交在 plenary 归档期漂移。回退见备份目录。
    version = "*",
    cmd = "Telescope",
    dependencies = {
      "nvim-lua/plenary.nvim",
      -- telescope-fzf-native 需要 cmake + make 编译，本机两者都没有，
      -- build 目录始终为空、扩展加载必然失败，故不再声明依赖。
      "nvim-tree/nvim-web-devicons",
    },
    config = function()
      local telescope = require("telescope")
      local actions = require("telescope.actions")

      telescope.setup({
        defaults = {
          prompt_prefix = "  ",
          selection_caret = "  ",
          path_display = { "smart" },
          file_ignore_patterns = { "node_modules", "%.git/", "%.cache" },
          mappings = {
            i = {
              ["<C-k>"] = actions.move_selection_previous,
              ["<C-j>"] = actions.move_selection_next,
              ["<C-q>"] = actions.send_selected_to_qflist + actions.open_qflist,
              ["<esc>"] = actions.close,
            },
            n = { ["<C-q>"] = actions.send_selected_to_qflist + actions.open_qflist },
          },
          vimgrep_arguments = {
            "rg", "--color=never", "--no-heading", "--with-filename",
            "--line-number", "--column", "--smart-case", "--hidden",
            "--glob=!.git/*",
          },
        },
        pickers = {
          find_files = { hidden = true },
          -- live_grep 不再重复传 --hidden / --glob=!.git/*：
          -- 上面的 vimgrep_arguments 已包含这两项，避免每次 rg 调用参数翻倍。
          buffers = { sort_mru = true, ignore_current_buffer = false },
        },
        extensions = {
          media_files = { filetypes = { "png", "webp", "jpg", "jpeg" }, find_cmd = "rg" },
          file_browser = { hijack_netrw = true },
          projects = {},
        },
      })

      -- fzf-native 未编译（build 目录为空），load_extension 必然失败，故不调用
      pcall(telescope.load_extension, "media_files")
      pcall(telescope.load_extension, "file_browser")
      pcall(telescope.load_extension, "projects")

      -- 所有 picker 键位（含 <leader>fg）由 whichkey_spec.lua 经 config/picker.lua 统一建
    end,
  },
  {
    "nvim-telescope/telescope-media-files.nvim",
    cmd = "Telescope",
    dependencies = "nvim-lua/plenary.nvim",
  },
  {
    "nvim-telescope/telescope-file-browser.nvim",
    cmd = "Telescope",
    dependencies = { "nvim-telescope/telescope.nvim", "nvim-lua/plenary.nvim" },
  },
  {
    "nvim-telescope/telescope-project.nvim",
    cmd = "Telescope",
    dependencies = "nvim-telescope/telescope.nvim",
  },

  ---------------------------------------------------------------------
  -- 文件树
  ---------------------------------------------------------------------
  {
    "nvim-tree/nvim-tree.lua",
    cmd = { "NvimTreeToggle", "NvimTreeFocus", "NvimTreeFindFile" },
    dependencies = "nvim-tree/nvim-web-devicons",
    config = function()
      -- 禁用 netrw（已在 options 里设过，这里双保险）
      vim.g.loaded_netrw = 1
      vim.g.loaded_netrwPlugin = 1

      require("nvim-tree").setup({
        sort_by = "case_sensitive",
        view = { width = 32, side = "left", number = false, relativenumber = false },
        renderer = {
          group_empty = true,
          highlight_git = false,
          icons = {
            show = { file = true, folder = true, git = true },
            -- 图标沿用旧版 AppData\Local\nvim\lua\user\nvim-tree.lua：
            -- 未暂存用圆点 ，不用新版默认的 ✗；已暂存 S、未跟踪 U。
            glyphs = {
              git = {
                unstaged = "",
                staged = "S",
                unmerged = "",
                renamed = "➜",
                untracked = "U",
                deleted = "",
                ignored = "◌",
              },
            },
          },
        },
        filters = { dotfiles = false, custom = { "^.git$" } },
        -- 2026-12-26：开树卡死的根因是上游 nvim-tree 在 Windows + Neovim 0.13 下的
        -- 路径无限循环（git/utils.lua project_files_to_project_dirs）：toplevel 为反斜杠、
        -- fnamemodify(":h") 返回正斜杠，字符串比较永不命中；爬到盘符根 D:/ 后 :h 不收敛，
        -- while 不退出，单线程满载。官方修复 #3424（commit 2b78110）已随插件升级到 master
        -- 一并包含，本地 data 目录插件已对齐 origin/master，树内 git 状态符号正常保留。
        -- 若日后插件被重装回旧版复发：把 nvim-tree 升到含 2b78110 的版本即可。
        git = { enable = true, ignore = true, timeout = 500 },
        actions = { open_file = { quit_on_open = false, resize_window = true } },
        update_focused_file = { enable = true, update_root = false },
        diagnostics = { enable = true, show_on_dirs = true },
      })

      vim.keymap.set("n", "<leader>e", "<cmd>NvimTreeToggle<cr>", { desc = "Explorer" })
      -- 这里原来占的是 <leader>o，会把「Trim space」顶掉 ——
      -- 这个文件是插件配置，加载时机晚于 init 阶段的 whichkey_spec.maps()，
      -- 谁在后面谁生效，结果 <Space>o 变成了 Explorer focus。改到 <leader>E。
      vim.keymap.set("n", "<leader>E", "<cmd>NvimTreeFocus<cr>", { desc = "Explorer focus" })
    end,
  },

  ---------------------------------------------------------------------
  -- 项目自动识别
  ---------------------------------------------------------------------
  {
    "ahmedkhalf/project.nvim",
    event = "VeryLazy",
    config = function()
      require("project_nvim").setup({
        detection_methods = { "pattern" },
        patterns = { ".git", "_darcs", ".hg", ".bzr", ".svn", "Makefile", "package.json" },
        silent_chdir = true,
        datapath = vim.fn.stdpath("data"),
      })
      if require("config.picker_backend") == "telescope" then
        pcall(require("telescope").load_extension, "projects")
      end
    end,
  },

  ---------------------------------------------------------------------
  -- 会话管理
  ---------------------------------------------------------------------
  {
    "olimorris/persisted.nvim",
    -- 2026-12-30 改为 VeryLazy（VimEnter 后自动加载，约省 3 ms 首帧开销）：
    -- 按 cmd 懒加载会导致退出时钩子不存在；VeryLazy 在 VimEnter 后立即注册
    -- VimLeavePre 与 Session* 命令，正常进入界面后退出前必然已就位。
    event = "VeryLazy",
    config = function()
      -- 只留手动存档/读档（<leader>qs / <leader>ql），自动保存与自动恢复
      -- 由下面自建的逻辑负责 —— 插件自带的那套在「带文件参数启动」时
      -- 既不保存也不恢复，而且 sessionoptions 传表它并不认。
      require("persisted").setup({
        save_dir = vim.fn.stdpath("data") .. "/sessions/",
        use_git_branch = false,
        autoload = false,
        autosave = false,
      })
      vim.keymap.set("n", "<leader>qs", "<cmd>SessionSaveLast<cr>", { desc = "Save session" })

      ---------------------------------------------------------------
      -- 会话：退出自动保存，启动仍显示首页，需要时一键回去
      ---------------------------------------------------------------
      local sess_dir = vim.fn.stdpath("data") .. "/sessions/auto/"
      vim.fn.mkdir(sess_dir, "p")

      -- 固定一个文件名，不按工作目录分档：要的是「上次什么样，就是什么样」。
      -- 按 cwd 分档的话，在 nvim 里 cd 到别的盘编辑完再退出，下次从快捷方式
      -- 启动（cwd 是 D:\neovim）就找不回那份会话了。
      local function session_path()
        return sess_dir .. "last.vim"
      end

      -- <leader>ql 回到上次退出时的现场（文件、光标、分屏）
      local function do_load()
        local p = session_path()
        if vim.fn.filereadable(p) == 1 then
          vim.cmd("silent! source " .. vim.fn.fnameescape(p))
        else
          vim.notify("还没有保存过会话", vim.log.levels.INFO)
        end
      end

      local function do_save()
        local save = vim.o.sessionoptions
        vim.o.sessionoptions = "blank,buffers,curdir,folds,help,globals,tabpages,winsize"
        vim.cmd("silent! mksession! " .. vim.fn.fnameescape(session_path()))
        vim.o.sessionoptions = save
      end

      vim.api.nvim_create_user_command("SessionSaveLast", do_save, { desc = "保存当前现场" })
      vim.api.nvim_create_user_command("SessionLoadLast", do_load, { desc = "回到上次现场" })

      vim.keymap.set("n", "<leader>ql", "<cmd>SessionLoadLast<cr>", { desc = "Load Last" })

      -- 退出时保存：不管这次是双击 .md 打开的还是空的 nvim，一律记下来。
      -- 注意只存不载 —— 启动要留给首页，用户明确要求打开就是首页。
      --
      -- 但必须有 UI 才存。没有界面就没有「现场」可言：任何 --headless 调用
      -- （脚本、:checkhealth、外部工具起的一次性实例）退出时都会走到这里，
      -- 它们眼里只有一个空 buffer，存下去就把用户真正的现场覆盖成 blank。
      -- 这是「新开 nvim，上次的文件和位置没了」真正的成因。
      vim.api.nvim_create_autocmd("VimLeavePre", {
        group = vim.api.nvim_create_augroup("AutoSessionSave", { clear = true }),
        callback = function()
          if #vim.api.nvim_list_uis() == 0 then
            return
          end
          pcall(do_save)
        end,
      })
    end,
  },

  ---------------------------------------------------------------------
  -- 书签
  ---------------------------------------------------------------------
  {
    "tom-anders/telescope-vim-bookmarks.nvim",
    cmd = "Telescope",
    dependencies = "MattesGroeger/vim-bookmarks",
  },
  {
    "MattesGroeger/vim-bookmarks",
    event = "VeryLazy",
    -- 显式声明命令：否则启动后第一次按 <leader>mm 会 E492
    cmd = {
      "BookmarkToggle", "BookmarkAnnotate", "BookmarkNext", "BookmarkPrev",
      "BookmarkClear", "BookmarkClearAll", "BookmarkShowAll", "BookmarkSave",
    },
    config = function()
      vim.g.bookmark_no_default_key_mappings = 0
      vim.g.bookmark_sign = ""
      vim.g.bookmark_annotation_sign = ""
    end,
  },

  ---------------------------------------------------------------------
  -- 寄存器面板：不需要插件。
  -- which-key v3 自带 plugins.registers（config.lua 里默认 registers = true），
  -- Normal 下按 " 、Insert 下按 <C-r> 就会列出各寄存器内容，跟旧版
  -- registers.nvim 的效果一样。原来这里挂的 registers.nvim spec 因为目录
  -- 从来没装上、cond 永远是 false，等于死代码，已删除。
  ---------------------------------------------------------------------

  ---------------------------------------------------------------------
  -- 终端
  ---------------------------------------------------------------------
  {
    "akinsho/toggleterm.nvim",
    cmd = { "ToggleTerm", "TermExec" },
    version = "*",
    opts = {
      size = 20,
      open_mapping = [[<c-\>]],
      hide_numbers = true,
      shade_filetypes = {},
      shade_terminals = true,
      shading_factor = 2,
      start_in_insert = true,
      insert_mappings = true,
      persist_size = true,
      direction = "float",
      close_on_exit = true,
      shell = vim.o.shell,
      float_opts = { border = "curved", winblend = 0 },
    },
    config = function(_, opts)
      require("toggleterm").setup(opts)
      -- 原来这里直接 Terminal:new({cmd="lazygit"})，本机没装 lazygit，
      -- 按下去只会开出一个报「不是内部或外部命令」的终端。
      -- 统一走 functions.lazygit()，没装时给提示、装了才开。
      vim.keymap.set("n", "<leader>gz", function()
        require("config.functions").lazygit()
      end, { desc = "lazygit" })
    end,
  },
  -- 浮动终端只留 ToggleTerm（就是上面这一套）。
  -- 原来还装着 vim-floaterm，两套功能重叠、快捷键还分两处记，已整块移除。
}