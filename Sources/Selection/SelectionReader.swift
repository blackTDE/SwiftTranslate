import Cocoa
import ApplicationServices

public struct SelectionReader {
    
    /// Reads selected text using Accessibility API, falling back to simulating Command+C.
    public static func readSelectedText(completion: @escaping (String?) -> Void) {
        // Try AXUIElement first
        if AXIsProcessTrusted() {
            if let text = readWithAccessibility() {
                completion(text)
                return
            }
        }
        
        // Fallback to clipboard simulation
        readWithClipboardFallback(completion: completion)
    }
    
    /// Queries the focused UI element for selected text via Accessibility APIs.
    private static func readWithAccessibility() -> String? {
        let systemWide = AXUIElementCreateSystemWide()
        
        // 1. Get the focused application first
        var focusedAppRef: AnyObject?
        let appStatus = AXUIElementCopyAttributeValue(systemWide, kAXFocusedApplicationAttribute as CFString, &focusedAppRef)
        guard appStatus == .success, let focusedApp = focusedAppRef else {
            return nil
        }
        
        // 2. Get the focused UI element of the focused application
        var focusedElementRef: AnyObject?
        let elStatus = AXUIElementCopyAttributeValue(focusedApp as! AXUIElement, kAXFocusedUIElementAttribute as CFString, &focusedElementRef)
        guard elStatus == .success, let element = focusedElementRef else {
            return nil
        }
        
        // 3. Get the selected text attribute
        var selectedTextRef: AnyObject?
        let textStatus = AXUIElementCopyAttributeValue(element as! AXUIElement, kAXSelectedTextAttribute as CFString, &selectedTextRef)
        
        guard textStatus == .success, let text = selectedTextRef as? String else {
            return nil
        }
        
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
    
    /// Simulates Cmd+C keyboard event to read selected text, preserving previous clipboard content.
    private static func readWithClipboardFallback(completion: @escaping (String?) -> Void) {
        let pb = NSPasteboard.general
        let oldChangeCount = pb.changeCount
        
        // Save current pasteboard state
        var savedItems: [[NSPasteboard.PasteboardType: Data]] = []
        if let items = pb.pasteboardItems {
            for item in items {
                var itemDict: [NSPasteboard.PasteboardType: Data] = [:]
                for type in item.types {
                    if let data = pb.data(forType: type) {
                        itemDict[type] = data
                    }
                }
                savedItems.append(itemDict)
            }
        }
        
        // Clear pasteboard
        pb.clearContents()
        
        // Wait 50ms for hotkey modifiers and system keyboard queue to settle
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
            // Simulate Command+C
            simulateCopyShortcut()
            
            // Wait 150ms for target application to process keystroke and update clipboard
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                var selectedText: String? = nil
                if pb.changeCount != oldChangeCount {
                    selectedText = pb.string(forType: .string)
                }
                
                // Restore original pasteboard state
                pb.clearContents()
                for itemDict in savedItems {
                    pb.declareTypes(Array(itemDict.keys), owner: nil)
                    for (type, data) in itemDict {
                        pb.setData(data, forType: type)
                    }
                }
                
                if let text = selectedText {
                    let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
                    completion(trimmed.isEmpty ? nil : trimmed)
                } else {
                    completion(nil)
                }
            }
        }
    }
    
    /// Posts virtual key events to simulate Command+C.
    private static func simulateCopyShortcut() {
        // Use privateState to ignore physically held modifiers (e.g. Option)
        let source = CGEventSource(stateID: .privateState)
        
        // Virtual Key Code 8 is 'C'
        guard let cKeyDown = CGEvent(keyboardEventSource: source, virtualKey: 8, keyDown: true) else { return }
        cKeyDown.flags = .maskCommand
        
        guard let cKeyUp = CGEvent(keyboardEventSource: source, virtualKey: 8, keyDown: false) else { return }
        cKeyUp.flags = .maskCommand
        
        // Post directly to the frontmost app if available, otherwise post globally
        if let frontmostApp = NSWorkspace.shared.frontmostApplication {
            cKeyDown.postToPid(frontmostApp.processIdentifier)
            cKeyUp.postToPid(frontmostApp.processIdentifier)
        } else {
            cKeyDown.post(tap: .cghidEventTap)
            cKeyUp.post(tap: .cghidEventTap)
        }
    }
}
