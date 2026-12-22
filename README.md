# SelectEnglish

[Windows x64 开发预览版](Windows/README.md) 提供独立的桌面客户端，支持 Ctrl+Alt+T 取词、手动翻译和本机收藏。下文介绍 macOS 版。

**在阅读中理解英文，积累表达。**

[![macOS checks](https://github.com/James-Yao-xj/SelectEnglish/actions/workflows/ci.yml/badge.svg)](https://github.com/James-Yao-xj/SelectEnglish/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)

SelectEnglish 是一款面向 MacBook 的英语阅读工具。阅读网页或文档时，选中英文并用力点按触控板，即可在原文附近的小浮窗中查看生词、整句解释和固定表达，把查词与理解句子放在同一个阅读动作里。

[下载测试版](https://github.com/James-Yao-xj/SelectEnglish/releases/tag/v0.11.0-beta.1) · [安装指南](docs/INSTALL.md) · [隐私说明](PRIVACY.md) · [参与贡献](CONTRIBUTING.md)

## 为阅读而设计

- **重按取词**：通过 Force Touch 用力点按触发，结果在指针附近呈现，点击外部或按 Esc 即可关闭。
- **先词后句**：按“生词 → 整句解释 → 固定表达”的顺序分析，兼顾当前理解与后续积累。
- **面向六级读者**：优先选择较难词、专业词和熟词生义，略过普通基础词；单独查询一个词时始终解释该词。
- **原生小浮窗**：使用 AppKit 构建，牛皮纸背景与可滚动内容适合短暂查阅，日常入口收在菜单栏“译”中。
- **自选 AI 服务**：支持自定义 HTTPS 地址、模型和 API 密钥的 OpenAI 兼容接口。
- **手动收藏**：需要积累时再保存原文和分析，收藏留在本机，可随时查看与删除。

六级难度由 AI 根据语境估计，并未接入官方词表；不保证词表归属。图片文字和扫描 PDF 不支持取词；辅助功能未暴露选区时也可能读取失败。浏览器 PDF 的可选复制兼容方案与验证进度见[PDF 选区说明](docs/BROWSER-PDF.md)。

当前 macOS 源码默认开启自动复制取词。重按、按 ⌃⌥⌘T 或从菜单翻译时，辅助功能读不到选文才尝试 ⌘C。要关闭，请让目标应用保持在前台，在菜单栏“译”取消勾选“「应用名」自动复制取词”。内置支持的六款浏览器共用“AI 设置”中的开关。部分编辑器在没有选区时会复制整行，配置 AI 后可能自动发送。

v0.11.0-beta.1 / build 21 增加菜单“翻译当前选区（PDF 推荐）”和 `⌃⌥⌘T`，可避免再次点击 PDF 正文可能清空选区的问题；复制结果及 PDF 子树候选须先核对并点击“分析选文”。这些入口和 PDF 完整读取尚未完成正向实机验收，具体边界见同一份 PDF 说明。

## 当前源码的新功能（尚未发布）

**如何区分版本？** 当前源码为 0.11.0（build 22）。GitHub 下载包 `v0.11.0-beta.1` 为 build 21，不含下列改进。体验新版请按[贡献指南](CONTRIBUTING.md)从源码构建。

- 在菜单栏“译 → 主页”用 ⌘← / ⌘→ 切换 5 条本地例句，也可打开收藏，检查取词权限和快捷键状态。
- **选区识别**：重按和快捷键都能尝试更多选区读取方式。短选文直接分析。超过 2,000 个 UTF-16 单元先预览，点“发送长文”后才发给 AI。取词为空时不自动弹窗，可在“触发与选区状态”查看原因。[排查取词失败](docs/INSTALL.md#selection-help)

- **找回收藏**：在[双栏收藏页](docs/INSTALL.md#favorites)左侧查找原文、译文摘要和时间，用 ↑ / ↓ 切换，右侧按颜色和标题区分内容。
- **主动回忆**：整句、生词、表达三种模式，支持双向回忆、短回合、重练标记、按原顺序或打乱重开，以及仅本轮保留的自我对照草稿。揭晓后可再次隐藏答案，不判分或记录掌握程度。
- **带走学习材料**：导出 TXT、问答 CSV 或原生 JSON 备份；JSON 可先预览再追加导入，不自动覆盖现有收藏。
- **显式英语朗读**：使用已经安装的 Alex 音色，支持普通／慢速；不自动下载音色，反向卡片须先揭晓才能朗读英文。

检索、练习与导入导出不调用 AI；朗读交由系统语音组件处理。草稿不写入收藏或导出。离线回归与双架构编译不能替代原生界面、音频、VoiceOver 或最低系统实机验收，数据边界见[隐私说明](PRIVACY.md)。

## 一次查询，可以学到什么

以这句话为例，以下内容仅用于说明学习结果的组织方式，实际返回因模型而异：

> Despite the setback, she persevered and eventually turned the tide in her favor.

| 内容 | 示例 |
|---|---|
| 生词 | **persevered** · 动词：坚持不懈；**setback** · 名词：挫折 |
| 整句解释 | 尽管遭遇挫折，她仍坚持不懈，最终扭转了局势，使之对自己有利。 |
| 固定表达 | **turn the tide**：扭转局势。例：Their persistence helped turn the tide. |

简单句可以没有生词或固定表达，不强行凑数。已有收藏保留原分析，不会随提示词更新而改写。

## 开始使用

1. 从 [v0.11.0-beta.1 发布页](https://github.com/James-Yao-xj/SelectEnglish/releases/tag/v0.11.0-beta.1)下载 ZIP 与校验文件，按[安装指南](docs/INSTALL.md#install)校验通过后解压，再将 `SelectEnglish.app` 放入“应用程序”。先退出旧副本，统一从 `/Applications/SelectEnglish.app` 启动。
2. 在菜单栏“译”的使用帮助中，按指引授予“辅助功能”和“输入监控”权限。输入监控只观察鼠标和触控板手势，不监听全局键盘。
3. 打开“AI 设置”，填写完整 HTTPS `/chat/completions` 接口地址、模型和密钥。
4. 在 TextEdit 或浏览器中选中一句愿意发送给该服务的英文，用力点按触控板。PDF 可先尝试菜单“翻译当前选区（PDF 推荐）”或 `⌃⌥⌘T`；公开测试包出现预览时需点击“分析选文”，当前源码则自动分析短选文。

**当前为早期公开测试版，采用临时签名，尚未完成 Apple 公证，下载后可能被 macOS 拦截。** 遇到拦截时可等待正式签名版本，或具备开发经验时从源码构建；不要关闭 Gatekeeper 或移除隔离标记。授权、系统词典冲突及排错步骤见[安装指南](docs/INSTALL.md)。

安装包包含 Apple 芯片和 Intel 两种架构，其中重按操作需要支持 Force Touch 的触控板。macOS 13.0 是编译部署下限；最低系统实际运行、Intel 触控板及另一台 Mac 的全新安装仍待验证。具体证据与待办见[发布验收记录](docs/RELEASE-CHECKLIST.md)。

## 隐私与数据

**保存有效配置后，重按或显式翻译命令从焦点元素直接读到选文后，会自动发送到你指定的 AI 服务，可能产生该服务的费用。** 未配置时不发送。第三方如何保留或使用数据，取决于该服务的政策。

应用没有开发者运营的中转服务器、遥测或自动崩溃上传。优先通过辅助功能取词。当前源码默认在翻译取词失败时向触发时的原应用发送 ⌘C，并临时备份、清空和读取剪贴板，再尝试恢复。复制结果的来源无法由系统证明，剪贴板管理器也可能记录这些内容。当前源码会直接分析短选文，包括可能不完整的容器选区和复制取词结果，并发复制可能误发无关文字，详见[隐私说明](PRIVACY.md)。分析结果不会自动保存为历史记录，只有点击“收藏”才写入本机。

API 密钥以**明文**保存在本机用户私有文件，通过本机文件权限限制访问，未使用加密存储。密钥与收藏均位于 `~/Library/Application Support/SelectEnglish/`，与项目仓库分离。完整数据流、删除和权限说明见[隐私说明](PRIVACY.md)。

## 开发与贡献

原生 Swift / AppKit 实现，需要带 Swift 5.9 或更新版本的 Xcode Command Line Tools。

构建命令会先运行离线测试。只需测试时，可单独运行 `bash Probe/test.sh`。

```sh
bash Probe/build.sh
open .build/probe/SelectEnglish.app
```

离线测试使用模拟 HTTP、假密钥和临时文件；CI 覆盖 Apple 芯片与 Intel 宿主的回归测试及双架构构建。它们不替代实际触控板、第三方 AI 和全新机器安装测试。

- [版本变化](CHANGELOG.md)：本轮更新与已知限制
- [贡献指南](CONTRIBUTING.md)：开发环境、代码边界与验证方式
- [发布流程](docs/DISTRIBUTION.md)：打包、签名与公证
- [六级筛选评估](docs/evaluation/README.md)：公开样例与人工评估规则
- [安全反馈](SECURITY.md)：如何报告问题并保护凭据与私人文本

项目采用 [MIT 许可证](LICENSE)。
