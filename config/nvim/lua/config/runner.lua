-- 代码片段执行器（替代 sniprun，零编译依赖）
--   <leader>rs  运行选区
--   <leader>rS  运行整个文件
--   :RunSnip    同上（可视模式带范围）
-- 支持 lua / python / javascript

local M = {}

-- 内核路径优先读持久用户变量 NEOVIM_BIN（换内核位置只改这一处环境变量），缺省回落到部署默认。
local nvim_exe = (vim.env.NEOVIM_BIN or "D:/neovim/bin/nvim.exe"):gsub("\\", "/")

local exe = {
  nvim = nvim_exe,
  python = "C:/Users/Sameul/tools/python312/python.exe",
  node = "C:/Users/Sameul/tools/nodejs-lts/node.exe",
}

local runners = {
  lua = { kind = "nvim", ext = ".lua", label = "Lua (nvim)" },
  python = { kind = "exe", exe = "python", ext = ".py", label = "Python" },
  javascript = { kind = "exe", exe = "node", ext = ".js", label = "JavaScript" },
  javascriptreact = { kind = "exe", exe = "node", ext = ".jsx", label = "JavaScript" },
}

local function show_output(lines, title)
  local buf = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  vim.bo[buf].modifiable = false
  vim.bo[buf].bufhidden = "wipe"

  local width = math.min(110, math.max(40, math.floor(vim.o.columns * 0.8)))
  local height = math.min(22, math.max(3, #lines))
  local row = math.floor((vim.o.lines - height) / 2)
  local col = math.floor((vim.o.columns - width) / 2)

  local ok, win = pcall(vim.api.nvim_open_win, buf, true, {
    relative = "editor",
    row = row,
    col = col,
    width = width,
    height = height,
    style = "minimal",
    border = "rounded",
    title = title,
    title_pos = "center",
  })
  if not ok then
    win = vim.api.nvim_open_win(buf, true, {
      relative = "editor",
      row = row,
      col = col,
      width = width,
      height = height,
      style = "minimal",
      border = "rounded",
    })
  end

  local function close()
    if vim.api.nvim_win_is_valid(win) then
      pcall(vim.api.nvim_win_close, win, true)
    end
  end
  vim.keymap.set("n", "q", close, { buffer = buf, silent = true })
  vim.keymap.set("n", "<Esc>", close, { buffer = buf, silent = true })
  vim.keymap.set("n", "<CR>", close, { buffer = buf, silent = true })
end

local function run_code(code, ft, name)
  local spec = runners[ft]
  if not spec then
    local supported = {}
    for k in pairs(runners) do
      supported[#supported + 1] = k
    end
    table.sort(supported)
    vim.notify("RunSnip: 不支持 " .. (ft ~= "" and ft or "未知") .. "，当前支持: " .. table.concat(supported, ", "), vim.log.levels.WARN)
    return
  end

  local tmp = vim.fn.tempname() .. spec.ext
  local fh, ferr = io.open(tmp, "w")
  if not fh then
    vim.notify("RunSnip: 无法写入临时文件 " .. tostring(ferr), vim.log.levels.ERROR)
    return
  end
  fh:write(code)
  fh:close()

  local cmd
  if spec.kind == "nvim" then
    cmd = { exe.nvim, "--headless", "-u", "NONE", "-c", "luafile " .. tmp:gsub("\\", "/"), "-c", "qa!" }
  else
    cmd = { exe[spec.exe], tmp }
  end

  local out, err = {}, {}
  local job = vim.fn.jobstart(cmd, {
    stdout_buffered = true,
    stderr_buffered = true,
    on_stdout = function(_, data)
      if data then out = data end
    end,
    on_stderr = function(_, data)
      if data then err = data end
    end,
    on_exit = function(_, code)
      vim.schedule(function()
        local lines = {}
        for _, l in ipairs(out) do
          if l ~= "" then lines[#lines + 1] = l end
        end
        for _, l in ipairs(err) do
          if l ~= "" then lines[#lines + 1] = "! " .. l end
        end
        if #lines == 0 then lines = { "(无输出)" } end
        lines[#lines + 1] = ""
        lines[#lines + 1] = "── exit " .. tostring(code) .. " ──  q 关闭"
        show_output(lines, name .. "  [" .. spec.label .. "]")
        pcall(vim.fn.delete, tmp)
      end)
    end,
  })

  if job <= 0 then
    pcall(vim.fn.delete, tmp)
    vim.notify("RunSnip: 启动 " .. spec.label .. " 失败", vim.log.levels.ERROR)
  end
end

function M.run(opts)
  local lines
  if opts and opts.range and opts.range > 0 then
    lines = vim.api.nvim_buf_get_lines(0, opts.line1 - 1, opts.line2, false)
  else
    lines = vim.api.nvim_buf_get_lines(0, 0, -1, false)
  end
  local name = vim.fn.expand("%:t")
  if name == "" then name = "untitled" end
  run_code(table.concat(lines, "\n"), vim.bo.filetype, name)
end

vim.api.nvim_create_user_command("RunSnip", M.run, { range = true, desc = "运行选中片段或当前文件" })

vim.keymap.set("v", "<leader>rs", ":<C-u>RunSnip<CR>", { silent = true, desc = "Run range" })
vim.keymap.set("n", "<leader>rS", ":RunSnip<CR>", { silent = true, desc = "Run File" })

return M