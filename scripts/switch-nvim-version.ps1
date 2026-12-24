# 切换活动 Neovim 内核版本。
# 用法: pwsh -File switch-nvim-version.ps1 <版本号>
#   例如: switch-nvim-version.ps1 0.13.0
# 前提: 先关闭所有 nvim-qt / Neovide / nvim 实例。
# 布局: 活动目录 bin/ share/ lib/; 版本归档在 dist\<版本>\{bin,share,lib}。

param(
    [Parameter(Mandatory = $true)]
    [string]$Version
)

$ErrorActionPreference = 'Stop'
$root = 'D:\neovim'
$dist = Join-Path $root "dist\$Version"

if (-not (Test-Path (Join-Path $dist 'bin\nvim.exe'))) {
    Write-Error "dist 下找不到版本 $Version 的内核（缺 $dist\bin\nvim.exe）。可用版本: $(Get-ChildItem (Join-Path $root 'dist') -Directory | Select-Object -ExpandProperty Name -join ', ')"
    exit 2
}

# 1. 先把当前活动版本归档（若该版本目录尚缺），避免切走后无法回退。
$curExe = Join-Path $root 'bin\nvim.exe'
$curRaw = (& $curExe --version | Select-Object -First 1)
$curVer = if ($curRaw -match 'NVIM v?([0-9]+\.[0-9]+\.[0-9]+)') { $matches[1] } else { 'unknown' }
$curDir = Join-Path $root "dist\$curVer"

if (-not (Test-Path (Join-Path $curDir 'bin\nvim.exe'))) {
    New-Item -ItemType Directory -Force $curDir | Out-Null
    foreach ($c in @('bin', 'share', 'lib')) {
        if (Test-Path (Join-Path $root $c)) {
            robocopy (Join-Path $root $c) (Join-Path $curDir $c) /E /NFL /NDL /NJH /NJS | Out-Null
        }
    }
    "已归档当前 $curVer 到 $curDir"
} else {
    "当前 $curVer 已有归档，跳过"
}

# 2. 镜像目标版本到活动目录。
#    bin / share 直接镜像；lib 仅在目标版本带 lib 时镜像（parser dll 随 ABI 编译，
#    目标缺 lib 时保留活动 lib 并告警，切换后需按该版本重编译解析器）。
foreach ($c in @('bin', 'share')) {
    robocopy (Join-Path $dist $c) (Join-Path $root $c) /MIR /NFL /NDL /NJH /NJS | Out-Null
}
if (Test-Path (Join-Path $dist 'lib')) {
    robocopy (Join-Path $dist 'lib') (Join-Path $root 'lib') /MIR /NFL /NDL /NJH /NJS | Out-Null
} else {
    Write-Warning "目标 $Version 无 lib 目录：活动 lib 未镜像。parser 解析器可能 ABI 不兼容，切换后需按该版本重编译/重装解析器。"
}

# 3. 校验版本。
$newRaw = (& (Join-Path $root 'bin\nvim.exe') --version | Select-Object -First 1)
"切换后: $newRaw"
if ($newRaw -notmatch [regex]::Escape($Version)) {
    Write-Warning "版本号与请求 $Version 不完全一致，请核对。"
}
