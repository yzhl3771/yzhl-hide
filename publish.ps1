param(
    [string]$Version = ""
)
$ErrorActionPreference = 'Stop'


$scriptsDir = $PSScriptRoot
$root = Split-Path -Parent $scriptsDir
$src = Join-Path $scriptsDir 'main.sh'
$repo = Join-Path $root 'github\yzhl-hide'
$manifestPath = Join-Path $repo 'cloud\manifest.txt'

if (-not (Test-Path -LiteralPath $src)) { throw "找不到 $src" }
if (-not (Test-Path -LiteralPath $repo)) { throw "找不到仓库目录 $repo" }

if (-not $Version) {
    $Version = Get-Date -Format 'yyyyMMdd-HHmmss'
}
if ($Version -notmatch '^[A-Za-z0-9._-]+$') {
    throw "版本号只允许字母、数字、点、下划线和连字符：$Version"
}

$verDir = Join-Path $repo "cloud\$Version"
New-Item -ItemType Directory -Force -Path $verDir | Out-Null
$verScript = Join-Path $verDir 'main.sh'
Copy-Item -LiteralPath $src -Destination $verScript -Force

$sha = (Get-FileHash -Algorithm SHA256 -LiteralPath $verScript).Hash.ToLower()
$manifest = "version=$Version`nscript=cloud/$Version/main.sh`nsha256=$sha`n"
[System.IO.File]::WriteAllText($manifestPath, $manifest, [System.Text.UTF8Encoding]::new($false))

Get-ChildItem Env: | Where-Object { $_.Name -match '^GIT_CONFIG_(COUNT|KEY_|VALUE_)' } | ForEach-Object { Remove-Item "Env:$($_.Name)" }

Push-Location $repo
try {
    git add -A
    git commit -m "Cloud release $Version" | Out-Host
    $token = (gh auth token 2>$null)
    if (-not $token) { throw "未找到 gh 登录 token" }
    $b64 = [Convert]::ToBase64String([System.Text.Encoding]::ASCII.GetBytes("x-access-token:$token"))
    git -c "http.extraheader=AUTHORIZATION: basic $b64" push | Out-Host
} finally {
    Pop-Location
}

Write-Host "已发布版本 $Version"
Write-Host "  脚本：cloud/$Version/main.sh"
Write-Host "  SHA256：$sha"
