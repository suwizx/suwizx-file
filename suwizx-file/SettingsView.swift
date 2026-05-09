import SwiftUI
import Observation

struct SettingsView: View {
    @State private var apiEndpoint: String = Config.baseURL.absoluteString
    @State private var apiToken: String = Config.apiToken
    @State private var showingSaveConfirmation = false
    
    var body: some View {
        NavigationStack {
            ZStack {
                // Background matching the main view
                ZStack {
                    Color(uiColor: .systemGroupedBackground)
                    LinearGradient(gradient: Gradient(colors: [Color.blue.opacity(0.1), Color.purple.opacity(0.15)]), startPoint: .topLeading, endPoint: .bottomTrailing)
                }
                .ignoresSafeArea()
                
                Form {
                    Section {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("API Endpoint")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            TextField("http://localhost:3000", text: $apiEndpoint)
                                .autocorrectionDisabled()
                                .textInputAutocapitalization(.never)
                        }
                        .padding(.vertical, 4)
                        .listRowBackground(
                            RoundedRectangle(cornerRadius: 12)
                                .fill(.ultraThinMaterial)
                        )
                        
                        VStack(alignment: .leading, spacing: 4) {
                            Text("App Token")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            SecureField("at_...", text: $apiToken)
                        }
                        .padding(.vertical, 4)
                        .listRowBackground(
                            RoundedRectangle(cornerRadius: 12)
                                .fill(.ultraThinMaterial)
                        )
                    } header: {
                        Text("Server Configuration")
                    } footer: {
                        Text("Changes will require a reload of your file list.")
                    }
                    
                    Section {
                        Button(action: saveSettings) {
                            Text("Save Configuration")
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 4)
                        }
                        .buttonStyle(.borderedProminent)
                        .listRowBackground(Color.clear)
                        .listRowInsets(EdgeInsets())
                    }
                    
                    Section {
                        VStack(alignment: .center, spacing: 12) {
                            Image(systemName: "info.circle.fill")
                                .font(.system(size: 40))
                                .foregroundStyle(.blue.gradient)
                            Text("suwizx-file v1.0.0")
                                .font(.headline)
                            Text("Native Swift File Manager with Liquid Glass UI")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical)
                        .listRowBackground(Color.clear)
                    }
                }
                .scrollContentBackground(.hidden)
            }
            .navigationTitle("Settings")
            .alert("Settings Saved", isPresented: $showingSaveConfirmation) {
                Button("OK", role: .cancel) { }
            } message: {
                Text("Your API configuration has been updated successfully.")
            }
        }
    }
    
    private func saveSettings() {
        if let url = URL(string: apiEndpoint) {
            Config.baseURL = url
            Config.apiToken = apiToken
            
            // Persist to UserDefaults for future launches
            UserDefaults.standard.set(apiEndpoint, forKey: "api_endpoint")
            UserDefaults.standard.set(apiToken, forKey: "api_token")
            
            showingSaveConfirmation = true
            print("DEBUG [Settings]: 💾 Saved API Endpoint: \(apiEndpoint)")
        }
    }
}

#Preview {
    SettingsView()
}
