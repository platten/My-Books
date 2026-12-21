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
        do {
            // Local-only for v1; switch cloudKitDatabase to .private("iCloud.com.platten.my-books")
            // and add the iCloud entitlement to enable sync later.
            container = try ModelContainer(
                for: Book.self,
                configurations: ModelConfiguration(cloudKitDatabase: .none)
            )
        } catch {
            fatalError("Failed to create ModelContainer: \(error)")
        }
    }

    var body: some Scene {
        WindowGroup {
            RootTabView()
        }
        .modelContainer(container)
    }
}
