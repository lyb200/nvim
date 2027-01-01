-- GitHub 访问镜像适配层（接口与实现分离）
-- 主配置里需要 clone GitHub 的插件（当前为 vim-fugitive、harpoon）只调用
-- M.url("owner/repo") 生成地址，不直接写死镜像域名；换镜像或改直连时只动这里。
--
-- 默认走 gh-proxy.com（本机直连 GitHub 常超时）。临时覆盖（不改文件）：
--   $env:NVIM_GH_MIRROR = "direct"              -- 直连 GitHub（"off"/"none" 同义）
--   $env:NVIM_GH_MIRROR = "https://ghfast.top/" -- 换镜像前缀（末尾缺 / 会自动补）
-- 说明：
--   - 镜像值是前缀，直接拼在 https://github.com/... 前面；
--   - 只影响之后的新 clone / fetch 地址来源，已装插件的 origin 不会自动改写
--     （切镜像后要迁移已有插件，可手动 git remote set-url 或删目录重装）；
--   - config/lazy.lua 里 lazy.nvim 自身的首次引导克隆保持直连，不走本模块。
local M = {}

local DEFAULT_MIRROR = "https://gh-proxy.com/"

local function normalize(base)
  if base == nil then
    return DEFAULT_MIRROR
  end
  if base == "" or base == "direct" or base == "off" or base == "none" then
    return nil
  end
  if not base:match("/$") then
    base = base .. "/"
  end
  return base
end

--- 当前生效的镜像前缀；直连模式返回 nil
function M.prefix()
  return normalize(vim.env.NVIM_GH_MIRROR)
end

--- 生成插件地址：repo 可为 "owner/repo" 或完整 https URL；opts.no_git=true 不自动补 .git
function M.url(repo, opts)
  opts = opts or {}
  local full
  if repo:match("^https?://") then
    full = repo
  else
    full = "https://github.com/" .. repo:gsub("^/+", "")
    if not opts.no_git and not full:match("%.git$") then
      full = full .. ".git"
    end
  end
  local prefix = M.prefix()
  if not prefix then
    return full
  end
  return prefix .. full
end

return M
