# 升级后一键核验包装：按启动器设置 XDG 环境变量，headless 跑 upgrade-check.lua。
# 与 config-check.ps1 的区别：
#   - 侧重"升级后是否可收"（锁一致性 / 固定版本 / 二进制哈希 / 解析器 / 后端切换）；
#   - XDG_STATE 指向临时目录（state\tmp-upgrade-check），结束后删除，不碰会话 last.vim。
# XDG 环境变量只在 try 块内设置，finally 里还原（未设置过的删掉），不污染调用本脚本的
# 终端会话 —— 否则跑完后 XDG_STATE_HOME 指向已删除的临时目录，同一窗口再起 nvim
# 会话/shada 会落到别处（2027-01-01 修复，作者：WorkBuddy）。
# 退出码透传：0=通过；1=存在 FAIL；2=找不到 nvim。
$ErrorActionPreference = "Stop"

$root = "D:\neovim"
$tmpState = Join-Path $root "state\tmp-upgrade-check"
$nvim = $env:NEOVIM_BIN
if (-not $nvim -or -not (Test-Path $nvim)) { $nvim = "$root\bin\nvim.exe" }
$lua  = "$root\scripts\upgrade-check.lua"
$init = "$root\config\nvim\init.lua"

if (-not (Test-Path $nvim)) { Write-Error "找不到 nvim: $nvim"; exit 2 }

if (Test-Path $tmpState) { Remove-Item -Recurse -Force $tmpState }
New-Item -ItemType Directory -Path $tmpState | Out-Null

# 记录旧值；finally 还原
$xdgNames = "XDG_CONFIG_HOME","XDG_DATA_HOME","XDG_STATE_HOME","XDG_CACHE_HOME"
$oldXdg = @{}
foreach ($n in $xdgNames) { $oldXdg[$n] = [Environment]::GetEnvironmentVariable($n) }

$code = 1
try {
  $env:XDG_CONFIG_HOME = "$root\config"
  $env:XDG_DATA_HOME   = "$root\data"
  $env:XDG_STATE_HOME  = $tmpState
  $env:XDG_CACHE_HOME  = "$root\cache"

  # 在 init.lua 之前装上弃用提示钩子（--cmd 先于 init.lua 执行）
  $hook = 'lua local o=vim.deprecate; _G.__UC_DEPR={}; vim.deprecate=function(m,...) local a={...}; table.insert(_G.__UC_DEPR,{msg=m,alt=a[1],since=a[2],plugin=a[3],trace=debug.traceback([=[t]=],2)}); return o(m,...) end'
  & $nvim --headless --cmd $hook -u $init -c "luafile $lua"
  $code = $LASTEXITCODE
} finally {
  if (Test-Path $tmpState) { Remove-Item -Recurse -Force $tmpState -ErrorAction SilentlyContinue }
  foreach ($n in $xdgNames) {
    if ($null -eq $oldXdg[$n]) { Remove-Item -ErrorAction SilentlyContinue ("Env:" + $n) }
    else { Set-Item -Force ("Env:" + $n) $oldXdg[$n] }
  }
}
exit $code
