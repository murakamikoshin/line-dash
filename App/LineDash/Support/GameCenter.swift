import CryptoKit
import GameKit
import LineDashCore
import Observation

/// Endless ranking on Game Center: "today" = a recurring leaderboard (1 day, restarting at 20:00 UTC = 5:00 JST,
/// the same moment the daily course changes), "all time" = a classic leaderboard.
/// Both must be created in App Store Connect with these IDs (see docs/OWNER_TASKS.md).
@MainActor
@Observable
final class GameCenter {
    static let shared = GameCenter()
    static let dailyID = "nazotterun.endless.daily"
    static let allTimeID = "nazotterun.endless.alltime"
    /// Longest possible endless run is ~15,000 m (100 sections); anything far beyond is not a real score.
    static let maxMeters = 20_000

    enum Tab { case today, allTime }
    struct Row: Identifiable { let id: String; let rank: Int; let name: String; let meters: Int; let me: Bool }
    enum State: Equatable { case idle, loading, loaded, signedOut, failed }

    private(set) var authenticated = false
    private(set) var rows: [Row] = []
    private(set) var myRank: Int? = nil
    private(set) var total = 0
    private(set) var state: State = .idle
    private var loadToken = 0

    /// Sign-in sheet handed over before a window existed; shown by `presentPendingSignIn()` once the UI is up.
    private var pendingSignIn: UIViewController? = nil

    func authenticate() {
        GKLocalPlayer.local.authenticateHandler = { [weak self] vc, _ in
            Task { @MainActor in
                guard let self else { return }
                if let vc { self.pendingSignIn = vc; self.presentPendingSignIn() }
                self.authenticated = GKLocalPlayer.local.isAuthenticated
            }
        }
    }

    func presentPendingSignIn() {
        guard let vc = pendingSignIn,
              let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first(where: { $0.activationState == .foregroundActive }),
              var top = scene.windows.first(where: \.isKeyWindow)?.rootViewController else { return }
        while let p = top.presentedViewController { top = p }
        pendingSignIn = nil
        top.present(vc, animated: true)
    }

    /// Sends one endless result to both boards (Game Center keeps each player's best).
    func submit(meters: Int) async {
        guard GKLocalPlayer.local.isAuthenticated, meters > 0, meters <= Self.maxMeters else { return }
        // the ranking name travels inside the score (NameCode); 0 = no name
        try? await GKLeaderboard.submitScore(meters, context: RankingName.context, player: GKLocalPlayer.local,
                                             leaderboardIDs: [Self.dailyID, Self.allTimeID])
    }

    func load(_ tab: Tab) async {
        loadToken += 1
        let my = loadToken
        guard GKLocalPlayer.local.isAuthenticated else { state = .signedOut; rows = []; return }
        state = .loading
        do {
            let id = tab == .today ? Self.dailyID : Self.allTimeID
            guard let board = try await GKLeaderboard.loadLeaderboards(IDs: [id]).first else { throw CancellationError() }
            let (local, entries, count) = try await board.loadEntries(for: .global, timeScope: .allTime, range: NSRange(location: 1, length: 20))
            guard my == loadToken else { return }
            let me = GKLocalPlayer.local.gamePlayerID
            await RankingBlocks.shared.refresh()
            guard my == loadToken else { return }
            rows = entries.compactMap { e in
                let id = e.player.gamePlayerID, isMe = id == me
                let name = isMe && !Store.shared.nick.isEmpty ? Store.shared.nick : RankingName.shown(context: e.context, alias: e.player.alias)
                if !isMe && RankingBlocks.shared.isHidden(id: id, name: name) { return nil }
                return Row(id: id, rank: e.rank, name: name, meters: e.score, me: isMe)
            }
            myRank = local?.rank
            total = count
            state = .loaded
        } catch {
            guard my == loadToken else { return }
            rows = []; state = .failed
        }
    }
}
