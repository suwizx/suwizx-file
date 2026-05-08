import SwiftUI
import UniformTypeIdentifiers

enum SidebarItem: Hashable {
    case all
    case photos
    case documents
    case archives
    case folder(Folder)
}

struct ContentView: View {
    @State private var viewModel = FileBrowserViewModel()
    @State private var sidebarSelection: SidebarItem? = .all
    
    var body: some View {
        NavigationSplitView {
            List(selection: $sidebarSelection) {
                NavigationLink(value: SidebarItem.all) {
                    Label("All Files", systemImage: "tray.full.fill")
                }
                
                Section("Categories") {
                    NavigationLink(value: SidebarItem.photos) {
                        Label("Photos", systemImage: "photo")
                    }
                    NavigationLink(value: SidebarItem.documents) {
                        Label("Documents", systemImage: "doc.text")
                    }
                    NavigationLink(value: SidebarItem.archives) {
                        Label("Archives", systemImage: "archivebox")
                    }
                }
                
                if !viewModel.navigationPath.isEmpty {
                    Section("Recent Folders") {
                        ForEach(viewModel.navigationPath) { folder in
                            NavigationLink(value: SidebarItem.folder(folder)) {
                                Label(folder.name, systemImage: "folder")
                            }
                        }
                    }
                }
            }
            .navigationTitle("Storage")
#if os(macOS)
            .navigationSplitViewColumnWidth(min: 200, ideal: 250)
#endif
        } detail: {
            MainFileGridView(viewModel: viewModel, selection: $sidebarSelection)
        }
        .accentColor(.blue)
    }
}

struct MainFileGridView: View {
    @Bindable var viewModel: FileBrowserViewModel
    @Binding var selection: SidebarItem?

    @State private var showingUploadPicker = false
    @State private var showingNewFolderDialog = false
    @State private var newFolderName = ""

    // Delete Confirmation State
    @State private var itemToDelete: DeleteTarget?
    @State private var showingDeleteAlert = false

    enum DeleteTarget {
        case file(File)
        case folder(Folder)

        var name: String {
            switch self {
            case .file(let f): return f.name
            case .folder(let f): return f.name
            }
        }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                // ... (background)
                LinearGradient(gradient: Gradient(colors: [Color.blue.opacity(0.1), Color.purple.opacity(0.1)]), startPoint: .topLeading, endPoint: .bottomTrailing)
                    .ignoresSafeArea()

                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        if let error = viewModel.error {
                            // ... (error view)
                            ErrorFallbackView(error: error) {
                                Task { await viewModel.loadContent() }
                            }
                            .padding(.top, 40)
                        } else {
                            if !viewModel.directories.isEmpty {
                                SectionHeader(title: "Folders")
                                LazyVGrid(columns: [GridItem(.adaptive(minimum: 150))], spacing: 16) {
                                    ForEach(viewModel.directories) { folder in
                                        FolderCell(folder: folder)
                                            .onTapGesture {
                                                Task { await viewModel.navigateTo(folder: folder) }
                                            }
                                            .contextMenu {
                                                Button(role: .destructive) {
                                                    itemToDelete = .folder(folder)
                                                    showingDeleteAlert = true
                                                } label: {
                                                    Label("Delete", systemImage: "trash")
                                                }
                                            }
                                    }
                                }
                            }

                            if !viewModel.files.isEmpty {
                                SectionHeader(title: "Files")
                                VStack(spacing: 12) {
                                    ForEach(viewModel.files) { file in
                                        NavigationLink(value: file) {
                                            FileCell(file: file)
                                        }
                                        .buttonStyle(.plain)
                                        .contextMenu {
                                            Button {
                                                if let url = file.absoluteDownloadURL {
                                        #if os(iOS)
                                                    UIApplication.shared.open(url)
                                        #else
                                                    NSWorkspace.shared.open(url)
                                        #endif
                                                }
                                            } label: {
                                                Label("Download", systemImage: "arrow.down.circle")
                                            }

                                            Button(role: .destructive) {
                                                itemToDelete = .file(file)
                                                showingDeleteAlert = true
                                            } label: {
                                                Label("Delete", systemImage: "trash")
                                            }
                                        }
                                    }
                                }
                            }

                            
                            if viewModel.directories.isEmpty && viewModel.files.isEmpty && !viewModel.isLoading {
                                ContentUnavailableView("Empty Folder", systemImage: "folder.badge.minus", description: Text("No files or folders found."))
                                    .padding(.top, 100)
                            }
                        }
                    }
                    .padding()
                }
                .refreshable {
                    await viewModel.loadContent()
                }
                
                if viewModel.isLoading {
                    ProgressView()
                        .glassStyle()
                        .padding()
                }
            }
            .navigationDestination(for: File.self) { file in
                FileDetailView(file: file, viewModel: viewModel)
            }
            .navigationTitle(viewModel.currentFolder?.name ?? "My Files")
            .toolbar {
                ToolbarItemGroup(placement: .primaryAction) {
                    if !viewModel.navigationPath.isEmpty {
                        Button {
                            Task { await viewModel.navigateBack() }
                        } label: {
                            Image(systemName: "chevron.left")
                        }
                    }
                    
                    Button {
                        showingNewFolderDialog = true
                    } label: {
                        Image(systemName: "folder.badge.plus")
                    }
                    
                    Button {
                        showingUploadPicker = true
                    } label: {
                        Image(systemName: "plus.circle.fill")
                            .font(.title3)
                    }
                }
            }
        }
        .task {
            await viewModel.loadContent()
        }
        .fileImporter(isPresented: $showingUploadPicker, allowedContentTypes: [.item], allowsMultipleSelection: false) { result in
            switch result {
            case .success(let urls):
                if let url = urls.first {
                    Task { await viewModel.uploadFile(url: url) }
                }
            case .failure(let error):
                print("Error picking file: \(error)")
            }
        }
        .alert("New Folder", isPresented: $showingNewFolderDialog) {
            TextField("Folder Name", text: $newFolderName)
            Button("Cancel", role: .cancel) { newFolderName = "" }
            Button("Create") {
                let name = newFolderName
                newFolderName = ""
                Task { await viewModel.createFolder(name: name) }
            }
        }
        .alert("Delete Item", isPresented: $showingDeleteAlert, presenting: itemToDelete) { target in
            Button("Delete \(target.name)", role: .destructive) {
                Task {
                    switch target {
                    case .file(let file):
                        await viewModel.deleteFile(file)
                    case .folder(let folder):
                        await viewModel.deleteFolder(folder)
                    }
                }
            }
            Button("Cancel", role: .cancel) { itemToDelete = nil }
        } message: { target in
            Text("Are you sure you want to delete '\(target.name)'? This action cannot be undone.")
        }
        .onChange(of: selection) { old, newValue in
            print("DEBUG [View]: 🖱️ Selection changed from \(String(describing: old)) to \(String(describing: newValue))")
            Task {
                if case .folder(let folder) = newValue {
                    print("DEBUG [View]: Switching to folder: \(folder.name)")
                    viewModel.currentFolder = folder
                } else if newValue == .all {
                    print("DEBUG [View]: Switching to all files (root)")
                    viewModel.currentFolder = nil
                }
                await viewModel.loadContent()
            }
        }
    }
}

struct SectionHeader: View {
    let title: String
    var body: some View {
        Text(title)
            .font(.headline)
            .padding(.leading, 4)
    }
}

struct FolderCell: View {
    let folder: Folder
    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "folder.fill")
                .font(.system(size: 40))
                .foregroundStyle(.blue.gradient)
            Text(folder.name)
                .font(.subheadline)
                .fontWeight(.medium)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 20)
        .glassStyle()
    }
}

struct FileCell: View {
    let file: File
    var body: some View {
        HStack(spacing: 16) {
            FileIcon(type: file.type)
                .font(.title2)
                .foregroundStyle(Color.secondary)
            
            VStack(alignment: .leading, spacing: 4) {
                Text(file.name)
                    .font(.body)
                    .fontWeight(.medium)
                Text("\(file.sizeString) • \(file.createdAt ?? Date(), format: .relative(presentation: .named))")
                    .font(.caption)
                    .foregroundStyle(Color.secondary)
            }
            
            Spacer()
            
            Image(systemName: "chevron.right")
                .font(.caption2)
                .foregroundStyle(Color.secondary.opacity(0.5))
        }
        .padding()
        .glassStyle()
    }
}

struct FileIcon: View {
    let type: String
    var body: some View {
        Image(systemName: iconName(for: type))
    }
    
    func iconName(for type: String) -> String {
        let type = type.lowercased()
        if type.contains("image") { return "photo.fill" }
        if type.contains("pdf") { return "doc.richtext.fill" }
        if type.contains("video") { return "play.rectangle.fill" }
        if type.contains("audio") { return "music.note" }
        if type.contains("zip") || type.contains("archive") { return "doc.zipper" }
        return "doc.fill"
    }
}

struct ErrorFallbackView: View {
    let error: Error
    let retryAction: () -> Void
    
    var body: some View {
        VStack(spacing: 24) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 60))
                .foregroundStyle(.orange.gradient)
                .symbolEffect(.bounce, value: 1)
            
            VStack(spacing: 8) {
                Text("Something went wrong")
                    .font(.title3)
                    .fontWeight(.bold)
                
                Text(error.localizedDescription)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .padding(.horizontal)
            
            Button(action: retryAction) {
                Label("Try Again", systemImage: "arrow.clockwise")
                    .fontWeight(.semibold)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 10)
            }
            .buttonStyle(GlassButton())
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 40)
        .glassStyle()
    }
}
