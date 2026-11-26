# 一键安装：输入三项（DeepSeek API Key / Breeze API Key / Voice ID）→ 构建（可选）→ 装进 DSH 插件
#
# 直接双击根目录的「安装到DSH.cmd」效果一样。
# 也可以传参跳过交互：
#   powershell -ExecutionPolicy Bypass -File scripts\install.ps1 -DeepSeekKey sk-xxx -BreezeKey brz_xxx -VoiceId voc_xxx
# 已经填过密钥、只想重装插件：
#   powershell -ExecutionPolicy Bypass -File scripts\install.ps1 -SkipAi -SkipBuild
#
# 这个脚本有两种工作环境，会自动判断：
#   · 源码目录（有 app\LapplandPet.App）→ 先构建再装；
#   · 分发压缩包（只有 dist\）→ 跳过构建，直接用打包好的 dist。
param(
    [string]$DeepSeekKey,
    [string]$BreezeKey,
    [string]$VoiceId,
    [switch]$SkipAi,
    [switch]$SkipBuild,
    [switch]$OnlyPet
)

$ErrorActionPreference = 'Stop'
$here = $PSScriptRoot
$project = Split-Path -Parent $here
$hasSource = Test-Path (Join-Path $project 'app\LapplandPet.App\LapplandPet.App.csproj')
$petExe = Join-Path $project 'dist\LapplandPet.exe'

Write-Host ''
Write-Host '==================================================' -ForegroundColor White
Write-Host ' 拉普兰德桌宠 → 安装到 DSH 插件' -ForegroundColor White
Write-Host ' DeepSeek 出词 · Breeze 出声 · 也支持脱离 DSH 独立运行' -ForegroundColor DarkGray
Write-Host '==================================================' -ForegroundColor White

# --- .NET 桌面运行时检查（进程内直接跑 exe 需要它，源码构建时 SDK 已经包含）---
function Get-DesktopRuntime10 {
    $roots = @(
        (Join-Path $env:ProgramFiles 'dotnet\shared\Microsoft.WindowsDesktop.App'),
        (Join-Path ${env:ProgramFiles(x86)} 'dotnet\shared\Microsoft.WindowsDesktop.App')
    )
    foreach ($root in $roots) {
        if (-not $root -or -not (Test-Path $root)) { continue }
        $hit = Get-ChildItem $root -Directory -ErrorAction SilentlyContinue |
            Where-Object { $_.Name -match '^10\.' } |
            Select-Object -First 1
        if ($hit) { return $hit.Name }
    }
    return $null
}

if (-not $hasSource -and -not $SkipBuild) {
    $runtime = Get-DesktopRuntime10
    if (-not $runtime) {
        Write-Host ''
        Write-Host '  没有检测到 .NET 10 桌面运行时（Microsoft.WindowsDesktop.App 10.x）。' -ForegroundColor Yellow
        Write-Host '  桌宠需要它才能启动，约 60 MB。' -ForegroundColor Yellow
        $url = 'https://aka.ms/dotnet/10.0/windowsdesktop-runtime-win-x64.exe'
        Write-Host ("  官方下载：{0}" -f $url) -ForegroundColor DarkGray
        $answer = 'n'
        try { $answer = Read-Host '  现在自动下载并安装吗？需要联网，可能弹 UAC（y/N）' } catch { $answer = 'n' }
        if ($answer -match '^(y|yes|是)$') {
            $tmp = Join-Path $env:TEMP 'windowsdesktop-runtime-win-x64.exe'
            try {
                Write-Host '  正在下载…' -ForegroundColor DarkGray
                [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
                Invoke-WebRequest -Uri $url -OutFile $tmp -UseBasicParsing
                Write-Host '  正在安装（如果弹 UAC 请点「是」）…' -ForegroundColor DarkGray
                $proc = Start-Process -FilePath $tmp -ArgumentList '/install', '/quiet', '/norestart' -Verb RunAs -Wait -PassThru
                $runtime = Get-DesktopRuntime10
                if ($runtime) { Write-Host ("  → 已安装 {0}" -f $runtime) -ForegroundColor Green }
                else { Write-Host ("  安装程序退出码 {0}，但仍未检测到运行时。" -f $proc.ExitCode) -ForegroundColor Yellow }
            }
            catch {
                Write-Host ("  自动安装失败：{0}" -f $_.Exception.Message) -ForegroundColor Yellow
            }
        }
        if (-not $runtime) {
            Write-Host ''
            Write-Host '  没装运行时也能继续装插件，但桌宠启动不了。装好后再运行一次本脚本即可。' -ForegroundColor Yellow
        }
    }
    else {
        Write-Host ''
        Write-Host ("  .NET 桌面运行时：{0}" -f $runtime) -ForegroundColor DarkGray
    }
}

if (-not $SkipAi) {
    $aiArgs = @{}
    if (-not [string]::IsNullOrWhiteSpace($DeepSeekKey)) { $aiArgs['DeepSeekKey'] = $DeepSeekKey }
    if (-not [string]::IsNullOrWhiteSpace($BreezeKey)) { $aiArgs['BreezeKey'] = $BreezeKey }
    if (-not [string]::IsNullOrWhiteSpace($VoiceId)) { $aiArgs['VoiceId'] = $VoiceId }

    # 没有真实控制台时不要卡在 Read-Host 上
    $interactive = $true
    try { $interactive = -not [Console]::IsInputRedirected } catch { $interactive = $false }
    if (-not $interactive -and $aiArgs.Count -eq 0) { $aiArgs['NoPrompt'] = $true }

    & (Join-Path $here 'setup-ai.ps1') @aiArgs
}

if (-not $SkipBuild) {
    if ($hasSource) {
        Write-Host ''
        Write-Host '== 构建 + 打包 ==' -ForegroundColor White
        & (Join-Path $here 'build.ps1')
        if ($LASTEXITCODE -ne 0) { throw '构建失败，安装中止' }
    }
    else {
        if (-not (Test-Path $petExe)) { throw "分发包里找不到 dist\LapplandPet.exe，这个压缩包可能不完整" }
        Write-Host ''
        Write-Host '== 使用已打包的 dist（无需构建） ==' -ForegroundColor White
    }
}

if ($OnlyPet) {
    Write-Host ''
    Write-Host '== 只启动桌宠（不装 DSH 插件） ==' -ForegroundColor White
    Start-Process -FilePath $petExe -WorkingDirectory (Split-Path -Parent $petExe)
    Write-Host '  → 已启动。第一次运行会弹「接入 AI 语音」窗口让你填三项。' -ForegroundColor DarkGray
    return
}

# --- DSH 没装的话，插件无处可装，改成直接跑桌宠 ---
$dshHome = if ($env:DSH_HOME) { $env:DSH_HOME } else { Join-Path $env:USERPROFILE '.dsh' }
$dshProfile = Join-Path $dshHome 'profiles\desktop\package.json'
if (-not (Test-Path $dshProfile)) {
    Write-Host ''
    Write-Host '== 没检测到 DSH 桌面版，跳过插件安装 ==' -ForegroundColor Yellow
    Write-Host ("  期望位置：{0}" -f $dshProfile) -ForegroundColor DarkGray
    Write-Host '  桌宠可以独立运行，已帮你启动一只。' -ForegroundColor DarkGray
    Start-Process -FilePath $petExe -WorkingDirectory (Split-Path -Parent $petExe)
    Write-Host ''
    Write-Host '  以后装了 DSH，再双击一次「安装到DSH.cmd」就能变成插件。' -ForegroundColor DarkGray
    return
}

Write-Host ''
Write-Host '== 安装插件 ==' -ForegroundColor White
& (Join-Path $here 'install-plugin.ps1')

Write-Host ''
Write-Host '全部完成。' -ForegroundColor Green
Write-Host '  · 完全退出 DSH 再打开，桌宠会随 DSH 自动启动；' -ForegroundColor DarkGray
Write-Host '  · 没填过密钥的话，桌宠第一次启动会弹出「接入 AI 语音」窗口，填三项即可；' -ForegroundColor DarkGray
Write-Host '  · 不想装插件也能单独用：双击「只启动桌宠.cmd」。' -ForegroundColor DarkGray
