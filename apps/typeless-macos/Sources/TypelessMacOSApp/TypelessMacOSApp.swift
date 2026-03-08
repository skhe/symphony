import SwiftUI

@main
struct TypelessMacOSApp: App {
    @StateObject private var viewModel = TranscriptionViewModel()

    var body: some Scene {
        WindowGroup {
            TranscriptionView(viewModel: viewModel)
                .frame(minWidth: 700, minHeight: 420)
        }
    }
}
