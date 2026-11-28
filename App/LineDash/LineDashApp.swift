import SwiftUI

@main
struct LineDashApp: App {
    @State private var model: AppModel

    init() {
        AudioEngine.shared.start()
        GameCenter.shared.authenticate()
        _model = State(initialValue: AppModel())
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(model)
                .onAppear { AudioEngine.shared.bgm(.title); GameCenter.shared.presentPendingSignIn() }
        }
    }
}
