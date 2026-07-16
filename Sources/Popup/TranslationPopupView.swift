import SwiftUI

#if canImport(Translation)
import Translation
#endif

public enum TranslationState: Equatable {
    case readingText
    case translating(text: String, source: Language?, target: Language)
    case completed(text: String, result: TranslationResult)
    case error(text: String, message: String)
    case noTextSelected
    case accessibilityPermissionMissing
}

struct VisualEffectView: NSViewRepresentable {
    var material: NSVisualEffectView.Material
    var blendingMode: NSVisualEffectView.BlendingMode
    
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = material
        view.blendingMode = blendingMode
        view.state = .active
        return view
    }
    
    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        nsView.material = material
        nsView.blendingMode = blendingMode
    }
}

public struct TranslationPopupView: View {
    public var state: TranslationState
    public var onCopy: () -> Void
    public var onRetry: () -> Void
    public var onClose: () -> Void
    public var onSettings: () -> Void
    public var onSourceLanguageChanged: (Language) -> Void
    public var onTargetLanguageChanged: (Language) -> Void
    public var onTranslateText: (String) -> Void
    public var onAppleTranslationCompleted: ((TranslationResult) -> Void)? = nil
    public var onAppleTranslationError: ((Error) -> Void)? = nil
    
    @State private var isCopyHovered = false
    @State private var isRetryHovered = false
    @State private var isSettingsHovered = false
    @State private var isCloseHovered = false
    @State private var editableText = ""
    
    public init(
        state: TranslationState,
        onCopy: @escaping () -> Void,
        onRetry: @escaping () -> Void,
        onClose: @escaping () -> Void,
        onSettings: @escaping () -> Void,
        onSourceLanguageChanged: @escaping (Language) -> Void,
        onTargetLanguageChanged: @escaping (Language) -> Void,
        onTranslateText: @escaping (String) -> Void,
        onAppleTranslationCompleted: ((TranslationResult) -> Void)? = nil,
        onAppleTranslationError: ((Error) -> Void)? = nil
    ) {
        self.state = state
        self.onCopy = onCopy
        self.onRetry = onRetry
        self.onClose = onClose
        self.onSettings = onSettings
        self.onSourceLanguageChanged = onSourceLanguageChanged
        self.onTargetLanguageChanged = onTargetLanguageChanged
        self.onTranslateText = onTranslateText
        self.onAppleTranslationCompleted = onAppleTranslationCompleted
        self.onAppleTranslationError = onAppleTranslationError
    }
    
    public var body: some View {
        VStack(spacing: 0) {
            // Header: Languages Info
            headerView
            
            Divider()
                .background(Color.white.opacity(0.15))
            
            // Content Body
            bodyContent
                .frame(maxHeight: .infinity)
            
            Divider()
                .background(Color.white.opacity(0.15))
            
            // Footer: Controls
            footerView
        }
        .frame(width: 320, height: 200)
        .background(
            VisualEffectView(material: .hudWindow, blendingMode: .behindWindow)
                .clipShape(RoundedRectangle(cornerRadius: 16))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(
                    LinearGradient(
                        colors: [Color.white.opacity(0.2), Color.white.opacity(0.05)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1
                )
        )
        .preferredColorScheme(.dark)
        .appleTranslation(
            enabled: isAppleTranslationActive,
            text: textToTranslate,
            source: sourceLanguage,
            target: targetLanguage,
            onCompleted: { result in
                onAppleTranslationCompleted?(result)
            },
            onError: { error in
                onAppleTranslationError?(error)
            }
        )
        .onAppear {
            initializeEditableText()
        }
        .onChange(of: state) { oldValue, newValue in
            initializeEditableText()
        }
    }
    
    private func initializeEditableText() {
        switch state {
        case .completed(let original, _):
            editableText = original
        case .translating(let text, _, _):
            editableText = text
        case .error(let text, _):
            editableText = text
        default:
            break
        }
    }
    
    private var isAppleTranslationActive: Bool {
        if case .translating(_, _, _) = state, Preferences.shared.provider == .apple {
            return true
        }
        return false
    }
    
    private var textToTranslate: String {
        switch state {
        case .translating(let text, _, _):
            return text
        default:
            return ""
        }
    }
    
    private var sourceLanguage: Language? {
        switch state {
        case .translating(_, let source, _):
            return source
        default:
            return nil
        }
    }
    
    private var targetLanguage: Language {
        switch state {
        case .translating(_, _, let target):
            return target
        default:
            return Preferences.shared.targetLanguage
        }
    }
    
    private var headerView: some View {
        HStack {
            Image(systemName: "character.bubble")
                .foregroundColor(.blue)
                .font(.system(size: 13, weight: .semibold))
            
            Group {
                switch state {
                case .readingText:
                    Text("Reading selection...")
                case .translating(_, _, _):
                    Text("Translating...")
                case .completed(_, let result):
                    HStack(spacing: 4) {
                        Menu {
                            ForEach(Language.allCases) { lang in
                                Button(action: {
                                    onSourceLanguageChanged(lang)
                                }) {
                                    if result.sourceLanguage == lang {
                                        Text("✓ \(lang.name)")
                                    } else {
                                        Text(lang.name)
                                    }
                                }
                            }
                        } label: {
                            HStack(spacing: 2) {
                                Text(result.sourceLanguage?.name ?? "Auto")
                                    .foregroundColor(.secondary)
                                Image(systemName: "chevron.down")
                                    .font(.system(size: 8))
                                    .foregroundColor(.secondary)
                            }
                        }
                        .menuStyle(.borderlessButton)
                        .fixedSize()
                        
                        Text("→")
                            .foregroundColor(.blue)
                        
                        Menu {
                            ForEach(Language.allCases) { lang in
                                Button(action: {
                                    onTargetLanguageChanged(lang)
                                }) {
                                    if result.targetLanguage == lang {
                                        Text("✓ \(lang.name)")
                                    } else {
                                        Text(lang.name)
                                    }
                                }
                            }
                        } label: {
                            HStack(spacing: 2) {
                                Text(result.targetLanguage.name)
                                    .bold()
                                    .foregroundColor(.blue)
                                Image(systemName: "chevron.down")
                                    .font(.system(size: 8))
                                    .foregroundColor(.blue)
                            }
                        }
                        .menuStyle(.borderlessButton)
                        .fixedSize()
                    }
                case .error:
                    Text("Error")
                        .foregroundColor(.red)
                case .noTextSelected:
                    Text("No Text Selected")
                        .foregroundColor(.orange)
                case .accessibilityPermissionMissing:
                    Text("Permission Required")
                        .foregroundColor(.orange)
                }
            }
            .font(.system(size: 12, weight: .medium))
            
            Spacer()
            
            Button(action: onSettings) {
                Image(systemName: "gearshape.fill")
                    .font(.system(size: 12))
                    .foregroundColor(isSettingsHovered ? .white : .secondary)
            }
            .buttonStyle(.plain)
            .onHover { isSettingsHovered = $0 }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }
    
    private var bodyContent: some View {
        VStack(alignment: .leading, spacing: 8) {
            switch state {
            case .readingText:
                HStack(spacing: 12) {
                    ProgressView()
                        .controlSize(.small)
                    Text("Capturing text from screen...")
                        .foregroundColor(.secondary)
                        .font(.system(size: 13))
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                
            case .translating(let text, _, _):
                VStack(alignment: .leading, spacing: 6) {
                    Text(text)
                        .lineLimit(2)
                        .foregroundColor(.secondary)
                        .font(.system(size: 13))
                    
                    HStack(spacing: 12) {
                        ProgressView()
                            .controlSize(.small)
                        Text("Fetching translation...")
                            .foregroundColor(.secondary)
                            .font(.system(size: 13))
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .frame(maxWidth: .infinity, alignment: .leading)
                
            case .completed(let original, let result):
                ScrollView {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 6) {
                            Image(systemName: "pencil")
                                .font(.system(size: 10))
                                .foregroundColor(.secondary)
                            
                            TextField("Type text to translate...", text: $editableText, onCommit: {
                                let trimmed = editableText.trimmingCharacters(in: .whitespacesAndNewlines)
                                if !trimmed.isEmpty && trimmed != original {
                                    onTranslateText(trimmed)
                                }
                            })
                            .textFieldStyle(.plain)
                            .foregroundColor(.secondary)
                            .font(.system(size: 12))
                        }
                        
                        Text(result.translatedText)
                            .foregroundColor(.white)
                            .font(.system(size: 14, weight: .medium))
                            .textSelection(.enabled)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                
            case .error(_, let message):
                VStack(spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundColor(.red)
                        .font(.system(size: 18))
                    Text(message)
                        .foregroundColor(.secondary)
                        .font(.system(size: 12))
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 12)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                
            case .noTextSelected:
                VStack(spacing: 8) {
                    Image(systemName: "cursorarrow.and.square.on.square.dashed")
                        .foregroundColor(.secondary)
                        .font(.system(size: 20))
                    Text("Please select some text first.")
                        .foregroundColor(.secondary)
                        .font(.system(size: 12))
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                
            case .accessibilityPermissionMissing:
                VStack(spacing: 8) {
                    Image(systemName: "hand.raised.fill")
                        .foregroundColor(.orange)
                        .font(.system(size: 18))
                    Text("Enable Accessibility access to capture screen text.")
                        .foregroundColor(.secondary)
                        .font(.system(size: 11))
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 12)
                    
                    Button("Grant Permission") {
                        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
                            NSWorkspace.shared.open(url)
                        }
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(.blue)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }
    
    private var footerView: some View {
        HStack(spacing: 12) {
            // Close Button
            Button(action: onClose) {
                HStack(spacing: 4) {
                    Text("Esc")
                        .font(.system(size: 10, weight: .bold))
                        .padding(.horizontal, 4)
                        .padding(.vertical, 1)
                        .background(Color.white.opacity(0.15))
                        .cornerRadius(3)
                    Text("Close")
                        .font(.system(size: 11))
                }
                .foregroundColor(isCloseHovered ? .white : .secondary)
            }
            .buttonStyle(.plain)
            .onHover { isCloseHovered = $0 }
            
            Spacer()
            
            switch state {
            case .completed:
                // Copy Button
                Button(action: onCopy) {
                    HStack(spacing: 4) {
                        Text("⏎")
                            .font(.system(size: 10, weight: .bold))
                            .padding(.horizontal, 4)
                            .padding(.vertical, 1)
                            .background(Color.white.opacity(0.15))
                            .cornerRadius(3)
                        Text("Copy")
                            .font(.system(size: 11, weight: .semibold))
                    }
                    .foregroundColor(isCopyHovered ? .blue : .white)
                }
                .buttonStyle(.plain)
                .onHover { isCopyHovered = $0 }
                
            case .error:
                // Retry Button
                Button(action: onRetry) {
                    HStack(spacing: 4) {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 10))
                        Text("Retry")
                            .font(.system(size: 11, weight: .semibold))
                    }
                    .foregroundColor(isRetryHovered ? .blue : .white)
                }
                .buttonStyle(.plain)
                .onHover { isRetryHovered = $0 }
                
            default:
                EmptyView()
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(Color.black.opacity(0.2))
    }
}

// SwiftUI conditional modifiers for Apple Translation
#if canImport(Translation)
@available(macOS 15.0, *)
struct AppleTranslationModifier: ViewModifier {
    let source: Language?
    let target: Language
    let text: String
    let onCompleted: (TranslationResult) -> Void
    let onError: (Error) -> Void
    
    @State private var config: TranslationSession.Configuration?
    
    func body(content: Content) -> some View {
        content
            .onAppear {
                updateConfig()
            }
            .onChange(of: text) { oldValue, newValue in
                updateConfig()
            }
            .translationTask(config) { session in
                do {
                    let response = try await session.translate(text)
                    let result = TranslationResult(
                        originalText: text,
                        translatedText: response.targetText,
                        sourceLanguage: source,
                        targetLanguage: target
                    )
                    onCompleted(result)
                } catch {
                    onError(error)
                }
            }
    }
    
    private func updateConfig() {
        guard !text.isEmpty else { return }
        let sourceLocale = source.map { Locale.Language(identifier: $0.rawValue) }
        let targetLocale = Locale.Language(identifier: target.rawValue)
        config = TranslationSession.Configuration(source: sourceLocale, target: targetLocale)
    }
}
#endif

extension View {
    func appleTranslation(
        enabled: Bool,
        text: String,
        source: Language?,
        target: Language,
        onCompleted: @escaping (TranslationResult) -> Void,
        onError: @escaping (Error) -> Void
    ) -> some View {
        #if canImport(Translation)
        if #available(macOS 15.0, *), enabled, !text.isEmpty {
            return AnyView(self.modifier(AppleTranslationModifier(
                source: source,
                target: target,
                text: text,
                onCompleted: onCompleted,
                onError: onError
            )))
        }
        #endif
        return AnyView(self)
    }
}
