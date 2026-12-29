import SwiftUI

@main
struct SNBCoachApp: App {
    @State private var store = RideStore(root: AppSetup.storageRoot)

    var body: some Scene {
        WindowGroup {
            HomeView()
                .environment(store)
                .modelContainer(store.container)
                .preferredColorScheme(AppSetup.appearance)
        }
    }
}
