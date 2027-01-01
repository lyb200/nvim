# install-plugins.ps1 —— 新机/装回兜底：并行克隆全部实装插件（镜像轮换）
# 2027-01-01 改造（作者：WorkBuddy）：
#   1) $lazy 修正为 data\nvim-data\lazy（旧值 data\nvim\lazy 不存在，会装错目录）
#   2) 插件名单不再硬编码（旧 73 项含 gitlinker/telescope-file-browser/telescope-project/
#      nvim-notify/lsp_signature/neogit/diffview/spectre 等 8 个已删插件，会把它们装回来），
#      改为两真源求交派生：
#        lazy-lock.json        = 实装插件全集（含依赖，随 :Lazy update 自动维护）
#        lua/plugins/*.lua 等  = owner/repo 声明（克隆地址来源）
#      锁里没有的不装（如 local/vim-deus 本地目录插件、未来删除的插件自动出局）；
#      lazy.nvim 也不在名单里——它由 config/lazy.lua 引导克隆自装，属设计。
#   3) 删除未被调用的串行 Clone-One 函数（死代码）；并行块加 PS 版本自适应
#      （ForEach-Object -Parallel 是 PS 7+ 特性，5.1 下会静默失败，改为串行回退）。
# 用法：直连 GitHub 失败时按镜像轮换并行克隆；克隆为 --depth 1 裸 HEAD，
#       装完须在 nvim 里 :Lazy restore 对齐 lazy-lock.json 的版本。

$ErrorActionPreference = "SilentlyContinue"
$root    = "D:\neovim"
$lazy    = Join-Path $root "data\nvim-data\lazy"
$lockPath = Join-Path $root "config\nvim\lazy-lock.json"

# ---- 派生插件名单：锁名集 ∩ spec 里的 owner/repo 声明 ----
$lock = Get-Content $lockPath -Raw -Encoding UTF8 | ConvertFrom-Json
$lockNames = @($lock.PSObject.Properties.Name)
if ($lockNames.Count -eq 0) { Write-Output "FAIL: lazy-lock.json 解析为空，中止"; exit 1 }

$specFiles = @(Get-ChildItem (Join-Path $root "config\nvim\lua\plugins") -Filter *.lua -ErrorAction SilentlyContinue)
$lazySpec = Join-Path $root "config\nvim\lua\config\lazy.lua"
if (Test-Path $lazySpec) { $specFiles += (Get-Item $lazySpec) }

$repos = @()
foreach ($f in $specFiles) {
    $lines = Get-Content $f.FullName -Encoding UTF8
    foreach ($line in $lines) {
        if ($line -match '^\s*--') { continue }   # 跳过注释行，防注释里的仓库地址混入
        foreach ($m in [regex]::Matches($line, "['`"]([A-Za-z0-9_.\-]+/[A-Za-z0-9_.\-]+)['`"]")) {
            $repo = $m.Groups[1].Value
            $name = ($repo -split "/")[1]
            if (($lockNames -contains $name) -and ($repos -notcontains $repo)) { $repos += $repo }
        }
    }
}
if ($repos.Count -eq 0) { Write-Output "FAIL: 从 spec 派生名单为空，中止"; exit 1 }
Write-Output ("名单派生: 锁 " + $lockNames.Count + " 项 -> 待检 " + $repos.Count + " 个仓库")

$mirrors = @(
  "https://ghfast.top/https://github.com/",
  "https://gh-proxy.com/https://github.com/",
  "https://github.com/"
)

function Clone-Repo([string]$r, [string]$lz, [string[]]$mir) {
    $name = ($r -split "/")[1]
    $dest = Join-Path $lz $name
    if (Test-Path (Join-Path $dest ".git")) { return "skip  $name" }
    $branchArg = @()
    if ($r -eq "nvim-treesitter/nvim-treesitter") { $branchArg = @("-b", "main") }
    for ($attempt = 0; $attempt -lt 3; $attempt++) {
        $m = $mir[$attempt % $mir.Count]
        Remove-Item $dest -Recurse -Force -ErrorAction SilentlyContinue
        & git clone --depth 1 --single-branch @branchArg ($m + $r + ".git") $dest 2>&1 | Out-Null
        if (Test-Path (Join-Path $dest ".git")) { return "ok    $name" }
    }
    return "FAIL  $name"
}

if ($PSVersionTable.PSVersion.Major -ge 7) {
    $results = $repos | ForEach-Object -ThrottleLimit 6 -Parallel {
        $r = $_
        $lz = $using:lazy
        $mir = $using:mirrors
        $name = ($r -split "/")[1]
        $dest = Join-Path $lz $name
        if (Test-Path (Join-Path $dest ".git")) { "skip  $name"; return }
        $branchArg = @()
        if ($r -eq "nvim-treesitter/nvim-treesitter") { $branchArg = @("-b", "main") }
        for ($attempt = 0; $attempt -lt 3; $attempt++) {
            $m = $mir[$attempt % $mir.Count]
            Remove-Item $dest -Recurse -Force -ErrorAction SilentlyContinue
            & git clone --depth 1 --single-branch @branchArg ($m + $r + ".git") $dest 2>&1 | Out-Null
            if (Test-Path (Join-Path $dest ".git")) { "ok    $name"; return }
        }
        "FAIL  $name"
    }
} else {
    # PS 5.1 无 ForEach-Object -Parallel，退化为串行（功能等价，只是慢）
    $results = foreach ($r in $repos) { Clone-Repo $r $lazy $mirrors }
}

$results | Sort-Object | ForEach-Object { $_ }
""
"成功: " + ($results | Where-Object { $_ -like "ok*" } | Measure-Object).Count
"跳过: " + ($results | Where-Object { $_ -like "skip*" } | Measure-Object).Count
"失败: " + ($results | Where-Object { $_ -like "FAIL*" } | Measure-Object).Count
$fails = $results | Where-Object { $_ -like "FAIL*" } | ForEach-Object { ($_ -split "\s+")[1] }
if ($fails) { "失败清单: " + ($fails -join ", ") }
