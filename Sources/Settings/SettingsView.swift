import SwiftUI
import ServiceManagement

public struct LaunchAtLoginHelper {
    public static var isEnabled: Bool {
        get {
            if #available(macOS 13.0, *) {
                return SMAppService.mainApp.status == .enabled
            }
            return false
        }
        set {
            if #available(macOS 13.0, *) {
                do {
                    if newValue {
                        try SMAppService.mainApp.register()
                    } else {
                        try SMAppService.mainApp.unregister()
                    }
                } catch {
                    print("Failed to toggle Launch at Login: \(error.localizedDescription)")
                }
            }
        }
    }
}

public struct SettingsView: View {
    @StateObject private var prefs = Preferences.shared
    
    @State private var launchAtLogin = LaunchAtLoginHelper.isEnabled
    @State private var openAIApiKey = Preferences.shared.openAIApiKey
    @State private var customLLMApiKey = Preferences.shared.customLLMApiKey
    @State private var baiduSecretKey = Preferences.shared.baiduSecretKey
    @State private var youdaoAppSecret = Preferences.shared.youdaoAppSecret
    
    // Available shortcuts
    private let availableModifiers = [
        (name: "Option (⌥)", val: UInt32(2048)),
        (name: "Command (⌘)", val: UInt32(256)),
        (name: "Control (⌃)", val: UInt32(4096)),
        (name: "Shift (⇧)", val: UInt32(512))
    ]
    
    private let availableKeys = [
        (name: "Space", code: UInt32(49)),
        (name: "T", code: UInt32(17)),
        (name: "G", code: UInt32(5)),
        (name: "X", code: UInt32(7)),
        (name: "Z", code: UInt32(6))
    ]
    
    public init() {}
    
    public var body: some View {
        Form {
            Section(header: Text("General Settings").font(.headline)) {
                // Bidirectional Translation Toggle
                Toggle("Bidirectional Translation", isOn: $prefs.isBidirectional)
                    .help("Set two languages to translate between each other automatically based on detection.")
                
                if prefs.isBidirectional {
                    HStack {
                        Picker("Language A:", selection: $prefs.bidirectionalLangA) {
                            ForEach(Language.allCases) { lang in
                                Text(lang.name).tag(lang)
                            }
                        }
                        .pickerStyle(.menu)
                        
                        Picker("Language B:", selection: $prefs.bidirectionalLangB) {
                            ForEach(Language.allCases) { lang in
                                Text(lang.name).tag(lang)
                            }
                        }
                        .pickerStyle(.menu)
                    }
                } else {
                    // Target Language
                    Picker("Target Language:", selection: $prefs.targetLanguage) {
                        ForEach(Language.allCases) { lang in
                            Text(lang.name).tag(lang)
                        }
                    }
                    .pickerStyle(.menu)
                    .help("Select the default language to translate selection into.")
                }
                
                // Hotkey Configuration
                HStack(spacing: 8) {
                    Picker("Shortcut Modifier:", selection: $prefs.hotkeyModifiers) {
                        ForEach(availableModifiers, id: \.val) { mod in
                            Text(mod.name).tag(mod.val)
                        }
                    }
                    
                    Picker("Key:", selection: $prefs.hotkeyCode) {
                        ForEach(availableKeys, id: \.code) { key in
                            Text(key.name).tag(key.code)
                        }
                    }
                }
                .help("Select key combination to trigger translation globally.")
                
                // Launch at Login
                Toggle("Launch at Login", isOn: $launchAtLogin)
                    .onChange(of: launchAtLogin) { oldValue, newValue in
                        LaunchAtLoginHelper.isEnabled = newValue
                    }
            }
            .padding(.bottom, 10)
            
            Section(header: Text("Translation Service").font(.headline)) {
                // Provider Selection
                Picker("Provider:", selection: $prefs.provider) {
                    ForEach(TranslationProviderType.allCases) { type in
                        Text(type.name).tag(type)
                    }
                }
                .pickerStyle(.radioGroup)
                
                // Provider Specific Controls
                if prefs.provider == .openAI {
                    VStack(alignment: .leading, spacing: 4) {
                        SecureField("OpenAI API Key:", text: $openAIApiKey)
                            .textFieldStyle(.roundedBorder)
                            .frame(width: 300)
                            .onChange(of: openAIApiKey) { oldValue, newValue in
                                prefs.openAIApiKey = newValue
                            }
                        Text("API Key is saved securely in the macOS Keychain.")
                            .font(.system(size: 10))
                            .foregroundColor(.secondary)
                    }
                    .padding(.leading, 20)
                }
                
                if prefs.provider == .apple {
                    Text("Requires macOS 15.0+. Downloads language packs automatically as needed on-device.")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                        .padding(.leading, 20)
                }
                
                if prefs.provider == .customLLM {
                    VStack(alignment: .leading, spacing: 6) {
                        VStack(alignment: .leading, spacing: 2) {
                            HStack {
                                Text("API URL:")
                                    .frame(width: 90, alignment: .trailing)
                                TextField("Enter Base URL", text: $prefs.customLLMApiUrl)
                                    .textFieldStyle(.roundedBorder)
                                    .frame(width: 300)
                            }
                            Text("e.g. http://localhost:11434/v1 or any OpenAI compatible endpoint")
                                .font(.system(size: 10))
                                .foregroundColor(.secondary)
                                .padding(.leading, 95)
                        }
                        
                        HStack {
                            Text("Model Name:")
                                .frame(width: 90, alignment: .trailing)
                            TextField("e.g. llama3", text: $prefs.customLLMModel)
                                .textFieldStyle(.roundedBorder)
                                .frame(width: 300)
                        }
                        
                        HStack {
                            Text("API Key:")
                                .frame(width: 90, alignment: .trailing)
                            SecureField("Optional Key", text: $customLLMApiKey)
                                .textFieldStyle(.roundedBorder)
                                .frame(width: 300)
                                .onChange(of: customLLMApiKey) { oldValue, newValue in
                                    prefs.customLLMApiKey = newValue
                                }
                        }
                        
                        Text("Supports local models (Ollama, LM Studio) and remote endpoints.")
                            .font(.system(size: 10))
                            .foregroundColor(.secondary)
                            .padding(.leading, 95)
                    }
                    .padding(.leading, 20)
                }
                
                if prefs.provider == .baidu {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text("App ID:")
                                .frame(width: 90, alignment: .trailing)
                            TextField("Baidu App ID", text: $prefs.baiduAppId)
                                .textFieldStyle(.roundedBorder)
                                .frame(width: 300)
                        }
                        
                        HStack {
                            Text("Secret Key:")
                                .frame(width: 90, alignment: .trailing)
                            SecureField("Baidu Secret Key", text: $baiduSecretKey)
                                .textFieldStyle(.roundedBorder)
                                .frame(width: 300)
                                .onChange(of: baiduSecretKey) { oldValue, newValue in
                                    prefs.baiduSecretKey = newValue
                                }
                        }
                        
                        HStack {
                            Spacer()
                                .frame(width: 95)
                            Button(action: {
                                if let url = URL(string: "https://api.fanyi.baidu.com") {
                                    NSWorkspace.shared.open(url)
                                }
                            }) {
                                HStack(spacing: 4) {
                                    Image(systemName: "questionmark.circle")
                                    Text("Baidu Console & Documentation")
                                }
                                .foregroundColor(.blue)
                            }
                            .buttonStyle(.link)
                            .font(.system(size: 11))
                        }
                    }
                    .padding(.leading, 20)
                }
                
                if prefs.provider == .youdao {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text("App Key:")
                                .frame(width: 90, alignment: .trailing)
                            TextField("Youdao App Key", text: $prefs.youdaoAppKey)
                                .textFieldStyle(.roundedBorder)
                                .frame(width: 300)
                        }
                        
                        HStack {
                            Text("App Secret:")
                                .frame(width: 90, alignment: .trailing)
                            SecureField("Youdao App Secret", text: $youdaoAppSecret)
                                .textFieldStyle(.roundedBorder)
                                .frame(width: 300)
                                .onChange(of: youdaoAppSecret) { oldValue, newValue in
                                    prefs.youdaoAppSecret = newValue
                                }
                        }
                        
                        HStack {
                            Spacer()
                                .frame(width: 95)
                            Button(action: {
                                if let url = URL(string: "https://ai.youdao.com") {
                                    NSWorkspace.shared.open(url)
                                }
                            }) {
                                HStack(spacing: 4) {
                                    Image(systemName: "questionmark.circle")
                                    Text("Youdao Console & Documentation")
                                }
                                .foregroundColor(.blue)
                            }
                            .buttonStyle(.link)
                            .font(.system(size: 11))
                        }
                    }
                    .padding(.leading, 20)
                }
            }
        }
        .padding(20)
        .frame(width: 450, height: 480)
    }
}
