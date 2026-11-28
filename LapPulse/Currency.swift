import Foundation

/// Locale-aware currency utility with zero-decimal JPY handling and automatic device currency detection.
enum Currency: String, CaseIterable, Identifiable, Codable {
    case usd = "USD"
    case eur = "EUR"
    case gbp = "GBP"
    case jpy = "JPY"
    case cad = "CAD"
    case aud = "AUD"
    case cny = "CNY"
    case hkd = "HKD"
    case sgd = "SGD"

    var id: String { rawValue }

    var symbol: String {
        switch self {
        case .usd: return "$"
        case .eur: return "€"
        case .gbp: return "£"
        case .jpy: return "¥"
        case .cad: return "CA$"
        case .aud: return "A$"
        case .cny: return "CN¥"
        case .hkd: return "HK$"
        case .sgd: return "S$"
        }
    }

    var displayName: String {
        if let localized = Locale.current.localizedString(forCurrencyCode: rawValue), !localized.isEmpty {
            return "\(localized) (\(rawValue))"
        }
        return rawValue
    }

    var usesDecimals: Bool {
        self != .jpy
    }

    static var systemDefault: Currency {
        if let code = Locale.current.currency?.identifier.uppercased(),
           let matched = Currency(rawValue: code) {
            return matched
        }
        if Locale.current.language.languageCode?.identifier == "ja" || Locale.current.region?.identifier == "JP" {
            return .jpy
        }
        return .usd
    }

    func formatted(_ amount: Double) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = rawValue
        formatter.currencySymbol = symbol
        formatter.maximumFractionDigits = usesDecimals ? 2 : 0
        formatter.minimumFractionDigits = usesDecimals ? 2 : 0
        return formatter.string(from: NSNumber(value: amount)) ?? "\(symbol)\(String(format: usesDecimals ? "%.2f" : "%.0f", amount))"
    }

    static func from(code: String) -> Currency {
        Currency(rawValue: code.uppercased()) ?? systemDefault
    }
}
