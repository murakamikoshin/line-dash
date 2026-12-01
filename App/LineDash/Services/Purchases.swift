import StoreKit
import Observation

/// In-app purchases with StoreKit 2: three non-consumables.
/// - Remove Ads: no interstitials, and revive without watching an ad.
/// - EX Pack: the 20 EX stages (playable without clearing the main stages).
/// - Bundle: both of the above (offered only to players who own neither).
@MainActor
@Observable
final class Purchases {
    static let shared = Purchases()
    static let removeAdsID = "com.koshin.nazotterun.removeads"
    static let exPackID = "com.koshin.nazotterun.expack"
    static let bundleID = "com.koshin.nazotterun.bundle"

    private(set) var products: [String: Product] = [:]
    private(set) var owned: Set<String> = Set(UserDefaults.standard.stringArray(forKey: "iap.owned") ?? [])
    private(set) var busy = false
    var lastError: String? = nil

    var bundle: Bool { owned.contains(Self.bundleID) }
    var removeAds: Bool { owned.contains(Self.removeAdsID) || bundle }
    var exPack: Bool { owned.contains(Self.exPackID) || bundle }
    /// the bundle is a better deal only while neither item is owned (and the store knows it)
    var bundleOffered: Bool { !removeAds && !exPack && products[Self.bundleID] != nil }
    private var updates: Task<Void, Never>? = nil

    func start() {
        updates = Task { [weak self] in
            for await result in Transaction.updates {
                if case .verified(let t) = result { await t.finish(); await self?.refreshOwned() }
            }
        }
        Task { await loadProducts(); await refreshOwned() }
    }

    func loadProducts() async {
        guard let list = try? await Product.products(for: [Self.removeAdsID, Self.exPackID, Self.bundleID]) else { return }
        products = Dictionary(uniqueKeysWithValues: list.map { ($0.id, $0) })
    }

    func price(_ id: String) -> String? { products[id]?.displayPrice }

    /// what the device is entitled to right now (also picks up purchases made on another device)
    func refreshOwned() async {
        var now = Set<String>()
        for await r in Transaction.currentEntitlements {
            if case .verified(let t) = r, t.revocationDate == nil { now.insert(t.productID) }
        }
        set(now)
    }

    private func set(_ s: Set<String>) {
        owned = s
        UserDefaults.standard.set(Array(s), forKey: "iap.owned")
    }

    /// true if the item is now owned
    func buy(_ id: String) async -> Bool {
        lastError = nil
        if products[id] == nil { await loadProducts() }
        guard let p = products[id] else { lastError = String(localized: "ストアにつながらなかった"); return false }
        busy = true
        defer { busy = false }
        do {
            switch try await p.purchase() {
            case .success(let v):
                if case .verified(let t) = v { await t.finish(); var s = owned; s.insert(t.productID); set(s); return true }
                lastError = String(localized: "購入を確認できなかった")
                return false
            case .pending, .userCancelled: return false
            @unknown default: return false
            }
        } catch {
            lastError = String(localized: "購入できなかった")
            return false
        }
    }

    func restore() async {
        lastError = nil
        busy = true
        defer { busy = false }
        try? await AppStore.sync()
        await refreshOwned()
    }
}
