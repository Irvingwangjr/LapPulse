import Foundation
import Observation
import StoreKit

@MainActor
@Observable
final class StoreManager {
    private(set) var products: [Product] = []
    private(set) var purchasedProductIDs: Set<String> = []
    private(set) var isLoadingProducts = false
    private(set) var isPurchasing = false
    var errorMessage: String?

    @ObservationIgnored private var transactionListener: Task<Void, Never>?

    var isPro: Bool { !purchasedProductIDs.isEmpty }

    var isLifetimePro: Bool {
        purchasedProductIDs.contains(AppConfig.ProductID.proLifetime)
    }

    var hasActiveSubscription: Bool {
        purchasedProductIDs.contains(AppConfig.ProductID.proMonthly) ||
        purchasedProductIDs.contains(AppConfig.ProductID.proYearly)
    }

    var monthlyProduct: Product? {
        products.first { $0.id == AppConfig.ProductID.proMonthly }
    }

    var yearlyProduct: Product? {
        products.first { $0.id == AppConfig.ProductID.proYearly }
    }

    var lifetimeProduct: Product? {
        products.first { $0.id == AppConfig.ProductID.proLifetime }
    }

    init() {
        transactionListener = listenForTransactions()
        Task {
            await loadProducts()
            await refreshEntitlements()
        }
    }

    func loadProducts() async {
        isLoadingProducts = true
        defer { isLoadingProducts = false }
        do {
            let fetched = try await Product.products(for: AppConfig.ProductID.all)
            products = fetched.sorted { $0.price < $1.price }
            errorMessage = nil
            LapObservability.log("store", level: .info, "Loaded StoreKit products", attributes: [
                "count": String(fetched.count)
            ])
        } catch {
            errorMessage = error.localizedDescription
            LapObservability.captureError("store", error, context: "loadProducts failed")
        }
    }

    func purchase(_ product: Product) async -> Bool {
        isPurchasing = true
        errorMessage = nil
        defer { isPurchasing = false }
        LapTelemetry.track("purchase_started", properties: ["product_id": product.id])
        LapObservability.log("store", level: .info, "Purchase started", attributes: ["product_id": product.id])
        do {
            let result = try await product.purchase()
            switch result {
            case .success(let verification):
                let transaction = try checkVerified(verification)
                await transaction.finish()
                await refreshEntitlements()
                LapTelemetry.track("purchase_result", properties: ["product_id": product.id, "outcome": "success"])
                LapObservability.log("store", level: .info, "Purchase succeeded", attributes: ["product_id": product.id])
                return true
            case .pending:
                errorMessage = NSLocalizedString("store.pending", comment: "")
                LapTelemetry.track("purchase_result", properties: ["product_id": product.id, "outcome": "pending"])
                LapObservability.log("store", level: .warn, "Purchase pending approval", attributes: ["product_id": product.id])
                return false
            case .userCancelled:
                LapTelemetry.track("purchase_result", properties: ["product_id": product.id, "outcome": "cancelled"])
                return false
            @unknown default:
                LapTelemetry.track("purchase_result", properties: ["product_id": product.id, "outcome": "unknown"])
                return false
            }
        } catch {
            errorMessage = error.localizedDescription
            LapTelemetry.track("purchase_result", properties: ["product_id": product.id, "outcome": "error"])
            LapObservability.captureError("store", error, context: "purchase \(product.id)")
            return false
        }
    }

    func restorePurchases() async -> Bool {
        do {
            try await AppStore.sync()
            await refreshEntitlements()
            LapTelemetry.track("restore_result", properties: ["restored": isPro])
            LapObservability.log("store", level: .info, "Restore completed", attributes: ["restored": String(isPro)])
            return isPro
        } catch {
            errorMessage = error.localizedDescription
            LapTelemetry.track("restore_result", properties: ["restored": false, "outcome": "error"])
            LapObservability.captureError("store", error, context: "restorePurchases")
            return false
        }
    }

    func refreshEntitlements() async {
        var active: Set<String> = []
        for await result in Transaction.currentEntitlements {
            if let tx = try? checkVerified(result), tx.revocationDate == nil {
                active.insert(tx.productID)
            }
        }
        purchasedProductIDs = active
    }

    private func listenForTransactions() -> Task<Void, Never> {
        Task.detached { [weak self] in
            for await update in Transaction.updates {
                if case .verified(let tx) = update {
                    await tx.finish()
                    await self?.refreshEntitlements()
                }
            }
        }
    }

    private func checkVerified<T>(_ result: VerificationResult<T>) throws -> T {
        switch result {
        case .unverified:
            throw StoreError.failedVerification
        case .verified(let signed):
            return signed
        }
    }

    enum StoreError: Error {
        case failedVerification
    }
}
