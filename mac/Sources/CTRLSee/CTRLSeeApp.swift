import SwiftUI

@main
struct CTRLSeeApp: App {
    init() {
        // Start listening at launch, not when the menu is first opened.
        Task { @MainActor in ClipStore.shared.start() }
    }

    var body: some Scene {
        MenuBarExtra {
            ContentView()
                .environmentObject(ClipStore.shared)
        } label: {
            Image(nsImage: MenuBarGlyph.image)
        }
        .menuBarExtraStyle(.window)
    }
}
