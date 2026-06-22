import Carbon
import Cocoa

typealias CarbonEventHandler = @convention(c) (EventHandlerCallRef?, EventRef?, UnsafeMutableRawPointer?) -> OSStatus

public class HotkeyManager {
    private var hotKeyRef: EventHotKeyRef?
    private var eventHandlerRef: EventHandlerRef?
    private var onTrigger: () -> Void
    
    public init(onTrigger: @escaping () -> Void) {
        self.onTrigger = onTrigger
        setupHandler()
    }
    
    private func setupHandler() {
        var eventType = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: OSType(kEventHotKeyReleased)
        )
        
        let selfPointer = Unmanaged.passUnretained(self).toOpaque()
        
        let handler: CarbonEventHandler = { (nextHandler, theEvent, userData) -> OSStatus in
            guard let userData = userData else { return noErr }
            let manager = Unmanaged<HotkeyManager>.fromOpaque(userData).takeUnretainedValue()
            manager.onTrigger()
            return noErr
        }
        
        let status = InstallEventHandler(
            GetApplicationEventTarget(),
            handler,
            1,
            &eventType,
            selfPointer,
            &eventHandlerRef
        )
        
        if status != noErr {
            print("Failed to install event handler: \(status)")
        }
    }
    
    public func register(keyCode: UInt32, modifiers: UInt32) {
        unregister()
        
        // Use a unique signature 'SWTR' (0x53575452)
        let signature = UInt32(bitPattern: Int32(0x53575452))
        let hotKeyID = EventHotKeyID(signature: signature, id: 1)
        
        var ref: EventHotKeyRef?
        let status = RegisterEventHotKey(
            keyCode,
            modifiers,
            hotKeyID,
            GetApplicationEventTarget(),
            0,
            &ref
        )
        
        if status == noErr {
            hotKeyRef = ref
        } else {
            print("Failed to register hotkey (code: \(keyCode), mods: \(modifiers)): \(status)")
        }
    }
    
    public func unregister() {
        if let ref = hotKeyRef {
            UnregisterEventHotKey(ref)
            hotKeyRef = nil
        }
    }
    
    deinit {
        unregister()
        if let handler = eventHandlerRef {
            RemoveEventHandler(handler)
        }
    }
}
