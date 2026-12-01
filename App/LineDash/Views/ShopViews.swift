import SwiftUI

/// Settings > Shop: the two purchases, restore, and (where required) the ad consent settings.
@MainActor
struct ShopButtons: View {
    private var iap: Purchases { Purchases.shared }
    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                buy(Purchases.removeAdsID, "広告を消す", owned: iap.removeAds)
                buy(Purchases.exPackID, "EXパック", owned: iap.exPack)
            }
            if iap.bundleOffered { BundleButton() }
            Button("購入を復元") { AudioEngine.shared.se(.button, vol: 0.45); Task { await iap.restore() } }
                .pencil(.plain, height: 40, font: 14).disabled(iap.busy)
            if AdsService.shared.privacyOptionsRequired {
                Button("広告の同意の設定") { AdsService.shared.presentPrivacyOptions() }.pencil(.plain, height: 40, font: 14)
            }
            if let e = iap.lastError { Text(e).font(Theme.font(13, black: false)).foregroundStyle(Theme.red) }
        }
        .task { await iap.loadProducts() }
    }
    @ViewBuilder private func buy(_ id: String, _ name: LocalizedStringKey, owned: Bool) -> some View {
        Button {
            AudioEngine.shared.se(.button, vol: 0.45)
            Task { _ = await iap.buy(id) }
        } label: {
            VStack(spacing: 0) {
                Text(name)
                Text(owned ? String(localized: "購入済み") : (iap.price(id) ?? "…")).font(Theme.font(11, black: false))
            }
        }
        .pencil(owned ? .yellow : .plain, height: 52)
        .disabled(owned || iap.busy)
    }
}

/// Remove Ads + EX Pack in one purchase.
@MainActor
struct BundleButton: View {
    var then: () -> Void = {}
    private var iap: Purchases { Purchases.shared }
    var body: some View {
        Button {
            AudioEngine.shared.se(.button, vol: 0.45)
            Task { if await iap.buy(Purchases.bundleID) { then() } }
        } label: {
            VStack(spacing: 0) {
                Text(String(localized: "広告を消す") + "＋" + String(localized: "EXパック"))
                Text(iap.price(Purchases.bundleID) ?? "…").font(Theme.font(11, black: false))
            }
        }
        .pencil(.plain, height: 52).disabled(iap.busy)
    }
}

/// Shown when "EXステージ" is tapped without the EX Pack.
@MainActor
struct ExShopView: View {
    @Environment(AppModel.self) private var model
    private var iap: Purchases { Purchases.shared }
    var body: some View {
        CenteredScroll {
            Card {
                CardHeader(title: String(localized: "EXステージ")) { model.showTitle() }
                Text("赤い棒人間とのレースを含む、20のEXステージ。本編をクリアしていなくても遊べます。")
                    .font(Theme.font(15, black: false)).foregroundStyle(Theme.sub).padding(.top, 8)
                Button {
                    AudioEngine.shared.se(.button, vol: 0.45)
                    Task { if await iap.buy(Purchases.exPackID) { model.showSelect(ex: true) } }
                } label: {
                    Text(String(localized: "EXパックを買う") + (iap.price(Purchases.exPackID).map { "（\($0)）" } ?? ""))
                }
                .pencil(.yellow).padding(.top, 10).disabled(iap.busy)
                if iap.bundleOffered { BundleButton { model.showSelect(ex: true) }.padding(.top, 6) }
                if model.exTrialAvailable {
                    Button(iap.removeAds ? "EX1をおためし（1回）" : "広告を見てEX1をおためし（1回）") {
                        AudioEngine.shared.se(.button, vol: 0.45); model.playExTrial()
                    }
                    .pencil(.plain).padding(.top, 6).disabled(model.resultBusy || iap.busy)
                }
                Button("購入を復元") {
                    AudioEngine.shared.se(.button, vol: 0.45)
                    Task { await iap.restore(); if iap.exPack { model.showSelect(ex: true) } }
                }
                .pencil(.plain).padding(.top, 6).disabled(iap.busy)
                if let e = iap.lastError { Text(e).font(Theme.font(13, black: false)).foregroundStyle(Theme.red).padding(.top, 6) }
            }
            .padding(20)
        }
        .task { await iap.loadProducts() }
    }
}

/// One screen before the iOS tracking dialog. A single button that always continues to the dialog (no nudging).
@MainActor
struct TrackingPrimerView: View {
    var body: some View {
        ZStack {
            Color.black.opacity(0.35).ignoresSafeArea()
            Card {
                Text("広告についてのお願い").font(Theme.font(24)).foregroundStyle(Theme.pencil)
                Text("なぞってランは、広告で無料で遊べるようにしています。次の画面で許可すると、あなたに合った広告が表示されやすくなります。許可しなくても、すべての機能で遊べます。")
                    .font(Theme.font(15, black: false)).foregroundStyle(Theme.sub).padding(.top, 8)
                Button("続ける") { AdsService.shared.continueFromTrackingPrimer() }.pencil(.yellow).padding(.top, 12)
            }
            .padding(24)
        }
    }
}
