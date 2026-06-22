import Foundation

public struct CustomLLMProvider: TranslationProvider {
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
    
    struct TranslationResultJSON: Codable {
        let translatedText: String
        let detectedLanguageCode: String
    }
    
    public func translate(
        text: String,
        source: Language?,
        target: Language
    ) async throws -> TranslationResult {
        let prefs = Preferences.shared
        let baseUrl = prefs.customLLMApiUrl.trimmingCharacters(in: .whitespacesAndNewlines)
        let modelName = prefs.customLLMModel.trimmingCharacters(in: .whitespacesAndNewlines)
        let apiKey = prefs.customLLMApiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        
        guard !baseUrl.isEmpty else {
            throw NSError(
                domain: "CustomLLM",
                code: 400,
                userInfo: [NSLocalizedDescriptionKey: "Custom LLM API URL is missing. Please set it in Preferences."]
            )
        }
        
        // Build correct /chat/completions endpoint URL
        var endpoint = baseUrl
        if !endpoint.hasSuffix("/chat/completions") {
            if endpoint.hasSuffix("/") {
                endpoint += "chat/completions"
            } else {
                endpoint += "/chat/completions"
            }
        }
        
        guard let url = URL(string: endpoint) else {
            throw NSError(
                domain: "CustomLLM",
                code: 400,
                userInfo: [NSLocalizedDescriptionKey: "Invalid Custom LLM API URL."]
            )
        }
        
        let targetLanguageName = target.name
        let systemPrompt = "You are a professional translation utility. Translate the user's text to \(targetLanguageName). Auto-detect the source language. Respond ONLY with a valid JSON object matching this schema: {\"translatedText\": \"string\", \"detectedLanguageCode\": \"two-letter ISO-639-1 code like en, ja, zh, ko, fr, de, es\"}."
        
        let messages = [
            Message(role: "system", content: systemPrompt),
            Message(role: "user", content: text)
        ]
        
        // We include JSON response format (standard for OpenAI-compatible endpoints)
        let requestBody = ChatRequest(
            model: modelName,
            messages: messages,
            responseFormat: ResponseFormat(type: "json_object")
        )
        
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if !apiKey.isEmpty {
            request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        }
        request.httpBody = try JSONEncoder().encode(requestBody)
        
        let (data, response) = try await URLSession.shared.data(for: request)
        
        guard let httpResponse = response as? HTTPURLResponse else {
            throw NSError(
                domain: "CustomLLM",
                code: 500,
                userInfo: [NSLocalizedDescriptionKey: "Invalid server response received."]
            )
        }
        
        if httpResponse.statusCode != 200 {
            let errorMsg = String(data: data, encoding: .utf8) ?? "HTTP status \(httpResponse.statusCode)"
            throw NSError(
                domain: "CustomLLM",
                code: httpResponse.statusCode,
                userInfo: [NSLocalizedDescriptionKey: "Custom LLM API Error: \(errorMsg)"]
            )
        }
        
        let chatResponse = try JSONDecoder().decode(ChatResponse.self, from: data)
        guard let responseContent = chatResponse.choices.first?.message.content else {
            throw NSError(
                domain: "CustomLLM",
                code: 500,
                userInfo: [NSLocalizedDescriptionKey: "Empty completion result returned."]
            )
        }
        
        // Robust cleaning of the response JSON string
        var cleanJsonString = responseContent.trimmingCharacters(in: .whitespacesAndNewlines)
        if cleanJsonString.hasPrefix("```json") {
            cleanJsonString = cleanJsonString.replacingOccurrences(of: "```json", with: "")
            if cleanJsonString.hasSuffix("```") {
                cleanJsonString = String(cleanJsonString.dropLast(3))
            }
        } else if cleanJsonString.hasPrefix("```") {
            cleanJsonString = cleanJsonString.replacingOccurrences(of: "```", with: "")
            if cleanJsonString.hasSuffix("```") {
                cleanJsonString = String(cleanJsonString.dropLast(3))
            }
        }
        cleanJsonString = cleanJsonString.trimmingCharacters(in: .whitespacesAndNewlines)
        
        guard let rawJsonData = cleanJsonString.data(using: .utf8) else {
            throw NSError(
                domain: "CustomLLM",
                code: 500,
                userInfo: [NSLocalizedDescriptionKey: "Encoding error in payload."]
            )
        }
        
        let parsedResult = try JSONDecoder().decode(TranslationResultJSON.self, from: rawJsonData)
        let detected = Language(rawValue: parsedResult.detectedLanguageCode.lowercased())
        
        return TranslationResult(
            originalText: text,
            translatedText: parsedResult.translatedText,
            sourceLanguage: detected,
            targetLanguage: target
        )
    }
}
