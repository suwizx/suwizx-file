import Foundation

struct Config {
    static var baseURL: URL = {
        if let saved = UserDefaults.standard.string(forKey: "api_endpoint"), let url = URL(string: saved) {
            return url
        }
        return URL(string: "http://localhost:3000")!
    }()
    
    static var apiToken: String = {
        return UserDefaults.standard.string(forKey: "api_token") ?? ""
    }()
}
