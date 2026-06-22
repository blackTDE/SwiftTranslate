import Cocoa

public class TranslationPanel: NSPanel {
    public var onEscapePressed: (() -> Void)?
    public var onEnterPressed: (() -> Void)?
    
    public init(contentRect: NSRect, view: NSView) {
        super.init(
            contentRect: contentRect,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        
        self.isFloatingPanel = true
        self.level = .floating
        self.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        self.backgroundColor = .clear
        self.isOpaque = false
        self.hasShadow = true
        self.contentView = view
    }
    
    public override var canBecomeKey: Bool {
        return true
    }
    
    public override var canBecomeMain: Bool {
        return false
    }
    
    public override func performKeyEquivalent(with event: NSEvent) -> Bool {
        if event.keyCode == 53 { // Escape
            onEscapePressed?()
            return true
        }
        if event.keyCode == 36 { // Enter/Return
            onEnterPressed?()
            return true
        }
        return super.performKeyEquivalent(with: event)
    }
}
