import GoogleMobileAds
import SwiftUI
import UIKit

/// Anchored adaptive banner at the bottom of the menu cards. Never shown during play, in the shop, or to "Remove Ads" buyers.
/// One banner view is kept alive across menu screens so switching cards does not request a new ad each time.
@MainActor
struct BannerAdBar: View {
    let width: CGFloat

    var body: some View {
        let ads = AdsService.shared
        if ads.bannersAllowed, let unit = ads.bannerUnit {
            let size = currentOrientationAnchoredAdaptiveBanner(width: width)
            BannerAdRepresentable(unit: unit, size: size)
                .frame(width: size.size.width, height: size.size.height)
                .frame(maxWidth: .infinity)
        }
    }
}

@MainActor
private struct BannerAdRepresentable: UIViewRepresentable {
    let unit: String
    let size: AdSize

    func makeUIView(context: Context) -> BannerView {
        let v = BannerHolder.shared.view(unit: unit, size: size)
        return v
    }

    func updateUIView(_ v: BannerView, context: Context) {
        BannerHolder.shared.resize(v, to: size)
    }
}

@MainActor
private final class BannerHolder {
    static let shared = BannerHolder()
    private var banner: BannerView?
    private var lastWidth: CGFloat = 0

    func view(unit: String, size: AdSize) -> BannerView {
        if let b = banner {
            b.removeFromSuperview()
            resize(b, to: size)
            return b
        }
        let b = BannerView(adSize: size)
        b.adUnitID = unit
        b.rootViewController = AdsService.topViewController()
        banner = b
        lastWidth = size.size.width
        b.load(Request())
        return b
    }

    func resize(_ b: BannerView, to size: AdSize) {
        guard abs(size.size.width - lastWidth) > 1 else { return }
        lastWidth = size.size.width
        b.adSize = size
        b.rootViewController = AdsService.topViewController()
        b.load(Request())
    }
}
