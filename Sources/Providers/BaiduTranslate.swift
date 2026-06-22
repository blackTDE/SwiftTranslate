import Foundation
import CryptoKit

public struct BaiduTranslateProvider: TranslationProvider {
    public init() {}
    
    struct BaiduResult: Codable {
        let from: String
        let to: String
        let transResult: [TransItem]?
        let errorCode: String?
        let errorMsg: String?
        
        enum CodingKeys: String, CodingKey {
            case from, to
            case transResult = "trans_result"
            case errorCode = "error_code"
            case errorMsg = "error_msg"
        }
        
        struct TransItem: Codable {
            let src: String
            let dst: String
        }
    }
    
    public func translate(
        text: String,
        source: Language?,
        target: Language
    ) async throws -> TranslationResult {
        let prefs = Preferences.shared
        let appId = prefs.baiduAppId.trimmingCharacters(in: .whitespacesAndNewlines)
        let secretKey = prefs.baiduSecretKey.trimmingCharacters(in: .whitespacesAndNewlines)
        
        guard !appId.isEmpty, !secretKey.isEmpty else {
            throw NSError(
                domain: "BaiduTranslate",
                code: 401,
                userInfo: [NSLocalizedDescriptionKey: "Baidu AppID or Secret Key is missing. Please set them in Preferences."]
            )
        }
        
        let salt = String(Int.random(in: 100000...999999))
        let fromCode = source.map { baiduLanguageCode(for: $0) } ?? "auto"
        let toCode = baiduLanguageCode(for: target)
        
        // Signature formula: appid + q + salt + securityKey
        let signStr = appId + text + salt + secretKey
        let sign = md5(signStr)
        
        guard let encodedText = text.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) else {
            throw NSError(
                domain: "BaiduTranslate",
                code: 400,
                userInfo: [NSLocalizedDescriptionKey: "Failed to URL-encode search text."]
            )
        }
        
        let urlString = "https://fanyi-api.baidu.com/api/trans/vip/translate?q=\(encodedText)&from=\(fromCode)&to=\(toCode)&appid=\(appId)&salt=\(salt)&sign=\(sign)"
        
        guard let url = URL(string: urlString) else {
            throw NSError(
                domain: "BaiduTranslate",
                code: 400,
                userInfo: [NSLocalizedDescriptionKey: "Invalid Baidu API endpoint URL."]
            )
        }
        
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        
        let (data, response) = try await URLSession.shared.data(for: request)
        
        guard let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 200 else {
            throw NSError(
                domain: "BaiduTranslate",
                code: 500,
                userInfo: [NSLocalizedDescriptionKey: "Baidu API server request failed."]
            )
        }
        
        let baiduResult = try JSONDecoder().decode(BaiduResult.self, from: data)
        
        if let errorCode = baiduResult.errorCode, errorCode != "52000" {
            let errorMsg = baiduResult.errorMsg ?? "Error Code \(errorCode)"
            throw NSError(
                domain: "BaiduTranslate",
                code: Int(errorCode) ?? 500,
                userInfo: [NSLocalizedDescriptionKey: "Baidu API Response Error: \(errorMsg)"]
            )
        }
        
        guard let items = baiduResult.transResult, !items.isEmpty else {
            throw NSError(
                domain: "BaiduTranslate",
                code: 500,
                userInfo: [NSLocalizedDescriptionKey: "Missing translation results in Baidu payload."]
            )
        }
        
        let translatedText = items.map { $0.dst }.joined(separator: "\n")
        
        // Map Baidu's custom codes back to raw values if matched
        let detectedRawCode = baiduResult.from == "jp" ? "ja" : (baiduResult.from == "kor" ? "ko" : (baiduResult.from == "fra" ? "fr" : (baiduResult.from == "spa" ? "es" : baiduResult.from)))
        let detected = Language(rawValue: detectedRawCode) ?? source
        
        return TranslationResult(
            originalText: text,
            translatedText: translatedText,
            sourceLanguage: detected,
            targetLanguage: target
        )
    }
    
    private func baiduLanguageCode(for lang: Language) -> String {
        switch lang {
        case .english: return "en"
        case .japanese: return "jp"
        case .chinese: return "zh"
        case .korean: return "kor"
        case .french: return "fra"
        case .german: return "de"
        case .spanish: return "spa"
        }
    }
    
    private func md5(_ string: String) -> String {
        let digest = Insecure.MD5.hash(data: string.data(using: .utf8) ?? Data())
        return digest.map { String(format: "%02hhx", $0) }.joined()
    }
}
