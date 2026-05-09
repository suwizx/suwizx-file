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
    @State private var selectedTab = 0
    
    var body: some View {
        TabView(selection: $selectedTab) {
            // Home / Files Tab
            NavigationSplitView {
                List(selection: $sidebarSelection) {
                    allFilesLink
                    categorySection
                    pathSection
                }
                .navigationTitle("Storage")
#if os(macOS)
                .navigationSplitViewColumnWidth(min: 200, ideal: 250)
#endif
            } detail: {
                MainFileGridView(viewModel: viewModel, selection: $sidebarSelection)
            }
            .tabItem {
                Label("Files", systemImage: "folder.fill")
            }
            .tag(0)
            
            // Settings or placeholders for other tabs
            Text("Recent Files")
                .tabItem {
                    Label("Recent", systemImage: "clock.fill")
                }
                .tag(1)
            
            SettingsView()
                .tabItem {
                    Label("Settings", systemImage: "gear")
                }
                .tag(2)
        }
        .accentColor(.blue)
    }
    
    private var allFilesLink: some View {
        NavigationLink(value: SidebarItem.all) {
            Label("All Files", systemImage: "tray.full.fill")
        }
    }
    
    private var categorySection: some View {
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
    }
    
    private var pathSection: some View {
        Group {
            if !viewModel.breadcrumbs.isEmpty {
                Section("Path") {
                    ForEach(viewModel.breadcrumbs) { breadcrumb in
                        Button {
                            Task { await viewModel.navigateToBreadcrumb(breadcrumb) }
                        } label: {
                            Label(breadcrumb.name, systemImage: "folder")
                        }
                    }
                }
            }
        }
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
                backgroundView
                
                List {
                    if let error = viewModel.error {
                        errorView(error)
                            .listRowBackground(Color.clear)
                            .listRowSeparator(.hidden)
                    } else {
                        folderSection
                        fileSection
                        emptyStateView
                    }
                }
                .listStyle(.insetGrouped)
                .scrollContentBackground(.hidden)
                .refreshable {
                    await viewModel.loadContent()
                }
                
                loadingOverlay
            }
            .navigationDestination(for: File.self) { file in
                FileDetailView(file: file, viewModel: viewModel)
            }
            .navigationTitle(viewModel.currentFolder?.name ?? "My Files")
            .toolbar { toolbarContent }
        }
        .task { await viewModel.loadContent() }
        .fileImporter(isPresented: $showingUploadPicker, allowedContentTypes: [.item], allowsMultipleSelection: false) { handleUpload($0) }
        .alert("New Folder", isPresented: $showingNewFolderDialog) { newFolderAlertActions }
        .alert("Delete Item", isPresented: $showingDeleteAlert, presenting: itemToDelete) { deleteAlertActions($0) } message: { deleteAlertMessage($0) }
        .onChange(of: selection) { handleSelectionChange($0, $1) }
    }
    
    // MARK: - Subviews
    
    private var backgroundView: some View {
        ZStack {
            Color(uiColor: .systemGroupedBackground)
            LinearGradient(gradient: Gradient(colors: [Color.blue.opacity(0.1), Color.purple.opacity(0.15)]), startPoint: .topLeading, endPoint: .bottomTrailing)
        }
        .ignoresSafeArea()
    }
    
    private func errorView(_ error: Error) -> some View {
        ErrorFallbackView(error: error) {
            Task { await viewModel.loadContent() }
        }
    }
    
    private var folderSection: some View {
        Group {
            if !viewModel.directories.isEmpty {
                Section("Folders") {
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
                    .padding(.vertical, 8)
                }
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())
                .listRowSeparator(.hidden)
            }
        }
    }
    
    private var fileSection: some View {
        Group {
            if !viewModel.files.isEmpty {
                Section("Files") {
                    ForEach(viewModel.files) { file in
                        NavigationLink(value: file) {
                            FileCell(file: file)
                        }
                        .listRowBackground(
                            RoundedRectangle(cornerRadius: 12)
                                .fill(.ultraThinMaterial)
                                .padding(.horizontal, 4)
                                .padding(.vertical, 2)
                        )
                        .contextMenu {
                            fileContextMenu(file)
                        }
                    }
                }
            }
        }
    }
    
    private func fileContextMenu(_ file: File) -> some View {
        Group {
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
    
    private var emptyStateView: some View {
        Group {
            if viewModel.directories.isEmpty && viewModel.files.isEmpty && !viewModel.isLoading {
                ContentUnavailableView("Empty Folder", systemImage: "folder.badge.minus", description: Text("No files or folders found."))
                    .padding(.top, 100)
            }
        }
    }
    
    private var loadingOverlay: some View {
        Group {
            if viewModel.isLoading {
                ProgressView()
                    .glassStyle()
                    .padding()
            }
        }
    }
    
    // MARK: - Toolbar & Alerts
    
    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItemGroup(placement: .navigation) {
            if !viewModel.currentPath.isEmpty {
                Button {
                    Task { await viewModel.navigateBack() }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "chevron.left")
                        Text("Previous")
                    }
                }
                .help("Previous Folder")

                Button {
                    Task { await viewModel.navigateToRoot() }
                } label: {
                    Image(systemName: "house")
                }
                .help("Home")
            }
        }
        
        ToolbarItemGroup(placement: .primaryAction) {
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
    
    @ViewBuilder
    private var newFolderAlertActions: some View {
        TextField("Folder Name", text: $newFolderName)
        Button("Cancel", role: .cancel) { newFolderName = "" }
        Button("Create") {
            let name = newFolderName
            newFolderName = ""
            Task { await viewModel.createFolder(name: name) }
        }
    }
    
    @ViewBuilder
    private func deleteAlertActions(_ target: DeleteTarget) -> some View {
        Button("Delete \(target.name)", role: .destructive) {
            Task {
                switch target {
                case .file(let file): await viewModel.deleteFile(file)
                case .folder(let folder): await viewModel.deleteFolder(folder)
                }
            }
        }
        Button("Cancel", role: .cancel) { itemToDelete = nil }
    }
    
    private func deleteAlertMessage(_ target: DeleteTarget) -> Text {
        Text("Are you sure you want to delete '\(target.name)'? This action cannot be undone.")
    }
    
    // MARK: - Handlers
    
    private func handleUpload(_ result: Result<[URL], Error>) {
        switch result {
        case .success(let urls):
            if let url = urls.first {
                Task { await viewModel.uploadFile(url: url) }
            }
        case .failure(let error):
            print("Error picking file: \(error)")
        }
    }
    
    private func handleSelectionChange(_ old: SidebarItem?, _ newValue: SidebarItem?) {
        print("DEBUG [View]: 🖱️ Selection changed from \(String(describing: old)) to \(String(describing: newValue))")
        Task {
            if case .folder(let folder) = newValue {
                print("DEBUG [View]: Switching to folder: \(folder.name)")
                await viewModel.navigateTo(folder: folder)
            } else if newValue == .all {
                print("DEBUG [View]: Switching to all files (root)")
                await viewModel.navigateToRoot()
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
        .glassStyle(cornerRadius: 16)
        .shadow(color: .black.opacity(0.05), radius: 8, x: 0, y: 4)
    }
}

struct FileCell: View {
    let file: File
    var body: some View {
        HStack(spacing: 16) {
            FileIcon(type: file.type)
                .font(.title2)
                .foregroundStyle(Color.secondary)
                .frame(width: 32)
            
            VStack(alignment: .leading, spacing: 4) {
                Text(file.name)
                    .font(.body)
                    .fontWeight(.medium)
                    .foregroundStyle(.primary)
                Text("\(file.sizeString) • \(file.createdAt ?? Date(), format: .relative(presentation: .named))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            
            Spacer()
        }
        .padding(.vertical, 4)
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
