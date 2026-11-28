import SwiftUI

struct ContentView: View {
    @Environment(StoreManager.self) private var storeManager
    @AppStorage("baseCurrencyCode") private var baseCurrencyCode: String = Currency.systemDefault.rawValue
    @State private var showingPaywall = false

    private var baseCurrency: Currency {
        Currency.from(code: baseCurrencyCode)
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                Text("LapPulse")
                    .font(.largeTitle.bold())
                Text(NSLocalizedString("home.tagline", comment: ""))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Text(baseCurrency.displayName)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if !storeManager.isPro {
                    Button(NSLocalizedString("paywall.upgrade_cta", comment: "")) {
                        showingPaywall = true
                    }
                    .buttonStyle(.borderedProminent)
                }
            }
            .padding()
            .sheet(isPresented: $showingPaywall) {
                PaywallView()
                    .environment(storeManager)
            }
        }
    }
}
