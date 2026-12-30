import Foundation

/// Onde está o Bank-BFF. Vem de `Config/Local.xcconfig`, pelo Info.plist: o repositório é público e não guarda o endereço.
enum BFFAddress {
    /// `nil` quando não há endereço configurado. O app funciona igual, sem a opção de conectar.
    static func url(in bundle: Bundle = .main) -> URL? {
        url(from: bundle.object(forInfoDictionaryKey: "BFFBaseURL") as? String)
    }

    static func url(from text: String?) -> URL? {
        guard let text = text?.trimmingCharacters(in: .whitespaces), !text.isEmpty else { return nil }
        return URL(string: text)
    }
}
