# LapplandPet · 拉普兰德桌宠

把《明日方舟》的拉普兰德放到 Windows 桌面上：骨骼动画、点击互动、中/日双语配音，接上 DeepSeek 会**现编台词**，接上 Breeze 会**真的说话**；装成 DSH 插件后还能读会话状态、显示余额与花费。

![platform](https://img.shields.io/badge/platform-Windows%2010%2F11%20x64-0078D4)
![runtime](https://img.shields.io/badge/.NET-10.0-512BD4)
![license](https://img.shields.io/badge/license-MIT%20(code%20only)-2ea44f)

> **本项目为《明日方舟》非官方同人作品**，与鹰角网络无隶属或合作关系。角色形象、游戏语音等素材版权归鹰角网络及相关权利人所有，详见 [LICENSE](./LICENSE) 与文末免责声明。

---

## 功能

- **骨骼动画**：基于 Spine 的待机/点击/拖动/走动/休息等动作
- **点击互动**：摸头、戳一下、拖拽换位置，气泡台词随机
- **AI 现编台词**：接入 DeepSeek，按当前场景现写台词（本地台词兜底，不填 Key 也能玩）
- **角色配音**：接入 Breeze TTS，中日双语，支持语音队列（连续多句不打断）
- **可调面板**：大小、透明度、气泡、音效、配音音量、播放帧率、重置位置
- **DSH 集成**（可选）：跟随 DSH 启动/退出，读会话状态切换「思考/输出/出错」，显示账户余额与本轮花费

## 系统要求

- Windows 10 / 11 x64
- .NET 10 桌面运行时（`Microsoft.WindowsDesktop.App` 10.x）；安装脚本检测不到会问你要不要自动装（约 60MB）

## 快速开始

下载后解压到任意目录（路径别带奇怪符号），然后二选一：

### A. 只让桌宠在桌面上跑

1. 双击 **`只启动桌宠.cmd`**
2. 首次运行会弹「接入 AI 语音」窗口，粘贴下面三项 → **测试连接** → **保存**（不填也能跑，只是不会现编台词/说话）
3. 右键桌宠 → 设置面板，调大小、透明度、配音、语音队列

### B. 装成 DSH（CodeBuddy 桌面版）插件

1. 双击 **`安装到DSH.cmd`**，按提示粘贴三项（留空=保留原值）
2. 完全退出 DSH 再打开，桌宠随 DSH 自动拉起，并读取 DSH 的会话状态
3. 卸载：`powershell -ExecutionPolicy Bypass -File scripts\uninstall-plugin.ps1`

## AI 接入

| 项目 | 说明 | 形如 |
|---|---|---|
| DeepSeek API Key | 用来现编台词，[platform.deepseek.com](https://platform.deepseek.com) → API keys | `sk-…` |
| Breeze API Key | 用来合成语音，breezeblue 控制台的 Key（请求头 `xi-api-key`） | `brz_…` |
| Voice ID | 要用哪个音色，默认 `voc_nj7tes6ad88b` | `voc_…` |

**密钥存在哪**：`%APPDATA%\LapplandPet\secrets.json` —— 只在本机，不进源码、不写日志。随时可在桌宠里改：右键 → 设置 →「AI 接入」→「配置」。

**出问题看日志**：`%TEMP%\lappland-pet.log`，搜 `ai` / `tts` / `char voice`：`ai line=` 已出词，`tts ok=` 已合成，`401/402/404` = 密钥/余额/音色问题。

## 目录结构

```
.
├── dist/                    桌宠本体（.NET 10 WPF，已编译）
│   ├── LapplandPet.exe
│   └── Assets/              spine 骨骼、音效、角色语音
├── bridge/                  DSH 插件（Node ESM）：状态桥 + 自动拉起 + 计费
│   ├── lib/index.js         插件入口
│   ├── lib/events.js        DSH 事件 → 运行时状态
│   └── lib/billing.js       峰谷计价
├── scripts/                 安装 / 配置 / 卸载 / 打包脚本（PowerShell）
├── 只启动桌宠.cmd
├── 安装到DSH.cmd
└── 使用说明.txt             给拿到压缩包的人看的分步说明
```

本仓库是**可运行发布版**：桌宠本体是编译好的 `dist/`，C# 源码暂未包含在内；`bridge/`、`scripts/` 为完整源码。

## 常见问题

**提示缺 .NET 10 桌面运行时？**
双击「安装到DSH.cmd」会问你要不要自动下载安装，也可以手动装：
`https://aka.ms/dotnet/10.0/windowsdesktop-runtime-win-x64.exe`

**桌宠不出现？**
先看 `%TEMP%\lappland-pet.log`；确认 `dist\LapplandPet.exe` 在，且路径没有中文以外的异常字符。

**不会说话？**
设置面板里「角色配音 → 开关」要打开，且两项 Key 都要填。

## 免责声明与版权

- 本项目为《明日方舟》**非官方同人作品**，与鹰角网络（Hypergryph）无隶属或合作关系。
- 相关角色形象、游戏语音及其他游戏素材的版权归**鹰角网络及相关权利人**所有；如权利人认为内容不当，请联系删除。
- `dist/Assets/spine/`、`dist/Assets/sfx/`、`dist/Assets/voice/` 下的素材**仅用于非商业同人演示**，请勿提取、作为素材包再分发或用于商业用途。
- 音色资源由「荒芜拉普兰德」的 **AI 音色克隆**生成，非官方配音、非角色原声。

## 致谢

代码实现与设计思路参考 B 站 UP 主 **「冯氏羊肉馆」** 与 **「音動P」**，在此致谢。

## License

[MIT](./LICENSE) —— 仅覆盖代码部分（`bridge/`、`scripts/`、`*.cmd` 及文档）。`dist/Assets/` 下的美术、骨骼、音频素材**不在** MIT 授权范围内，版权归鹰角网络及相关权利人所有。
