import Foundation
import Observation
import SwiftUI

@Observable
class FileBrowserViewModel {
    var breadcrumbs: [Breadcrumb] = []
    var directories: [Folder] = []
    var files: [File] = []
    var isLoading = false
    var error: Error?
    
    var currentFolder: Folder?
    var currentPath: String = ""
    
    func loadContent() async {
        print("DEBUG [ViewModel]: 🔄 Loading content (path: \(currentPath))")
        isLoading = true
        error = nil
        do {
            let response = try await APIClient.shared.fetchFiles(path: currentPath)
            print("DEBUG [ViewModel]: ✅ Content loaded: \(response.directories.count) dirs, \(response.files.count) files, \(response.breadcrumbs.count) breadcrumbs")
            withAnimation {
                self.directories = response.directories
                self.files = response.files
                self.breadcrumbs = response.breadcrumbs
            }
        } catch {
            print("DEBUG [ViewModel]: ❌ Load failed: \(error.localizedDescription)")
            self.error = error
        }
        isLoading = false
    }
    
    func navigateTo(folder: Folder) async {
        print("DEBUG [ViewModel]: 📂 Navigating to folder: \(folder.name)")
        currentFolder = folder
        // If we are at root, path is folder name. Otherwise, join.
        if currentPath.isEmpty {
            currentPath = folder.name
        } else {
            currentPath = "\(currentPath)/\(folder.name)"
        }
        await loadContent()
    }
    
    func navigateToBreadcrumb(_ breadcrumb: Breadcrumb) async {
        print("DEBUG [ViewModel]: 📍 Navigating to breadcrumb: \(breadcrumb.name)")
        // Find the index of this breadcrumb to rebuild the path
        if let index = breadcrumbs.firstIndex(where: { $0.id == breadcrumb.id }) {
            let relevantBreadcrumbs = breadcrumbs[0...index]
            currentPath = relevantBreadcrumbs.map { $0.name }.joined(separator: "/")
            await loadContent()
        } else if breadcrumb.id == "root" {
            currentPath = ""
            await loadContent()
        }
    }
    
    func navigateToRoot() async {
        currentPath = ""
        currentFolder = nil
        await loadContent()
    }
    
    func navigateBack() async {
        print("DEBUG [ViewModel]: ⬅️ Navigating back")
        var components = currentPath.components(separatedBy: "/")
        _ = components.popLast()
        currentPath = components.joined(separator: "/")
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
