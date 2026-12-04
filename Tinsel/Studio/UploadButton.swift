import SwiftUI
import TinselKit

/// Stores the Studio's pattern on the lights as a movie, and plays it.
struct UploadButton: View {
    @Environment(AppModel.self) private var model
    @Environment(Studio.self) private var studio
    let target: Target
    @State private var isUploading = false
    @State private var uploaded: Upload?

    var body: some View {
        let upload = Upload(target: target, name: studio.movieName)
        Section {
            Button {
                Task { await send(upload) }
            } label: {
                if isUploading {
                    HStack(spacing: 8) {
                        ProgressView()
                        Text("Uploading…")
                    }
                } else {
                    Label("Upload to Lights", systemImage: "arrow.up.circle.fill")
                }
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(isUploading)
            .listRowInsets(EdgeInsets())
            .listRowBackground(Color.clear)
        } footer: {
            if uploaded == upload {
                Text("“\(upload.name)” is playing on \(model.name(of: target)), and keeps playing after you close Tinsel.")
            } else {
                Text("Saves “\(upload.name)” on the lights and plays it, so it keeps playing after you close Tinsel.")
            }
        }
    }

    private func send(_ upload: Upload) async {
        isUploading = true
        studio.isLive = false
        defer { isUploading = false }
        do {
            try await model.upload(studio, to: upload.target)
            uploaded = upload
        } catch {
            model.problem = error.localizedDescription
        }
    }
}

private struct Upload: Equatable {
    var target: Target
    var name: String
}
