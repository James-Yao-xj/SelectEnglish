# Windows x64 预览版交接

本轮从 `feat/windows-client` 的 `5d3f954` 开始。仅用于本地验收，未签名。完整解压后保留同目录依赖。操作说明和实机清单见包内 `Windows-README.md`。各批次证据见 [progress.md](progress.md)。

## 优先验收

1. 空白原文可离线试读。用 Ctrl+, 检查设置格式。修改地址会清空密钥。实际翻译会发送原文和密钥，可能计费。输入最多 20,000 个 UTF-16 单元，保留选文原始换行。
2. Ctrl+Alt+T 仅读取外部焦点控件的单段选区。密码状态未知、焦点改变或超时会放弃读取。没有剪贴板回退。控件一直无响应时不会排队继续取词，可手动输入。Esc 优先取消当前任务，已发出的请求无法撤回。
3. 收藏中用 Ctrl+F 搜索、Enter 阅读、F3 打开匹配板块、F8 或 Shift+F8 翻页。可勾选“保留板块”。读取失败时旧列表可能仍可见，重新读取成功后才能删除或备份。
4. 备份会重新读取完整收藏库，搜索条件不影响范围。使用新文件名，文件为明文，应用内尚不能导入。删除前核对完整详情，摘要和时间可能相同。

## 实测与取舍

以下来自 macOS 上 .NET 10 Release 合成数据，分批测量。没有测量实际窗口响应、网络耗时或模型质量。

- 3 万条收藏刷新，开始后 2 ms 请求取消，17 次异步测试均停止，中位总耗时 2.81 ms。同步路径为 45.08 ms。正常完整读取约 45 ms，两种路径接近。文件打开和单次解析仍可能延迟取消。
- 2 万个常用汉字的请求体从 141,073 降至 61,073 字节。解码文本一致，发送给模型的 JSON 转义形式有变化。短英文样本仍为 1,101 字节。
- 42 字符英文摘要的调用线程分配从 344 降至 112 字节。全空格的极端输入节省分配，但每 5,000 条耗时从 60.49 增至 65.68 ms。
- 43 种损坏记录测试覆盖加载、增删、备份和修复。应用生成的时间保留偏移和精度。手写 JSON 缺失偏移时按本地时区解释，超过七位的小数秒会失去额外精度。

## 本地离线复核

在仓库根目录运行。以下命令假设本机 SDK、依赖和还原结果已就绪。将 `task` 设为本文所在目录，归档后也可照用。最后一条仅核对清单，构建目录比对适用于当前未裁剪、未签名的预览配置。

```sh
set -eu
export DOTNET_ROOT="$PWD/.build/windows/sdk" DOTNET_CLI_HOME="$PWD/.build/windows"
export PATH="$DOTNET_ROOT:$PATH" DOTNET_CLI_TELEMETRY_OPTOUT=1 DOTNET_NOLOGO=1
out=.build/windows/quality-x64
build=Windows/App/bin/Release/net10.0-windows/win-x64
nice -n 10 dotnet run --project Windows/Tests -c Release --no-restore
nice -n 10 dotnet publish Windows/App -c Release -r win-x64 --self-contained true --no-restore -o "$out"
nice -n 10 dotnet run --project Windows/Tests -c Release --no-build -- --verify-publish "$out"
nice -n 10 python3 -B "$task/test_preview.py"
nice -n 10 python3 -B "$task/contrast.py"
manifest=$(grep -Fl "$PWD/$out/SelectEnglish.exe" Windows/App/obj/Release/net10.0-windows/win-x64/PublishOutputs.*.txt)
test -f "$manifest"
nice -n 10 python3 -B "$task/preview.py" "$out" "$manifest" --build-dir "$build"
```

## 验证边界

- 跨平台测试使用临时文件和模拟 HTTP。未启动 Windows 客户端，未执行远端 CI。实机仍需检查 UI Automation、快捷键、缩放、讲述人、主题、保存对话框和文件权限。
- 并发备份同名冲突及禁止共享删除的两项测试只在 Windows 运行。macOS 的独立实验曾出现两次不覆盖移动均报告成功，不能据此推断 Windows 行为。Windows 缺少权限时符号链接测试也可能跳过。
- 项目默认编译将警告视为错误。另一次扩展分析给出 5 条提示，涉及窗口资源释放、读取信号量生命周期和字符串格式化，含 WPF 重复报告。没有关闭规则。
- 程序集、清单、资源和哈希检查用于发现打包错误。没有验证发行者身份。旧预览包保留，切勿混用两个版本的文件。
