# 写入 AI 接入三项：DeepSeek API Key / Breeze API Key / Voice ID
#
# 用法（交互输入，直接回车等于保留原值）：
#   powershell -ExecutionPolicy Bypass -File scripts\setup-ai.ps1
#
# 也可以直接传参（适合脚本化安装）：
#   powershell -ExecutionPolicy Bypass -File scripts\setup-ai.ps1 -DeepSeekKey sk-xxx -BreezeKey brz_xxx -VoiceId voc_xxx
#
# 写入位置：%APPDATA%\LapplandPet\secrets.json（桌宠本体和 DSH 插件共用这一份）
param(
    [string]$DeepSeekKey,
    [string]$BreezeKey,
    [string]$VoiceId,
    [switch]$NoPrompt
)

$ErrorActionPreference = 'Stop'

# 没有真实控制台（被脚本调用 / 管道 / CI）时不提问，避免卡在 Read-Host 上
$interactive = -not $NoPrompt
if ($interactive) {
    try { $interactive = -not [Console]::IsInputRedirected } catch { $interactive = $false }
}

$path = Join-Path $env:APPDATA 'LapplandPet\secrets.json'
$config = [ordered]@{
    deepseekApiKey = ''
    deepseekModel  = 'deepseek-chat'
    breezeApiKey   = ''
    breezeVoiceId  = 'voc_nj7tes6ad88b'
    breezeModel    = 'breeze-tts-2'
}

# 读旧值：保留用户改过的模型名，别用默认值覆盖
if (Test-Path $path) {
    try {
        $old = Get-Content $path -Raw -Encoding UTF8 | ConvertFrom-Json
        foreach ($key in @($config.Keys)) {
            $value = $old.PSObject.Properties[$key]
            if ($value -and -not [string]::IsNullOrWhiteSpace([string]$value.Value)) { $config[$key] = [string]$value.Value }
        }
    }
    catch {
        Write-Host "  旧配置读不出来，将整份重写：$($_.Exception.Message)" -ForegroundColor Yellow
    }
}

function Show-Current([string]$value) {
    if ([string]::IsNullOrWhiteSpace($value)) { return '未配置' }
    if ($value.Length -le 8) { return '已配置' }
    return '已配置（' + $value.Substring(0, 6) + '…）'
}

function Read-AiValue([string]$label, [string]$hint, [string]$current) {
    Write-Host ''
    Write-Host ("  {0}" -f $label) -ForegroundColor Cyan
    Write-Host ("    现在：{0}" -f (Show-Current $current)) -ForegroundColor DarkGray
    Write-Host ("    {0}" -f $hint) -ForegroundColor DarkGray
    $typed = Read-Host '    输入后回车（留空=不改）'
    if ([string]::IsNullOrWhiteSpace($typed)) { return $current }
    return $typed.Trim()
}

Write-Host ''
Write-Host '== AI 接入（DeepSeek 现编台词 · Breeze 合成语音） ==' -ForegroundColor White
Write-Host '  密钥只写本机，不进源码、不写日志。' -ForegroundColor DarkGray
if (-not $interactive) { Write-Host '  当前不是交互式窗口：没传参的项保持原值。' -ForegroundColor DarkGray }

if (-not $PSBoundParameters.ContainsKey('DeepSeekKey')) {
    if ($interactive) { $config.deepseekApiKey = Read-AiValue 'DeepSeek API Key' 'sk-… ，platform.deepseek.com → API keys' $config.deepseekApiKey }
}
elseif (-not [string]::IsNullOrWhiteSpace($DeepSeekKey)) {
    $config.deepseekApiKey = $DeepSeekKey.Trim()
}

if (-not $PSBoundParameters.ContainsKey('BreezeKey')) {
    if ($interactive) { $config.breezeApiKey = Read-AiValue 'Breeze API Key' 'breezeblue 控制台的 Key（请求头 xi-api-key）' $config.breezeApiKey }
}
elseif (-not [string]::IsNullOrWhiteSpace($BreezeKey)) {
    $config.breezeApiKey = $BreezeKey.Trim()
}

if (-not $PSBoundParameters.ContainsKey('VoiceId')) {
    if ($interactive) { $config.breezeVoiceId = Read-AiValue 'Voice ID（音色）' '形如 voc_…；留空沿用当前值' $config.breezeVoiceId }
}
elseif (-not [string]::IsNullOrWhiteSpace($VoiceId)) {
    $config.breezeVoiceId = $VoiceId.Trim()
}

if ([string]::IsNullOrWhiteSpace($config.breezeVoiceId)) { $config.breezeVoiceId = 'voc_nj7tes6ad88b' }

$dir = Split-Path -Parent $path
New-Item -ItemType Directory -Force $dir | Out-Null
$noBom = New-Object System.Text.UTF8Encoding($false)
[System.IO.File]::WriteAllText($path, ($config | ConvertTo-Json), $noBom)

$hasDeepSeek = -not [string]::IsNullOrWhiteSpace($config.deepseekApiKey)
$hasBreeze = -not [string]::IsNullOrWhiteSpace($config.breezeApiKey)

Write-Host ''
Write-Host ("  已写入 {0}" -f $path) -ForegroundColor Green
Write-Host ("    DeepSeek：{0}" -f (Show-Current $config.deepseekApiKey))
Write-Host ("    Breeze  ：{0}" -f (Show-Current $config.breezeApiKey))
Write-Host ("    音色    ：{0}" -f $config.breezeVoiceId)
if (-not ($hasDeepSeek -and $hasBreeze)) {
    Write-Host ''
    Write-Host '  注意：两项 Key 没填全，桌宠仍然能跑，但不会现编台词 / 不会说话。' -ForegroundColor Yellow
    Write-Host '  也可以在桌宠设置面板「AI 接入 → 配置」里补。' -ForegroundColor Yellow
}
