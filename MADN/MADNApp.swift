import SwiftUI
import MADNCore

@main struct MADNApp: App {

    var body: some Scene {
        WindowGroup {
            let view = if let session = Session.saved {
                GameView(game: session.game,
                         computerPlayers: session.computerPlayers)
            }
            else {
                GameView()
            }

            view.statusBarHidden()
        }
    }
}
