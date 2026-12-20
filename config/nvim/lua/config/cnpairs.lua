-- 中文标点自动配对：输入左半个，自动补右半个；光标后紧跟正文时只放左半边。
--
-- 独立成模块的原因：这套逻辑原先写在 nvim-autopairs 的 config 里，而那个插件
-- 是 InsertEnter 懒加载的——插件没加载成功，中文配对就静默失效；可它跟英文
-- 括号配对其实没有依赖关系（只在 <BS> 里顺手把其他情况转交给它）。
-- 现在由 init.lua 直接 require，启动即注册，插件在不在都照常工作。
--
-- 两条弯路都试过并放弃了：
-- 1) nvim-autopairs 的 Rule：它给每个全角符号注册一条插入模式映射，
--    中文输入法逐字节提交时会卡在“映射未匹配完”，把后续按键（比如
--    Ctrl+hjkl）一起吞掉；
-- 2) 替换 v:char 再补一个 <Left>：光标位置依赖按键队列的时序，实测不稳。
--
-- 现在只挂 InsertCharPre 记录“刚才输入了一个开符号”，真正的补右符号
-- 放到 TextChangedI 里做。原因：
--   以前用 vim.schedule，回调可能在字符还没落进 buffer 时就跑了，
--   于是右半个被插到左半个前面，出现 ）（ 这种顺序颠倒。
--   TextChangedI 只在文本真的变了之后触发，位置一定是准的。
-- 回调里再核对一次“光标前确实是这个开符号、光标后还没有右半个”，
-- 任何一项不满足就放弃这次配对——宁可少补一个，也不补错位置。

local closer = {
  ["“"] = "”",
  ["‘"] = "’",
  ["《"] = "》",
  ["「"] = "」",
  ["『"] = "』",
  ["【"] = "】",
  ["〔"] = "〕",
  ["（"] = "）",
  ["｛"] = "｝",
  ["｢"] = "｣",
}

-- 右符号反查表，用于“输入右符号时越过已存在的右符号”
local closer_set = {}
for _, c in pairs(closer) do
  closer_set[c] = true
end

-- 中文引号：输入法会自己"智能配对"，同一个键第一次给 “、第二次给 ”，
-- 于是第二对的方向就翻了。
-- 早期只在 InsertCharPre 里改写 v:char 去强制方向，实测第二次敲出来的
-- 还是 ”——Windows IME 的文本提交在前端实现里不一定尊重 v:char。
-- 现在改成"落盘之后再纠正"：InsertCharPre 只记下这次敲的是引号，
-- TextChangedI 时按"这一行光标前还有没有未闭合的开引号"决定它本该是
-- 开还是闭，直接改 buffer。与前端是否吃 v:char 无关，天然幂等。
local cn_quote = {
  ["“"] = { open = "“", close = "”" },
  ["”"] = { open = "“", close = "”" },
  ["‘"] = { open = "‘", close = "’" },
  ["’"] = { open = "‘", close = "’" },
}

-- 只读光标前后各几个字节，不读整行：长行、长文档里这一步的开销可以忽略
local function slice(row, col_start, col_end)
  if col_end <= col_start then
    return ""
  end
  local ok, res = pcall(vim.api.nvim_buf_get_text, 0, row - 1, col_start, row - 1, col_end, {})
  if not ok or not res or not res[1] then
    return ""
  end
  return res[1]
end

-- 数某个多字节字符出现几次。用 plain find，避免 “ 之类被当成 pattern 元字符
local function count_char(s, ch)
  local n, i = 0, 1
  while true do
    local a = s:find(ch, i, true)
    if not a then
      return n
    end
    n = n + 1
    i = a + #ch
  end
end

-- 光标后紧邻的那一个字符是不是"正文"（汉字、字母、数字）。
-- 空白、行尾、标点符号都算"断点"：这里成对插入括号/引号是合理的，
-- 因为括号不会把标点包进去。只有后面直接贴着正文时，才只放左半边，
-- 让用户自己决定右半边收在哪里（中文没有单词边界，ys 那套在中文里没法用）。
local function is_word_char(ch)
  if ch == "" or ch == " " or ch == "\t" or ch == "　" then
    return false
  end
  local cp = vim.fn.str2list(ch)[1] or 0
  -- 全角数字/字母（Ａ１ 这种）也算正文
  if
    (cp >= 0xFF10 and cp <= 0xFF19)
    or (cp >= 0xFF21 and cp <= 0xFF3A)
    or (cp >= 0xFF41 and cp <= 0xFF5A)
  then
    return true
  end
  if cp < 0x80 then
    -- 半角：字母数字算正文，其余（,.;:!?()[]{}-+*/…）都算符号
    return ch:match("%w") ~= nil
  end
  -- 少数落在下面三大区间之外的标点，单独列出来：间隔号 ·、全角 ￥、波浪线 ﹏、
  -- 西文书名号 « »。不列的话它们会被当成正文，导致 （ 后面紧跟它们时不补右半边
  if cp == 0x00B7 or cp == 0xFFE5 or cp == 0xFE4F or cp == 0x00AB or cp == 0x00BB then
    return false
  end
  -- CJK 标点 U+3000-303F、全角符号 U+FF01-FF65、通用标点 U+2010-206F
  if
    (cp >= 0x3000 and cp <= 0x303F)
    or (cp >= 0xFF01 and cp <= 0xFF65)
    or (cp >= 0x2010 and cp <= 0x206F)
  then
    return false
  end
  return true
end

local function has_text_after(row, col)
  local line = vim.api.nvim_buf_get_lines(0, row - 1, row, false)[1]
  if not line or col >= #line then
    return false
  end
  return is_word_char(vim.fn.strcharpart(line:sub(col + 1), 0, 1))
end

-- 光标前那个引号该是开还是闭：看它前面还有没有未闭合的开引号。
-- 直接改 buffer，所以前端给 “ 还是 ” 都不影响结果。
local function fix_cn_quote(qch)
  local q = cn_quote[qch]
  if not q then
    return
  end
  local row, col = unpack(vim.api.nvim_win_get_cursor(0))
  local inserted = slice(row, col - math.max(#q.open, #q.close), col)
  -- 只处理"光标前正好是引号"的情况；被其他输入打断就不管
  if inserted ~= q.open and inserted ~= q.close then
    return
  end

  local prefix = slice(row, 0, col - #inserted)
  local opens = count_char(prefix, q.open)
  local closes = count_char(prefix, q.close)

  if opens > closes then
    -- 前面还有未闭合的开引号 → 本次是闭引号
    if inserted ~= q.close then
      vim.api.nvim_buf_set_text(0, row - 1, col - #inserted, row - 1, col, { q.close })
    end
    -- 右边已经是闭引号 → 删掉刚插入的这一个，光标越过它
    if slice(row, col, col + #q.close) == q.close then
      vim.api.nvim_buf_set_text(0, row - 1, col - #inserted, row - 1, col, {})
      pcall(vim.api.nvim_win_set_cursor, 0, { row, col })
    end
    return
  end

  -- 前面没有未闭合的 → 本次是开引号，方向摆正
  if inserted ~= q.open then
    vim.api.nvim_buf_set_text(0, row - 1, col - #inserted, row - 1, col, { q.open })
  end
  -- 后面还有正文：只放左引号，右引号留给用户自己收尾
  if has_text_after(row, col) then
    return
  end
  if slice(row, col, col + #q.close) ~= q.close then
    vim.api.nvim_buf_set_text(0, row - 1, col, row - 1, col, { q.close })
    -- buf_set_text 会把同位置的光标一起推后，拉回两符号之间
    pcall(vim.api.nvim_win_set_cursor, 0, { row, col })
  end
end

-- 补右半边（括号、书名号等）。后面还有正文时不补，只留左半边。
local function complete_cn_pair(open)
  if not open then
    return
  end
  local close = closer[open]
  if not close then
    return
  end
  local row, col = unpack(vim.api.nvim_win_get_cursor(0))
  -- 光标前必须正好是这个开符号
  if slice(row, col - #open, col) ~= open then
    return
  end
  -- 后面还有正文：只放左半边，右半边留给用户自己收尾
  if has_text_after(row, col) then
    return
  end
  -- 光标后已经有右半个就不再补
  if slice(row, col, col + #close) == close then
    return
  end
  pcall(vim.api.nvim_buf_set_text, 0, row - 1, col, row - 1, col, { close })
  -- buf_set_text 会把同位置的光标一起推后，拉回两符号之间
  pcall(vim.api.nvim_win_set_cursor, 0, { row, col })
end

-- 调试用：vim.g.cn_pair_debug = 1 时把函数暴露出来，方便 headless 单测
if vim.g.cn_pair_debug then
  _G.__cn_fix_quote = fix_cn_quote
  _G.__cn_complete_pair = complete_cn_pair
  _G.__cn_is_word_char = is_word_char
end

-- 刚敲下的开符号 / 引号，等 TextChangedI 来处理
local pending_open = nil
local pending_quote = nil

vim.api.nvim_create_autocmd("InsertCharPre", {
  group = vim.api.nvim_create_augroup("CnPairInsert", { clear = true }),
  callback = function()
    local ch = vim.v.char

    -- 中文引号：先记下来，真正的纠正交给 TextChangedI 改 buffer。
    -- 这里顺手改一次 v:char 只是为了少一次回改；前端不认也没关系。
    local q = cn_quote[ch]
    if q then
      pending_quote = ch
      local row, col = unpack(vim.api.nvim_win_get_cursor(0))
      local before = vim.api.nvim_get_current_line():sub(1, col)
      local want
      if count_char(before, q.open) > count_char(before, q.close) then
        want = q.close
      else
        want = q.open
      end
      if ch ~= want then
        vim.v.char = want
      end
      return
    end

    if closer_set[ch] then
      -- 输入右半个而右侧已经是同一个右半个：不插入，光标右移越过它
      pending_open = nil
      pending_quote = nil
      local row, col = unpack(vim.api.nvim_win_get_cursor(0))
      if slice(row, col, col + #ch) == ch then
        vim.v.char = ""
        -- "n" 不重映射；排在当前按键后面执行，位置不会跑
        vim.api.nvim_feedkeys(
          vim.api.nvim_replace_termcodes("<Right>", true, false, true),
          "n",
          false
        )
      end
      return
    end

    if closer[ch] then
      pending_open = ch
    end
  end,
})

vim.api.nvim_create_autocmd("TextChangedI", {
  group = vim.api.nvim_create_augroup("CnPairComplete", { clear = true }),
  callback = function()
    if vim.api.nvim_get_mode().mode:sub(1, 1) ~= "i" then
      pending_quote, pending_open = nil, nil
      return
    end

    -- ① 中文引号：落盘后按行内上下文纠正方向
    local qch = pending_quote
    pending_quote = nil
    if qch and cn_quote[qch] then
      fix_cn_quote(qch)
      return
    end

    -- ② 括号、书名号等常规配对：补右半个
    local open = pending_open
    pending_open = nil
    complete_cn_pair(open)
  end,
})

-- 退格：光标停在空的成对符号中间时一次删掉两个，与英文括号一致。
-- nvim-autopairs 只认它自己规则表里的括号，全角符号不在其中，所以中文这层
-- 自己判断；其余情况原样转交给 nvim-autopairs（英文配对删除、ts 条件等都还在它里面）。
-- nvim-autopairs 的 map_bs 已在 plugins/editor.lua 里关掉，不会覆盖这里的映射。
local function cn_pair_at_cursor()
  local line = vim.api.nvim_get_current_line()
  local col = vim.api.nvim_win_get_cursor(0)[2]
  for open, close in pairs(closer) do
    if
      col >= #open
      and line:sub(col - #open + 1, col) == open
      and line:sub(col + 1, col + #close) == close
    then
      return #open, #close
    end
  end
  return nil
end

vim.keymap.set("i", "<BS>", function()
  local open_len, close_len = cn_pair_at_cursor()
  if open_len then
    -- 先 <BS> 删掉光标前的开符号，此时光标落在闭符号上；
    -- 再 <Del> 删掉光标处这个闭符号（<BS> 删的是光标前，第二次用它
    -- 会误删开符号左边那个字符）。两步都走原生按键，光标位置由
    -- Neovim 自己维护，和删英文 () 的表现一致。
    vim.api.nvim_feedkeys(
      vim.api.nvim_replace_termcodes("<BS><Del>", true, false, true),
      "ni",
      false
    )
    return
  end
  -- "ni"：n = 不再走映射（否则会重新命中本映射造成死循环），i = 立刻插入按键流
  local npairs_mod = package.loaded["nvim-autopairs"]
  local keys
  if npairs_mod and npairs_mod.autopairs_bs then
    keys = npairs_mod.autopairs_bs(vim.api.nvim_get_current_buf())
  else
    keys = vim.api.nvim_replace_termcodes("<BS>", true, false, true)
  end
  vim.api.nvim_feedkeys(keys, "ni", false)
end, { noremap = true, silent = true })

return true