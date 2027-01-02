-- md-export.lua：nvim-md-preview 导出适配层（2027-01-02，作者：WorkBuddy）
-- 入口：<leader>me（whichkey_spec.lua）。与插件内部接口解耦，参照
-- config/picker.lua / config/gitlink.lua 的适配层惯例。
--
-- 图片路径处理（2027-01-02 增补）：插件 assets.rs 出于防目录穿越，拒绝一切
-- 含 "../" 的相对路径（symlink/junction 也会被 canonicalize 实路径检查拦截），
-- 文档引用目录外图片（如 ../../img/...）时导出必为破图。适配层在导出前自动
-- 生成预处理副本（staging）：把引用的本地图片复制到
-- stdpath('cache')/md-export/<时间戳>/ 下，并把含 "../" 的图片引用重写为
-- staging 内相对路径，对副本执行导出，成品仍输出到原文件目录。
-- 本机展开：D:/neovim/cache/nvim/md-export/<时间戳>/（stdpath('cache')
-- 自带 nvim 层，不是 D:/neovim/cache/md-export/）。
-- 无 "../" 图片引用时保持原文件直接导出，不产生 staging。
-- 可用 vim.g.md_export_output_dir 覆盖输出目录（测试/自定义用）。
--
-- 页眉页脚（2027-01-02 增补）：浏览器打印引擎不支持页眉/页脚，导出完成后
-- 异步调用 scripts/stamp_pdf.py（PyMuPDF，嵌入系统宋体）盖印页眉（文档标题，即去掉
-- 扩展名的文件名；过长按页宽截断）与页脚（第 X 页 / 共 N 页）；python/pymupdf
-- 不可用或失败时保留未盖章 PDF 并告警。
--
-- staging 流程时序（重要）：导出是异步的，且插件 BufEnter 会把当前 buffer
-- 内容推给预览服务器。因此必须等插件的 _on_export_done 回调（经包装捕获）
-- 之后再切回原 buffer，否则 BufEnter 抢先把原文档（图片破图）推给服务器，
-- 浏览器抓 /print 页时导出的就是原文档——此前"CSS 未生效/图片没渲染"的
-- 排查教训均源于同类时序问题。

local M = {}

M.formats = { "pdf", "slides" }

local uv = vim.uv or vim.loop
local IMG_EXT = {
  jpg = true, jpeg = true, png = true, gif = true, webp = true,
  svg = true, bmp = true, avif = true, ico = true,
}

-- staging 根目录（导出预处理副本树）。残留副本检测与图片复制共用
local function stage_root()
  return vim.fs.normalize(vim.fs.joinpath(vim.fn.stdpath("cache"), "md-export"))
end

-- 残留 staging 副本检测（2027-01-02 12:08 事故修复）：
-- 上一次导出若异常，staging 副本 buffer 可能残留为当前 buffer。此时导出会把副本
-- 当源文件——副本内图片引用已无 "../"，适配层判定无需 staging，输出目录=副本
-- 目录，成品 PDF 会被写进 cache 的 staging 树而非原文档目录。
-- 处置：自动切回同名原文档 buffer 后重新走导出；找不到同名原文档则中止并提示。
local function recover_from_stage()
  local cur = vim.fs.normalize(vim.api.nvim_buf_get_name(0))
  local root = stage_root()
  if cur:sub(1, #root) ~= root then return true end
  local name = vim.fn.fnamemodify(cur, ":t")
  for _, b in ipairs(vim.fn.getbufinfo({ bufloaded = 1 })) do
    local bname = b.name ~= "" and vim.fs.normalize(b.name) or ""
    if bname ~= "" and bname:sub(1, #root) ~= root
        and vim.fn.fnamemodify(bname, ":t") == name then
      vim.api.nvim_set_current_buf(b.bufnr)
      vim.notify("[md-export] 检测到上次导出残留的预处理副本，已切回原文档。", vim.log.levels.INFO)
      return true
    end
  end
  vim.notify("[md-export] 当前 buffer 是导出预处理副本（staging 残留），且未打开同名原文档。"
    .. "请先切回原文档（:b 文件名）再导出。", vim.log.levels.WARN)
  return false
end

local function is_local_image(p)
  local ext = p:lower():match("%.([%w]+)$")
  return ext ~= nil and IMG_EXT[ext] == true
end

-- 重写内容中含 "../" 的图片引用；返回重写后内容与 { abs, rel } 列表。
-- 支持 HTML <img src='...'> 与 Markdown ![alt](...)；仅处理本地图片扩展名，
-- http(s)/data: 链接与普通链接不动。
local function rewrite_refs(content, dir)
  local copies = {}
  local function map_path(path)
    local p = vim.trim(path)
    if p == "" or p:match("^https?://") or p:match("^data:") then return nil end
    if not p:find("../", 1, true) then return nil end
    if not is_local_image(p) then return nil end
    -- 去掉开头的 "../" 段，作为 staging 内相对路径
    local rel = p
    while rel:sub(1, 3) == "../" do rel = rel:sub(4) end
    if rel:find("../", 1, true) then return nil end -- 中段 "../" 不处理
    local abs = vim.fs.normalize(vim.fs.joinpath(dir, p))
    table.insert(copies, { abs = abs, rel = rel })
    return rel
  end

  content = content:gsub('(src%s*=%s*)(["\'])([^"\']*)%2', function(pre, q, path)
    local rel = map_path(path)
    if not rel then return nil end
    return pre .. q .. rel .. q
  end)
  content = content:gsub('%]%(([^)"]+)%)', function(path)
    local rel = map_path(path)
    if not rel then return nil end
    return "](" .. rel .. ")"
  end)
  return content, copies
end

-- 清理 24 小时前的 staging 目录
local function prune_stage_root()
  local root = vim.fs.joinpath(vim.fn.stdpath("cache"), "md-export")
  if not uv.fs_stat(root) then return end
  local now = os.time()
  for _, name in ipairs(vim.fn.readdir(root)) do
    local p = vim.fs.joinpath(root, name)
    local st = uv.fs_stat(p)
    if st and st.type == "directory" and now - st.mtime.sec > 86400 then
      vim.fn.delete(p, "rf")
    end
  end
end

-- 异步盖印页眉页脚（失败不影响已生成的 PDF）
-- 解释器探测（2027-01-02 12:08 事故修复）：Neovide 会话 PATH 里的 `python` 未必
-- 是装过 pymupdf 的解释器（验证环境与会话 PATH 不同导致 ModuleNotFoundError 被掩
-- 盖）。逐候选探测 `import fitz`，取首个通过者，每会话只探一次。
-- 候选列表在探测时构造（而非模块加载时），保证 vim.g.md_export_python 运行时
-- 设置也能生效。注意：不能用 "x and {x} or nil" 留 nil 洞——ipairs 遇首个 nil
-- 即终止，后面所有候选都会被跳过（2027-01-02 T2 回归测试抓出）。
-- 顺序：用户显式指定 → py 启动器 → python → 常见系统 Python 安装位置（动态发现）。
-- 不写死任何 agent 沙箱的内部版本化路径；系统 Python 需预装 pymupdf。
-- 不把 chocolatey 的 `C:\ProgramData\chocolatey\bin\python.exe` 当候选（2027-01-02 豆包
-- 实测）：本机那个是 MinGW 工具链的 shim，实际指向 libpython3.9.dll，连 pip 都没有，
-- 永远探不过，只会白跑一次子进程。本机可靠的是 `C:\Python3\python.exe`（`py -3` 也
-- 指向它，已装 pymupdf），由下面的 glob 自动覆盖。
local function py_candidates()
  local list = {}
  if vim.g.md_export_python then list[#list + 1] = { vim.g.md_export_python } end
  list[#list + 1] = { "py", "-3" }
  list[#list + 1] = { "python" }
  local roots = {
    vim.env.LOCALAPPDATA and vim.fs.normalize(vim.env.LOCALAPPDATA) .. "/Programs/Python" or "",
    "C:/Python",
    "C:/Program Files/Python",
  }
  local found = {}
  for _, root in ipairs(roots) do
    if root ~= "" then
      for _, p in ipairs(vim.fn.glob(root .. "*/python.exe", false, true)) do
        found[#found + 1] = { vim.fs.normalize(p) }
      end
    end
  end
  -- 倒序：同目录下优先较新版本的 Python
  for i = #found, 1, -1 do list[#list + 1] = found[i] end
  return list
end

local function resolve_python()
  if M._py_cmd then return M._py_cmd end
  for _, c in ipairs(py_candidates()) do
    if c[1] and vim.fn.executable(c[1]) == 1 then
      -- 过滤 WindowsApps 的应用商店假 python 存根：对它带参执行可能弹出商店窗口
      local exe = vim.fn.exepath(c[1])
      if exe ~= "" and not exe:lower():find("windowsapps", 1, true) then
        local probe = vim.list_extend(vim.list_slice(c, 1), { "-c", "import fitz" })
        vim.fn.system(probe)
        if vim.v.shell_error == 0 then
          M._py_cmd = c
          return c
        end
      end
    end
  end
  return nil
end

local function stamp_async(out, title)
  local script = vim.fs.joinpath(vim.fn.stdpath("config"), "scripts", "stamp_pdf.py")
  if not uv.fs_stat(script) then return end
  local py = resolve_python()
  if not py then
    vim.notify("[md-export] 未找到带 pymupdf 的 Python，跳过页眉页脚盖印"
      .. "（PDF 本体已正常生成）。可设 vim.g.md_export_python 指定解释器后重试。",
      vim.log.levels.WARN)
    return
  end
  local cmd = vim.list_extend(vim.list_slice(py, 1), { script, out, title })
  vim.notify("[md-export] 已在后台盖印页眉页脚，大文档约需数十秒；完成前阅读器可能先显示未盖章版本，随后自动刷新。",
    vim.log.levels.INFO)
  vim.system(cmd, { text = true }, function(r)
    vim.schedule(function()
      if r and r.code == 0 then
        vim.notify("[md-export] 已盖印页眉页脚：" .. out, vim.log.levels.INFO)
      else
        vim.notify("[md-export] 盖印失败，保留未盖章 PDF："
          .. tostring(r and r.stderr or ""), vim.log.levels.WARN)
      end
    end)
  end)
end

function M.export()
  if vim.bo.filetype ~= "markdown" then
    vim.notify("[md-export] 当前 buffer 不是 markdown", vim.log.levels.WARN)
    return
  end
  local src = vim.api.nvim_buf_get_name(0)
  if src == "" then
    vim.notify("[md-export] 当前 buffer 未保存到磁盘", vim.log.levels.WARN)
    return
  end
  -- 残留 staging 副本自动切回/中止（见函数注释）；切回后必须重取 src
  if not recover_from_stage() then return end
  src = vim.api.nvim_buf_get_name(0)
  local ok, m = pcall(require, "md_preview")
  if not ok then
    vim.notify("[md-export] md_preview 模块加载失败：" .. tostring(m), vim.log.levels.ERROR)
    return
  end
  -- 格式选择（2027-01-02 用户要求）：命令行输入、默认预填 1（pdf）。回车直接
  -- 导出 pdf；删除后输 2 = slides；ESC 或清空回车 = 取消。
  local function clear_prompt()
    pcall(function()
      vim.cmd("echo ''")
      vim.cmd("redraw")
    end)
  end
  vim.ui.input({
    prompt = "导出格式 [1=pdf / 2=slides]（回车=1）: ",
    default = "1",
  }, function(ans)
    -- 清除提示残留（2027-01-02 用户反馈，三轮定位最终修复）：vim.ui.input 由
    -- <leader>me 映射同步发起时，真实 Neovide（附着 UI、真实按键回车）中回调里
    -- 同步执行 echo ''+redraw 清不掉提示行（nvim 屏幕网格与截图均残留旧提示；
    -- redraw!/vim.schedule 同步清同样无效）。实测清除语句延后 ~100ms、在下一轮
    -- 事件循环执行即可彻底清空（probe9：+100ms 起行已空）。故先同步清一次，再
    -- 延时补一次；若届时用户已再次打开输入框（模式 c*）则跳过以免误清。
    clear_prompt()
    vim.defer_fn(function()
      if vim.fn.mode():sub(1, 1) ~= "c" then clear_prompt() end
    end, 100)
    ans = vim.trim(ans or "")
    if ans == "" then return end -- ESC / 清空回车 = 取消，静默退出
    local fmt = ({ ["1"] = "pdf", ["2"] = "slides" })[ans]
    if not fmt then
      vim.notify("[md-export] 无效选项：" .. ans .. "（仅支持 1=pdf / 2=slides）",
        vim.log.levels.WARN)
      return
    end
    M._do_export(m, vim.fs.normalize(src), fmt)
  end)
end

function M._do_export(m, src, fmt)
  -- 导出前同步预览服务配置（2027-01-02）：nvim-md-preview 只在服务启动 /
  -- BufEnter 切换 buffer 时读取 custom_css，运行中改了 md-preview.css 后
  -- 直接 <leader>me 1 导出仍会用旧样式。MdPreview 在服务已运行时 start_binary()
  -- 直接返回 true，随后 send_export_config() 会重读磁盘上的 custom_css 并推送
  -- 给服务；/print 页加载 /custom.css，故 PDF 与浏览器预览同步生效。
  -- 临时关掉 auto_open，避免重复打开浏览器标签。
  if m._is_running() then
    local orig_auto_open = m.config.auto_open
    m.config.auto_open = false
    pcall(vim.cmd, "MdPreview")
    m.config.auto_open = orig_auto_open
  else
    -- 用本插件原生命令 MdPreview：:MarkdownPreview 已路由回旧版
    -- sammaji/markdown-preview.nvim（命令冲突治理，见 markdown.lua）
    vim.cmd("MdPreview")
  end
  -- 等待服务就绪（2027-01-02 11:59 事故修复）：二进制 READY 后 actual_port 才有
  -- 值（_url() 才非 nil）。冷启动后立即导出，导出请求可能在服务初始化完成前到
  -- 达而被拒/丢弃。最多等 10s；已就绪时立即返回，正常路径无额外等待。
  if vim.wait(10000, function() return m._url() ~= nil end, 100) ~= true then
    vim.notify("[md-export] 预览服务 10 秒内未就绪，导出已取消（可重试）", vim.log.levels.ERROR)
    return
  end

  -- 输出路径：默认原文件目录；可用 vim.g.md_export_output_dir 覆盖
  local out_dir = vim.g.md_export_output_dir
  if not out_dir or out_dir == "" then
    out_dir = vim.fs.dirname(src)
  end
  vim.fn.mkdir(out_dir, "p")
  local out = vim.fs.normalize(vim.fs.joinpath(out_dir,
    vim.fn.fnamemodify(src, ":t:r") .. ".pdf"))

  -- 检测含 "../" 的图片引用，决定是否走 staging
  local content = table.concat(vim.fn.readfile(src), "\n")
  local rewritten, copies = rewrite_refs(content, vim.fs.dirname(src))
  local staged = nil

  if #copies > 0 then
    local stage_dir = vim.fs.joinpath(vim.fn.stdpath("cache"), "md-export",
      os.date("%Y%m%d-%H%M%S"))
    vim.fn.mkdir(stage_dir, "p")
    local missing = {}
    for _, c in ipairs(copies) do
      local dst = vim.fs.joinpath(stage_dir, c.rel)
      vim.fn.mkdir(vim.fs.dirname(dst), "p")
      if uv.fs_stat(c.abs) then
        uv.fs_copyfile(c.abs, dst)
      else
        table.insert(missing, c.abs)
      end
    end
    if #missing > 0 then
      vim.notify("[md-export] 以下图片源文件不存在，导出中将是破图：\n"
        .. table.concat(missing, "\n"), vim.log.levels.WARN)
    end
    staged = vim.fs.joinpath(stage_dir, vim.fn.fnamemodify(src, ":t"))
    vim.fn.writefile(vim.split(rewritten, "\n", { plain = true }), staged)
    prune_stage_root()
  end

  -- 包装导出完成回调（只包一次，多次导出复用）
  if not m._md_export_wrapped then
    local orig_done = m._on_export_done
    m._on_export_done = function(ok2, path, err)
      M._export_done = true
      if orig_done then pcall(orig_done, ok2, path, err) end
    end
    m._md_export_wrapped = true
  end
  M._export_done = false

  local orig_buf = vim.api.nvim_get_current_buf()
  local staged_buf = nil

  if staged then
    -- 切到 staging 副本再导出；完成回调后再切回（见文件头时序说明）
    staged_buf = vim.fn.bufadd(staged)
    vim.bo[staged_buf].filetype = "markdown" -- 提前设置，保证 BufEnter 时可预览
    vim.api.nvim_set_current_buf(staged_buf)
  end
  vim.cmd("MdPreviewExport " .. fmt .. " " .. vim.fn.fnameescape(out))

  -- 非阻塞轮询完成标志：完成后（如走 staging）切回原文档，并盖印页眉页脚
  local timer = uv.new_timer()
  local waited = 0
  timer:start(0, 500, function()
    waited = waited + 500
    if not M._export_done and waited < 150000 then return end
    timer:stop()
    vim.schedule(function()
      if staged_buf then
        if vim.api.nvim_buf_is_valid(orig_buf) then
          vim.api.nvim_set_current_buf(orig_buf)
        end
        if vim.api.nvim_buf_is_valid(staged_buf) then
          pcall(vim.cmd, "silent! bdelete! " .. staged_buf)
        end
      end
      if M._export_done then
        -- 页眉只印文档标题（去掉 .md 后缀，2027-01-02 豆包）：带扩展名的长文件名既不好看，
        -- 也更容易顶到页宽上限而被截断。
        stamp_async(out, vim.fn.fnamemodify(src, ":t:r"))
      else
        vim.notify("[md-export] 导出超时（150s）", vim.log.levels.WARN)
      end
    end)
  end)
end

return M
