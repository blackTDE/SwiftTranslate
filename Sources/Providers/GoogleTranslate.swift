import Foundation

public struct GoogleTranslateProvider: TranslationProvider {
    public init() {}
    
    public func translate(
        text: String,
        source: Language?,
        target: Language
    ) async throws -> TranslationResult {
        let sourceCode = source?.rawValue ?? "auto"
        let targetCode = target.rawValue
        
        guard let encodedText = text.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) else {
            throw NSError(
                domain: "GoogleTranslate",
                code: 400,
                userInfo: [NSLocalizedDescriptionKey: "Failed to encode search text."]
            )
        }
        
        let urlString = "https://translate.googleapis.com/translate_a/single?client=gtx&sl=\(sourceCode)&tl=\(targetCode)&dt=t&q=\(encodedText)"
        guard let url = URL(string: urlString) else {
            throw NSError(
                domain: "GoogleTranslate",
                code: 400,
                userInfo: [NSLocalizedDescriptionKey: "Invalid URL generated."]
            )
        }
        
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        // Set standard user agent to avoid rate limit blocks
        request.setValue("Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36", forHTTPHeaderField: "User-Agent")
        
        let (data, response) = try await URLSession.shared.data(for: request)
        
        guard let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 200 else {
            throw NSError(
                domain: "GoogleTranslate",
                code: 500,
                userInfo: [NSLocalizedDescriptionKey: "Google Translate API responded with error."]
            )
        }
        
        // Parse Google Translate format: [[[translatedText, originalText, ...], ...], null, detectedSourceLanguageCode]
        guard let json = try JSONSerialization.jsonObject(with: data, options: []) as? [Any] else {
            throw NSError(
                domain: "GoogleTranslate",
                code: 500,
                userInfo: [NSLocalizedDescriptionKey: "Unable to parse JSON response from Google."]
            )
        }
        
        guard !json.isEmpty, let segments = json[0] as? [[Any]] else {
            throw NSError(
                domain: "GoogleTranslate",
                code: 500,
                userInfo: [NSLocalizedDescriptionKey: "Missing segments in translation data."]
            )
        }
        
        var translatedText = ""
        for segment in segments {
            if !segment.isEmpty, let part = segment[0] as? String {
                translatedText += part
            }
        }
        
        var detectedLang: Language? = nil
        if json.count > 2, let langCode = json[2] as? String {
            // Trim regional specifiers if any, e.g. "en-US" to "en"
            let primaryCode = langCode.split(separator: "-").first.map(String.init) ?? langCode
            detectedLang = Language(rawValue: primaryCode)
        }
        
        return TranslationResult(
            originalText: text,
            translatedText: translatedText,
            sourceLanguage: detectedLang,
            targetLanguage: target
        )
    }
}
