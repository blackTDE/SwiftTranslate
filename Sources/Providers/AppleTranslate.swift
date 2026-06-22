import Foundation

public struct AppleTranslateProvider: TranslationProvider {
    public init() {}
    
    public func translate(
        text: String,
        source: Language?,
        target: Language
    ) async throws -> TranslationResult {
        // The Apple Translation framework requires a SwiftUI view-based TranslationSession.
        // We throw a specific code (302) to notify the controller that the view should perform
        // the translation using its .translationTask modifier.
        throw NSError(
            domain: "AppleTranslate",
            code: 302,
            userInfo: [NSLocalizedDescriptionKey: "Apple Translate must run in a view session context."]
        )
    }
}
