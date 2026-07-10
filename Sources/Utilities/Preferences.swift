import Foundation
import Security
import Combine

public struct KeychainHelper {
    static let service = "com.ray.SwiftTranslate"
    
    public static func set(_ value: String, forKey key: String) {
        guard let data = value.data(using: .utf8) else { return }
        
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key,
            kSecValueData as String: data
        ]
        
        SecItemDelete(query as CFDictionary)
        SecItemAdd(query as CFDictionary, nil)
    }
    
    public static func get(forKey key: String) -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        
        var dataTypeRef: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &dataTypeRef)
        
        if status == errSecSuccess, let data = dataTypeRef as? Data {
            return String(data: data, encoding: .utf8)
        }
        return nil
    }
    
    public static func delete(forKey key: String) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key
        ]
        SecItemDelete(query as CFDictionary)
    }
}

public class Preferences: ObservableObject {
    public static let shared = Preferences()
    
    @Published public var targetLanguage: Language {
        didSet {
            UserDefaults.standard.set(targetLanguage.rawValue, forKey: "targetLanguage")
        }
    }
    
    @Published public var isBidirectional: Bool {
        didSet {
            UserDefaults.standard.set(isBidirectional, forKey: "isBidirectional")
        }
    }
    
    @Published public var bidirectionalLangA: Language {
        didSet {
            UserDefaults.standard.set(bidirectionalLangA.rawValue, forKey: "bidirectionalLangA")
        }
    }
    
    @Published public var bidirectionalLangB: Language {
        didSet {
            UserDefaults.standard.set(bidirectionalLangB.rawValue, forKey: "bidirectionalLangB")
        }
    }
    
    @Published public var provider: TranslationProviderType {
        didSet {
            UserDefaults.standard.set(provider.rawValue, forKey: "provider")
        }
    }
    
    @Published public var hotkeyCode: UInt32 {
        didSet {
            UserDefaults.standard.set(hotkeyCode, forKey: "hotkeyCode")
            NotificationCenter.default.post(name: .hotkeyChanged, object: nil)
        }
    }
    
    @Published public var hotkeyModifiers: UInt32 {
        didSet {
            UserDefaults.standard.set(hotkeyModifiers, forKey: "hotkeyModifiers")
            NotificationCenter.default.post(name: .hotkeyChanged, object: nil)
        }
    }
    
    public var openAIApiKey: String {
        get {
            KeychainHelper.get(forKey: "openAIApiKey") ?? ""
        }
        set {
            if newValue.isEmpty {
                KeychainHelper.delete(forKey: "openAIApiKey")
            } else {
                KeychainHelper.set(newValue, forKey: "openAIApiKey")
            }
            objectWillChange.send()
        }
    }
    
    @Published public var customLLMApiUrl: String {
        didSet {
            UserDefaults.standard.set(customLLMApiUrl, forKey: "customLLMApiUrl")
        }
    }
    
    @Published public var customLLMModel: String {
        didSet {
            UserDefaults.standard.set(customLLMModel, forKey: "customLLMModel")
        }
    }
    
    public var customLLMApiKey: String {
        get {
            KeychainHelper.get(forKey: "customLLMApiKey") ?? ""
        }
        set {
            if newValue.isEmpty {
                KeychainHelper.delete(forKey: "customLLMApiKey")
            } else {
                KeychainHelper.set(newValue, forKey: "customLLMApiKey")
            }
            objectWillChange.send()
        }
    }
    
    @Published public var baiduAppId: String {
        didSet {
            UserDefaults.standard.set(baiduAppId, forKey: "baiduAppId")
        }
    }
    
    public var baiduSecretKey: String {
        get {
            KeychainHelper.get(forKey: "baiduSecretKey") ?? ""
        }
        set {
            if newValue.isEmpty {
                KeychainHelper.delete(forKey: "baiduSecretKey")
            } else {
                KeychainHelper.set(newValue, forKey: "baiduSecretKey")
            }
            objectWillChange.send()
        }
    }
    
    @Published public var youdaoAppKey: String {
        didSet {
            UserDefaults.standard.set(youdaoAppKey, forKey: "youdaoAppKey")
        }
    }
    
    public var youdaoAppSecret: String {
        get {
            KeychainHelper.get(forKey: "youdaoAppSecret") ?? ""
        }
        set {
            if newValue.isEmpty {
                KeychainHelper.delete(forKey: "youdaoAppSecret")
            } else {
                KeychainHelper.set(newValue, forKey: "youdaoAppSecret")
            }
            objectWillChange.send()
        }
    }
    
    private init() {
        let langRaw = UserDefaults.standard.string(forKey: "targetLanguage") ?? Language.japanese.rawValue
        self.targetLanguage = Language(rawValue: langRaw) ?? .japanese
        
        self.isBidirectional = UserDefaults.standard.bool(forKey: "isBidirectional")
        
        let langARaw = UserDefaults.standard.string(forKey: "bidirectionalLangA") ?? Language.english.rawValue
        self.bidirectionalLangA = Language(rawValue: langARaw) ?? .english
        
        let langBRaw = UserDefaults.standard.string(forKey: "bidirectionalLangB") ?? Language.japanese.rawValue
        self.bidirectionalLangB = Language(rawValue: langBRaw) ?? .japanese
        
        let provRaw = UserDefaults.standard.string(forKey: "provider") ?? TranslationProviderType.google.rawValue
        self.provider = TranslationProviderType(rawValue: provRaw) ?? .google
        
        // Default hotkey: Option + Space (Option key Carbon modifier is 2048, Space keyCode is 49)
        self.hotkeyCode = UserDefaults.standard.object(forKey: "hotkeyCode") as? UInt32 ?? 49
        self.hotkeyModifiers = UserDefaults.standard.object(forKey: "hotkeyModifiers") as? UInt32 ?? 2048
        
        self.customLLMApiUrl = UserDefaults.standard.string(forKey: "customLLMApiUrl") ?? "http://localhost:11434/v1"
        self.customLLMModel = UserDefaults.standard.string(forKey: "customLLMModel") ?? "llama3"
        
        self.baiduAppId = UserDefaults.standard.string(forKey: "baiduAppId") ?? ""
        self.youdaoAppKey = UserDefaults.standard.string(forKey: "youdaoAppKey") ?? ""
    }
}

public extension Notification.Name {
    static let hotkeyChanged = Notification.Name("com.ray.SwiftTranslate.hotkeyChanged")
}
