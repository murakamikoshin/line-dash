import CryptoKit
import Foundation
import LineDashCore
import Observation

/// The name shown in the endless ranking: chosen in the app, carried in the Game Center score itself.
enum RankingName {
    static let rulesURL = URL(string: "https://koshinstudio.com/nazotterun/terms/")!
    static let contactURL = URL(string: "https://koshinstudio.com/nazotterun/contact/")!

    static var context: Int {
        let n = Store.shared.nick
        return n.isEmpty || NameFilter.isBad(n) ? 0 : (NameCode.encode(n) ?? 0)
    }
    /// another player's name: the chosen one, otherwise the Game Center nickname (never a contact's real name)
    static func shown(context: Int, alias: String) -> String {
        if let n = NameCode.decode(context), !NameFilter.isBad(n) { return n }
        return NameFilter.isBad(alias) ? "Player" : String(alias.prefix(12))
    }
    static func isUsable(_ s: String) -> Bool { NameCode.encode(s) != nil && !NameFilter.isBad(NameCode.clean(s)) }

    /// an e-mail with what is needed to find the entry
    static func reportURL(_ row: GameCenter.Row) -> URL? {
        var c = URLComponents()
        c.scheme = "mailto"
        c.path = "koshinstudio88@gmail.com"
        c.queryItems = [URLQueryItem(name: "subject", value: "Nazotte Run: report a ranking name"),
                        URLQueryItem(name: "body", value: "Name: \(row.name)\nRank: \(row.rank)\nDistance: \(row.meters) m\nID: \(RankingBlocks.hash(row.id))\n\n")]
        return c.url
    }
}

/// Players hidden on this device, plus the operator's list (a small file on our site: hashes of reported players and names).
@MainActor
@Observable
final class RankingBlocks {
    static let shared = RankingBlocks()
    private static let listURL = URL(string: "https://koshinstudio.com/nazotterun/blocklist.json")!
    private struct List: Codable { var players: [String] = []; var names: [String] = [] }

    private(set) var hidden: Set<String> = Set(UserDefaults.standard.stringArray(forKey: "rank.hidden") ?? [])
    private var list: List = (UserDefaults.standard.data(forKey: "rank.blocklist").flatMap { try? JSONDecoder().decode(List.self, from: $0) }) ?? List()
    private var fetchedAt = Date.distantPast

    nonisolated static func hash(_ s: String) -> String { SHA256.hash(data: Data(s.utf8)).map { String(format: "%02x", $0) }.joined() }

    func isHidden(id: String, name: String) -> Bool {
        hidden.contains(Self.hash(id)) || list.players.contains(Self.hash(id)) || list.names.contains(Self.hash(name.lowercased()))
    }
    func hide(_ id: String) { hidden.insert(Self.hash(id)); save() }
    func unhideAll() { hidden = []; save() }
    private func save() { UserDefaults.standard.set(Array(hidden).sorted(), forKey: "rank.hidden") }

    /// at most once an hour; the last list is kept when it cannot be read
    func refresh() async {
        guard Date().timeIntervalSince(fetchedAt) > 3600 else { return }
        fetchedAt = Date()
        var r = URLRequest(url: Self.listURL, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 4)
        r.httpShouldHandleCookies = false
        guard let (d, resp) = try? await URLSession.shared.data(for: r), (resp as? HTTPURLResponse)?.statusCode == 200,
              let l = try? JSONDecoder().decode(List.self, from: d) else { return }
        list = l
        UserDefaults.standard.set(d, forKey: "rank.blocklist")
    }
}
