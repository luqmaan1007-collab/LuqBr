import SwiftUI

@main
struct LuqEngineApp: App {
    var body: some Scene {
        WindowGroup {
            EditorView()
                .frame(minWidth: 980, minHeight: 640)
        }
        .windowStyle(.titleBar)
        .commands {
            CommandGroup(replacing: .newItem) {}
        }
    }
}
