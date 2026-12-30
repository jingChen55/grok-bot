import SwiftUI
#if canImport(GrokBotCore)
import GrokBotCore
#endif

@main
struct GrokBotAppleApp: App {
    @StateObject private var store = GrokBotStore()

    var body: some Scene {
        WindowGroup("Grok Bot") {
            GrokBotRootView(store: store)
                #if os(macOS)
                .frame(minWidth: 420, idealWidth: 430, maxWidth: 960, minHeight: 740, idealHeight: 860)
                #endif
        }
        #if os(macOS)
        .defaultSize(width: 430, height: 860)
        #endif
    }
}
