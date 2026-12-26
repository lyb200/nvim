local opts = { noremap = true, silent = true }
local term_opts = { silent = true }
local keymap = vim.api.nvim_set_keymap

-- leader 键
keymap("", "<Space>", "<Nop>", opts)
keymap("", "s", "<Nop>", opts)
-- \ 是速查表入口（\c 按键表、\a Alt 表、\F 功能键表、\h 常用原生键）。
-- 跟 s 一样先占成 <Nop>，which-key 才会把它当「有子项的前缀」在按下时弹菜单。
keymap("", "\\", "<Nop>", opts)

-- 替换（沿用旧版的 \s）：normal 全文 %s，visual 只替换选区
-- 执行后光标停在 \v 后面的 / 之间，输模式串，Tab 跳到替换串
-- 注意：这里不能用 silent=true。<silent> 会让映射执行期间禁止重绘，
-- 而该映射结束时停在命令行等待输入（映射并未真正结束），屏幕就不会刷新，
-- 表现为「按 \s 后命令行一片空白，再按任意键内容才突然出现」。
keymap("n", "\\s", ":%s/\\v/g<left><left>", { noremap = true, silent = false, desc = "Substitute" })
keymap("x", "\\s", ":s/\\v/g<left><left>", { noremap = true, silent = false, desc = "Substitute (selection)" })

-- 常用替换
keymap("v", "Y", '"+y', opts)
keymap("n", ";", ":", { noremap = true, silent = false })
keymap("v", ";", ":", { noremap = true, silent = false })
keymap("n", ",", ";", { noremap = true, silent = false })

-- 折行浏览
keymap("n", "k", "v:count == 0 ? 'gk' : 'k'", { noremap = true, expr = true, silent = true })
keymap("n", "j", "v:count == 0 ? 'gj' : 'j'", { noremap = true, expr = true, silent = true })

-- 行首行尾跳转
keymap("n", "se", 'col(".")==1?"$":"0"', { noremap = true, expr = true, silent = true, desc = "Line begin / end" })
keymap("v", "se", 'col(".")==1?"$":"0"', { noremap = true, expr = true, silent = true, desc = "Line begin / end" })

-- 全选类操作
keymap("o", "al", ":<c-u>normal! ggVG<CR>", opts)
keymap("n", "val", "ggVG", opts)

-- 保存与退出
keymap("n", "S", ":w<CR>", opts)
keymap("n", "Q", ":q<CR>", opts)

vim.cmd([[
  cnoreabbrev Wq wq
  cnoreabbrev WQ wq
  cnoreabbrev W w
  cnoreabbrev Q q
  cnoreabbrev git Git
  cnoreabbrev gitd Git diff
  cnoreabbrev gits Git status
  cnoreabbrev gita Git add .
  cnoreabbrev gitc Git commit -m '
  cnoreabbrev gitp Git push
  cnoreabbrev gitl Git pull
]])

keymap("c", "<C-S>", ":<C-u>w !sudo tee > /dev/null %", { noremap = true })

-- 搜索走 very magic
keymap("n", "/", "/\\v", {})
keymap("n", "?", "?\\v", {})

-- 选区送入搜索寄存器
keymap("v", "<leader>y", ":<C-u>GetSelection<CR>gv", opts)
keymap("v", "<Leader>Y", ":<C-u>GetSelection<CR>:set hlsearch<CR>", opts)

keymap("n", "&", ":&&<CR>", { noremap = true })
keymap("x", "&", ":&&<CR>", { noremap = true })

-- 命令行光标移动
keymap("c", "<C-A>", "<Home>", { noremap = true, silent = false })
keymap("c", "<C-E>", "<END>", { noremap = true, silent = false })
keymap("c", "<C-P>", "<UP>", { noremap = true, silent = false })
keymap("c", "<C-N>", "<Down>", { noremap = true, silent = false })
keymap("c", "<C-H>", "<Left>", { noremap = true, silent = false })
keymap("c", "<C-L>", "<Right>", { noremap = true, silent = false })
keymap("c", "<M-H>", "<S-Left>", { noremap = true, silent = false })
keymap("c", "<M-L>", "<S-Right>", { noremap = true, silent = false })

-- 插入模式方向移动：Ctrl+hjkl
-- 注意 Ctrl+h 因此不再等同退格，删除请用 Backspace 键
keymap("i", "<C-h>", "<Left>", opts)
keymap("i", "<C-j>", "<Down>", opts)
keymap("i", "<C-k>", "<Up>", opts)
keymap("i", "<C-l>", "<Right>", opts)
-- 备用一组：部分中文输入法或图形前端会拦掉 Ctrl+字母，Alt 组合通常不受影响
keymap("i", "<A-h>", "<Left>", opts)
keymap("i", "<A-j>", "<Down>", opts)
keymap("i", "<A-k>", "<Up>", opts)
keymap("i", "<A-l>", "<Right>", opts)
keymap("i", "<C-u>", "<C-g>u<C-u>", opts)
keymap("i", "<C-w>", "<C-g>u<C-w>", opts)
keymap("i", "<Esc>", "<ESC>:set iminsert=0 imsearch=0<CR>", opts)

-- 窗口切换
keymap("n", "<C-h>", "<C-w>h", opts)
keymap("n", "<C-j>", "<C-w>j", opts)
keymap("n", "<C-k>", "<C-w>k", opts)
keymap("n", "<C-l>", "<C-w>l", opts)

-- 窗口尺寸
keymap("n", "<C-Up>", ":resize +2<CR>", opts)
keymap("n", "<C-Down>", ":resize -2<CR>", opts)
keymap("n", "<C-Left>", ":vertical resize -2<CR>", opts)
keymap("n", "<C-Right>", ":vertical resize +2<CR>", opts)

-- buffer 切换
keymap("n", "<S-l>", ":bnext<CR>", opts)
keymap("n", "<S-h>", ":bprevious<CR>", opts)

-- 移动行
keymap("n", "<A-j>", "<Esc>:move .+1<CR>==gi", opts)
keymap("n", "<A-k>", "<Esc>:move .-2<CR>==gi", opts)

-- 快速退出插入
keymap("i", "jk", "<ESC>", opts)

-- 可视模式缩进保持选中
keymap("v", "<", "<gv", opts)
keymap("v", ">", ">gv", opts)
keymap("v", "<A-j>", ":move .+1<CR>==", opts)
keymap("v", "<A-k>", ":move .-2<CR>==", opts)
keymap("v", "p", '"_dP', opts)
keymap("x", "<A-j>", ":move '>+1<CR>gv-gv", opts)
keymap("x", "<A-k>", ":move '<-2<CR>gv-gv", opts)

-- 终端切换
keymap("t", "<C-h>", "<C-\\><C-N><C-w>h", term_opts)
keymap("t", "<C-j>", "<C-\\><C-N><C-w>j", term_opts)
keymap("t", "<C-k>", "<C-\\><C-N><C-w>k", term_opts)
keymap("t", "<C-l>", "<C-\\><C-N><C-w>l", term_opts)

-- 自定义
keymap("n", "<esc><esc>", "<cmd>nohlsearch<cr>", opts)
-- 签名帮助：不能占用 <TAB>。Vim 里 <C-i> 与 <TAB> 是同一个键码（0x09），
-- 一旦映射了 normal 模式的 <TAB>，Ctrl+I 的"跳到较新位置"就失效了。
-- 也不能占用 <C-k>：上面已经用它做窗口上移，会互相覆盖。
keymap("n", "<C-s>", "<cmd>lua vim.lsp.buf.signature_help()<CR>", opts)
keymap("n", "sc", "<cmd>Bdelete!<CR>", vim.tbl_extend("force", opts, { desc = "Delete curBuffer" }))
-- 旧版 <F2> 是 renamer.nvim 改当前文件名，新版自己实现（normal 和 insert 都能按）
keymap("n", "<F2>", "<cmd>lua require('config.functions').rename_file()<cr>", { noremap = true, silent = true, desc = "Rename file" })
keymap("i", "<F2>", "<cmd>lua require('config.functions').rename_file()<cr>", { noremap = true, silent = true, desc = "Rename file" })
keymap("n", "<F3>", "<cmd>NvimTreeToggle<cr>", opts)
-- Telescope 一律走 lua 调用：:Telescope 命令在 lazy 懒加载下执行一次就会被清掉
keymap("n", "<F4>", "<cmd>lua require('telescope.builtin').resume()<cr>", { noremap = true, silent = true, desc = "Telescope resume" })
keymap("n", "<F6>", "<cmd>lua require('telescope.builtin').commands()<cr>", { noremap = true, silent = true, desc = "Telescope commands" })
-- 旧版 <F5> 绑的是 :mode。查下来 :mode 在 Vim/Neovim 里是历史遗留的空命令
-- （不报错、也没有任何输出，0.9 和 0.12 都是如此），旧版 which-key 给它写的描述
-- 其实是 "refresh screen"。所以这里用真正能刷屏的 :redraw!，键位和意图都保住。
keymap("n", "<F5>", "<cmd>redraw!<cr>", { noremap = true, silent = true, desc = "Redraw screen" })
-- 旧版 <F7> 是 TSHighlightCapturesUnderCursor（那个插件没搬过来）。
-- 新版用内置 :Inspect 顶：光标停在字符上按，能看到它命中的高亮组和继承链。
keymap("n", "<F7>", "<cmd>Inspect<cr>", { noremap = true, silent = true, desc = "Inspect highlight" })
keymap("n", "<F11>", "<cmd>lua vim.lsp.buf.references()<CR>", opts)
keymap("n", "<F12>", "<cmd>lua vim.lsp.buf.definition()<CR>", opts)
keymap("n", "<C-p>", "<cmd>lua require('telescope.builtin').find_files()<cr>", { noremap = true, silent = true, desc = "Telescope find_files" })
keymap("n", "<C-t>", "<cmd>lua vim.lsp.buf.document_symbol()<cr>", opts)
keymap("n", "<C-z>", "<cmd>ZenMode<cr>", opts)
-- 打开光标下的链接：Windows 没有 $BROWSER，原来那版必然报"不是内部或外部命令"
vim.keymap.set("n", "gx", function()
  local url = vim.fn.expand("<cfile>")
  if url == "" then
    return
  end
  if vim.fn.has("win32") == 1 then
    vim.fn.jobstart({ "cmd.exe", "/c", "start", "", url }, { detach = true })
  else
    vim.fn.jobstart({ "xdg-open", url }, { detach = true })
  end
end, { silent = true, desc = "Open URL" })
-- <CR> 恢复 Vim 默认：help 里跳 tag、quickfix 跳转、补全确认都要用它，
-- 全局占用会把这三处一起吃掉。放大窗口改到 <Space><CR>。
keymap("n", "<Space><CR>", "<cmd>NeoZoomToggle<CR>", { noremap = true, silent = true, nowait = true, desc = "Zoom toggle" })
-- 原来 = 打开 JABS 的 buffer 侧边栏，JABS 已移除，= 恢复 Vim 原生缩进操作符
-- keymap("n", "=", "<cmd>JABSOpen<CR>", { noremap = true, silent = true, nowait = true })

keymap("n", "<space>a", "<cmd>Alpha<cr>", opts)
keymap("n", "<space>e", "<cmd>NvimTreeToggle<cr>", opts)
keymap("n", "<space>h", "<cmd>nohlsearch<CR>", opts)
keymap("n", "<space>i", "<cmd>lua require('config.functions').toggle_ignorecase()<cr>", { noremap = true, silent = true, desc = "切换忽略大小写（smartcase 联动）" })

-- 可视模式下 * / # 搜索选中文本
vim.cmd([[
  function! s:VSetSearch(cmdtype)
    let temp = @s
    norm! gv"sy
    let @/ = '\V' . substitute(escape(@s, a:cmdtype.'\'), '\n', '\\n', 'g')
    let @s = temp
  endfunction
]])
keymap("x", "*", ":<C-u>call VSetSearch('/')<CR>/<C-R>=@/<CR><CR>", opts)
keymap("x", "#", ":<C-u>call VSetSearch('?')<CR>?<C-R>=@/<CR><CR>", opts)