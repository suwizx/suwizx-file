import SwiftUI

@main
struct suwizx_fileApp: App {
    @State private var isLoaded = false
    
    var body: some Scene {
        WindowGroup {
            ZStack {
                if isLoaded {
                    ContentView()
                        .transition(.opacity.combined(with: .scale(scale: 0.95)))
                } else {
                    SplashScreenView()
                        .onAppear {
                            DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
                                withAnimation(.spring(response: 0.8, dampingFraction: 0.8)) {
                                    isLoaded = true
                                }
                            }
                        }
                }
            }
        }
    }
}

struct SplashScreenView: View {
    @State private var startAnimation = false
    
    var body: some View {
        ZStack {
            // Background matching the app
            Color(uiColor: .systemGroupedBackground)
                .ignoresSafeArea()
            
            LinearGradient(gradient: Gradient(colors: [Color.blue.opacity(0.2), Color.purple.opacity(0.2)]), startPoint: .topLeading, endPoint: .bottomTrailing)
                .ignoresSafeArea()
            
            VStack(spacing: 20) {
                // Logo placeholder
                ZStack {
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .fill(.ultraThinMaterial)
                        .frame(width: 120, height: 120)
                        .overlay(
                            RoundedRectangle(cornerRadius: 24, style: .continuous)
                                .stroke(.white.opacity(0.2), lineWidth: 0.5)
                        )
                        .shadow(color: .black.opacity(0.1), radius: 20, x: 0, y: 10)
                    
                    Image(systemName: "folder.fill.badge.plus")
                        .font(.system(size: 50))
                        .foregroundStyle(.blue.gradient)
                        .symbolEffect(.bounce, options: .repeating, value: startAnimation)
                }
                .scaleEffect(startAnimation ? 1.0 : 0.8)
                .opacity(startAnimation ? 1.0 : 0.0)
                
                VStack(spacing: 8) {
                    Text("suwizx-file")
                        .font(.largeTitle)
                        .fontWeight(.bold)
                        .tracking(1)
                    
                    Text("Liquid Glass Storage")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .tracking(4)
                        .textCase(.uppercase)
                }
                .offset(y: startAnimation ? 0 : 20)
                .opacity(startAnimation ? 1.0 : 0.0)
                
                // Minimal loading bar
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(.black.opacity(0.05))
                        .frame(width: 200, height: 4)
                    
                    Capsule()
                        .fill(.blue.gradient)
                        .frame(width: startAnimation ? 200 : 0, height: 4)
                        .animation(.easeInOut(duration: 2.0).delay(0.5), value: startAnimation)
                }
                .padding(.top, 40)
            }
        }
        .onAppear {
            withAnimation(.spring(response: 1.0, dampingFraction: 0.7)) {
                startAnimation = true
            }
        }
    }
}
