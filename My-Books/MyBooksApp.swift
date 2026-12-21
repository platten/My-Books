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
        let semaphore = DispatchSemaphore(value: 0)
        var available = false
        CKContainer(identifier: identifier).accountStatus { status, _ in
            available = (status == .available)
            semaphore.signal()
        }
        _ = semaphore.wait(timeout: .now() + 3)
        return available
    }

    var body: some Scene {
        WindowGroup {
            RootTabView()
        }
        .modelContainer(container)
    }
}
