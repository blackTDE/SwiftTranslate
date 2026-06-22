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
        // Cancel any pending translation task
        activeTask?.cancel()
        
        // Show panel in reading selection state immediately
        updateState(.readingText)
        positionAndShowPanel()
        
        // Fetch selected text
        SelectionReader.readSelectedText { [weak self] selectedText in
            guard let self = self else { return }
            
            guard let text = selectedText, !text.isEmpty else {
                DispatchQueue.main.async {
                    self.updateState(.noTextSelected)
                }
                return
            }
            
            DispatchQueue.main.async {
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
            onSettings: { [weak self] in self?.openSettings() }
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
    
    private func positionAndShowPanel() {
        guard let panel = panel else { return }
        
        let cursor = NSEvent.mouseLocation
        let panelWidth: CGFloat = 320
        let panelHeight: CGFloat = 200
        
        // Find screen containing mouse cursor
        let screen = NSScreen.screens.first(where: { NSMouseInRect(cursor, $0.frame, false) }) 
            ?? NSScreen.main 
            ?? NSScreen.screens.first
        
        var x = cursor.x - panelWidth / 2
        var y = cursor.y - panelHeight - 10
        
        if let screen = screen {
            let visibleFrame = screen.visibleFrame
            
            // Keep horizontally within visible bounds
            if x < visibleFrame.minX {
                x = visibleFrame.minX + 10
            } else if x + panelWidth > visibleFrame.maxX {
                x = visibleFrame.maxX - panelWidth - 10
            }
            
            // If near bottom of screen, flip to show above cursor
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
