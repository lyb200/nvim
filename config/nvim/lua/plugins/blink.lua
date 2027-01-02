-- blink.cmp：当前默认的补全引擎，和 nvim-cmp 并存。
-- 由 config.cmp_backend 决定启用哪一个（现为 "blink"）。
-- 回退 nvim-cmp：把 config/cmp_backend.lua 的默认值改成 "cmp"，或临时
--   $env:NVIM_CMP = "cmp"
-- 注意：cmp 回退链的 6 个插件 cond=false 时不在 lazy-lock.json，切过去后
-- 需先 :Lazy install（详见 config/cmp_backend.lua 与 README「回退」）。
return {
  "saghen/blink.cmp",
  -- main 分支已经滚到 v2（依赖还没发布的 saghen/blink.lib），这里锁在 1.x 稳定版
  tag = "v1.10.2",
  -- 只有选了 blink 才真正加载；nvim-cmp 那边用相反的 cond 让位
  -- 按插入模式懒加载：实测 blink + LuaSnip 在启动阶段吃掉约 265 ms（占配置加载
  -- 时间的 2/3，2026-12-18 实测）。改到 InsertEnter 后启动不再付这笔钱，
  -- 代价是启动后第一次进插入模式会有一次性约 250 ms 的加载停顿，之后就没了。
  -- CmdlineEnter 是给命令行补全的（blink 支持 cmdline），漏了它 : 里就没有补全。
  event = { "InsertEnter", "CmdlineEnter" },
  cond = function()
    return require("config.cmp_backend") == "blink"
  end,
  -- 兜底（2027-01-02）：:Lazy sync 会 git clean 掉未跟踪文件，把手动放置的
  -- target/release/libblink_cmp_fuzzy.dll 洗掉，启动即报
  -- "No fuzzy matching library found!"。每次启动前从离线归档回填。
  -- version 文件按上方约定保持不存在（缺失 = 用户手动放二进制的信号）。
  init = function()
    local dll = vim.fn.stdpath("data") .. "/lazy/blink.cmp/target/release/libblink_cmp_fuzzy.dll"
    if vim.fn.filereadable(dll) == 0 then
      local src = "D:/neovim/state/vendor/blink.cmp/v1.10.2/libblink_cmp_fuzzy.dll"
      if vim.fn.filereadable(src) == 1 then
        vim.fn.mkdir(vim.fn.fnamemodify(dll, ":h"), "p")
        vim.fn.writefile(vim.fn.readfile(src, "b"), dll, "b")
      end
    end
  end,
  dependencies = { "L3MON4D3/LuaSnip", "rafamadriz/friendly-snippets" },
  config = function()
    local luasnip = require("luasnip")
    require("luasnip.loaders.from_vscode").lazy_load()
    -- 沿用现有的 markdown 表格 snippet（LuaSnip 格式）
    pcall(function() require("config.mdsnippets").setup(luasnip) end)

    require("blink.cmp").setup({
      -- 预设 + 按旧版 nvim-cmp 的习惯覆盖几处（旧版 user/cmp.lua 的映射）：
      --   <C-y>  旧版就是"唤出补全"（<C-Space> 当年是注释掉的），照搬
      --   <C-k>  insert 模式里是"光标上移"（config/keymaps.lua:83），这里整个让位，不抢键；
      --          签名帮助由本插件 signature.enabled=true 与普通模式原生 <C-s> 负责
      --          （2026-12-31 已移除 lsp_signature.nvim，避免三层重复）
      --   <CR>   旧版是 confirm，这里用 accept
      --   <Tab>  先展开/跳 snippet，再选补全项。snippet_forward 是 blink 内置命令，
      --          自带守卫：补全弹窗可见时不展开（nvim 0.12 弹窗激活期间禁止改缓冲，
      --          否则报 E565 "Not allowed to change text"）；弹窗隐藏且有可展开的
      --          snippet 触发词时才走 expand_or_jump。不要再手写 luasnip.expand_or_jump。
      keymap = {
        preset = "default",
        ["<C-y>"] = { "show", "show_documentation", "hide_documentation" },
        ["<C-k>"] = { "fallback" },
        ["<CR>"] = { "accept", "fallback" },
        ["<Tab>"] = { "snippet_forward", "select_next", "fallback" },
        ["<S-Tab>"] = { "snippet_backward", "select_prev", "fallback" },
      },

      appearance = { nerd_font_variant = "mono" },

      completion = {
        -- 和原来一样不显示 ghost text
        ghost_text = { enabled = false },
        documentation = { auto_show = true, auto_show_delay_ms = 400 },
        menu = { draw = { treesitter = { "lsp" } } },
      },

      signature = { enabled = true },

      sources = {
        -- bufwords：自建的大缓冲区词索引源，只在 >=300 KB 的缓冲区里生效
        -- （内置 buffer 源在那个体量下每次都要重扫整篇，20 万字节以上直接空表）
        default = { "lsp", "path", "snippets", "buffer", "bufwords" },

        providers = {
          buffer = {
            -- 内置源保持默认阈值：小/中型缓冲区它很快，大缓冲区交给 bufwords，
            -- 两者按体积分工，不会重复parse同一篇大文件。
            score_offset = -3,
          },
          bufwords = {
            module = "config.bufwords",
            name = "Buffer",
            score_offset = -3,
            -- 旧版 cmp-buffer 的 keyword_length 就是 3：敲满 3 个字符才给缓冲区词，
            -- 省得刚敲一两个字母就被整篇词表糊一脸
            min_keyword_length = 3,
            opts = { min_bytes = 200000 },
          },
        },
      },

      snippets = { preset = "luasnip" },

      -- Rust 二进制已手动放到 target/release/libblink_cmp_fuzzy.dll（1.9MB，走 gh-proxy 下载）。
      -- prefer_rust：能用就用 Rust，加载失败自动回落到 Lua，不会因为缺二进制报错。
      --
      -- 2026-12-27：把启动时的联网下载彻底关掉（prebuilt_binaries.download 默认 true）。
      -- 上游逻辑是"只要它认为本地二进制与插件 tag 对不上，就下预编译包"，一旦判定失手，
      -- 每次启动都往 GitHub 拉一次，国内不通 → 失败 → 回落 Lua，并在首页刷一行
      -- "blink.cmp Downloading pre-built binary"，还会把版本标记写成 v0.0.0 自锁。
      --
      -- 上游认可"用户手动放二进制"的信号是 **version 文件不存在**（fuzzy/download/init.lua
      -- 第 26-27 行）：文件缺失时只 pcall 加载本地 rust 库，成功就直接用，不联网。
      -- 所以 target/release/ 下应只有 libblink_cmp_fuzzy.dll（+ 它的 .sha256 备查），
      -- 版本标记留成 version.manual-backup 仅供人看，别用 version 这个名字。
      -- 注意：download=false 时若 version 文件仍在且 tag 与插件 tag 不同，会把"有 version
      -- 但校验/对不上"那条路径直接判成缺库（第 98 行排在 tag 比对之前），结果回落 Lua 并
      -- 报 "No fuzzy matching library found!"——所以"关下载"和"留 version 文件"不能同时用。
      fuzzy = {
        implementation = "prefer_rust",
        prebuilt_binaries = { download = false },
      },
    })
  end,
}