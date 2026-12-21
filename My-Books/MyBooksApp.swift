import CloudKit
import SwiftData
import SwiftUI

private struct MetadataServiceKey: EnvironmentKey {
    static let defaultValue: any BookMetadataProviding = CompositeMetadataService(
        primary: OpenLibraryMetadataService(),
        fallback: GoogleBooksMetadataService()
    )
}

extension EnvironmentValues {
    var metadataService: any BookMetadataProviding {
        get { self[MetadataServiceKey.self] }
        set { self[MetadataServiceKey.self] = newValue }
    }
}

@main
struct MyBooksApp: App {
    let container: ModelContainer

    init() {
        container = Self.makeContainer()
    }

    private static func makeContainer() -> ModelContainer {
        let containerID = "iCloud.com.platten.my-books"
        // CloudKit only on physical devices with an iCloud account.
        // Simulator builds are unsigned (no iCloud entitlement), and
        // constructing a named CKContainer there traps inside CloudKit.
        let cloudKitDatabase: ModelConfiguration.CloudKitDatabase
        #if targetEnvironment(simulator)
        cloudKitDatabase = .none
        #else
        // Only use CloudKit when an iCloud account is actually available.
        // Opening a CloudKit-backed store with no account crashes inside
        // CoreData's mirroring setup instead of throwing an error.
        cloudKitDatabase = isCloudKitAvailable(containerID) ? .private(containerID) : .none
        #endif
        do {
            return try ModelContainer(
                for: Book.self,
                configurations: ModelConfiguration(cloudKitDatabase: cloudKitDatabase)
            )
        } catch {
            fatalError("Failed to create ModelContainer: \(error)")
        }
    }

    private static func isCloudKitAvailable(_ identifier: String) -> Bool {
        // Retry once: on first launch after install, iCloud may not be
        // ready yet and a single short check would lock the app into
        // local-only storage for the whole install.
        for _ in 0..<2 {
            let semaphore = DispatchSemaphore(value: 0)
            var available = false
            CKContainer(identifier: identifier).accountStatus { status, _ in
                available = (status == .available)
                semaphore.signal()
            }
            if semaphore.wait(timeout: .now() + 10) == .success, available {
                return true
            }
        }
        return false
    }

    var body: some Scene {
        WindowGroup {
            SyncFlushView {
                RootTabView()
            }
        }
        .modelContainer(container)
    }
}

/// Saves pending changes whenever the app becomes active, so CloudKit
/// exports run on every change and on startup rather than only when
/// CoreData happens to flush.
private struct SyncFlushView<Content: View>: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.scenePhase) private var scenePhase
    @ViewBuilder let content: () -> Content

    var body: some View {
        content()
            .onChange(of: scenePhase) { _, newPhase in
                if newPhase == .active, modelContext.hasChanges {
                    try? modelContext.save()
                }
            }
    }
}
