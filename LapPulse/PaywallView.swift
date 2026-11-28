import StoreKit
import SwiftUI

struct PaywallView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(StoreManager.self) private var storeManager

    @State private var selectedProductID: String = AppConfig.ProductID.proYearly
    @State private var statusBanner: String?

    private var selectedProduct: Product? {
        storeManager.products.first { $0.id == selectedProductID }
            ?? storeManager.yearlyProduct
            ?? storeManager.lifetimeProduct
            ?? storeManager.monthlyProduct
    }

    private var isLifetimeSelected: Bool {
        selectedProduct?.id == AppConfig.ProductID.proLifetime
    }

    var body: some View {
        NavigationStack {
            ZStack {
                PoolBackdrop()

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 20) {
                        VStack(spacing: 10) {
                            ZStack {
                                Circle()
                                    .fill(
                                        LinearGradient(
                                            colors: [PoolPalette.poolBlue, PoolPalette.aquaGlow],
                                            startPoint: .topLeading,
                                            endPoint: .bottomTrailing
                                        )
                                    )
                                    .frame(width: 72, height: 72)
                                Image(systemName: "figure.pool.swim")
                                    .font(.system(size: 32, weight: .bold))
                                    .foregroundStyle(.white)
                            }
                            Text(NSLocalizedString("paywall.title", comment: ""))
                                .font(.title.bold())
                            Text(NSLocalizedString("paywall.subtitle", comment: ""))
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                        }

                        VStack(alignment: .leading, spacing: 12) {
                            proFeatureRow(icon: "infinity", title: NSLocalizedString("paywall.feat_history", comment: ""))
                            proFeatureRow(icon: "chart.xyaxis.line", title: NSLocalizedString("paywall.feat_trends", comment: ""))
                            proFeatureRow(icon: "trophy.fill", title: NSLocalizedString("paywall.feat_prs", comment: ""))
                            proFeatureRow(icon: "lock.shield.fill", title: NSLocalizedString("paywall.feat_privacy", comment: ""))
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .poolCard()

                        if storeManager.isLoadingProducts {
                            ProgressView().padding()
                        } else if storeManager.products.isEmpty {
                            VStack(spacing: 10) {
                                Text(NSLocalizedString("paywall.load_failed", comment: ""))
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                                    .multilineTextAlignment(.center)
                                Button(NSLocalizedString("action.retry", comment: "")) {
                                    Task { await storeManager.loadProducts() }
                                }
                                .buttonStyle(.bordered)
                            }
                            .poolCard()
                        } else {
                            VStack(spacing: 10) {
                                if let yearly = storeManager.yearlyProduct {
                                    planRow(
                                        product: yearly,
                                        badge: NSLocalizedString("paywall.best_value", comment: ""),
                                        subtitle: trialSubtitle(for: yearly) ?? NSLocalizedString("paywall.yearly_desc", comment: "")
                                    )
                                }
                                if let lifetime = storeManager.lifetimeProduct {
                                    planRow(
                                        product: lifetime,
                                        badge: NSLocalizedString("paywall.lifetime_badge", comment: ""),
                                        subtitle: NSLocalizedString("paywall.lifetime_desc", comment: "")
                                    )
                                }
                                if let monthly = storeManager.monthlyProduct {
                                    planRow(
                                        product: monthly,
                                        badge: nil,
                                        subtitle: NSLocalizedString("paywall.monthly_desc", comment: "")
                                    )
                                }
                            }
                        }

                        if let msg = storeManager.errorMessage ?? statusBanner {
                            Text(msg)
                                .font(.caption)
                                .foregroundStyle(.red)
                                .multilineTextAlignment(.center)
                        }

                        Button {
                            guard let product = selectedProduct else { return }
                            Task {
                                if await storeManager.purchase(product) {
                                    dismiss()
                                }
                            }
                        } label: {
                            HStack {
                                if storeManager.isPurchasing {
                                    ProgressView().tint(.white)
                                } else {
                                    Text(
                                        isLifetimeSelected
                                            ? NSLocalizedString("paywall.unlock_lifetime", comment: "")
                                            : NSLocalizedString("paywall.continue", comment: "")
                                    )
                                    .font(.headline.bold())
                                    .foregroundStyle(.white)
                                }
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 15)
                            .background(
                                LinearGradient(
                                    colors: [PoolPalette.poolBlue, PoolPalette.aquaGlow],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                ),
                                in: RoundedRectangle(cornerRadius: 16, style: .continuous)
                            )
                        }
                        .disabled(selectedProduct == nil || storeManager.isPurchasing)

                        Button(NSLocalizedString("paywall.restore", comment: "")) {
                            Task {
                                if await storeManager.restorePurchases() {
                                    dismiss()
                                } else {
                                    statusBanner = NSLocalizedString("paywall.restore_none", comment: "")
                                }
                            }
                        }
                        .font(.subheadline.weight(.semibold))

                        VStack(spacing: 8) {
                            Text(
                                isLifetimeSelected
                                    ? NSLocalizedString("paywall.legal_lifetime", comment: "")
                                    : NSLocalizedString("paywall.legal_disclosure", comment: "")
                            )
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)

                            HStack(spacing: 14) {
                                Link(NSLocalizedString("settings.terms", comment: ""), destination: AppConfig.termsOfServiceURL)
                                Text("•").foregroundStyle(.tertiary)
                                Link(NSLocalizedString("settings.privacy", comment: ""), destination: AppConfig.privacyPolicyURL)
                            }
                            .font(.caption)
                        }
                    }
                    .padding(20)
                }
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(NSLocalizedString("action.cancel", comment: "")) { dismiss() }
                }
            }
            .task {
                if storeManager.products.isEmpty {
                    await storeManager.loadProducts()
                }
            }
        }
    }

    private func proFeatureRow(icon: String, title: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.subheadline.bold())
                .foregroundStyle(PoolPalette.poolBlue)
                .frame(width: 24)
            Text(title)
                .font(.subheadline.weight(.medium))
        }
    }

    private func planRow(product: Product, badge: String?, subtitle: String) -> some View {
        let isSelected = selectedProductID == product.id
        return Button {
            selectedProductID = product.id
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text(product.displayName).font(.headline)
                        if let badge {
                            Text(badge)
                                .font(.caption2.bold())
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2)
                                .background(PoolPalette.poolBlue, in: Capsule())
                                .foregroundStyle(.white)
                        }
                    }
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Text(product.displayPrice).font(.title3.bold().monospacedDigit())
            }
            .poolCard(cornerRadius: 16, padding: 14)
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(isSelected ? PoolPalette.poolBlue : Color.clear, lineWidth: 2)
            )
        }
        .buttonStyle(.plain)
    }

    private func trialSubtitle(for product: Product) -> String? {
        guard let offer = product.subscription?.introductoryOffer,
              offer.paymentMode == .freeTrial else {
            return nil
        }
        return String(
            format: NSLocalizedString("paywall.free_trial_then", comment: ""),
            formattedTrialPeriod(offer.period),
            product.displayPrice
        )
    }

    private func formattedTrialPeriod(_ period: Product.SubscriptionPeriod) -> String {
        switch period.unit {
        case .day:
            return String(format: NSLocalizedString("paywall.trial_days", comment: ""), period.value)
        case .week:
            return String(format: NSLocalizedString("paywall.trial_days", comment: ""), period.value * 7)
        case .month:
            return String(format: NSLocalizedString("paywall.trial_months", comment: ""), period.value)
        case .year:
            return String(format: NSLocalizedString("paywall.trial_years", comment: ""), period.value)
        @unknown default:
            return String(format: NSLocalizedString("paywall.trial_days", comment: ""), period.value)
        }
    }
}
