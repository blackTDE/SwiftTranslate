import Foundation
import CryptoKit

public struct YoudaoTranslateProvider: TranslationProvider {
    public init() {}
    
    struct YoudaoResult: Codable {
        let errorCode: String
        let query: String?
        let translation: [String]?
        let l: String?
    }
    
    public func translate(
        text: String,
        source: Language?,
        target: Language
    ) async throws -> TranslationResult {
        let prefs = Preferences.shared
        let appKey = prefs.youdaoAppKey.trimmingCharacters(in: .whitespacesAndNewlines)
        let appSecret = prefs.youdaoAppSecret.trimmingCharacters(in: .whitespacesAndNewlines)
        
        guard !appKey.isEmpty, !appSecret.isEmpty else {
            throw NSError(
                domain: "YoudaoTranslate",
                code: 401,
                userInfo: [NSLocalizedDescriptionKey: "Youdao AppKey or AppSecret is missing. Please set them in Preferences."]
            )
        }
        
        let salt = UUID().uuidString
        let curtime = String(Int(Date().timeIntervalSince1970))
        
        let fromCode = source.map { youdaoLanguageCode(for: $0) } ?? "auto"
        let toCode = youdaoLanguageCode(for: target)
        
        // Sign v3 formula: appKey + input(q) + salt + curtime + appSecret
        let inputQ = youdaoInput(text)
        let signStr = appKey + inputQ + salt + curtime + appSecret
        let sign = sha256(signStr)
        
        var components = URLComponents(string: "https://openapi.youdao.com/api")!
        components.queryItems = [
            URLQueryItem(name: "q", value: text),
            URLQueryItem(name: "from", value: fromCode),
            URLQueryItem(name: "to", value: toCode),
            URLQueryItem(name: "appKey", value: appKey),
            URLQueryItem(name: "salt", value: salt),
            URLQueryItem(name: "sign", value: sign),
            URLQueryItem(name: "signType", value: "v3"),
            URLQueryItem(name: "curtime", value: curtime)
        ]
        
        guard let url = components.url else {
            throw NSError(
                domain: "YoudaoTranslate",
                code: 400,
                userInfo: [NSLocalizedDescriptionKey: "Failed to construct Youdao Translate URL."]
            )
        }
        
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        
        let (data, response) = try await URLSession.shared.data(for: request)
        
        guard let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 200 else {
            throw NSError(
                domain: "YoudaoTranslate",
                code: 500,
                userInfo: [NSLocalizedDescriptionKey: "Youdao Translation request failed."]
            )
        }
        
        let youdaoResult = try JSONDecoder().decode(YoudaoResult.self, from: data)
        
        if youdaoResult.errorCode != "0" {
            throw NSError(
                domain: "YoudaoTranslate",
                code: Int(youdaoResult.errorCode) ?? 500,
                userInfo: [NSLocalizedDescriptionKey: "Youdao API Error Code: \(youdaoResult.errorCode)"]
            )
        }
        
        guard let translationItems = youdaoResult.translation, !translationItems.isEmpty else {
            throw NSError(
                domain: "YoudaoTranslate",
                code: 500,
                userInfo: [NSLocalizedDescriptionKey: "No translation result returned from Youdao."]
            )
        }
        
        let translatedText = translationItems.joined(separator: "\n")
        
        // Parse detected language from "l" field (e.g. "en2zh-CHS")
        var detected: Language? = source
        if let lField = youdaoResult.l, let firstPart = lField.components(separatedBy: "2").first {
            let standardCode = firstPart == "zh-CHS" ? "zh" : firstPart
            detected = Language(rawValue: standardCode) ?? source
        }
        
        return TranslationResult(
            originalText: text,
            translatedText: translatedText,
            sourceLanguage: detected,
            targetLanguage: target
        )
    }
    
    private func youdaoLanguageCode(for lang: Language) -> String {
        switch lang {
        case .english: return "en"
        case .japanese: return "ja"
        case .chinese: return "zh-CHS"
        case .korean: return "ko"
        case .french: return "fr"
        case .german: return "de"
        case .spanish: return "es"
        }
    }
    
    private func youdaoInput(_ q: String) -> String {
        let len = q.count
        if len <= 20 {
            return q
        }
        let first10 = String(q.prefix(10))
        let last10 = String(q.suffix(10))
        return "\(first10)\(len)\(last10)"
    }
    
    private func sha256(_ string: String) -> String {
        let digest = SHA256.hash(data: string.data(using: .utf8) ?? Data())
        return digest.map { String(format: "%02hhx", $0) }.joined()
    }
}
