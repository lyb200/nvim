# 完整健康检查包装：按启动器设置 XDG 环境变量，headless 跑 health-check.lua。
# 背景：默认 :checkhealth 只跑已挂载模块（内核 5 段），懒加载插件的 health
# 模块不会被覆盖；本脚本先 :Lazy! load all 再点名跑「内核 + 全部插件」段。
# XDG 环境变量在 finally 里还原（未设置过的删掉），不污染调用方终端；
# XDG_STATE 指向固定临时目录（state\tmp-health-check）——防 last.vim 覆盖；
# 每次运行前后仅清空该目录中的文件，保留空目录骨架（沙箱安全删除钩子拒绝
# 删除目录，故不做 Remove-Item -Recurse 整目录清理；git 忽略、无额外残留）。
# 完整报告落盘 state\health\last-report.txt（git 忽略，留本机对比），另存时间戳
# 副本到 state\health\history\ 供多次运行对比（只留最近 20 份）；nvim 的 stderr 落盘
# state\health\last-stderr.log（诊断用，每次运行覆盖）。
# 退出码：0=模块齐全且渲染完成；1=模块缺失或渲染超时；2=环境错误。
# （作者：WorkBuddy，2027-01-01；history 20 份上限：豆包补；沙箱删除兼容与
#  LiteralPath 适配：WorkBuddy 2027-01-01 实测修正）
$ErrorActionPreference = "Stop"

$root = "D:\neovim"
$tmpState = Join-Path $root "state\tmp-health-check"
$nvim = $env:NEOVIM_BIN
if (-not $nvim -or -not (Test-Path $nvim)) { $nvim = "$root\bin\nvim.exe" }
$lua  = "$root\scripts\health-check.lua"
$init = "$root\config\nvim\init.lua"

if (-not (Test-Path $nvim)) { Write-Error "找不到 nvim: $nvim"; exit 2 }

$xdgNames = "XDG_CONFIG_HOME","XDG_DATA_HOME","XDG_STATE_HOME","XDG_CACHE_HOME"
$oldXdg = @{}
foreach ($n in $xdgNames) { $oldXdg[$n] = [Environment]::GetEnvironmentVariable($n) }

# 清空临时 state 目录里的文件（逐文件 -LiteralPath：沙箱钩子不支持管道输入、
# 也不允许删目录；保留空目录骨架，避免 last.vim / 旧日志残留）
function Clear-HealthTmpState([string]$dir) {
  if (-not (Test-Path -LiteralPath $dir)) { return }
  Get-ChildItem -LiteralPath $dir -Recurse -File -ErrorAction SilentlyContinue |
    ForEach-Object { Remove-Item -LiteralPath $_.FullName -Force -ErrorAction SilentlyContinue }
}

$code = 1
try {
  Clear-HealthTmpState $tmpState
  New-Item -ItemType Directory -Force -Path $tmpState | Out-Null
  $env:XDG_CONFIG_HOME = "$root\config"
  $env:XDG_DATA_HOME   = "$root\data"
  $env:XDG_STATE_HOME  = $tmpState
  $env:XDG_CACHE_HOME  = "$root\cache"
  # stderr 是 checkhealth 的 x% 进度行（health.lua 经 nvim_echo 输出）。不能直接
  # 2>$null：PS 5.1 会把 native stderr 包装成 NativeCommandError，在 EAP=Stop 下
  # 中断 try 块、丢掉 stdout；交给 cmd 层面重定向绕开。stderr 落盘 last-stderr.log
  # 留诊断（模块报错原因、进度轨迹；完成判定不依赖它，lua 侧钩子捕获 checks
  # done——2027-01-01 修订，作者：WorkBuddy）。log 路径不加引号（无空格），
  # 保持与原版相同的引号结构，规避 cmd /c 引号剥离规则。
  $ProgressPreference = "SilentlyContinue"
  New-Item -ItemType Directory -Force -Path "$root\state\health" | Out-Null
  $cmdline = '"{0}" --headless -u "{1}" -c "luafile {2}" 2>{3}' -f `
    $nvim, $init, $lua, "$root\state\health\last-stderr.log"
  $out = & cmd.exe /c $cmdline
  $code = $LASTEXITCODE
  # 报告加时间戳副本，多次运行可对比（累积于 history\，git 忽略；只留最近 20 份，
  # 单份约 153 KB，不设上限会无限累积——2027-01-01 豆包补）
  $report = "$root\state\health\last-report.txt"
  if (Test-Path $report) {
    $histDir = "$root\state\health\history"
    New-Item -ItemType Directory -Force -Path $histDir | Out-Null
    Copy-Item $report (Join-Path $histDir ("report-{0:yyyyMMdd-HHmmss}.txt" -f (Get-Date))) -Force
    Get-ChildItem -LiteralPath $histDir -File -Filter "report-*.txt" |
      Sort-Object LastWriteTime -Descending |
      Select-Object -Skip 20 |
      ForEach-Object { Remove-Item -LiteralPath $_.FullName -Force -ErrorAction SilentlyContinue }
  }
} finally {
  Clear-HealthTmpState $tmpState
  foreach ($n in $xdgNames) {
    if ($null -eq $oldXdg[$n]) { Remove-Item -LiteralPath ("Env:" + $n) -ErrorAction SilentlyContinue }
    else { Set-Item -Force ("Env:" + $n) $oldXdg[$n] }
  }
}
if ($out) { $out | Write-Output }
exit $code
