import Foundation

enum AppConfig {
    static let freeItemLimit = 5

    // Live GitHub Pages URLs (served from /docs on main branch)
    static let privacyPolicyURL = URL(string: "https://irvingwangjr.github.io/LapPulse/privacy.html")!
    static let termsOfServiceURL = URL(string: "https://irvingwangjr.github.io/LapPulse/terms.html")!
    static let supportURL = URL(string: "https://irvingwangjr.github.io/LapPulse/")!
    static let supportEmail = "kiinkrft@gmail.com"

    enum ProductID {
        static let proMonthly = "com.irvingwangjr.lappulse.pro.monthly"
        static let proYearly = "com.irvingwangjr.lappulse.pro.yearly"
        static let proLifetime = "com.irvingwangjr.lappulse.pro.lifetime"
        static let all: [String] = [proMonthly, proYearly, proLifetime]
    }
}
