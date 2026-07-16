# SwiftTranslate 🌐

SwiftTranslate is a lightweight, high-performance macOS global translation utility. Inspired by **PopClip**, **Raycast Translate**, and **Apple Translate**, it is optimized for speed, has a minimal memory footprint, and supports a keyboard-first workflow.

## Screenshots

<p align="center">
  <img src="screenshots/translation_card.png" width="380" alt="Translation Card"/>
  <img src="screenshots/settings.png" width="380" alt="Preferences Settings"/>
</p>

## Features

- ⚡ **Global Text Translation**: Select text anywhere on macOS and press `⌥ + Space` (Option + Space) to translate.
- 🪟 **Floating NSPanel UI**: A premium glassmorphic overlay pops up instantly near your cursor and closes automatically with `Esc` or when clicking away.
- 📋 **Seamless Keyboard Workflow**: Press `Enter` to copy the translated result and auto-close the popup.
- ✍️ **Manual Input & Real-time Re-translation**: Edit the source text directly inside the card and press `Enter` to translate.
- 🌐 **Interactive Language Pickers**: Click the source or target language dropdowns directly in the card header to change languages on-the-fly.
- 🔄 **Bidirectional Translation**: Pair two languages (e.g. English <-> Chinese) to translate between them automatically depending on screen language detection.
- ⚙️ **Configurable Providers**:
  - **Google Translate**: Keyless, extremely fast translation.
  - **OpenAI**: High-quality translation via `gpt-4o-mini` (stored securely in macOS Keychain).
  - **Apple Translate**: On-device native translation (requires macOS 15.0+).
  - **Custom LLM**: Run translation through local endpoints (e.g. Ollama, LM Studio) or custom remote endpoints.
  - **Baidu Translate**: Key-based translation via Baidu Translate Open Platform API.
  - **Youdao Translate**: Key-based translation via Youdao AI Cloud API.
- 🚀 **Launch at Login**: Native launch integration using `SMAppService`.

---

## Prerequisites

- **macOS 14.0+**
- **Command Line Tools** (Swift 6.0+)

---

## Building and Installing

SwiftTranslate uses a lightweight custom shell script to compile and package itself into a standard macOS application bundle without requiring a full Xcode installation.

1. **Clone the repository** (or navigate to the workspace directory):
   ```bash
   cd /Users/ray/git-repo/g_trans
   ```

2. **Run the build script**:
   ```bash
   ./build.sh
   ```
   This will compile the Swift source files and output the compiled application bundle at `build/SwiftTranslate.app`.

3. **Install the Application**:
   Move `SwiftTranslate.app` to your `/Applications/` folder:
   ```bash
   mv build/SwiftTranslate.app /Applications/
   ```

---

## Testing & Usage

Follow these steps to run and test SwiftTranslate:

1. **Launch the app**:
   ```bash
   open /Applications/SwiftTranslate.app
   ```
   *(Or double-click it in Finder. Since it is configured as a background agent app with `LSUIElement`, you will see a character-book-closed translation icon appear in your macOS menu bar, and no Dock icon will be shown).*

2. **Grant Accessibility Permissions** (Recommended for the best experience):
   - To read text directly from active applications, SwiftTranslate will check for Accessibility permissions.
   - If not yet enabled, macOS will prompt you, or you can go to `System Settings` ➔ `Privacy & Security` ➔ `Accessibility` and toggle the switch for `SwiftTranslate`.
   - *Note: If accessibility permission is missing or denied, SwiftTranslate automatically falls back to simulating a `Cmd+C` keystroke to capture your selection via the general clipboard.*

3. **Trigger Translation**:
   - Go to any application (e.g., Safari, VSCode, Notes), highlight/select some text, and press the hotkey:
     ```text
     ⌥ + Space (Option + Space)
     ```
   - The translation panel will pop up right below your mouse cursor.

4. **Interact with the Popup**:
   - **Copy**: Press `Enter` (or click `Copy`) to copy the translation and dismiss the popup.
   - **Dismiss**: Press `Esc` (or click `Close` or click outside the popup) to close it.
   - **Preferences**: Click the gear icon (or click "Preferences..." in the menu bar status icon) to configure settings.

5. **Modify Settings**:
   - Open settings to configure target language, update shortcut key bindings, select translation service providers, or input your OpenAI API Key.

---

## Code Architecture

- **App Lifecycle**: [AppEntry.swift](file:///Users/ray/git-repo/g_trans/Sources/App/AppEntry.swift)
- **Configuration & Preferences**: [Preferences.swift](file:///Users/ray/git-repo/g_trans/Sources/Utilities/Preferences.swift)
- **Global Hotkey Manager**: [HotkeyManager.swift](file:///Users/ray/git-repo/g_trans/Sources/Hotkey/HotkeyManager.swift)
- **Selection Capture Reader**: [SelectionReader.swift](file:///Users/ray/git-repo/g_trans/Sources/Selection/SelectionReader.swift)
- **Floating Panel**: [TranslationPanel.swift](file:///Users/ray/git-repo/g_trans/Sources/Popup/TranslationPanel.swift)
- **UI State Controller**: [PopupController.swift](file:///Users/ray/git-repo/g_trans/Sources/Popup/PopupController.swift)
- **Glassmorphic Popup View**: [TranslationPopupView.swift](file:///Users/ray/git-repo/g_trans/Sources/Popup/TranslationPopupView.swift)
- **Preferences Panel View**: [SettingsView.swift](file:///Users/ray/git-repo/g_trans/Sources/Settings/SettingsView.swift)
- **Translation Services**:
  - [GoogleTranslate.swift](file:///Users/ray/git-repo/g_trans/Sources/Providers/GoogleTranslate.swift)
  - [OpenAI.swift](file:///Users/ray/git-repo/g_trans/Sources/Providers/OpenAI.swift)
  - [AppleTranslate.swift](file:///Users/ray/git-repo/g_trans/Sources/Providers/AppleTranslate.swift)
  - [BaiduTranslate.swift](file:///Users/ray/git-repo/g_trans/Sources/Providers/BaiduTranslate.swift)
  - [YoudaoTranslate.swift](file:///Users/ray/git-repo/g_trans/Sources/Providers/YoudaoTranslate.swift)
  - [CustomLLM.swift](file:///Users/ray/git-repo/g_trans/Sources/Providers/CustomLLM.swift)

---

## License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.
