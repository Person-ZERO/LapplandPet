# 卸载拉普兰德桌宠 DSH 插件（dsh-lappland-pet，兼容旧的 dsh-lappland-bridge）
$ErrorActionPreference = 'Stop'

$dshHome = if ($env:DSH_HOME) { $env:DSH_HOME } else { Join-Path $env:USERPROFILE '.dsh' }
$profileDir = Join-Path $dshHome 'profiles\desktop'
$pkgPath = Join-Path $profileDir 'package.json'
$modules = Join-Path $profileDir 'node_modules'
$names = @('dsh-lappland-pet', 'dsh-lappland-bridge')
$noBom = New-Object System.Text.UTF8Encoding($false)

if (Test-Path $pkgPath) {
    Copy-Item $pkgPath "$pkgPath.bak-uninstall" -Force
    $json = Get-Content $pkgPath -Raw -Encoding UTF8 | ConvertFrom-Json
    foreach ($name in $names) {
        if ($json.dependencies -and $json.dependencies.PSObject.Properties[$name]) {
            $json.dependencies.PSObject.Properties.Remove($name)
        }
        $link = Join-Path $modules $name
        if (Test-Path $link) { Remove-Item $link -Force -Recurse; Write-Host "已移除 junction $name" }
    }
    if ($json.dsh -and $json.dsh.profile) {
        $json.dsh.profile.bundles = @(@($json.dsh.profile.bundles) | Where-Object { $names -notcontains $_ })
    }
    [System.IO.File]::WriteAllText($pkgPath, ($json | ConvertTo-Json -Depth 12), $noBom)
    Write-Host 'profile package.json 已移除插件条目'
}

Get-Process LapplandPet -ErrorAction SilentlyContinue | Stop-Process -Force
$stateFile = Join-Path $dshHome 'lappland-pet\state.json'
if (Test-Path $stateFile) { Remove-Item $stateFile -Force }
Write-Host "插件目录保留在 $(Join-Path $dshHome 'plugins')（如需彻底删除请手动移除）"

Write-Host '完成。请重启 DSH。'
