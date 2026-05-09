import SwiftUI
import QuickLook
import CoreImage.CIFilterBuiltins

struct FileDetailView: View {
    let file: File
    var viewModel: FileBrowserViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var previewURL: URL?
    @State private var isDownloading = false
    @State private var showingDeleteAlert = false
    @State private var showingQRCode = false
    @State private var showingCopyToast = false
    
    // QR Code Generation
    let context = CIContext()
    let filter = CIFilter.qrCodeGenerator()
    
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
                        
                        Button {
                            copyToClipboard()
                        } label: {
                            Label(showingCopyToast ? "Copied!" : "Copy Link", systemImage: "doc.on.doc")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(GlassButton())
                    }
                    
                    HStack(spacing: 12) {
                        Button {
                            showingQRCode = true
                        } label: {
                            Label("QR Code", systemImage: "qrcode")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(GlassButton())
                        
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
        .sheet(isPresented: $showingQRCode) {
            QRCodeSheet(url: file.absoluteDownloadURL?.absoluteString ?? "", fileName: file.name)
                .presentationDetents([.medium])
        }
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
    
    private func copyToClipboard() {
        if let url = file.absoluteDownloadURL {
            UIPasteboard.general.string = url.absoluteString
            withAnimation {
                showingCopyToast = true
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                withAnimation {
                    showingCopyToast = false
                }
            }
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

struct QRCodeSheet: View {
    let url: String
    let fileName: String
    @Environment(\.dismiss) private var dismiss
    
    let context = CIContext()
    let filter = CIFilter.qrCodeGenerator()
    
    var body: some View {
        NavigationStack {
            ZStack {
                LinearGradient(gradient: Gradient(colors: [Color.blue.opacity(0.1), Color.purple.opacity(0.1)]), startPoint: .topLeading, endPoint: .bottomTrailing)
                    .ignoresSafeArea()
                
                VStack(spacing: 24) {
                    Text(fileName)
                        .font(.headline)
                        .multilineTextAlignment(.center)
                    
                    if let image = generateQRCode(from: url) {
                        Image(uiImage: image)
                            .interpolation(.none)
                            .resizable()
                            .scaledToFit()
                            .frame(width: 200, height: 200)
                            .padding()
                            .glassStyle()
                    }
                    
                    Text("Scan this QR code to download the file directly on another device.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal)
                    
                    Spacer()
                }
                .padding(.top, 40)
            }
            .navigationTitle("QR Share")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
    
    func generateQRCode(from string: String) -> UIImage? {
        filter.message = Data(string.utf8)
        
        if let outputImage = filter.outputImage {
            if let cgimg = context.createCGImage(outputImage, from: outputImage.extent) {
                return UIImage(cgImage: cgimg)
            }
        }
        
        return nil
    }
}
