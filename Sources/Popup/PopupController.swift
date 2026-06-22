import Cocoa
import SwiftUI

public class PopupController: NSObject {
    private var panel: TranslationPanel?
    private var currentState: TranslationState = .noTextSelected
    private var activeTask: Task<Void, Never>?
    
    public override init() {
        super.init()
    }
    
    /// Entry point to display translation flow
    public func showTranslation() {
        activeTask?.cancel()
        
        // Check if Accessibility permissions are active.
        // If not, prompt the user with the system-wide dialog and display helper view.
        guard AXIsProcessTrusted() else {
            let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true]
            AXIsProcessTrustedWithOptions(options as CFDictionary)
            
            DispatchQueue.main.async {
                self.updateState(.accessibilityPermissionMissing)
                self.positionAndShowPanel()
            }
            return
        }
        
        // Fetch selected text
        SelectionReader.readSelectedText { [weak self] selectedText in
            guard let self = self else { return }
            
            DispatchQueue.main.async {
                guard let text = selectedText, !text.isEmpty else {
                    self.updateState(.noTextSelected)
                    self.positionAndShowPanel()
                    return
                }
                
                self.updateState(.readingText)
                self.positionAndShowPanel()
                self.translateText(text)
            }
        }
    }
    
    private func translateText(_ text: String) {
        updateState(.translating(text: text))
        
        activeTask = Task {
            let prefs = Preferences.shared
            let provider: TranslationProvider
            
            switch prefs.provider {
            case .google:
                provider = GoogleTranslateProvider()
            case .openAI:
                provider = OpenAITranslateProvider()
            case .apple:
                provider = AppleTranslateProvider()
            case .customLLM:
                provider = CustomLLMProvider()
            case .baidu:
                provider = BaiduTranslateProvider()
            case .youdao:
                provider = YoudaoTranslateProvider()
            }
            
            do {
                let result = try await provider.translate(
                    text: text,
                    source: nil, // Auto-detect
                    target: prefs.targetLanguage
                )
                
                guard !Task.isCancelled else { return }
                
                await MainActor.run {
                    self.updateState(.completed(text: text, result: result))
                }
            } catch {
                guard !Task.isCancelled else { return }
                
                // If it is the special AppleTranslate error, we let the view-based modifier translate
                if (error as NSError).code == 302 {
                    return
                }
                
                await MainActor.run {
                    self.updateState(.error(text: text, message: error.localizedDescription))
                }
            }
        }
    }
    
    private func updateState(_ state: TranslationState) {
        self.currentState = state
        
        let popupView = TranslationPopupView(
            state: state,
            onCopy: { [weak self] in self?.copyTranslationAndClose() },
            onRetry: { [weak self] in self?.retryTranslation() },
            onClose: { [weak self] in self?.closePanel() },
            onSettings: { [weak self] in self?.openSettings() },
            onAppleTranslationCompleted: { [weak self] result in
                DispatchQueue.main.async {
                    self?.updateState(.completed(text: result.originalText, result: result))
                }
            },
            onAppleTranslationError: { [weak self] error in
                DispatchQueue.main.async {
                    guard let self = self else { return }
                    self.updateState(.error(text: self.textToTranslate, message: error.localizedDescription))
                }
            }
        )
        
        let hostingView = NSHostingView(rootView: popupView)
        
        if let panel = panel {
            panel.contentView = hostingView
        } else {
            let panelWidth: CGFloat = 320
            let panelHeight: CGFloat = 200
            let contentRect = NSRect(x: 0, y: 0, width: panelWidth, height: panelHeight)
            
            let p = TranslationPanel(contentRect: contentRect, view: hostingView)
            p.onEscapePressed = { [weak self] in self?.closePanel() }
            p.onEnterPressed = { [weak self] in self?.copyTranslationAndClose() }
            
            NotificationCenter.default.addObserver(
                self,
                selector: #selector(panelDidResignKey),
                name: NSWindow.didResignKeyNotification,
                object: p
            )
            
            self.panel = p
        }
    }
    
    private var textToTranslate: String {
        switch currentState {
        case .translating(let text):
            return text
        case .error(let text, _):
            return text
        default:
            return ""
        }
    }
    
    private func positionAndShowPanel() {
        guard let panel = panel else { return }
        
        let cursor = NSEvent.mouseLocation
        let panelWidth: CGFloat = 320
        let panelHeight: CGFloat = 200
        
        let screen = NSScreen.screens.first(where: { NSMouseInRect(cursor, $0.frame, false) }) 
            ?? NSScreen.main 
            ?? NSScreen.screens.first
        
        var x = cursor.x - panelWidth / 2
        var y = cursor.y - panelHeight - 10
        
        if let screen = screen {
            let visibleFrame = screen.visibleFrame
            
            if x < visibleFrame.minX {
                x = visibleFrame.minX + 10
            } else if x + panelWidth > visibleFrame.maxX {
                x = visibleFrame.maxX - panelWidth - 10
            }
            
            if y < visibleFrame.minY {
                y = cursor.y + 10
            }
        }
        
        panel.setFrame(NSRect(x: x, y: y, width: panelWidth, height: panelHeight), display: true)
        panel.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
    
    private func copyTranslationAndClose() {
        if case .completed(_, let result) = currentState {
            let pb = NSPasteboard.general
            pb.clearContents()
            pb.setString(result.translatedText, forType: .string)
        }
        closePanel()
    }
    
    private func retryTranslation() {
        if case .error(let text, _) = currentState {
            translateText(text)
        }
    }
    
    @objc private func panelDidResignKey() {
        // Do not auto-dismiss if Apple Translate is translating, as macOS
        // may present a system sheet to download on-device language models,
        // which temporarily steals the key window focus.
        if Preferences.shared.provider == .apple {
            if case .translating = currentState {
                return
            }
        }
        closePanel()
    }
    
    public func closePanel() {
        activeTask?.cancel()
        activeTask = nil
        
        panel?.orderOut(nil)
        NSApp.hide(nil)
    }
    
    private func openSettings() {
        closePanel()
        if let delegate = NSApp.delegate as? AppDelegate {
            delegate.showSettings()
        }
    }
    
    deinit {
        NotificationCenter.default.removeObserver(self)
    }
}
