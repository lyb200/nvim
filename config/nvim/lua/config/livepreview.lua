-- HTML/CSS 实时预览（零依赖）
-- 用法: :LivePreview 启动并打开浏览器，再按一次停止
-- 原理: 后台用 node 跑 scripts/live-server.js，保存文件后浏览器自动刷新

local M = {}

local cfg = {
  port_start = 3999,
  port_tries = 20,
  node = "C:/Users/Sameul/tools/nodejs-lts/node.exe",
  script = vim.fn.stdpath("config") .. "/scripts/live-server.js",
}

local state = { job = nil, port = nil, root = nil, url = nil }

local function uv()
  return vim.uv or vim.loop
end

local function port_available(port)
  local sock = uv().new_tcp()
  local bound = sock:bind("127.0.0.1", port)
  pcall(function() sock:close() end)
  return bound
end

local function pick_port()
  for p = cfg.port_start, cfg.port_start + cfg.port_tries do
    if port_available(p) then
      return p
    end
  end
  return nil
end

local function current_dir()
  local name = vim.api.nvim_buf_get_name(0)
  if name == "" then
    return vim.fn.getcwd()
  end
  return vim.fn.fnamemodify(name, ":h")
end

local function open_browser(url)
  if vim.g.livepreview_no_browser == 1 then
    return
  end
  if vim.fn.has("win32") == 1 then
    vim.fn.jobstart({ "cmd.exe", "/c", "start", "", url }, { detach = true })
  elseif vim.fn.has("mac") == 1 then
    vim.fn.jobstart({ "open", url }, { detach = true })
  else
    vim.fn.jobstart({ "xdg-open", url }, { detach = true })
  end
end

local function encode_path(s)
  if vim.uri_encode then
    local ok, res = pcall(vim.uri_encode, s)
    if ok and res then
      return res
    end
  end
  return (s:gsub(" ", "%%20"))
end

local function build_url(port, root)
  local base = "http://127.0.0.1:" .. port .. "/"
  local file = vim.fn.expand("%:t")
  local ext = vim.fn.expand("%:e"):lower()

  if (ext == "html" or ext == "htm") and file ~= "" then
    return base .. encode_path(file)
  end
  if uv().fs_stat(root .. "/index.html") then
    return base .. "index.html"
  end
  return base
end

function M.start()
  if state.job then
    vim.notify("LivePreview 已在运行: " .. (state.url or ""), vim.log.levels.INFO)
    if state.url then
      open_browser(state.url)
    end
    return
  end

  if vim.fn.filereadable(cfg.script) == 0 then
    vim.notify("LivePreview: 找不到 " .. cfg.script, vim.log.levels.ERROR)
    return
  end

  local port = pick_port()
  if not port then
    vim.notify("LivePreview: " .. cfg.port_start .. "-" .. (cfg.port_start + cfg.port_tries) .. " 端口都被占用", vim.log.levels.ERROR)
    return
  end

  local root = current_dir()
  local url = build_url(port, root)

  local job = vim.fn.jobstart({ cfg.node, cfg.script, root, tostring(port) }, {
    stdout_buffered = false,
    stderr_buffered = false,
    on_stdout = function(_, data)
      for _, line in ipairs(data or {}) do
        if line:match("LIVE_SERVER_READY") then
          vim.schedule(function()
            vim.notify("LivePreview: http://127.0.0.1:" .. port, vim.log.levels.INFO)
          end)
        elseif line:match("LIVE_SERVER_ERROR") then
          vim.schedule(function()
            vim.notify("LivePreview 启动失败: " .. line, vim.log.levels.ERROR)
          end)
        end
      end
    end,
    on_stderr = function() end,
    on_exit = function(_, _)
      if state.port == port then
        state.job = nil
        state.port = nil
        state.url = nil
      end
    end,
  })

  if job <= 0 then
    vim.notify("LivePreview: 无法启动 node 进程", vim.log.levels.ERROR)
    return
  end

  state.job = job
  state.port = port
  state.root = root
  state.url = url

  local target = state.url
  vim.defer_fn(function()
    open_browser(target)
  end, 800)
end

function M.stop()
  if not state.job then
    vim.notify("LivePreview 未在运行", vim.log.levels.WARN)
    return
  end
  pcall(vim.fn.jobstop, state.job)
  state.job = nil
  state.port = nil
  state.root = nil
  state.url = nil
  vim.notify("LivePreview 已停止", vim.log.levels.INFO)
end

function M.toggle()
  if state.job then
    M.stop()
  else
    M.start()
  end
end

vim.api.nvim_create_user_command("LivePreview", M.toggle, { desc = "HTML/CSS 实时预览（开关）" })
vim.api.nvim_create_user_command("LivePreviewStop", M.stop, { desc = "停止实时预览" })

vim.keymap.set("n", "<leader>rv", ":LivePreview<CR>", { silent = true, desc = "Preview HTML/CSS" })

vim.api.nvim_create_autocmd("VimLeavePre", {
  callback = function()
    if state.job then
      pcall(vim.fn.jobstop, state.job)
    end
  end,
})

return M