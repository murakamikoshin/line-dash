import AppTrackingTransparency
import GoogleMobileAds
import UIKit
import UserMessagingPlatform
import Observation

/// Ads (Google AdMob), modelled on 弾幕メーカー's AdsService, trimmed to what this game uses:
///  1. Rewarded (the player chooses to watch): revive / skip a stage after several deaths / try EX1 once.
///  2. Interstitial: when leaving a result card — every 2 runs (cleared or not), at least 60 s after any ad,
///     never during play, never for "Remove Ads" buyers. (1.0.2: new players are no longer spared.)
///  3. Banner: on the menu cards (title / stage select / endless / result), never during play.
/// Before the SDK starts: consent (UMP, only where the law requires a form) → a one-screen explanation → ATT.
@MainActor
@Observable
final class AdsService: NSObject, FullScreenContentDelegate {
    static let shared = AdsService()

    private(set) var rewardedReady = false
    /// the explanation shown just before the iOS tracking dialog (RootView puts it on top)
    private(set) var showTrackingPrimer = false
    /// Europe etc.: settings shows "Ad consent settings"
    private(set) var privacyOptionsRequired = false

    private var primerContinuation: CheckedContinuation<Void, Never>?
    private var rewarded: RewardedAd?
    private var interstitial: InterstitialAd?
    private var rewardedLoadedAt = Date.distantPast
    private var interstitialLoadedAt = Date.distantPast
    static let adLifetime: TimeInterval = 50 * 60   // loaded ads expire after an hour
    private var loadingRewarded = false
    private var loadingInterstitial = false
    private var rewardedRetries = 0
    private(set) var sdkStarted = false
    private var starting = false
    private var onRewardedDismiss: ((Bool) -> Void)?
    private var onInterstitialDismiss: (() -> Void)?
    private var earned = false
    private var interstitialShown = false
    /// a full-screen ad is on screen (RootView does not resume the game's music under it)
    private(set) var presenting = false
    /// set by AppModel: consent / tracking screens wait while a run is being played
    var isPlaying: () -> Bool = { false }

    static let runsBetweenInterstitials = 2
    static let minSecondsBetweenAds: TimeInterval = 60
    static let graceSeconds: TimeInterval = 24 * 60 * 60
    static let gracePlays = 10
    private var runsSinceAd = 0
    private var interstitialRetries = 0
    /// an interstitial just played: the next result card offers "Remove Ads" once (AppModel clears it)
    var offerRemoveAds = false
    private var lastAdAt = Date()
    private static let firstSeenKey = "ads.firstSeen", lifetimePlaysKey = "ads.lifetimePlays"

    private func unit(_ key: String, test: String) -> String {
        let v = Bundle.main.object(forInfoDictionaryKey: key) as? String ?? ""
        return v.hasPrefix("ca-app-pub-") ? v : test
    }
    private var rewardedUnit: String { unit("ADMOB_REWARDED_UNIT_ID", test: "ca-app-pub-3940256099942544/1712485313") }
    private var interstitialUnit: String { unit("ADMOB_INTERSTITIAL_UNIT_ID", test: "ca-app-pub-3940256099942544/4411468910") }
    /// banner: no test fallback in a Release build — if no real unit is set, no banner is shown at all
    var bannerUnit: String? {
        let v = Bundle.main.object(forInfoDictionaryKey: "ADMOB_BANNER_UNIT_ID") as? String ?? ""
        return v.hasPrefix("ca-app-pub-") ? v : nil
    }
    /// the SDK is running and the player has not bought "Remove Ads"
    var bannersAllowed: Bool { sdkStarted && !Purchases.shared.removeAds && bannerUnit != nil }

    /// consent → explanation → ATT → SDK → load. Safe to call again (reloads what is missing).
    func start() async {
        _ = inNewPlayerGrace   // records the first-launch time
        guard !Purchases.shared.removeAds else { return }
        guard !starting else { return }
        if sdkStarted { dropExpired(); await loadRewarded(); await loadInterstitial(); return }
        starting = true
        defer { starting = false }
        await waitUntilNotPlaying()
        await requestConsent()
        await requestTracking()
        // Start the SDK whatever the consent lookup returned (same as 弾幕メーカー since 2026-10-31).
        // Gating on canRequestAds kept it false for every player (0 ad requests in AdMob from 1.0.0 to 1.0.5):
        // when the lookup fails or times out, the status stays "unknown" even in Japan, where no consent is needed.
        // The SDK reads the stored consent itself (players who decline in Europe get non-personalised ads).
        // up to PG: G only left too few advertisers (rewarded often had nothing to show)
        MobileAds.shared.requestConfiguration.maxAdContentRating = .parentalGuidance
        await withCheckedContinuation { (c: CheckedContinuation<Void, Never>) in MobileAds.shared.start { _ in c.resume() } }
        sdkStarted = true
        await loadRewarded()
        await loadInterstitial()
    }

    private func requestConsent() async {
        let params = UMPRequestParameters()
        params.tagForUnderAgeOfConsent = false
        let updated = await Self.finishWithin(seconds: 8) { done in
            UMPConsentInformation.sharedInstance.requestConsentInfoUpdate(with: params) { error in done(error == nil) }
        }
        if updated, let vc = Self.topViewController() {
            await withCheckedContinuation { (c: CheckedContinuation<Void, Never>) in
                UMPConsentForm.loadAndPresentIfRequired(from: vc) { _ in c.resume() }
            }
        }
        privacyOptionsRequired = UMPConsentInformation.sharedInstance.privacyOptionsRequirementStatus == .required
    }

    func presentPrivacyOptions() {
        guard let vc = Self.topViewController() else { return }
        UMPConsentForm.presentPrivacyOptionsForm(from: vc) { _ in }
    }

    private static func finishWithin(seconds: Double, _ body: (@escaping (Bool) -> Void) -> Void) async -> Bool {
        await withCheckedContinuation { (c: CheckedContinuation<Bool, Never>) in
            var finished = false
            let finish: (Bool) -> Void = { value in
                DispatchQueue.main.async {
                    guard !finished else { return }
                    finished = true
                    c.resume(returning: value)
                }
            }
            body(finish)
            DispatchQueue.main.asyncAfter(deadline: .now() + seconds) { finish(false) }
        }
    }

    private func requestTracking() async {
        guard ATTrackingManager.trackingAuthorizationStatus == .notDetermined else { return }
        await waitUntilActive()
        await waitUntilNotPlaying()
        // one explanation screen with a single "Continue" that always leads to the iOS dialog (no nudging)
        await withCheckedContinuation { (c: CheckedContinuation<Void, Never>) in
            primerContinuation = c
            showTrackingPrimer = true
        }
        try? await Task.sleep(nanoseconds: 400_000_000)
        await waitUntilActive()
        _ = await ATTrackingManager.requestTrackingAuthorization()
    }

    func continueFromTrackingPrimer() {
        showTrackingPrimer = false
        primerContinuation?.resume()
        primerContinuation = nil
    }

    private func waitUntilNotPlaying() async {
        while isPlaying() { try? await Task.sleep(nanoseconds: 1_000_000_000) }
    }

    private func waitUntilActive() async {
        for _ in 0..<10 where UIApplication.shared.applicationState != .active { try? await Task.sleep(nanoseconds: 300_000_000) }
    }

    func dropExpired() {
        if rewarded != nil, Date().timeIntervalSince(rewardedLoadedAt) > Self.adLifetime, onRewardedDismiss == nil { rewarded = nil; rewardedReady = false }
        if interstitial != nil, Date().timeIntervalSince(interstitialLoadedAt) > Self.adLifetime, onInterstitialDismiss == nil { interstitial = nil }
    }

    func loadRewarded() async {
        guard sdkStarted, rewarded == nil, !loadingRewarded, !Purchases.shared.removeAds else { return }
        loadingRewarded = true
        defer { loadingRewarded = false }
        let ad: RewardedAd? = await withCheckedContinuation { c in
            RewardedAd.load(with: rewardedUnit, request: Request()) { ad, _ in c.resume(returning: ad) }
        }
        ad?.fullScreenContentDelegate = self
        rewarded = ad
        rewardedLoadedAt = Date()
        rewardedReady = ad != nil
        if ad == nil {   // retry later: 30 s, 60 s, ... up to 5 min
            rewardedRetries += 1
            let wait = UInt64(min(300, 30 * rewardedRetries)) * 1_000_000_000
            Task { [weak self] in try? await Task.sleep(nanoseconds: wait); await self?.loadRewarded() }
        } else { rewardedRetries = 0 }
    }

    func loadInterstitial() async {
        guard sdkStarted, interstitial == nil, !loadingInterstitial else { return }
        loadingInterstitial = true
        defer { loadingInterstitial = false }
        let ad: InterstitialAd? = await withCheckedContinuation { c in
            InterstitialAd.load(with: interstitialUnit, request: Request()) { ad, _ in c.resume(returning: ad) }
        }
        ad?.fullScreenContentDelegate = self
        interstitial = ad
        interstitialLoadedAt = Date()
        if ad == nil {   // retry later: 30 s, 60 s, ... up to 5 min
            interstitialRetries += 1
            let wait = UInt64(min(300, 30 * interstitialRetries)) * 1_000_000_000
            Task { [weak self] in
                try? await Task.sleep(nanoseconds: wait)
                guard !Purchases.shared.removeAds else { return }
                await self?.loadInterstitial()
            }
        } else { interstitialRetries = 0 }
    }

    /// A run ended (any mode): cleared or not, it counts toward the interstitial.
    func countRun() {
        let d = UserDefaults.standard
        d.set(d.integer(forKey: Self.lifetimePlaysKey) + 1, forKey: Self.lifetimePlaysKey)
        runsSinceAd += 1
    }

    var inNewPlayerGrace: Bool {
        let d = UserDefaults.standard
        let first: Date
        if let v = d.object(forKey: Self.firstSeenKey) as? Date { first = v } else { first = Date(); d.set(first, forKey: Self.firstSeenKey) }
        return Date().timeIntervalSince(first) < Self.graceSeconds && d.integer(forKey: Self.lifetimePlaysKey) < Self.gracePlays
    }

    /// Called when the player leaves a result card. Shows an interstitial if one is due; returns after it closes.
    /// `always`: the end of a 100人バトル — everyone sees one (no "every 2 runs" / 60 s rule; still never for "Remove Ads" buyers).
    func showInterstitialIfDue(always: Bool = false) async {
        guard !Purchases.shared.removeAds, !presenting else { return }
        dropExpired()
        guard always || (runsSinceAd >= Self.runsBetweenInterstitials && Date().timeIntervalSince(lastAdAt) >= Self.minSecondsBetweenAds),
              let ad = interstitial, let vc = Self.topViewController() else {
            if interstitial == nil { Task { await loadInterstitial() } }   // never make the result card wait for a load
            return
        }
        runsSinceAd = 0
        lastAdAt = Date()
        presenting = true
        AudioEngine.shared.appDidEnterBackground()
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            onInterstitialDismiss = { cont.resume() }
            ad.present(from: vc)
        }
        presenting = false
        AudioEngine.shared.appWillEnterForeground()
    }

    /// Plays the rewarded ad; true if the reward was earned. No ad available -> false immediately.
    func showRewarded() async -> Bool {
        dropExpired()
        guard !presenting, let ad = rewarded, let vc = Self.topViewController() else { return false }
        earned = false
        presenting = true
        AudioEngine.shared.appDidEnterBackground()
        let ok = await withCheckedContinuation { cont in
            onRewardedDismiss = { cont.resume(returning: $0) }
            ad.present(from: vc) { [weak self] in self?.earned = true }
        }
        presenting = false
        AudioEngine.shared.appWillEnterForeground()
        return ok
    }

    nonisolated func adWillPresentFullScreenContent(_ ad: FullScreenPresentingAd) {
        Task { @MainActor in if onInterstitialDismiss != nil { interstitialShown = true } }
    }
    nonisolated func adDidDismissFullScreenContent(_ ad: FullScreenPresentingAd) {
        Task { @MainActor in await finishPresentation() }
    }
    nonisolated func ad(_ ad: FullScreenPresentingAd, didFailToPresentFullScreenContentWithError error: Error) {
        Task { @MainActor in earned = false; await finishPresentation() }
    }

    private func finishPresentation() async {
        if let h = onInterstitialDismiss {
            interstitial = nil
            onInterstitialDismiss = nil
            if interstitialShown { offerRemoveAds = true; interstitialShown = false }
            lastAdAt = Date()
            h()
            await loadInterstitial()
            return
        }
        rewarded = nil
        rewardedReady = false
        lastAdAt = Date()   // no interstitial right after a rewarded ad
        // some networks report the reward just after the ad closes: give it a moment
        if !earned { try? await Task.sleep(nanoseconds: 500_000_000) }
        let h = onRewardedDismiss
        onRewardedDismiss = nil
        h?(earned)
        await loadRewarded()
    }

    static func topViewController() -> UIViewController? {
        let scene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first { $0.activationState == .foregroundActive }
        var vc = scene?.windows.first(where: \.isKeyWindow)?.rootViewController
        while let p = vc?.presentedViewController { vc = p }
        return vc
    }
}
