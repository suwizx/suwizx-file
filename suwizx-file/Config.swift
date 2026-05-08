import Foundation

struct Config {
    static let baseURL = URL(string: "http://localhost:3000")!
    
    // In a real app, this would be stored in the Keychain
    static var apiToken: String = "at_0ef5b15fcad1499c58a2ceeca2cdfcb9302e78174d01f7fc03c7cd44ee0b0b4f"
}
