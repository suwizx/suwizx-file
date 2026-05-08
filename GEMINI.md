# Project Overview: suwizx-file

`suwizx-file` is a cross-platform (iOS and macOS) application built using SwiftUI and SwiftData. It serves as a base project demonstrating persistent storage with a simple timestamped "Item" list.

## Core Technologies
- **Language:** Swift
- **Framework:** SwiftUI
- **Persistence:** SwiftData
- **Platform:** iOS, macOS (Universal)

## Project Structure
- `suwizx-file/`: Contains the main source code.
  - `suwizx_fileApp.swift`: The entry point of the application, initializing the SwiftData `ModelContainer`.
  - `ContentView.swift`: The primary user interface, featuring a list of items with add/delete functionality.
  - `Item.swift`: The SwiftData model representing a single persistent entity.
- `suwizx-file.xcodeproj/`: The Xcode project file.

## Building and Running

### Prerequisites
- macOS with Xcode 15 or later.

### Steps
1. Open `suwizx-file.xcodeproj` in Xcode.
2. Select your target device (e.g., an iPhone simulator or "My Mac").
3. Press `Cmd + R` or click the Play button to build and run the application.

### CLI Build (Optional)
To build from the command line, you can use `xcodebuild`:
```bash
xcodebuild -project suwizx-file.xcodeproj -scheme suwizx-file -sdk iphonesimulator build
```

## Development Conventions

### Data Modeling
- All persistent models should be defined using the `@Model` macro in `Item.swift` or new model files.
- Relationships and configurations are managed in `suwizx_fileApp.swift` within the `sharedModelContainer`.

### UI Development
- Prefer SwiftUI for all views.
- Use `@Environment(\.modelContext)` to interact with the SwiftData context.
- Use `@Query` to fetch and display data in views.
- Handle platform differences using `#if os(iOS)` and `#if os(macOS)` when necessary (e.g., `NavigationSplitView` vs `NavigationView`).

### Code Style
- Follow standard Swift API Design Guidelines.
- Maintain clear separation between data models and view logic.
