import SwiftUI

struct TranscriptionView: View {
    @ObservedObject var viewModel: TranscriptionViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Typeless for macOS")
                .font(.title)
                .fontWeight(.semibold)

            Text("Core flow: capture audio -> transcribe speech -> show text")
                .font(.subheadline)
                .foregroundStyle(.secondary)

            HStack(spacing: 12) {
                Button(action: viewModel.toggleRecording) {
                    Text(viewModel.isRecording ? "Stop Recording" : "Start Recording")
                        .frame(minWidth: 140)
                }
                .keyboardShortcut("r", modifiers: [.command, .shift])

                Text(viewModel.statusMessage)
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("Transcript")
                    .font(.headline)

                ScrollView {
                    Text(viewModel.transcript.isEmpty ? "Speech transcript will appear here." : viewModel.transcript)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .textSelection(.enabled)
                        .padding(12)
                }
                .background(Color(nsColor: .textBackgroundColor))
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            }

            if let error = viewModel.errorMessage {
                Text(error)
                    .font(.callout)
                    .foregroundStyle(.red)
            }

            Spacer()
        }
        .padding(20)
        .onAppear {
            viewModel.preparePermissions()
        }
    }
}
