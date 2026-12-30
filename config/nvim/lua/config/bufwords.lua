-- 大缓冲区专用的「缓冲区词」补全源（blink.cmp 自定义源）
--
-- 为什么需要它：blink 内置的 buffer 源每次取词都要把整篇文本重新扫一遍，
-- 超过 max_async_buffer_size（默认 20 万字节）直接返回空。本机笔记 1.8–2.5 MB，
-- 不是"慢"，而是"完全没有"；把上限放开（2026-12-29 试过 350 万）会让每次输入改动
-- 都重扫整篇，实测大笔记里弹一次菜单要 230–310 ms。
--
-- 这里改成 cmp-buffer 那套思路（旧版一直好用的原因）：一次性建索引，之后靠
-- nvim_buf_attach 的 on_lines 只处理改动的那几行。区别只在"什么时候干活"：
-- on_lines 里只记区间，真正取词放到 get_completions（scheduled 上下文）里做，
-- 所以每次按键的开销是"读 1 行 + 去重"，微秒级。
--
-- 分工：字节数 < min_bytes 的缓冲区交给 blink 内置 buffer 源（它在那个体量下很快），
-- 本源只在 >= min_bytes（默认 200 KB）的缓冲区里启用，两者不重叠、互不干扰。
-- 门槛取 200 KB 而不是 300 KB：内置源的上限 max_async_buffer_size 正是 200000 字节，
-- 再往上它就返回空表了；对齐到 200 KB 才不会留下「200–300 KB 两边都不管」的空档。

local api = vim.api

local M = {}

--- @class BufWordsOpts
--- @field min_bytes number 只接管不小于这个字节数的缓冲区
--- @field max_words number 词表上限，超了就不再收新词（防内存失控）
--- @field max_scan_lines number 单次改动超过这么多行就当作整篇重扫

local defaults = {
  min_bytes = 200000,
  max_words = 200000,
  max_scan_lines = 3000,
}

--- @type table<integer, table>
local states = {}

local function buf_bytes(bufnr)
  -- nvim_buf_get_offset(bufnr, N)（N = 行数）就是整篇字节数；-1 会报 Index out of bounds
  local ok, offset = pcall(api.nvim_buf_get_offset, bufnr, api.nvim_buf_line_count(bufnr))
  if ok and type(offset) == 'number' then return offset end
  return 0
end

local function get_words(text)
  local ok, words = pcall(function() return require('blink.cmp.fuzzy').get_words(text) end)
  if ok and type(words) == 'table' then return words end
  return {}
end

local function new_item(word)
  return {
    label = word,
    insertText = word,
    kind = require('blink.cmp.types').CompletionItemKind.Text,
    insertTextFormat = vim.lsp.protocol.InsertTextFormat.PlainText,
  }
end

--- 把一段文本里的新词收进索引，返回是否真的新增
local function ingest(state, text)
  if text == nil or text == '' then return false end
  if state.count >= state.max_words then return false end

  local added = false
  for _, word in ipairs(get_words(text)) do
    local len = #word
    -- 太短没价值，太长多半是粘贴进来的整段，跳过
    if len >= 2 and len <= 100 and not state.seen[word] then
      state.seen[word] = true
      state.count = state.count + 1
      state.items[state.count] = new_item(word)
      state.lowers[state.count] = word:lower()
      added = true
      if state.count >= state.max_words then break end
    end
  end
  return added
end

local function full_parse(state)
  local bufnr = state.bufnr
  if not api.nvim_buf_is_valid(bufnr) then return end
  -- 正在解析时又被要求重扫（比如刚粘贴进一大段），记个标记，等这一轮结束再来一次，
  -- 否则会被这里的 return 丢掉，索引就一直停在旧内容上
  if state.parsing then
    state.reparse_pending = true
    return
  end
  state.parsing = true

  local parser = require('blink.cmp.sources.buffer.parser')
  local tick = api.nvim_buf_get_changedtick(bufnr)

  -- 借 blink 自己的取词器：prefer_rust 时整篇在 Rust 工作线程里跑，
  -- 1.8 MB 实测 81 ms、2.5 MB 103 ms，主线程不阻塞。
  parser
    .get_buf_words(bufnr, false, {
      max_sync_buffer_size = 0,
      max_async_buffer_size = math.huge,
      fuzzy_implementation_type = 'rust',
    })
    :map(function(words)
      state.parsing = false
      state.seen = {}
      state.items = {}
      state.lowers = {}
      state.count = 0

      for _, word in ipairs(words or {}) do
        local len = #word
        if len >= 2 and len <= 100 and not state.seen[word] then
          state.seen[word] = true
          state.count = state.count + 1
          state.items[state.count] = new_item(word)
          state.lowers[state.count] = word:lower()
          if state.count >= state.max_words then break end
        end
      end

      state.ready = true
      state.tick = tick

      -- 解析期间敲进去的字都记在 dirty_ranges 里，这里补扫一遍
      -- （重复词会被 seen 挡掉，所以不必区分先后）
      if #state.dirty_ranges > 0 then state.pending_drain = true end

      if state.reparse_pending then
        state.reparse_pending = nil
        full_parse(state)
      end
    end)
    :catch(function(err)
      state.parsing = false
      state.failed = tostring(err)
      if state.reparse_pending then
        state.reparse_pending = nil
        full_parse(state)
      end
    end)
end

local function drain(state)
  local ranges = state.dirty_ranges
  if #ranges == 0 then return false end
  state.dirty_ranges = {}

  local bufnr = state.bufnr
  if not api.nvim_buf_is_valid(bufnr) then return false end
  local total = api.nvim_buf_line_count(bufnr)
  local added = false

  for _, r in ipairs(ranges) do
    local first = math.max(0, math.min(r[1] or 0, total))
    local last = r[2] == -1 and total or math.max(first, math.min(r[2] or total, total))
    if last > first then
      local ok, lines = pcall(api.nvim_buf_get_lines, bufnr, first, last, false)
      if ok then
        if ingest(state, table.concat(lines, '\n')) then added = true end
      end
    end
  end
  return added
end

local function attach(state)
  if state.attached then return end
  state.attached = true

  api.nvim_buf_attach(state.bufnr, false, {
    on_lines = function(_, bufnr, changedtick, first, old_last, new_last)
      local st = states[bufnr]
      if st == nil then return true end
      st.tick = changedtick

      -- 大改动（粘贴整篇、undo 大段）不逐行处理，直接整篇重扫
      if (new_last - first) > st.max_scan_lines or (old_last - first) > st.max_scan_lines then
        st.dirty_ranges = {}
        st.ready = false
        full_parse(st)
        return false
      end

      -- 只记区间，真正的取词留到 get_completions（那里是安全上下文）
      local n = #st.dirty_ranges + 1
      if n > 400 then st.dirty_ranges = {} n = 1 end
      st.dirty_ranges[n] = { first, new_last }
      return false
    end,

    on_reload = function(_, bufnr)
      local st = states[bufnr]
      if st == nil then return end
      st.ready = false
      st.seen = {}
      st.items = {}
      st.lowers = {}
      st.count = 0
      st.dirty_ranges = {}
      full_parse(st)
    end,

    on_detach = function(_, bufnr) states[bufnr] = nil end,
  })
end

local function ensure_state(bufnr, opts)
  local state = states[bufnr]
  if state ~= nil then return state end

  state = {
    bufnr = bufnr,
    opts = opts,
    max_words = opts.max_words,
    max_scan_lines = opts.max_scan_lines,
    ready = false,
    parsing = false,
    attached = false,
    count = 0,
    seen = {},
    items = {},
    lowers = {},
    dirty_ranges = {},
    tick = -1,
  }
  states[bufnr] = state

  attach(state)
  full_parse(state)
  return state
end

--- 公开接口：给 blink 的 provider 封装调用

function M.new(opts, _)
  local self = setmetatable({}, { __index = M })
  self.opts = vim.tbl_deep_extend('keep', opts or {}, defaults)

  -- 打开大文件就先在后台把索引砌好，等真开始敲字时已经是热的
  local group = api.nvim_create_augroup('BlinkBufWordsWarm', { clear = true })
  api.nvim_create_autocmd({ 'BufReadPost', 'BufWinEnter' }, {
    group = group,
    callback = function(args)
      local bufnr = args.buf
      if not api.nvim_buf_is_valid(bufnr) then return end
      if buf_bytes(bufnr) < self.opts.min_bytes then return end
      if states[bufnr] ~= nil then return end

      -- 延后一点，避开打开文件/进入窗口的那一瞬间
      vim.defer_fn(function()
        if not api.nvim_buf_is_valid(bufnr) then return end
        ensure_state(bufnr, self.opts)
      end, 300)
    end,
  })

  return self
end

function M:enabled()
  local bufnr = api.nvim_get_current_buf()
  if buf_bytes(bufnr) < self.opts.min_bytes then return false end
  -- 万一预热没赶上（比如刚从外部载入），这里补建
  if states[bufnr] == nil then ensure_state(bufnr, self.opts) end
  return true
end

function M:get_completions(context, callback)
  local bufnr = context.bufnr or api.nvim_get_current_buf()
  local state = states[bufnr]
  if state == nil then state = ensure_state(bufnr, self.opts) end

  if state.pending_drain then
    state.pending_drain = nil
    drain(state)
  end
  if state.ready then drain(state) end

  local items = state.items
  local bounds = context.bounds
  local keyword = ''
  if bounds ~= nil and (bounds.length or 0) > 0 then
    keyword = context.line:sub(bounds.start_col, bounds.start_col + bounds.length - 1)
  end

  -- 关键词为空时直接给空表：旧版 cmp-buffer 的 keyword_length 就是 3，
  -- 而且这里没必要为一次手动触发把五万词全抛给 blink
  if keyword == '' then
    callback({ items = {}, is_incomplete_forward = false, is_incomplete_backward = false })
    return
  end

  -- 自己先按前缀筛一遍，再把结果交给 blink。
  -- 这一步是整条链路的关键：词表有五万多个，全量喂给 blink 的模糊引擎
  -- 每次弹菜单要多花约 100 ms（实测 1.8 MB 笔记 230–310 ms → 做完这步 73–88 ms）。
  -- 前缀匹配也正是旧版 cmp-buffer 的语义（它只做前缀比对，不做模糊/纠错），
  -- 所以这里的取舍与旧版一致：宁可快，不做跨字符模糊。
  local prefix = keyword:lower()
  local plen = #prefix
  local lowers = state.lowers
  local out, count = {}, 0
  for i = 1, #items do
    local lower = lowers[i]
    -- 正在敲的那个词本身不该出现在候选里（旧版 cmp-buffer 也是这么做的）
    if lower ~= nil and #lower ~= plen and lower:sub(1, plen) == prefix then
      count = count + 1
      out[count] = items[i]
    end
  end
  items = out

  callback({
    items = items,
    is_incomplete_forward = false,
    is_incomplete_backward = false,
  })
end

-- 仅供排查/探针读取内部状态，不参与补全逻辑
M._states = states

return M
