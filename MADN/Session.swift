import Foundation
import MADNCore

struct Session: Codable {

    let game: Game
    let computerPlayers: Set<Game.Player>

    private static let key = "session"

    static var saved: Session? {
        guard let data = UserDefaults.standard.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(Session.self, from: data)
    }

    func save() {
        let data = try? JSONEncoder().encode(self)
        UserDefaults.standard.set(data, forKey: Self.key)
    }

    static func deleteSaved() {
        UserDefaults.standard.removeObject(forKey: key)
    }
}
