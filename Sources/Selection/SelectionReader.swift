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
        var focusedElementRef: AnyObject?
        let status = AXUIElementCopyAttributeValue(systemWide, kAXFocusedUIElementAttribute as CFString, &focusedElementRef)
        
        guard status == .success, let element = focusedElementRef else {
            return nil
        }
        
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
        
        // Simulate Command+C
        simulateCopyShortcut()
        
        // Wait 100ms for target application to process keystroke and update clipboard
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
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
    
    /// Posts virtual key events to simulate Command+C.
    private static func simulateCopyShortcut() {
        let source = CGEventSource(stateID: .combinedSessionState)
        
        // Virtual Key Code 8 is 'C'
        guard let cKeyDown = CGEvent(keyboardEventSource: source, virtualKey: 8, keyDown: true) else { return }
        cKeyDown.flags = .maskCommand
        
        guard let cKeyUp = CGEvent(keyboardEventSource: source, virtualKey: 8, keyDown: false) else { return }
        cKeyUp.flags = .maskCommand
        
        cKeyDown.post(tap: .cghidEventTap)
        cKeyUp.post(tap: .cghidEventTap)
    }
}
