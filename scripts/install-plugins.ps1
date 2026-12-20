$ErrorActionPreference = "SilentlyContinue"
$lazy = "D:\neovim\data\nvim\lazy"

$repos = @(
  "Mofiqul/vscode.nvim",
  "nvim-tree/nvim-web-devicons",
  "nvim-lualine/lualine.nvim",
  "akinsho/bufferline.nvim",
  "goolord/alpha-nvim",
  "lukas-reineke/indent-blankline.nvim",
  "rcarriga/nvim-notify",
  "folke/which-key.nvim",
  "j-hui/fidget.nvim",
  "karb94/neoscroll.nvim",
  "folke/zen-mode.nvim",
  "SmiteshP/nvim-navic",
  "windwp/nvim-autopairs",
  "kylechui/nvim-surround",
  "numToStr/Comment.nvim",
  "monaqa/dial.nvim",
  "folke/flash.nvim",
  "RRethy/vim-illuminate",
  "NvChad/nvim-colorizer.lua",
  "folke/todo-comments.nvim",
  "folke/trouble.nvim",
  "lewis6991/gitsigns.nvim",
  "f-person/git-blame.nvim",
  "ruifm/gitlinker.nvim",
  "NeogitOrg/neogit",
  "sindrets/diffview.nvim",
  "nvim-pack/nvim-spectre",
  "kevinhwang91/nvim-bqf",
  "declancm/cinnamon.nvim",
  "nyngwang/NeoZoom.lua",
  "nvim-telescope/telescope.nvim",
  "nvim-lua/plenary.nvim",
  "nvim-telescope/telescope-fzf-native.nvim",
  "nvim-telescope/telescope-media-files.nvim",
  "nvim-telescope/telescope-file-browser.nvim",
  "nvim-telescope/telescope-project.nvim",
  "nvim-tree/nvim-tree.lua",
  "ahmedkhalf/project.nvim",
  "olimorris/persisted.nvim",
  "tom-anders/telescope-vim-bookmarks.nvim",
  "MattesGroeger/vim-bookmarks",
  "tversteeg/registers.nvim",
  "akinsho/toggleterm.nvim",
  "voldikss/vim-floaterm",
  "neovim/nvim-lspconfig",
  "williamboman/mason.nvim",
  "hrsh7th/nvim-cmp",
  "hrsh7th/cmp-nvim-lsp",
  "hrsh7th/cmp-buffer",
  "hrsh7th/cmp-path",
  "hrsh7th/cmp-cmdline",
  "saadparwaiz1/cmp_luasnip",
  "L3MON4D3/LuaSnip",
  "rafamadriz/friendly-snippets",
  "ray-x/lsp_signature.nvim",
  "stevearc/conform.nvim",
  "nvim-treesitter/nvim-treesitter",
  "windwp/nvim-ts-autotag",
  "JoosepAlviste/nvim-ts-context-commentstring",
  "HiPhish/rainbow-delimiters.nvim",
  "OXY2DEV/markview.nvim",
  "iamcco/markdown-preview.nvim",
  "dhruvasagar/vim-table-mode",
  "dkarter/bullets.vim",
  "plasticboy/vim-markdown",
  "github/copilot.vim",
  "voldikss/vim-translator",
  "matbme/JABS.nvim",
  "nacro90/numb.nvim",
  "andymass/vim-matchup",
  "moll/vim-bbye",
  "tpope/vim-repeat",
  "tpope/vim-rhubarb",
  "hedyhli/outline.nvim"
)

$mirrors = @(
  "https://ghfast.top/https://github.com/",
  "https://gh-proxy.com/https://github.com/",
  "https://github.com/"
)

function Clone-One($repo) {
  $name = ($repo -split "/")[1]
  $dest = Join-Path $lazy $name
  if (Test-Path (Join-Path $dest ".git")) { return "skip  $name" }

  $branchArg = @()
  if ($repo -eq "nvim-treesitter/nvim-treesitter") { $branchArg = @("-b", "main") }

  for ($attempt = 0; $attempt -lt 3; $attempt++) {
    $m = $mirrors[$attempt % $mirrors.Count]
    Remove-Item $dest -Recurse -Force
    $out = & git clone --depth 1 --single-branch @branchArg ($m + $repo + ".git") $dest 2>&1 | Out-String
    if (Test-Path (Join-Path $dest ".git")) { return "ok    $name" }
  }
  return "FAIL  $name"
}

$results = $repos | ForEach-Object -ThrottleLimit 6 -Parallel {
  $r = $_
  $lz = $using:lazy
  $mir = $using:mirrors
  $name = ($r -split "/")[1]
  $dest = Join-Path $lz $name
  if (Test-Path (Join-Path $dest ".git")) { "skip  $name"; return }
  $branchArg = @()
  if ($r -eq "nvim-treesitter/nvim-treesitter") { $branchArg = @("-b", "main") }
  for ($attempt = 0; $attempt -lt 3; $attempt++) {
    $m = $mir[$attempt % $mir.Count]
    Remove-Item $dest -Recurse -Force -ErrorAction SilentlyContinue
    & git clone --depth 1 --single-branch @branchArg ($m + $r + ".git") $dest 2>&1 | Out-Null
    if (Test-Path (Join-Path $dest ".git")) { "ok    $name"; return }
  }
  "FAIL  $name"
}

$results | Sort-Object | ForEach-Object { $_ }
""
"成功: " + ($results | Where-Object { $_ -like "ok*" } | Measure-Object).Count
"跳过: " + ($results | Where-Object { $_ -like "skip*" } | Measure-Object).Count
"失败: " + ($results | Where-Object { $_ -like "FAIL*" } | Measure-Object).Count
$fails = $results | Where-Object { $_ -like "FAIL*" } | ForEach-Object { ($_ -split "\s+")[1] }
if ($fails) { "失败清单: " + ($fails -join ", ") }