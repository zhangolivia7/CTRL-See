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
            MenuBarLabel()
        }
        .menuBarExtraStyle(.window)
    }
}

/// The menu bar icon. Flashes a lock for a moment when a copy was skipped as a secret.
private struct MenuBarLabel: View {
    @ObservedObject private var store = ClipStore.shared

    var body: some View {
        if store.skippedAt != nil {
            Image(systemName: "lock.fill")
        } else {
            Image(nsImage: MenuBarGlyph.image)
        }
    }
}
