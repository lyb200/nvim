-- 语法解析：用 nvim-treesitter 的 main 分支（0.11+ 官方主线，Windows 下用 clang/gcc 编译）
local ensure = {
  "bash", "css", "html", "javascript", "json", "lua",
  "markdown", "markdown_inline", "python", "query", "typescript",
  "tsx", "vim", "vimdoc", "yaml",
}

return {
  {
    "nvim-treesitter/nvim-treesitter",
    branch = "main",
    lazy = false,
    build = ":TSUpdate",
    config = function()
      -- 不在启动时联网安装：缺包只提示，需要时手动 :TSInstall <lang>
      local missing = {}
      for _, lang in ipairs(ensure) do
        if not pcall(vim.treesitter.language.add, lang) then
          missing[#missing + 1] = lang
        end
      end
      if #missing > 0 then
        vim.schedule(function()
          vim.notify("缺少语法解析器: " .. table.concat(missing, ", ") .. "\n执行 :TSInstall 安装（或等网络好些）", vim.log.levels.WARN)
        end)
      end

      vim.api.nvim_create_autocmd("FileType", {
        group = vim.api.nvim_create_augroup("TSHighlight", { clear = true }),
        callback = function(ev)
          -- 大文件跳过（交给 regex 语法，滚动更跟手）
          local lines = vim.api.nvim_buf_line_count(ev.buf)
          if lines > 8000 then
            return
          end
          local ok = pcall(vim.treesitter.start, ev.buf)
          if ok then
            vim.bo[ev.buf].indentexpr = "v:lua.require'nvim-treesitter'.indentexpr()"
          end
        end,
      })
    end,
  },

  ---------------------------------------------------------------------
  -- HTML/JSX 标签自动闭合
  ---------------------------------------------------------------------
  {
    "windwp/nvim-ts-autotag",
    event = "InsertEnter",
    dependencies = "nvim-treesitter/nvim-treesitter",
    opts = {},
  },

  ---------------------------------------------------------------------
  -- 上下文注释（JSX/Vue 里的注释符号跟随外层语言）
  ---------------------------------------------------------------------
  {
    "JoosepAlviste/nvim-ts-context-commentstring",
    event = "VeryLazy",
    opts = { enable_autocmd = false },
  },

  ---------------------------------------------------------------------
  -- 嵌套括号彩虹
  ---------------------------------------------------------------------
  {
    "HiPhish/rainbow-delimiters.nvim",
    event = { "BufReadPost", "BufNewFile" },
    config = function()
      local rainbow_delimiters = require("rainbow-delimiters")
      vim.g.rainbow_delimiters = {
        strategy = {
          [""] = rainbow_delimiters.strategy["global"],
          vim = rainbow_delimiters.strategy["local"],
        },
        query = { [""] = "rainbow-delimiters", lua = "rainbow-delimiters", vim = "rainbow-parens" },
        highlight = {
          "RainbowDelimiterRed", "RainbowDelimiterYellow", "RainbowDelimiterBlue",
          "RainbowDelimiterOrange", "RainbowDelimiterGreen", "RainbowDelimiterViolet",
          "RainbowDelimiterCyan",
        },
      }
    end,
  },
}