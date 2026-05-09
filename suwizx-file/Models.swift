import Foundation

struct APIResponse: Codable {
    let breadcrumbs: [Breadcrumb]
    let directories: [Folder]
    let files: [File]
}

struct Breadcrumb: Codable, Identifiable, Hashable {
    let id: String
    let name: String
}

struct Folder: Codable, Identifiable, Hashable {
    let id: String
    let name: String
    let parentId: String?
    let count: Int
    let createdAt: Date
}

struct File: Codable, Identifiable, Hashable {
    let id: String
    let name: String
    let type: String
    let sizeBytes: Int
    let createdAt: Date?
    let folderId: String?
    let isPublic: Bool
    let downloadUrl: String
    
    var absoluteDownloadURL: URL? {
        if downloadUrl.hasPrefix("http") {
            return URL(string: downloadUrl)
        }
        return URL(string: downloadUrl, relativeTo: Config.baseURL)
    }
    
    var sizeString: String {
        ByteCountFormatter.string(fromByteCount: Int64(sizeBytes), countStyle: .file)
    }
}

struct AppToken: Codable, Identifiable {
    let id: String
    let token: String?
    let preview: String
    let name: String
}
