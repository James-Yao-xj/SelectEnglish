import AppKit
import ApplicationServices

/// Own the native result, settings, and notebook windows for one menu-bar app.
final class AppController: NSObject, NSApplicationDelegate, NSWindowDelegate, NSMenuDelegate {
    private var statusItem: NSStatusItem!
    private let monitor = ForceClickMonitor()
    private let readerQueue = DispatchQueue(label: "com.selectenglish.selection")
    private let client = AnalysisClient()
    private let notebook = NotebookStore.applicationStore()
    private var popup: ResultPopup!
    private var popupAnchor: CGPoint?
    private var settingsWindow: NSWindow!
    private var notebookWindow: NSWindow!
    private var diagnosticsWindow: NSWindow!
    private var onboardingWindow: NSWindow!
    private let onboardingState = NSTextField(wrappingLabelWithString: "")
    private var sourceView: NSTextView { popup.sourceView }
    private var resultView: NSTextView { popup.resultView }
    private var stateLabel: NSTextField { popup.stateLabel }
    private var sourceLabel: NSTextField { popup.sourceLabel }
    private let endpointField = NSTextField()
    private let modelField = NSTextField()
    private let keyField = NSSecureTextField()
    private let settingsState = NSTextField(wrappingLabelWithString: "")
    private let notebookPicker = NSPopUpButton(frame: .zero, pullsDown: false)
    private let notebookView = NSTextView()
    private let notebookState = NSTextField(wrappingLabelWithString: "")
    private let notebookDeleteButton = NSButton(title: "删除选中收藏", target: nil, action: nil)
    private let diagnosticsState = NSTextField(wrappingLabelWithString: "")
    private let diagnosticTarget = NSPopUpButton(frame: .zero, pullsDown: false)
    private var diagnosticTimer: Timer?
    private var lastCapture = "尚未读取选区"
    private var currentSource = ""
    private var currentAnalysis: Analysis?
    /// One completed result in memory only. Credentials and failures are never cached.
    private var lastCompleted: (source: String, endpoint: String, model: String, result: Analysis)?
    /// Invalidates AX and AI results after a newer trigger, cancel, or window close.
    private var generation = 0
    private var analysisTask: Task<Void, Never>?
    private var copyFallbackTask: Task<Void, Never>?
    private var capturePermit: SelectionCapturePermit?
    private let selectionHotKey = SelectionHotKey()
    private var menuSource: NSRunningApplication?
    private var menuSourceIdentity: SelectionCommandIdentity?
    private var hotKeyStatusItem: NSMenuItem?
    private let browserCopyToggle = NSButton(checkboxWithTitle: "允许浏览器 PDF 复制取词（辅助功能读取失败时）", target: nil, action: nil)

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        makeMenu()
        makeResultWindow()
        makeSettingsWindow()
        makeNotebookWindow()
        makeDiagnosticsWindow()
        makeOnboardingWindow()
        monitor.onTrigger = { [weak self] app, point, timestamp in self?.capture(app: app, automaticallyAnalyze: true, anchor: point, triggerTimestamp: timestamp) }
        monitor.onStatusChange = { [weak self] in self?.refreshDiagnostics() }
        monitor.start()
        selectionHotKey.start { [weak self] in self?.translateForegroundSelection() }
        hotKeyStatusItem?.title = selectionHotKey.status
        diagnosticTimer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            guard let self, self.diagnosticsWindow.isVisible || self.onboardingWindow.isVisible else { return }
            self.refreshDiagnostics()
        }
        if let error = notebook.loadError { notebookState.stringValue = error }
        let defaults = UserDefaults.standard
        let showHelp = OnboardingPolicy.shouldShowAutomatically(
            hasSeenHelp: defaults.bool(forKey: OnboardingPolicy.seenKey),
            endpoint: defaults.string(forKey: "ai.endpoint"), model: defaults.string(forKey: "ai.model"),
            keyOrigin: defaults.string(forKey: "ai.keyOrigin"))
        // Record this launch even on existing installations so later configuration removal is quiet.
        defaults.set(true, forKey: OnboardingPolicy.seenKey)
        if showHelp { showOnboarding() }
    }

    private func makeMenu() {
        let mainMenu = NSMenu()
        let root = NSMenuItem()
        mainMenu.addItem(root)
        let appMenu = NSMenu()
        appMenu.addItem(withTitle: "退出 SelectEnglish", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        let showItem = NSMenuItem(title: "显示翻译", action: #selector(showResult), keyEquivalent: "t")
        showItem.keyEquivalentModifierMask = [.command, .shift]
        showItem.target = self
        appMenu.insertItem(showItem, at: 0)
        for (index, entry) in [("AI 设置…", #selector(showSettings)), ("我的收藏…", #selector(showNotebook)),
                               ("触发与选区状态…", #selector(showDiagnostics)), ("使用帮助与隐私…", #selector(showOnboarding))].enumerated() {
            let item = NSMenuItem(title: entry.0, action: entry.1, keyEquivalent: index == 0 ? "," : "")
            item.target = self
            appMenu.insertItem(item, at: index + 1)
        }
        let translate = NSMenuItem(title: "翻译当前选区（PDF 推荐）", action: #selector(translateMenuSelection), keyEquivalent: "")
        translate.target = self
        appMenu.insertItem(translate, at: 0)
        appMenu.delegate = self
        root.submenu = appMenu
        let editRoot = NSMenuItem()
        let editMenu = NSMenu(title: "编辑")
        editMenu.addItem(withTitle: "剪切", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        editMenu.addItem(withTitle: "复制", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        editMenu.addItem(withTitle: "粘贴", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        editMenu.addItem(withTitle: "全选", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        editRoot.submenu = editMenu
        mainMenu.addItem(editRoot)
        NSApp.mainMenu = mainMenu
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.button?.title = "译"
        statusItem.button?.toolTip = "SelectEnglish"
        let menu = NSMenu()
        menu.delegate = self
        for (title, action) in [("翻译当前选区（PDF 推荐）", #selector(translateMenuSelection)), ("显示翻译", #selector(showResult)), ("AI 设置…", #selector(showSettings)),
                                ("我的收藏…", #selector(showNotebook)), ("触发与选区状态…", #selector(showDiagnostics)),
                                ("使用帮助与隐私…", #selector(showOnboarding))] {
            let item = menu.addItem(withTitle: title, action: action, keyEquivalent: "")
            item.target = self
        }
        hotKeyStatusItem = menu.addItem(withTitle: selectionHotKey.status, action: nil, keyEquivalent: "")
        hotKeyStatusItem?.isEnabled = false
        menu.addItem(.separator())
        menu.addItem(withTitle: "退出 SelectEnglish", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        statusItem.menu = menu
    }

    private func window(title: String, width: CGFloat, height: CGFloat) -> (NSWindow, NSStackView) {
        let result = NSWindow(contentRect: NSRect(x: 0, y: 0, width: width, height: height),
                              styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false)
        result.title = title
        result.isReleasedWhenClosed = false
        let stack = NSStackView()
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 12
        stack.translatesAutoresizingMaskIntoConstraints = false
        result.contentView!.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: result.contentView!.leadingAnchor, constant: 20),
            stack.trailingAnchor.constraint(equalTo: result.contentView!.trailingAnchor, constant: -20),
            stack.topAnchor.constraint(equalTo: result.contentView!.topAnchor, constant: 20),
            stack.bottomAnchor.constraint(equalTo: result.contentView!.bottomAnchor, constant: -20)
        ])
        result.center()
        return (result, stack)
    }

    private func finishLayout(_ stack: NSStackView) {
        for child in stack.arrangedSubviews { child.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true }
    }

    private func scroll(_ view: NSTextView, height: CGFloat) -> NSScrollView {
        view.frame = NSRect(x: 0, y: 0, width: 650, height: height)
        view.isEditable = false
        view.isSelectable = true
        view.isVerticallyResizable = true
        view.isHorizontallyResizable = false
        view.autoresizingMask = [.width]
        view.textContainer?.widthTracksTextView = true
        view.font = .systemFont(ofSize: 14)
        let scroll = NSScrollView()
        scroll.hasVerticalScroller = true
        scroll.documentView = view
        scroll.heightAnchor.constraint(greaterThanOrEqualToConstant: height).isActive = true
        scroll.setContentHuggingPriority(.defaultLow, for: .vertical)
        return scroll
    }

    private func buttons(_ entries: [(String, Selector)]) -> NSStackView {
        let row = NSStackView()
        row.spacing = 10
        for (title, action) in entries { row.addArrangedSubview(NSButton(title: title, target: self, action: action)) }
        return row
    }

    private func makeResultWindow() {
        popup = ResultPopup()
        popup.onMouseDown = { [weak self] timestamp in self?.monitor.observeMouseDown(timestamp: timestamp) }
        popup.onDismiss = { [weak self] in self?.invalidate() }
        popup.onRetry = { [weak self] in self?.analyze(bypassReuse: true) }
        popup.onCancel = { [weak self] in self?.cancel() }
        popup.onFavorite = { [weak self] in self?.saveFavorite() }
        popup.onSettings = { [weak self] in self?.showSettings() }
    }

    private func makeSettingsWindow() {
        let (window, stack) = window(title: "SelectEnglish · AI 设置", width: 720, height: 540)
        settingsWindow = window
        window.delegate = self
        stack.addArrangedSubview(NSTextField(wrappingLabelWithString: "保存配置后，重按或显式翻译命令直接读到的焦点选文会发送到指定的 AI 接口；复制结果和 PDF 子树候选须先确认预览。未配置时只显示原文。密钥以明文保存在本机用户私有文件中，仅当前用户可读写。旧版升级后需重新输入一次；同一服务留空可保留本地密钥，更换服务域名需输入新密钥。"))
        stack.addArrangedSubview(NSTextField(labelWithString: "完整 HTTPS 接口地址（包含 /chat/completions）"))
        endpointField.setAccessibilityLabel("完整 HTTPS 接口地址")
        endpointField.placeholderString = "https://你的服务地址/v1/chat/completions"
        stack.addArrangedSubview(endpointField)
        stack.addArrangedSubview(NSTextField(labelWithString: "模型名称"))
        modelField.setAccessibilityLabel("模型名称")
        stack.addArrangedSubview(modelField)
        stack.addArrangedSubview(NSTextField(labelWithString: "API 密钥（只输入新密钥，不显示已保存密钥）"))
        keyField.setAccessibilityLabel("新 API 密钥，留空保留已保存密钥")
        keyField.placeholderString = "留空以保留已保存密钥"
        stack.addArrangedSubview(keyField)
        browserCopyToggle.target = self
        browserCopyToggle.action = #selector(setBrowserCopyOption)
        stack.addArrangedSubview(browserCopyToggle)
        stack.addArrangedSubview(NSTextField(wrappingLabelWithString: "重按、菜单翻译或 ⌃⌥⌘T 读取浏览器选区失败时，可向原浏览器发送 ⌘C，临时复制并尝试恢复剪贴板。复制文字必须核对并点击“分析选文”才会发送 AI。不监听全局键盘；剪贴板管理器可能记录文本。手动诊断不会复制。"))
        stack.addArrangedSubview(settingsState)
        stack.addArrangedSubview(buttons([("保存设置", #selector(saveSettings)), ("删除已保存密钥", #selector(deleteKey))]))
        finishLayout(stack)
    }

    private func makeNotebookWindow() {
        let (window, stack) = window(title: "SelectEnglish · 我的收藏", width: 760, height: 650)
        notebookWindow = window
        notebookPicker.setAccessibilityLabel("选择收藏记录")
        notebookPicker.target = self
        notebookPicker.action = #selector(selectFavorite)
        stack.addArrangedSubview(notebookPicker)
        stack.addArrangedSubview(notebookState)
        stack.addArrangedSubview(scroll(notebookView, height: 420))
        notebookDeleteButton.target = self
        notebookDeleteButton.action = #selector(deleteFavorite)
        notebookDeleteButton.isEnabled = false
        let actions = buttons([("重新读取收藏", #selector(reloadNotebook))])
        actions.addArrangedSubview(notebookDeleteButton)
        stack.addArrangedSubview(actions)
        finishLayout(stack)
    }

    private func makeDiagnosticsWindow() {
        let (window, stack) = window(title: "SelectEnglish · 触发与选区状态", width: 740, height: 440)
        diagnosticsWindow = window
        stack.addArrangedSubview(diagnosticsState)
        stack.addArrangedSubview(buttons([("授权辅助功能", #selector(authorize)), ("授权输入监听", #selector(authorizeInput)), ("重新启动监听", #selector(restartMonitor))]))
        stack.addArrangedSubview(NSTextField(wrappingLabelWithString: "输入监听仅用于观察鼠标和触控板手势，不监听键盘。辅助功能用于读取你选中的文字。手动检查不会自动发送 AI。"))
        diagnosticTarget.setAccessibilityLabel("读取选区的目标应用")
        stack.addArrangedSubview(diagnosticTarget)
        stack.addArrangedSubview(buttons([("刷新应用", #selector(refreshTargets)), ("读取指定应用选区", #selector(readTarget))]))
        finishLayout(stack)
    }

    /// Build offline setup guidance. Only explicit buttons request system permissions.
    private func makeOnboardingWindow() {
        let (window, stack) = window(title: "SelectEnglish · 使用帮助与隐私", width: 760, height: 680)
        onboardingWindow = window
        window.minSize = NSSize(width: 700, height: 620)
        let title = NSTextField(labelWithString: "从选中的英文开始")
        title.font = .systemFont(ofSize: 22, weight: .semibold)
        stack.addArrangedSubview(title)
        let help = NSTextView()
        let helpScroll = scroll(help, height: 340)
        help.string = """
        1. 先了解会发送什么
        配置 AI 后，在其他应用选中英文并重按或使用翻译选区命令，直接从焦点元素读取的选文会发送到你填写的 HTTPS AI 接口；“重试”也会发送。浏览器复制结果和可能不完整的 PDF 子树候选必须先核对预览，再点击“分析选文”才会发送。未配置时只显示原文。请勿选择密码、个人隐私或不宜交给该服务的内容。

        2. 配置你自己的 AI 服务
        在“AI 设置”填写完整接口地址、模型和密钥。服务可能收费；数据保留和使用方式由该服务的政策决定。应用不会替你创建服务账户。

        3. 按需授权，再测试选区
        “辅助功能”用于读取目标应用的选中文字；“输入监听”用于观察鼠标和触控板手势，不监听键盘。点击下面的授权按钮，按系统提示在“隐私与安全性”中允许，然后重新启动监听。权限已允许也不代表当前监听已创建或正在启用，请核对下方状态。
        重按需要支持用力点按的触控板。PDF 可选中文字后按 Control + Option + Command + T（⌃⌥⌘T），或点菜单栏“译”→“翻译当前选区”，避免再次点击 PDF 清空选区。快捷键冲突会显示在触发状态中。可先在 TextEdit 或浏览器中选中一小段英文测试；“触发与选区状态”可手动读取指定应用，手动读取不会自动发送 AI。

        本机保存与隐私
        密钥以明文保存在 ~/Library/Application Support/SelectEnglish/Private/api-key，仅当前用户可读写；这不是加密保险箱。可在“AI 设置”删除密钥。只有点击“收藏”才会把原文和分析保存到本机收藏夹；可在“我的收藏”删除。应用不会把收藏自动上传到自己的服务器。

        系统词典也弹出来？
        系统“查询与数据检测器”可能同时响应同一次用力点按。本应用不会拦截系统操作；如有冲突，可到“系统设置 → 触控板 → 光标与点按”调整或关闭该项，具体名称随系统版本而异。

        测试版说明
        当前仍需更多真实 Mac 验证；应用不支持辅助功能选区时可能读不到文字。AI 解释可能有误，词汇难度为近似判断。关闭此窗口后，仍可从菜单栏“译 → 使用帮助与隐私”重新打开。
        """
        stack.addArrangedSubview(helpScroll)
        onboardingState.font = .systemFont(ofSize: 12)
        stack.addArrangedSubview(onboardingState)
        stack.addArrangedSubview(buttons([("授权辅助功能", #selector(authorize)), ("授权输入监听", #selector(authorizeInput)),
                                         ("重新启动监听", #selector(restartMonitor))]))
        stack.addArrangedSubview(buttons([("AI 设置…", #selector(showSettings)), ("触发与选区状态…", #selector(showDiagnostics)),
                                         ("开始使用", #selector(closeOnboarding))]))
        finishLayout(stack)
    }

    @objc private func showOnboarding() {
        UserDefaults.standard.set(true, forKey: OnboardingPolicy.seenKey)
        refreshDiagnostics()
        show(onboardingWindow)
    }

    @objc private func closeOnboarding() { onboardingWindow.performClose(nil) }

    func menuWillOpen(_ menu: NSMenu) {
        menuSource = externalForegroundApplication()
        menuSourceIdentity = menuSource.map { SelectionCommandIdentity(pid: $0.processIdentifier, launchDate: $0.launchDate) }
    }

    private func externalForegroundApplication() -> NSRunningApplication? {
        guard let app = NSWorkspace.shared.frontmostApplication, !app.isTerminated,
              app.processIdentifier != ProcessInfo.processInfo.processIdentifier else { return nil }
        return app
    }

    @objc private func translateMenuSelection() {
        let source = menuSource
        let identity = menuSourceIdentity
        menuSource = nil
        menuSourceIdentity = nil
        // Run after native menu tracking closes. Do not reactivate a stale source.
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            guard let source, let identity, let current = self.externalForegroundApplication(),
                  identity.matches(pid: current.processIdentifier, launchDate: current.launchDate) else {
                self.showSelectionCommandError()
                return
            }
            self.capture(app: source, automaticallyAnalyze: true)
        }
    }

    private func translateForegroundSelection() {
        guard let source = externalForegroundApplication() else { showSelectionCommandError(); return }
        capture(app: source, automaticallyAnalyze: true)
    }

    private func showSelectionCommandError(message: String = "请先在浏览器或其他应用选中文字，再按 ⌃⌥⌘T 或打开菜单栏“译”翻译选区。") {
        invalidate()
        // A failed command must not leave an older snapshot available as the current selection.
        currentSource = ""
        currentAnalysis = nil
        sourceView.string = ""
        resultView.string = ""
        popup.requiresAnalysisConfirmation = false
        stateLabel.stringValue = message
        showResult()
    }

    @objc private func showResult() { popup.show(at: popupAnchor ?? NSEvent.mouseLocation) }
    @objc private func setBrowserCopyOption() {
        invalidate()
        UserDefaults.standard.set(browserCopyToggle.state == .on, forKey: "selection.browserCopyFallback")
    }

    @objc private func showSettings() {
        // Repeated presentation must not replace an open settings draft.
        if !settingsWindow.isVisible && !settingsWindow.isMiniaturized {
            browserCopyToggle.state = UserDefaults.standard.bool(forKey: "selection.browserCopyFallback") ? .on : .off
            endpointField.stringValue = UserDefaults.standard.string(forKey: "ai.endpoint") ?? ""
            modelField.stringValue = UserDefaults.standard.string(forKey: "ai.model") ?? ""
            keyField.stringValue = ""
            settingsState.stringValue = "密钥保存在本机私有文件。从旧版升级请重新输入一次；留空可保留本地已有密钥。"
        }
        show(settingsWindow)
    }
    @objc private func showNotebook() { refreshNotebook(); show(notebookWindow) }
    @objc private func showDiagnostics() { refreshTargets(); refreshDiagnostics(); show(diagnosticsWindow) }

    private func show(_ window: NSWindow) {
        if window.isMiniaturized { window.deminiaturize(nil) }
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    @objc private func saveSettings() {
        invalidate()
        lastCompleted = nil
        do {
            let configuration = AIConfiguration(endpoint: endpointField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines),
                                                model: modelField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines))
            _ = try configuration.validatedURL()
            let newKey = keyField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
            if newKey.isEmpty && UserDefaults.standard.string(forKey: "ai.keyOrigin") != configuration.origin {
                throw AppError.message("更换 AI 服务时必须输入该服务的新密钥，不能复用旧服务密钥。")
            }
            if !newKey.isEmpty {
                try AIConfiguration.validateKey(newKey)
                try KeyStore.saveBound(newKey, origin: configuration.origin)
            }
            UserDefaults.standard.set(configuration.endpoint, forKey: "ai.endpoint")
            UserDefaults.standard.set(configuration.model, forKey: "ai.model")
            keyField.stringValue = ""
            settingsState.stringValue = newKey.isEmpty
                ? "地址和模型已保存；将沿用已有密钥（本次未检查）。若未保存过密钥，请输入后再保存。"
                : "地址、模型和新密钥已保存。下次重按或点击分析会向此接口发送原文。"
        } catch { settingsState.stringValue = error.localizedDescription }
    }

    @objc private func deleteKey() {
        invalidate()
        lastCompleted = nil
        do { try KeyStore.save(""); keyField.stringValue = ""; settingsState.stringValue = "已删除密钥，不会再自动请求 AI。" }
        catch { settingsState.stringValue = error.localizedDescription }
    }

    private func configuration() throws -> AIConfiguration {
        let configuration = AIConfiguration(endpoint: UserDefaults.standard.string(forKey: "ai.endpoint") ?? "",
                                            model: UserDefaults.standard.string(forKey: "ai.model") ?? "")
        _ = try configuration.validatedURL()
        guard UserDefaults.standard.string(forKey: "ai.keyOrigin") == configuration.origin else {
            throw AppError.message("此服务尚未绑定密钥，请在 AI 设置中重新输入并保存。")
        }
        return configuration
    }

    /// Capture before opening the window. A newer action invalidates this AX result.
    private func capture(app: NSRunningApplication, automaticallyAnalyze: Bool, anchor: CGPoint = NSEvent.mouseLocation, triggerTimestamp: TimeInterval? = nil) {
        popupAnchor = anchor
        invalidate()
        popup.requiresAnalysisConfirmation = false
        let requestGeneration = generation
        let permit = SelectionCapturePermit()
        capturePermit = permit
        currentSource = ""
        currentAnalysis = nil
        sourceView.string = ""
        resultView.string = ""
        stateLabel.stringValue = "正在读取 \(app.localizedName ?? "目标应用") 的选区…"
        let pid = app.processIdentifier
        let launchDate = app.launchDate
        let name = app.localizedName ?? "目标应用"
        let captureStarted = ProcessInfo.processInfo.systemUptime
        popup.beginCapture(generation: requestGeneration, startedAt: triggerTimestamp ?? captureStarted)
        readerQueue.async { [weak self] in
            guard permit.isValid else { return }
            let result = SelectionReader.read(pid: pid, launchDate: launchDate, permit: permit)
            guard permit.isValid else { return }
            // Copy setup uses separate window requests, each limited to 80 ms, after AX.
            let window = result.text.isEmpty && automaticallyAnalyze ? CapturedSelectionWindow.capture(pid: pid) : nil
            let windowIsCurrent = window?.isCurrentOnWorker != false
            guard permit.isValid else { return }
            let readSeconds = ProcessInfo.processInfo.systemUptime - captureStarted
            DispatchQueue.main.async {
                guard let self, self.generation == requestGeneration, permit.isValid else { return }
                if automaticallyAnalyze {
                    let foreground = self.externalForegroundApplication()
                    guard SelectionCommandIdentity(pid: pid, launchDate: launchDate).matches(
                        pid: foreground?.processIdentifier, launchDate: foreground?.launchDate), windowIsCurrent else {
                        self.invalidate()
                        self.stateLabel.stringValue = "来源已改变，已取消读取。请重新选择后翻译。"
                        return
                    }
                }
                let source = BrowserCopySource(pid: pid, launchDate: launchDate, bundleID: app.bundleIdentifier ?? "", window: window)
                if result.text.isEmpty && automaticallyAnalyze && AXIsProcessTrusted() && UserDefaults.standard.bool(forKey: "selection.browserCopyFallback")
                    && source.isForegroundProcess {
                    self.copyAfterFailedAX(source: source, result: result, name: name, generation: requestGeneration, readSeconds: readSeconds)
                    return
                }
                self.finishCapture(result, name: name, generation: requestGeneration, readSeconds: readSeconds, automaticallyAnalyze: automaticallyAnalyze)

            }
        }
    }

    /// Keep capture pending until the opt-in copy transaction has finished or been cancelled.
    @MainActor private func copyAfterFailedAX(source: BrowserCopySource, result: SelectionReader.Result, name: String, generation requestGeneration: Int, readSeconds: TimeInterval) {
        guard let permit = capturePermit, permit.isValid else { return }
        copyFallbackTask = Task { @MainActor [weak self] in
            guard let self else { return }
            defer {
                if self.generation == requestGeneration && !source.isForegroundProcess {
                    self.copyFallbackTask = nil
                    self.invalidate()
                    self.stateLabel.stringValue = "已取消，请返回原浏览器重新选文并重按。"
                }
            }
            do {
                let action = try await BrowserCopyFallback.prepare(source: source, permit: permit)
                guard self.generation == requestGeneration, permit.isValid, source.isForegroundProcess, !Task.isCancelled else { return }
                let text = try await ClipboardSelectionTransaction.run(isCurrent: {
                    self.generation == requestGeneration && permit.isValid && source.isForegroundProcess
                }, validateSource: { try await source.validateWindow(permit: permit) }, performCopy: { try await action.performCopy() })
                guard self.generation == requestGeneration, permit.isValid, source.isForegroundProcess, !Task.isCancelled else { return }
                self.copyFallbackTask = nil
                self.finishCapture(SelectionReader.Result(role: "浏览器复制", text: text, message: "已通过浏览器复制读取选区。"), name: name,
                    generation: requestGeneration, readSeconds: readSeconds, automaticallyAnalyze: true, origin: .clipboard)
            } catch {
                guard self.generation == requestGeneration, !Task.isCancelled else { return }
                self.copyFallbackTask = nil
                guard source.isForegroundProcess else { self.invalidate(); return }
                self.finishCapture(result, name: name, generation: requestGeneration, readSeconds: readSeconds,
                    automaticallyAnalyze: false, copyFailure: error is CancellationError
                        ? "来源或选区已改变，已取消复制。请重新选中后按 ⌃⌥⌘T。"
                        : "浏览器复制取词未完成：" + error.localizedDescription)
            }
        }
    }

    private func finishCapture(_ result: SelectionReader.Result, name: String, generation requestGeneration: Int,
                               readSeconds: TimeInterval, automaticallyAnalyze: Bool, copyFailure: String? = nil, origin: SelectionTextOrigin = .accessibility) {
        guard generation == requestGeneration, popup.completeCapture(generation: requestGeneration) else { return }
        let effectiveOrigin: SelectionTextOrigin = result.requiresConfirmation ? .scopedAccessibility : origin
        lastCapture = "\(name) · \(result.role) · \(result.message)（AX读取 \(String(format: "%.2f", readSeconds)) 秒）" + (copyFailure ?? "")
        if result.text.isEmpty {
            stateLabel.stringValue = copyFailure ?? (AXIsProcessTrusted()
                ? "没有读到选文。请确认选区非空并缩短后重试（文本长度上限 20,000）；PDF 推荐按 ⌃⌥⌘T，或在设置中启用复制取词。"
                : "请从菜单栏“译”打开触发状态，授权辅助功能后重试。")
        } else {
            switch effectiveOrigin {
            case .accessibility: stateLabel.stringValue = "已读取选区。"
            case .scopedAccessibility: stateLabel.stringValue = "PDF 辅助读取预览：可能不完整，请核对文字后点击“分析选文”。"
            case .clipboard: stateLabel.stringValue = "复制预览：请核对文字，点击“分析选文”后才会发送给 AI。"
            }
        }
        popup.requiresAnalysisConfirmation = effectiveOrigin.requiresConfirmation
        currentSource = result.text
        sourceView.string = result.text
        sourceLabel.stringValue = "SelectEnglish · \(name)"
        refreshDiagnostics()
        showResult()
        effectiveOrigin.analyzeAutomaticallyIfAllowed(requested: automaticallyAnalyze && !result.text.isEmpty) { analyze(bypassReuse: false) }
    }

    /// Reuse only the last exact result. The explicit Retry action always bypasses reuse.
    private func analyze(bypassReuse: Bool) {
        defer { popup.refresh() }
        invalidate()
        currentAnalysis = nil
        resultView.string = ""
        guard !currentSource.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { stateLabel.stringValue = "请先在其他应用选中英文，再用力点按。"; return }
        guard currentSource.utf16.count <= SelectedTextLimit.maximumUTF16Units else { stateLabel.stringValue = "原文过长（长度上限 20,000），请缩短选区。"; return }
        popup.requiresAnalysisConfirmation = false
        let settings: AIConfiguration
        do { settings = try configuration() }
        catch { stateLabel.stringValue = "原文已读取；\(error.localizedDescription)"; return }
        if !bypassReuse, let previous = lastCompleted,
           previous.source == currentSource, previous.endpoint == settings.endpoint, previous.model == settings.model {
            currentAnalysis = previous.result
            popup.display(previous.result)
            stateLabel.stringValue = "已复用上次结果，本次未请求 AI。"
            return
        }
        let requestGeneration = generation
        let text = currentSource
        let actionStarted = ProcessInfo.processInfo.systemUptime
        stateLabel.stringValue = "正在读取本地配置…可点击取消。"
        analysisTask = Task { @MainActor [weak self] in
            guard let self else { return }
            do {
                guard let key = try await KeyStore.readAsync(), !key.isEmpty else {
                    throw AppError.message("请先在 AI 设置中保存密钥。")
                }
                guard self.generation == requestGeneration, !Task.isCancelled else { return }
                self.stateLabel.stringValue = "正在翻译并整理表达…可点击取消。"
                self.popup.refresh()
                let requestStarted = ProcessInfo.processInfo.systemUptime
                let result = try await self.client.analyze(text: text, configuration: settings, key: key)
                guard self.generation == requestGeneration, !Task.isCancelled else { return }
                self.currentAnalysis = result
                self.lastCompleted = (text, settings.endpoint, settings.model, result)
                self.popup.display(result)
                let now = ProcessInfo.processInfo.systemUptime
                let totalSeconds = now - actionStarted
                let aiSeconds = now - requestStarted
                self.stateLabel.stringValue = "完成，共 \(String(format: "%.1f", totalSeconds)) 秒（AI \(String(format: "%.1f", aiSeconds)) 秒）。"
            } catch {
                guard self.generation == requestGeneration, !Task.isCancelled else { return }
                self.stateLabel.stringValue = AppError.analysisStatus(for: error)
            }
            if self.generation == requestGeneration { self.analysisTask = nil; self.popup.refresh() }
        }
    }

    private func invalidate() {
        let hadPendingWork = analysisTask != nil || copyFallbackTask != nil || popup?.hasPendingCapture == true
        monitor.cancelPendingTrigger()
        generation += 1
        capturePermit?.cancel()
        capturePermit = nil
        copyFallbackTask?.cancel()
        copyFallbackTask = nil
        popup?.invalidateCapture()
        analysisTask?.cancel()
        analysisTask = nil
        if hadPendingWork {
            stateLabel.stringValue = "已取消，可点击重试。"
            popup.refresh()
        }
    }

    @objc private func cancel() { invalidate(); stateLabel.stringValue = "已取消，可点击重试。"; popup.refresh() }
    func windowWillClose(_ notification: Notification) {
        if notification.object as? NSWindow === settingsWindow { keyField.stringValue = "" }
    }

    @objc private func saveFavorite() {
        defer { popup.refresh() }
        guard let result = currentAnalysis else { stateLabel.stringValue = "分析完成后才能收藏。"; return }
        do {
            try notebook.save(source: currentSource, analysis: result)
            refreshNotebook()
            stateLabel.stringValue = "已收藏到本机。"
        }
        catch { stateLabel.stringValue = error.localizedDescription }
    }

    private func refreshNotebook() {
        let selectedID = notebookPicker.selectedItem?.representedObject as? UUID
        notebookPicker.removeAllItems()
        let formatter = DateFormatter()
        formatter.dateStyle = .short
        formatter.timeStyle = .short
        for entry in notebook.entries {
            let item = NotebookMenuSelection.item(for: entry, title: "\(formatter.string(from: entry.createdAt)) · \(entry.source.prefix(55).replacingOccurrences(of: "\n", with: " "))")
            notebookPicker.menu!.addItem(item)
        }
        if let selectedID, let item = notebookPicker.itemArray.first(where: { $0.representedObject as? UUID == selectedID }) {
            notebookPicker.select(item)
        } else if !notebook.entries.isEmpty { notebookPicker.selectItem(at: 0) }
        notebookState.stringValue = notebook.loadError ?? "共 \(notebook.entries.count) 条，仅保存在本机。"
        selectFavorite()
    }

    @objc private func reloadNotebook() {
        notebook.reload()
        refreshNotebook()
    }

    @objc private func selectFavorite() {
        let entry = NotebookMenuSelection.entry(for: notebookPicker.selectedItem, in: notebook.entries)
        notebookDeleteButton.isEnabled = entry != nil && notebook.loadError == nil
        guard let entry else {
            notebookView.string = notebook.loadError == nil
                ? "尚无收藏。"
                : "收藏暂时无法读取，原文件已保留。请先备份文件，再检查上方的错误提示。"
            return
        }
        notebookView.string = "原文\n\(entry.source)\n\n\(entry.analysis.displayText)"
    }

    @objc private func deleteFavorite() {
        guard let entry = NotebookMenuSelection.entry(for: notebookPicker.selectedItem, in: notebook.entries) else { return }
        do { try notebook.delete(id: entry.id); refreshNotebook() }
        catch { notebookState.stringValue = error.localizedDescription }
    }

    private func refreshDiagnostics() {
        onboardingState.stringValue = "当前进程状态 · 辅助功能：\(AXIsProcessTrusted() ? "已授权" : "未授权")；输入监听访问：\(monitor.hasListenAccess ? "已允许" : "未允许")\n监听创建：\(monitor.isCreated ? "成功" : "未创建")；监听启用：\(monitor.isEnabled ? "是" : "否")。授权后可点击“重新启动监听”再核对。"
        diagnosticsState.stringValue = "\(selectionHotKey.status)\n辅助功能：\(AXIsProcessTrusted() ? "已授权" : "未授权")\n当前进程输入监听访问：\(monitor.hasListenAccess ? "已允许" : "未允许")；监听创建：\(monitor.isCreated ? "成功" : "未创建")；启用：\(monitor.isEnabled ? "是" : "否")\n第 \(monitor.startCount) 次启动（计数已重置） · 原始手势：\(monitor.rawGestures)  压力：\(monitor.pressureEvents)  stage 2：\(monitor.stage2Events)  触发：\(monitor.triggers)\n停用次数：超时 \(monitor.timeoutDisables) / 系统或用户 \(monitor.userInputDisables)\n最近停用：\(monitor.lastDisabledReason)\n最近选区：\(lastCapture)"
    }
    @objc private func authorize() {
        _ = AXIsProcessTrustedWithOptions([kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary)
        refreshDiagnostics()
    }
    @objc private func authorizeInput() {
        _ = CGRequestListenEventAccess()
        refreshDiagnostics()
    }

    @objc private func restartMonitor() { monitor.start(); refreshDiagnostics() }
    @objc private func refreshTargets() {
        let previous = diagnosticTarget.selectedItem?.representedObject as? SelectionCommandIdentity
        diagnosticTarget.removeAllItems()
        for app in NSWorkspace.shared.runningApplications.filter({ $0.activationPolicy == .regular && $0.processIdentifier != ProcessInfo.processInfo.processIdentifier }).sorted(by: { ($0.localizedName ?? "") < ($1.localizedName ?? "") }) {
            diagnosticTarget.addItem(withTitle: app.localizedName ?? "未知应用")
            diagnosticTarget.lastItem!.representedObject = SelectionCommandIdentity(pid: app.processIdentifier, launchDate: app.launchDate)
        }
        if let previous, let item = diagnosticTarget.itemArray.first(where: {
            ($0.representedObject as? SelectionCommandIdentity) == previous
        }) { diagnosticTarget.select(item) }
    }
    @objc private func readTarget() {
        guard let identity = diagnosticTarget.selectedItem?.representedObject as? SelectionCommandIdentity,
              let app = NSRunningApplication(processIdentifier: identity.pid), !app.isTerminated,
              identity.matches(pid: app.processIdentifier, launchDate: app.launchDate) else {
            showSelectionCommandError(message: "诊断目标已退出或改变。请刷新应用列表，重新选择目标后读取选区。")
            return
        }
        capture(app: app, automaticallyAnalyze: false)
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag { showResult() }
        return false
    }

    func applicationDidBecomeActive(_ notification: Notification) { refreshDiagnostics() }
    func applicationWillTerminate(_ notification: Notification) { invalidate(); diagnosticTimer?.invalidate(); monitor.stop() }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
}

let app = NSApplication.shared
let controller = AppController()
app.delegate = controller
app.run()
