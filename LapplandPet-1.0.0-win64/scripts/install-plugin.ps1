# 安装拉普兰德桌宠（DSH 插件：状态桥 + 自动拉起桌宠 + 语音队列）
# 用法：powershell -ExecutionPolicy Bypass -File scripts\install-plugin.ps1
#      一般不用直接跑，双击 安装到DSH.cmd 会先收集三项 AI 配置再调这里。
$ErrorActionPreference = 'Stop'

$project = Split-Path -Parent $PSScriptRoot
$pluginSrc = Join-Path $project 'bridge'
$petDist = Join-Path $project 'dist'
$dshHome = if ($env:DSH_HOME) { $env:DSH_HOME } else { Join-Path $env:USERPROFILE '.dsh' }
$profileDir = Join-Path $dshHome 'profiles\desktop'
$pluginsDir = Join-Path $dshHome 'plugins'
$name = 'dsh-lappland-pet'
$legacy = 'dsh-lappland-bridge'
$target = Join-Path $pluginsDir $name
$pkgPath = Join-Path $profileDir 'package.json'
$noBom = New-Object System.Text.UTF8Encoding($false)

if (-not (Test-Path (Join-Path $petDist 'LapplandPet.exe'))) {
    throw "找不到 dist\LapplandPet.exe，请先运行 powershell -ExecutionPolicy Bypass -File scripts\build.ps1"
}
if (-not (Test-Path $pkgPath)) { throw "找不到 profile：$pkgPath（请先确认 DSH 桌面版已初始化）" }

Write-Host '== 1/5 停掉正在运行的旧桌宠 =='
# 必须先停：运行中的 exe 会锁住插件目录，导致下一步挪不动旧目录
$running = @(Get-Process LapplandPet -ErrorAction SilentlyContinue)
if ($running.Count -gt 0) {
    $running | Stop-Process -Force -ErrorAction SilentlyContinue
    for ($i = 0; $i -lt 20; $i++) {
        Start-Sleep -Milliseconds 250
        if (-not (Get-Process LapplandPet -ErrorAction SilentlyContinue)) { break }
    }
    Write-Host ("  → 已停止 {0} 个桌宠进程" -f $running.Count)
}
else {
    Write-Host '  → 没有正在运行的桌宠'
}

Write-Host '== 2/5 复制插件（含桌宠本体） =='
New-Item -ItemType Directory -Force $pluginsDir | Out-Null
if (Test-Path $target) {
    $backup = "$target.bak-" + (Get-Date -Format 'yyyyMMdd-HHmmss')
    for ($i = 0; $i -lt 10; $i++) {
        try { Move-Item $target $backup; break }
        catch { Start-Sleep -Milliseconds 400 }
    }
    if (Test-Path $target) { throw "旧插件目录仍被占用，先完全退出 DSH 再重试：$target" }
    Write-Host "  旧版本已备份到 $backup"
}
New-Item -ItemType Directory -Force $target | Out-Null
Copy-Item (Join-Path $pluginSrc '*') $target -Recurse -Force
New-Item -ItemType Directory -Force (Join-Path $target 'pet') | Out-Null
Copy-Item (Join-Path $petDist '*') (Join-Path $target 'pet') -Recurse -Force
Write-Host "  → $target"

Write-Host '== 3/5 建立 node_modules junction =='
$modules = Join-Path $profileDir 'node_modules'
New-Item -ItemType Directory -Force $modules | Out-Null
$link = Join-Path $modules $name
if (Test-Path $link) { Remove-Item $link -Force -Recurse }
New-Item -ItemType Junction -Path $link -Target $target | Out-Null
Write-Host "  → $link"

Write-Host '== 4/5 写入 profile package.json =='
Copy-Item $pkgPath "$pkgPath.bak-lappland" -Force
$json = Get-Content $pkgPath -Raw -Encoding UTF8 | ConvertFrom-Json
if (-not $json.dependencies) { $json | Add-Member -NotePropertyName dependencies -NotePropertyValue ([pscustomobject]@{}) -Force }
if (-not $json.dsh) { $json | Add-Member -NotePropertyName dsh -NotePropertyValue ([pscustomobject]@{}) -Force }
if (-not $json.dsh.profile) { $json.dsh | Add-Member -NotePropertyName profile -NotePropertyValue ([pscustomobject]@{}) -Force }

$linkPath = 'link:' + ($target -replace '\\', '/')
$json.dependencies | Add-Member -NotePropertyName $name -NotePropertyValue $linkPath -Force
$bundles = @(@($json.dsh.profile.bundles) | Where-Object { $_ -and $_ -ne $legacy -and $_ -ne $name })
$bundles += $name
$json.dsh.profile.bundles = $bundles

# 旧的状态桥插件（dsh-lappland-bridge）不再使用：移除注册与 junction
if ($json.dependencies.PSObject.Properties[$legacy]) {
    $json.dependencies.PSObject.Properties.Remove($legacy)
}
$oldLink = Join-Path $modules $legacy
if (Test-Path $oldLink) { Remove-Item $oldLink -Force -Recurse }

[System.IO.File]::WriteAllText($pkgPath, ($json | ConvertTo-Json -Depth 12), $noBom)
Write-Host '  → 已注册 dsh-lappland-pet，并移除旧的 dsh-lappland-bridge 注册'

Write-Host '== 5/5 完成 =='
Write-Host ''
Write-Host '请完全退出 DSH 再重新打开（插件需要重启加载）。'
Write-Host "启动后 DSH 会自动拉起桌宠；状态文件：$(Join-Path $dshHome 'lappland-pet\state.json')"
Write-Host 'AI 三项（DeepSeek Key / Breeze Key / Voice ID）没填的话，桌宠启动会弹窗让你填。'
