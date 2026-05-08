import Foundation
import Observation
import SwiftUI

@Observable
class FileBrowserViewModel {
    var directories: [Folder] = []
    var files: [File] = []
    var isLoading = false
    var error: Error?
    
    var currentFolder: Folder?
    var navigationPath: [Folder] = []
    
    func loadContent() async {
        print("DEBUG [ViewModel]: 🔄 Loading content (folderId: \(currentFolder?.id ?? "root"))")
        isLoading = true
        error = nil
        do {
            let response = try await APIClient.shared.fetchFiles(folderId: currentFolder?.id)
            print("DEBUG [ViewModel]: ✅ Content loaded: \(response.directories.count) dirs, \(response.files.count) files")
            withAnimation {
                self.directories = response.directories
                self.files = response.files
            }
        } catch {
            print("DEBUG [ViewModel]: ❌ Load failed: \(error.localizedDescription)")
            self.error = error
        }
        isLoading = false
    }
    
    func navigateTo(folder: Folder) async {
        print("DEBUG [ViewModel]: 📂 Navigating to folder: \(folder.name)")
        navigationPath.append(folder)
        currentFolder = folder
        await loadContent()
    }
    
    func navigateBack() async {
        print("DEBUG [ViewModel]: ⬅️ Navigating back")
        _ = navigationPath.popLast()
        currentFolder = navigationPath.last
        await loadContent()
    }
    
    func createFolder(name: String) async {
        do {
            _ = try await APIClient.shared.createFolder(name: name, parentId: currentFolder?.id)
            await loadContent()
        } catch {
            self.error = error
        }
    }
    
    func deleteFile(_ file: File) async {
        do {
            try await APIClient.shared.deleteFile(id: file.id)
            await loadContent()
        } catch {
            self.error = error
        }
    }
    
    func deleteFolder(_ folder: Folder) async {
        do {
            try await APIClient.shared.deleteFolder(id: folder.id)
            await loadContent()
        } catch {
            self.error = error
        }
    }
    
    func uploadFile(url: URL) async {
        do {
            _ = try await APIClient.shared.uploadFile(fileURL: url, folderId: currentFolder?.id)
            await loadContent()
        } catch {
            self.error = error
        }
    }
}
