import SwiftUI
import QuickLook

struct FileDetailView: View {
    let file: File
    var viewModel: FileBrowserViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var previewURL: URL?
    @State private var isDownloading = false
    @State private var showingDeleteAlert = false
    
    var isImage: Bool {
        file.type.lowercased().contains("image")
    }
    
    var body: some View {
        ZStack {
            // ... (rest of view content)
            LinearGradient(gradient: Gradient(colors: [Color.blue.opacity(0.1), Color.purple.opacity(0.1)]), startPoint: .topLeading, endPoint: .bottomTrailing)
                .ignoresSafeArea()
            
            VStack(spacing: 24) {
                // ... (preview area and info)
                // File Preview Area
                GlassCard {
                    VStack(spacing: 16) {
                        if isImage {
                            AsyncImage(url: file.absoluteDownloadURL) { image in
                                image
                                    .resizable()
                                    .aspectRatio(contentMode: .fit)
                                    .frame(maxHeight: 300)
                                    .clipShape(RoundedRectangle(cornerRadius: 12))
                            } placeholder: {
                                ProgressView()
                                    .frame(height: 300)
                            }
                        } else {
                            VStack(spacing: 16) {
                                FileIcon(type: file.type)
                                    .font(.system(size: 80))
                                    .foregroundStyle(.secondary)
                                Text(file.type.uppercased())
                                    .font(.caption)
                                    .fontWeight(.bold)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 4)
                                    .background(.secondary.opacity(0.2))
                                    .clipShape(Capsule())
                            }
                            .frame(height: 300)
                            .frame(maxWidth: .infinity)
                        }
                    }
                }
                .padding(.horizontal)
                
                // File Info
                VStack(spacing: 8) {
                    Text(file.name)
                        .font(.title2)
                        .fontWeight(.bold)
                        .multilineTextAlignment(.center)
                    
                    Text("\(file.sizeString) • \(file.createdAt ?? Date(), format: .dateTime)")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                
                // Action Menu
                VStack(spacing: 12) {
                    Button {
                        downloadAndPreview()
                    } label: {
                        Label(isDownloading ? "Downloading..." : "Download & Preview", systemImage: "arrow.down.circle.fill")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(GlassButton())
                    .disabled(isDownloading)
                    
                    HStack(spacing: 12) {
                        if let url = file.absoluteDownloadURL {
                            ShareLink(item: url) {
                                Label("Share", systemImage: "square.and.arrow.up")
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(GlassButton())
                        }
                        
                        Button(role: .destructive) {
                            showingDeleteAlert = true
                        } label: {
                            Label("Delete", systemImage: "trash")
                                .frame(maxWidth: .infinity)
                                .foregroundStyle(.red)
                        }
                        .buttonStyle(GlassButton())
                    }
                }
                .padding(.horizontal)
                
                Spacer()
            }
            .padding(.top)
        }
        .navigationTitle("File Details")
        .navigationBarTitleDisplayMode(.inline)
        .quickLookPreview($previewURL)
        .alert("Delete File", isPresented: $showingDeleteAlert) {
            Button("Delete", role: .destructive) {
                Task {
                    await viewModel.deleteFile(file)
                    dismiss()
                }
            }
            Button("Cancel", role: .cancel) { }
        } message: {
            Text("Are you sure you want to delete '\(file.name)'? This action cannot be undone.")
        }
    }
    
    private func downloadAndPreview() {
        guard let url = file.absoluteDownloadURL else { return }
        isDownloading = true
        
        Task {
            do {
                let (tempURL, _) = try await URLSession.shared.download(from: url)
                // Move to a location with the correct filename for QuickLook
                let destinationURL = FileManager.default.temporaryDirectory.appendingPathComponent(file.name)
                try? FileManager.default.removeItem(at: destinationURL)
                try FileManager.default.moveItem(at: tempURL, to: destinationURL)
                
                await MainActor.run {
                    self.previewURL = destinationURL
                    self.isDownloading = false
                }
            } catch {
                print("DEBUG [Detail]: ❌ Download failed: \(error.localizedDescription)")
                isDownloading = false
            }
        }
    }
}
