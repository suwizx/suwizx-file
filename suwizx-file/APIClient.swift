import Foundation
import UniformTypeIdentifiers

enum APIError: LocalizedError {
    case invalidURL
    case requestFailed(Error)
    case invalidResponse
    case decodingError(Error)
    case unauthorized
    
    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "The server URL is invalid."
        case .requestFailed(let error):
            return "Network request failed: \(error.localizedDescription)"
        case .invalidResponse:
            return "The server returned an invalid response."
        case .decodingError:
            return "Failed to process data from the server."
        case .unauthorized:
            return "Unauthorized access. Please check your API token."
        }
    }
}

class APIClient {
    static let shared = APIClient()
    private let decoder: JSONDecoder
    
    init() {
        decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
    }
    
    private func request(_ endpoint: String, method: String = "GET", body: Data? = nil, queryParams: [URLQueryItem]? = nil) async throws -> (Data, HTTPURLResponse) {
        print("DEBUG [APIClient]: 🚀 Sending \(method) request to \(endpoint)")
        var urlComponents = URLComponents(url: Config.baseURL.appendingPathComponent(endpoint), resolvingAgainstBaseURL: true)!
        if let queryParams = queryParams {
            urlComponents.queryItems = queryParams
            print("DEBUG [APIClient]: Query Parameters: \(queryParams)")
        }
        
        guard let url = urlComponents.url else { 
            print("DEBUG [APIClient]: ❌ Invalid URL")
            throw APIError.invalidURL 
        }
        
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        
        if !Config.apiToken.isEmpty {
            request.setValue("Bearer \(Config.apiToken)", forHTTPHeaderField: "Authorization")
        }
        
        request.httpBody = body
        
        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let httpResponse = response as? HTTPURLResponse else { 
                print("DEBUG [APIClient]: ❌ Invalid Response Type")
                throw APIError.invalidResponse 
            }
            
            print("DEBUG [APIClient]: ✅ Received Response (\(httpResponse.statusCode)) for \(endpoint)")
            
            if httpResponse.statusCode == 401 {
                print("DEBUG [APIClient]: ❌ Unauthorized")
                throw APIError.unauthorized
            }
            
            return (data, httpResponse)
        } catch {
            print("DEBUG [APIClient]: ❌ Request Failed: \(error.localizedDescription)")
            throw error
        }
    }
    
    func fetchFiles(path: String = "", sort: String = "date-desc") async throws -> APIResponse {
        var queryItems = [
            URLQueryItem(name: "sort", value: sort),
            URLQueryItem(name: "path", value: path)
        ]
        
        let (data, _) = try await request("/api/files", queryParams: queryItems)
        return try decoder.decode(APIResponse.self, from: data)
    }
    
    func createFolder(name: String, parentId: String? = nil) async throws -> Folder {
        let body: [String: String?] = ["name": name, "parentId": parentId]
        let bodyData = try JSONSerialization.data(withJSONObject: body)
        let (data, _) = try await request("/api/files/folders", method: "POST", body: bodyData)
        return try decoder.decode(Folder.self, from: data)
    }
    
    func deleteFile(id: String) async throws {
        _ = try await request("/api/files/\(id)", method: "DELETE")
    }
    
    func deleteFolder(id: String) async throws {
        _ = try await request("/api/files/folders/\(id)", method: "DELETE")
    }
    
    func uploadFile(fileURL: URL, folderId: String? = nil) async throws -> File {
        print("DEBUG [APIClient]: 📤 Starting upload for: \(fileURL.lastPathComponent)")
        let boundary = "Boundary-\(UUID().uuidString)"
        var request = URLRequest(url: Config.baseURL.appendingPathComponent("/api/files/upload"))
        request.httpMethod = "POST"
        request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        
        if !Config.apiToken.isEmpty {
            request.setValue("Bearer \(Config.apiToken)", forHTTPHeaderField: "Authorization")
        }
        
        let filename = fileURL.lastPathComponent
        
        // Ensure we can access the file (especially for simulator/sandboxed files)
        let isAccessing = fileURL.startAccessingSecurityScopedResource()
        defer { if isAccessing { fileURL.stopAccessingSecurityScopedResource() } }
        
        let data: Data
        do {
            data = try Data(contentsOf: fileURL)
            print("DEBUG [APIClient]: 📦 File data loaded (\(data.count) bytes)")
        } catch {
            print("DEBUG [APIClient]: ❌ Failed to read file data: \(error.localizedDescription)")
            throw error
        }
        
        var body = Data()
        
        // Add folderId
        if let folderId = folderId {
            print("DEBUG [APIClient]: 📂 Adding folderId to body: \(folderId)")
            body.append("--\(boundary)\r\n".data(using: .utf8)!)
            body.append("Content-Disposition: form-data; name=\"folderId\"\r\n\r\n".data(using: .utf8)!)
            body.append("\(folderId)\r\n".data(using: .utf8)!)
        }
        
        // Add file
        let mimeType = UTType(filenameExtension: fileURL.pathExtension)?.preferredMIMEType ?? "application/octet-stream"
        print("DEBUG [APIClient]: 🏷️ Determined MIME type: \(mimeType)")
        
        body.append("--\(boundary)\r\n".data(using: .utf8)!)
        body.append("Content-Disposition: form-data; name=\"file\"; filename=\"\(filename)\"\r\n".data(using: .utf8)!)
        body.append("Content-Type: \(mimeType)\r\n\r\n".data(using: .utf8)!)
        body.append(data)
        body.append("\r\n".data(using: .utf8)!)
        body.append("--\(boundary)--\r\n".data(using: .utf8)!)
        
        print("DEBUG [APIClient]: 🚀 Sending multipart upload request (\(body.count) total bytes)")
        
        do {
            let (responseData, response) = try await URLSession.shared.upload(for: request, from: body)
            
            guard let httpResponse = response as? HTTPURLResponse else {
                print("DEBUG [APIClient]: ❌ Upload response was not HTTP")
                throw APIError.invalidResponse
            }
            
            print("DEBUG [APIClient]: ✅ Upload response received (\(httpResponse.statusCode))")
            
            if let responseString = String(data: responseData, encoding: .utf8) {
                print("DEBUG [APIClient]: 📄 Raw Response: \(responseString)")
            }
            
            if !(200...299).contains(httpResponse.statusCode) {
                let errorString = String(data: responseData, encoding: .utf8) ?? "Unknown error"
                print("DEBUG [APIClient]: ❌ Upload failed with status \(httpResponse.statusCode): \(errorString)")
                throw APIError.invalidResponse
            }
            
            // The API returns { "file": { ... }, "permissions": { ... } }
            struct UploadResponse: Codable {
                let file: File
            }
            
            let result = try decoder.decode(UploadResponse.self, from: responseData)
            print("DEBUG [APIClient]: 🎉 Upload successful! File ID: \(result.file.id)")
            return result.file
        } catch {
            print("DEBUG [APIClient]: ❌ Upload failed during network task: \(error.localizedDescription)")
            throw error
        }
    }
    
    func listTokens() async throws -> [AppToken] {
        let (data, _) = try await request("/api/app-tokens")
        return try decoder.decode([AppToken].self, from: data)
    }
    
    func createToken(name: String, expiresAt: Date? = nil) async throws -> AppToken {
        var body: [String: Any] = ["name": name]
        if let expiresAt = expiresAt {
            let formatter = ISO8601DateFormatter()
            body["expiresAt"] = formatter.string(from: expiresAt)
        }
        let bodyData = try JSONSerialization.data(withJSONObject: body)
        let (data, _) = try await request("/api/app-tokens", method: "POST", body: bodyData)
        return try decoder.decode(AppToken.self, from: data)
    }
    
    func revokeToken(id: String) async throws {
        _ = try await request("/api/app-tokens/\(id)", method: "DELETE")
    }
}
