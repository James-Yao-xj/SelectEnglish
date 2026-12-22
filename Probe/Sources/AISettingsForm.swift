import AppKit

/// Keep editable settings separate from the saved configuration used for analysis.
final class AISettingsForm {
    private static let modeKey = "ai.thinkingMode"
    private static var savedMode: ThinkingMode {
        ThinkingMode(rawValue: UserDefaults.standard.string(forKey: modeKey) ?? "") ?? .automatic
    }
    private let thinking = NSPopUpButton(frame: .zero, pullsDown: false)
    private let endpointField = NSTextField()
    private let modelField = NSTextField()
    private let keyField = NSSecureTextField()
    let status = NSTextField(wrappingLabelWithString: "")

    func addFields(to stack: NSStackView) {
        stack.addArrangedSubview(NSTextField(wrappingLabelWithString: "保存配置后，重按、菜单翻译和快捷键会自动分析短选文。超过 2,000 个 UTF-16 单元需确认发送。未配置时只显示原文。密钥以明文保存在本机用户私有文件中，仅当前用户可读写。旧版升级后需重新输入一次；同一服务留空可保留本地密钥，更换服务域名需输入新密钥。"))
        stack.addArrangedSubview(NSTextField(labelWithString: "完整 HTTPS 接口地址（包含 /chat/completions）"))
        endpointField.setAccessibilityLabel("完整 HTTPS 接口地址")
        endpointField.placeholderString = "https://你的服务地址/v1/chat/completions"
        stack.addArrangedSubview(endpointField)
        stack.addArrangedSubview(NSTextField(labelWithString: "模型名称"))
        modelField.setAccessibilityLabel("模型名称")
        stack.addArrangedSubview(modelField)
        thinking.addItems(withTitles: ["思考模式 · 自动适配", "思考模式 · 使用服务默认值", "思考模式 · 请求关闭（需兼容 thinking 参数）"])
        thinking.setAccessibilityLabel("思考模式")
        stack.addArrangedSubview(thinking)
        stack.addArrangedSubview(NSTextField(labelWithString: "API 密钥（只输入新密钥，不显示已保存密钥）"))
        keyField.setAccessibilityLabel("新 API 密钥，留空保留已保存密钥")
        keyField.placeholderString = "留空以保留已保存密钥"
        stack.addArrangedSubview(keyField)
    }

    func load() {
        thinking.selectItem(at: ThinkingMode.allCases.firstIndex(of: Self.savedMode) ?? 0)
        endpointField.stringValue = UserDefaults.standard.string(forKey: "ai.endpoint") ?? ""
        modelField.stringValue = UserDefaults.standard.string(forKey: "ai.model") ?? ""
        keyField.stringValue = ""
        status.stringValue = "密钥保存在本机私有文件。从旧版升级请重新输入一次；留空可保留本地已有密钥。"
    }

    func clearKeyDraft() { keyField.stringValue = "" }

    func save() {
        guard ThinkingMode.allCases.indices.contains(thinking.indexOfSelectedItem) else {
            status.stringValue = "请选择思考模式。"
            return
        }
        do {
            let configuration = AIConfiguration(endpoint: endpointField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines),
                                                model: modelField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines),
                                                thinkingMode: ThinkingMode.allCases[thinking.indexOfSelectedItem])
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
            UserDefaults.standard.set(configuration.thinkingMode.rawValue, forKey: Self.modeKey)
            keyField.stringValue = ""
            status.stringValue = newKey.isEmpty
                ? "地址和模型已保存；将沿用已有密钥（本次未检查）。若未保存过密钥，请输入后再保存。"
                : "地址、模型和新密钥已保存。后续分析会向此接口发送原文。"
        } catch { status.stringValue = error.localizedDescription }
    }

    func deleteKey() {
        do { try KeyStore.save(""); keyField.stringValue = ""; status.stringValue = "已删除密钥，不会再自动请求 AI。" }
        catch { status.stringValue = error.localizedDescription }
    }

    static func configuration() throws -> AIConfiguration {
        let configuration = AIConfiguration(endpoint: UserDefaults.standard.string(forKey: "ai.endpoint") ?? "",
                                            model: UserDefaults.standard.string(forKey: "ai.model") ?? "", thinkingMode: savedMode)
        _ = try configuration.validatedURL()
        guard UserDefaults.standard.string(forKey: "ai.keyOrigin") == configuration.origin else {
            throw AppError.message("此服务尚未绑定密钥，请在 AI 设置中重新输入并保存。")
        }
        return configuration
    }
}
