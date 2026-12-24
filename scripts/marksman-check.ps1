# marksman + Markdown 折叠自检包装：按启动器设置 XDG 环境变量，headless 跑 marksman-check.lua。
# 退出码透传：0=通过，1=不满足或 ERROR。
$ErrorActionPreference = "Stop"

$root = "D:\neovim"
$env:XDG_CONFIG_HOME = "$root\config"
$env:XDG_DATA_HOME   = "$root\data"
$env:XDG_STATE_HOME  = "$root\state"
$env:XDG_CACHE_HOME  = "$root\cache"

$nvim = $env:NEOVIM_BIN
if (-not $nvim -or -not (Test-Path $nvim)) { $nvim = "$root\bin\nvim.exe" }
$lua  = "$root\scripts\marksman-check.lua"
$init = "$root\config\nvim\init.lua"

if (-not (Test-Path $nvim)) { Write-Error "找不到 nvim: $nvim"; exit 2 }

& $nvim --headless -u $init -c "luafile $lua"
exit $LASTEXITCODE
