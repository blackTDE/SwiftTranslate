import Foundation

public enum Language: String, CaseIterable, Codable, Identifiable {
    case english = "en"
    case japanese = "ja"
    case chinese = "zh"
    case korean = "ko"
    case french = "fr"
    case german = "de"
    case spanish = "es"
    
    public var id: String { self.rawValue }
    
    public var name: String {
        switch self {
        case .english: return "English"
        case .japanese: return "Japanese"
        case .chinese: return "Chinese"
        case .korean: return "Korean"
        case .french: return "French"
        case .german: return "German"
        case .spanish: return "Spanish"
        }
    }
}

public struct TranslationResult: Codable, Equatable {
    public let originalText: String
    public let translatedText: String
    public let sourceLanguage: Language?
    public let targetLanguage: Language
    
    public init(originalText: String, translatedText: String, sourceLanguage: Language?, targetLanguage: Language) {
        self.originalText = originalText
        self.translatedText = translatedText
        self.sourceLanguage = sourceLanguage
        self.targetLanguage = targetLanguage
    }
}

public enum TranslationProviderType: String, CaseIterable, Codable, Identifiable {
    case google = "google"
    case openAI = "openai"
    case apple = "apple"
    case customLLM = "custom_llm"
    case baidu = "baidu"
    case youdao = "youdao"
    
    public var id: String { self.rawValue }
    
    public var name: String {
        switch self {
        case .google: return "Google Translate"
        case .openAI: return "OpenAI"
        case .apple: return "Apple Translate (On-Device)"
        case .customLLM: return "Custom LLM (OpenAI Compatible)"
        case .baidu: return "Baidu Translate (百度翻译)"
        case .youdao: return "Youdao Translate (有道翻译)"
        }
    }
}

public protocol TranslationProvider {
    func translate(
        text: String,
        source: Language?,
        target: Language
    ) async throws -> TranslationResult
}
