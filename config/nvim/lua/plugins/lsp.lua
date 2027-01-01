-- LSP 客户端：复用 D:\neovim\data\lsp_servers 下的现有二进制（从旧环境复制）
local lsp_root = vim.fn.stdpath("data") .. "/lsp_servers"

local function npm_bin(pkg, name)
  return lsp_root .. "/" .. pkg .. "/node_modules/.bin/" .. name .. ".cmd"
end

-- 只启用实际在用的 server（0.12 原生 vim.lsp.config，filetypes 与 root 标记
-- 由 nvim-lspconfig 自带的 lsp/<name>.lua 提供，这里只覆盖可执行文件路径）
local servers = {
  bashls = { cmd = { npm_bin("bashls", "bash-language-server"), "start" } },
  cssls = { cmd = { npm_bin("cssls", "vscode-css-language-server"), "--stdio" } },
  cssmodules_ls = { cmd = { npm_bin("cssmodules_ls", "cssmodules-language-server") } },
  html = { cmd = { npm_bin("html", "vscode-html-language-server"), "--stdio" } },
  jsonls = { cmd = { npm_bin("jsonls", "vscode-json-language-server"), "--stdio" } },
  yamlls = { cmd = { npm_bin("yamlls", "yaml-language-server"), "--stdio" } },
  ts_ls = { cmd = { npm_bin("tsserver", "typescript-language-server"), "--stdio" } },
  pyright = { cmd = { npm_bin("pyright", "pyright-langserver"), "--stdio" } },
  lua_ls = { cmd = { lsp_root .. "/sumneko_lua/extension/server/bin/lua-language-server.exe" } },
  -- Markdown LSP：filetypes(markdown/markdown.mdx)、root_markers(.marksman.toml/.git)
  -- 由 nvim-lspconfig 自带 lsp/marksman.lua 提供，这里只覆盖本地二进制路径。
  marksman = { cmd = { lsp_root .. "/marksman/marksman.exe", "server" } },
}

return {
  ---------------------------------------------------------------------
  -- LSP 客户端
  ---------------------------------------------------------------------
  {
    "neovim/nvim-lspconfig",
    event = { "BufReadPre", "BufNewFile" },
    dependencies = { "williamboman/mason.nvim" },
    config = function()
      -- 诊断外观
      vim.diagnostic.config({
        virtual_text = { prefix = "●", spacing = 4 },
        signs = true,
        underline = true,
        update_in_insert = false,
        severity_sort = true,
        float = { border = "rounded", source = true },
      })

      -- LSP 挂载后的 buffer 级映射
      vim.api.nvim_create_autocmd("LspAttach", {
        group = vim.api.nvim_create_augroup("UserLspAttach", { clear = true }),
        callback = function(args)
          local map = function(mode, l, r, desc)
            vim.keymap.set(mode, l, r, { buffer = args.buf, desc = desc })
          end
          map("n", "gd", vim.lsp.buf.definition, "跳转定义")
          map("n", "gD", vim.lsp.buf.declaration, "跳转声明")
          -- 下面这几个不再自己映射，改用 0.11 起的内置全局映射：
          --   gri 跳实现 / grr 查引用 / grt 类型定义 / grn 改名 / gra code action / gO 文档符号
          -- 原来把 gi、gr、gt 直接映射成同一批功能，代价是盖掉了 Vim 内置的
          --   gi（回到上次插入位置）和 gt（下一个标签页），LSP buffer 里切标签会失效。
          map("n", "K", vim.lsp.buf.hover, "悬停文档")
          -- 不再映射 <C-k>：config/keymaps.lua 里它是「窗口上移」，这里再设成签名帮助会让
          -- LSP buffer 里 <C-k> 突然变成别的功能。签名帮助统一用 <C-s>（见 keymaps.lua:137）。
          map("n", "<leader>ln", vim.lsp.buf.rename, "重命名")
          map("n", "<leader>la", vim.lsp.buf.code_action, "代码动作")
          map("n", "<leader>lf", function() vim.lsp.buf.format({ async = true }) end, "格式化")
          map("n", "[d", function() vim.diagnostic.jump({ count = -1 }) end, "上一个诊断")
          map("n", "]d", function() vim.diagnostic.jump({ count = 1 }) end, "下一个诊断")

          -- LSP 折叠（0.11 起内置）：把 server 上报的 foldingRange 当折叠表达式用。
          -- 坑一：'foldmethod' 和 'foldexpr' 都是**窗口级**选项，写成 vim.bo[buf] 会报
          --        E5113 'buf' cannot be passed for window-local option，必须走 vim.wo。
          --        BufWinEnter 那条是为了以后 :split 出来的新窗口也带上折叠。
          -- 坑二：Lua 的 ftplugin 在 0.11 起已经把 foldexpr 设成 treesitter 版本，比 LSP 的
          --        foldingRange 更细，所以 foldexpr 不是默认值 "0" 时一律不覆盖。
          local client = vim.lsp.get_client_by_id(args.data.client_id)
          -- 关掉 lua_ls 的语义高亮：semanticTokens 全量/区间上报会与 definition 抢
          -- 服务端线程，小文件也能占到 5–6s；语法高亮交给 treesitter，这里摘掉能力。
          if client and client.name == "lua_ls" then
            client.server_capabilities.semanticTokensProvider = nil
          end
          if client and client:supports_method("textDocument/foldingRange") then
            local function apply(win)
              if not vim.api.nvim_win_is_valid(win) then return end
              if vim.wo[win].foldexpr ~= "0" then return end
              vim.wo[win].foldmethod = "expr"
              vim.wo[win].foldexpr = "v:lua.vim.lsp.foldexpr()"
            end
            for _, win in ipairs(vim.api.nvim_list_wins()) do
              if vim.api.nvim_win_get_buf(win) == args.buf then apply(win) end
            end
            vim.api.nvim_create_autocmd("BufWinEnter", {
              buffer = args.buf,
              callback = function() apply(vim.api.nvim_get_current_win()) end,
            })
          end
        end,
      })

      -- 0.12 原生注册：vim.lsp.config 覆盖可执行文件，vim.lsp.enable 启用手动开关
      -- 补全能力不再在启动时算：blink 现在按插入模式懒加载（plugins/blink.lua），
      -- 启动时 require 它等于把整个补全引擎拉回来，那 265 ms 就省不掉了。
      -- 折中做法：启动时只放 Neovim 默认能力做底，等 LSP 客户端真要起来时
      -- （before_init，此时打开的是代码文件，补全本来也该就位）再并上 blink 的能力。
      -- 好处仍是老问题不复发：blink 的 get_lsp_capabilities() 是从零拼的表，
      -- 不含 textDocument.foldingRange，所以永远以 Neovim 默认能力为底再覆盖。
      local capabilities = vim.lsp.protocol.make_client_capabilities()

      local function merge_completion_capabilities(params)
        if require("config.cmp_backend") ~= "blink" then
          local ok, cmp_lsp = pcall(require, "cmp_nvim_lsp")
          if ok then
            params.capabilities = vim.tbl_deep_extend("force", params.capabilities, cmp_lsp.default_capabilities())
          end
          return
        end
        -- blink 可能还没被触发加载（会在假 RTP 里查不到），先让 lazy 把它装进来
        pcall(function() require("lazy").load({ plugins = { "blink.cmp" } }) end)
        local ok, blink = pcall(require, "blink.cmp")
        if ok and type(blink.get_lsp_capabilities) == "function" then
          params.capabilities = vim.tbl_deep_extend("force", params.capabilities, blink.get_lsp_capabilities())
        end
      end

      -- lua_ls 工作区库：排除 lazy 插件源码，保留 Neovim runtime 与配置自身。
      -- 源码核实（server/script/workspace/loading.lua、workspace.lua）：
      -- · 库文件在启动时全部参与编译，没有按需懒加载；
      -- · maxPreload 只统计工作区文件，对库目录不起作用；
      -- · ignoreDir 同时作用于工作区与库目录，是唯一能在保留库目录时剔除子目录的杠杆。
      -- 提速只来自排除 lazy（3767 个插件 lua）；配置目录仅 25 个 lua，开销可忽略。
      -- 注意：本配置目录没有 .git/.luarc.json 等 root 标记，lua_ls 处于 <fallback> 作用域，
      -- 配置模块不会被整树当工作区扫描，只能靠 library 索引；若把配置根移出 library，
      -- require("config.xxx") 上的 gd 会提示 no locations found。
      -- 这里配置并未同时是工作区，故不会出现 #3189 所说的 duplicate-doc-field 重复扫描。
      local function lua_ls_library()
        local lib = {}
        for _, p in ipairs(vim.api.nvim_get_runtime_file("", true)) do
          if not p:match("[\\/]lazy[\\/]") then
            table.insert(lib, p)
          end
        end
        return lib
      end

      for name, cfg in pairs(servers) do
        local opts = vim.tbl_deep_extend(
          "force",
          { capabilities = capabilities, before_init = merge_completion_capabilities },
          cfg or {}
        )
        if name == "lua_ls" then
          opts.settings = {
            Lua = {
              runtime = { version = "LuaJIT" },
              diagnostics = { globals = { "vim" } },
              workspace = {
                library = lua_ls_library(),
                -- 测试/示例等噪音目录在工作区与库扫描中一并忽略（.gitignore 语法）。
                ignoreDir = {
                  "tests", "spec", "specs", "test", "examples", "example",
                  "benchmarks", "benchmark", "fixtures", ".github",
                },
                checkThirdParty = false,
              },
              telemetry = { enable = false },
            },
          }
        end
        vim.lsp.config(name, opts)
        vim.lsp.enable(name)
      end

      -- 坑三：vim.lsp.enable 在 BufReadPre 阶段对「命令行直接打开的那个 buffer」会漏掉
      -- root_dir 写成函数的 server。实测同一个循环里 cssmodules_ls 起来了，ts_ls 没有；
      -- 启动后在同一个 buffer 上再调一次 vim.lsp.enable("ts_ls") 就正常挂上。
      -- enable 本身幂等，补一条 FileType/BufReadPost 的重试即可。
      vim.api.nvim_create_autocmd({ "BufReadPost", "BufNewFile", "FileType" }, {
        group = vim.api.nvim_create_augroup("UserLspEnableRetry", { clear = true }),
        callback = function()
          for name in pairs(servers) do vim.lsp.enable(name) end
        end,
      })
    end,
  },

  ---------------------------------------------------------------------
  -- LSP 安装管理器（备用，平时不装东西）
  ---------------------------------------------------------------------
  {
    "williamboman/mason.nvim",
    cmd = "Mason",
    build = ":MasonUpdate",
    opts = { ui = { border = "rounded" } },
  },

  ---------------------------------------------------------------------
  -- 补全
  ---------------------------------------------------------------------
  {
    "hrsh7th/nvim-cmp",
    event = "InsertEnter",
    -- 换成 blink.cmp 时让位；原配置一行没删，改回来即可。
    -- 回退链共 6 个插件（本 spec 及 5 个源），cond=false 时不在
    -- lazy-lock.json、版本未固定；切回 cmp 后须先 :Lazy install 再重启，
    -- 否则 :Lazy restore 或新机部署不会安装它们（见 config/cmp_backend.lua）
    cond = function()
      return require("config.cmp_backend") ~= "blink"
    end,
    dependencies = {
      "hrsh7th/cmp-nvim-lsp",
      "hrsh7th/cmp-buffer",
      "hrsh7th/cmp-path",
      "hrsh7th/cmp-cmdline",
      "saadparwaiz1/cmp_luasnip",
      "L3MON4D3/LuaSnip",
      "rafamadriz/friendly-snippets",
    },
    config = function()
      local cmp = require("cmp")
      local luasnip = require("luasnip")
      require("luasnip.loaders.from_vscode").lazy_load()
      -- 大尺寸表格 snippet（6-9 维），每格带 Tab 停点
      pcall(function() require("config.mdsnippets").setup(luasnip) end)

      cmp.setup({
        snippet = {
          expand = function(args) luasnip.lsp_expand(args.body) end,
        },
        window = {
          completion = cmp.config.window.bordered(),
          documentation = cmp.config.window.bordered(),
        },
        mapping = cmp.mapping.preset.insert({
          ["<C-b>"] = cmp.mapping.scroll_docs(-4),
          ["<C-f>"] = cmp.mapping.scroll_docs(4),
          ["<C-Space>"] = cmp.mapping.complete(),
          ["<C-e>"] = cmp.mapping.abort(),
          ["<CR>"] = cmp.mapping.confirm({ select = false }),
          ["<Tab>"] = cmp.mapping(function(fallback)
            -- snippet 激活期间先跳格，避免被补全菜单抢走 Tab
            if luasnip.locally_jumpable(1) then
              luasnip.jump(1)
            elseif cmp.visible() then
              cmp.select_next_item()
            elseif luasnip.expand_or_jumpable() then
              luasnip.expand_or_jump()
            else
              fallback()
            end
          end, { "i", "s" }),
          ["<S-Tab>"] = cmp.mapping(function(fallback)
            if luasnip.locally_jumpable(-1) then
              luasnip.jump(-1)
            elseif cmp.visible() then
              cmp.select_prev_item()
            elseif luasnip.jumpable(-1) then
              luasnip.jump(-1)
            else
              fallback()
            end
          end, { "i", "s" }),
        }),
        sources = cmp.config.sources({
          { name = "nvim_lsp" },
          { name = "luasnip" },
          { name = "path" },
        }, {
          { name = "buffer" },
        }),
        formatting = {
          fields = { "kind", "abbr", "menu" },
          format = function(entry, item)
            local icons = { Text = "文", Method = "方", Function = "函", Constructor = "构", Field = "字", Variable = "变", Class = "类", Interface = "接", Module = "模", Property = "属", Unit = "单", Value = "值", Enum = "枚", Keyword = "键", Snippet = "片", Color = "色", File = "文", Reference = "引", Folder = "夹", EnumMember = "枚", Constant = "常", Struct = "构", Event = "事", Operator = "运", TypeParameter = "型" }
            item.kind = string.format("%s %s", icons[item.kind] or "", item.kind)
            item.menu = ({ nvim_lsp = "[LSP]", luasnip = "[Snip]", buffer = "[Buf]", path = "[Path]" })[entry.source.name] or ""
            return item
          end,
        },
        experimental = { ghost_text = false },
      })

      -- 命令行补全
      cmp.setup.cmdline({ "/", "?" }, {
        mapping = cmp.mapping.preset.cmdline(),
        sources = { { name = "buffer" } },
      })
      cmp.setup.cmdline(":", {
        mapping = cmp.mapping.preset.cmdline(),
        sources = cmp.config.sources({ { name = "path" } }, { { name = "cmdline" } }),
      })
    end,
  },

  ---------------------------------------------------------------------
  -- 签名提示（2026-12-31 收敛）：
  -- 此前 blink.cmp 的 signature.enabled=true、原生 <C-s> 的
  -- vim.lsp.buf.signature_help()、lsp_signature.nvim 三层并存，LspAttach
  -- 阶段会多载一个插件并产生重复浮窗/虚线提示。现统一由 blink.cmp
  -- 负责插入模式签名、原生 <C-s> 负责普通模式主动唤起，移除本插件。
  -- 回退：还原 state\backup\20261231-2005\lsp.lua。
  ---------------------------------------------------------------------

  ---------------------------------------------------------------------
  -- 格式化（替代已归档的 null-ls）
  ---------------------------------------------------------------------
  {
    "stevearc/conform.nvim",
    event = { "BufWritePre" },
    cmd = { "ConformInfo" },
    opts = {
      formatters_by_ft = {
        lua = { "stylua" },
        javascript = { "prettier" },
        javascriptreact = { "prettier" },
        typescript = { "prettier" },
        typescriptreact = { "prettier" },
        css = { "prettier" },
        scss = { "prettier" },
        html = { "prettier" },
        json = { "prettier" },
        jsonc = { "prettier" },
        yaml = { "prettier" },
        markdown = { "prettier" },
        -- markdown 默认关闭自动格式化，避免保存即重排全文
        ["markdown.pandoc"] = { "prettier" },
      },
      format_on_save = function(bufnr)
        local ft = vim.bo[bufnr].filetype
        -- markdown 保存不做自动格式化（会重排整篇），改为手动 :Format
        if ft == "markdown" or ft == "markdown.pandoc" then
          return nil
        end
        return { timeout_ms = 1000, lsp_format = "fallback" }
      end,
      default_format_opts = { lsp_format = "fallback" },
    },
    config = function(_, opts)
      require("conform").setup(opts)
      vim.api.nvim_create_user_command("Format", function(args)
        local range = nil
        if args.range == 1 then
          range = { args.line1, args.line2 }
        end
        require("conform").format({ async = true, lsp_format = "fallback", range = range })
      end, { range = true, desc = "格式化" })
    end,
  },
}