import SwiftUI

@main
struct DevDeckApp: App {
    var body: some Scene {
        WindowGroup(id: "workspace") {
            MainWorkspaceView()
        }
    }
}
