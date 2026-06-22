import Cocoa
import SwiftUI

@main
struct SwiftTranslateApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    
    var body: some Scene {
        Settings {
            EmptyView()
        }
    }
}

public class AppDelegate: NSObject, NSApplicationDelegate {
    public var statusBarItem: NSStatusItem?
    public var hotkeyManager: HotkeyManager?
    public var popupController: PopupController?
    public var settingsWindow: NSWindow?
    
    public func applicationDidFinishLaunching(_ notification: Notification) {
        setupStatusBar()
        setupHotkey()
        setupPopup()
        
        // Prompt for accessibility access on launch if not granted
        if !AXIsProcessTrusted() {
            let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true]
            AXIsProcessTrustedWithOptions(options as CFDictionary)
        }
    }
    
    private func setupStatusBar() {
        statusBarItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = statusBarItem?.button {
            button.image = NSImage(systemSymbolName: "character.book.closed", accessibilityDescription: "SwiftTranslate")
        }
        
        let menu = NSMenu()
        menu.addItem(NSMenuItem(title: "Translate Selection", action: #selector(triggerTranslation), keyEquivalent: ""))
        menu.addItem(NSMenuItem.separator())
        menu.addItem(NSMenuItem(title: "Preferences...", action: #selector(showSettings), keyEquivalent: ","))
        menu.addItem(NSMenuItem(title: "Quit SwiftTranslate", action: #selector(quitApp), keyEquivalent: "q"))
        
        statusBarItem?.menu = menu
    }
    
    private func setupHotkey() {
        hotkeyManager = HotkeyManager { [weak self] in
            DispatchQueue.main.async {
                self?.triggerTranslation()
            }
        }
        updateHotkeyRegistration()
        
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleHotkeyChanged),
            name: .hotkeyChanged,
            object: nil
        )
    }
    
    private func setupPopup() {
        popupController = PopupController()
    }
    
    @objc private func handleHotkeyChanged() {
        updateHotkeyRegistration()
    }
    
    private func updateHotkeyRegistration() {
        let prefs = Preferences.shared
        hotkeyManager?.register(keyCode: prefs.hotkeyCode, modifiers: prefs.hotkeyModifiers)
    }
    
    @objc public func triggerTranslation() {
        popupController?.showTranslation()
    }
    
    @objc public func showSettings() {
        if settingsWindow == nil {
            let settingsView = SettingsView()
            let hostingController = NSHostingController(rootView: settingsView)
            
            let window = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 450, height: 350),
                styleMask: [.titled, .closable, .miniaturizable],
                backing: .buffered,
                defer: false
            )
            window.title = "SwiftTranslate Preferences"
            window.contentViewController = hostingController
            window.isReleasedWhenClosed = false
            window.center()
            settingsWindow = window
        }
        
        settingsWindow?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
    
    @objc private func quitApp() {
        NSApp.terminate(nil)
    }
}
