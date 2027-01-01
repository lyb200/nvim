-- harpoon2：把常用文件钉住，一键来回跳。
--
-- 为什么不用旧版的键：旧版 <leader>h = 标记、<leader>u = 菜单。
-- 新版 <leader>h 已经改成「取消搜索高亮」，用户明确要保留，所以标记挪到
-- <leader>H（大写），菜单仍在 <leader>u，跟旧版一致。
-- 注意 whichkey_spec.lua 里原来的 { "<leader>H", "H", "original H" } 已删，
-- 那个位置现在是真映射。

return {
  {
    "ThePrimeagen/harpoon",
    -- 直连 GitHub clone 在这台机器上会超时；镜像前缀由 config/mirror.lua 统一管理
    url = require("config.mirror").url("ThePrimeagen/harpoon"),
    branch = "harpoon2",
    dependencies = { "nvim-lua/plenary.nvim" },
    keys = {
      {
        "<leader>H",
        function() require("harpoon"):list():add() end,
        desc = "Harpoon 标记当前文件",
      },
      {
        "<leader>u",
        function()
          local h = require("harpoon")
          h.ui:toggle_quick_menu(h:list())
        end,
        desc = "Harpoon 文件菜单",
      },
    },
    config = function()
      require("harpoon"):setup()
    end,
  },
}