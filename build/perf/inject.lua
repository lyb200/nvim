-- 按键注入 + Lua 指令级采样器（不修改配置，仅由 +lua dofile(...) 载入）
-- 环境变量：
--   PERF_INJECT_DELAY   启动后等待多少毫秒再注入按键（默认 6000）
--   PERF_INJECT_KEYS    要注入的按键串（默认 "\s 汤"，Windows 上反斜杠原样传）
--   PERF_INJECT_POST    注入后再等多少毫秒收尾（默认 6000）
--   PERF_INJECT_QUIT    1=收尾后退出（默认 1）
--   PERF_HOOK_DUMP      若设置，则开启 Lua 指令级采样并输出到该文件
--   PERF_HOOK_INTERVAL  每 N 条 Lua 指令采一次（默认 5000）
--   PERF_AUGROUP_CLEAR  逗号分隔的 augroup 名，注入前清掉（运行时禁用对应模块）
--   PERF_LOG            运行日志路径（默认同目录 perf-inject.log）

local uv = vim.uv or vim.loop

local delay    = tonumber(os.getenv('PERF_INJECT_DELAY') or '6000')
local keys     = os.getenv('PERF_INJECT_KEYS') or '\\s 汤'
local post     = tonumber(os.getenv('PERF_INJECT_POST') or '6000')
local do_quit  = (os.getenv('PERF_INJECT_QUIT') or '1') ~= '0'
local dumpfile = os.getenv('PERF_HOOK_DUMP')
local interval = tonumber(os.getenv('PERF_HOOK_INTERVAL') or '5000')
local logpath  = os.getenv('PERF_LOG') or 'D:/neovim/build/perf/perf-inject.log'

local counts, total, hooking = {}, 0, false
local state = { last = nil }

local function log(msg)
  local f = io.open(logpath, 'a')
  if f then
    f:write(string.format('[%s] %s\n', os.date('%H:%M:%S'), msg))
    f:close()
  end
end

local traces_left = tonumber(os.getenv('PERF_TRACE') or '0')

local function hookfn()
  total = total + 1
  local info = debug.getinfo(2, 'Sl')
  if info then
    local k = (info.short_src or '?') .. ':' .. tostring(info.currentline or 0)
    counts[k] = (counts[k] or 0) + 1
    if traces_left > 0 and k:find('languagetree') then
      traces_left = traces_left - 1
      local parts = { 'TRACE @' .. k }
      for b, _ in pairs(vim.treesitter.highlighter.active) do
        parts[#parts + 1] = string.format('  active-hl buf=%d bt=%s ft=%s lines=%d name=%s',
          b, tostring(vim.bo[b].buftype), tostring(vim.bo[b].filetype),
          vim.api.nvim_buf_is_loaded(b) and vim.api.nvim_buf_line_count(b) or -1,
          vim.api.nvim_buf_is_loaded(b) and vim.api.nvim_buf_get_name(b) or '?')
      end
      parts[#parts + 1] = '  cur win buf=' .. tostring(vim.api.nvim_win_get_buf(0)) .. ' (is-local=' .. tostring(vim.g.perf_diag_local) .. ')'
      parts[#parts + 1] = debug.traceback('', 2)
      log(table.concat(parts, '\n'))
    end
  end
end

local function start_hook()
  if not dumpfile or hooking then return end
  hooking = true
  debug.sethook(hookfn, '', interval)
  log('lua hook on, interval=' .. interval)
end

local function stop_hook()
  if hooking then
    hooking = false
    debug.sethook()
  end
end

local function dump_hook()
  if not dumpfile then return end
  stop_hook()
  local list = {}
  for k, v in pairs(counts) do list[#list + 1] = { k, v } end
  table.sort(list, function(a, b) return a[2] > b[2] end)
  local f = io.open(dumpfile, 'w')
  if not f then return end
  f:write(string.format('total_samples=%d interval=%d keys=%s\n', total, interval, keys))
  local lim = math.min(#list, 300)
  for i = 1, lim do
    local pct = total > 0 and (100 * list[i][2] / total) or 0
    f:write(string.format('%8d  %5.1f%%  %s\n', list[i][2], pct, list[i][1]))
  end
  f:close()
  log(string.format('hook dumped: %s (%d samples, %d sites)', dumpfile, total, #list))
end

-- 可选：注入前清掉指定 augroup（运行时禁用某模块，不改配置文件）
local clear_groups = os.getenv('PERF_AUGROUP_CLEAR')
local function clear_augroups()
  if not clear_groups or clear_groups == '' then return end
  for name in clear_groups:gmatch('[^,]+') do
    name = name:gsub('^%s+', ''):gsub('%s+$', '')
    if name ~= '' then
      local ok, err = pcall(vim.api.nvim_del_augroup_by_name, name)
      log(string.format('clear augroup %s -> %s', name, ok and 'ok' or tostring(err)))
    end
  end
end

-- 逐字符注入（间隔 PERF_INJECT_GAP 毫秒，模拟真人打字），并可选测量每次 CmdlineChanged 的间隔
local gap = tonumber(os.getenv('PERF_INJECT_GAP') or '400')

local function setup_cmdline_timing()
  if (os.getenv('PERF_CMDLINE_TIMING') or '0') == '0' then return end
  local group = vim.api.nvim_create_augroup('PerfCmdlineTiming', { clear = true })
  vim.api.nvim_create_autocmd('CmdlineChanged', {
    group = group,
    callback = function()
      local now = uv.hrtime()
      local dt = state.last and (now - state.last) / 1e6 or 0
      state.last = now
      log(string.format('CmdlineChanged  +%8.1f ms  cmdline=%s', dt, vim.fn.getcmdline()))
    end,
  })
  vim.api.nvim_create_autocmd('CmdlineLeave', {
    group = group,
    callback = function()
      log(string.format('CmdlineLeave    +%8.1f ms', state.last and (uv.hrtime() - state.last) / 1e6 or 0))
    end,
  })
  log('cmdline timing on')
end

local function diag()
  if (os.getenv('PERF_DIAG') or '0') == '0' then return end
  for _, b in ipairs(vim.api.nvim_list_bufs()) do
    if vim.api.nvim_buf_is_loaded(b) then
      local name = vim.api.nvim_buf_get_name(b)
      local lines = vim.api.nvim_buf_line_count(b)
      local hl = vim.treesitter.highlighter.active[b] and 'hl' or '-'
      local ok, parser = pcall(vim.treesitter.get_parser, b)
      local info = ''
      if ok and parser then
        local rok, regions = pcall(function() return #parser:included_regions() end)
        local cok, children = pcall(function() return #parser:children() end)
        info = string.format(' regions=%s children=%s', tostring(rok and regions or 'err'), tostring(cok and children or 'err'))
      else
        info = ' no-parser'
      end
      log(string.format('buf %d ft=%s lines=%d %s%s  %s', b, vim.bo[b].filetype, lines, hl, info, name))
    end
  end
end

local function fire()
  diag()
  clear_augroups()
  local cmds = os.getenv('PERF_VIM_CMDS')
  if cmds and cmds ~= '' then
    for c in cmds:gmatch('[^;]+') do
      local ok, err = pcall(vim.cmd, c)
      log(string.format('cmd [%s] -> %s', c, ok and 'ok' or tostring(err)))
    end
  end
  setup_cmdline_timing()
  start_hook()
  log(string.format('inject keys: %s (gap=%dms, inccommand=%s, buf=%s, lines=%d)',
    keys, gap, tostring(vim.o.inccommand), vim.api.nvim_buf_get_name(0), vim.api.nvim_buf_line_count(0)))
  local chars = vim.fn.split(keys, '\\zs')
  local i = 0
  local function step()
    if i >= #chars then return end
    i = i + 1
    state.last = uv.hrtime()
    vim.api.nvim_input(chars[i])
    vim.defer_fn(step, gap)
  end
  step()
  vim.defer_fn(function()
    dump_hook()
    log('finalizing')
    if do_quit then
      vim.defer_fn(function()
        vim.cmd('qall!')
      end, 800)
    end
  end, post)
end

vim.defer_fn(fire, delay)
log(string.format('inject.lua loaded, delay=%d post=%d', delay, post))
