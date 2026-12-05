import SwiftUI

@main
struct LineDashApp: App {
    @State private var model: AppModel

    init() {
        AudioEngine.shared.start()
        GameCenter.shared.authenticate()
        Purchases.shared.start()
        _model = State(initialValue: AppModel())
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(model)
                .onAppear { AudioEngine.shared.bgm(.title); GameCenter.shared.presentPendingSignIn() }
                .task { try? await Task.sleep(nanoseconds: 1_500_000_000); await AdsService.shared.start() }
        }
    }
}
