import Cocoa
import SwiftUI
import NaturalLanguage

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
    
    private func translateText(_ text: String, sourceLanguage: Language? = nil, targetLanguage: Language? = nil) {
        let (src, tgt): (Language, Language)
        if let sourceLanguage = sourceLanguage, let targetLanguage = targetLanguage {
            (src, tgt) = (sourceLanguage, targetLanguage)
        } else {
            (src, tgt) = determineLanguages(for: text)
        }
        
        updateState(.translating(text: text, source: src, target: tgt))
        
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
                    source: src,
                    target: tgt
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
    
    private func determineLanguages(for text: String) -> (source: Language, target: Language) {
        let prefs = Preferences.shared
        
        let recognizer = NLLanguageRecognizer()
        recognizer.processString(text)
        
        if prefs.isBidirectional {
            let langA = prefs.bidirectionalLangA
            let langB = prefs.bidirectionalLangB
            
            let hypotheses = recognizer.languageHypotheses(withMaximum: 5)
            var probA = 0.0
            var probB = 0.0
            
            for (nlLang, prob) in hypotheses {
                let rawCode = nlLang.rawValue
                let primaryCode = rawCode.split(separator: "-").first.map(String.init) ?? rawCode
                if primaryCode == langA.rawValue {
                    probA = max(probA, prob)
                }
                if primaryCode == langB.rawValue {
                    probB = max(probB, prob)
                }
            }
            
            if probA > 0 || probB > 0 {
                if probA >= probB {
                    return (source: langA, target: langB)
                } else {
                    return (source: langB, target: langA)
                }
            } else {
                if let dominant = recognizer.dominantLanguage {
                    let domRaw = dominant.rawValue
                    let domPrimary = domRaw.split(separator: "-").first.map(String.init) ?? domRaw
                    if domPrimary == langB.rawValue {
                        return (source: langB, target: langA)
                    }
                }
                return (source: langA, target: langB)
            }
        } else {
            let target = prefs.targetLanguage
            var detectedSource = Language.english
            if let dominant = recognizer.dominantLanguage {
                let domRaw = dominant.rawValue
                let domPrimary = domRaw.split(separator: "-").first.map(String.init) ?? domRaw
                if let detected = Language(rawValue: domPrimary) {
                    detectedSource = detected
                }
            } else {
                detectedSource = (target == .english) ? .japanese : .english
            }
            
            var finalTarget = target
            if detectedSource == target {
                finalTarget = (target == .english) ? .japanese : .english
            }
            
            return (source: detectedSource, target: finalTarget)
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
            onSourceLanguageChanged: { [weak self] newSource in
                guard let self = self else { return }
                let target: Language
                if Preferences.shared.isBidirectional {
                    target = (newSource == Preferences.shared.bidirectionalLangA) ? Preferences.shared.bidirectionalLangB : Preferences.shared.bidirectionalLangA
                } else {
                    target = self.currentTargetLanguage
                }
                self.translateText(self.textToTranslate, sourceLanguage: newSource, targetLanguage: target)
            },
            onTargetLanguageChanged: { [weak self] newTarget in
                guard let self = self else { return }
                self.translateText(self.textToTranslate, sourceLanguage: self.currentSourceLanguage, targetLanguage: newTarget)
            },
            onTranslateText: { [weak self] newText in
                guard let self = self else { return }
                self.translateText(newText, sourceLanguage: nil, targetLanguage: self.currentTargetLanguage)
            },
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
        case .translating(let text, _, _):
            return text
        case .completed(let text, _):
            return text
        case .error(let text, _):
            return text
        default:
            return ""
        }
    }
    
    private var currentSourceLanguage: Language? {
        switch currentState {
        case .translating(_, let source, _):
            return source
        case .completed(_, let result):
            return result.sourceLanguage
        default:
            return nil
        }
    }
    
    private var currentTargetLanguage: Language {
        switch currentState {
        case .translating(_, _, let target):
            return target
        case .completed(_, let result):
            return result.targetLanguage
        default:
            return Preferences.shared.targetLanguage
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
            if case .translating(_, _, _) = currentState {
                return
            }
        }
        closePanel()
    }
    
    public func closePanel() {
        activeTask?.cancel()
        activeTask = nil
        
        panel?.orderOut(nil)
        
        if let delegate = NSApp.delegate as? AppDelegate,
           let settingsWindow = delegate.settingsWindow,
           settingsWindow.isVisible {
            // Do not hide the application if the settings window is visible
        } else {
            NSApp.hide(nil)
        }
    }
    
    private func openSettings() {
        activeTask?.cancel()
        activeTask = nil
        
        if let delegate = NSApp.delegate as? AppDelegate {
            delegate.showSettings()
        }
        panel?.orderOut(nil)
    }
    
    deinit {
        NotificationCenter.default.removeObserver(self)
    }
}
