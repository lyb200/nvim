# 配置自检包装：按启动器设置 XDG 环境变量，headless 跑 config-check.lua。
# XDG 环境变量在 finally 里还原（未设置过的删掉），不污染调用本脚本的终端会话
#（2027-01-01 修复，作者：WorkBuddy）。
# 退出码透传：0=通过，1=有模块失败或 ERROR。
$ErrorActionPreference = "Stop"

$root = "D:\neovim"
$nvim = $env:NEOVIM_BIN
if (-not $nvim -or -not (Test-Path $nvim)) { $nvim = "$root\bin\nvim.exe" }
$lua  = "$root\scripts\config-check.lua"
$init = "$root\config\nvim\init.lua"

if (-not (Test-Path $nvim)) { Write-Error "找不到 nvim: $nvim"; exit 2 }

$xdgNames = "XDG_CONFIG_HOME","XDG_DATA_HOME","XDG_STATE_HOME","XDG_CACHE_HOME"
$oldXdg = @{}
foreach ($n in $xdgNames) { $oldXdg[$n] = [Environment]::GetEnvironmentVariable($n) }

$code = 1
try {
  $env:XDG_CONFIG_HOME = "$root\config"
  $env:XDG_DATA_HOME   = "$root\data"
  $env:XDG_STATE_HOME  = "$root\state"
  $env:XDG_CACHE_HOME  = "$root\cache"
  & $nvim --headless -u $init -c "luafile $lua"
  $code = $LASTEXITCODE
} finally {
  foreach ($n in $xdgNames) {
    if ($null -eq $oldXdg[$n]) { Remove-Item -ErrorAction SilentlyContinue ("Env:" + $n) }
    else { Set-Item -Force ("Env:" + $n) $oldXdg[$n] }
  }
}
exit $code
