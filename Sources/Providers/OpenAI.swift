import Foundation

public struct OpenAITranslateProvider: TranslationProvider {
    public init() {}
    
    struct ChatRequest: Codable {
        let model: String
        let messages: [Message]
        let responseFormat: ResponseFormat?
        
        enum CodingKeys: String, CodingKey {
            case model, messages
            case responseFormat = "response_format"
        }
    }
    
    struct Message: Codable {
        let role: String
        let content: String
    }
    
    struct ResponseFormat: Codable {
        let type: String
    }
    
    struct ChatResponse: Codable {
        struct Choice: Codable {
            struct Message: Codable {
                let content: String
            }
            let message: Message
        }
        let choices: [Choice]
    }
    
    struct OpenAIResult: Codable {
        let translatedText: String
        let detectedLanguageCode: String
    }
    
    public func translate(
        text: String,
        source: Language?,
        target: Language
    ) async throws -> TranslationResult {
        let apiKey = Preferences.shared.openAIApiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !apiKey.isEmpty else {
            throw NSError(
                domain: "OpenAI",
                code: 401,
                userInfo: [NSLocalizedDescriptionKey: "OpenAI API Key is missing. Please enter it in Preferences."]
            )
        }
        
        let targetLanguageName = target.name
        let systemPrompt = "You are a professional translation utility. Translate the user's text to \(targetLanguageName). Auto-detect the source language. Respond ONLY with a valid JSON object matching this schema: {\"translatedText\": \"string\", \"detectedLanguageCode\": \"two-letter ISO-639-1 code like en, ja, zh, ko, fr, de, es\"}."
        
        let messages = [
            Message(role: "system", content: systemPrompt),
            Message(role: "user", content: text)
        ]
        
        let requestBody = ChatRequest(
            model: "gpt-4o-mini",
            messages: messages,
            responseFormat: ResponseFormat(type: "json_object")
        )
        
        let url = URL(string: "https://api.openai.com/v1/chat/completions")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        request.httpBody = try JSONEncoder().encode(requestBody)
        
        let (data, response) = try await URLSession.shared.data(for: request)
        
        guard let httpResponse = response as? HTTPURLResponse else {
            throw NSError(
                domain: "OpenAI",
                code: 500,
                userInfo: [NSLocalizedDescriptionKey: "Invalid server response received."]
            )
        }
        
        if httpResponse.statusCode != 200 {
            let errorMsg = String(data: data, encoding: .utf8) ?? "HTTP status \(httpResponse.statusCode)"
            throw NSError(
                domain: "OpenAI",
                code: httpResponse.statusCode,
                userInfo: [NSLocalizedDescriptionKey: "OpenAI API Error: \(errorMsg)"]
            )
        }
        
        let chatResponse = try JSONDecoder().decode(ChatResponse.self, from: data)
        guard let responseContent = chatResponse.choices.first?.message.content else {
            throw NSError(
                domain: "OpenAI",
                code: 500,
                userInfo: [NSLocalizedDescriptionKey: "Empty completion result returned."]
            )
        }
        
        guard let rawJsonData = responseContent.data(using: .utf8) else {
            throw NSError(
                domain: "OpenAI",
                code: 500,
                userInfo: [NSLocalizedDescriptionKey: "Encoding error in payload."]
            )
        }
        
        let parsedResult = try JSONDecoder().decode(OpenAIResult.self, from: rawJsonData)
        let detected = Language(rawValue: parsedResult.detectedLanguageCode.lowercased())
        
        return TranslationResult(
            originalText: text,
            translatedText: parsedResult.translatedText,
            sourceLanguage: detected,
            targetLanguage: target
        )
    }
}
