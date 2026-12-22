# 贡献指南

提交前先阅读 `AGENTS.md`、`.trellis/workflow.md` 和 `.trellis/spec/macos/index.md`。请以一个明确问题为范围，附可复现步骤和相关验证。

普通问题可按[故障报告模板](.github/ISSUE_TEMPLATE/bug_report.yml)准备版本、环境和脱敏复现步骤；敏感问题请使用[安全反馈说明](SECURITY.md)中的渠道。

## 复现与文档

请在仓库根目录执行下列命令。源码构建用 `git rev-parse --short HEAD` 标明提交，并说明是否有本地改动。公开包请记录 ZIP 名称和校验结果。当前源码为 0.11.0 / build 22，公开包 `v0.11.0-beta.1` 为 build 21。

- 修改取词流程时，分别记录重按、快捷键和手动诊断结果，区分焦点直读、容器读取、浏览器复制和服务请求。参见[浏览器 PDF 边界](docs/BROWSER-PDF.md)。
- 修改收藏页时，用合成数据核对筛选、排序后的选中项、删除邻项、空列表和导出范围。请勿提交私人收藏。
- 用户可见变化写入[未发布记录](CHANGELOG.md)和[安装指南](docs/INSTALL.md)。涉及数据处理时同步更新[隐私说明](PRIVACY.md)，它会被复制进应用包。

## 环境和构建

需要 macOS 与 Xcode 或 Command Line Tools。源码使用 `MainActor.assumeIsolated`，要求 Swift 5.9 或更新版本。用 `xcrun swiftc --version` 检查当前工具链。双架构目标为 arm64、x86_64，最低部署版本为 macOS 13.0；编译成功不代表在最低版本或 Intel 触控板上完成实际验证。

构建命令会先运行离线测试。只需测试时，可单独运行 `bash Probe/test.sh`。

```sh
bash Probe/build.sh
open .build/probe/SelectEnglish.app
```

开发构建临时签名，与已安装应用使用同一 bundle ID。不要同时启动多个副本，也不要为了文档改动重装或清除现有授权。应用内部的 `Probe` 命名属于历史兼容身份，不要随意更换。

测试使用模拟 HTTP、假凭据和临时目录，禁止读取真实 API 密钥或上传用户数据。真实服务测试必须明确选择公开样例并由使用者配置凭据；它与离线测试、硬件重按测试各自独立。

## 代码边界

AppKit 呈现和控制器在 `Probe/Sources/`。保留选区读取、触发检测、AI 请求和本机持久化之间的边界；网络或辅助功能读取不可放进事件回调。保留取消和过期结果保护，不扩大监听范围。不得提交真实凭据、偏好设置或收藏。

提交修改时说明触发条件、结果变化和测试依据。CI 在两种架构宿主上运行离线验证；真实新机器安装流程按[发布验收表](docs/RELEASE-CHECKLIST.md)单独记录。

源码采用 [MIT](LICENSE)。提交贡献前应确认你有权提供相关代码和素材；依赖或外部素材另需保留其许可。
