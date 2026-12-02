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
                    VStack(spacing: 18) {
                        VStack(spacing: 10) {
                            ZStack {
                                RoundedRectangle(cornerRadius: 16, style: .continuous)
                                    .fill(PoolPalette.abyssalCard)
                                    .frame(width: 54, height: 54)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                                            .strokeBorder(PoolPalette.hairline, lineWidth: 0.6)
                                    )
                                Image(systemName: "figure.pool.swim")
                                    .font(.system(size: 24, weight: .semibold))
                                    .foregroundStyle(.white)
                            }
                            Text(NSLocalizedString("paywall.title", comment: ""))
                                .font(.title2.bold())
                                .foregroundStyle(.white)
                            Text(NSLocalizedString("paywall.subtitle", comment: ""))
                                .font(.footnote)
                                .foregroundStyle(.white.opacity(0.60))
                                .multilineTextAlignment(.center)
                        }

                        VStack(alignment: .leading, spacing: 11) {
                            proFeatureRow(icon: "infinity", title: NSLocalizedString("paywall.feat_history", comment: ""))
                            Rectangle().fill(PoolPalette.hairlineSubtle).frame(height: 0.5)
                            proFeatureRow(icon: "chart.xyaxis.line", title: NSLocalizedString("paywall.feat_trends", comment: ""))
                            Rectangle().fill(PoolPalette.hairlineSubtle).frame(height: 0.5)
                            proFeatureRow(icon: "trophy.fill", title: NSLocalizedString("paywall.feat_prs", comment: ""))
                            Rectangle().fill(PoolPalette.hairlineSubtle).frame(height: 0.5)
                            proFeatureRow(icon: "sparkles", title: NSLocalizedString("paywall.feat_privacy", comment: ""))
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .poolCard(cornerRadius: 16, padding: 15)

                        if storeManager.isLoadingProducts {
                            ProgressView().tint(.white).padding()
                        } else if storeManager.products.isEmpty {
                            VStack(spacing: 12) {
                                Text(NSLocalizedString("paywall.load_failed", comment: ""))
                                    .font(.subheadline)
                                    .foregroundStyle(.white.opacity(0.62))
                                    .multilineTextAlignment(.center)
                                Button(NSLocalizedString("action.retry", comment: "")) {
                                    Task { await storeManager.loadProducts() }
                                }
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 18)
                                .padding(.vertical, 9)
                                .background(Color.white.opacity(0.10), in: Capsule())
                            }
                            .frame(maxWidth: .infinity)
                            .poolCard()
                        } else {
                            VStack(spacing: 9) {
                                if let yearly = storeManager.yearlyProduct {
                                    planRow(
                                        product: yearly,
                                        badge: NSLocalizedString("paywall.best_value", comment: ""),
                                        badgeColor: PoolPalette.aquaGlow,
                                        subtitle: trialSubtitle(for: yearly) ?? NSLocalizedString("paywall.yearly_desc", comment: "")
                                    )
                                }
                                if let lifetime = storeManager.lifetimeProduct {
                                    planRow(
                                        product: lifetime,
                                        badge: NSLocalizedString("paywall.lifetime_badge", comment: ""),
                                        badgeColor: PoolPalette.goldPR,
                                        subtitle: NSLocalizedString("paywall.lifetime_desc", comment: "")
                                    )
                                }
                                if let monthly = storeManager.monthlyProduct {
                                    planRow(
                                        product: monthly,
                                        badge: nil,
                                        badgeColor: PoolPalette.goldPR,
                                        subtitle: NSLocalizedString("paywall.monthly_desc", comment: "")
                                    )
                                }
                            }
                        }

                        if let msg = storeManager.errorMessage ?? statusBanner {
                            Text(msg)
                                .font(.caption)
                                .foregroundStyle(PoolPalette.coralAlert)
                                .multilineTextAlignment(.center)
                        }

                        VStack(spacing: 8) {
                            Text(
                                isLifetimeSelected
                                    ? NSLocalizedString("paywall.legal_lifetime", comment: "")
                                    : NSLocalizedString("paywall.legal_disclosure", comment: "")
                            )
                            .font(.caption2)
                            .foregroundStyle(.white.opacity(0.42))
                            .multilineTextAlignment(.center)

                            HStack(spacing: 14) {
                                Link(NSLocalizedString("settings.terms", comment: ""), destination: AppConfig.termsOfServiceURL)
                                Text("·").foregroundStyle(.white.opacity(0.32))
                                Link(NSLocalizedString("settings.privacy", comment: ""), destination: AppConfig.privacyPolicyURL)
                            }
                            .font(.caption)
                            .foregroundStyle(.white.opacity(0.66))
                        }
                        .padding(.top, 2)
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 8)
                    .padding(.bottom, 16)
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                VStack(spacing: 10) {
                    Rectangle().fill(PoolPalette.hairline).frame(height: 0.5)

                    Button {
                        guard let product = selectedProduct else { return }
                        PoolHaptics.impact(.medium)
                        Task {
                            if await storeManager.purchase(product) {
                                PoolHaptics.notify(.success)
                                dismiss()
                            }
                        }
                    } label: {
                        HStack {
                            if storeManager.isPurchasing {
                                ProgressView().tint(PoolPalette.abyssalBase)
                            } else {
                                Text(
                                    isLifetimeSelected
                                        ? NSLocalizedString("paywall.unlock_lifetime", comment: "")
                                        : NSLocalizedString("paywall.continue", comment: "")
                                )
                                .font(.headline.bold())
                                .foregroundStyle(PoolPalette.abyssalBase)
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 15)
                        .background(Color.white, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .buttonStyle(BouncyButtonStyle(scale: 0.97))
                    .disabled(selectedProduct == nil || storeManager.isPurchasing)
                    .opacity(selectedProduct == nil ? 0.45 : 1.0)
                    .accessibilityIdentifier("paywallPurchaseButton")

                    Button(NSLocalizedString("paywall.restore", comment: "")) {
                        Task {
                            if await storeManager.restorePurchases() {
                                dismiss()
                            } else {
                                statusBanner = NSLocalizedString("paywall.restore_none", comment: "")
                            }
                        }
                    }
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(.white.opacity(0.75))
                    .accessibilityIdentifier("paywallRestoreButton")
                }
                .padding(.horizontal, 18)
                .padding(.top, 10)
                .padding(.bottom, 10)
                .background(PoolPalette.abyssalBase.opacity(0.97))
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbarBackground(PoolPalette.abyssalBase.opacity(0.95), for: .navigationBar)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(NSLocalizedString("action.cancel", comment: "")) { dismiss() }
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white.opacity(0.84))
                        .accessibilityIdentifier("paywallCancelButton")
                }
            }
            .task {
                if storeManager.products.isEmpty {
                    await storeManager.loadProducts()
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    private func proFeatureRow(icon: String, title: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(PoolPalette.aquaGlow)
                .frame(width: 22)
            Text(title)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.white.opacity(0.88))
        }
    }

    private func planRow(product: Product, badge: String?, badgeColor: Color, subtitle: String) -> some View {
        let isSelected = selectedProductID == product.id
        return Button {
            PoolHaptics.selection()
            LapTelemetry.track("paywall_plan_selected", properties: ["product_id": product.id])
            withAnimation(PoolMotion.snappy) {
                selectedProductID = product.id
            }
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 7) {
                        Text(product.displayName)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.white)
                        if let badge {
                            Text(badge)
                                .font(.system(size: 10.5, weight: .bold))
                                .tracking(0.3)
                                .foregroundStyle(badgeColor)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 2.5)
                                .background(badgeColor.opacity(0.20), in: Capsule())
                                .overlay(Capsule().strokeBorder(badgeColor.opacity(0.38), lineWidth: 0.6))
                        }
                    }
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.58))
                }
                Spacer()
                Text(product.displayPrice)
                    .font(.headline.bold().monospacedDigit())
                    .foregroundStyle(.white)
            }
            .padding(.horizontal, 15)
            .padding(.vertical, 14)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(isSelected ? PoolPalette.abyssalElevated : PoolPalette.abyssalCard)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(isSelected ? Color.white : PoolPalette.hairline, lineWidth: isSelected ? 1.4 : 0.5)
            )
        }
        .buttonStyle(BouncyButtonStyle(scale: 0.98))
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
