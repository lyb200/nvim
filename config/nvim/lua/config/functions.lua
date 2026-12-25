-- 常用小工具函数（从旧配置迁移，去掉 sniprun 相关与 Coc 残留）
local M = {}

-- 旧配置里 <leader>y / <leader>Y（可视模式）依赖 :GetSelection，
-- 新版没跟着搬过来，按下去会 E492。这里补上：把选区写进搜索寄存器 /，
-- 之后按 n 就能顺着选区内容往下跳。
vim.api.nvim_create_user_command("GetSelection", function()
  local a, b = vim.fn.getpos("'<"), vim.fn.getpos("'>")
  if a[2] == 0 or b[2] == 0 then
    return
  end
  local lines = vim.fn.getline(a[2], b[2])
  if #lines == 0 then
    return
  end
  if #lines == 1 then
    lines[1] = lines[1]:sub(a[3], b[3])
  else
    lines[1] = lines[1]:sub(a[3])
    lines[#lines] = lines[#lines]:sub(1, b[3])
  end
  vim.fn.setreg("/", table.concat(lines, "\\n"))
end, { range = true, desc = "选区写入搜索寄存器" })

-- lazygit：用 ToggleTerm 的单例终端，按一次开、再按关（不会越按越多）。
-- 没装时明确提示，并把普通 git status 开在终端里兜底。
M._lazygit_term = nil

function M.lazygit()
  if vim.fn.executable("lazygit") ~= 1 then
    vim.notify("未安装 lazygit，改用 git status（可 scoop install lazygit 后启用图形界面）", vim.log.levels.WARN)
    vim.cmd("TermExec cmd='git status'")
    return
  end
  if not M._lazygit_term then
    local Terminal = require("toggleterm.terminal").Terminal
    M._lazygit_term = Terminal:new({ cmd = "lazygit", hidden = true, direction = "float" })
  end
  M._lazygit_term:toggle()
end

function M.toggle_option(option)
  local value = not vim.api.nvim_get_option_value(option, {})
  vim.opt[option] = value
  vim.notify(option .. " set to " .. tostring(value))
end

-- 切换「忽略大小写」搜索。开 IC 时连带 smartcase（全小写忽略大小写、含大写则大小写敏感）；
-- 关 IC 后 smartcase 无意义，一并关掉。大文件高频词替换预览慢的根因是 IC 开启（见工作记录 18:50 条）。
function M.toggle_ignorecase()
  local ic = not vim.o.ignorecase
  vim.o.ignorecase = ic
  vim.o.smartcase = ic
  vim.notify(
    ic and "忽略大小写：开（smartcase）" or "忽略大小写：关（大小写敏感）",
    vim.log.levels.INFO
  )
end

function M.toggle_tabline()
  local value = vim.api.nvim_get_option_value("showtabline", {})
  value = (value == 2) and 0 or 2
  vim.opt.showtabline = value
  vim.notify("showtabline set to " .. tostring(value))
end

local diagnostics_active = true
function M.toggle_diagnostics()
  diagnostics_active = not diagnostics_active
  if diagnostics_active then
    vim.diagnostic.enable()
  else
    vim.diagnostic.disable()
  end
end

function M.isempty(s)
  return s == nil or s == ""
end

function M.smart_quit()
  local bufnr = vim.api.nvim_get_current_buf()
  if vim.bo[bufnr].modified then
    vim.ui.input({ prompt = "有未保存修改，仍要退出？(y/n) " }, function(input)
      if input == "y" then
        vim.cmd("q!")
      end
    end)
  else
    vim.cmd("q!")
  end
end

-- 编译并运行当前文件（C/C++/Python/JS/Go/Lua）
function M.compile_run()
  local ft = vim.bo.filetype
  local file = vim.fn.expand("%:p")
  vim.cmd("write")

  -- system32\bash.exe 是 WSL 占位程序，没装 WSL 发行版时调用会报
  -- WSL_E_DEFAULT_DISTRO_NOT_FOUND；改用 Git for Windows 自带的 Git Bash。
  local bash_exe = [["C:\Program Files\Git\bin\bash.exe"]]

  local cmds = {
    c = "gcc " .. vim.fn.shellescape(file) .. " -o " .. vim.fn.shellescape(vim.fn.expand("%:p:r") .. ".exe") .. " && " .. vim.fn.shellescape(vim.fn.expand("%:p:r") .. ".exe"),
    cpp = "g++ -std=c++17 " .. vim.fn.shellescape(file) .. " -o " .. vim.fn.shellescape(vim.fn.expand("%:p:r") .. ".exe") .. " && " .. vim.fn.shellescape(vim.fn.expand("%:p:r") .. ".exe"),
    python = "python " .. vim.fn.shellescape(file),
    javascript = "node " .. vim.fn.shellescape(file),
    go = "go run " .. vim.fn.shellescape(file),
    lua = "lua " .. vim.fn.shellescape(file),
    sh = bash_exe .. " " .. vim.fn.shellescape(file),
  }

  local cmd = cmds[ft]
  if not cmd then
    vim.notify("CompileRun: 暂不支持 " .. ft, vim.log.levels.WARN)
    return
  end

  vim.cmd("ToggleTerm direction=float size=15")
  vim.defer_fn(function()
    vim.api.nvim_chan_send(vim.b.terminal_job_id, cmd .. "\r")
  end, 200)
end

vim.api.nvim_create_user_command("CompileRun", M.compile_run, { desc = "编译并运行当前文件" })
vim.keymap.set("n", "<leader>rc", ":CompileRun<CR>", { silent = true, desc = "run code" })

--- 清掉每行末尾的空格与制表符。<leader>o
--- 只在本 buffer 上跑一次，不需要保存，也不影响保存速度。
function M.trim_space()
  local buf = vim.api.nvim_get_current_buf()
  local lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
  local count = 0
  for i, line in ipairs(lines) do
    local trimmed = line:gsub("%s+$", "")
    if trimmed ~= line then
      lines[i] = trimmed
      count = count + 1
    end
  end
  if count == 0 then
    vim.notify("Trim space：没有多余空格", vim.log.levels.INFO)
    return
  end
  local view = vim.fn.winsaveview()
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  vim.fn.winrestview(view)
  vim.notify(("Trim space：清理了 %d 行"):format(count), vim.log.levels.INFO)
end

vim.api.nvim_create_user_command("TrimSpace", M.trim_space, { desc = "清掉行尾空白" })

--- \g：用 figlet 生成 ASCII 字符画并插到光标后（旧版是 :r !figlet）
--- figlet 是外部程序，没装时给一句提示，不要留一个按了只会报错的死键
function M.figlet()
  if vim.fn.executable("figlet") == 0 then
    vim.notify("Get_picture 需要 figlet：scoop install figlet 之后可用", vim.log.levels.WARN)
    return
  end
  local text = vim.fn.input("figlet: ")
  if text == "" then
    return
  end
  local out = vim.fn.systemlist({ "figlet", text })
  if vim.v.shell_error ~= 0 or #out == 0 then
    vim.notify("figlet 执行失败", vim.log.levels.ERROR)
    return
  end
  vim.api.nvim_put(out, "l", true, true)
end

--- sb / sw / sW：拿光标下的词去搜索引擎里查（旧版靠 open-url 插件，新版没装它）
--- kind = "baidu" | "bing" | "wiki"
function M.web_search(kind)
  local base = ({
    baidu = "https://www.baidu.com/s?wd=",
    bing = "https://cn.bing.com/search?q=",
    wiki = "https://zh.wikipedia.org/wiki/Special:Search?search=",
  })[kind]
  if not base then
    return
  end
  local word = vim.fn.expand("<cword>")
  if word == "" then
    vim.notify("光标下没有词", vim.log.levels.WARN)
    return
  end
  local url = base .. vim.uri_encode(word)
  if vim.fn.has("win32") == 1 then
    vim.fn.jobstart({ "cmd.exe", "/c", "start", "", url }, { detach = true })
  else
    vim.fn.jobstart({ "xdg-open", url }, { detach = true })
  end
end

--- <F2>：重命名当前文件（旧版用 renamer.nvim，那个插件 2022 年就停更了，这里自己实现）
--- 走 :saveas，buffer 名和光标、undo 都跟着走到新文件，最后删掉旧文件
function M.rename_file()
  local buf = vim.api.nvim_get_current_buf()
  local old = vim.api.nvim_buf_get_name(buf)
  if old == "" then
    vim.notify("Rename：当前 buffer 还没有文件名，先 :w 存一次", vim.log.levels.WARN)
    return
  end
  if vim.bo[buf].modified then
    vim.notify("Rename：先保存改动（:w）再重命名", vim.log.levels.WARN)
    return
  end
  local dir = vim.fn.fnamemodify(old, ":h")
  local name = vim.fn.fnamemodify(old, ":t")
  vim.ui.input({ prompt = "Rename file: ", default = name }, function(input)
    if input == nil then
      return
    end
    input = vim.trim(input)
    if input == "" or input == name then
      return
    end
    local new = input
    if not new:match("[/\\]") then
      new = dir .. "/" .. new -- 只给了文件名就留在同一目录
    end
    new = vim.fn.fnamemodify(new, ":p")
    if vim.fn.filereadable(new) == 1 then
      vim.notify("Rename：目标已存在 " .. new, vim.log.levels.ERROR)
      return
    end
    vim.cmd("silent saveas " .. vim.fn.fnameescape(new))
    if vim.fn.delete(old) ~= 0 then
      vim.notify("Rename：已写到新文件，但旧文件删不掉：" .. old, vim.log.levels.WARN)
      return
    end
    vim.notify("Rename：" .. name .. " → " .. vim.fn.fnamemodify(new, ":t"), vim.log.levels.INFO)
  end)
end

return M