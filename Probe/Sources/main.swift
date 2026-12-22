import SwiftUI
import AppKit
import ApplicationServices
import UniformTypeIdentifiers

/// Own the native result, settings, and notebook windows for one menu-bar app.
final class AppController: NSObject, NSApplicationDelegate, NSWindowDelegate, NSMenuDelegate, NSMenuItemValidation {
    private var statusItem: NSStatusItem!
    private let monitor = ForceClickMonitor()
    private let readerQueue = DispatchQueue(label: "com.selectenglish.selection")
    private let client = AnalysisClient()
    private let speech = SpeechPlayback()
    private enum SpeechTarget { case source, review }
    private var speechTarget = SpeechTarget.source
    // Read the initial disk snapshot on first notebook use, then retain it across closes.
    private var loadedNotebook: NotebookStore?
    private var notebook: NotebookStore {
        if let loadedNotebook { return loadedNotebook }
        let store = NotebookStore.applicationStore()
        loadedNotebook = store
        return store
    }
    private var deleteAlert: NSAlert?
    private var popup: ResultPopup!
    private var popupAnchor: CGPoint?
    // Passive lifecycle and menu checks must never construct auxiliary windows.
    private lazy var homeStatus = HomeView.Status()
    private var homeWindow: NSWindow?
    private var settingsWindow: NSWindow?
    private var notebookWindow: NSWindow?
    private var diagnosticsWindow: NSWindow?
    private var onboardingWindow: NSWindow?
    private lazy var onboardingState = NSTextField(wrappingLabelWithString: "")
    private var sourceView: NSTextView { popup.sourceView }
    private var resultView: NSTextView { popup.resultView }
    private var stateLabel: NSTextField { popup.stateLabel }
    private var sourceLabel: NSTextField { popup.sourceLabel }
    private lazy var endpointField = NSTextField()
    private lazy var modelField = NSTextField()
    private lazy var keyField = NSSecureTextField()
    private lazy var settingsState = NSTextField(wrappingLabelWithString: "")
    private lazy var notebookBrowser = NotebookBrowser()
    private lazy var notebookSearch = NSSearchField()
    private lazy var notebookOrder = NSPopUpButton(frame: .zero, pullsDown: false)
    private let notebookSearcher = NotebookSearchCoordinator()
    private let notebookImporter = NotebookImportCoordinator()
    private lazy var notebookImportButton = NSButton(title: "导入 JSON…", target: nil, action: nil)
    private var notebookImportMessage: String?
    /// Actions use this published snapshot, never a newer query than the displayed list.
    private var visibleNotebookEntries: [SavedAnalysis] = []
    // Includes minimized and application-hidden windows, until windowWillClose.
    private var notebookIsOpen = false
    private var notebookSearchPending = false
    private var visibleEntriesHaveCards = false
    private var preferredNotebookID: UUID?
    private lazy var notebookView = NSTextView()
    private lazy var notebookState = NSTextField(wrappingLabelWithString: "")
    private lazy var notebookDeleteButton = NSButton(title: "删除选中收藏", target: nil, action: nil)
    private lazy var notebookReviewButton = NSButton(title: "复习搜索结果", target: nil, action: nil)
    private lazy var notebookReviewMode = NSPopUpButton(frame: .zero, pullsDown: false)
    private lazy var notebookReviewDirection = NSPopUpButton(frame: .zero, pullsDown: false)
    private lazy var notebookReviewSize = NSPopUpButton(frame: .zero, pullsDown: false)
    private lazy var notebookExportButton = NSPopUpButton(frame: .zero, pullsDown: true)
    private let exportQueue = DispatchQueue(label: "com.selectenglish.notebook-export", qos: .utility)
    /// Main-thread state covers the save panel and its pending background write.
    private var exportInProgress = false
    private var notebookExportMessage: String?
    private var reviewExportPanel: NSSavePanel?
    private var notebookExportPanel: NSSavePanel?
    private var reviewExportMessage: String?
    private var reviewDraftAlert: NSAlert?
    private var reviewDraftEditor: NSTextView?
    private var reviewDraftMessage: String?
    private var reviewWindow: NSWindow?
    /// A practice round keeps its starting snapshot until close or an explicit new round.
    private var reviewSession: NotebookReviewSession?
    private lazy var reviewState = NSTextField(wrappingLabelWithString: "")
    private lazy var reviewView = NSTextView()
    private lazy var reviewPreviousButton = NSButton(title: "上一条", target: nil, action: nil)
    private lazy var reviewRevealButton = NSButton(title: "揭晓答案", target: nil, action: nil)
    private lazy var reviewNextButton = NSButton(title: "下一条", target: nil, action: nil)
    private lazy var reviewUnrevealedButton = NSButton(title: "首张未揭晓", target: nil, action: nil)
    private lazy var reviewMarkButton = NSButton(title: "加入重练", target: nil, action: nil)
    private lazy var reviewMarkedButton = NSButton(title: "仅重练标记", target: nil, action: nil)
    private lazy var reviewRoundActions = NSPopUpButton(frame: .zero, pullsDown: true)
    private lazy var reviewSpeechButton = NSButton(title: "朗读英文", target: nil, action: nil)
    private lazy var reviewSlowSpeech = NSButton(checkboxWithTitle: "慢速", target: nil, action: nil)
    private lazy var reviewSpeechStatus = NSTextField(wrappingLabelWithString: "")
    private lazy var diagnosticsState = NSTextField(wrappingLabelWithString: "")
    private lazy var diagnosticTarget = NSPopUpButton(frame: .zero, pullsDown: false)
    private let diagnosticPolling = DiagnosticPolling()
    private var lastCapture = "尚未读取选区"
    private var currentSource = "" {
        didSet { speech.stop(); refreshSpeech() }
    }
    private var currentAnalysis: Analysis? { didSet { refreshFavoriteButton() } }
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
    private var appCopyItem: NSMenuItem?
    private let copyAppKey = "selection.copyExcludedApplicationIDs"
    private var copyPolicy: CopyFallbackPolicy {
        CopyFallbackPolicy(browsersEnabled: UserDefaults.standard.object(forKey: "selection.browserCopyFallback") as? Bool ?? true,
                           excludedIDs: Set(UserDefaults.standard.stringArray(forKey: copyAppKey) ?? []))
    }
    private var hotKeyStatusItem: NSMenuItem?
    private lazy var browserCopyToggle = NSButton(checkboxWithTitle: "允许浏览器复制取词（网页和 PDF，辅助功能读取失败时）", target: nil, action: nil)

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        makeMenu()
        makeResultWindow()
        monitor.onTrigger = { [weak self] app, point, timestamp in self?.capture(app: app, automaticallyAnalyze: true, anchor: point, triggerTimestamp: timestamp) }
        monitor.onStatusChange = { [weak self] in self?.refreshDiagnostics(); self?.refreshHomeStatus() }
        monitor.start()
        selectionHotKey.start { [weak self] in self?.translateForegroundSelection() }
        hotKeyStatusItem?.title = selectionHotKey.status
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
        appMenu.insertItem(withTitle: "主页", action: #selector(showHome), keyEquivalent: "1", at: 0).target = self
        appMenu.delegate = self
        root.submenu = appMenu
        let fileRoot = NSMenuItem()
        let fileMenu = NSMenu(title: "文件")
        let closeWindowItem = fileMenu.addItem(withTitle: "关闭窗口", action: #selector(closeManagedWindow), keyEquivalent: "w")
        closeWindowItem.keyEquivalentModifierMask = [.command]
        closeWindowItem.target = self
        fileRoot.submenu = fileMenu
        mainMenu.addItem(fileRoot)
        let editRoot = NSMenuItem()
        let editMenu = NSMenu(title: "编辑")
        editMenu.addItem(withTitle: "剪切", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        editMenu.addItem(withTitle: "复制", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        editMenu.addItem(withTitle: "粘贴", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        editMenu.addItem(withTitle: "全选", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        editMenu.addItem(.separator())
        let findFavorites = editMenu.addItem(withTitle: "搜索收藏", action: #selector(focusNotebookSearch), keyEquivalent: "f")
        findFavorites.keyEquivalentModifierMask = [.command]
        findFavorites.target = self
        editRoot.submenu = editMenu
        mainMenu.addItem(editRoot)
        NSApp.mainMenu = mainMenu
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.button?.title = "译"
        statusItem.button?.toolTip = "SelectEnglish"
        let menu = NSMenu()
        menu.delegate = self
        for (title, action) in [("主页", #selector(showHome)), ("翻译当前选区（PDF 推荐）", #selector(translateMenuSelection)), ("显示翻译", #selector(showResult)), ("AI 设置…", #selector(showSettings)),
                                ("我的收藏…", #selector(showNotebook)), ("触发与选区状态…", #selector(showDiagnostics)),
                                ("使用帮助与隐私…", #selector(showOnboarding))] {
            let item = menu.addItem(withTitle: title, action: action, keyEquivalent: "")
            item.target = self
        }
        let copyItem = NSMenuItem(title: "当前应用自动复制取词", action: #selector(toggleApplicationCopy), keyEquivalent: "")
        copyItem.target = self
        menu.insertItem(copyItem, at: 2)
        appCopyItem = copyItem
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
        popup.onSpeech = { [weak self] in self?.toggleSpeech() }
        popup.onSlowSpeechChange = { [weak self] isSlow in self?.speech.setRate(isSlow ? .slow : .normal) }
        speech.onChange = { [weak self] in self?.refreshSpeech() }
        refreshSpeech()
    }

    private func refreshSpeech() {
        popup?.updateSpeech(canPlay: SpeechPlayback.canPlay(currentSource),
                            isSpeaking: speechTarget == .source && speech.isSpeaking,
                            status: speechTarget == .source ? speech.status : "", isSlow: speech.rate == .slow)
        refreshReviewSpeech()
    }

    private func toggleSpeech() {
        if speechTarget == .source && speech.isSpeaking { speech.stop() }
        else { speech.stop(); speechTarget = .source; speech.play(currentSource) }
    }

    private func makeSettingsWindow() {
        let (window, stack) = window(title: "SelectEnglish · AI 设置", width: 720, height: 540)
        settingsWindow = window
        window.delegate = self
        stack.addArrangedSubview(NSTextField(wrappingLabelWithString: "保存配置后，重按、菜单翻译和快捷键会自动分析读到的文字，包括可能不完整的网页或 PDF 选区。未配置时只显示原文。密钥以明文保存在本机用户私有文件中，仅当前用户可读写。旧版升级后需重新输入一次；同一服务留空可保留本地密钥，更换服务域名需输入新密钥。"))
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
        stack.addArrangedSubview(NSTextField(wrappingLabelWithString: "重按、菜单翻译或 ⌃⌥⌘T 读取浏览器选区失败时，可向原浏览器发送 ⌘C，临时复制并尝试恢复剪贴板。已配置 AI 时复制结果会自动发送，并发复制可能误发无关文字。不监听全局键盘；剪贴板管理器可能记录文本。手动诊断不会复制。"))
        stack.addArrangedSubview(settingsState)
        stack.addArrangedSubview(buttons([("保存设置", #selector(saveSettings)), ("删除已保存密钥", #selector(deleteKey))]))
        finishLayout(stack)
    }

    private func makeNotebookWindow() {
        let (window, stack) = window(title: "SelectEnglish · 我的收藏", width: 1020, height: 700)
        window.contentMinSize = NSSize(width: 800, height: 540)
        notebookWindow = window
        window.delegate = self
        notebookSearch.placeholderString = "搜索原文、释义或表达"
        notebookSearch.setAccessibilityLabel("搜索收藏内容")
        notebookSearch.sendsWholeSearchString = false
        notebookSearch.sendsSearchStringImmediately = true
        notebookSearch.target = self
        notebookSearch.action = #selector(searchFavorites)
        let searchRow = NSStackView()
        searchRow.orientation = .horizontal
        searchRow.spacing = 10
        notebookSearch.setContentHuggingPriority(.defaultLow, for: .horizontal)
        let title = NSTextField(labelWithString: "我的收藏")
        title.font = .systemFont(ofSize: 20, weight: .bold)
        searchRow.addArrangedSubview(title)
        searchRow.addArrangedSubview(notebookSearch)
        notebookOrder.addItems(withTitles: NotebookSearch.Order.allCases.map(\.title))
        notebookOrder.setAccessibilityLabel("收藏显示顺序")
        notebookOrder.toolTip = "只改变显示、导出和新复习回合的顺序，不改写收藏库。相同时间保留原顺序。"
        notebookOrder.target = self
        notebookOrder.action = #selector(searchFavorites)
        searchRow.addArrangedSubview(notebookOrder)
        stack.addArrangedSubview(searchRow)
        notebookBrowser.onSelection = { [weak self] in self?.selectFavorite() }
        let list = notebookBrowser.makeList()
        let detail = scroll(notebookView, height: 260)
        detail.borderType = .bezelBorder
        notebookView.textContainerInset = NSSize(width: 18, height: 18)
        notebookView.setAccessibilityLabel("选中收藏的原文与解析")
        let panes = NSStackView(views: [list, detail])
        panes.orientation = .horizontal
        panes.alignment = .top
        panes.spacing = 14
        stack.addArrangedSubview(panes)
        NSLayoutConstraint.activate([
            list.widthAnchor.constraint(equalTo: panes.widthAnchor, multiplier: 0.34),
            list.heightAnchor.constraint(equalTo: panes.heightAnchor),
            detail.heightAnchor.constraint(equalTo: panes.heightAnchor)
        ])
        notebookState.font = .systemFont(ofSize: 12)
        stack.addArrangedSubview(notebookState)
        notebookDeleteButton.target = self
        notebookDeleteButton.action = #selector(deleteFavorite)
        notebookDeleteButton.isEnabled = false
        let actions = buttons([("重新读取收藏", #selector(reloadNotebook))])
        let studyActions = NSStackView()
        studyActions.spacing = 10
        notebookReviewMode.addItems(withTitles: NotebookReviewSession.Mode.allCases.map(\.title))
        notebookReviewMode.setAccessibilityLabel("收藏复习方式")
        notebookReviewMode.target = self
        notebookReviewMode.action = #selector(changeReviewOptions)
        studyActions.addArrangedSubview(notebookReviewMode)
        notebookReviewDirection.addItems(withTitles: NotebookReviewSession.Direction.allCases.map(\.title))
        notebookReviewDirection.setAccessibilityLabel("收藏复习方向")
        notebookReviewDirection.target = self
        notebookReviewDirection.action = #selector(changeReviewOptions)
        studyActions.addArrangedSubview(notebookReviewDirection)
        notebookReviewSize.addItems(withTitles: NotebookReviewSession.RoundSize.allCases.map(\.title))
        notebookReviewSize.setAccessibilityLabel("新复习回合的卡片数量上限")
        notebookReviewSize.toolTip = "只影响新回合：从所选收藏的首张可用卡片起取后续卡片，不循环到前面。"
        notebookReviewSize.target = self
        notebookReviewSize.action = #selector(changeReviewOptions)
        studyActions.addArrangedSubview(notebookReviewSize)
        notebookReviewButton.target = self
        notebookReviewButton.action = #selector(startReview)
        notebookReviewButton.isEnabled = false
        studyActions.addArrangedSubview(NSView())
        notebookReviewButton.bezelColor = .controlAccentColor
        studyActions.addArrangedSubview(notebookReviewButton)
        stack.addArrangedSubview(studyActions)
        notebookExportButton.addItems(withTitles: ["导出搜索结果", "学习文本（TXT）…", "原生备份（JSON）…", "问答卡（CSV）…"])
        notebookExportButton.setAccessibilityLabel("导出当前收藏结果的格式")
        notebookExportButton.menu?.autoenablesItems = false
        notebookExportButton.item(at: 0)?.isEnabled = false
        notebookExportButton.item(at: 1)?.target = self
        notebookExportButton.item(at: 1)?.action = #selector(exportFavorites)
        notebookExportButton.item(at: 2)?.target = self
        notebookExportButton.item(at: 2)?.action = #selector(backupFavorites)
        notebookExportButton.item(at: 3)?.target = self
        notebookExportButton.item(at: 3)?.action = #selector(exportReviewCards)
        notebookExportButton.isEnabled = false
        actions.addArrangedSubview(notebookExportButton)
        notebookImportButton.target = self
        notebookImportButton.action = #selector(importFavorites)
        notebookImportButton.isEnabled = false
        actions.addArrangedSubview(notebookImportButton)
        actions.addArrangedSubview(NSView())
        notebookDeleteButton.contentTintColor = .systemRed
        actions.addArrangedSubview(notebookDeleteButton)
        stack.addArrangedSubview(actions)
        finishLayout(stack)
    }

    private func makeDiagnosticsWindow() {
        let (window, stack) = window(title: "SelectEnglish · 触发与选区状态", width: 740, height: 440)
        diagnosticsWindow = window
        window.delegate = self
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
        window.delegate = self
        window.minSize = NSSize(width: 700, height: 620)
        let title = NSTextField(labelWithString: "从选中的英文开始")
        title.font = .systemFont(ofSize: 22, weight: .semibold)
        stack.addArrangedSubview(title)
        let help = NSTextView()
        let helpScroll = scroll(help, height: 340)
        help.string = """
        1. 先了解会发送什么
        配置 AI 后，在其他应用选中英文并重按或使用翻译选区命令，读取成功后会自动分析，包括可能不完整的网页或 PDF 选区。读取失败时默认尝试 ⌘C 并恢复剪贴板。复制结果也会发送给 AI。请先选中文字，避免误发整行或同时复制的内容。未配置时只显示原文。请勿选择密码、个人隐私或不宜交给该服务的内容。

        2. 配置你自己的 AI 服务
        在“AI 设置”填写完整接口地址、模型和密钥。服务可能收费；数据保留和使用方式由该服务的政策决定。应用不会替你创建服务账户。

        3. 按需授权，再测试选区
        “辅助功能”用于读取目标应用的选中文字；“输入监听”用于观察鼠标和触控板手势，不监听键盘。点击下面的授权按钮，按系统提示在“隐私与安全性”中允许，然后重新启动监听。权限已允许也不代表当前监听已创建或正在启用，请核对下方状态。
        重按需要支持用力点按的触控板。PDF 可选中文字后按 Control + Option + Command + T（⌃⌥⌘T），或点菜单栏“译”→“翻译当前选区”，避免再次点击 PDF 清空选区。快捷键冲突会显示在触发状态中。可在菜单栏“译”取消勾选当前应用的自动复制取词，常用浏览器在“AI 设置”中关闭。“触发与选区状态”可手动读取指定应用，手动读取不会自动发送 AI。

        4. 用收藏做回忆练习
        “我的收藏”可搜索原文、释义和表达，并选择保存顺序或时间顺序。收藏窗口中按 Command + F（⌘F）可选中搜索内容。点击“复习搜索结果”，按整句、生词或表达练习；也可先看已有释义，揭晓后再看英文。只使用已经保存的内容，不调用 AI，也不判断答对或掌握程度。释义本身可能包含英文，不会自动删改。
        10／20 张短回合从所选收藏的首张可用卡片起取后续卡片；所选收藏无可用卡片时从首张可用卡片开始，不循环补齐。先回忆再揭晓，可为当前卡片加入重练标记、仅练标记或跳到首张未揭晓卡片。“本轮操作”可保持顺序或打乱重开。揭晓数量只记录本轮实际揭晓过的卡片；关闭练习清除本轮状态，不保存成绩或复习计划。

        可在“本轮操作 → 写下回忆草稿…”先写自己的回忆，再点击“保留草稿”手动对照。草稿只留当前回合内存，不判分，不写入收藏、导出或朗读，也不发送给 AI。取消不改原草稿；清空文字后保留可删除本张草稿。换卡保留各卡片草稿，关闭、重开、打乱或仅练标记会清空。

        5. 明确选择导出与导入
        收藏窗口的“导出搜索结果”只包含当时显示的记录；筛选后的备份不是全部收藏。TXT 便于阅读，CSV 是包含完整答案的问答卡，原生 JSON 才用于收藏备份。收藏窗口 CSV 包含所选模式和方向的全部可用卡片；练习窗口“本轮操作 → 导出当前回合 CSV…”只保留该固定回合的卡片和顺序，包含隐藏答案但不改变正在练习的状态。JSON／CSV 单文件最多 50 MiB，过大时请减少卡片或分批筛选。
        “导入 JSON…”会先预览数量，确认后只追加新记录；同一记录有内容冲突时整批拒绝，不自动覆盖收藏。导入与导出都不会调用 AI，也不自动上传。副本包含学习内容，请自行保管；删除应用内收藏不会删除副本。保存位置须在应用数据目录之外。

        6. 按需朗读英文
        翻译弹窗的“朗读原文”和练习中的“朗读英文”只把当前选文或当前卡片英文交给系统语音组件，不调用配置的 AI 接口。反向练习须先揭晓当前答案。需要已安装的 Alex；应用不自动下载或改用其他语音。可选正常或慢速，切换会停止当前朗读，需要再次点击播放，不自动重播。系统组件的数据处理以系统设置和政策为准。
        从菜单栏“译 → 主页”可以查看本地例句和取词状态。主页、设置、收藏、诊断、帮助或练习窗口获得键盘焦点时，可按 Command + W（⌘W）关闭；有文件选择或确认面板时使用面板自己的取消按钮。翻译浮窗获得键盘焦点时可按 Esc，也可点击关闭按钮。

        本机保存与隐私
        密钥以明文保存在 ~/Library/Application Support/SelectEnglish/Private/api-key，仅当前用户可读写；这不是加密保险箱。可在“AI 设置”删除密钥。点击“收藏”或在“我的收藏”确认 JSON 导入时，才会把相应原文和分析保存到本机收藏夹；可在“我的收藏”删除。应用不会把收藏自动上传到自己的服务器。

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
                                         ("进入主页", #selector(enterHome))]))
        finishLayout(stack)
    }

    @objc private func showOnboarding() {
        if onboardingWindow == nil { makeOnboardingWindow() }
        guard let onboardingWindow else { return }
        UserDefaults.standard.set(true, forKey: OnboardingPolicy.seenKey)
        show(onboardingWindow)
        updateDiagnosticPolling()
    }

    @objc private func enterHome() {
        onboardingWindow?.performClose(nil)
        showHome()
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        guard let item = appCopyItem, item.menu === menu else { return }
        item.representedObject = nil
        item.isHidden = true
        guard let app = externalForegroundApplication(), let id = app.bundleIdentifier, !id.isEmpty,
              !BrowserCopySource.supportedBrowsers.contains(id) else { return }
        let name = app.localizedName ?? id
        item.title = "「\(name)」自动复制取词"
        item.state = copyPolicy.allows(id) ? .on : .off
        item.representedObject = app
        item.isHidden = false
    }

    @objc private func toggleApplicationCopy() {
        guard let app = appCopyItem?.representedObject as? NSRunningApplication, !app.isTerminated,
              let id = app.bundleIdentifier, !id.isEmpty, !BrowserCopySource.supportedBrowsers.contains(id),
              externalForegroundApplication()?.processIdentifier == app.processIdentifier else { return }
        var ids = copyPolicy.excludedIDs
        if ids.remove(id) == nil { ids.insert(id) }
        invalidate()
        UserDefaults.standard.set(ids.sorted(), forKey: copyAppKey)
    }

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

    private func showSelectionCommandError(diagnostic: Bool = false, message: String = "请先在浏览器或其他应用选中文字，再按 ⌃⌥⌘T 或打开菜单栏“译”翻译选区。") {
        invalidate()
        // A failed command must not leave an older snapshot available as the current selection.
        currentSource = ""
        currentAnalysis = nil
        sourceLabel.stringValue = "SelectEnglish"
        sourceView.string = ""
        resultView.string = ""
        stateLabel.stringValue = message
        popup.hideForCapture()
        lastCapture = message
        refreshDiagnostics()
        if diagnostic { showResult() }
    }

    @objc private func showResult() { popup.show(at: popupAnchor ?? NSEvent.mouseLocation) }
    @objc private func setBrowserCopyOption() {
        invalidate()
        UserDefaults.standard.set(browserCopyToggle.state == .on, forKey: "selection.browserCopyFallback")
    }

    @objc private func showSettings() {
        if settingsWindow == nil { makeSettingsWindow() }
        guard let settingsWindow else { return }
        // Repeated presentation must not replace an open settings draft.
        if !settingsWindow.isVisible && !settingsWindow.isMiniaturized {
            browserCopyToggle.state = copyPolicy.browsersEnabled ? .on : .off
            endpointField.stringValue = UserDefaults.standard.string(forKey: "ai.endpoint") ?? ""
            modelField.stringValue = UserDefaults.standard.string(forKey: "ai.model") ?? ""
            keyField.stringValue = ""
            settingsState.stringValue = "密钥保存在本机私有文件。从旧版升级请重新输入一次；留空可保留本地已有密钥。"
        }
        show(settingsWindow)
    }
    private var closeCommandWindow: NSWindow? {
        guard let current = NSApp.keyWindow,
              current.attachedSheet == nil, current.sheetParent == nil else { return nil }
        let managed: [NSWindow?] = [homeWindow, settingsWindow, notebookWindow, diagnosticsWindow, onboardingWindow, reviewWindow]
        return managed.compactMap { $0 }.first { $0 === current }
    }

    @objc private func closeManagedWindow() { closeCommandWindow?.performClose(nil) }

    func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        if menuItem.action == #selector(closeManagedWindow) { return closeCommandWindow != nil }
        if menuItem.action == #selector(focusNotebookSearch) {
            guard let notebookWindow else { return false }
            return NSApp.keyWindow === notebookWindow
        }
        return true
    }

    @objc private func focusNotebookSearch() {
        guard let notebookWindow, NSApp.keyWindow === notebookWindow,
              notebookWindow.makeFirstResponder(notebookSearch) else { return }
        notebookSearch.selectText(nil)
    }

    private func refreshHomeStatus() {
        guard let homeWindow, homeWindow.isVisible, !homeWindow.isMiniaturized else { return }
        let capture = HomeCaptureStatus(access: AXIsProcessTrusted(), input: monitor.hasListenAccess,
                                        pressure: monitor.isEnabled, shortcut: selectionHotKey.isRegistered)
        if homeStatus.capture != capture { homeStatus.capture = capture }
    }

    func windowDidBecomeKey(_ notification: Notification) {
        if let homeWindow, notification.object as? NSWindow === homeWindow { refreshHomeStatus() }
    }

    @objc private func showHome() {
        if homeWindow == nil {
            let home = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 800, height: 540),
                                styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false)
            home.contentMinSize = NSSize(width: 640, height: 520)
            home.contentMaxSize = NSSize(width: 1000, height: 650)
            home.title = "SelectEnglish · 主页"
            home.isReleasedWhenClosed = false
            home.delegate = self
            home.contentView = NSHostingView(rootView: HomeView(status: homeStatus) { [weak self] destination in
                switch destination {
                case .notebook: self?.showNotebook()
                case .result: self?.showResult()
                case .settings: self?.showSettings()
                case .diagnostics: self?.showDiagnostics()
                case .help: self?.showOnboarding()
                case .refresh: self?.refreshHomeStatus()
                }
            })
            home.center()
            homeWindow = home
        }
        if let homeWindow { show(homeWindow); refreshHomeStatus() }
    }

    @objc private func showNotebook() {
        if notebookWindow == nil { makeNotebookWindow() }
        guard let notebookWindow else { return }
        notebookIsOpen = true
        refreshNotebook()
        refreshFavoriteButton()
        show(notebookWindow)
    }
    @objc private func showDiagnostics() {
        if diagnosticsWindow == nil { makeDiagnosticsWindow() }
        guard let diagnosticsWindow else { return }
        refreshTargets()
        show(diagnosticsWindow)
        updateDiagnosticPolling()
    }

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
        let requestGeneration = generation
        let permit = SelectionCapturePermit()
        capturePermit = permit
        currentSource = ""
        currentAnalysis = nil
        sourceLabel.stringValue = "SelectEnglish"
        sourceView.string = ""
        resultView.string = ""
        stateLabel.stringValue = "正在读取 \(app.localizedName ?? "目标应用") 的选区…"
        let pid = app.processIdentifier
        let launchDate = app.launchDate
        let name = app.localizedName ?? "目标应用"
        let captureStarted = ProcessInfo.processInfo.systemUptime
        popup.hideForCapture()
        popup.beginCapture(generation: requestGeneration, startedAt: triggerTimestamp ?? captureStarted)
        readerQueue.async { [weak self] in
            guard permit.isValid else { return }
            let result = SelectionReader.read(pid: pid, launchDate: launchDate, permit: permit)
            guard permit.isValid else { return }
            // Copy setup uses separate window requests, each limited to 80 ms, after AX.
            let needsCopy = CopyFallbackPolicy.needsCopy(translation: automaticallyAnalyze, text: result.text,
                                                         secureField: result.secureField)
            let window = needsCopy ? CapturedSelectionWindow.capture(pid: pid) : nil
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
                if needsCopy && AXIsProcessTrusted() {
                    let source = BrowserCopySource(pid: pid, launchDate: launchDate, bundleID: app.bundleIdentifier ?? "",
                                                   policy: self.copyPolicy, window: window)
                    if source.isForegroundProcess {
                        self.copyAfterFailedAX(source: source, result: result, name: name,
                                               generation: requestGeneration, readSeconds: readSeconds)
                        return
                    }
                }
                self.finishCapture(result, name: name, generation: requestGeneration, readSeconds: readSeconds, automaticallyAnalyze: automaticallyAnalyze)

            }
        }
    }

    /// Keep capture pending until the copy transaction has finished or been cancelled.
    @MainActor private func copyAfterFailedAX(source: BrowserCopySource, result: SelectionReader.Result, name: String, generation requestGeneration: Int, readSeconds: TimeInterval) {
        guard let permit = capturePermit, permit.isValid else { return }
        copyFallbackTask = Task { @MainActor [weak self] in
            guard let self else { return }
            defer {
                if self.generation == requestGeneration && !source.isForegroundProcess {
                    self.copyFallbackTask = nil
                    self.invalidate()
                    self.stateLabel.stringValue = "已取消，请返回原应用重新选文并重按。"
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
                self.finishCapture(SelectionReader.Result(role: "复制取词", text: text, message: "已通过复制读取选区。"), name: name,
                    generation: requestGeneration, readSeconds: readSeconds, automaticallyAnalyze: true, origin: .clipboard)
            } catch {
                guard self.generation == requestGeneration, !Task.isCancelled else { return }
                self.copyFallbackTask = nil
                guard source.isForegroundProcess else { self.invalidate(); return }
                self.finishCapture(result, name: name, generation: requestGeneration, readSeconds: readSeconds,
                    automaticallyAnalyze: false, copyFailure: error is CancellationError
                        ? "来源或选区已改变，已取消复制。请重新选中后按 ⌃⌥⌘T。"
                        : "复制取词未完成：" + error.localizedDescription)
            }
        }
    }

    private func finishCapture(_ result: SelectionReader.Result, name: String, generation requestGeneration: Int,
                               readSeconds: TimeInterval, automaticallyAnalyze: Bool, copyFailure: String? = nil, origin: SelectionTextOrigin = .accessibility) {
        guard generation == requestGeneration, popup.completeCapture(generation: requestGeneration) else { return }
        let effectiveOrigin: SelectionTextOrigin = result.isScopedSelection ? .scopedAccessibility : origin
        lastCapture = "\(name) · \(result.role) · \(result.message)（AX读取 \(String(format: "%.2f", readSeconds)) 秒）" + (copyFailure ?? "")
        if result.text.isEmpty {
            stateLabel.stringValue = copyFailure ?? (result.secureField ? result.message : AXIsProcessTrusted()
                ? "未读到选文。请选中不超过 20,000 个 UTF-16 单元的文字后按 ⌃⌥⌘T。请确认目标应用允许 ⌘C 复制。"
                : "请从菜单栏“译”打开触发状态，授权辅助功能后重试。")
        } else {
            switch effectiveOrigin {
            case .accessibility: stateLabel.stringValue = "已读取选区。"
            case .scopedAccessibility: stateLabel.stringValue = "已读取容器选区，文字可能不完整。"
            case .clipboard: stateLabel.stringValue = "已通过复制读取文字。"
            }
        }
        currentSource = result.text
        sourceView.string = result.text
        sourceLabel.stringValue = "SelectEnglish · \(name)"
        refreshDiagnostics()
        let route = effectiveOrigin.presentation(requested: automaticallyAnalyze, text: result.text)
        guard copyFailure == nil, route != .silent else {
            statusItem.button?.toolTip = "未读到选文，可在“触发与选区状态”查看原因。"
            return
        }
        statusItem.button?.toolTip = "SelectEnglish"
        popup.setAnalysisAction(hasText: !result.text.isEmpty, preview: route == .preview)
        if route == .preview {
            stateLabel.stringValue = "长选区（\(result.text.utf16.count) 个 UTF-16 单元）尚未发送。核对后点“发送长文”。"
        }
        showResult()
        if route == .analyze { analyze(bypassReuse: false) }
    }

    /// Reuse only the last exact result. The explicit Retry action always bypasses reuse.
    private func analyze(bypassReuse: Bool) {
        defer { popup.refresh() }
        invalidate()
        currentAnalysis = nil
        resultView.string = ""
        guard !currentSource.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { stateLabel.stringValue = "请先在其他应用选中英文，再用力点按。"; return }
        guard currentSource.utf16.count <= SelectedTextLimit.maximumUTF16Units else { stateLabel.stringValue = "原文过长（长度上限 20,000），请缩短选区。"; return }
        let settings: AIConfiguration
        do { settings = try configuration() }
        catch { stateLabel.stringValue = "原文已读取；\(error.localizedDescription)"; return }
        popup.setAnalysisAction(hasText: true)
        if !bypassReuse, let previous = lastCompleted,
           settings.matchesPreviousRequest(source: currentSource, previousSource: previous.source,
                                           previousEndpoint: previous.endpoint, previousModel: previous.model) {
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
        speech.stop()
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
        guard let window = notification.object as? NSWindow else { return }
        if window === diagnosticsWindow || window === onboardingWindow {
            // A closing window may still report isVisible while this delegate call runs.
            updateDiagnosticPolling(excluding: window)
        }
        if window === settingsWindow { keyField.stringValue = "" }
        if window === notebookWindow {
            notebookIsOpen = false
            if let alert = deleteAlert {
                deleteAlert = nil
                window.endSheet(alert.window, returnCode: .cancel)
            }
            cancelNotebookExportPanel()
            let wasImporting = notebookImporter.isBusy
            notebookImporter.cancel()
            notebookImportMessage = nil
            if wasImporting, let sheet = window.attachedSheet { window.endSheet(sheet, returnCode: .cancel) }
            notebookSearcher.cancel()
            notebookSearchPending = false
            clearNotebookResults()
        }
        if window === reviewWindow {
            cancelReviewDraftEditor()
            reviewDraftMessage = nil
            cancelReviewExportPanel()
            stopReviewSpeech()
            reviewSession = nil
            refreshReviewSpeech()
            reviewView.string = ""
            reviewState.stringValue = ""
        }
    }

    private func refreshFavoriteButton() {
        // Passive popup updates never initiate a disk read.
        let saved = currentAnalysis.flatMap { try? loadedNotebook?.contains(source: currentSource, analysis: $0) }
        popup?.updateFavorite(hasResult: currentAnalysis != nil, saved: saved == true)
    }

    @objc private func saveFavorite() {
        defer { popup.refresh() }
        guard let result = currentAnalysis else { stateLabel.stringValue = "分析完成后才能收藏。"; return }
        do {
            let inserted = try notebook.save(source: currentSource, analysis: result)
            refreshFavoriteButton()
            if inserted && notebookIsOpen { refreshNotebook() }
            stateLabel.stringValue = inserted ? "已收藏到本机。" : "已收藏，无需重复保存。"
        }
        catch { stateLabel.stringValue = error.localizedDescription }
    }

    private func clearNotebookResults() {
        visibleNotebookEntries = []
        visibleEntriesHaveCards = false
        notebookBrowser.publish([], preferred: nil)
        notebookView.string = ""
    }

    private func refreshNotebook() {
        let entries = notebook.entries
        let query = notebookSearch.stringValue
        if entries.isEmpty || (query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && selectedNotebookOrder == .savedOrder) {
            notebookSearcher.cancel()
            publishNotebook(entries)
            return
        }
        notebookSearchPending = true
        clearNotebookResults()
        notebookView.string = notebookPendingMessage
        updateNotebookActions()
        updateNotebookSummary()
        notebookSearcher.search(in: entries, query: query, order: selectedNotebookOrder) { [weak self] results in
            self?.publishNotebook(results)
        }
    }

    private func publishNotebook(_ entries: [SavedAnalysis]) {
        notebookSearchPending = false
        visibleNotebookEntries = entries
        refreshCardAvailability()
        notebookBrowser.publish(entries, preferred: preferredNotebookID)
        selectFavorite()
        updateNotebookSummary()
    }

    private func updateNotebookActions() {
        let ready = !notebookSearchPending && notebook.loadError == nil
        let hasCards = ready && visibleEntriesHaveCards
        notebookReviewButton.isEnabled = hasCards
        notebookExportButton.item(at: 3)?.isEnabled = hasCards && !exportInProgress && !notebookImporter.isBusy
        notebookExportButton.isEnabled = ready && !visibleNotebookEntries.isEmpty && !exportInProgress && !notebookImporter.isBusy
        let canCancelImport = notebookImporter.phase == .preparing
        notebookImportButton.title = canCancelImport ? "取消导入" : "导入 JSON…"
        notebookImportButton.setAccessibilityLabel(notebookImportButton.title)
        notebookImportButton.toolTip = canCancelImport
            ? "取消本次导入。已开始的读取可能在后台结束，但不会再显示预览或提交。"
            : "选择原生 JSON 备份，预览数量后只追加新记录。"
        notebookImportButton.isEnabled = canCancelImport || (ready && !exportInProgress && !notebookImporter.isBusy)
        notebookDeleteButton.isEnabled = ready && selectedNotebookEntry != nil && !notebookImporter.isBusy
        if reviewWindow != nil {
            reviewRoundActions.item(at: 3)?.isEnabled = canExportReviewRound
            updateReviewDraftAction()
        }
    }

    private func updateNotebookSummary() {
        if let error = notebook.loadError { notebookState.stringValue = error; return }
        let summary: String
        if notebookSearchPending { summary = notebookPendingMessage }
        else {
            summary = "显示 \(visibleNotebookEntries.count) / 共 \(notebook.entries.count) 条，仅保存在本机。新回合：\(selectedReviewSize.title)。顺序：\(selectedNotebookOrder.title)。"
                + (!visibleEntriesHaveCards && !visibleNotebookEntries.isEmpty ? "当前模式和方向没有可用卡片，可切换模式或方向。" : "")
        }
        let importStatus: String
        switch notebookImporter.phase {
        case .choosing: importStatus = "请选择原生 JSON 备份；尚未修改收藏。"
        case .preparing: importStatus = "正在后台读取备份并准备导入预览；尚未修改收藏。"
        case .ready: importStatus = "请核对导入预览；确认前不会追加收藏。"
        case nil: importStatus = notebookImportMessage ?? ""
        }
        let notices = [notebookExportMessage ?? "", importStatus].filter { !$0.isEmpty }
        notebookState.stringValue = ([summary] + notices).joined(separator: "\n")
    }

    private var notebookPendingMessage: String {
        notebookSearch.stringValue.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? "正在本机整理收藏顺序…" : "正在本机搜索收藏…"
    }

    private var selectedNotebookOrder: NotebookSearch.Order {
        NotebookSearch.Order(rawValue: notebookOrder.indexOfSelectedItem) ?? .savedOrder
    }

    @objc private func searchFavorites() { refreshNotebook() }

    @objc private func reloadNotebook() {
        notebook.reload()
        refreshFavoriteButton()
        refreshNotebook()
    }

    private var selectedNotebookEntry: SavedAnalysis? {
        notebookBrowser.selected
    }

    @objc private func selectFavorite() {
        guard !notebookSearchPending else { return }
        let entry = selectedNotebookEntry
        updateNotebookActions()
        guard let entry else {
            notebookView.string = notebook.loadError == nil
                ? (notebook.entries.isEmpty ? "尚无收藏。" : "没有匹配的收藏。请更换关键词或清除搜索。")
                : "收藏暂时无法读取，原文件已保留。请先备份文件，再检查上方的错误提示。"
            return
        }
        preferredNotebookID = entry.id
        notebookView.textStorage?.setAttributedString(NotebookBrowser.detail(entry))
        notebookView.scrollToBeginningOfDocument(nil)
    }

    @objc private func deleteFavorite() {
        guard let notebookWindow, notebookWindow.isVisible, notebookWindow.attachedSheet == nil,
              deleteAlert == nil, !notebookImporter.isBusy, !notebookSearchPending,
              notebook.loadError == nil, let entry = selectedNotebookEntry else { return }
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = "删除这条收藏？"
        alert.informativeText = "删除后无法撤销。当前复习回合和草稿不受影响。\n\n" + String(entry.source.prefix(100))
        alert.addButton(withTitle: "取消").keyEquivalent = "\r"
        alert.addButton(withTitle: "删除").hasDestructiveAction = true
        deleteAlert = alert
        alert.beginSheetModal(for: notebookWindow) { [weak self, weak alert] response in
            guard let self, let alert, self.deleteAlert === alert else { return }
            self.deleteAlert = nil
            guard response == .alertSecondButtonReturn, self.notebookIsOpen,
                  notebookWindow.isVisible, !self.notebookSearchPending else { return }
            let neighbor = self.notebookBrowser.neighborID
            do {
                try self.notebook.delete(confirmed: entry, selectedID: self.selectedNotebookEntry?.id)
                self.preferredNotebookID = neighbor
                self.refreshFavoriteButton()
                self.refreshNotebook()
            } catch { self.notebookState.stringValue = error.localizedDescription }
        }
    }

    @objc private func startReview() {
        guard !notebookSearchPending else { return }
        if let error = notebook.loadError { notebookState.stringValue = error; return }
        guard let session = NotebookReviewSession(entries: visibleNotebookEntries,
            startingAt: selectedNotebookEntry?.id, mode: selectedReviewMode,
            direction: selectedReviewDirection, size: selectedReviewSize) else { return }
        cancelReviewDraftEditor()
        reviewDraftMessage = nil
        stopReviewSpeech()
        reviewSession = session
        if reviewWindow == nil { makeReviewWindow() }
        guard let reviewWindow else { return }
        refreshReview()
        show(reviewWindow)
    }

    private var selectedReviewMode: NotebookReviewSession.Mode {
        NotebookReviewSession.Mode(rawValue: notebookReviewMode.indexOfSelectedItem) ?? .sentences
    }

    private var selectedReviewDirection: NotebookReviewSession.Direction {
        NotebookReviewSession.Direction(rawValue: notebookReviewDirection.indexOfSelectedItem) ?? .englishToMeaning
    }

    private var selectedReviewSize: NotebookReviewSession.RoundSize {
        NotebookReviewSession.RoundSize(rawValue: notebookReviewSize.indexOfSelectedItem) ?? .all
    }

    // Eligibility depends only on the published snapshot, mode and direction.
    private func refreshCardAvailability() {
        visibleEntriesHaveCards = NotebookReviewSession.hasCards(in: visibleNotebookEntries,
            mode: selectedReviewMode, direction: selectedReviewDirection)
    }

    @objc private func changeReviewOptions() {
        refreshCardAvailability()
        updateNotebookActions()
        updateNotebookSummary()
    }

    @objc private func exportFavorites() { exportNotebook(format: .studyText) }
    @objc private func backupFavorites() { exportNotebook(format: .jsonBackup) }
    @objc private func exportReviewCards() {
        exportNotebook(format: .reviewCards(mode: selectedReviewMode, direction: selectedReviewDirection))
    }

    private func exportNotebook(format: NotebookExport.Format) {
        guard let notebookWindow, notebookWindow.isVisible, notebookWindow.attachedSheet == nil,
              !exportInProgress && !notebookImporter.isBusy && !notebookSearchPending else { return }
        if let error = notebook.loadError { notebookState.stringValue = error; return }
        let entries = visibleNotebookEntries
        guard !entries.isEmpty else { return }
        if case .reviewCards(let mode, let direction) = format,
           !NotebookReviewSession.hasCards(in: entries, mode: mode, direction: direction) {
            notebookState.stringValue = "当前模式和方向没有可导出的问答卡，请切换后重试。"
            return
        }
        let protectedDirectory = notebook.storageDirectory
        exportInProgress = true
        notebookExportMessage = "请选择导出文件位置；尚未写入文件。"
        updateNotebookActions()
        updateNotebookSummary()
        let panel = NSSavePanel()
        notebookExportPanel = panel
        panel.nameFieldStringValue = "SelectEnglish-favorites.\(format.fileExtension)"
        let scope = "当前显示 \(entries.count) / 共 \(notebook.entries.count) 条收藏。"
        switch format {
        case .studyText:
            panel.allowedContentTypes = [.plainText]
            panel.message = scope + "导出当前结果的原文和解析。文件包含学习内容，请自行保管。"
        case .jsonBackup:
            panel.allowedContentTypes = [.json]
            panel.message = scope + "JSON 保留原生收藏记录，只备份当前结果，单文件最多 50 MiB。清空搜索可备份全部；过大请筛选分批导出。不会自动恢复，请自行保管文件。"
        case .reviewCards(let mode, let direction):
            panel.allowedContentTypes = [.commaSeparatedText]
            panel.nameFieldStringValue = "SelectEnglish-cards.csv"
            panel.message = scope + "\(mode.title) · \(direction.title)：导出全部可用问答卡，包含完整答案，不受本轮张数、标记或揭晓状态影响。UTF-8 CSV 不是收藏备份，单文件最多 50 MiB。"
        }
        panel.canCreateDirectories = true
        panel.beginSheetModal(for: notebookWindow) { [weak self] response in
            guard let self, self.notebookExportPanel === panel else { return }
            self.notebookExportPanel = nil
            guard response == .OK, let destination = panel.url, notebookWindow.isVisible else {
                self.exportInProgress = false
                self.notebookExportMessage = "已取消导出。"
                self.updateNotebookActions()
                self.updateNotebookSummary()
                return
            }
            self.notebookExportMessage = "正在后台导出 \(entries.count) 条收藏…"
            self.updateNotebookSummary()
            self.exportQueue.async {
                let message: String
                do {
                    try NotebookExport.write(entries, to: destination, format: format, protectedDirectory: protectedDirectory)
                    if case .reviewCards = format {
                        message = "已导出所选模式和方向的全部可用问答卡，包含完整答案。副本不会随收藏删除。"
                    } else { message = "已\(format == .jsonBackup ? "备份" : "导出") \(entries.count) 条当前结果。副本不会随收藏删除。" }
                } catch {
                    message = (error as? AppError)?.localizedDescription ?? "导出失败，请检查保存位置的写入权限后重试。"
                }
                DispatchQueue.main.async { [weak self] in
                    guard let self else { return }
                    self.exportInProgress = false
                    self.notebookExportMessage = message
                    self.updateNotebookActions()
                    self.updateNotebookSummary()
                }
            }
        }
    }

    private func cancelNotebookExportPanel() {
        guard let panel = notebookExportPanel else { return }
        notebookExportPanel = nil
        exportInProgress = false
        if let notebookWindow, notebookWindow.attachedSheet === panel {
            notebookWindow.endSheet(panel, returnCode: .cancel)
        }
        notebookExportMessage = "已取消导出。"
        updateNotebookActions()
        updateNotebookSummary()
    }

    @objc private func importFavorites() {
        if notebookImporter.phase == .preparing {
            notebookImporter.cancel()
            notebookImportMessage = "已取消本次导入，未提交新记录。"
            updateNotebookActions()
            updateNotebookSummary()
            return
        }
        guard let notebookWindow, notebookWindow.isVisible, notebookWindow.attachedSheet == nil, !notebookSearchPending, !exportInProgress, !notebookImporter.isBusy else { return }
        if let error = notebook.loadError { notebookState.stringValue = error; return }
        let request = notebookImporter.begin()
        notebookImportMessage = nil
        updateNotebookActions()
        updateNotebookSummary()
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.canChooseFiles = true
        panel.message = "选择应用数据目录以外的原生 JSON 备份（最多 50 MiB）。先预览数量，确认后只追加，不覆盖现有收藏。导入不受当前搜索筛选限制。"
        panel.beginSheetModal(for: notebookWindow) { [weak self] response in
            guard let self, self.notebookImporter.isCurrent(request) else { return }
            guard response == .OK, let file = panel.url else {
                self.finishImport(request, message: "已取消导入。")
                return
            }
            self.notebookImporter.prepare(request, file: file, protectedDirectory: self.notebook.storageDirectory,
                                          existing: self.notebook.entries) { [weak self] result in
                guard let self, self.notebookImporter.isCurrent(request) else { return }
                guard self.notebookWindow?.isVisible == true else { self.finishImport(request, message: "已取消导入。"); return }
                switch result {
                case .failure(let error): self.finishImport(request, message: error.localizedDescription)
                case .success(let plan): self.previewImport(plan, request: request)
                }
            }
            self.updateNotebookActions()
            self.updateNotebookSummary()
        }
    }

    private func previewImport(_ plan: NotebookImport.Plan, request: NotebookImportRequest) {
        guard notebookImporter.isCurrent(request) else { return }
        guard let notebookWindow, notebookWindow.isVisible else { finishImport(request, message: "已取消导入。"); return }
        updateNotebookActions()
        do {
            if plan.additions.isEmpty {
                // The store checks load errors and the frozen base even for a no-op.
                _ = try notebook.applyImport(plan)
                finishImport(request, message: "无需追加：备份共 \(plan.totalCount) 条，已存在 \(plan.duplicateCount) 条。")
                return
            }
            if let error = notebook.loadError { throw AppError.message(error) }
            guard try plan.matchesExisting(notebook.entries) else { throw NotebookImport.Failure.stalePreview }
        } catch { finishImport(request, message: importFailureMessage(error)); return }
        updateNotebookSummary()
        let alert = NSAlert()
        alert.messageText = "确认追加收藏"
        alert.informativeText = "备份共 \(plan.totalCount) 条，将追加 \(plan.additions.count) 条，跳过完全相同的 \(plan.duplicateCount) 条。现有收藏保留，新增内容按备份顺序追加到末尾，不受当前搜索筛选限制。确认时若收藏已改变，将拒绝导入并要求重新预览。"
        alert.addButton(withTitle: "追加 \(plan.additions.count) 条")
        alert.addButton(withTitle: "取消")
        alert.beginSheetModal(for: notebookWindow) { [weak self] response in
            guard let self, self.notebookImporter.isCurrent(request) else { return }
            guard response == .alertFirstButtonReturn, self.notebookWindow?.isVisible == true else {
                self.finishImport(request, message: "已取消导入。")
                return
            }
            do {
                let count = try self.notebook.applyImport(plan)
                self.refreshFavoriteButton()
                self.finishImport(request, message: "已追加 \(count) 条，跳过完全相同的 \(plan.duplicateCount) 条。当前搜索可能隐藏新记录。")
                self.refreshNotebook()
            } catch { self.finishImport(request, message: self.importFailureMessage(error)) }
        }
    }

    private func importFailureMessage(_ error: Error) -> String {
        (error as? NotebookImport.Failure)?.localizedDescription
            ?? (error as? AppError)?.localizedDescription
            ?? "导入未完成，请检查收藏目录的写入权限并重新预览后重试。"
    }

    private func finishImport(_ request: NotebookImportRequest, message: String) {
        guard notebookImporter.isCurrent(request) else { return }
        notebookImporter.finish(request)
        notebookImportMessage = message
        updateNotebookActions()
        updateNotebookSummary()
    }

    private func makeReviewWindow() {
        let (window, stack) = window(title: "SelectEnglish · 收藏回忆练习", width: 760, height: 700)
        reviewWindow = window
        window.delegate = self
        stack.addArrangedSubview(reviewState)
        stack.addArrangedSubview(NSTextField(wrappingLabelWithString:
            "先回忆再揭晓；反向练习先看已有释义，揭晓后补充原词、原文与语境，仅供自查。释义内容不改写。本轮固定使用开始时的卡片与方向，不自动更新或记录成绩。短回合从所选收藏起取后续卡片，不循环补齐。揭晓后可加入或取消重练标记；仅重练标记或重开本轮都会清空揭晓记录、标记和草稿。重开可保持顺序或打乱顺序，只使用当前固定卡组。"))
        reviewView.setAccessibilityLabel("收藏回忆练习的当前卡片")
        stack.addArrangedSubview(scroll(reviewView, height: 360))
        let actions = NSStackView()
        actions.spacing = 10
        for (button, action) in [(reviewPreviousButton, #selector(previousReview)),
                                 (reviewRevealButton, #selector(revealReview)),
                                 (reviewNextButton, #selector(nextReview)),
                                 (reviewUnrevealedButton, #selector(jumpToUnrevealedReview))] {
            button.target = self
            button.action = action
            actions.addArrangedSubview(button)
        }
        reviewUnrevealedButton.setAccessibilityLabel("跳到本轮首张尚未揭晓的卡片")
        reviewUnrevealedButton.toolTip = "跳到本轮最早尚未揭晓的位置，不会自动揭晓或改变本轮范围。"
        reviewSpeechButton.target = self
        reviewSpeechButton.action = #selector(toggleReviewSpeech)
        reviewSpeechButton.toolTip = "仅朗读当前卡片的英文；反向回忆需先揭晓答案。使用已安装的 Alex。"
        actions.addArrangedSubview(reviewSpeechButton)
        reviewSlowSpeech.setAccessibilityLabel("慢速朗读")
        reviewSlowSpeech.toolTip = "与翻译弹窗共用语速；切换会停止当前朗读，需要再次点击播放。仅本次运行保留。"
        reviewSlowSpeech.target = self
        reviewSlowSpeech.action = #selector(changeReviewSpeechRate)
        actions.addArrangedSubview(reviewSlowSpeech)
        stack.addArrangedSubview(actions)
        reviewSpeechStatus.font = .systemFont(ofSize: 12)
        stack.addArrangedSubview(reviewSpeechStatus)
        let practiceActions = buttons([("结束本轮", #selector(endReview))])
        reviewMarkButton.target = self
        reviewMarkButton.action = #selector(toggleReviewMark)
        reviewMarkedButton.target = self
        reviewMarkedButton.action = #selector(startMarkedReview)
        practiceActions.insertArrangedSubview(reviewMarkButton, at: 0)
        practiceActions.insertArrangedSubview(reviewMarkedButton, at: 1)
        reviewRoundActions.addItems(withTitles: ["本轮操作", "保持顺序重开", "打乱顺序重开", "导出当前回合 CSV…", "写下回忆草稿…"])
        reviewRoundActions.menu?.autoenablesItems = false
        reviewRoundActions.item(at: 0)?.isEnabled = false
        reviewRoundActions.item(at: 1)?.target = self
        reviewRoundActions.item(at: 1)?.action = #selector(restartReview)
        reviewRoundActions.item(at: 2)?.target = self
        reviewRoundActions.item(at: 2)?.action = #selector(shuffleReview)
        reviewRoundActions.item(at: 3)?.target = self
        reviewRoundActions.item(at: 3)?.action = #selector(exportReviewRound)
        reviewRoundActions.item(at: 4)?.target = self
        reviewRoundActions.item(at: 4)?.action = #selector(editReviewDraft)
        reviewRoundActions.setAccessibilityLabel("当前固定卡组的重开、导出与回忆草稿")
        reviewRoundActions.toolTip = "重开清空本轮状态；导出只保存固定卡组完整问答。回忆草稿仅留本轮，不判分、不导出。"
        practiceActions.insertArrangedSubview(reviewRoundActions, at: 2)
        stack.addArrangedSubview(practiceActions)
        finishLayout(stack)
    }

    private func refreshReview() {
        guard let session = reviewSession else { return }
        updateReviewSummary()
        refreshReviewBody(resetScroll: true)
        reviewPreviousButton.isEnabled = session.hasPrevious
        reviewNextButton.isEnabled = session.hasNext
        reviewUnrevealedButton.isEnabled = session.firstUnrevealedIndex.map { $0 != session.index } ?? false
        reviewRevealButton.isEnabled = true
        reviewRevealButton.title = session.isAnswerVisible ? "隐藏答案，再回忆" : "揭晓答案"
        reviewRevealButton.setAccessibilityLabel(reviewRevealButton.title)
        reviewRevealButton.toolTip = "只统计本轮实际揭晓的不同卡片，不表示掌握程度；新回合清零。"
        updateReviewMarkButtons(session)
        reviewRoundActions.isEnabled = true
        reviewRoundActions.item(at: 2)?.isEnabled = session.count > 1
        reviewRoundActions.item(at: 3)?.isEnabled = canExportReviewRound
        updateReviewDraftAction()
        refreshReviewSpeech()
    }

    private func updateReviewMarkButtons(_ session: NotebookReviewSession) {
        reviewMarkButton.isEnabled = session.isAnswerVisible
        reviewMarkButton.title = session.isCurrentMarked ? "取消重练标记" : "加入重练"
        reviewMarkedButton.isEnabled = session.markedCount > 0
        reviewMarkedButton.title = "仅重练标记（\(session.markedCount)）"
    }

    private func updateReviewSummary() {
        guard let session = reviewSession else { return }
        let coverage = session.hasRevealedAll ? "本轮全部 \(session.count) 张已揭晓" : "本轮已揭晓 \(session.revealedCount)/\(session.count) 张"
        let summary = "\(session.mode.title) · \(session.direction.title) · 第 \(session.index + 1) / \(session.count) 张 · \(session.isAnswerVisible ? "当前答案已揭晓" : "请先回忆") · \(coverage) · 已标记 \(session.markedCount) 张"
        let draftState = session.currentRecallDraft.isEmpty ? "" : " · 有本轮回忆草稿"
        let notices = [reviewExportMessage, reviewDraftMessage].compactMap { $0 }
        reviewState.stringValue = ([summary + draftState] + notices).joined(separator: "\n")
    }

    private var canExportReviewRound: Bool {
        reviewSession != nil && !exportInProgress && !notebookImporter.isBusy && reviewDraftAlert == nil
    }

    /// Native-only composition; private drafts never enter saved-data projections or speech.
    private func refreshReviewBody(resetScroll: Bool) {
        guard let session = reviewSession else { return }
        let scroll = reviewView.enclosingScrollView
        let previousOrigin = scroll?.contentView.bounds.origin
        let draft = session.currentRecallDraft.isEmpty ? "" : "\n\n我的回忆草稿（仅本轮，自行对照）\n" + session.currentRecallDraft
        reviewView.string = session.prompt + draft + "\n\n" + (session.answer ?? "回忆后，点击“揭晓答案”查看收藏时的解析。")
        if resetScroll { reviewView.scrollRangeToVisible(NSRange(location: 0, length: 0)) }
        else if let scroll, let previousOrigin {
            scroll.contentView.scroll(to: previousOrigin)
            scroll.reflectScrolledClipView(scroll.contentView)
        }
    }

    private func updateReviewDraftAction() {
        reviewRoundActions.item(at: 4)?.isEnabled = reviewSession != nil && reviewDraftAlert == nil && reviewExportPanel == nil
        reviewRoundActions.item(at: 4)?.title = reviewSession?.currentRecallDraft.isEmpty == false ? "编辑本张草稿…" : "写下回忆草稿…"
    }

    private func cancelReviewDraftEditor() {
        guard let alert = reviewDraftAlert else { return }
        reviewDraftAlert = nil
        reviewDraftEditor?.string = ""
        reviewDraftEditor = nil
        if let reviewWindow, reviewWindow.attachedSheet === alert.window {
            reviewWindow.endSheet(alert.window, returnCode: .cancel)
        }
        reviewDraftMessage = "已取消草稿编辑，原草稿未改。"
        updateNotebookActions()
        updateReviewSummary()
    }

    @objc private func editReviewDraft() {
        guard reviewDraftAlert == nil, let session = reviewSession, let reviewWindow,
              reviewWindow.isVisible, reviewWindow.attachedSheet == nil else { return }
        let roundID = session.roundID, cardIndex = session.index
        let alert = NSAlert()
        alert.messageText = "写下本张的回忆"
        alert.informativeText = "\(session.mode.title) · \(session.direction.title) · 第 \(cardIndex + 1) / \(session.count) 张。仅在本轮内保留，供自己与答案对照，不判分、不上传、不朗读或导出。导航保留各卡片草稿；关闭或开始新回合会清空。清空文字后保留可删除本张草稿。"
        let keep = alert.addButton(withTitle: "保留草稿")
        let cancel = alert.addButton(withTitle: "取消")
        let scroll = NSScrollView(frame: NSRect(x: 0, y: 0, width: 520, height: 140))
        scroll.hasVerticalScroller = true
        scroll.borderType = .bezelBorder
        let editor = NSTextView(frame: NSRect(origin: .zero, size: scroll.contentSize))
        editor.isRichText = false
        editor.isEditable = true
        editor.isSelectable = true
        editor.isVerticallyResizable = true
        editor.isHorizontallyResizable = false
        editor.autoresizingMask = [.width]
        editor.textContainer?.widthTracksTextView = true
        editor.textContainer?.containerSize = NSSize(width: scroll.contentSize.width, height: .greatestFiniteMagnitude)
        editor.font = .systemFont(ofSize: 14)
        editor.allowsUndo = true
        editor.isContinuousSpellCheckingEnabled = false
        editor.isGrammarCheckingEnabled = false
        editor.isAutomaticSpellingCorrectionEnabled = false
        editor.isAutomaticTextCompletionEnabled = false
        editor.isAutomaticQuoteSubstitutionEnabled = false
        editor.isAutomaticDashSubstitutionEnabled = false
        editor.isAutomaticTextReplacementEnabled = false
        editor.isAutomaticLinkDetectionEnabled = false
        editor.isAutomaticDataDetectionEnabled = false
        editor.smartInsertDeleteEnabled = false
        editor.setAccessibilityLabel("本张回忆草稿，仅本轮手动对照")
        editor.string = session.currentRecallDraft
        scroll.documentView = editor
        alert.accessoryView = scroll
        alert.window.initialFirstResponder = editor
        alert.window.defaultButtonCell = nil
        keep.keyEquivalent = "\r"
        keep.keyEquivalentModifierMask = [.command]
        cancel.keyEquivalent = "\u{1b}"
        cancel.keyEquivalentModifierMask = []
        reviewDraftAlert = alert
        reviewDraftEditor = editor
        reviewDraftMessage = nil
        updateNotebookActions()
        updateReviewSummary()
        alert.beginSheetModal(for: reviewWindow) { [weak self] response in
            guard let self, self.reviewDraftAlert === alert else { return }
            self.reviewDraftAlert = nil
            let value = response == .alertFirstButtonReturn ? editor.string : ""
            editor.string = ""
            self.reviewDraftEditor = nil
            guard response == .alertFirstButtonReturn, reviewWindow.isVisible else {
                self.reviewDraftMessage = "已取消草稿编辑，原草稿未改。"
                self.updateNotebookActions()
                self.updateReviewSummary()
                return
            }
            guard self.reviewSession?.setRecallDraft(value, forRound: roundID, cardIndex: cardIndex) == true else {
                self.reviewDraftMessage = "卡片或回合已改变，未将此前草稿存入新卡片。请重新编辑。"
                self.updateNotebookActions()
                self.updateReviewSummary()
                return
            }
            self.reviewDraftMessage = value.isEmpty ? "已清除本张草稿。" : "已保留本张草稿，仅供本轮自行对照。"
            self.refreshReviewBody(resetScroll: false)
            self.updateNotebookActions()
            self.updateReviewSummary()
        }
    }

    private func setReviewExportMessage(_ message: String) {
        reviewExportMessage = message
        notebookExportMessage = message
        updateNotebookActions()
        updateNotebookSummary()
        updateReviewSummary()
    }

    /// Only the choosing phase is cancellable; an explicitly accepted write keeps its frozen deck.
    private func cancelReviewExportPanel() {
        guard let panel = reviewExportPanel else { return }
        reviewExportPanel = nil
        exportInProgress = false
        if let reviewWindow, reviewWindow.attachedSheet === panel {
            reviewWindow.endSheet(panel, returnCode: .cancel)
        }
        setReviewExportMessage("已取消当前回合导出。")
    }

    @objc private func exportReviewRound() {
        guard canExportReviewRound, let session = reviewSession, let reviewWindow,
              reviewWindow.isVisible, reviewWindow.attachedSheet == nil else { return }
        let scope = "\(session.mode.title) · \(session.direction.title) · \(session.count) 张"
        // Freeze saved cards only; private user drafts must not be retained by a save flow.
        let exportSession = session.restartedRound()
        let protectedDirectory = notebook.storageDirectory
        exportInProgress = true
        setReviewExportMessage("请选择导出位置：\(scope)。尚未写入文件。")
        let panel = NSSavePanel()
        reviewExportPanel = panel
        panel.allowedContentTypes = [.commaSeparatedText]
        panel.nameFieldStringValue = "SelectEnglish-round.csv"
        panel.canCreateDirectories = true
        panel.message = "此前选定的固定卡组：\(scope)。导出全部完整问答，保持当前卡片顺序，不增加短回合或标记子集之外的卡片。包含隐藏答案，不改变本轮状态。UTF-8 CSV 不是收藏备份，最多 50 MiB。"
        panel.beginSheetModal(for: reviewWindow) { [weak self] response in
            guard let self, self.reviewExportPanel === panel else { return }
            self.reviewExportPanel = nil
            guard response == .OK, let destination = panel.url, reviewWindow.isVisible else {
                self.exportInProgress = false
                self.setReviewExportMessage("已取消当前回合导出。")
                return
            }
            self.setReviewExportMessage("正在后台导出此前选定的卡组：\(scope)。")
            self.exportQueue.async {
                let message: String
                do {
                    try NotebookExport.write(exportSession, to: destination, protectedDirectory: protectedDirectory)
                    message = "已导出此前选定的卡组：\(scope)，包含完整答案。副本不会随收藏删除。"
                } catch {
                    message = (error as? AppError)?.localizedDescription ?? "当前回合导出失败，请检查保存位置的写入权限后重试。"
                }
                DispatchQueue.main.async { [weak self] in
                    guard let self else { return }
                    self.exportInProgress = false
                    self.setReviewExportMessage(message)
                }
            }
        }
    }

    private func refreshReviewSpeech() {
        guard reviewWindow != nil else { return }
        reviewSlowSpeech.state = speech.rate == .slow ? .on : .off
        let playing = speechTarget == .review && speech.isSpeaking
        reviewSpeechButton.title = playing ? "停止朗读" : "朗读英文"
        reviewSpeechButton.setAccessibilityLabel(reviewSpeechButton.title)
        reviewSpeechButton.isEnabled = playing || (reviewSession?.pronunciationText).map(SpeechPlayback.canPlay) == true
        if speechTarget == .review && !speech.status.isEmpty {
            reviewSpeechStatus.stringValue = speech.status
        } else if let session = reviewSession {
            if session.pronunciationText == nil { reviewSpeechStatus.stringValue = "先揭晓答案，再朗读英文。" }
            else if !reviewSpeechButton.isEnabled { reviewSpeechStatus.stringValue = "此卡片英文为空或超过 20,000 长度上限，仍可查看和复习。" }
            else { reviewSpeechStatus.stringValue = "" }
        } else { reviewSpeechStatus.stringValue = "" }
    }

    private func stopReviewSpeech() {
        if speechTarget == .review { speech.stop() }
    }

    @objc private func changeReviewSpeechRate() {
        speech.setRate(reviewSlowSpeech.state == .on ? .slow : .normal)
    }

    @objc private func toggleReviewSpeech() {
        if speechTarget == .review && speech.isSpeaking { speech.stop(); return }
        guard let text = reviewSession?.pronunciationText else { return }
        speech.stop()
        speechTarget = .review
        speech.play(text)
    }

    @objc private func revealReview() {
        guard let isVisible = reviewSession?.isAnswerVisible else { return }
        if isVisible {
            stopReviewSpeech()
            reviewSession?.hideAnswer()
        } else { reviewSession?.revealAnswer() }
        refreshReview()
    }
    @objc private func previousReview() {
        guard reviewSession?.hasPrevious == true else { return }
        cancelReviewDraftEditor(); reviewDraftMessage = nil
        stopReviewSpeech(); reviewSession?.previous(); refreshReview()
    }
    @objc private func nextReview() {
        guard reviewSession?.hasNext == true else { return }
        cancelReviewDraftEditor(); reviewDraftMessage = nil
        stopReviewSpeech(); reviewSession?.next(); refreshReview()
    }
    @objc private func jumpToUnrevealedReview() {
        guard let session = reviewSession, let target = session.firstUnrevealedIndex, target != session.index else { return }
        cancelReviewDraftEditor(); reviewDraftMessage = nil
        stopReviewSpeech()
        reviewSession?.goToFirstUnrevealed()
        refreshReview()
    }

    @objc private func toggleReviewMark() {
        guard reviewSession?.isAnswerVisible == true else { return }
        reviewSession?.togglePracticeMark()
        // Marking leaves the card body and the reader's scroll position alone.
        updateReviewSummary()
        if let session = reviewSession { updateReviewMarkButtons(session) }
    }
    @objc private func startMarkedReview() {
        guard let round = reviewSession?.markedRound() else { return }
        cancelReviewDraftEditor(); reviewDraftMessage = nil
        stopReviewSpeech()
        reviewSession = round
        refreshReview()
    }
    @objc private func restartReview() {
        guard let session = reviewSession else { return }
        cancelReviewDraftEditor(); reviewDraftMessage = nil
        stopReviewSpeech()
        reviewSession = session.restartedRound()
        refreshReview()
    }
    @objc private func shuffleReview() {
        guard let session = reviewSession else { return }
        cancelReviewDraftEditor(); reviewDraftMessage = nil
        stopReviewSpeech()
        reviewSession = session.shuffledRound()
        refreshReview()
    }
    @objc private func endReview() { reviewWindow?.close() }

    private func updateDiagnosticPolling(excluding closing: NSWindow? = nil) {
        func visible(_ window: NSWindow?) -> Bool {
            guard let window, window !== closing else { return false }
            return window.isVisible && !window.isMiniaturized && !NSApp.isHidden
        }
        diagnosticPolling.update(helpVisible: visible(onboardingWindow), diagnosticsVisible: visible(diagnosticsWindow)) { [weak self] _ in
            MainActor.assumeIsolated { self?.refreshDiagnostics() }
        }
        refreshDiagnostics()
    }

    func windowDidMiniaturize(_ notification: Notification) { updateDiagnosticPolling() }
    func windowDidDeminiaturize(_ notification: Notification) { updateDiagnosticPolling() }
    func applicationDidHide(_ notification: Notification) { diagnosticPolling.stop() }
    func applicationDidUnhide(_ notification: Notification) { updateDiagnosticPolling() }

    private func refreshDiagnostics() {
        guard diagnosticPolling.timer != nil else { return }
        let accessibility = AXIsProcessTrusted() ? "已授权" : "未授权"
        let input = monitor.hasListenAccess ? "已允许" : "未允许"
        let creation = monitor.isCreated ? "成功" : "未创建"
        let enabled = monitor.isEnabled ? "是" : "否"
        onboardingState.stringValue = "当前进程状态 · 辅助功能：\(accessibility)；输入监听访问：\(input)\n监听创建：\(creation)；监听启用：\(enabled)。授权后可点击“重新启动监听”再核对。"
        diagnosticsState.stringValue = "\(selectionHotKey.status)\n辅助功能：\(accessibility)\n当前进程输入监听访问：\(input)；监听创建：\(creation)；启用：\(enabled)\n第 \(monitor.startCount) 次启动（计数已重置） · 原始手势：\(monitor.rawGestures)  压力：\(monitor.pressureEvents)  stage 2：\(monitor.stage2Events)  触发：\(monitor.triggers)\n停用次数：超时 \(monitor.timeoutDisables) / 系统或用户 \(monitor.userInputDisables)\n最近停用：\(monitor.lastDisabledReason)\n最近选区：\(lastCapture)"
    }
    @objc private func authorize() {
        _ = AXIsProcessTrustedWithOptions([kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary)
        refreshDiagnostics()
    }
    @objc private func authorizeInput() {
        _ = CGRequestListenEventAccess()
        refreshDiagnostics()
    }

    @objc private func restartMonitor() { monitor.start() }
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
            showSelectionCommandError(diagnostic: true, message: "诊断目标已退出或改变。请刷新应用列表，重新选择目标后读取选区。")
            return
        }
        capture(app: app, automaticallyAnalyze: false)
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag { showHome() }
        return false
    }

    func applicationDidBecomeActive(_ notification: Notification) { updateDiagnosticPolling() }
    func applicationWillTerminate(_ notification: Notification) { cancelReviewDraftEditor(); cancelNotebookExportPanel(); cancelReviewExportPanel(); notebookImporter.cancel(); invalidate(); diagnosticPolling.stop(); monitor.stop() }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
}

let app = NSApplication.shared
let controller = AppController()
app.delegate = controller
app.run()
