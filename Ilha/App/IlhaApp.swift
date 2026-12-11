import SwiftUI

@main
struct IlhaApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        // A janela de ajustes é aberta pelo AppDelegate (o app vive no menu bar).
        Settings { EmptyView() }
    }
}
